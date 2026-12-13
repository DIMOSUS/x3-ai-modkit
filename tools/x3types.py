#!/usr/bin/env python3
"""x3types - the game's type files (T* tables, WareLists) read the way X3 remake (x3rw) reads them.

The column layout comes from reference/<ap|fl>/types.json (generated from the engine's loaders); the text syntax is
docs/data_types.md: a stream of ';'-ended values, '/' comments to the end of the line, records spanning lines,
integers in decimal, 0x hex or %binary, `version;count;` then `count` records, columns gated by the file version,
and the TShips view-point and gun-group blocks whose length a count column gives.

Command line (Python 3.8+, standard library only):

    x3types.py GAME [--edition ap|fl] [--mod DIR] [--install DIR]... [TABLE...] [--rows] [--json]

prints per table the file that is read, its version, the header count and the rows read (--rows: every row's
fields). As a module:

    fs = x3files.GameFS(game, "ap")
    table = x3types.read_table(fs, "TShips")          # the effective file; None when no layer has it
    table.version, table.count, table.problems
    row = table.rows[0]
    row.index, row.line, row.id_string, row["nameTextId"], row["gunGroups"][0]["slots"]
    x3types.parse_table(text, "TLaser", "fl")          # any text
"""
import argparse
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import x3files  # noqa: E402

__all__ = ["spec", "table_names", "parse_table", "read_table", "read_tables", "read_ware_lists", "parse_ware_lists",
           "Table", "Row", "Problem", "parse_int", "tokenize"]

REFERENCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, "reference")
INT32_MASK = 0xFFFFFFFF
LASER_SET_HEX_DIGITS = 16      # 0x plus up to 16 hex digits: classes 0..63
# the common tail of every T* row, in file order: where a tail column of another version goes
TAIL_ORDER = ("volume", "relativeValue", "primaryPriceFactor", "secondaryPriceFactor", "transportClass",
              "playerRelativeValue", "minimumNotoriety", "videoId", "skinId", "idString")
NO_NAME = ("", "null")         # body and scene columns: no body / scene

_specs = {}


def spec(edition):
    """reference/<edition>/types.json, loaded once."""
    if edition not in _specs:
        with open(os.path.join(REFERENCE, edition, "types.json"), encoding="utf-8") as f:
            _specs[edition] = json.load(f)
    return _specs[edition]


def table_spec(edition, name):
    for t in spec(edition)["tables"]:
        if t["file"].lower() == name.lower():
            return t
    raise KeyError("no T* table %s in the %s reference" % (name, edition.upper()))


def table_names(edition):
    """The T* tables in the engine's load order."""
    return [t["file"] for t in spec(edition)["tables"]]


class Problem:
    """Something the reader met: 'error' (the engine reads something else than the author meant, or stops) or
    'warning'."""
    __slots__ = ("severity", "line", "row", "field", "message")

    def __init__(self, severity, line, row, field, message):
        self.severity = severity
        self.line = line
        self.row = row
        self.field = field
        self.message = message

    def as_dict(self):
        return {"severity": self.severity, "line": self.line, "row": self.row, "field": self.field,
                "message": self.message}


class Row(dict):
    """One record: field name -> value (int, float for fixed columns, str; a list of dicts for a block). `raw` keeps
    the text of every top-level field as written."""

    def __init__(self, index, line):
        super().__init__()
        self.index = index
        self.line = line
        self.raw = {}
        self.complete = False

    @property
    def id_string(self):
        return self.get("idString", "") if self.complete else ""


class Table:
    def __init__(self, name, edition, source=None):
        self.name = name
        self.edition = edition
        self.source = source    # the x3files Hit the text came from, when read through the layers
        self.spec = table_spec(edition, name)
        self.version = None
        self.count = None
        self.rows = []
        self.problems = []
        self.stopped = False    # the engine stops reading before `count` rows

    @property
    def label(self):
        return "%s (%s)" % (self.name, self.source.layer.label) if self.source else self.name

    def find(self, id_string):
        for r in self.rows:
            if r.id_string == id_string:
                return r
        return None

    def as_dict(self, rows=False):
        d = {"table": self.name, "version": self.version, "count": self.count, "rows_read": len(self.rows),
             "stopped": self.stopped, "problems": [p.as_dict() for p in self.problems]}
        if self.source:
            d["layer"] = self.source.layer.label
            d["path"] = self.source.game_path
        if rows:
            d["rows"] = [dict(r, _index=r.index, _line=r.line) for r in self.rows]
        return d


