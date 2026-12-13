#!/usr/bin/env python3
"""x3validate - checks the type tables (T* files, WareLists) the game reads with a mod, before the game runs.

Reads the effective tables through the layers of x3files.py (the mod folder, --install, ...) with the parser of
x3types.py and reports, per table and row:

  syntax      what the engine's reader meets: a value that is not a number (the table stops there), fewer rows than
              the header promises, values after the last row, unknown enum names, text after a number
  layout      file version other than the stock file's; TShips view-point / gun-group / slot counts above 7 / 10 / 12
  identity    idString empty or used twice in a table; more than 32767 rows
  stock-rows  a stock row (index and idString) moved or removed (only appending keeps savegames, docs/savegames.md);
              with --base-mod the same for every row of the mod's previous version
  references  TLaser bulletType, TBullets fragmentType and ammunition ware, TShips maxShieldType, turretCockpit[n],
              wareListIndex; WareLists idStrings; laser classes (0..63, decimal sets cover 0..31 only) of TLaser,
              TShips and TCockpits; missile classes and TShips missileMask; effect ids and particle types
  files       body and scene columns whose file is in no layer (objects/<name>)
  texts       nameTextId that does not resolve on page 17 (35 below id 1000) in a playable language; its
              description nameTextId + 1 (x3texts.py)

Severity: error (the game reads something else than meant, or breaks savegames) or warning. Findings the stock
tables have on their own are "baseline" (the game's own oddities, not the mod's) and never fail the check.
Exit code 1 when there is an error.

Command line (Python 3.8+, standard library only):

    x3validate.py GAME [--edition ap|fl] [--mod DIR] [--install DIR]... [--base-mod DIR] [--baseline] [--json]
"""
import argparse
import copy
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import x3files  # noqa: E402
import x3texts  # noqa: E402
import x3types  # noqa: E402

__all__ = ["validate", "Finding"]

MAX_ROWS = 32767                # an object keeps its type as a 16-bit row index
LASER_CLASSES = 64
DECIMAL_LASER_CLASSES = 32      # a decimal laser class set is a 32-bit long
MISSILE_CLASSES = 32
MISSILE_FORCED_BIT = 15         # the loader sets it on every non-zero TShips missileMask (version 31 and later)
MISSILE_MASK_VERSION = 31       # older TShips versions keep the highest missile class allowed in that column
NO_SHIELD = -1                  # TShips maxShieldType of ships without shields
BULLET_AMMUNITION_FLAG = 0x40   # TBullets typeFlags: the weapon uses ammunition (ammunitionWareIndex, TWareT)
MAX_EFFECT_ID = 65535
PARTICLE_TYPES = 100
SHIP_BLOCK_LIMITS = (("viewPointCount", "viewPoints", "ShipType.viewPoints"),
                     ("gunGroupCount", "gunGroups", "ShipType.gunGroups"))
SLOT_LIMIT = "ShipTypeGunGroup.slots"
BODY_REQUEST = "objects/%s.bod"  # bodies and scenes: objects\<name>, any body extension


class Finding:
    __slots__ = ("severity", "check", "table", "row", "id_string", "field", "message", "line", "origin")

    def __init__(self, severity, check, table, row, id_string, field, message, line=None, origin=None):
        self.severity = severity
        self.check = check
        self.table = table
        self.row = row
        self.id_string = id_string
        self.field = field
        self.message = message
        self.line = line
        self.origin = origin

    def key(self):
        return self.check, self.table, self.row, self.id_string, self.field, self.message

    def as_dict(self):
        return {k: getattr(self, k) for k in self.__slots__}

    def text(self):
        where = self.table
        if self.row is not None:
            where += " row %d" % self.row
            if self.id_string:
                where += " " + self.id_string
        if self.field:
            where += " %s" % self.field
        if self.line:
            where += " (line %d)" % self.line
        return "%-8s %-10s %s: %s" % (self.severity, self.check, where, self.message)


class Context:
    """The tables one check reads: {name: x3types.Table or None} and WareLists."""

    def __init__(self, tables, ware_lists, ware_lists_problems, ware_lists_hit):
        self.tables = tables
        self.ware_lists = ware_lists
        self.ware_lists_problems = ware_lists_problems
        self.ware_lists_hit = ware_lists_hit

    def rows(self, name):
        t = self.tables.get(name)
        return t.rows if t else []


def stock_hit(fs, res):
    """The file the game would read without any mod: the first hit of a stock layer."""
    return next((h for h in res.hits if not h.masked_by and x3texts.origin(fs, h.layer) == "stock"), None)


