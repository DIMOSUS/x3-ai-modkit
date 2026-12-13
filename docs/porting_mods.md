# Porting a vanilla mod to x3rw

Describes x3rw at engine commit `f6e33559a`. A practical playbook for a mod made for vanilla AP or FL (often FL on
the community patch): KC objects, MSCI scripts, director files, texts, types, assets. Background:
[differences_from_vanilla.md](differences_from_vanilla.md), [file_system.md](file_system.md),
[scripts.md](scripts.md#merging-a-vanilla-mods-kc-changes-into-x3rw), [savegames.md](savegames.md). Some steps below
have no tool yet; they are written as manual procedures.

## 1. Layout: a small pair over the installed mod

The player installs the vanilla mod as its author says (loose files, fake patches `<data>\NN.cat`), then installs
the port: **one small catalogue pair in the mod folder** (`02.cat` or the next free number) holding only what must
differ on x3rw: the merged KC objects, merged scripts and director files, the files x3rw's `01.cat` would otherwise
hide. Do not repack the whole mod (gigabytes of textures and models) into the mod folder: it duplicates the
player's install, and a mod folder catalogue changes what loads (below).

- Model the player's game with `x3files.py --install <mod in game layout> --mod <port mod folder> <game>`, where the
  port mod folder is a copy of x3rw's mod folder with the port's pair added (`--mod`, like the game's `-mod`,
  replaces the whole mod folder, and `02.cat` mounts only after `01.cat`); `diff` lists every path the mod folder
  supplies and what it hides; `which <path>` shows the winner of one path. The `--mod <port>` of the other tools
  below means the same folder.
- Files that only a game catalogue can add or that the mod folder cannot add: new movies and soundtrack files stay
  loose in the game folder ([file_system.md](file_system.md#what-can-be-overridden-where)).
- A file inside a fake patch and the same file in a mod folder catalogue load differently: scripts and director
  files in the mod folder are listed and load; in a fake patch only `mdfiles.txt` names make a director file load.
  A director file the author shipped but never listed is dormant in vanilla: keep it out of the port.
- Language variants compete only within one layer: a plain `types/gamestarts.pck` in the port hides x3rw's
  `gamestarts-L007.xml` for every language ([file_system.md](file_system.md#within-one-layer-extensions-and-language)).

## 2. Find the mod's base: multi-base triage

A mod is built on some stock object and often on a community patch release, not necessarily the one installed.
Compare the mod's files with every candidate: stock (FL `addon2\03.cat`, AP `addon\04.cat`), each community patch
release you can get (the installed `addon2\06.cat` and older releases), and x3rw's `01.cat`. Per KC method, per
script, per director file the base is the candidate the mod's unchanged parts equal. Decompile all KC objects with
`--names auto --no-offsets --split --names-from <stock object>` and compare per method on the decompiled text
(ignore offsets and label names).

Classify each method (or file) by who changed it relative to stock:

| Mod | Patch | x3rw | Take |
|---|---|---|---|
| changed | = stock | = stock | the mod's |
| = stock | changed | any | x3rw's (the patch's fix is in x3rw) |
| = an older patch release | newer patch changed | any | x3rw's: the mod only carries an older patch fix |
| changed, differs from every patch release | changed | any | **read both**: merge the mod's feature into x3rw's version |
| changed | any | changed | **read all three**, merge by hand |
| new method / class | - | - | the mod's, with fields and globals remapped after x3rw's |

Never keep a conflict unread: "keep x3rw's" drops real mod features, "take the mod's" reverts patch and x3rw fixes.
Always read these methods by hand, whatever the triage says: `201::Set` (text page loading), `700::InitDatabase`,
`702::__runScript` (MSCI dispatch), `203::CheckStringForCheats`, the laser and ship type list builders,
`0::GetVersionString`.

For a large mod (hundreds of methods, objects from an optimizing compiler, whose methods decompile as asm with
shared tails) merge per method: take each method's text from the chosen side, renumber the mod's new fields and
globals after x3rw's, and compile. Line-based git merges of asm do not work.

## 3. MSCI commands: the union of all sides

The merged game must know every command any side defines: stock, the patch, x3rw (FL 3400-3408) and the mod.
Run `x3kc msci-setup <game> <work>` for each configuration and compare the command ids of the three
`msci_db.json`: `--no-mod` reads the game folder alone (stock plus the patches and fake patches installed there:
run it on an install without the vanilla mod), the default adds x3rw's mod folder, and the third run is the game
with the vanilla mod installed plus the port (`--mod <folder>` names a mod folder other than the default). For every command:

- its **handler** must be in the merged x3story (the mod's handler class for the mod's commands, x3rw's for x3rw's;
  a handler the mod changed for a stock command is a conflict to merge, e.g. a laser command that gained a race
  check on the mod side and a new layout on x3rw's);
- its **definition text** must load in the merged game (page and file, step 4).

A missing handler makes scripts that use the command fail at run time with no build error.

## 4. Texts

Text pages load by number, from a fixed list and from `LoadText` / `load text` calls
([texts_and_ids.md](texts_and_ids.md)). A mod whose own x3story (`201::Set` or x3intro/x3galedit) loaded extra
files loses them when x3rw's object replaces it: re-add the loads in the merged objects. Mod files with the number
of an x3rw or stock file shadow it whole (per language): merge such pages into one file, never ship x3rw's numbers.
Check with `x3texts.py --install <mod> --mod <port> <game> check` against the baseline (`<game> check --scope
stock,x3rw`, no `--install`/`--mod`): new
unresolved references, files never loaded and shadowed files are port bugs.

## 5. Mission Director

For each director file the mod ships, compare three ways: the mod's version, the stock one and every patch release
(the mod may carry an older patch's version of a plot file). If the mod's equals an older patch release, take
x3rw's; if the mod changed it, merge the mod's change into x3rw's/the patch's current version. Keep x3rw's
`mdfiles` and add the mod's required files to it. Build with `x3kc md asm`; read `x3rw.log` for
`mission director error` lines after the first run.

## 6. Saves

- If the mod reorders or removes type rows, replaces the universe, or its KC changes give WRONG sites on `--base`,
  the port is **new game only**: compile without `--base` and say so. Otherwise compile `--base` on x3rw's object.
- Pick a fixed build id in x3rw's range (release + 1 .. release + 0xFFFFF; [scripts.md](scripts.md#building-a-kc-mod)).
  Never derive it from the time or a hash: every rebuild would refuse the port's own saves.
- The second and later port releases compile `--base` on the **previous port object**, not on x3rw's, so players'
  saves of the port keep loading; pin new fields' stamps (x3kc checks them).

## 7. Verify

- Tools first: `compile` without errors, `savecheck`, `smoke <x3rw object> <port object>` (expect differences only
  in methods the mod changed; read every callee change), `md asm`, `x3texts.py check`, `x3validate.py` (type
  tables: `--install <mod> --mod <port>`; a later port release with `--base-mod <previous port>`), `x3files.py
  diff`.
- In the game ([testing.md](testing.md)): a new game (`-faststart 0`) or a copy of a save, at least ten minutes with
  SETA in sectors the mod touches, save, quit, load. In `x3rw.log`: no `kc error`, no `mission director error`, no
  `model warning`, no `Catalogue` lines; on screen: no `ReadText` placeholders in menus the mod changes, the mod's
  new commands and menus working, its ships and stations visible in every view.
- Run at least one non-English language if the mod ships texts for several.
