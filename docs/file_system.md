# File system: where the game reads a file from

Describes X3 remake (x3rw) at engine commit `2ea28521b` (December 2026). Folders, editions and launch keys:
[game_layout.md](game_layout.md). `<data>` is `addon` (AP) or `addon2` (FL); `<mod>` is the mod folder (`addon_mod`,
FL `addon2_mod`, or `-mod`).

Check any question of this page on a real install with [tools/x3files.py](../tools/x3files.py) (`layers`, `which`,
`ls`, `diff`, `extract`) instead of reasoning it out.

## Game paths

- Every game file has a game path relative to the game folder: `addon/scripts/plugin.foo.xml`,
  `objects/ships/argon/argon_M3.pbb`, AP `L/x3story.obj`, FL `addon2/L/x3story.obj`.
- Case never matters; `/` and `\` are the same.
- A catalogue member's name is its game path. `addon\03.cat` holds members named `addon/types/TShips.pck` and also
  members outside the data folder such as `objects/...`: a catalogue can supply any game path, whichever folder it
  lies in.
- Where each edition looks for each kind:

| Kind | AP | FL |
|---|---|---|
| Type files (`TShips`, `TLaser`, ...) | `addon/types/` | `addon2/types/` |
| Text pages | `addon/t/` | `addon2/t/` |
| MSCI scripts | `addon/scripts/` | `addon2/scripts/` |
| Mission Director | `addon/director/` | `addon2/director/` |
| Maps, `x3files.xml`, `lang.dat` | `addon/maps/`, `addon/` | `addon2/maps/`, `addon2/` |
| KC objects | `L/<name>.obj` | `addon2/L/<name>.obj` |
| Bodies and scenes | `objects/` | `objects/` |
| Textures | `dds/`, `tex/`, `textures/` | the same |
| Sound effects, fonts | `s/`, `f/` | the same |
| Movies, speech, soundtrack | `mov/`, `addon/mov/`, `soundtrack/` | `addon2/mov/`, `mov/`, `addon2/soundtrack/`, `soundtrack/` |
| Load screen images (a folder listing of `*.jpg`) | `addon/loadscr/` | `addon2/loadscr/` |
| Load screen frame and full-screen images (`LoadScrTOP`, `LoadScrBOT`, `LoadScrGAMEPAD`, `LoadScrDefault`, `LoadScrHD`, the exit images, images a script shows full-screen) | `L/True/` (root, outside the data folder) | the same |
| Cutscenes | `addon/cutscenes/` | `addon2/cutscenes/` |
| Mission briefing images | `addon/director/images/`, else `director/images/` (root) | `addon2/director/images/`, else `director/images/` (root) |
| Menu window background (`dark.tga`) | `director/images/` (root, outside the data folder) | the same |

  Terran Conflict's root `scripts/`, `t/`, `types/` and `director/` are not read for these kinds by either edition.

## The layers

Top wins. A layer that is not configured is simply absent.

| # | Layer | Holds | Present when |
|---|---|---|---|
| 1 | `-kc <dir>` | `x3story.obj`, `x3galedit.obj`, `x3intro.obj`, `x3config.obj` only | `-kc` given |
| 2 | `-overlay <dir>` | loose files; mirrors the game folder root (`<dir>\addon\scripts\x.xml`, `<dir>\objects\...`) | `-overlay` given |
| 3 | mod folder, loose | loose files; mirrors the data folder only: `<mod>\scripts\x.xml` is `<data>/scripts/x.xml`. A path outside the data folder (`objects/...`, AP `L/...`) has no loose place here. | `<mod>` exists |
| 4 | mod folder catalogues | `<mod>\01.cat`, `02.cat`, ... (higher number wins); x3rw's own package is `01.cat` | `<mod>\01.cat` exists |
| 5 | game folder, loose | loose files in the game folder | always |
| 6 | game catalogues | newest first: the mods-menu package(s) `<data>\mods\<name>.cat`, then `<data>\NN.cat` from the highest number, then the root `NN.cat` from the highest number | always |

This is the order of a **resource read**, the way the game reads almost everything a mod changes: type files, text
pages, MSCI scripts, director files, maps, KC objects, bodies, scenes, textures, sounds. The first layer that has the
file wins; files never merge across layers (text pages merge later, by page and id, when several files are loaded:
[texts_and_ids.md](texts_and_ids.md)).

An **exact-name open** is used for a few files: the scripts' `SE_FSize` and `SE_FOpen`, the `modified.txt`
markers, `<data>/x3files.xml`. Its order differs: layers 2 and 3, then **every catalogue** (the mod folder's first,
then the game's, newest first), then the game folder's loose files. The name is taken as written: no language
variant, no other extension.

Catalogue series:

- A series is `01.cat`, `02.cat`, ... with no gap: the first missing number ends it (a `09.cat` after a missing
  `08.cat` is never mounted). This holds for the root, the data folder and the mod folder (at most `99.cat` there).
- The data file is the `.cat`'s own name with `.dat`; the name written inside the `.cat` is ignored.
- `.cat` and `.dat` files are never read from layers 2 and 3 as loose files; only the mod folder's own numbered
  series is mounted from layer 3's folder.
- A `.dat` may be larger than 2 GB.
- A catalogue that cannot be read or has a malformed member line is named in `x3rw.log` ("Catalogue ... cannot be
  read" / "... is not mounted"). In the game's start-up series it ends the game; in the mod folder the game goes on
  without it. A mods-menu package that is missing is skipped.
- A packed body `X.pbd` or `X.pbb` in a catalogue hides `X.pbd` and `X.pbb` in every earlier catalogue.

The mods-menu package is chosen in the launcher's mod selection dialog, which lists `<data>\mods\*.cat` of the game
folder only, and kept in the registry value `ModName` of the edition's key, shared with the stock exe. AP mounts one
package; FL reads a `;`-separated list (each in its own slot, a later one wins), and its launcher dialog selects one.
`python tools/x3files.py <game> --mods @registry layers` includes the current selection.

## Within one layer: extensions and language

A resource read asks for a name without extension and a list of extensions, best first. Within one layer (one
catalogue counts as one layer) a name in the install's language beats every plain name, then the best extension
wins; the first layer with any match is done.

| Read | Extensions, best first |
|---|---|
| MSCI scripts, director files, text pages, maps and other XML the scripts read | `pck`, then the plain extension (`xml`) |
| Type files | `pck`, `txt` |
| Bodies and scenes | `pbb`, `bob`, `pbd`, `bod` |
| Textures | `dds/<name>` as `pck`, `dds`; then the named path as `pck`, `dds`, then `tga`, then `jpg` |
| KC objects | `obj` |

- A `.pck` beats a plain file of the same name **in the same layer**: a stock loose `foo.pck` hides a `foo.xml` put
  next to it in the game folder. A `foo.xml` in a higher layer (the mod folder) beats the stock `foo.pck` below.
- Language: the install's language id comes from `<data>/lang.dat` (`1` means 44, English; no file: 44). Within a
  layer `<name>-L<lang>.<ext>` (three digits: `0001-L044.xml`) beats `<name>.<ext>` whatever their extensions
  (`foo-L044.xml` beats `foo.pck`). This applies to every resource read, not only text pages.
- Language and extension compete only **within** a layer. A plain `types/gamestarts.pck` in a mod catalogue hides
  x3rw's `gamestarts-L007.xml` in `01.cat` (and every stock variant) for every language; ship a
  `-L<lang>` name only to replace one language, and never both forms in one layer unless the language file is meant
  to win there.
- Contents are recognised by their bytes, not by the extension: a gzip stream is inflated, a masked gzip stream is
  unmasked and inflated, anything else is read as it is. A `.pck` may therefore hold plain XML.

## Folder listings: how scripts and director files are found

The scripts list folders with `SE_GetDir`. A listing is the union of the game folder's loose files, layer 2, layer 3
and the members of the mod folder's catalogues in that folder. **The game's own catalogues are not listed.** A name
from a layer takes the place of the game folder's file of the same full name (extension included).

- MSCI scripts: every `*.xml` and `*.pck` that the listing of `<data>/scripts` shows is loaded (its body then comes
  from the resource read above). A script that exists only inside a game catalogue (a fake patch, a mods-menu
  package) is never loaded; one inside a mod folder catalogue is.
- Mission Director: the files named in `<data>/director/mdfiles.txt` (read as a resource, from any layer) plus every
  `*.xml`/`*.pck` the listing of `<data>/director` shows. A director file only inside a game catalogue loads only
  when `mdfiles.txt` names it. Signatures and the "modified" state: [scripts.md](scripts.md).
- Load screen images: every `*.jpg` the listing of `<data>/loadscr` shows; an image only inside a game catalogue is
  never shown. A mod adds or replaces them loose or in its mod folder catalogue.
- Text pages are loaded by number, not by listing: `<data>/t/<NNNN>` with the language rule. Which numbers load and
  when: [texts_and_ids.md](texts_and_ids.md).
- To replace a stock script, use the stock file's exact name and extension (`foo.pck`; its content may be plain XML).
  A `foo.xml` beside a stock `foo.pck` puts both names in the listing and the script is loaded twice.

`python tools/x3files.py <game> ls <data>/scripts` prints a listing as the game sees it.

## What can be overridden where

| Kind | Mod folder, loose | Mod folder catalogue | `-overlay` | Game folder loose / fake patch |
|---|---|---|---|---|
| Type files, text pages, maps, cutscenes, `<data>/director/images/` | yes | yes | yes | yes |
| Load screen images (`loadscr`) | yes | yes | yes | loose: yes; in a game catalogue: no (listing) |
| MSCI scripts, director files | yes | yes | yes | loose: yes; in a game catalogue: see listings above |
| KC objects | FL: `<mod>\L\<name>.obj`; AP: no (`L/` is outside the data folder) | yes | yes | yes |
| Bodies, scenes, textures, sounds, `L/True/` and root `director/images/` images | no (outside the data folder) | yes | yes | yes |
| Movies, speech, soundtrack | an existing file only | an existing file only | an existing file only | yes |
| Shaders | `<mod>\shaders` only (compiled), or `-shaders` | no | no | no |
| `x3rw.ini` | `<mod>\x3rw.ini` only, or `-settings` | no | no | no |
| Catalogues | never from a layer | | never | yes |

- `-kc` replaces a KC object above every other layer.
- Movies, speech and soundtrack: the game first checks that the file exists in the game folder or its catalogues,
  then reads it through the layers. A layer can replace an existing file but cannot add a new one: a **new** movie
  or soundtrack file goes loose into the game folder (`<data>\mov\`, `soundtrack\` / FL `addon2\soundtrack\`), as in
  vanilla; say so in the install notes.
- The `shader/` members of the game's catalogues are not used by x3rw (it renders with its own shader set).
- Saves, control profiles and screenshots are in the user folder, never in a layer.

## Formats

- `.cat`: text in the game's 8-bit code page. Byte `i` (from 0) is stored XOR `(i - 0x25) & 0xFF`
  (= `(0xDB + i) & 0xFF`). First line: a data file name (ignored). Then one member per line: `<path> <size>`; the path
  may contain spaces (the size follows the last space or tab); empty lines and lines starting with a space or `#`
  are skipped; a `+` before the size is allowed.