def stock_context(fs):
    tables = {}
    for name in x3types.table_names(fs.edition):
        h = stock_hit(fs, fs.resolve("%s/types/%s.txt" % (fs.data, name)))
        tables[name] = x3types.read_table(fs, name, h) if h else None
    h = stock_hit(fs, fs.resolve("%s/types/WareLists.txt" % fs.data))
    lists, problems = x3types.parse_ware_lists(h.read().decode("latin-1")) if h else (None, [])
    return Context(tables, lists, problems, h)


def effective_context(fs):
    lists, problems, hit = x3types.read_ware_lists(fs)
    return Context(x3types.read_tables(fs), lists, problems, hit)


# ---------------------------------------------------------------------------------------------------------------------
def _walk_columns(cols, values, path=""):
    """(column spec, value, field path) of every column of a row, the blocks' entries included."""
    for c in cols:
        if c.get("group"):
            name = x3types.block_name(c["count_column"])
            for i, e in enumerate(values.get(name, [])):
                for x in _walk_columns(c["columns"], e, "%s%s[%d]." % (path, name, i)):
                    yield x
            continue
        if c["field"] in values:
            yield c, values[c["field"]], path + c["field"]


def _set_classes(value, bits):
    return [n for n in range(bits) if value >> n & 1]


def check_context(fs, ctx, texts):
    """Every finding for one set of tables."""
    out = []
    ed = fs.edition
    names = x3types.table_names(ed)

    def add(sev, check, table, row, field, msg, line=None):
        out.append(Finding(sev, check, table, row.index if row is not None else None,
                           row.id_string if row is not None else "", field, msg,
                           line if line is not None else (row.line if row is not None else None)))

    laser_classes = {r.get("laserClass") for r in ctx.rows("TLaser")}
    laser_classes.discard(None)
    missile_classes = {r.get("compatibilityMaskBit") for r in ctx.rows("TMissiles")}
    missile_classes.discard(None)
    taken_laser = set()
    taken_missile = 0
    all_ids = set()
    for name in names:
        all_ids.update(r.id_string for r in ctx.rows(name))
    body_cache = {}

    for name in names:
        t = ctx.tables.get(name)
        if t is None:
            add("warning", "syntax", name, None, None, "no layer has the table: its class has no types")
            continue
        for p in t.problems:
            row = t.rows[p.row] if p.row is not None and p.row < len(t.rows) else None
            add(p.severity, "syntax", name, row, p.field, p.message, p.line)
        if t.version != t.spec["stock_file_version"]:
            add("warning", "layout", name, None, None, "file version %s, the stock file's is %d: the columns follow "
                "the version (keep the stock version)" % (t.version, t.spec["stock_file_version"]))
        if len(t.rows) > MAX_ROWS:
            add("error", "identity", name, None, None, "%d rows: a type index is 16 bits, stay at or below %d"
                % (len(t.rows), MAX_ROWS))
        seen = {}
        columns = x3types.layout(t.spec, t.version)[0]
        for r in t.rows:
            if not r.complete:
                continue
            ids = r.id_string.strip()
            if not ids:
                add("warning", "identity", name, r, "idString", "empty idString: scripts and WareLists cannot "
                    "name the type")
            elif ids in seen:
                add("error", "identity", name, r, "idString", "idString also on row %d: a lookup by name finds "
                    "only one of them" % seen[ids])
            else:
                seen[ids] = r.index
            # bodies and scenes
            for c, v, path in _walk_columns(columns, r):
                ref = c.get("string_ref")
                if ref in ("body", "scene") and isinstance(v, str):
                    s = v.strip().replace("\\", "/")
                    if s.lower() in x3types.NO_NAME or s.endswith("/") or x3types.parse_int(s)[1] == "":
                        continue
                    if s not in body_cache:
                        body_cache[s] = fs.resolve(BODY_REQUEST % s).winner is not None
                    if not body_cache[s]:
                        add("error", "files", name, r, path, "%s %s: no layer has objects/%s (.pbb/.bob/.pbd/.bod)"
                            % (ref, v.strip(), s))
                if c.get("refs") == "effects row" and isinstance(v, int) and v > MAX_EFFECT_ID:
                    add("error", "references", name, r, path, "effect id %d above %d" % (v, MAX_EFFECT_ID))
                if c.get("refs") == "Particles3 type" and isinstance(v, int) and v >= PARTICLE_TYPES:
                    add("error", "references", name, r, path, "particle type %d: there are %d (0..%d)"
                        % (v, PARTICLE_TYPES, PARTICLE_TYPES - 1))
                if c.get("reader") == "laser_classes" and isinstance(v, int):
                    raw = r.raw.get(c["field"], "").strip()
                    if raw[:2].lower() != "0x":
                        dv = x3types.parse_int(raw)[0]
                        if dv is not None and not -2 ** 31 <= dv <= 2 ** 32 - 1:
                            add("error", "references", name, r, path, "decimal laser class set %s does not fit 32 "
                                "bits: decimal sets cover classes 0..31; write classes 32..63 as 0x hex" % raw)
            # texts
            if texts is not None:
                tid = r.get("nameTextId", 0)
                if isinstance(tid, int) and tid > 0:
                    page = (x3texts.TYPE_NAME_PAGE if tid >= x3texts.TYPE_NAME_LOW_LIMIT
                            else x3texts.TYPE_NAME_PAGE_LOW)
                    for p, i, kind, sev in ((page, tid, "name", "error"),
                                            (x3texts.TYPE_NAME_PAGE, tid + 1, "description", "warning")):
                        missing = [l for l, tx in texts if tx.lookup(p, i) is None]
                        if missing:
                            add(sev, "texts", name, r, "nameTextId", "%s text %d,%d does not resolve (L%s): the "
                                "player sees ReadText%d-%d" % (kind, p, i, ",".join("%03d" % l for l in missing), p,
                                                               i))

    # per table references
    n_bullets = len(ctx.rows("TBullets"))
    n_waret = len(ctx.rows("TWareT"))
    for r in ctx.rows("TLaser"):
        bt = r.get("bulletType")
        if bt is not None and not 0 <= bt < n_bullets:
            add("error", "references", "TLaser", r, "bulletType", "TBullets row %d does not exist (%d rows)"
                % (bt, n_bullets))
        cls = r.get("laserClass")
        if cls is not None and not 0 <= cls < LASER_CLASSES:
            add("error", "references", "TLaser", r, "laser class", "laser class %d: there are %d (0..63)"
                % (cls, LASER_CLASSES))
    for r in ctx.rows("TBullets"):
        if r.get("fragmentCount", 0) > 0:
            ft = r.get("fragmentType")
            if ft is not None and not 0 <= ft < n_bullets:
                add("error", "references", "TBullets", r, "fragmentType", "TBullets row %d does not exist (%d rows)"
                    % (ft, n_bullets))
        if r.get("typeFlags", 0) & BULLET_AMMUNITION_FLAG:
            w = r.get("ammunitionWareIndex")
            if w is not None and not 0 <= w < n_waret:
                add("error", "references", "TBullets", r, "ammunitionWareIndex", "TWareT row %d does not exist "
                    "(%d rows)" % (w, n_waret))
    for r in ctx.rows("TMissiles"):
        cls = r.get("compatibilityMaskBit")
        if cls is not None and not 0 <= cls < MISSILE_CLASSES:
            add("error", "references", "TMissiles", r, "missile class", "missile class %d: a mask has %d bits"
                % (cls, MISSILE_CLASSES))
    n_shields = len(ctx.rows("TShields"))
    n_cockpits = len(ctx.rows("TCockpits"))
    n_lists = len(ctx.ware_lists) if ctx.ware_lists is not None else None
    limits = x3types.spec(ed)["limits"]["struct_arrays"]
    ships = ctx.tables.get("TShips")
    for r in ctx.rows("TShips"):
        if not r.complete:
            continue
        for count_col, block, limit_key in SHIP_BLOCK_LIMITS:
            if count_col in r and not 0 <= r[count_col] <= limits[limit_key]:
                add("error", "layout", "TShips", r, count_col, "%d: at most %d (the loader does not check; more "
                    "overwrites the row)" % (r[count_col], limits[limit_key]))
        for g, group in enumerate(r.get("gunGroups", [])):
            if not 0 <= group.get("slotCount", 0) <= limits[SLOT_LIMIT]:
                add("error", "layout", "TShips", r, "gunGroups[%d].slotCount" % g, "%d: at most %d (the loader "
                    "does not check; more overwrites the row)" % (group["slotCount"], limits[SLOT_LIMIT]))
        st = r.get("maxShieldType")
        if st is not None and st != NO_SHIELD and not 0 <= st < n_shields:
            add("error", "references", "TShips", r, "maxShieldType", "TShields row %d does not exist (%d rows)"
                % (st, n_shields))
        for n in range(6):
            f = "turretCockpit[%d]" % n
            c = r.get(f)
            if c is not None and not 0 <= c < n_cockpits:
                add("error", "references", "TShips", r, f, "TCockpits row %d does not exist (%d rows)"
                    % (c, n_cockpits))
        wl = r.get("wareListIndex")
        if wl is not None and n_lists is not None and not 0 <= wl < n_lists:
            add("error", "references", "TShips", r, "wareListIndex", "WareLists has no list %d (%d lists)"
                % (wl, n_lists))
        mask = r.get("missileMask", 0) & x3types.INT32_MASK
        if ships.version < MISSILE_MASK_VERSION:
            continue  # the column is the highest missile class allowed
        if mask:
            mask |= 1 << MISSILE_FORCED_BIT
        taken_missile |= mask
        for b in _set_classes(mask & ~(1 << MISSILE_FORCED_BIT), MISSILE_CLASSES):
            if b not in missile_classes:
                add("warning", "references", "TShips", r, "missileMask", "bit %d: no TMissiles row has missile "
                    "class %d" % (b, b))
    for table in ("TShips", "TCockpits"):
        for r in ctx.rows(table):
            v = r.get("compatibleLaserClasses")
            if v is None:
                continue
            taken_laser.update(_set_classes(v, LASER_CLASSES))
            for b in _set_classes(v, LASER_CLASSES):
                if b >= DECIMAL_LASER_CLASSES and b not in laser_classes:
                    add("warning", "references", table, r, "compatibleLaserClasses", "class %d: no TLaser row has "
                        "it" % b)
    for r in ctx.rows("TLaser"):
        cls = r.get("laserClass")
        if cls is not None and 0 <= cls < LASER_CLASSES and cls not in taken_laser:
            add("warning", "references", "TLaser", r, "laser class", "class %d: no TShips or TCockpits laser class "
                "set has it, nothing mounts the laser" % cls)
    for r in ctx.rows("TMissiles"):
        cls = r.get("compatibilityMaskBit")
        if cls is not None and 0 <= cls < MISSILE_CLASSES and not taken_missile >> cls & 1:
            add("warning", "references", "TMissiles", r, "missile class", "class %d: no TShips missileMask has it, "
                "no ship carries the missile" % cls)
    # WareLists
    for p in ctx.ware_lists_problems:
        out.append(Finding(p.severity, "syntax", "WareLists", None, "", p.field, p.message, p.line))
    if ctx.ware_lists is None:
        out.append(Finding("error", "files", "WareLists", None, "", None, "no layer has WareLists: the game does "
                           "not start"))
    else:
        for i, items in enumerate(ctx.ware_lists):
            for s in items:
                if s not in all_ids:
                    out.append(Finding("warning", "references", "WareLists", None, "", "list %d" % i,
                                       "%s is no type's idString" % s))
    return out