# ---------------------------------------------------------------------------------------------------------------------
# values
def tokenize(text):
    """The values of a type file: [(text, line)] for every ';'-ended value; '/' starts a comment to the end of the
    line. The text after the last ';' is not a value."""
    values = []
    current = []
    start = None
    for number, line in enumerate(text.split("\n"), 1):
        line = line.split("/", 1)[0]
        pos = 0
        while True:
            end = line.find(";", pos)
            piece = line[pos:] if end < 0 else line[pos:end]
            if start is None and piece.strip(" \t\r\v\f"):
                start = number
            current.append(piece)
            if end < 0:
                current.append("\n")
                break
            values.append(("".join(current), start if start is not None else number))
            current = []
            start = None
            pos = end + 1
    return values


_INT = re.compile(r"[ \t\r\n\v\f]*([+-]?)(0[xX][0-9a-fA-F]+|%[01]+|[0-9]+)")


def parse_int(text):
    """An integer value as the reader takes it: (value, rest) or (None, text) when the value is not a number.
    Decimal, `-` for negative, 0x hex, % binary; a value starting with '#' reads as 0."""
    s = text.lstrip(" \t\r\n\v\f")
    if s.startswith("#"):
        return 0, ""
    m = _INT.match(s)
    if not m:
        return None, text
    digits = m.group(2)
    if digits[:2].lower() == "0x":
        v = int(digits[2:], 16)
    elif digits[0] == "%":
        v = int(digits[1:], 2)
    else:
        v = int(digits)
    return (-v if m.group(1) == "-" else v), s[m.end():].strip(" \t\r\n\v\f")


_FIXED = re.compile(r"[ \t\r\n\v\f]*([+-]?(?:[0-9]+\.?[0-9]*|\.[0-9]+))")


def parse_fixed(text):
    m = _FIXED.match(text)
    if not m:
        v, rest = parse_int(text)
        return (None, text) if v is None else (float(v), rest)
    return float(m.group(1)), text[m.end():].strip(" \t\r\n\v\f")


def string_value(text):
    """A string value: leading blanks skipped, tabs and line breaks dropped, spaces kept."""
    return text.lstrip(" \t\r\n\v\f").replace("\t", "").replace("\r", "").replace("\n", "")


def _gate(read_in):
    """A version predicate from a reference 'read_in' text."""
    if read_in in (None, "all versions"):
        return lambda v: True
    if read_in == "even versions":
        return lambda v: v % 2 == 0
    if read_in == "odd versions":
        return lambda v: v % 2 == 1
    m = re.match(r"versions (>=|<|>|<=) (\d+)$", read_in)
    if m:
        n = int(m.group(2))
        return {">=": lambda v: v >= n, "<": lambda v: v < n, ">": lambda v: v > n, "<=": lambda v: v <= n}[m.group(1)]
    m = re.match(r"versions (\d+)\.\.(\d+)$", read_in)
    if m:
        lo, hi = int(m.group(1)), int(m.group(2))
        return lambda v: lo <= v <= hi
    raise ValueError("unknown version gate %r in the reference" % read_in)


def block_name(count_column):
    """viewPointCount -> viewPoints, gunGroupCount -> gunGroups, slotCount -> slots."""
    return count_column[:-len("Count")] + "s" if count_column.endswith("Count") else count_column + "s"


def layout(tspec, version):
    """The columns read for a file version, in file order, and the notes about columns the reference does not
    place for that version."""
    cols = [c for c in tspec["columns"] if _gate(c.get("read_in"))(version)]
    notes = []
    for o in tspec.get("columns_of_other_versions", []):
        if not _gate(o["read_in"])(version):
            continue
        if o["part"] == "tail" and o["field"] in TAIL_ORDER and not any(c.get("field") == o["field"] for c in cols):
            rank = TAIL_ORDER.index(o["field"])
            at = next((i for i, c in enumerate(cols) if c.get("part") == "tail" and c.get("field") in TAIL_ORDER
                       and TAIL_ORDER.index(c["field"]) > rank), len(cols))
            cols.insert(at, {"field": o["field"], "part": "tail", "reader": "int", "enum": None, "string_ref": None,
                             "type": o["type"], "refs": None})
        else:
            notes.append("version %d reads a column the reference does not place (%s, %s): the rows are read with "
                         "the version %d layout and may be shifted" % (version, o["field"], o["read_in"],
                                                                       tspec["documented_version"]))
    return cols, notes


class _Stop(Exception):
    pass