- `.dat`: the members back to back in the order of the `.cat` lines (offset = sum of the sizes before), every byte
  XOR `0x33`.
- `.pck`: a gzip stream (`1f 8b`, deflate), or the masked form: the first byte is `key ^ 0xC8`, the rest is the gzip
  stream with every byte XOR `key`. `.pbd`/`.pbb` are `.bod`/`.bob` packed the same way. The game ignores the gzip
  CRC and uses the size in the trailer. Writing: plain gzip is enough; the mask is optional.

## Mods for vanilla X3 on this engine

- Loose files in the game folder (`<data>\scripts`, `<data>\t`, `<data>\director`, `<data>\types`; what Plugin
  Manager installs): work as in the original game.
- Fake patches (`<data>\NN.cat` with the next free number): work as in the original game: above lower numbers, below
  the game's loose files for resource reads, and scripts inside them are not listed.
- Mods-menu packages (`<data>\mods\<name>.cat` chosen in the launcher): work as in the original game.
- All of these rank below x3rw's mod folder. A vanilla mod that replaces a file x3rw also changes (the files of
  `<mod>\01.cat`: the KC objects, some stock scripts and director files) is silently overridden by x3rw's version.
  Check with `x3files.py diff` and `x3files.py which <path>`; what x3rw changes:
  [differences_from_vanilla.md](differences_from_vanilla.md).
