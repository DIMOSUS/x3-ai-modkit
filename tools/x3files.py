#!/usr/bin/env python3
"""x3files - the layered file system of X3 remake (x3rw), read-only.

Models where the game reads each file from: the -kc folder, the -overlay folder, the mod folder (its loose files and
its catalogues), the game folder's loose files and its catalogues (base, edition data folder, mods-menu package).
docs/file_system.md describes the rules; this module implements them for one game folder and edition.

Command line (Python 3.8+, standard library only):

    x3files.py GAME [--edition ap|fl] [--mod DIR] [--overlay DIR] [--kc DIR] [--mods NAMES|@registry] [--lang N]
               [--install DIR]...
               layers                       every layer in read order (top wins)
               which PATH [--exact]         which layer supplies PATH and which layers it shadows
               extract PATH|GLOB OUT        write the effective files under OUT (a .pck unpacked to its plain name)
               ls FOLDER [PATTERN]          a folder listing as the game's scripts see it (SE_GetDir)
               diff                         every file the mod folder (and -overlay/-kc) supplies, and what it hides

As a module:

    fs = GameFS("D:/Games/X3 Terran Conflict", edition="ap")
    res = fs.resolve("addon/scripts/plugin.foo.xml")
    res.winner.layer.label, res.winner.read(), [h.layer.label for h in res.shadowed]

Game paths are relative to the game folder, either slash, any case ("addon/t/0001-L044.xml").
"""
import argparse
import fnmatch
import gzip
import json
import os
import re
import sys
import zlib

__all__ = ["GameFS", "Layer", "Hit", "Resolution", "Catalogue", "EDITIONS", "decode_resource", "norm"]

# edition: data folder (the edition's own files), mod folder, registry key / saves folder name, package exe, the path
# of a KC object without extension (the game's objectPathFormat)
EDITIONS = {
    "ap": {"data": "addon", "mod": "addon_mod", "name": "X3AP", "exe": "X3AP_x3.exe", "objects": "L/%s"},
    "fl": {"data": "addon2", "mod": "addon2_mod", "name": "X3FL", "exe": "X3FL_x3.exe", "objects": "addon2/L/%s"},
}
KC_OBJECTS = ("x3story", "x3galedit", "x3intro", "x3config")  # the objects -kc may replace
# the mod folder's files that are the engine's own, not game data (diff leaves them out): the compiled shaders, the UI
# fonts, licences, crash reports, RenderDoc captures; and x3rw.ini / x3rw.default.ini / x3rw.log / x3rw_*.txt
MOD_FOLDER_OWN = ("shaders", "fonts", "licenses", "crash", "renderdoc")
X3RW_MARKER = "x3rw/package.json"  # the member that marks the x3rw package's catalogue
MAX_MOD_FOLDER_CATALOGUES = 99
LANGUAGE_DEFAULT = 44  # English; lang.dat's 1 also means 44
CAT_KEY = 0x25         # .cat text: byte i XOR (i - 0x25)
DAT_KEY = 0x33         # .dat bytes: XOR 0x33
SCRAMBLE_BASE = 0xC8   # masked gzip: key = first byte XOR 0xC8, the gzip stream follows XOR key

# The extension preference of the game's resource reads, best first, by the extension of a requested path. Within one
# source the first extension present wins (a .pck beats the plain file of the same name).
BODY_EXTENSIONS = ["pbb", "bob", "pbd", "bod"]


def _clean(path):
    """A game path with forward slashes, without a leading './' or '/' and without a trailing '/'."""
    p = path.replace("\\", "/")
    while p.startswith("./"):
        p = p[2:]
    return p.strip("/")


def norm(path):
    """A game path as a lookup key: _clean, lower case."""
    return _clean(path).lower()


def _xor(data, key):
    if key == 0:
        return bytes(data)
    return bytes(data).translate(bytes((b ^ key) for b in range(256)))


def decode_resource(raw):
    """Bytes as the game's resource loader sees them: a gzip stream inflated, a masked gzip stream unmasked and
    inflated, anything else as it is. Returns (bytes, kind) with kind 'plain', 'gzip' or 'masked-gzip'."""
    if len(raw) >= 2 and raw[0] == 0x1F and raw[1] == 0x8B:
        return _inflate(raw), "gzip"
    if len(raw) >= 3:
        key = raw[0] ^ SCRAMBLE_BASE
        if raw[1] ^ key == 0x1F and raw[2] ^ key == 0x8B:
            return _inflate(_xor(raw[1:], key)), "masked-gzip"
    return bytes(raw), "plain"


def _inflate(stream):
    try:
        return gzip.decompress(stream)
    except (OSError, EOFError, zlib.error):
        # the game inflates the deflate data up to the size in the trailer and ignores the CRC
        d = zlib.decompressobj(-zlib.MAX_WBITS)
        flags = stream[3]
        pos = 10
        if flags & 0x04:
            pos += 2 + stream[pos] + (stream[pos + 1] << 8)
        for bit in (0x08, 0x10):
            if flags & bit:
                pos = stream.index(b"\0", pos) + 1
        if flags & 0x02:
            pos += 2
        return d.decompress(stream[pos:])