class _Reader:
    def __init__(self, table, values):
        self.t = table
        self.values = values
        self.pos = 0
        ed = spec(table.edition)
        self.enums = {k: {n: v for n, v in e["values"]} for k, e in ed["enums"].items()}

    def take(self, row, field):
        if self.pos >= len(self.values):
            self.t.problems.append(Problem("error", self.values[-1][1] if self.values else 1, row, field,
                                           "the file ends inside row %s: the engine stops reading the table" % row))
            raise _Stop()
        v = self.values[self.pos]
        self.pos += 1
        return v

    def stop(self, line, row, field, text, what):
        self.t.problems.append(Problem("error", line, row, field, "%r is not %s: the engine stops reading the table "
                                       "here (a missing or extra value before it shifts the row)" % (
                                           text.strip(), what)))
        raise _Stop()

    def value(self, col, row):
        """One column's value."""
        text, line = self.take(row, col["field"])
        reader = col["reader"]
        field = col["field"]
        if reader == "string":
            return string_value(text), text
        if reader == "fixed":
            v, rest = parse_fixed(text)
            if v is None:
                self.stop(line, row, field, text, "a number")
            self._rest(rest, line, row, field)
            return v, text
        if reader == "subtype_enum" and not col.get("enum"):
            reader = "int"  # a plain number for classes without a name table
        if reader in ("subtype_enum", "enum_or_name"):
            s = text.lstrip(" \t\r\n\v\f")
            if s[:1].isdigit() or s.startswith("#"):
                v, rest = parse_int(s)
                self._rest(rest, line, row, field)
                return v, text
            name = string_value(text).rstrip(" ")
            names = self.enums.get(col.get("enum") or "", {})
            if name in names:
                return names[name], text
            lenient = "unknown name reads 0" in (col.get("type") or "")
            if lenient:
                self.t.problems.append(Problem("warning", line, row, field, "unknown name %r reads 0" % name))
                return 0, text
            if names:
                self.t.problems.append(Problem("error", line, row, field, "unknown name %r (not in %s; a number must "
                                               "start with a digit)" % (name, col["enum"])))
            else:
                self.t.problems.append(Problem("error", line, row, field, "%r is not a number (this column takes "
                                               "no names)" % name))
            return 0, text
        if reader == "laser_classes":
            s = text.lstrip(" \t\r\n\v\f")
            v, rest = parse_int(s)
            if v is None:
                self.stop(line, row, field, text, "a laser class set")
            self._rest(rest, line, row, field)
            if s[:2].lower() == "0x" or s[:3].lower() in ("-0x", "+0x"):
                digits = len(re.match(r"[+-]?0[xX]([0-9a-fA-F]*)", s).group(1))
                if digits > LASER_SET_HEX_DIGITS:
                    self.t.problems.append(Problem("error", line, row, field, "%d hex digits: a laser class set has "
                                                   "at most 16 (classes 0..63)" % digits))
                v &= (1 << 64) - 1
            else:
                v &= INT32_MASK  # decimal (or binary): a 32-bit long, classes 0..31
            return v, text
        v, rest = parse_int(text)  # int
        if v is None:
            self.stop(line, row, field, text, "a number")
        self._rest(rest, line, row, field)
        return v, text

    def _rest(self, rest, line, row, field):
        if rest:
            self.t.problems.append(Problem("warning", line, row, field, "text after the number is ignored: %r" % rest))

    def columns(self, cols, row, target):
        for col in cols:
            if col.get("group"):
                n = target.get(col["count_column"], 0)
                entries = []
                for _ in range(max(0, n)):
                    e = {}
                    self.columns(col["columns"], row, e)
                    entries.append(e)
                target[block_name(col["count_column"])] = entries
                continue
            v, raw = self.value(col, row)
            target[col["field"]] = v
            if isinstance(target, Row):
                target.raw[col["field"]] = raw


def parse_table(text, name, edition, source=None):
    """A T* table from its text: a Table with its rows (as far as the engine reads them) and problems."""
    t = Table(name, edition, source)
    values = tokenize(text)
    r = _Reader(t, values)
    try:
        for what in ("version", "count"):
            raw, line = r.take(None, what)
            v, rest = parse_int(raw)
            if v is None:
                r.stop(line, None, what, raw, "a number (the header is version;count;)")
            setattr(t, what, v)
        cols, notes = layout(t.spec, t.version)
        for n in notes:
            t.problems.append(Problem("warning", values[0][1], None, None, n))
        for index in range(max(0, t.count)):
            if r.pos >= len(values):
                t.stopped = True
                t.problems.append(Problem("error", values[-1][1], index, None, "the header promises %d rows, the "
                                          "file has %d: the rest stay unfilled" % (t.count, index)))
                break
            row = Row(index, values[r.pos][1])
            t.rows.append(row)
            r.columns(cols, index, row)
            row.complete = True
    except _Stop:
        t.stopped = True
    if not t.stopped:
        extra = [(v, line) for v, line in values[r.pos:] if v.strip(" \t\r\n\v\f")]
        if extra:
            t.problems.append(Problem("warning", extra[0][1], None, None, "%d value(s) after the %d rows of the header "
                                      "are ignored (raise the count to read them)" % (len(extra), t.count)))
    return t


