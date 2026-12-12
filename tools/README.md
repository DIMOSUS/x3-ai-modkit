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
  game's launch keys; `--mods NAME` (or `@registry`, the launcher's selection) adds a mods-menu package; `--lang`
  overrides the install's language. `--json` gives machine-readable output.
- `which` shows the winner and every layer it shadows; `--exact` models the exact-name open instead of the resource
  read. A path ending in `-L<nnn>` asks for that language; otherwise the install's language is preferred.
- `extract` writes the effective file(s) under `OUT` by game path, `.pck` unpacked to its plain name (`--raw` keeps
  the stored bytes). A glob's `*` also crosses folders; `*.xml` also finds `x.pck`.
- `ls` lists a folder the way the game's scripts see it (MSCI scripts and director files are found this way).
- `diff` lists every file the mod folder, `-overlay` and `-kc` supply: new, or overriding which game file. The
  mod folder's engine files (shaders, fonts, settings, logs) are left out.
- As a module: `GameFS(game, edition, mod_dir, overlay, kc, mods, lang)`; `.layers`, `.resolve(path)`,
  `.listdir(folder)`, `.glob(pattern)`, `.mod_diff()`, `Hit.read()`.