# ---------------------------------------------------------------------------------------------------------------------
class Catalogue:
    """One .cat/.dat pair: member names (as written), offsets and sizes."""

    def __init__(self, cat_path):
        self.path = cat_path
        self.dat_path = cat_path[:-3] + "dat"  # the game's rule: the .cat's own name with .dat
        self.members = []    # (name as written, offset, size) in .cat order
        self.index = {}      # norm(name) -> member index (the first of a duplicate name)
        self.masked = {}     # norm(name) -> label of the later catalogue whose packed body hides it
        self.marker = None   # the x3rw package's x3rw/package.json, parsed, when this is its catalogue
        raw = open(cat_path, "rb").read()
        text = bytes((b ^ ((i - CAT_KEY) & 0xFF)) for i, b in enumerate(raw)).decode("latin-1")
        lines = re.split(r"\r\n|\r|\n", text)
        offset = 0
        for line in lines[1:]:  # the first line names a data file; the game uses <name>.dat instead
            if not line or line[0] in " #":
                continue
            sep = max(line.rfind(" "), line.rfind("\t"))
            if sep <= 0:
                continue
            try:
                size = int(line[sep + 1:].lstrip("+"))
            except ValueError:
                continue
            name = line[:sep]
            self.index.setdefault(norm(name), len(self.members))
            self.members.append((name, offset, size))
            offset += size
        if X3RW_MARKER in self.index:
            try:
                self.marker = json.loads(self.read_member(X3RW_MARKER).decode("utf-8"))
            except (ValueError, OSError):
                self.marker = {}

    def find(self, key, include_masked=False):
        if key in self.masked and not include_masked:
            return None
        i = self.index.get(key)
        return None if i is None else self.members[i]

    def read_member(self, key):
        name, offset, size = self.members[self.index[key]]
        with open(self.dat_path, "rb") as f:
            f.seek(offset)
            return _xor(f.read(size), DAT_KEY)


# ---------------------------------------------------------------------------------------------------------------------
class Layer:
    """A read layer. kind: kc, overlay, mod-loose, mod-cat, game-loose, game-cat (with role base, data or mods-menu)."""

    def __init__(self, kind, label, path, catalogue=None, prefix="", role=""):
        self.kind = kind
        self.label = label
        self.path = path          # folder (loose layers) or .cat path
        self.catalogue = catalogue
        self.prefix = prefix      # loose: the game path prefix the folder mirrors ("" = the game folder's root)
        self.role = role
        self._dirs = {}

    @property
    def loose(self):
        return self.catalogue is None

    def disk_path(self, game_path):
        """The file of a loose layer that stands for game_path, or None when the layer has no place for it."""
        rest = _clean(game_path)
        if ".." in rest.split("/"):
            return None
        if self.prefix:
            # the mod folder: only the data folder's paths, "addon/<rest>" -> <mod>/<rest>
            key = rest.lower()
            if key == self.prefix:
                rest = ""
            elif key.startswith(self.prefix + "/"):
                rest = rest[len(self.prefix) + 1:]
            else:
                return None
        return os.path.join(self.path, *[p for p in rest.split("/") if p])

    def listdir(self, game_folder):
        """{lower name: name} of the plain files of game_folder in this loose layer (cached)."""
        key = norm(game_folder)
        if key not in self._dirs:
            d = self.disk_path(game_folder) if key else (self.path if not self.prefix else None)
            names = {}
            if d and os.path.isdir(d):
                for n in os.listdir(d):
                    if os.path.isfile(os.path.join(d, n)):
                        names.setdefault(n.lower(), n)
            self._dirs[key] = names
        return self._dirs[key]

    def as_dict(self):
        d = {"kind": self.kind, "label": self.label, "path": self.path}
        if self.role:
            d["role"] = self.role
        if self.catalogue is not None:
            d["members"] = len(self.catalogue.members)
            if self.catalogue.marker is not None:
                d["x3rw_package"] = {k: self.catalogue.marker.get(k) for k in ("edition", "commit")}
        if self.prefix:
            d["mirrors"] = self.prefix + "/"
        return d


class Hit:
    """One layer's file for a request."""

    def __init__(self, layer, game_path, source, size, member_key=None, masked_by=None):
        self.layer = layer
        self.game_path = game_path  # as the layer spells it
        self.source = source        # disk file, or "<cat>:<member>"
        self.size = size
        self.masked_by = masked_by  # a catalogue member hidden by a later packed body: the hiding catalogue's label
        self._member_key = member_key

    def read_raw(self):
        if self.layer.catalogue is not None:
            return self.layer.catalogue.read_member(self._member_key)
        with open(self.source, "rb") as f:
            return f.read()

    def read(self):
        """The bytes as the game's resource loader sees them (.pck unpacked)."""
        return decode_resource(self.read_raw())[0]

    def as_dict(self):
        d = {"layer": self.layer.label, "kind": self.layer.kind, "path": self.game_path, "source": self.source,
             "size": self.size}
        if self.masked_by:
            d["masked_by"] = self.masked_by
        return d


