#!/usr/bin/env python3
"""x3texts - the text pages of X3 remake (x3rw) as the game loads them, and a checker for a mod's text references.

Built on x3files.py (the same layers: game folder, catalogues, mods-menu package, mod folder, -overlay, an installed
mod). docs/texts_and_ids.md describes the rules; this tool implements them for one game folder and edition.

Command line (Python 3.8+, standard library only):

    x3texts.py GAME [--edition ap|fl] [--mod DIR] [--overlay DIR] [--kc DIR] [--mods NAMES|@registry] [--install DIR]
               [--lang N|all] [--load SPEC] [--add N,...] [--json]
               get PAGE ID          the string per language: which file defined it, what it shadows, a preview
               page PAGE            the page's ids and ranges per language, and the files that define them
               files                every text file number per language: the file the game reads, what it shadows
               check [--scope S]    every text reference of a mod (or of the stock game) that does not resolve;
                                    exit 1 when one does not

Load order (--load): the files the game imports, in order (in a language other than English each file number also
imports its English file NNNN-L044, and a text the language lacks is read in English; --no-english-fallback turns
that off). Default "game": the start-up set (AP 2,1,3,4,9500; FL
2,1,3,4+,9500, where 4+ is 0004, 0005, ... up to the first missing number), then every file number a script loads
(MSCI `load text`, Mission Director <load_text>, in script name order). "startup" is the start-up set alone; "all"
is every number a text file has; or a list "2,1,3,4+,9500". --add appends numbers.

Preview (get): {page,id} references expanded as the game does (a missing one reads =TextIDNotFound=), \\n as a line
break, the colour codes \\033<c> shown as tags: [lightgrey] (A) [blue] (B) [cyan] (C) [green] (G) [black] (K)
[magenta] (M) [orange] (O) [red] (R) [white] (W) [/] (X, back to the default colour) [yellow] (Y) [grey] (Z); any
other code as [esc <c>]. The stored string already has the (comments) removed and the escapes applied.

As a module:

    fs = x3files.GameFS(game, "fl")
    texts = Texts(fs, language=44)          # load order "game"
    texts.lookup(17, 2011), texts.entry(17, 2011).definitions
"""
import argparse
import json
import os
import re
import sys
import xml.etree.ElementTree as ET
import xml.parsers.expat

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import x3files  # noqa: E402

__all__ = ["Texts", "TextFile", "load_order", "fold_page", "unescape", "expand_references", "text_references",
           "preview", "collect_references", "text_languages"]

# the start-up text files, imported in this order (x3config's LoadText(2), then x3story's font set-up); "4+" = 0004,
# 0005, ... while the file exists in the current language
STARTUP = {"ap": "2,1,3,4,9500", "fl": "2,1,3,4+,9500"}
MAIN_TEXT_FILE = 1          # the languages that have it are the playable ones (check's default)
TEXT_FILE_MAX = 9999
ENGLISH = 44                # the language whose texts fill what another language lacks
MAX_EXPAND_DEPTH = 16       # a reference nested deeper stays as written
NOT_FOUND = b"=TextIDNotFound="  # what a {page,id} that does not resolve expands to
ESC = 0x1B
COLOUR_TAGS = {"A": "lightgrey", "B": "blue", "C": "cyan", "G": "green", "K": "black", "M": "magenta",
               "O": "orange", "R": "red", "W": "white", "X": "/", "Y": "yellow", "Z": "grey"}
TYPE_NAME_PAGE = 17         # type names (nameTextId >= 1000) and their descriptions (nameTextId + 1)
TYPE_NAME_PAGE_LOW = 35     # the engine's names below id 1000
TYPE_NAME_LOW_LIMIT = 1000
INT32_MIN, INT32_MAX = -2 ** 31, 2 ** 31 - 1

# MSCI: script code line = [command id, parameters...]; command 3 is a commented-out line. A parameter takes one slot
# (R: a return variable, S: a script name) or two (V: data type, value; type 4 is an integer constant, type 5 a
# string). Per command: the parameter kinds up to the last text parameter, and the (page, id) parameter pairs.
MSCI_COMMENTED = 3
MSCI_EXPRESSION = 104       # [104, result variable, token count, (type, value)...]: `$x = 9998` has one token
MSCI_LOAD_TEXT = 151
MSCI_INT = 4
MSCI_VARIABLE = 131074      # a script variable: (131074, its index)
MSCI_TEXT_COMMANDS = {
    126: ("RVV", ((1, 2),), "read text"),
    150: ("RVV", ((1, 2),), "sprintf"),
    406: ("VVVV", ((2, 3),), "write to log file printf"),
    1042: ("RVV", ((1, 2),), "speak text"),
    1393: ("VVSVV", ((3, 4),), "add wing additional ship command"),
    1398: ("VVSVV", ((3, 4),), "add wing additional ship command"),
    1531: ("VVVVV", ((1, 2), (3, 4)), "add encyclopedia custom article"),
    1532: ("VVVVV", ((1, 2), (3, 4)), "add encyclopedia custom article"),
    1533: ("VVVVV", ((1, 2), (3, 4)), "add encyclopedia custom article"),
    1534: ("VVVVV", ((1, 2), (3, 4)), "add encyclopedia custom article"),
    1598: ("SVV", ((1, 2),), "add script options"),
    1601: ("RVV", ((1, 2),), "register hotkey"),
    1603: ("RVV", ((1, 2),), "register hotkey"),
    1608: ("SVVVV", ((1, 2), (3, 4)), "add player graph"),
    1610: ("VSVVVV", ((2, 3), (4, 5)), "add class graph"),
    1612: ("VSVVVV", ((2, 3), (4, 5)), "add object graph"),
}
MSCI_TEXT_COMMANDS_BY_EDITION = {
    "ap": {403: ("VV", ((0, 1),), "write to player logbook printf")},
    "fl": {
        403: ("VVV", ((1, 2),), "write to player logbook printf"),
        1884: ("VVV", ((1, 2),), "set menu line option"),
        2020: ("VVV", ((1, 2),), "set trade skill rank"),
        2021: ("VVV", ((1, 2),), "set fight skill rank"),
        2341: ("VVVVV", ((1, 2), (3, 4)), "add encyclopedia custom article"),
        2351: ("RSVVV", ((3, 4),), "register hotkey event script"),
        2352: ("RSVVV", ((3, 4),), "register hotkey"),
        2689: ("SVVVV", ((1, 2), (3, 4)), "add player graph"),
        2691: ("VSVVVV", ((2, 3), (4, 5)), "add object graph"),
        2705: ("VVVV", ((2, 3),), "add player money"),
        2706: ("VVVV", ((2, 3),), "remove player money"),
        2737: ("VVVVV", ((3, 4),), "add money"),
        2738: ("VVVVV", ((3, 4),), "remove money"),
        2813: ("VVVVVVV", ((1, 2), (3, 4), (5, 6)), "add encyclopedia custom article"),
        2816: ("VV", ((0, 1),), "register message automatic hyperlink"),
        2820: ("VVV", ((1, 2),), "pedia ware override"),
        2849: ("SVV", ((1, 2),), "add script global command"),
        3108: ("VVV", ((1, 2),), "add sector music"),
        3145: ("VVVVV", ((3, 4),), "add object context entry"),
        3226: ("VVV", ((1, 2),), "add script selection option"),
    },
}
# Mission Director: attribute pairs (page, id) on one element; <load_text fileid>; {page,id} in any attribute or text
MD_TEXT_PAIRS = (("pageid", "textid"), ("pageid", "titleid"), ("group_page_id", "group_text_id"),
                 ("transactionpage", "transactionid"))