def _decode(data):
    return data.decode("latin-1")


def read_table(fs, name, hit=None):
    """The table the game reads through the layers of `fs` (an x3files.GameFS), or the given Hit; None when no layer
    has it."""
    if hit is None:
        hit = fs.resolve("%s/types/%s.txt" % (fs.data, name)).winner
        if hit is None:
            return None
    return parse_table(_decode(hit.read()), name, fs.edition, hit)


def read_tables(fs):
    """{name: Table or None} for every T* table of the edition."""
    return {n: read_table(fs, n) for n in table_names(fs.edition)}


def parse_ware_lists(text):
    """WareLists: count; then per list its count and that many idStrings. ([[idString]], [Problem])."""
    values = tokenize(text)
    problems = []
    lists = []
    pos = 0

    def number(what):
        nonlocal pos
        if pos >= len(values):
            raise _Stop()
        raw, line = values[pos]
        pos += 1
        v, _ = parse_int(raw)
        if v is None:
            problems.append(Problem("error", line, len(lists), what, "%r is not a number: the engine stops reading "
                                    "WareLists here" % raw.strip()))
            raise _Stop()
        return v

    try:
        n = number("count")
        for _ in range(max(0, n)):
            k = number("list count")
            items = []
            for _ in range(max(0, k)):
                if pos >= len(values):
                    raise _Stop()
                items.append(string_value(values[pos][0]).strip())
                pos += 1
            lists.append(items)
    except _Stop:
        if not problems:
            problems.append(Problem("error", values[-1][1] if values else 1, len(lists), None,
                                    "WareLists ends before its count of lists"))
    return lists, problems


def read_ware_lists(fs):
    """(lists, problems, hit) of the WareLists file the game reads; lists None when there is none."""
    hit = fs.resolve("%s/types/WareLists.txt" % fs.data).winner
    if hit is None:
        return None, [], None
    lists, problems = parse_ware_lists(_decode(hit.read()))
    return lists, problems, hit


# ---------------------------------------------------------------------------------------------------------------------
def main(argv=None):
    ap = argparse.ArgumentParser(prog="x3types.py", description=__doc__.split("\n\n")[0])
    ap.add_argument("game", help="the game folder")
    ap.add_argument("tables", nargs="*", help="T* tables (default: all)")
    ap.add_argument("--edition", choices=sorted(x3files.EDITIONS))
    ap.add_argument("--mod", help="the mod folder (default <game>\\addon_mod, FL addon2_mod)")
    ap.add_argument("--install", action="append", default=[], metavar="DIR",
                    help="a mod in the game folder's layout, as if copied into the game folder (repeatable)")
    ap.add_argument("--rows", action="store_true", help="every row's fields")
    ap.add_argument("--json", action="store_true", help="machine-readable output")
    args = ap.parse_args(argv)
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(errors="backslashreplace")
    try:
        edition = args.edition or x3files.detect_edition(args.game)
        fs = x3files.GameFS(args.game, edition, args.mod, installed=args.install)
        names = [table_spec(edition, n)["file"] for n in args.tables] or table_names(edition)
    except (ValueError, KeyError) as e:
        print("x3types:", e, file=sys.stderr)
        return 2
    out = []
    for n in names:
        t = read_table(fs, n)
        out.append(t.as_dict(args.rows) if t else {"table": n, "missing": True})
    if args.json:
        print(json.dumps(out, indent=1, ensure_ascii=False))
        return 0
    for d in out:
        if d.get("missing"):
            print("%-16s not in any layer" % d["table"])
            continue
        print("%-16s v%-4s count %-5s rows %-5s %s" % (d["table"], d["version"], d["count"], d["rows_read"],
                                                    d["layer"]))
        for p in d["problems"]:
            print("    %s line %s row %s %s: %s" % (p["severity"], p["line"], p["row"], p["field"] or "",
                                                     p["message"]))
        for r in d.get("rows", []):
            print("  " + json.dumps(r, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main())