class Resolution:
    """The answer for one request: the hits of every layer that has the file, in precedence order. The first hit
    that is not masked wins; a masked hit (a body a later packed body hides) is never read."""

    def __init__(self, request, mode, names, extensions, language, hits, note=""):
        self.request = request
        self.mode = mode
        self.names = names            # the candidate game paths without extension (language variant first)
        self.extensions = extensions  # best first
        self.language = language
        self.hits = hits
        self.note = note

    @property
    def winner(self):
        return next((h for h in self.hits if not h.masked_by), None)

    @property
    def shadowed(self):
        w = self.winner
        return [h for h in self.hits if h is not w]

    def as_dict(self):
        return {"request": self.request, "mode": self.mode, "extensions": self.extensions, "language": self.language,
                "winner": self.winner.as_dict() if self.winner else None,
                "shadowed": [h.as_dict() for h in self.shadowed], "note": self.note}


# ---------------------------------------------------------------------------------------------------------------------
def detect_edition(game_dir):
    has = {e for e, v in EDITIONS.items() if os.path.isdir(os.path.join(game_dir, v["data"]))}
    if len(has) == 1:
        return has.pop()
    if not has:
        raise ValueError("%s is not an X3 game folder (no addon or addon2 folder)" % game_dir)
    raise ValueError("%s holds both editions (addon and addon2): give --edition ap or fl" % game_dir)


def registry_mods(edition):
    """The launcher's mod package selection (HKCU\\Software\\EGOSOFT\\<X3AP|X3FL> ModName), or [] when none."""
    try:
        import winreg
    except ImportError:
        return []
    try:
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Software\\EGOSOFT\\" + EDITIONS[edition]["name"]) as k:
            value = winreg.QueryValueEx(k, "ModName")[0]
    except OSError:
        return []
    value = (value or "").strip("\0")
    if not value:
        return []
    return [m for m in value.split(";") if m] if edition == "fl" else [value]


def extension_list(path):
    """The game's extension preference for a requested path (best first), from its extension and folder."""
    key = norm(path)
    stem, ext = os.path.splitext(key)
    ext = ext[1:]
    folder = key.rsplit("/", 1)[0] if "/" in key else ""
    if ext in BODY_EXTENSIONS:
        return list(BODY_EXTENSIONS)
    if ext == "dds":
        return ["pck", "dds"]
    if ext == "pck":
        if folder.endswith("types"):
            return ["pck", "txt"]
        return ["pck", "xml"]
    if ext in ("xml", "txt"):
        return ["pck", ext]
    return [ext] if ext else ["pck", "txt"]