MD_REFERENCE = re.compile(r"\{\s*(\d+)\s*,\s*(\d+)\s*\}")
TYPE_TABLES = ("TBullets", "TBackgrounds", "TSuns", "TPlanets", "TDocks", "TFactories", "TCockpits", "TLaser",
               "TShields", "TMissiles", "TWareE", "TWareN", "TWareB", "TWareF", "TWareM", "TWareT", "TAsteroids",
               "TGates", "TSpecial", "TShips", "TDebris", "TDocksWrecks", "TFactoriesWrecks", "TShipsWrecks")
TYPE_NAME_COLUMN = 6


def atol(text):
    """The C library's atol on a 32-bit long: leading blanks, a sign, digits; 0 when there is no number."""
    m = re.match(r"[ \t\n\v\f\r]*([+-]?\d+)", text or "")
    if not m:
        return 0
    return max(INT32_MIN, min(INT32_MAX, int(m.group(1))))


def fold_page(raw, edition):
    """The page a <page id> of a text file stands for: 300001.. variants fold onto the low pages."""
    p = raw
    if edition == "fl":
        if 390001 <= p <= 399999:
            p -= 390000
        if 380001 <= p <= 389999:
            p -= 380000
        elif 350001 <= p <= 379999:
            p -= 350000
        elif 300001 <= p <= 349999:
            p -= 300000
        return p
    if 380001 <= p <= 399999:
        return p - 380000
    if 350001 <= p <= 379999:
        return p - 350000
    if 300000 < p < 350000:
        return p - 300000
    return p


def unescape(content):
    """A <t> element's content (UTF-8 bytes) as the game stores it: (...) removed, a line break as a space, the
    escapes \\n \\t \\r \\b, octal \\NNN and \\x = x; the stored string ends at the first NUL."""
    out = bytearray()
    comment = False
    i = 0
    n = len(content)
    while i < n:
        c = content[i]
        if c == 0x5C:  # backslash
            c = content[i + 1] if i + 1 < n else 0
            i += 1
            if c == 0x6E:
                emit = 10
            elif c == 0x62:
                emit = 8
            elif c == 0x74:
                emit = 9
            elif c == 0x72:
                emit = 13
            elif 0x30 <= c <= 0x37:
                value = 0
                while c <= 0x37:
                    value = value * 8 + c - 0x30
                    i += 1
                    c = content[i] if i < n else 0
                    if c < 0x30:
                        break
                if not comment:
                    out.append(value & 0xFF)
                continue
            else:
                emit = c
            i += 1
        elif c == 0x0A:
            i += 1
            if not comment:
                out.append(0x20)
            continue
        elif c == 0x28:
            comment = True
            i += 1
            continue
        elif c == 0x29:
            comment = False
            i += 1
            continue
        else:
            emit = c
            i += 1
        if not comment:
            out.append(emit)
    z = out.find(0)
    return bytes(out if z < 0 else out[:z])


def _match_brace(s, open_at):
    depth = 1
    for i in range(open_at + 1, len(s)):
        if s[i] == 0x7B:
            depth += 1
        elif s[i] == 0x7D:
            depth -= 1
        if depth == 0:
            return i
    return -1


def _brace_groups(s):
    """The game's scan of a string for {page,id}: yields (open, close, page, id or None when not a reference)."""
    pos = s.find(b"{")
    if pos < 0:
        return
    close = _match_brace(s, pos)
    while pos >= 0 and close >= 0:
        comma = s.find(b",", pos + 1)
        ref = None
        if 0 <= comma < close and chr(s[pos + 1]).isdigit() and comma + 1 < len(s) and chr(s[comma + 1]).isdigit():
            page = atol(s[pos + 1:comma].decode("latin-1"))
            tid = atol(s[comma + 1:close].decode("latin-1"))
            if page != 0:
                ref = (page, tid)
        yield pos, close, ref
        pos = s.find(b"{", close + 1)
        if pos >= 0:
            close = _match_brace(s, pos)


def text_references(s, strict=True):
    """The {page,id} references the game expands in a stored string (outermost level). strict: only groups that are
    exactly {digits,digits}; a longer group such as {1,1,{1,2,8}} is structured data a script parses (the stock
    sector and map pages), which the game would also expand but never shows."""
    out = []
    for pos, close, ref in _brace_groups(s):
        if ref is not None and (not strict or re.fullmatch(rb"\{\d+,\d+\}", s[pos:close + 1])):
            out.append(ref)
    return out


def expand_references(s, lookup, depth=0):
    """The game's expansion of {page,id} (recursive up to MAX_EXPAND_DEPTH); lookup(page, id) -> bytes or None."""
    if s is None:
        return b""
    out = bytearray()
    copied = 0
    for pos, close, ref in _brace_groups(s):
        if ref is not None and depth < MAX_EXPAND_DEPTH:
            inner = lookup(*ref)
            out += s[copied:pos]
            out += expand_references(inner if inner is not None else NOT_FOUND, lookup, depth + 1)
        else:
            out += s[copied:close + 1]
        copied = close + 1
    return bytes(out + s[copied:])


