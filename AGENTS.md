# x3-ai-modkit: rules and map for agents

This repository teaches an agent how to mod **X3 remake (x3rw)**: a rewrite of the X3 engine that runs
*X3: Albion Prelude* (AP, `X3AP_x3.exe`) and *X3: Farnham's Legacy* (FL, `X3FL_x3.exe`) on DirectX 12. The game
data is the player's own installation; this repository holds knowledge and tools, never game files.

Start here, then read the document for the task at hand. Every document says which game build it describes.

## Map

| Task | Read |
|---|---|
| What is installed where, editions, the mod folder, launch keys, settings, the log | [docs/game_layout.md](docs/game_layout.md) |
| Where the game reads a file from; catalogues (`.cat/.dat`), `.pck`; installing a mod's files | [docs/file_system.md](docs/file_system.md) |
| What differs from vanilla X3 (files x3rw changes, limits, new commands and natives, rendering) | [docs/differences_from_vanilla.md](docs/differences_from_vanilla.md) |
| Game data tables (`TShips`, `TLaser`, ...): syntax, references between tables, limits, recipes; checking them (`x3validate.py`) | [docs/data_types.md](docs/data_types.md) |
| Text pages, load order, page and id ranges in use; checking a mod's texts (`ReadText`) | [docs/texts_and_ids.md](docs/texts_and_ids.md) |
| What a mod may change without breaking savegames | [docs/savegames.md](docs/savegames.md) |
| Sectors, gates, the galaxy map scene (`objects/cut/00749`), jobs (NPC ships), economy (ware templates, prices); adding sectors to running games | [docs/universe.md](docs/universe.md) |
| KC objects, MSCI scripts, Mission Director on x3rw | [docs/scripts.md](docs/scripts.md) |
| Adding an element to the HUD | [docs/hud.md](docs/hud.md) |
| Ship, station, dock and other scenes; bodies, materials, textures | [docs/scenes.md](docs/scenes.md) |
| Content shaders, the surface uber-shader, paint variants | [docs/shaders.md](docs/shaders.md) |
| Compiling content shaders: their sources, `x3shaderc.exe`, DXC, installing and shipping | [shaders/README.md](shaders/README.md) |
| Running the game with a mod, reading the log, debugging scripts | [docs/testing.md](docs/testing.md) |
| Porting a mod made for vanilla X3: layout, base triage, KC/MSCI/MD/text merges, saves, verification | [docs/porting_mods.md](docs/porting_mods.md) |

Reference (generated from x3rw's loaders; field names, types, meanings, limits and counts, no game data):

- [reference/ap/types/](reference/ap/types/README.md), [reference/fl/types/](reference/fl/types/README.md): one page
  per `T*` table (every column with its index, type, versions and what it refers to), and the other type files the
  engine and the scripts read. Machine-readable: `reference/<ap|fl>/types.json`.
- [reference/ap/text_pages.md](reference/ap/text_pages.md), [reference/fl/text_pages.md](reference/fl/text_pages.md):
  every text page of the stock game and of x3rw with its files, id counts and id ranges (no texts).
  Machine-readable: `reference/<ap|fl>/text_pages.json`.

Examples:

- [examples/hud_hull_gauge/](examples/hud_hull_gauge/): a KC HUD element and its emulator test
  ([docs/hud.md](docs/hud.md)).
- [examples/paint_variant/](examples/paint_variant/README.md): a paint parameter added to the surface shader
  ([docs/shaders.md](docs/shaders.md)).

## Tools

- [x3kc](https://github.com/DIMOSUS/x3kc): KC objects (decompile, compile with savegame compatibility), MSCI
  scripts as text, Mission Director as text, catalogue and `.pck` packing, script command reference, the script VM
  emulator. Its documentation is the reference for script commands; this repository does not repeat it.
- [x3model](https://github.com/DIMOSUS/x3model): bodies (`.bob/.bod`) and scenes to FBX and back.
- [x3wcx](https://github.com/DIMOSUS/x3wcx): catalogues and `.pck` as archives in Total Commander.
- [tools/](tools/README.md): this repository's own tools. `x3files.py` tells which file the game reads for a path,
  lists what a mod folder overrides and extracts the effective files. `x3texts.py` loads the text pages as the game
  does, shows where a text comes from and checks a mod for text references that do not resolve (`ReadText`).
  `x3types.py` reads the type files as the engine does; `x3validate.py` checks a mod's type tables (syntax,
  references, files, texts, rows kept at their index for savegames).

## Rules

- Never copy game files (catalogues, unpacked data, models, textures, scripts of the original game) into this
  repository or into a published mod beyond what the mod itself changes. Tools read the player's installation.
- A mod lives in its own folder and is installed into the game's mod folder (`addon_mod\`, FL `addon2_mod\`): loose
  files and its own catalogue pair numbered `02` or higher, never `01.cat`
  ([file_system.md](docs/file_system.md#installing-a-mod)). It never changes the game's own files.
- Check a mod with the tools before starting the game, then run the game on a copy of a savegame.
