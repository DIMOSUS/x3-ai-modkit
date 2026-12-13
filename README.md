# x3-ai-modkit

**An SDK whose first user is an AI agent.** Give this repository to a coding agent (Claude Code, Codex or similar)
together with your copy of the game, describe the mod you want in plain words, and the agent does the technical
work: data tables, scripts, missions, texts, models, shaders, packaging and checks.

It is made for **X3 Engine Rewrite (x3rw)**: X3: Albion Prelude and X3: Farnham's Legacy on a rewritten 64-bit
DirectX 12 engine. Because the engine was rebuilt from source, everything here comes from the engine itself, not
from forum folklore: the data formats are generated from the game's own loaders, and the tools reproduce what the
game really reads.

## What you can ask for

Examples of requests an agent can take from start to finish with this kit:

- *"Make all M3 fighters 20 % faster and their shields weaker, and keep the balance between races."*
- *"Add a new laser that only Split M6 ships can mount, sold at Split equipment docks, with its name in every
  language of the game."*
- *"Add a hull integrity gauge to the HUD next to the speed indicator."*
- *"Add a new sector between Argon Prime and Home of Light with a shipyard and a trading station."*
- *"Give Teladi stations a darker paint scheme."*
- *"This old mod crashes on x3rw: port it."* The kit has a step-by-step porting playbook.
- *"Some ship names show `ReadText` in my mod: find and fix every broken text."*

And a request on the scale of a whole mod:

> *"Add an independent corporation that buys damaged ships, repairs them at its own shipyards and sells them on.
> Create several stations and a trading fleet for it, and a story chain in which the player gets to know it. Keep
> existing savegames working, and add texts in every language of the game."*

The kit gives the agent what such a request needs: new wares and stations in the data tables, sectors and jobs on
the universe map, the corporation's logic in KC or MSCI, the story as Mission Director cues, texts in every
language, the rules for adding all of it to a running game, and the checks for each part.

How independent the agent can be, judging by the tools and docs here (not by measured runs):

| Task | Agent autonomy |
|---|---|
| Ship, weapon and equipment balance; new wares; economy | very high |
| New sectors, jobs, NPC behaviour, Mission Director missions, new KC game logic, HUD elements, materials | high |
| Porting old global mods | medium to high (see the [porting playbook](docs/porting_mods.md)) |
| New high-quality 3D models | low to medium: the agent places and wires models, an artist makes them |

## What is inside

- **[AGENTS.md](AGENTS.md)**: the agent's entry point. One short map that sends it to the one document a task
  needs, so economy work does not load shader docs into its context.
- **[docs/](docs/)**: how the game works, written for an agent that must act on it. It covers the game layout and
  file read order, data tables, texts, savegames, scripts (KC, MSCI, Mission Director), the HUD, scenes and models,
  shaders, the universe map, jobs and the economy, testing, and porting mods.
- **[reference/](reference/)**: every `T*` data table of both editions, field by field (index, type, meaning,
  version, references, limits), plus every text page. Generated from the engine's loaders for each release and
  stamped with its commit; machine-readable JSON included.
- **[tools/](tools/README.md)**: command-line tools with `--json` output for agents.
  - `x3files.py`: which file the game really reads for a path, across catalogues, loose files, the mod folder and
    installed mods; what a mod overrides; extraction.
  - `x3texts.py`: text checks as the game resolves them: unresolved references from scripts, missions and tables,
    missing translations, id collisions, the text files that never load, previews in every language.
  - `x3types.py` / `x3validate.py`: one parser for the data tables, and a validator for counts, cross-table
    references, limits, unique ids and save-safe edits.
- **[shaders/](shaders/README.md)**: the open content shaders and their compiler. Change how ships and stations are
  painted and lit, compile, and ship the result in your mod.
- **[examples/](examples/)**: a working HUD element with an emulator test, and a paint variant for the surface
  shader.