def preview(s, lookup=None):
    """The string as the player reads it: references expanded, colour codes as tags, control characters visible."""
    if lookup is not None:
        s = expand_references(s, lookup)
    text = s.decode("utf-8", "replace")
    out = []
    i = 0
    while i < len(text):
        c = text[i]
        if ord(c) == ESC and i + 1 < len(text):
            code = text[i + 1]
            out.append("[%s]" % COLOUR_TAGS[code] if code in COLOUR_TAGS else "[esc %s]" % code)
            i += 2
            continue
        if c in "\n\t":
            out.append(c)
        elif ord(c) < 0x20:
            out.append("\\x%02x" % ord(c))
        else:
            out.append(c)
        i += 1
    return "".join(out)


def shown(s):
    """A stored string on one line, escapes visible (\\n, \\t, \\033 ...)."""
    text = s.decode("utf-8", "replace")
    return "".join({"\n": "\\n", "\t": "\\t", "\r": "\\r", "\\": "\\\\"}.get(c, "\\%03o" % ord(c) if ord(c) < 0x20
                                                                            else c) for c in text)


# ---------------------------------------------------------------------------------------------------------------------
def _local(tag):
    return tag.rsplit("}", 1)[-1].lower() if isinstance(tag, str) else ""


class TextFile:
    """One text file as the game imports it: its <language id> and its pages; or why it imports nothing."""

    def __init__(self, number, hit, edition):
        self.number = number
        self.hit = hit
        self.language = 0       # the <language id> the texts are stored under (0: none)
        self.pages = []         # [(page as written, folded page, [(id, stored bytes, raw content)])] in file order
        self.error = ""
        data = hit.read()
        z = data.find(b"\0")    # the import reads the resource up to its first NUL
        if z >= 0:
            data = data[:z]
        try:
            root = ET.fromstring(data)
        except ET.ParseError as e:
            self.error = "not XML (%s): the game imports nothing from it" % e
            return
        if _local(root.tag) != "language":
            self.error = "the root element is <%s>, not <language>: nothing imported" % _local(root.tag)
            return
        lang = root.get("id")
        if lang is None or atol(lang) <= 0:
            self.error = "<language> has no id > 0: nothing imported"
            return
        self.language = atol(lang)
        for page in root:
            if _local(page.tag) != "page":
                continue
            raw = atol(page.get("id"))
            entries = []
            for t in page:
                if _local(t.tag) != "t":
                    continue
                content = "".join(t.itertext())
                entries.append((atol(t.get("id")), unescape(content.encode("utf-8")), content))
            self.pages.append((raw, fold_page(raw, edition), entries))

    @property
    def label(self):
        return "%04d %s (%s)" % (self.number, self.hit.game_path, self.hit.layer.label)

    def as_dict(self):
        d = {"number": self.number, "path": self.hit.game_path, "layer": self.hit.layer.label,
             "source": self.hit.source, "language": self.language}
        if self.error:
            d["error"] = self.error
        return d


class Definition:
    """One <t> of a loaded file: the file (index in the load order), the stored string, the raw content."""
    __slots__ = ("file", "text", "raw", "in_batch_duplicate")

    def __init__(self, file, text, raw):
        self.file = file
        self.text = text
        self.raw = raw
        self.in_batch_duplicate = False


class Entry:
    """A page and id: the definition the game finds, and every definition in load order."""
    __slots__ = ("winner", "definitions")

    def __init__(self):
        self.winner = None
        self.definitions = []


def text_numbers(fs):
    """Every text file number and every language id that any layer's <data>/t holds (names NNNN*.*)."""
    numbers, languages = set(), set()
    pre = fs.data + "/t"
    for layer in fs.layers:
        for gp, _ in fs.iter_layer(layer, pre):
            base = gp.rsplit("/", 1)[-1]
            if len(base) >= 4 and base[0].isdigit() and base[3].isdigit():
                numbers.add(atol(base[:4]))
                m = re.search(r"-l(\d)", base, re.I)
                if m:
                    languages.add(atol(base[m.start() + 2:]))
    return sorted(numbers), sorted(languages)


def text_languages(fs):
    """The playable languages: those in which the main text file 0001 resolves."""
    _, languages = text_numbers(fs)
    return [l for l in languages if resolve_text(fs, MAIN_TEXT_FILE, l).winner]


def resolve_text(fs, number, language):
    """The game's read of text file `number` in `language`: <data>/t/NNNN-L<lang> before NNNN, pck before xml."""
    return fs.resolve("%s/t/%04d.xml" % (fs.data, number), language=language)


def resolve_english(fs, number):
    """The English file the game imports beside text file `number` in another language: NNNN-L044 only (the
    language-neutral NNNN does not answer this read)."""
    res = fs.resolve("%s/t/%04d-L%03d.xml" % (fs.data, number, ENGLISH))
    res.hits = [h for h in res.hits if re.search(r"-l%03d\.[^/]*$" % ENGLISH, h.game_path.lower())]
    return res


def file_exists(fs, number, language, english_fallback=True):
    """Does LoadText find text file `number` (the player's language, or the English file beside it)?"""
    if resolve_text(fs, number, language).winner:
        return True
    return english_fallback and language != ENGLISH and bool(resolve_english(fs, number).winner)


def load_order(fs, spec, language, script_loads=(), add=(), english_fallback=True):
    """The text file numbers the game imports in `language`, in order (see --load)."""
    spec = spec or "game"
    if spec == "all":
        out = text_numbers(fs)[0]
    else:
        base = STARTUP[fs.edition] if spec in ("game", "startup") else spec
        out = []
        for part in [p.strip() for p in base.split(",") if p.strip()]:
            if part.endswith("+"):
                n = atol(part[:-1])
                while n <= TEXT_FILE_MAX and file_exists(fs, n, language, english_fallback):
                    out.append(n)
                    n += 1
            else:
                out.append(atol(part))
        if spec == "game":
            out += [n for n in script_loads if n not in out]
    return out + [n for n in add if n not in out]


_PARSED = {}  # (source, number, edition) -> TextFile: one parse per file, shared between languages


def read_text_file(hit, number, edition):
    key = (hit.source, number, edition)
    if key not in _PARSED:
        _PARSED[key] = TextFile(number, hit, edition)
    return _PARSED[key]