class GameFS:
    """The read layers of one game folder and edition, top (wins) first."""

    def __init__(self, game_dir, edition=None, mod_dir=None, overlay=None, kc=None, mods=(), lang=None, installed=()):
        self.game_dir = os.path.abspath(game_dir)
        if not os.path.isdir(self.game_dir):
            raise ValueError("no such folder: %s" % game_dir)
        self.edition = edition or detect_edition(self.game_dir)
        ed = EDITIONS[self.edition]
        self.data = ed["data"]
        if not os.path.isdir(os.path.join(self.game_dir, self.data)):
            raise ValueError("%s has no %s folder: not the %s game folder" % (game_dir, self.data,
                                                                               self.edition.upper()))
        self.mod_dir = os.path.abspath(mod_dir) if mod_dir else os.path.join(self.game_dir, ed["mod"])
        self.mod_given = bool(mod_dir)
        self.mod_present = os.path.isdir(self.mod_dir)
        self.overlay = os.path.abspath(overlay) if overlay else None
        self.kc = os.path.abspath(kc) if kc else None
        # folders in the game folder's layout whose files count as the game folder's own, as if copied into it (a
        # vanilla-style install: loose files, fake patches <data>/NN.cat); a later folder overwrites an earlier one
        self.installed = [os.path.abspath(d) for d in installed]
        for what, d in [("--mod", mod_dir), ("--overlay", overlay), ("--kc", kc)] + [("--install", d) for d in installed]:
            if d and not os.path.isdir(d):
                raise ValueError("the folder of %s does not exist: %s" % (what, d))
        if self.edition == "ap" and len(mods) > 1:
            raise ValueError("AP mounts one mods-menu package, not %d" % len(mods))
        self.mods = list(mods)
        self.missing = []  # notes: things that were asked for and are not there
        self._build_layers()
        self.language = lang if lang is not None else self._install_language()

    # -- layers ------------------------------------------------------------------------------------------------------
    def _series(self, folder, fmt, limit=None):
        """Consecutive catalogues fmt(1), fmt(2), ... of a folder (the first missing number ends the series)."""
        out = []
        n = 1
        while limit is None or n <= limit:
            p = os.path.join(folder, fmt % n)
            if not os.path.isfile(p):
                break
            out.append(p)
            n += 1
        return out

    def game_file(self, game_path):
        """The disk file of a game folder path: an installed folder's copy (the last folder first), else the game
        folder's own, else None."""
        parts = [p for p in _clean(game_path).split("/") if p]
        for d in reversed(self.installed):
            p = os.path.join(d, *parts)
            if os.path.isfile(p):
                return p
        p = os.path.join(self.game_dir, *parts)
        return p if os.path.isfile(p) else None

    def _game_series(self, folder, fmt):
        """The catalogue series of a game folder ('' or the data folder) with the installed folders' files."""
        out = []
        n = 1
        while True:
            p = self.game_file((folder + "/" if folder else "") + fmt % n)
            if p is None:
                break
            out.append(p)
            n += 1
        return out

    def _installed_name(self, path):
        """The installed folder a disk path lies in, or ''."""
        for d in self.installed:
            if os.path.normcase(os.path.abspath(path)).startswith(os.path.normcase(d) + os.sep):
                return os.path.basename(d)
        return ""

    def _build_layers(self):
        g = self.game_dir
        layers = []  # top first
        if self.kc:
            layers.append(Layer("kc", "-kc", self.kc))
        if self.overlay:
            layers.append(Layer("overlay", "-overlay", self.overlay))
        mod_cats = []
        if self.mod_present:
            layers.append(Layer("mod-loose", "mod folder (loose)", self.mod_dir, prefix=self.data))
            for p in self._series(self.mod_dir, "%02d.cat", MAX_MOD_FOLDER_CATALOGUES):
                mod_cats.append(Layer("mod-cat", "mod folder " + os.path.basename(p), p, Catalogue(p), role="mod"))
        # game catalogues in slot order (oldest first): base, data folder, mods-menu packages; then the mod folder's
        slots = []
        for folder, role in (("", "base"), (self.data, "data")):
            for p in self._game_series(folder, "%02d.cat"):
                inst = self._installed_name(p)
                label = (folder + "/" if folder else "") + os.path.basename(p) + (" (installed %s)" % inst
                                                                                   if inst else "")
                slots.append(Layer("game-cat", label, p, Catalogue(p), role="installed" if inst else role))
        for m in self.mods:
            p = os.path.join(g, self.data, "mods", m + ".cat")
            if os.path.isfile(p):
                slots.append(Layer("game-cat", "%s/mods/%s.cat" % (self.data, m), p, Catalogue(p), role="mods-menu"))
            else:
                self.missing.append("mods-menu package %s not found: %s (the game skips it)" % (m, p))
        slots.extend(mod_cats)
        self._mask_packed_bodies(slots)
        game_cats = [l for l in slots if l.kind == "game-cat"]
        layers.extend(reversed(mod_cats))
        for d in reversed(self.installed):
            layers.append(Layer("game-loose", "installed %s (loose)" % os.path.basename(d), d, role="installed"))
        layers.append(Layer("game-loose", "game folder (loose)", g))
        layers.extend(reversed(game_cats))
        self.layers = layers
        self.slots = slots  # every catalogue, oldest first (the game's mount table)

    @staticmethod
    def _mask_packed_bodies(slots):
        """A packed body X.pb? in a catalogue hides X.pbd and X.pbb in every earlier catalogue."""
        for i, layer in enumerate(slots):
            for name, _, _ in layer.catalogue.members:
                key = norm(name)
                if len(key) < 4 or key[-4:-1] != ".pb":
                    continue
                for older in slots[:i]:
                    for last in "db":
                        k = key[:-1] + last
                        if k in older.catalogue.index:
                            older.catalogue.masked.setdefault(k, layer.label)

    def _install_language(self):
        """The language id from <data>/lang.dat (read before catalogues: loose layers only), default 44."""
        for layer in self.layers:
            if layer.kind in ("overlay", "mod-loose", "game-loose"):
                p = layer.disk_path(self.data + "/lang.dat")
                if p and os.path.isfile(p):
                    m = re.match(rb"\s*\+?(\d+)", open(p, "rb").read())
                    if m:
                        n = int(m.group(1))
                        return LANGUAGE_DEFAULT if n == 1 else n
                    return LANGUAGE_DEFAULT
        return LANGUAGE_DEFAULT

    def registry_note(self):
        sel = registry_mods(self.edition)
        if sel and not self.mods:
            return "the launcher has the mods-menu package %s selected (registry); pass --mods @registry" % ";".join(sel)
        return ""

    def x3rw_package(self):
        """The mod folder catalogue that is the x3rw package (has x3rw/package.json), or None."""
        for l in self.layers:
            if l.kind == "mod-cat" and l.catalogue.marker is not None:
                return l
        return None

    # -- lookups -----------------------------------------------------------------------------------------------------
    @staticmethod
    def is_mod_side(layer):
        """A layer a mod supplies: -kc, -overlay, the mod folder, an installed folder's files."""
        return layer.kind in ("kc", "overlay", "mod-loose", "mod-cat") or layer.role == "installed"

    def _order(self, mode):
        """The layers in the precedence of a lookup mode (see docs/file_system.md)."""
        loose_top = [l for l in self.layers if l.kind in ("overlay", "mod-loose")]
        mod_cats = [l for l in self.layers if l.kind == "mod-cat"]
        game_loose = [l for l in self.layers if l.kind == "game-loose"]
        game_cats = [l for l in self.layers if l.kind == "game-cat"]
        if mode == "exact":
            return loose_top + mod_cats + game_cats + game_loose
        return loose_top + mod_cats + game_loose + game_cats

    def _layer_hit(self, layer, names, extensions):
        """The file a layer supplies for the candidates names x extensions, best first (language name first)."""
        for name in names:
            for ext in extensions:
                gp = name + "." + ext if ext else name
                if layer.loose:
                    if layer.kind == "overlay" or layer.kind == "mod-loose":
                        if self._is_catalogue_file(gp):
                            continue
                    folder, base = (gp.rsplit("/", 1) if "/" in gp else ("", gp))
                    real = layer.listdir(folder).get(base.lower())
                    if real is None:
                        continue
                    shown = (folder + "/" + real) if folder else real
                    disk = layer.disk_path(shown)
                    return Hit(layer, shown, disk, os.path.getsize(disk))
                member = layer.catalogue.find(norm(gp))
                if member is not None:
                    return Hit(layer, member[0].replace("\\", "/"), "%s:%s" % (layer.path, member[0]), member[2],
                               member_key=norm(gp))
        if not layer.loose:
            for name in names:
                for ext in extensions:
                    key = norm(name + "." + ext if ext else name)
                    member = layer.catalogue.find(key, include_masked=True)
                    if member is not None:
                        return Hit(layer, member[0].replace("\\", "/"), "%s:%s" % (layer.path, member[0]), member[2],
                                   member_key=key, masked_by=layer.catalogue.masked[key])
        return None

    def _is_catalogue_file(self, game_path):
        """A .cat, or a .dat with a .cat of its name in the game folder or a loose layer: never read from a layer."""
        key = norm(game_path)
        if key.endswith(".cat"):
            return True
        if not key.endswith(".dat"):
            return False
        cat = game_path[:-4] + ".cat"
        if self.game_file(cat):
            return True
        for l in self.layers:
            if l.kind in ("overlay", "mod-loose"):
                p = l.disk_path(cat)
                if p and os.path.isfile(p):
                    return True
        return False

    def _kc_hit(self, key):
        """-kc: <kc>/<name>.obj for the KC object path of this edition."""
        if not self.kc:
            return None
        objects = EDITIONS[self.edition]["objects"]
        for name in KC_OBJECTS:
            if key == norm(objects % name) + ".obj":
                p = os.path.join(self.kc, name + ".obj")
                if os.path.isfile(p):
                    layer = next(l for l in self.layers if l.kind == "kc")
                    return Hit(layer, objects % name + ".obj", p, os.path.getsize(p))
        return None

    def resolve(self, path, mode="resource", extensions=None, language="install"):
        """Where the game reads `path` from.

        mode 'resource': the game's resource read (scripts, texts, director, types, bodies, textures, KC objects):
          the name without its extension, the extensions in preference order, the language variant
          <name>-L<lang>.<ext> before <name>.<ext> within a layer; the first layer with any candidate wins.
        mode 'exact': the game's exact-name open (the name as given; catalogues before the game's loose files).
        language: 'install' (the install's language), None (no language variant: the name as written), or an id.
        A requested name ending in -L<nnn> asks for that language's file."""
        key = norm(path)
        if mode == "exact":
            hits = [h for h in (self._layer_hit(l, [path.replace("\\", "/")], [""]) for l in self._order("exact")) if h]
            return Resolution(path, mode, [path], [], None, hits)
        exts = extensions or extension_list(path)
        stem = os.path.splitext(path.replace("\\", "/"))[0] if os.path.splitext(key)[1] else path.replace("\\", "/")
        m = re.search(r"-L(\d{3})$", stem, re.I)
        if m:
            lang = int(m.group(1))
            stem = stem[:m.start()]
        else:
            lang = self.language if language == "install" else language
        names = ([stem + "-L%03d" % lang] if lang is not None else []) + [stem]
        hits = []
        kc = self._kc_hit(norm(stem) + ".obj") if "obj" in exts else None
        if kc:
            hits.append(kc)
        for layer in self._order("resource"):
            h = self._layer_hit(layer, names, exts)
            if h:
                hits.append(h)
        note = ""
        first = next((h for h in hits if not h.masked_by), None)
        if lang is not None and not m and first and norm(first.game_path).startswith(norm(names[0]) + "."):
            note = "the install's language %03d: <name>-L%03d is preferred to <name> within a layer" % (lang, lang)
        return Resolution(path, mode, names, exts, lang, hits, note)

    # -- enumeration -------------------------------------------------------------------------------------------------
    def iter_layer(self, layer, prefix=""):
        """Every file a layer holds as (game path, Hit), optionally below a game folder prefix."""
        pre = norm(prefix).rstrip("/")
        if layer.catalogue is not None:
            for name, _, size in layer.catalogue.members:
                k = norm(name)
                if pre and not (k == pre or k.startswith(pre + "/")):
                    continue
                if k in layer.catalogue.masked:
                    continue
                yield name.replace("\\", "/"), Hit(layer, name.replace("\\", "/"), "%s:%s" % (layer.path, name), size,
                                                    member_key=k)
            return
        if layer.kind == "kc":
            objects = EDITIONS[self.edition]["objects"]
            for name in KC_OBJECTS:
                p = os.path.join(layer.path, name + ".obj")
                gp = objects % name + ".obj"
                if os.path.isfile(p) and (not pre or norm(gp).startswith(pre)):
                    yield gp, Hit(layer, gp, p, os.path.getsize(p))
            return
        if pre and layer.prefix.startswith(pre + "/"):
            start = layer.path  # the prefix lies above the folder the layer mirrors
        elif pre:
            start = layer.disk_path(pre)
        else:
            start = layer.path
        if not start or not os.path.isdir(start):
            return
        for root, dirs, files in os.walk(start):
            dirs.sort()
            rel = os.path.relpath(root, layer.path)
            rel = "" if rel == "." else rel.replace("\\", "/")
            for f in sorted(files):
                gp_rest = (rel + "/" + f) if rel else f
                gp = (layer.prefix + "/" + gp_rest) if layer.prefix else gp_rest
                if pre and not (norm(gp) == pre or norm(gp).startswith(pre + "/")):
                    continue
                if layer.kind in ("overlay", "mod-loose") and self._is_catalogue_file(gp):
                    continue
                p = os.path.join(root, f)
                yield gp, Hit(layer, gp, p, os.path.getsize(p))

    def glob(self, pattern, layers=None):
        """Distinct requests (game paths) matching a glob, gathered from the layers; each resolved as a resource with
        the name as written (no install-language preference). A .pck matches under its plain name too ("*.xml" finds
        x.pck). Returns [Resolution]."""
        pat = norm(pattern)
        literal = []
        for part in pat.split("/")[:-1]:
            if any(c in part for c in "*?["):
                break
            literal.append(part)
        prefix = "/".join(literal)
        seen = {}
        for layer in (layers or self.layers):
            for gp, _ in self.iter_layer(layer, prefix):
                key = norm(gp)
                names = [key]
                if key.endswith(".pck"):
                    names.append(key[:-3] + extension_list(key)[1])
                if any(fnmatch.fnmatchcase(n, pat) for n in names):
                    seen.setdefault(self._identity(gp), gp)
        out = []
        for gp in sorted(seen.values(), key=norm):
            out.append(self.resolve(gp, language=None))
        return out

    @staticmethod
    def _identity(game_path):
        """Paths that are one request for the game: x.pck and x.xml, the body extensions, x.pck and x.dds."""
        stem, ext = os.path.splitext(norm(game_path))
        exts = extension_list(game_path)
        return stem, tuple(exts) if len(exts) > 1 else ext

    def listdir(self, folder, pattern="*.*"):
        """A folder listing as SE_GetDir gives it to the scripts: the game folder's loose files, the -overlay and mod
        folder loose files and the mod folder catalogues' members of that folder. The game's own catalogues are
        not listed. Returns [(name, layer label)]; a layer's name hides the game folder's name of that name."""
        names = {}
        order = []
        sources = [l for l in self.layers if l.kind in ("overlay", "mod-loose")]
        for l in sources:
            for low, n in sorted(l.listdir(folder).items()):
                if self._is_catalogue_file(folder + "/" + n):
                    continue
                if low not in names and _wild(pattern, n):
                    names[low] = (n, l.label)
                    order.append(low)
        fkey = norm(folder).rstrip("/")
        for l in reversed([l for l in self.layers if l.kind == "mod-cat"]):  # newest catalogue first
            for name, _, _ in l.catalogue.members:
                k = norm(name)
                d, _, n = k.rpartition("/")
                if d != fkey or n.endswith((".cat", ".dat")):
                    continue
                real = name.replace("\\", "/").rsplit("/", 1)[-1]
                if n not in names and _wild(pattern, real):
                    names[n] = (real, l.label)
                    order.append(n)
        game = {}  # the game folder's loose files; an installed folder's file takes the place of the game's own
        for l in reversed([l for l in self.layers if l.kind == "game-loose"]):
            for low, n in l.listdir(folder).items():
                game[low] = (n, l.label)
        out = []
        for low, (n, label) in sorted(game.items()):
            if not _wild(pattern, n):
                continue
            out.append(names.pop(low) if low in names else (n, label))
        out.extend(names[k] for k in order if k in names)
        return sorted(out, key=lambda x: x[0].lower())

    def mod_diff(self):
        """Every file the -kc, -overlay, mod folder and installed layers supply, resolved: (Resolution, the top mod-side
        hit, the game-side hit it hides or None)."""
        top = [l for l in self.layers if self.is_mod_side(l)]
        own = [norm(self.data + "/" + n) for n in MOD_FOLDER_OWN]
        seen = {}
        for layer in top:
            for gp, _ in self.iter_layer(layer):
                k = norm(gp)
                if layer.kind == "mod-loose" and any(k == o or k.startswith(o + "/") for o in own):
                    continue
                if layer.kind == "mod-loose" and re.match(r"x3rw[^/]*$", k[len(self.data) + 1:]):
                    continue
                if k == X3RW_MARKER:
                    continue
                seen.setdefault(self._identity(gp), gp)
        rows = []
        for gp in sorted(seen.values(), key=norm):
            res = self.resolve(gp, language=None)
            game_hits = [h for h in res.hits if not self.is_mod_side(h.layer)]
            rows.append((res, res.winner, game_hits[0] if game_hits else None))
        return rows


