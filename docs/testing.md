# Testing a mod: running the game, the log, script debugging

Describes x3rw at engine commit `f6e33559a`. Order of work: check with the tools first (no game needed), then run
the game on a copy of a save, then read the log.

## Checking without the game

All of these run on x3kc alone ([checking.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/checking.md)):

| What | Command | Catches |
|---|---|---|
| KC build | `x3kc compile ... --base <x3rw object> --target x3_src-ap` | syntax, the bytecode verifier, natives x3rw does not have, broken savegame return sites (exit 3) |
| Why saves break | `x3kc savecheck <src> <x3rw object> --target x3_src-ap` | each WRONG site with its method and reason |
| Every method | `x3kc smoke <x3rw object> <your object>` | a method that now fails, hangs or behaves differently; AP x3story: about 40 s |
| Your class or method | x3kc's VM emulator from Python (`kcvm.VM`, `vm.call`, `vm.natives[...]`, `vm.overrides[...]`) | logic, control flow, what it calls; example: [`examples/hud_hull_gauge/emulate.py`](../examples/hud_hull_gauge/emulate.py) |
| Old saves after a change | `vm.migrate(new_obj)` in the emulator | a saved task that cannot continue in the new build |
| MSCI script | `x3kc msci new` / `msci build` / `msci check-types`; `kcmsci.Msci(vm, db).run_text([...])` runs it through the game's own interpreter | assembler errors, types, logic |
| Mission Director | `x3kc md asm <file.xmd>` | unknown elements and attributes, braces, cue references, with file:line |

Type tables and texts, with this repository's [tools](../tools/README.md):

| What | Command | Catches |
|---|---|---|
| Type tables | `python tools/x3validate.py <game> --mod <mod> [--base-mod <previous release>]` | values that shift or stop a table, broken references between tables, missing bodies and scenes, name texts, moved or removed rows (savegames) |
| Texts | `python tools/x3texts.py <game> --mod <mod> check` | text references that do not resolve, files never loaded or shadowed |

`smoke` compares outcomes, so expect differences exactly in the methods you changed. The emulator has no
universe and draws nothing: B3D, SA and X2 natives answer 0 unless your test supplies them. Run the emulator and
`smoke` against x3rw's object, not a stock one.

## Running the game with a mod