class Texts:
    """The text tables after the game imports the files of a load order for a player's language: that language's
    table and, in another language, the English one that fills what it lacks (english_fallback, x3rw since the
    texts fix; False models the plain import of the stock game)."""

    def __init__(self, fs, language, order=None, script_loads=(), add=(), english_fallback=True):
        self.fs = fs
        self.edition = fs.edition
        self.language = language
        self.fallback = english_fallback and language != ENGLISH
        self.order = order if order is not None else load_order(fs, "game", language, script_loads, add,
                                                                english_fallback)
        self.loaded = []    # per import, in order: (number, Resolution, TextFile or None)
        self.slots = {language: {}}  # language -> page -> {id -> Entry}
        if self.fallback:
            self.slots[ENGLISH] = {}
        self.pages = self.slots[language]  # the player's language
        self.elsewhere = {}  # (page, id) -> [file index] of loaded files that hold it under another language id
        for number in self.order:
            self._import(number, resolve_text(fs, number, language))
            if self.fallback:
                self._import(number, resolve_english(fs, number))

    def _import(self, number, res):
        tf = self.parse(res.winner, number) if res.winner else None
        self.loaded.append((number, res, tf))
        if tf is None or tf.error:
            return
        index = len(self.loaded) - 1
        for _, page, entries in tf.pages:
            if page == 0:
                continue  # stored under the page table's empty key: never found
            if tf.language not in self.slots:
                for tid, _, _ in entries:
                    self.elsewhere.setdefault((page, tid), []).append(index)
                continue
            table = self.slots[tf.language].setdefault(page, {})
            new = {}
            for tid, text, raw in entries:
                d = Definition(index, text, raw)
                e = table.get(tid)
                if e is not None and tid not in new:
                    e.definitions.append(d)
                    e.winner = d
                    continue
                if e is None:
                    e = table[tid] = Entry()
                    e.winner = d
                    new[tid] = e
                else:
                    # the same id twice in one <page> with no earlier text: the game keeps both entries and a
                    # lookup finds one of them (the first one until a later file replaces one of them)
                    d.in_batch_duplicate = True
                e.definitions.append(d)

    def parse(self, hit, number):
        return read_text_file(hit, number, self.edition)

    def entry(self, page, tid):
        """The entry a lookup finds: the player's language, else (fallback) English."""
        e = self.pages.get(page, {}).get(tid)
        if e is None and self.fallback:
            e = self.slots[ENGLISH].get(page, {}).get(tid)
        return e

    def is_fallback(self, page, tid):
        return self.fallback and self.pages.get(page, {}).get(tid) is None and self.entry(page, tid) is not None

    def lookup(self, page, tid):
        e = self.entry(page, tid)
        return e.winner.text if e else None

    def file_of(self, d):
        return self.loaded[d.file][2]

    def why_missing(self, page, tid):
        """Why (page, id) does not resolve in this language: a list of sentences."""
        out = []
        ids = self.pages.get(page)
        if ids:
            keys = sorted(ids)
            out.append("page %d is loaded (%d ids, %d..%d) but has no id %d" % (page, len(keys), keys[0], keys[-1],
                                                                                  tid))
        else:
            out.append("page %d is not loaded in language %d by the files of the load order" % (page, self.language))
        for i in self.elsewhere.get((page, tid), []):
            tf = self.loaded[i][2]
            out.append("%s has it, but under <language id=\"%d\">" % (tf.label, tf.language))
        return out

    def not_loaded_holders(self, page, tid, numbers):
        """Text files outside the load order that would supply (page, id) in this language."""
        out = []
        for n in numbers:
            if n in self.order:
                continue
            res = resolve_text(self.fs, n, self.language)
            if not res.winner:
                continue
            tf = self.parse(res.winner, n)
            if tf.error or tf.language != self.language:
                continue
            if any(p == page and any(t == tid for t, _, _ in entries) for _, p, entries in tf.pages):
                out.append(tf)
        return out


# ---------------------------------------------------------------------------------------------------------------------
# origins: who supplies a file
def origin(fs, layer):
    """'mod' (mod folder, -overlay, -kc, an installed folder, a mods-menu package), 'x3rw' (x3rw's own package) or
    'stock' (the game's files)."""
    if layer.kind == "mod-cat" and layer.catalogue.marker is not None:
        return "x3rw"
    if fs.is_mod_side(layer) or layer.role == "mods-menu":
        return "mod"
    return "stock"


class Reference:
    __slots__ = ("page", "id", "kind", "where", "origin")

    def __init__(self, page, tid, kind, where, orig):
        self.page = page
        self.id = tid
        self.kind = kind
        self.where = where
        self.origin = orig

    def as_dict(self):
        return {"page": self.page, "id": self.id, "kind": self.kind, "where": self.where, "origin": self.origin}


def _sval(el):
    t = el.get("type")
    if t == "array":
        return [_sval(c) for c in el]
    if t == "int":
        return atol(el.get("val"))
    if t == "string":
        return el.get("val") or ""
    return None


def _codearray(raw):
    """The MSCI script's code array (the <codearray> outside CDATA and comments), or None."""
    for m in re.finditer(rb"<!\[CDATA\[.*?\]\]>|<!--.*?-->|<codearray>(.*?)</codearray>", raw, re.S):
        if m.group(1) is not None:
            try:
                return _sval(ET.fromstring(m.group(1).strip()))
            except ET.ParseError:
                return None
    return None


def _msci_slot(kinds, n):
    """The slot (in the code line) of parameter n: one slot per R/S before it, two per V; +1 for the command id."""
    return 1 + sum(1 if k in "RS" else 2 for k in kinds[:n])


def scan_scripts(fs):
    """MSCI scripts the game loads: (references, [(file number, where)] of `load text`, notes)."""
    commands = dict(MSCI_TEXT_COMMANDS)
    commands.update(MSCI_TEXT_COMMANDS_BY_EDITION[fs.edition])
    refs, loads, notes = [], [], []
    folder = fs.data + "/scripts"
    for name, _ in fs.listdir(folder):
        if not name.lower().endswith((".xml", ".pck")):
            continue
        res = fs.resolve(folder + "/" + name)
        if not res.winner:
            continue
        raw = res.winner.read()
        orig = origin(fs, res.winner.layer)
        if b"codearray" not in raw:
            continue
        code = _codearray(raw)
        if not code or len(code) < 7 or not isinstance(code[6], list):
            notes.append("%s: no readable code array" % name)
            continue
        script = code[0] if isinstance(code[0], str) else name
        known = {}  # variable index -> the integer constant last assigned to it (`$x = 9998`), in code order

        def value(line, slot):
            """An integer parameter: a constant, or a variable whose last assignment above is a constant."""
            if slot + 1 >= len(line):
                return None
            if line[slot] == MSCI_INT and isinstance(line[slot + 1], int):
                return line[slot + 1]
            if line[slot] == MSCI_VARIABLE:
                return known.get(line[slot + 1])
            return None

        for n, line in enumerate(code[6], 1):
            if not isinstance(line, list) or not line or line[0] == MSCI_COMMENTED:
                continue
            where = "script %s (%s), code line %d" % (script, res.winner.layer.label, n)
            cid = line[0]
            if cid == MSCI_EXPRESSION and len(line) >= 3 and isinstance(line[1], int) and line[1] >= 0:
                constant = len(line) >= 5 and line[2] == 1 and line[3] == MSCI_INT and isinstance(line[4], int)
                if constant:
                    known[line[1]] = line[4]
                else:
                    known.pop(line[1], None)
            if cid == MSCI_LOAD_TEXT:
                number = value(line, 1)
                if number is not None:
                    loads.append((number, where))
            spec = commands.get(cid)
            if spec:
                kinds, pairs, what = spec
                for pn, idn in pairs:
                    page, tid = value(line, _msci_slot(kinds, pn)), value(line, _msci_slot(kinds, idn))
                    if page is not None and tid is not None and page > 0:
                        refs.append(Reference(page, tid, "MSCI " + what, where, orig))
            for v in line[1:]:
                if isinstance(v, str) and "{" in v:
                    for page, tid in text_references(v.encode("utf-8")):
                        refs.append(Reference(page, tid, "MSCI string", where, orig))
    return refs, loads, notes