- Moving a fake patch's files into a mod folder catalogue changes what loads: scripts and director files there are
  listed, so a director file the vanilla mod shipped but `mdfiles.txt` did not name (dormant in vanilla) starts
  running. Drop such files, or keep them out of the listing. Whole procedure: [porting_mods.md](porting_mods.md).

## Installing a mod

Prefer the mod folder: it ranks above every file of the game, needs no change to the game's own folders, and the
stock exe never sees it.

- Loose files under `<mod>` mirror `<data>`: `<mod>\scripts\`, `<mod>\t\`, `<mod>\director\`, `<mod>\types\`.
- Files outside the data folder (bodies and scenes under `objects/`, textures under `dds/`, AP KC objects `L/`) need a
  catalogue. Each member's name is its game path; the bytes are stored as given (a `.pbb`/`.pbd`/`.pck` stays
  packed, a `.bob`/`.dds` stays plain):

  ```
  x3kc cat 02.cat --pack objects/ships/mymod/mymod_hull.pbb=build/mymod_hull.pbb objects/ships/mymod/mymod_scene.pbb=build/mymod_scene.pbb dds/mymod_hull_diff.dds=tex/mymod_hull_diff.dds
  ```

  This writes `02.cat` and `02.dat`; copy both into `<mod>`. Data-folder files (`addon/types/TShips.txt`,
  `addon/t/...`) may go into the same catalogue instead of being loose.
- **Numbers.** x3rw's own package is `01.cat`: never write, repack or replace it (every release replaces it). A mod
  ships one catalogue pair and takes the next free number when it is installed: `02` for the first mod, `03` for
  the next, with no gap (a gap ends the series). A mod's instructions say "the next free number", not a fixed one.
  Where two mods supply the same path, the higher number (the one installed later) wins; `x3files.py diff` lists
  every such path.
- Do not ship a mod as a `-mod` folder: `-mod` replaces the whole mod folder, shaders and fonts included.
- Removing a mod: delete its loose files and its catalogue pair; renumber the catalogues above it so the series has
  no gap (renumbering changes which of the remaining mods wins a shared path).

## Tools

| Task | Tool |
|---|---|
| Which layer supplies a path, what it hides, the layer list, a script folder listing | `tools/x3files.py which / layers / ls` |
| Every file a mod folder (or `-overlay`, `-kc`) changes, new or overriding | `tools/x3files.py diff` |
| Get the file the game actually reads, unpacked | `tools/x3files.py extract <path or glob> <out>` |
| List one catalogue, extract its members as stored | `x3kc cat <file.cat> [pattern] [-o dir]` ([x3kc](https://github.com/DIMOSUS/x3kc)) |
| Write a catalogue | `x3kc cat <out.cat> --pack <game path>=<file> ...` (member bytes as given) |
| Unpack a folder of `.pck` files | `x3kc unpck <src> <dst> [ext]` |
| Browse or edit catalogues and `.pck` by hand | [x3wcx](https://github.com/DIMOSUS/x3wcx) in Total Commander |
| Bodies and scenes to FBX and back | [x3model](https://github.com/DIMOSUS/x3model) |