def compare_rows(old_ctx, new_ctx, what, check):
    """Rows of old_ctx that are not at the same index with the same idString in new_ctx."""
    out = []
    for name, old in old_ctx.tables.items():
        new = new_ctx.tables.get(name)
        if old is None or new is None:
            continue
        where = {r.id_string: r.index for r in new.rows if r.id_string}
        for r in old.rows:
            if not r.complete:
                continue
            if r.index >= len(new.rows):
                msg = "%s row is gone (the table has %d rows): savegames and scripts that name it by index break" % (
                    what, len(new.rows))
            elif new.rows[r.index].id_string == r.id_string:
                continue
            elif r.id_string in where:
                msg = "%s row moved to row %d (this index is now %s): only append rows" % (
                    what, where[r.id_string], new.rows[r.index].id_string or "unread")
            else:
                msg = "%s row's idString is now %s: the row was replaced or removed; only append rows" % (
                    what, new.rows[r.index].id_string or "unread")
            out.append(Finding("error", check, name, r.index, r.id_string, "idString", msg))
    return out


def _texts(fs):
    """[(language, x3texts.Texts)] for the playable languages, with the files the scripts and the director load."""
    loads = x3texts.scan_scripts(fs)[1] + x3texts.scan_director(fs)[1]
    numbers = x3texts.script_load_numbers(loads)
    return [(l, x3texts.Texts(fs, l, x3texts.load_order(fs, None, l, numbers)))
            for l in x3texts.text_languages(fs)]