def director_files(fs):
    """Mission Director files the game loads: [(name, Resolution)] from mdfiles.txt and the folder listing."""
    folder = fs.data + "/director"
    out = {}
    res = fs.resolve(folder + "/mdfiles.txt")
    if res.winner:
        for line in res.winner.read().decode("latin-1").splitlines():
            name = line.strip()
            if name:
                r = fs.resolve(folder + "/" + name + ".xml")
                if r.winner:
                    out.setdefault(name.lower(), (name, r))
    for name, _ in fs.listdir(folder):
        stem, ext = os.path.splitext(name)
        if ext.lower() not in (".xml", ".pck") or stem.lower() == "mdfiles":
            continue
        r = fs.resolve(folder + "/" + name)
        if r.winner:
            out.setdefault(stem.lower(), (stem, r))
    return [out[k] for k in sorted(out)]


def scan_director(fs):
    """Mission Director files: (references, [(file number, where)] of <load_text>, notes)."""
    refs, loads, notes = [], [], []
    for name, res in director_files(fs):
        orig = origin(fs, res.winner.layer)
        data = res.winner.read()
        p = xml.parsers.expat.ParserCreate()
        label = "director %s (%s)" % (name, res.winner.layer.label)

        def start(tag, attrs, p=p, label=label, orig=orig):
            line = p.CurrentLineNumber
            where = "%s, line %d <%s>" % (label, line, tag)
            low = {k.lower(): v for k, v in attrs.items()}
            if tag.lower() == "load_text" and re.fullmatch(r"\s*\d+\s*", low.get("fileid", "")):
                loads.append((int(low["fileid"]), where))
            for pk, ik in MD_TEXT_PAIRS:
                if re.fullmatch(r"\s*\d+\s*", low.get(pk, "")) and re.fullmatch(r"\s*\d+\s*", low.get(ik, "")):
                    if int(low[pk]) > 0:
                        refs.append(Reference(int(low[pk]), int(low[ik]), "MD %s %s/%s" % (tag, pk, ik), where, orig))
            for k, v in attrs.items():
                for m in MD_REFERENCE.finditer(v):
                    refs.append(Reference(int(m.group(1)), int(m.group(2)), "MD {page,id} in %s=" % k, where, orig))

        def chars(text, p=p, label=label, orig=orig):
            for m in MD_REFERENCE.finditer(text):
                refs.append(Reference(int(m.group(1)), int(m.group(2)), "MD {page,id} in text",
                                      "%s, line %d" % (label, p.CurrentLineNumber), orig))

        p.StartElementHandler = start
        p.CharacterDataHandler = chars
        try:
            p.Parse(data, True)
        except xml.parsers.expat.ExpatError as e:
            notes.append("%s: not XML (%s); the director does not load it" % (label, e))
    return refs, loads, notes


def scan_types(fs):
    """Type files' name texts (nameTextId: page 17 from id 1000, page 35 below) and descriptions (nameTextId + 1 on
    page 17, read by the scripts): references."""
    refs = []
    for table in TYPE_TABLES:
        res = fs.resolve("%s/types/%s.txt" % (fs.data, table))
        if not res.winner:
            continue
        orig = origin(fs, res.winner.layer)
        text = res.winner.read().decode("latin-1")
        row = -1
        for line in text.splitlines():
            line = line.split("/", 1)[0]
            values = [v.strip() for v in line.split(";")]
            if len(values) < 3:
                continue
            if row < 0:  # the header: version;count;
                row = 0
                if len(values) <= 3:
                    continue
            if len(values) <= TYPE_NAME_COLUMN + 1:
                continue
            name_id = atol(values[TYPE_NAME_COLUMN])
            id_string = next((v for v in reversed(values) if v), "")
            where = "%s (%s) row %d %s" % (table, res.winner.layer.label, row, id_string)
            row += 1
            if name_id <= 0:
                continue
            page = TYPE_NAME_PAGE if name_id >= TYPE_NAME_LOW_LIMIT else TYPE_NAME_PAGE_LOW
            refs.append(Reference(page, name_id, "type name", where, orig))
            refs.append(Reference(TYPE_NAME_PAGE, name_id + 1, "type description", where, orig))
    return refs


def collect_references(fs):
    """Every text reference of the files the game loads: (references, script loads [(number, where)], notes)."""
    r1, l1, n1 = scan_scripts(fs)
    r2, l2, n2 = scan_director(fs)
    return r1 + r2 + scan_types(fs), l1 + l2, n1 + n2


def script_load_numbers(loads):
    out = []
    for n, _ in loads:
        if 0 < n <= TEXT_FILE_MAX and n not in out:
            out.append(n)
    return out


# ---------------------------------------------------------------------------------------------------------------------
def _languages(fs, spec, default_playable=False):
    if spec is None:
        return text_languages(fs) if default_playable else [fs.language]
    if spec == "all":
        return text_numbers(fs)[1]
    return [atol(x) for x in spec.split(",") if x.strip()]


def _print(*a):
    print(*a)


def _build(fs, args, lang, script_loads):
    add = [atol(x) for x in (args.add or "").split(",") if x.strip()]
    fb = not args.no_english_fallback
    order = load_order(fs, args.load, lang, script_loads, add, fb)
    return Texts(fs, lang, order, english_fallback=fb)


def _script_loads(fs, args):
    """The text file numbers the scripts and director files load (only for the load order 'game')."""
    if args.load not in (None, "game"):
        return []
    return script_load_numbers(_quick_loads(fs))