def _wild(pattern, name):
    """Windows-style match: * any run, ? one character, any case; a trailing .* also matches a name without a dot."""
    p, n = pattern.lower(), name.lower()
    if fnmatch.fnmatchcase(n, p):
        return True
    return p.endswith(".*") and "." not in n and fnmatch.fnmatchcase(n, p[:-2])


# ---------------------------------------------------------------------------------------------------------------------
def _plain_name(hit, res):
    """The output name of an extracted file: a .pck under the request's plain extension."""
    gp = hit.game_path
    if gp.lower().endswith(".pck"):
        plain = [e for e in res.extensions if e != "pck"]
        return gp[:-4] + "." + (plain[0] if plain else "xml")
    return gp


def _cmd_layers(fs, args):
    rows = []
    for i, l in enumerate(fs.layers, 1):
        d = l.as_dict()
        d["rank"] = i
        rows.append(d)
    notes = list(fs.missing)
    if not fs.mod_present:
        notes.append("no mod folder at %s" % fs.mod_dir)
    rn = fs.registry_note()
    if rn:
        notes.append(rn)
    if args.json:
        print(json.dumps({"game": fs.game_dir, "edition": fs.edition, "mod_folder": fs.mod_dir,
                          "language": fs.language, "layers": rows, "notes": notes}, indent=1))
        return 0
    print("game %s  edition %s  language %03d" % (fs.game_dir, fs.edition.upper(), fs.language))
    print("resource reads (scripts, texts, director, types, bodies, textures, KC objects): top wins")
    for d in rows:
        extra = ""
        if "members" in d:
            extra = "  %d members" % d["members"]
        if d.get("mirrors"):
            extra = "  (mirrors %s)" % d["mirrors"]
        if d.get("x3rw_package"):
            extra += "  [x3rw package %s]" % (d["x3rw_package"].get("commit") or "")
        if d.get("role") == "mods-menu":
            extra += "  [mods-menu package]"
        print("%3d  %-10s %-26s %s%s" % (d["rank"], d["kind"], d["label"],
                                          d["path"], extra))
    print("exact-name opens put every catalogue above the game folder's loose files (docs/file_system.md)")
    for n in notes:
        print("note:", n)
    return 0


