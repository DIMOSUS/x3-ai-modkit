# x3-ai-modkit: rules and map for agents

This repository teaches an agent how to mod **X3 Rewritten** (x3rw): a rewrite of the X3 engine that runs
*X3: Albion Prelude* (AP, `x3ap.exe`) and *X3: Farnham's Legacy* (FL, `x3fl.exe`) on DirectX 12. The game data
is the player's own installation; this repository holds knowledge and tools, never game files.

Start here, then read the document for the task at hand. Every document says which game build it describes.

## Map

| Task | Read |
|---|---|
| What is installed where, editions, the mod folder, settings, the log | [docs/game_layout.md](docs/game_layout.md) |
| Where the game reads a file from; catalogues (`.cat/.dat`), `.pck`; packing and unpacking | [docs/file_system.md](docs/file_system.md) |
| What differs from vanilla X3 (limits, new features, changed scripts) | [docs/differences_from_vanilla.md](docs/differences_from_vanilla.md) |
| Game data tables (`TShips`, `TLaser`, ...): fields, references, limits | [docs/data_types.md](docs/data_types.md), [reference/](reference/) |
| Text pages, ID ranges reserved for mods | [docs/texts_and_ids.md](docs/texts_and_ids.md) |
| What a mod may change without breaking savegames | [docs/savegames.md](docs/savegames.md) |
| KC objects, MSCI scripts, Mission Director | [docs/scripts.md](docs/scripts.md) |
| Adding an element to the HUD | [docs/hud.md](docs/hud.md) |
| Ship, station, dock and other scenes; models | [docs/scenes.md](docs/scenes.md) |
| Content shaders, the surface uber-shader, paint variants | [docs/shaders.md](docs/shaders.md) |
| Running the game with a mod, reading the log, debugging scripts | [docs/testing.md](docs/testing.md) |
| Porting a mod made for vanilla X3 | [docs/porting_mods.md](docs/porting_mods.md) |

## Tools

- [x3kc](https://github.com/DIMOSUS/x3kc): KC objects (decompile, compile with savegame compatibility), MSCI
  scripts as text, Mission Director as text, catalogue and `.pck` packing, script command reference, the script VM
  emulator. Its documentation is the reference for script commands; this repository does not repeat it.
- [x3model](https://github.com/DIMOSUS/x3model): bodies (`.bob/.bod`) and scenes to FBX and back.
- [x3wcx](https://github.com/DIMOSUS/x3wcx): catalogues and `.pck` as archives in Total Commander.
- [tools/](tools/): this repository's own tools (see each tool's `--help`).

## Rules

- Never copy game files (catalogues, unpacked data, models, textures, scripts of the original game) into this
  repository or into a published mod beyond what the mod itself changes. Tools read the player's installation.
- A mod lives in its own folder and is installed into the game's mod folder; it never edits the installation.
- Check a mod with the tools before starting the game, then run the game on a copy of a savegame.