def _quick_loads(fs):
    """`load text` and <load_text> of the loaded scripts and director files (no reference scan)."""
    _, l1, _ = scan_scripts(fs)
    loads = list(l1)
    for name, res in director_files(fs):
        data = res.winner.read()
        if b"load_text" not in data:
            continue
        for m in re.finditer(rb"<load_text\b[^>]*\bfileid\s*=\s*\"\s*(\d+)\s*\"", data):
            loads.append((int(m.group(1)), "director %s (%s)" % (name, res.winner.layer.label)))
    return loads


def cmd_get(fs, args):
    numbers = text_numbers(fs)[0]
    script_loads = _script_loads(fs, args)
    out = []
    status = 0
    for lang in _languages(fs, args.lang):
        t = _build(fs, args, lang, script_loads)
        e = t.entry(args.page, args.id)
        d = {"page": args.page, "id": args.id, "language": lang, "load_order": t.order}
        if e is None:
            status = 1
            d["string"] = None
            d["shown_as"] = "ReadText%d-%d" % (args.page, args.id)
            d["why"] = t.why_missing(args.page, args.id)
            d["not_loaded_files_with_it"] = [tf.as_dict() for tf in t.not_loaded_holders(args.page, args.id, numbers)]
        else:
            w = e.winner
            d["string"] = w.text.decode("utf-8", "replace")
            d["raw"] = w.raw
            d["defined_by"] = t.file_of(w).as_dict()
            d["shadows"] = [dict(t.file_of(x).as_dict(), string=x.text.decode("utf-8", "replace"))
                            for x in e.definitions if x is not w]
            if t.is_fallback(args.page, args.id):
                d["english_fallback"] = True
            dup = next((x for x in e.definitions if x.in_batch_duplicate), None)
            if dup is not None:
                d["note"] = ("the id appears more than once in one <page> of %s: the game keeps every copy and which "
                             "one it finds is not predictable" % t.file_of(dup).label)
            d["preview"] = preview(w.text, t.lookup)
            d["references"] = [{"page": p, "id": i, "resolves": t.lookup(p, i) is not None}
                               for p, i in text_references(w.text, strict=False)]
        out.append(d)
    if args.json:
        print(json.dumps(out, indent=1, ensure_ascii=False))
        return status
    for d in out:
        _print("text %d,%d  language %03d  (%s; load order %s)" % (d["page"], d["id"], d["language"],
                                                                   fs.edition.upper(),
                                                                   ",".join("%d" % n for n in d["load_order"])))
        if d["string"] is None:
            _print("  string:  %s  (unresolved)" % d["shown_as"])
            for w in d["why"]:
                _print("  why:     " + w)
            for f in d["not_loaded_files_with_it"]:
                _print("  file %04d %s (%s) has it, but nothing loads that file" % (f["number"], f["path"],
                                                                                      f["layer"]))
            continue
        _print("  string:  \"%s\"" % shown(d["string"].encode("utf-8")))
        if d["raw"] != d["string"]:
            _print("  raw:     \"%s\"" % d["raw"].replace("\n", "\\n"))
        f = d["defined_by"]
        _print("  from:    %04d %s (%s), <language id=%d>%s" % (f["number"], f["path"], f["layer"], f["language"],
                                                              "  (English: the player's language lacks it)"
                                                              if d.get("english_fallback") else ""))
        for s in d["shadows"]:
            _print("  shadows: %04d %s (%s): \"%s\"" % (s["number"], s["path"], s["layer"],
                                                         shown(s["string"].encode("utf-8"))))
        if d.get("note"):
            _print("  note:    " + d["note"])
        for r in d["references"]:
            if not r["resolves"]:
                _print("  missing: {%d,%d} does not resolve (shows =TextIDNotFound=)" % (r["page"], r["id"]))
        _print("  preview:")
        for line in d["preview"].split("\n"):
            _print("    " + line)
    return status


def _ranges(ids):
    out = []
    i = 0
    while i < len(ids):
        j = i
        while j + 1 < len(ids) and ids[j + 1] == ids[j] + 1:
            j += 1
        out.append("%d" % ids[i] if i == j else "%d-%d" % (ids[i], ids[j]))
        i = j + 1
    return out


def cmd_page(fs, args):
    script_loads = _script_loads(fs, args)
    out = []
    status = 0
    for lang in _languages(fs, args.lang):
        t = _build(fs, args, lang, script_loads)
        ids = t.pages.get(args.page, {})
        keys = sorted(ids)
        files = {}
        for e in ids.values():
            tf = t.file_of(e.winner)
            files[tf.label] = files.get(tf.label, 0) + 1
        d = {"page": args.page, "language": lang, "count": len(keys), "ranges": _ranges(keys),
             "winning_files": files}
        if args.json:
            d["ids"] = keys
        if not keys:
            status = 1
        out.append(d)
    if args.json:
        print(json.dumps(out, indent=1, ensure_ascii=False))
        return status
    for d in out:
        if not d["count"]:
            _print("page %d L%03d: not loaded" % (d["page"], d["language"]))
            continue
        _print("page %d L%03d: %d ids, first %s, last %s" % (d["page"], d["language"], d["count"],
                                                             d["ranges"][0].split("-")[0],
                                                             d["ranges"][-1].split("-")[-1]))
        _print("  ids: " + " ".join(d["ranges"]))
        for label, n in sorted(d["winning_files"].items()):
            _print("  %5d from %s" % (n, label))
    return status


def cmd_files(fs, args):
    numbers, _ = text_numbers(fs)
    script_loads = _script_loads(fs, args)
    rows = []
    for lang in _languages(fs, args.lang or "all"):
        order = load_order(fs, args.load, lang, script_loads, [atol(x) for x in (args.add or "").split(",") if x],
                           not args.no_english_fallback)
        for n in numbers:
            res = resolve_text(fs, n, lang)
            w = res.winner
            row = {"number": n, "language": lang, "loaded": n in order,
                   "read": w.as_dict() if w else None, "shadowed": [h.as_dict() for h in res.shadowed]}
            if w:
                tf = read_text_file(w, n, fs.edition)
                row["language_id"] = tf.language
                row["pages"] = len(tf.pages)
                if tf.error:
                    row["error"] = tf.error
            rows.append(row)
    if args.json:
        print(json.dumps(rows, indent=1, ensure_ascii=False))
        return 0
    for r in rows:
        w = r["read"]
        if not w:
            _print("%04d L%03d -" % (r["number"], r["language"]))
            continue
        extra = "" if r["loaded"] else "  [not in the load order]"
        if r.get("error"):
            extra += "  [%s]" % r["error"]
        elif r.get("language_id") != r["language"]:
            extra += "  [<language id=%d>]" % r.get("language_id", 0)
        _print("%04d L%03d %s (%s)  %d page(s)%s" % (r["number"], r["language"], w["path"], w["layer"],
                                                    r.get("pages", 0), extra))
        for h in r["shadowed"]:
            _print("     shadowed %s (%s)" % (h["path"], h["layer"]))
    return 0