def without_mod(fs):
    """The same game without the mod's layers (the game's files and x3rw's package): the baseline's view, so that a
    text or file the mod breaks is not taken for a fault of the stock game."""
    base = copy.copy(fs)
    base.layers = [l for l in fs.layers if x3texts.origin(fs, l) != "mod"]
    return base


def validate(fs, base_fs=None):
    """{edition, tables, findings, baseline, counts}: the check of the effective tables of `fs` (x3files.GameFS);
    base_fs: the layers with the mod's previous version."""
    texts = _texts(fs)
    eff = effective_context(fs)
    stock = stock_context(fs)
    found = check_context(fs, eff, texts)
    found += compare_rows(stock, eff, "stock", "stock-rows")
    if base_fs is not None:
        moved = {(f.table, f.row) for f in found if f.check == "stock-rows"}
        found += [f for f in compare_rows(effective_context(base_fs), eff, "previous version's", "base-rows")
                  if (f.table, f.row) not in moved]
    stock_fs = without_mod(fs)
    baseline_keys = {f.key() for f in check_context(stock_fs, stock, _texts(stock_fs))}
    findings, baseline = [], []
    for f in found:
        t = eff.tables.get(f.table)
        hit = t.source if t is not None else (eff.ware_lists_hit if f.table == "WareLists" else None)
        f.origin = x3texts.origin(fs, hit.layer) if hit else None
        (baseline if f.key() in baseline_keys else findings).append(f)
    tables = []
    for name, t in eff.tables.items():
        if t is not None:
            tables.append({"table": name, "layer": t.source.layer.label, "origin": x3texts.origin(fs, t.source.layer),
                           "version": t.version, "count": t.count, "rows": len(t.rows),
                           "stock_rows": len(stock.tables[name].rows) if stock.tables.get(name) else 0})
    counts = {"errors": sum(f.severity == "error" for f in findings),
              "warnings": sum(f.severity == "warning" for f in findings), "baseline": len(baseline)}
    return {"edition": fs.edition, "languages": [l for l, _ in texts], "tables": tables,
            "findings": [f.as_dict() for f in findings], "baseline": [f.as_dict() for f in baseline],
            "counts": counts}


