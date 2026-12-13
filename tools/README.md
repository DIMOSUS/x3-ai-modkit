# Tools

Python 3.8+, standard library only. Each tool prints its usage with `--help`. They only read the game installation.

## x3files.py: the game's read layers

Answers "which file does the game actually read" for one game folder and edition, following the engine's rules
([docs/file_system.md](../docs/file_system.md)): `-kc`, `-overlay`, the mod folder (loose and its catalogues), the
game folder's loose files and catalogues, the mods-menu package; extension preference, language variants, packed-body
masking.

```
python tools/x3files.py "<game folder>" --edition ap layers
python tools/x3files.py "<game folder>" --edition ap which addon/types/TShips.txt
python tools/x3files.py "<game folder>" --edition ap extract "addon/types/T*.txt" out/
python tools/x3files.py "<game folder>" --edition fl ls addon2/scripts
python tools/x3files.py "<game folder>" --edition fl diff
```

- `--edition` is needed when the folder holds both `addon\` and `addon2\`. `--mod`, `--overlay`, `--kc` model the
  game's launch keys; `--install DIR` (repeatable) lays a mod in the game folder's layout over the game folder as if
  its files were copied in (a vanilla-style install: loose files, fake patches `<data>\NN.cat` continuing the
  series); `--mods NAME` (or `@registry`, the launcher's selection) adds a mods-menu package; `--lang`
  overrides the install's language. `--json` gives machine-readable output.
- `which` shows the winner and every layer it shadows; `--exact` models the exact-name open instead of the resource
  read. A path ending in `-L<nnn>` asks for that language; otherwise the install's language is preferred.
- `extract` writes the effective file(s) under `OUT` by game path, `.pck` unpacked to its plain name (`--raw` keeps
  the stored bytes). A glob's `*` also crosses folders; `*.xml` also finds `x.pck`.
- `ls` lists a folder the way the game's scripts see it (MSCI scripts and director files are found this way).
- `diff` lists every file the mod folder, `-overlay` and `-kc` supply: new, or overriding which game file. The
  mod folder's engine files (shaders, fonts, settings, logs) are left out.
- As a module: `GameFS(game, edition, mod_dir, overlay, kc, mods, lang, installed)`; `.layers`, `.resolve(path)`,
  `.listdir(folder)`, `.glob(pattern)`, `.mod_diff()`, `Hit.read()`.

## x3types.py: the type files as the engine reads them

Reads a `T*` table (and `WareLists`) with the engine's syntax and the column layout of
`reference/<ap|fl>/types.json` ([docs/data_types.md](../docs/data_types.md)): a stream of `;`-ended values, `/`
comments, records over any number of lines, decimal, `0x` hex and `%` binary integers, version-gated columns and
the TShips view-point and gun-group blocks. Rows come back with field names.

```
python tools/x3types.py "<game folder>"                       every table: the file read, version, count, rows read
python tools/x3types.py "<game folder>" --mod "<mod>" TShips --rows --json
```

- Problems are those of the engine's reader: where it stops, rows missing against the header's count, values after
  the last row, unknown enum names.
- As a module: `read_table(fs, "TShips")` (an `x3files.GameFS`), `parse_table(text, name, edition)`,
  `read_ware_lists(fs)`; a `Table` has `.version`, `.count`, `.rows`, `.problems`; a `Row` is a dict of fields
  with `.index`, `.line`, `.id_string`.

## x3validate.py: checking a mod's type tables

Checks the tables the game reads with a mod: syntax and layout, unique `idString`s, stock rows (and with
`--base-mod` the previous release's rows) kept at their index, references between tables, laser and missile
classes, body and scene files, name texts. The stock tables' own oddities are reported as baseline, never as
errors ([docs/data_types.md](../docs/data_types.md#checking-tables)).

```
python tools/x3validate.py "<game folder>" --mod "<mod folder>"
python tools/x3validate.py "<game folder>" --install "<mod in game layout>" --base-mod "<previous release>" --json
```

- Severity error or warning; exit code 1 when there is an error. `--baseline` lists the stock findings.
- As a module: `validate(fs, base_fs=None)` gives a dict of tables, findings, baseline and counts.

## x3texts.py: text pages and text references

Loads the text pages as the game does, over the same layers and options as `x3files.py` (`--mod`, `--overlay`,
`--install`, ...): load order, language selection, page folding, later files replacing earlier ones
([docs/texts_and_ids.md](../docs/texts_and_ids.md#checking-texts)).

```
python tools/x3texts.py "<game folder>" --lang all get 17 2011
python tools/x3texts.py "<game folder>" page 9500
python tools/x3texts.py "<game folder>" files
python tools/x3texts.py "<game folder>" check
python tools/x3texts.py "<game folder>" --install "<mod folder in game layout>" check --json
```

- `get`: the string per language, the file and layer that defined it, what it shadows, why it does not resolve, and
  a preview (references expanded, colour codes as tags, line breaks).
- `check`: every text reference of the mod's scripts, director files, type files and texts that does not resolve,
  per language, with its location; text files shadowed or never loaded; missing translations; ids defined twice;
  ids shared with stock or x3rw texts. Exit code 1 when a reference does not resolve. `--scope stock,x3rw` gives the
  game's own baseline.
- `--lang N|N,M|all`, `--load game|startup|all|<list>`, `--add N`, `--no-english-fallback`; `--json` for agents.
- As a module: `Texts(fs, language)`; `.lookup(page, id)`, `.entry(page, id).definitions`; `check(fs, languages,
  scopes)`.