The x3rw executables sit in the game folder: `X3AP_x3.exe` (AP), `X3FL_x3.exe` (FL). An installed mod lives in the
mod folder, `<AP>\addon_mod\` / `<FL>\addon2_mod\` ([scripts.md](scripts.md#what-x3rw-ships)). While developing,
point the exe at your build output instead of packing and installing every time:

| Key | Effect |
|---|---|
| `-kc <dir>` | `<dir>\x3story.obj` (and `x3galedit.obj`, `x3intro.obj`, `x3config.obj`, each if present) is loaded before every catalogue |
| `-overlay <dir>` | a folder in the game folder's layout laid over it (AP `addon\scripts\`, `addon\director\`, `addon\t\`, `L\x3story.obj`; FL under `addon2\`): above the mod folder |
| `-mod <dir>` | another folder as the mod folder (it must exist; without the x3rw package's `shaders\` and `fonts\` in it the exe stops at start-up) |
| `-gamedir <dir>` | the game folder, when the exe is started elsewhere |
| `-noabout` | no launcher dialog |
| `-skipintro` | no intro movie |
| `-window -x 1280 -y 720` | windowed |
| `-faststart 0` | straight into a new game with game start 0, no menu |
| `-fpscounter` | x3rw's FPS counter |

Relative paths in these keys are relative to the folder the exe was started in. A command line for a test of a KC
and MSCI mod (PowerShell 5.1, one line):

```
cd "D:\Games\X3 Terran Conflict"; .\X3AP_x3.exe -kc D:\mymod\out -overlay D:\mymod\overlay -noabout -skipintro -window -x 1280 -y 720
```

`D:\mymod\overlay\addon\scripts\plugin.mymod.xml` is then read before everything else. `-kc` and `-overlay` are
the same for FL (`X3FL_x3.exe`, overlay paths under `addon2\`).

**Saves while testing.** The game writes saves into `Documents\Egosoft\X3AP\save` (FL `X3FL\save`) whatever the
keys. A save made with a development object loads only into an object compiled `--base` on it or into the same
object, so keep copies of the saves you test on, and do not overwrite your playing saves with test runs. A save
the running object cannot load is shown as incompatible in the load menus and refused; the game goes on.

## The log: `x3rw.log`

x3rw writes `x3rw.log` into the mod folder on every run (`x3rw_previous.log` is the run before; a log rotates
there at 8 MB; when the mod folder is not writable, the saves folder in Documents). Every line starts with the
time. Script lines:

```
kc object x3story loaded: build 1805512399, 2311861 bytes, crc32 faff0b21, file D:\mymod\out\x3story.obj
script dprintf kc[x3story 0x1be0ac 9500:Draw]: hull gauge: draw 100, screen width 1024
kc error: the receiver's class has no method of this name: the call answers 0 - GetOwner in task 15865589 at kc[x3story 0x51695 702:__runScript msci=plugin.st.ex.Nat.wares:42]
kc error   at kc[x3story 0x37d62 702:RunScript]
kc error   at kc[x3story 0x36610 700:StartScript]
```

- `kc object ... loaded`: which object and build is running, and from where (`file` only for `-kc`). Check this
  first: it proves your object, not x3rw's, was loaded.
- `script dprintf <location>: <text>`: `SE_Dprintf(format, ...)` from KC; `SE_DMprintf(mask, ...)` is filtered by
  the debug print mask. `script assert <location>: assertion failed ...`: `SE_Assert(condition[, format, ...])`
  with the call chain.
- `kc error: <reason> in task <id> at <location>` and one `kc error   at` line per caller: an error the VM handled
  for the script (a method not found by name, an unknown opcode, the stack limit, a native the exe lacks, a return
  into a deleted object's frame). Repeats are counted (`kc error (N times)` at the 10th, 100th, ...).
- A location is `kc[<object> 0x<pc> <class id>:<method>]`. In the interpreter of MSCI scripts it adds
  `msci=<script>:<index>` (the 0-based line of the script's code array; `x3kc msci dis` shows the lines), but only
  for x3story objects whose layout the exe knows: x3rw's released ones. With your own x3story loaded the `msci=`
  part is missing.

**Source lines.** `x3kc symbolize` rewrites locations to `File.kc:line:col Class::Method` with the debug sidecar
that `x3kc compile` writes beside every object (`<name>.kcdbg`):

```
x3kc symbolize x3rw_previous.log x3rw.log                  # -kc objects: the sidecar beside the loaded file
x3kc symbolize x3rw.log --dbg D:\mymod\out                 # sidecars named <name>.kcdbg in that folder
```

which gives `script dprintf HullGauge.kc:73:9 HullGauge::Draw: ...`. A sidecar is used only when its identity
(size, crc32) is the loaded object's. x3rw's released objects have theirs in the package:
`x3kc symbolize x3rw.log --dbg "<AP>\addon_mod\kcdbg"` (FL `addon2_mod\kcdbg`) symbolizes a player's log of the
plain x3rw (the error above becomes `ScriptObject.kc:13136:25 ScriptObject::__runScript
(msci=plugin.st.ex.Nat.wares:42)`). A package without `kcdbg\`: compile the decompile with `--check`
([scripts.md](scripts.md#getting-x3rws-kc-sources)) and rename `check.kcdbg` to `x3story.kcdbg` (same bytes, same
identity).

**Other lines worth searching for.**
- `mission director error: ...` / `mission director warning: ...`: a director file that did not load (with its
  name; XML errors as `xml error (<file>): line N: ...`, counted from its `<cues>` tag) and runtime cue errors, once
  per cue and problem ([scripts.md](scripts.md#mission-director-on-x3rw)). The director writes them through
  `SE_Dprintf`, so each line starts with `script dprintf <location>: ` before the text; search for the text.
- `model warning: effect '<name>' has no row in surface.remap ...`: model parts that are invisible
  ([shaders.md](shaders.md), section 5).
- `x3 shaders: ...`: a shader effect that did not load or compile.
- `Catalogue <file> cannot be read` / `... is not mounted`: a broken catalogue
  ([file_system.md](file_system.md#the-layers)).

**What the log does not show.**
- MSCI scripts' own output: `write to log file #N` writes `log0000N.txt` into `Documents\Egosoft\X3AP` (FL
  `X3FL`), as in the original game; `write to player logbook` goes to the in-game logbook.
- Text ids that miss: a `ReadText<page>-<id>` placeholder shows on screen only; check texts with
  `tools/x3texts.py check` before the game ([texts_and_ids.md](texts_and_ids.md)).