# ---------------------------------------------------------------------------------------------------------------------
def check(fs, languages, scopes, load=None, add=(), english_fallback=True):
    """The checker (see `check` in --help): a dict of findings."""
    refs, loads, notes = collect_references(fs)
    script_loads = script_load_numbers(loads) if load in (None, "game") else []
    numbers = text_numbers(fs)[0]
    result = {"edition": fs.edition, "languages": languages, "scopes": sorted(scopes), "notes": notes,
              "script_loads": [{"number": n, "where": w} for n, w in loads],
              "unresolved": [], "text_files": [], "missing_translations": [], "duplicates": [], "overwrites": [],
              "counts": {}}
    by_lang = {}
    for lang in languages:
        by_lang[lang] = Texts(fs, lang, load_order(fs, load, lang, script_loads, add, english_fallback),
                              english_fallback=english_fallback)
    # text references of the loaded files' own texts, per language
    text_refs = []
    for lang, t in by_lang.items():
        for page, ids in t.pages.items():
            for tid, e in ids.items():
                w = e.winner
                tf = t.file_of(w)
                for p, i in text_references(w.text):
                    text_refs.append((lang, Reference(p, i, "{page,id} in a text", "%s page %d id %d" % (
                        tf.label, page, tid), origin(fs, tf.hit.layer))))
    # unresolved references, grouped by (page, id, kind, where)
    grouped = {}
    counts = {}
    for lang, t in by_lang.items():
        for r in refs:
            if t.lookup(r.page, r.id) is None:
                grouped.setdefault((r.origin, r.page, r.id, r.kind, r.where), []).append(lang)
        for l2, r in text_refs:
            if l2 == lang and t.lookup(r.page, r.id) is None:
                grouped.setdefault((r.origin, r.page, r.id, r.kind, r.where), []).append(lang)
    for (orig, page, tid, kind, where), langs in sorted(grouped.items(), key=lambda x: (x[0][0], x[0][1], x[0][2],
                                                                                        x[0][4])):
        counts[orig] = counts.get(orig, 0) + 1
        if orig not in scopes:
            continue
        t = by_lang[langs[0]]
        why = t.why_missing(page, tid)
        holders = t.not_loaded_holders(page, tid, numbers)
        why += ["file %s has it, but nothing loads that file" % tf.label for tf in holders]
        result["unresolved"].append({"origin": orig, "page": page, "id": tid, "kind": kind, "where": where,
                                     "languages": langs, "why": why})
    result["counts"]["unresolved_by_origin"] = counts
    # the text files of the scope: read or shadowed, loaded or not, readable
    for n in numbers:
        for lang in languages:
            t = by_lang[lang]
            res = resolve_text(fs, n, lang)
            for h in res.hits:
                o = origin(fs, h.layer)
                if o not in scopes:
                    continue
                issue = None
                if h is not res.winner:
                    issue = "not read: %s (%s) wins" % (res.winner.game_path, res.winner.layer.label)
                elif n not in t.order:
                    issue = "never loaded: no start-up slot and no script or director loads file %d" % n
                else:
                    tf = t.parse(h, n)
                    if tf.error:
                        issue = tf.error
                    elif tf.language != lang:
                        issue = "read for language %d but stored under <language id=\"%d\">" % (lang, tf.language)
                if issue:
                    result["text_files"].append({"origin": o, "number": n, "language": lang, "path": h.game_path,
                                                 "layer": h.layer.label, "issue": issue})
    # per page: languages, duplicates and overwrites, for the definitions the scope's files make
    pages_by_lang = {}
    for lang, t in by_lang.items():
        for page, ids in t.pages.items():
            for tid, e in ids.items():
                defs = e.definitions
                scoped = [d for d in defs if origin(fs, t.file_of(d).hit.layer) in scopes]
                if not scoped:
                    continue
                pages_by_lang.setdefault(page, {}).setdefault(lang, set()).add(tid)
                if len(scoped) > 1 or any(d.in_batch_duplicate for d in scoped):
                    result["duplicates"].append({
                        "page": page, "id": tid, "language": lang,
                        "definitions": [t.file_of(d).label for d in scoped],
                        "wins": t.file_of(e.winner).label})
                others = [d for d in defs if d not in scoped]
                if others:
                    result["overwrites"].append({
                        "page": page, "id": tid, "language": lang,
                        "scope": [t.file_of(d).label for d in scoped],
                        "other": ["%s [%s]" % (t.file_of(d).label, origin(fs, t.file_of(d).hit.layer))
                                  for d in others],
                        "wins": "%s [%s]" % (t.file_of(e.winner).label, origin(fs, t.file_of(e.winner).hit.layer))})
    if len(languages) > 1:
        for page, per in sorted(pages_by_lang.items()):
            have = sorted(per)
            missing_langs = [l for l in languages if l not in per]
            all_ids = set().union(*per.values())
            partial = {l: len(all_ids - per[l]) for l in have if all_ids - per[l]}
            if missing_langs or partial:
                result["missing_translations"].append({"page": page, "languages": have, "missing": missing_langs,
                                                       "ids_missing": partial, "ids": len(all_ids)})
    result["counts"].update({"references": len(refs), "text_references": len(text_refs),
                             "unresolved": len(result["unresolved"]), "text_files": len(result["text_files"]),
                             "duplicates": len(result["duplicates"]), "overwrites": len(result["overwrites"]),
                             "missing_translations": len(result["missing_translations"])})
    return result


def has_mod_files(fs):
    """Does a mod layer supply texts, scripts, director or type files (not only x3rw's engine files)?"""
    for layer in fs.layers:
        if origin(fs, layer) != "mod":
            continue
        for sub in ("t", "scripts", "director", "types"):
            for _ in fs.iter_layer(layer, fs.data + "/" + sub):
                return True
    return False