Related tools, used by the docs:
- [x3kc](https://github.com/DIMOSUS/x3kc): KC decompiler and compiler (with savegame-compatibility checks), MSCI and
  Mission Director as text, a script VM emulator to test changes without the game, and the script debugger client.
- [x3model](https://github.com/DIMOSUS/x3model): models and scenes to FBX and back.
- [x3wcx](https://github.com/DIMOSUS/x3wcx): catalogues in Total Commander.

## What the engine adds for mods

Limits and failures of the original engine that X3 Engine Rewrite removes:

- **64 laser compatibility classes** instead of 32. Ship and turret masks are 64 bits, so a mod can add weapon
  classes that fit only the ships it chooses; the weapon menu shows the extra classes in a second row.
- **Saves survive changed scenes**: a mod may change a ship's or station's docking ports or a cockpit scene, and
  existing savegames still load.
- **Mod catalogues larger than 2 GB** load.
- **Missing translations fall back to English** instead of showing `ReadText`.
- **Errors are reported, not swallowed**: Mission Director load and runtime errors, XML errors with line numbers,
  unknown effect names and broken catalogues all go to `x3rw.log`.
- **Open content shaders** that a mod can change and ship.

Details: [docs/differences_from_vanilla.md](docs/differences_from_vanilla.md).

## How an agent checks its own work

1. **Static checks**: the data tables (`x3validate.py`), texts (`x3texts.py`), what overrides what (`x3files.py`),
   and KC compiled with savegame checks (`x3kc compile --base`).
2. **Without the game**: x3kc's emulator runs the game's script VM. The HUD example tests that its element is built
   once, updates on change and survives a save load.
3. **In the game**: the game reports Mission Director, XML, effect and catalogue errors in `x3rw.log`. The script
   debugger builds of the game add breakpoints, stepping and a profiler for KC, MSCI and Mission Director.

## Script debugging and profiling in the running game

Every release of X3 Engine Rewrite ships a second executable per edition, `X3AP_x3_scriptdebug.exe` /
`X3FL_x3_scriptdebug.exe`. It is the same game with a live script debugger built in. It plays and saves like the
normal one, only slower. Next to it, the release ships each KC object's debug info (`addon_mod\kcdbg\`, FL
`addon2_mod\kcdbg\`): class, method, field and local variable names and line tables, a PDB for the game's scripts.
[x3kc dbg](https://github.com/DIMOSUS/x3kc/blob/main/docs/debugging.md) connects to the running game from the command
line, so a person or an agent can drive it:

- **Breakpoints** by `File.kc:line`, `Class::Method`, function or address. They can be conditional (any KC expression
  evaluated in the hit frame), stop on the Nth hit or only for one object, and fire once. **Tracepoints** log values
  and go on without stopping.
- **Line-by-line stepping** (over, into, out), the call stack of every task, locals, fields and globals, and KC
  expressions or whole blocks evaluated in the stopped frame.
- **Watchpoints** on fields, globals, array or table elements and whole containers, and recorded **change histories**
  of an object, captured while the game runs on.
- **MSCI scripts**: breakpoints on the line numbers of the in-game script editor, the script's variables and stack.
- **Mission Director**: the live cue tree with states and instances, breakpoints on a cue's activation or on one
  condition or action, cue variables, and **why** a waiting cue does not fire, with each condition evaluated
  read-only.
- **Script profiler**: time per method, native, MSCI script, task or object, frame series, folded stacks and
  speedscope flame graphs.
- **Hang watchdog**: a script that runs too long without waiting is logged with its stack, and can be stopped and
  inspected.
- **Hot reload**: changed KC methods are compiled and swapped into the running game, with no restart.
- **Snapshots and diffs** of the whole script world (objects, globals, containers, tasks) to see what an action
  changed.

The normal executable keeps a crash and script-error log. `x3kc symbolize` turns its raw script locations into
`File.kc:line` with the same debug info.

The kit was tested by porting a large global mod (ComboMod for Farnham's Legacy) with nothing but these documents and
tools. Every gap that test found went into the docs, the tools or the engine.

## Getting started (no programming needed)

1. Install X3 Engine Rewrite over your X3: Albion Prelude and/or Farnham's Legacy.
2. Install a coding agent (for example Claude Code or Codex) and Python 3.8 or newer.
3. Clone this repository and [x3kc](https://github.com/DIMOSUS/x3kc) next to each other.
4. Open the agent in this folder and tell it where your game is, for example: *"My game is in
   D:\Games\X3 Terran Conflict. Read AGENTS.md, then add ..."*
5. Ask the agent to work on a copy of your saves and to show you what it changed before you install the mod.

The repository contains no game files: the tools read your installation. X3, Albion Prelude and Farnham's Legacy are
trademarks of Egosoft; this is a fan project, not affiliated with Egosoft.