- Why the game counts as modified: the original's `modified.txt` mechanism (x3kc msci_manual "Signature and
  modified") is unchanged.

**Other files.** `%TEMP%\x3_gpu.log` holds the hitch log in every build: one line for each frame whose game
thread took more than 30 ms, with the slowest script runs by raw location (symbolize them the same way); it is
the only script profiling a released build has. A crash writes `crash\X3Crash_<AP|FL>_<time>.dmp` and `.txt` into
the mod folder (the newest five are kept) and the game's own `X3Crash.log` (the script call stack, raw locations)
into the game folder.

## Live debugging: what a player-modder has

The live script tools are part of x3rw's **ScriptDebug** build: the same game with the debugger compiled in. The
release package ships it beside the normal exes as `X3AP_x3_scriptdebug.exe` / `X3FL_x3_scriptdebug.exe` (it runs on
the same packed KC objects and mod folder, keys as above), with the KC objects' sidecars in `addon_mod\kcdbg\`
(FL `addon2_mod\kcdbg\`). Start it instead of the normal exe and attach with
`x3kc dbg --dbg "<AP>\addon_mod\kcdbg" ...` (your `-kc` object: its own sidecar beside it); the client is documented
in x3kc [debugging.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/debugging.md). Players run the normal exe,
which pays nothing for the debugger:

| Tool | ScriptDebug exe | Normal exe |
|---|---|---|
| Log lines, `x3kc symbolize` | yes | yes |
| Hitch log (`x3_gpu.log`) | yes | yes |
| `x3kc dbg`: breakpoints, stepping, locals, eval, watchpoints, MSCI breakpoints (`dbg msci break`) | yes | no |
| Script profiler (`x3kc dbg profile`) | yes | no |
| Hang watchdog (`x3kc dbg hang`, the `script hang` log entry) | yes | no: a script loop without a wait freezes the game with no log line; kill the exe |
| Hot reload of KC methods, object histories, world snapshots | yes | no |
| Mission Director debugging (`x3kc dbg md tree / why / break`) | yes | no |

A package older than this build has no ScriptDebug exe; then, or when the bug shows only with the normal exe:

- **A hang** (the game stops, the window stops answering, the log ends): the loop is a KC or MSCI loop without a
  waiting command. Find it offline: `x3kc smoke` reports methods that hang on the emulator; run your MSCI script
  through `kcmsci` (it stops a script that never returns after 1000 steps); every long MSCI loop needs a waiting
  command in each pass ([msci_manual.md "Pitfalls"](https://github.com/DIMOSUS/x3kc/blob/main/docs/msci_manual.md#pitfalls)).
- **Where a value goes wrong:** add `SE_Dprintf` lines in KC (a `-D DEBUG` build with `#ifdef DEBUG` around them
  keeps them out of the release; [kc.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/kc.md)), `write to log
  file` in MSCI.
- **Why a cue never fires:** check the `.xmd` with `x3kc md asm`, then its parent cue and its event conditions by
  reading ([md.md "The cue map"](https://github.com/DIMOSUS/x3kc/blob/main/docs/md.md#the-cue-map) explains which
  KC tables a cue becomes); a cue with an event condition is checked only when its event comes.

## A test run, step by step

1. Build; `savecheck` clean; `smoke` differences only where you changed code; your emulator test passes.
2. Copy a save of the current x3rw release out of `Documents\Egosoft\X3AP\save` (keep the original).
3. Start the exe with `-kc` / `-overlay` on your build output, windowed, `-noabout -skipintro`; load the save.
4. Exercise the change in every view it touches (cockpit, external views, menus, after a load, after a sector
   change).
5. Close the game; read `x3rw.log` from the top: your `kc object` line, then any `kc error` / `script assert`;
   `x3kc symbolize` it. Check `log*.txt` in the user folder for MSCI output.
6. Load the save again with your object to see that state survives a save and load (`Client.Restart` path).

**A new-game-only mod** (a replaced universe, reordered type rows, a KC object compiled without `--base`): there is
no save to load, and x3rw's headless test stand is not part of the release. Start a new game directly with
`-faststart 0 -noabout -skipintro -window` (game start 0; another start's index for others), let it run a few
minutes at time acceleration (SETA) in a sector with traffic, then save, quit, start again and load that save.
Read `x3rw.log` after each run as in step 5.
