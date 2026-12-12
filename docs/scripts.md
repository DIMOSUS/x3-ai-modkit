# Scripts: KC objects, MSCI scripts, Mission Director

Describes x3rw at engine commit `f6e33559a` (KC releases: x3story 1806600000, x3galedit 1805500000, x3intro
1804400000, x3config stock). The script languages themselves are documented in x3kc and not repeated here:

| Topic | x3kc document |
|---|---|
| KC language, object format, `compile --base`, savegame rules | [docs/kc.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/kc.md) |
| Writing MSCI scripts: loading, when scripts run, task slots, commands, signals, hotkeys, AL plugins | [docs/msci_manual.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/msci_manual.md) |
| MSCI command reference | [AP](https://github.com/DIMOSUS/x3kc/blob/main/docs/msci_commands_ap.md), [FL](https://github.com/DIMOSUS/x3kc/blob/main/docs/msci_commands_fl.md) |
| Mission Director text form (`.xmd`) | [docs/md.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/md.md) |
| Checking without the game (verifier, emulator, smoke) | [docs/checking.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/checking.md) |
| Log symbolization, the debugger protocol | [docs/debugging.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/debugging.md) |
| Drawing on screen from KC | [docs/screen.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/screen.md), and [hud.md](hud.md) here |

Below, `x3kc` means `python -m x3kc` run in an x3kc checkout (or the installed command). `<AP>` is the game folder
with `addon\` (X3: Albion Prelude), `<FL>` the X3: Terran Conflict folder with `addon2\` (Farnham's Legacy).

## The three layers

| Layer | What it is | Files the game reads |
|---|---|---|
| KC objects | The game logic: menus, HUD scripts, economy, AI, the MSCI interpreter and the Mission Director runtime | AP `L\x3story.obj`, `L\x3galedit.obj`, `L\x3intro.obj`, `L\x3config.obj`; FL the same under `addon2\L\` |
| MSCI scripts | The ship, station and plugin scripts of the in-game editor | AP `addon\scripts\<name>.pck|.xml`, FL `addon2\scripts\` |
| Mission Director | Missions and plots as XML cues, run by the KC classes `CueDirector` and `Cue` | AP `addon\director\<name>.pck|.xml`, FL `addon2\director\` |

x3story is the game; x3intro is the main menu, x3galedit the galaxy editor, x3config the launcher dialog. All
three script layers run in the engine's own script VM, as in the original exe: x3rw does not replace KC methods or
MSCI scripts with native code, so changed scripts run exactly as written.

## What x3rw ships

Everything of x3rw that is game data is one catalogue pair in the mod folder: AP `<AP>\addon_mod\01.cat/.dat`, FL
`<FL>\addon2_mod\01.cat/.dat`. It holds only what differs from the stock game (FL: stock plus the community
patch): the KC objects `x3story`, `x3galedit`, `x3intro` (x3config is the stock one), the changed and new MSCI
scripts, director files and text files, and the marker `x3rw/package.json` (edition, commit, object builds, member
list with sha256). The list at `f6e33559a` is in
[differences_from_vanilla.md](differences_from_vanilla.md#files-x3rw-changes-a-mod-that-ships-one-of-these-replaces-x3rws-version).
Releases differ, so list the pair of the installed release; it is the truth for that release:

```
x3kc cat "<AP>/addon_mod/01.cat"                       # list the members
x3kc cat "<AP>/addon_mod/01.cat" package -o pkg         # pkg/x3rw/package.json (the pattern is a substring)
```

**Which file wins.** For a resource (scripts, director files, texts, KC objects) the order is, top first: the
`-kc` folder (KC objects only), the `-overlay` folder, the mod folder's loose files, the mod folder's catalogues
(`01`, `02`, ... in series, the highest number first), the game's loose files, the game's catalogues (the mods
menu's catalogue among them). Within one source the language file (`<name>-L044.xml`) beats the plain one, then
`.pck` beats `.xml`. Details: [file_system.md](file_system.md). Consequences for scripts:

- A KC object in the game's `addon\NN.cat` or in a mods-menu catalogue never loads under x3rw: x3rw's `01.cat` is
  above it. A KC mod goes into the mod folder (below).
- AP's objects live outside the data folder (`L\x3story.obj` at the game root), so the mod folder has no loose
  place for them: they must be in a mod-folder catalogue (or come from `-kc`). FL's objects are `addon2\L\...`, so
  a loose `<FL>\addon2_mod\L\x3story.obj` works too.
- Mod-folder catalogues are mounted in series: `02.cat` is read only when `01.cat` exists, `03.cat` only after
  `02.cat`. The x3rw package always brings `01`; a mod takes the next free number
  ([file_system.md](file_system.md#installing-a-mod)).

## Getting x3rw's KC sources

x3rw's sources are not public; decompile the objects the installed release ships. The decompile compiles back to
the same bytes, so it is a complete, buildable source.

```
x3kc cat "<AP>/addon_mod/01.cat" l/x3 -o pkg                 # pkg/l/x3story.obj, x3intro.obj, x3galedit.obj
x3kc extract "<AP>" stock --no-mod                            # the objects the vanilla game loads (x3config)
x3kc decompile pkg/l/x3story.obj src/x3story --names auto --no-offsets --split
x3kc compile src/x3story/x3story.kcs -o check.obj --check pkg/l/x3story.obj --target x3_src-ap   # "identical"
```

FL: `x3kc cat "<FL>/addon2_mod/01.cat" l/x3 -o pkg` (members `addon2/L/...`, extracted to `pkg/addon2/l/`),
`x3kc extract "<FL>" stock --addon addon2`, `--target x3_src-fl`. The `cat` pattern is a case-insensitive
substring of the member path (`obj` would also match `...attack.object.pck`). The x3kc commands that read a game
(`extract`, `msci-setup`, `texts`, `wares`, `scripts`) read x3rw's mod folder on top of it by default (its
`01.cat`.. series, loose files above; the CLI says when it found one); `--mod DIR` names another, `--no-mod` reads
the vanilla layers only. Taking x3rw's objects straight from `addon_mod\01.cat` stays the unambiguous way.

For AP x3story the decompile takes about 10 s and the compile about 5 s. The `--check` compile also writes
`check.kcdbg`, a debug sidecar whose identity matches the shipped object (useful for
[testing.md](testing.md#the-log-x3rwlog)).

**Names.** `--names auto` applies x3kc's bundled AP 3.3 annotations wherever the code still matches. What x3rw
added comes out with numbered names: new classes (`C2399`), new fields (`m147`), new globals and locals (`g..`,
`v..`); `const` and `enum` names are never reconstructed (the decompiler writes literals). On FL the AP names
apply less often. `--names-from <older object>` keeps the identifiers of an earlier build's decompile on the code
that still aligns, so two decompiles diff by their real changes: use it for merges (below). x3rw publishes no
names data of its own at this build.

The `--target x3_src-ap` / `x3_src-fl` choice matters: it is the exe the object runs on. It knows the natives x3rw
added (`x3kc natives --target x3_src-fl`), and which natives answer at once, which decides the savegame return
sites `--base` checks. A warning about a native the target lacks is a real defect: the engine answers such a call
with 0.

## Building a KC mod

Edit the decompiled project (a new class: `x3kc add src/x3story class MyThing`, which picks a free id at or above
9500; x3rw uses no class id above 9001 at this build). Build against the x3rw object the players have:

```
x3kc compile src/x3story/x3story.kcs -o out/x3story.obj --base pkg/l/x3story.obj --build 1805512345 --target x3_src-ap
x3kc savecheck src/x3story/x3story.kcs pkg/l/x3story.obj --target x3_src-ap       # why a site is WRONG
```

- Create `out/` first. The compile prints `base return sites ...: N mapped, N gone, N WRONG`; any WRONG makes it
  write nothing (exit 3). `savecheck` names the method and the reason (`frame (27, 2) -> (30, 2)`: a method a
  saved task can wait in got a different frame size; `call`: a different call after a return address).
- **The build id.** Pick one in (release, release + 0xFFFFF], for x3story 1806600000 that is 1806600001 ..
  1807648575. x3rw's next release is at least release + 0x100000, so it can never take your id; your id is above
  the release, so the release's saves map into your object. Do not use x3kc's default (the current time): a later
  x3rw release could get the same id, and a save of your mod would then load unmapped into it.
- **Rules for savegames** ([kc.md "Mods and savegames"](https://github.com/DIMOSUS/x3kc/blob/main/docs/kc.md#mods-and-savegames-x3kc-compile---base)):
  fields only at the end of a class, no class removed or renumbered, no new local in a method a saved task can wait
  in. A field or class your mod adds is stamped with your build by `--base`. From your second release on (compiled
  `--base` on your first), write that stamp explicitly in the source: `var myField = 0 @0x6B9DEE99;` (your first
  release's build in hex, here 1805512345). Without it x3kc gives the field the default `#stamp`, and saves of the
  plain x3rw release would be read as if they had the field. This matters for fields added to existing classes;
  objects of a class your mod added do not exist in older saves. `compile --base` checks this: a new field whose
  explicit stamp is at or below a build whose saves the base loads is refused (exit 3; `--force` overrides); an
  unpinned new field gets a note with the exact `@0x...` to write, and the next build on that base refuses it while
  still unpinned; a changed stamp of a base field and a `--build` below loadable saves are refused; a stamp above
  `--build` and the default build id (base + 1) warn.
- **What players' saves do.** A save records the object's build id. Your object loads saves of x3rw's release (and
  every release back to x3rw's save root) through the PTCH records `--base` copied. Saves made with your mod load
  only into your object or a later build compiled `--base` on it: removing the mod, or an x3rw update that replaces
  the object, refuses them (the game shows them as incompatible; nothing breaks). Tell players.
- **x3rw updates.** A new x3rw release brings a new x3story. Your old object in `02.cat` still wins over it and
  hides the update: rebuild the mod on every x3rw release (merge as below, with the old x3rw release as the base
  side). Your new build can be `--base` on the new x3rw release (plain x3rw saves load, your old mod saves do not)
  or on your previous mod build (your saves load, saves of the plain new release do not): `--base` takes one base.

**Install.** Pack the object into the mod's catalogue, numbered with the next free number of the mod folder (`02`
when no other mod is installed; [file_system.md](file_system.md#installing-a-mod)):

```
x3kc cat mymod/addon_mod/02.cat --pack L/x3story.obj=out/x3story.obj                  # AP
x3kc cat mymod/addon2_mod/02.cat --pack addon2/L/x3story.obj=out/x3story.obj          # FL (or loose addon2_mod/L/)
```

Copy `02.cat` and `02.dat` into `<AP>\addon_mod\` (FL `addon2_mod\`): the game then loads the mod's x3story above
x3rw's `01.cat` (the log's `kc object x3story loaded` line shows the build). Only one x3story can win: two KC mods
must be merged into one object. While developing, skip packing: `-kc <folder>` loads
`<folder>\x3story.obj` (and the other object names) before every catalogue ([testing.md](testing.md)).

## Merging a vanilla mod's KC changes into x3rw

A mod made for vanilla AP or FL ships a changed `x3story.obj` built on a stock object. Port it with a three-way
merge of decompiles: stock (the merge base), x3rw (ours), the mod (theirs). Decompile all three with the same
names and with the stock object as `--names-from`, so the numbered identifiers line up:

```
x3kc cat "<AP>/addon/04.cat" l/x3story -o stock              # the stock object the mod was built on
x3kc cat mod/08.cat l/x3story -o modobj                       # the mod's object, wherever it ships it
x3kc decompile stock/l/x3story.obj m/stock --names auto --no-offsets --split
x3kc decompile modobj/l/x3story.obj m/mod --names auto --no-offsets --split --names-from stock/l/x3story.obj
x3kc decompile pkg/l/x3story.obj m/x3rw --names auto --no-offsets --split --names-from stock/l/x3story.obj
```

The base must be the object the mod was built on. AP's last stock object is in `addon\04.cat` (build 1510658513);
FL mods are usually built on the community patch's `addon2\06.cat` object, else `addon2\03.cat`. The `build`
lines of the mod's `.ptch` (decompile output) list the builds it maps saves from: its base is among the last ones.
(`x3kc extract` gives the highest layer's object: x3rw's or an installed mod's.) A mod built on a community patch
may be built on an older patch release than the one installed: then triage against several bases
([porting_mods.md](porting_mods.md)). Then let
git do the merge, part by part (bash; Git Bash on Windows):

```
mkdir m/merge && cd m/merge && git init -q -b stock && git config core.autocrlf false
cp ../stock/* . && git add -A && git commit -qm stock
git checkout -qb x3rw && git rm -rq . && cp ../x3rw/* . && git add -A && git commit -qm x3rw
git checkout -q stock && git checkout -qb mod && git rm -rq . && cp ../mod/* . && git add -A && git commit -qm mod
git checkout -q x3rw && git checkout -qb merged && git merge mod
```

Resolve, in this order:

1. `x3story.pool`, `x3story.ptch`, `@header.kc`: take x3rw's (`git checkout --ours x3story.pool x3story.ptch
   @header.kc`). The pool is append-only (saves store string offsets): the compiler appends the mod's new strings
   itself. The `#object` line and the PTCH records come from the `--base` build.
2. `x3story.kcs` (the part order): keep both sides' lines; a class part must come after its parent's part.
3. Code conflicts: by hand, reading both sides. Expect many where the mod fixed the same stock bugs x3rw fixed.
4. **Stamps.** Delete the `@0x...` stamp the mod's decompile put on every class and field the mod added (they carry
   the mod's old build, below x3rw's release: saves of x3rw would then be read as if they had those fields).
   `--base` stamps them with your build; `compile --base` refuses a stale one (see "Building a KC mod").
5. **Frames.** A function line that gained `frame N` changes the method's frame size; `savecheck` reports it as
   WRONG when a saved task can wait in that method. Rewrite that change without the extra locals (or keep x3rw's
   side).
6. **What git cannot see.** x3rw's history is not stock + patches: a clean merge can bring back something x3rw
   removed on purpose. Review every auto-merged hunk (`git diff x3rw merged`), and check
   [differences_from_vanilla.md](differences_from_vanilla.md).

Then compile `--base pkg/l/x3story.obj` as in "Building a KC mod", and run `x3kc smoke pkg/l/x3story.obj
out/x3story.obj` ([testing.md](testing.md#checking-without-the-game)).

Objects made by an optimizing compiler share method tails (one method jumps into another's code). The decompiler
writes such a method as asm with the jump as `jf Class::Method + 0x1a5` and the functions with their table rows
(`function MenuAction() row 1 frame 5 asm {`; [kc.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/kc.md)); it
compiles back, but git merges of asm are useless. For a mod with hundreds of changed methods merge per method
instead of per line: [porting_mods.md](porting_mods.md).

What to expect for an AP x3story mod with a few dozen fixes: conflicts in `@header.kc`, the pool, the PTCH file and
the index, few in code; WRONG sites from a method whose frame the mod grew (point 5); `smoke` differences only in the
methods the mod changed. A typical point 6 case: a mod's KC FPS counter merges cleanly back in, although x3rw
replaced that counter with the exe's own.

## MSCI scripts on x3rw

Write and build them as for the original game ([msci_manual.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/msci_manual.md)):
`x3kc msci-setup "<AP>" work` (FL: `--addon addon2`), then `msci new` / `msci build` / `msci asm`. The conventions
are the original's and x3rw keeps them: `init.*` / `!init.*` at client start and every load, `setup.*` / `!setup.*`
after a new game and every load (write them to run twice without harm), `al.plugin.*` loaders for AL plugins,
global variables and hotkeys saved with the game, slots 30 and up for your own tasks, free command ids as the
manual lists them. What differs on x3rw:

- **Where to put them.** `<AP>\addon_mod\scripts\<name>.xml` (FL `addon2_mod\scripts\`), or as
  `addon/scripts/<name>.xml` members of your mod-folder catalogue. Never edit the game's `addon\scripts`.
- **Catalogue scripts load.** The script list is the directory listing of `addon\scripts`; on x3rw the listing
  also contains the mod folder's loose names and its catalogues' members, so a script that exists only in a
  mod-folder catalogue is loaded (in the original game a catalogue-only script never loads).
- **Replacing a stock script.** Put your file in the mod folder under the stock name; the mod folder is searched
  before the game's loose files, whatever the extension. Use the stock file's extension (`.pck` for a stock
  `.pck`: plain gzip of the XML, `gzip -n -c name.xml > name.pck`): then the listing shows the name once. Do not
  rename the game's `.pck`. If x3rw already ships its own version of that script (table above), start from
  x3rw's: `x3kc cat "<AP>/addon_mod/01.cat" scripts -o pkg`, `x3kc unpck pkg/addon/scripts pkg/xml`, `x3kc msci dis
  work/msci_db.json pkg/xml/<name>.xml`.
- **Signatures.** The loading rules are the original's (unsigned scripts without `!` load only in a game marked
  modified). x3rw's x3story is not the file `addon\x3files.xml` signs, so the game's file check marks the game
  modified, and x3rw's own unsigned scripts load: so do yours *(read from the scripts' file check; unverified in a
  running game)*.
- **x3rw's own commands.** FL x3rw adds MSCI commands 3400-3408 (ship modifications, `get ship mod`, `set ship mod`,
  `has ship mod`, ...). `x3kc msci-setup` reads the mod folder by default, so its database has them and scripts
  using them assemble (`--no-mod` gives the stock database). See [differences_from_vanilla.md](differences_from_vanilla.md).
- **Logging from MSCI.** `write to log file #N` writes `log0000N.txt` into the user folder
  (`Documents\Egosoft\X3AP` / `X3FL`), as in the original; x3rw's own log does not see MSCI output
  ([testing.md](testing.md)).

## Mission Director on x3rw

Write cues as `.xmd` and build the XML with `x3kc md asm` ([md.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/md.md)).
Loading is the original's (x3story `CueDirector.Load`, on a new game and on every load):

1. the required files listed in `addon\director\mdfiles.txt`, then
2. every `*.xml` / `*.pck` of the `addon\director` listing, skipping names already loaded; on x3rw the listing
   includes the mod folder's loose files and catalogue members, as for scripts.

A file must have a `<director>` root and a `<cues>` node. Its `<signature>` is checked only while the game is not
marked modified; on x3rw it is marked (above), so edited and new unsigned files load. A cue is created when its
game and map filters (`game="..."`, plot/noplot/custom) match. Load errors go to `x3rw.log` with the file:
`mission director error: director file '<file>': ...` (no director node, no cues, unknown elements, a file refused
for its signature), XML errors as `xml error (<file>): line N: ...` (the line counts from the `<cues>` tag). Runtime
cue errors are logged once per cue and problem (`mission director error: cue <name>: ...`; the director's lines carry
the `script dprintf <location>: ` prefix in front). Still run
`x3kc md asm` (it checks elements, attributes, braces and cue references with file:line) before starting the game. Put new files at
`<AP>\addon_mod\director\<name>.xml`. To change a director file x3rw already ships (table above), start from x3rw's
version (`x3kc cat ... director -o pkg`, `x3kc md dis`), not from the stock one.

## Text pages

MSCI and MD texts come from `t` files as in the original; x3rw uses page file 9500. Choose page and file ids per
[texts_and_ids.md](texts_and_ids.md); put the files in `<AP>\addon_mod\t\` (FL `addon2_mod\t\`).