def _print_resolution(res):
    w = res.winner
    print("%s  (%s; extensions %s%s)" % (res.request, res.mode, " ".join(res.extensions) or "as given",
                                          "; language %03d" % res.language if res.language is not None else ""))
    if not w:
        print("  not found in any layer")
        return
    print("  read from: %-24s %s  (%d bytes)" % (w.layer.label, w.source, w.size))
    for h in res.shadowed:
        print("  shadows:   %-24s %s  (%d bytes)%s" % (h.layer.label, h.source, h.size,
                                                     "  masked by " + h.masked_by if h.masked_by else ""))
    if res.note:
        print("  note:", res.note)


def _cmd_which(fs, args):
    res = fs.resolve(args.path, mode="exact" if args.exact else "resource",
                     extensions=args.ext.split() if args.ext else None)
    if args.json:
        print(json.dumps(res.as_dict(), indent=1))
    else:
        _print_resolution(res)
    return 0 if res.winner else 1


def _cmd_extract(fs, args):
    if any(c in args.path for c in "*?["):
        results = fs.glob(args.path)
    else:
        results = [fs.resolve(args.path, mode="exact" if args.exact else "resource",
                              extensions=args.ext.split() if args.ext else None)]
    written = 0
    for res in results:
        w = res.winner
        if not w:
            print("not found:", res.request, file=sys.stderr)
            continue
        raw = w.read_raw()
        if args.raw or res.mode == "exact":
            data, kind, name = raw, "raw", w.game_path
        else:
            data, kind = decode_resource(raw)
            name = _plain_name(w, res) if kind != "plain" else w.game_path
        out = os.path.join(args.out, *name.split("/"))
        os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
        with open(out, "wb") as f:
            f.write(data)
        written += 1
        print("%s <- %s (%s, %d bytes)" % (name, w.layer.label, kind, len(data)))
    print("%d file(s) written to %s" % (written, args.out))
    return 0 if written else 1