def cmd_check(fs, args):
    has_mod = has_mod_files(fs)
    scopes = set(args.scope.split(",")) if args.scope else ({"mod"} if has_mod else {"stock", "x3rw"})
    if "all" in scopes:
        scopes = {"mod", "x3rw", "stock"}
    langs = _languages(fs, args.lang, default_playable=True)
    add = [atol(x) for x in (args.add or "").split(",") if x.strip()]
    r = check(fs, langs, scopes, args.load, add, not args.no_english_fallback)
    status = 1 if r["unresolved"] else 0
    if args.json:
        print(json.dumps(r, indent=1, ensure_ascii=False))
        return status
    _print("check %s  scope %s  languages %s" % (fs.edition.upper(), ",".join(sorted(scopes)),
                                                  ",".join("%03d" % l for l in langs)))
    _print("%d references from scripts, director and type files; %d {page,id} inside texts" % (
        r["counts"]["references"], r["counts"]["text_references"]))
    for n in r["notes"]:
        _print("note: " + n)
    other = {o: c for o, c in r["counts"]["unresolved_by_origin"].items() if o not in scopes}
    _print("\nunresolved (the player sees ReadText<page>-<id>, or =TextIDNotFound= inside a text): %d"
           % len(r["unresolved"]))
    for u in r["unresolved"]:
        _print("  %d,%d  [%s]  %s  (L%s)" % (u["page"], u["id"], u["kind"], u["where"],
                                             ",".join("%03d" % l for l in u["languages"])))
        for w in u["why"]:
            _print("        " + w)
    if other:
        _print("  outside the scope: %s (--scope all shows them)" % ", ".join(
            "%d of %s" % (c, o) for o, c in sorted(other.items())))
    if r["text_files"]:
        _print("\ntext files with a problem: %d" % len(r["text_files"]))
        for f in r["text_files"]:
            _print("  %04d L%03d %s (%s): %s" % (f["number"], f["language"], f["path"], f["layer"], f["issue"]))
    if r["missing_translations"]:
        _print("\npages not in every language: %d" % len(r["missing_translations"]))
        for m in r["missing_translations"]:
            parts = []
            if m["missing"]:
                parts.append("missing in %s" % ",".join("%03d" % l for l in m["missing"]))
            for l, c in sorted(m["ids_missing"].items()):
                parts.append("L%03d lacks %d of %d ids" % (l, c, m["ids"]))
            _print("  page %d: %s" % (m["page"], "; ".join(parts)))
    if r["duplicates"]:
        _print("\nids defined more than once in the scope: %d" % len(r["duplicates"]))
        for d in r["duplicates"][:args.limit]:
            _print("  %d,%d L%03d: %s; wins %s" % (d["page"], d["id"], d["language"], " / ".join(d["definitions"]),
                                                   d["wins"]))
        if len(r["duplicates"]) > args.limit:
            _print("  ... %d more (--limit, --json)" % (len(r["duplicates"]) - args.limit))
    if r["overwrites"]:
        _print("\nids the scope shares with other texts (overwrites): %d" % len(r["overwrites"]))
        summary = {}
        for o in r["overwrites"]:
            key = (o["page"], o["language"], o["wins"], tuple(o["other"]))
            summary.setdefault(key, []).append(o["id"])
        for (page, lang, wins, others), ids in sorted(summary.items())[:args.limit]:
            _print("  page %d L%03d: %d id(s) %s; also in %s; wins %s" % (
                page, lang, len(ids), " ".join(_ranges(sorted(ids))[:8]) + (" ..." if len(_ranges(ids)) > 8
                                                                            else ""),
                " / ".join(others), wins))
        if len(summary) > args.limit:
            _print("  ... %d more groups (--limit, --json)" % (len(summary) - args.limit))
    return status


def main(argv=None):
    ap = argparse.ArgumentParser(prog="x3texts.py", description=__doc__.split("\n\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter,
                                 epilog="\n\n".join(__doc__.split("\n\n")[1:4]))
    ap.add_argument("game", help="the game folder (with addon\\ for AP, addon2\\ for FL)")
    ap.add_argument("--edition", choices=sorted(x3files.EDITIONS), help="ap or fl (needed when the folder holds both)")
    ap.add_argument("--mod", help="the mod folder (default <game>\\addon_mod, FL addon2_mod); the game's -mod")
    ap.add_argument("--overlay", help="a folder in the game folder's layout; the game's -overlay")
    ap.add_argument("--kc", help="a folder of KC objects; the game's -kc")
    ap.add_argument("--mods", default="", help="mods-menu packages, ';'-separated, or @registry")
    ap.add_argument("--install", action="append", default=[], metavar="DIR",
                    help="a mod in the game folder's layout, as if copied into the game folder (repeatable)")
    ap.add_argument("--lang", help="language id(s), comma-separated, or 'all' (every language a text file has); "
                    "default: the install's language (check: every language that has text file 0001)")
    ap.add_argument("--load", help="the load order: game (default), startup, all, or a list like 2,1,3,4+,9500")
    ap.add_argument("--add", help="text file numbers loaded after the load order, comma-separated")
    ap.add_argument("--no-english-fallback", action="store_true", help="model the plain import (stock game, x3rw "
                    "before the fallback): no English text for what the player's language lacks")
    ap.add_argument("--json", action="store_true", help="machine-readable output")
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("get", help="one text per language: string, source, what it shadows, preview")
    p.add_argument("page", type=int)
    p.add_argument("id", type=int)
    p = sub.add_parser("page", help="a page's ids, ranges and files per language")
    p.add_argument("page", type=int)
    sub.add_parser("files", help="every text file number per language (default: all languages): what the game reads")
    p = sub.add_parser("check", help="text references that do not resolve, translations, duplicates, overwrites")
    p.add_argument("--scope", help="whose files to check: mod, x3rw, stock, all, comma-separated (default: mod when "
                   "a mod layer is present, else stock,x3rw)")
    p.add_argument("--limit", type=int, default=40, help="lines per list in the text output (default 40)")
    for p in sub.choices.values():  # --json also after the command
        p.add_argument("--json", action="store_true", default=argparse.SUPPRESS, help="machine-readable output")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")
    try:
        edition = args.edition or x3files.detect_edition(args.game)
        mods = x3files.registry_mods(edition) if args.mods == "@registry" else [m for m in args.mods.split(";") if m]
        fs = x3files.GameFS(args.game, edition, args.mod, args.overlay, args.kc, mods, None, args.install)
    except ValueError as e:
        print("x3texts:", e, file=sys.stderr)
        return 2
    return {"get": cmd_get, "page": cmd_page, "files": cmd_files, "check": cmd_check}[args.cmd](fs, args)


if __name__ == "__main__":
    sys.exit(main())