def main(argv=None):
    ap = argparse.ArgumentParser(prog="x3validate.py", description=__doc__.split("\n\n")[0],
                                 formatter_class=argparse.RawDescriptionHelpFormatter,
                                 epilog="\n\n".join(__doc__.split("\n\n")[1:3]))
    ap.add_argument("game", help="the game folder (with addon\\ for AP, addon2\\ for FL)")
    ap.add_argument("--edition", choices=sorted(x3files.EDITIONS), help="ap or fl (needed when the folder holds both)")
    ap.add_argument("--mod", help="the mod folder (default <game>\\addon_mod, FL addon2_mod); the game's -mod")
    ap.add_argument("--install", action="append", default=[], metavar="DIR",
                    help="a mod in the game folder's layout, as if copied into the game folder (repeatable)")
    ap.add_argument("--base-mod", metavar="DIR", help="the mod's previous version, laid out like the checked mod "
                    "(it takes the place of --mod, or of the --install folders when there is no --mod): its rows "
                    "must keep their index")
    ap.add_argument("--baseline", action="store_true", help="also list the stock tables' own findings")
    ap.add_argument("--json", action="store_true", help="machine-readable output")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")
    try:
        edition = args.edition or x3files.detect_edition(args.game)
        fs = x3files.GameFS(args.game, edition, args.mod, installed=args.install)
        base_fs = None
        if args.base_mod:
            if args.mod or not args.install:
                base_fs = x3files.GameFS(args.game, edition, args.base_mod, installed=args.install)
            else:
                base_fs = x3files.GameFS(args.game, edition, None, installed=[args.base_mod])
    except ValueError as e:
        print("x3validate:", e, file=sys.stderr)
        return 2
    r = validate(fs, base_fs)
    status = 1 if r["counts"]["errors"] else 0
    if args.json:
        if not args.baseline:
            r["baseline"] = len(r["baseline"])
        print(json.dumps(r, indent=1, ensure_ascii=False))
        return status
    mod_tables = [t for t in r["tables"] if t["origin"] != "stock"]
    print("x3validate %s  languages %s" % (edition.upper(), ",".join("%03d" % l for l in r["languages"])))
    for t in mod_tables:
        print("  %-16s from %s: v%s, %d rows (stock %d)" % (t["table"], t["layer"], t["version"], t["rows"],
                                                            t["stock_rows"]))
    if not mod_tables:
        print("  no mod layer supplies a T* table: every table is the game's own")
    for f in r["findings"]:
        print("  " + Finding(**f).text())
    if args.baseline:
        print("baseline (the stock tables' own findings, not counted):")
        for f in r["baseline"]:
            print("  " + Finding(**f).text())
    c = r["counts"]
    print("%d error(s), %d warning(s); %d baseline finding(s) of the stock tables%s" % (
        c["errors"], c["warnings"], c["baseline"], "" if args.baseline else " (--baseline lists them)"))
    return status


if __name__ == "__main__":
    sys.exit(main())