def _cmd_ls(fs, args):
    rows = fs.listdir(args.folder, args.pattern)
    if args.json:
        print(json.dumps([{"name": n, "layer": l} for n, l in rows], indent=1))
        return 0
    for n, l in rows:
        print("%-48s %s" % (n, l))
    print("%d name(s); the game's catalogues are not listed (a file only inside them is not found by a listing)"
          % len(rows))
    return 0


def _cmd_diff(fs, args):
    rows = fs.mod_diff()
    if args.json:
        print(json.dumps([{"path": r.request, "winner": w.as_dict() if w else None,
                           "hides": g.as_dict() if g else None,
                           "also_in": [h.as_dict() for h in r.shadowed if h is not g]} for r, w, g in rows],
                         indent=1))
        return 0
    new = sum(1 for _, _, g in rows if g is None)
    for res, w, g in rows:
        label = w.layer.label
        state = "new" if g is None else "overrides %s (%s%s)" % (g.game_path, g.layer.label,
                                                                   ", masked" if g.masked_by else "")
        print("%-56s %-22s %s" % (w.game_path, label, state))
        for h in res.shadowed:
            if h is not g and fs.is_mod_side(h.layer):
                print("%-56s %-22s shadowed by the line above" % ("", h.layer.label))
    print("%d file(s): %d override game files, %d new" % (len(rows), len(rows) - new, new))
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(prog="x3files.py", description=__doc__.split("\n\n")[0])
    ap.add_argument("game", help="the game folder (with addon\\ for AP, addon2\\ for FL)")
    ap.add_argument("--edition", choices=sorted(EDITIONS), help="ap or fl (needed when the folder holds both)")
    ap.add_argument("--mod", help="the mod folder (default <game>\\addon_mod, FL addon2_mod); the game's -mod")
    ap.add_argument("--overlay", help="a folder in the game folder's layout; the game's -overlay")
    ap.add_argument("--kc", help="a folder of KC objects (x3story.obj ...); the game's -kc")
    ap.add_argument("--mods", default="", help="mods-menu packages <data>\\mods\\<name>.cat, ';'-separated "
                    "(FL: in launcher order, the last wins; AP: one), or @registry for the launcher's selection")
    ap.add_argument("--lang", type=int, help="language id (default: the install's lang.dat, else 44)")
    ap.add_argument("--install", action="append", default=[], metavar="DIR",
                    help="a folder in the game folder's layout whose files count as copied into the game folder (a "
                    "vanilla-style install: loose files, fake patches <data>/NN.cat); repeatable, a later one wins")
    ap.add_argument("--json", action="store_true", help="machine-readable output (layers, which, ls, diff)")
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("layers", help="every layer in read order")
    p = sub.add_parser("which", help="which layer supplies a game path and which it shadows")
    p.add_argument("path")
    p.add_argument("--exact", action="store_true", help="the exact-name open instead of the resource read")
    p.add_argument("--ext", help="the extension preference, e.g. \"pck txt\" (default: by the path's extension)")
    p = sub.add_parser("extract", help="write the effective file(s) (.pck unpacked to the plain name)")
    p.add_argument("path", help="a game path or a glob (* ? [...] ; * also crosses folders)")
    p.add_argument("out")
    p.add_argument("--exact", action="store_true")
    p.add_argument("--ext")
    p.add_argument("--raw", action="store_true", help="the stored bytes, not unpacked")
    p = sub.add_parser("ls", help="a folder listing as the game's scripts see it")
    p.add_argument("folder")
    p.add_argument("pattern", nargs="?", default="*.*")
    sub.add_parser("diff", help="every file the mod folder, -overlay and -kc supply, and what each hides")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")  # member names the console's code page cannot show
    try:
        edition = args.edition or detect_edition(args.game)
        if args.mods == "@registry":
            mods = registry_mods(edition)
        else:
            mods = [m for m in args.mods.split(";") if m]
        fs = GameFS(args.game, edition, args.mod, args.overlay, args.kc, mods, args.lang, args.install)
    except ValueError as e:
        print("x3files:", e, file=sys.stderr)
        return 2
    return {"layers": _cmd_layers, "which": _cmd_which, "extract": _cmd_extract, "ls": _cmd_ls,
            "diff": _cmd_diff}[args.cmd](fs, args)


if __name__ == "__main__":
    sys.exit(main())
