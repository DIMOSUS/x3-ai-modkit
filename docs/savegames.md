# Savegames and mods

Describes **x3rw at engine commit `f6e33559a`**: KC releases `x3story` 1806600000, `x3galedit` 1805500000, `x3intro`
1804400000, both editions. What a mod may change without breaking existing saves of x3rw, what breaks them, and
what uninstalling does. Tools: [x3kc](https://github.com/DIMOSUS/x3kc) (`compile --base`, `savecheck`; its
[docs/kc.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/kc.md) "Mods and savegames" is the reference for the
KC rules and is not repeated here).

## x3rw's own policy

- **Save root: build 1800000000** (the forum release). Saves of the stock games and of every x3rw build before it
  never load; the menus mark them "Incompatible save" and refuse them without ending the game.
- Every later x3rw release is compiled `--base` on the one before, so saves of the root and of every release since
  load in it (remapped). Releases so far: x3story 1800000000, 1801100000, 1802200000, 1803300000, 1804400000,
  1805500000, 1806600000; x3intro / x3galedit 1800000000, 1801100000, then x3intro 1804400000 and x3galedit 1805500000. A new
  release id is at least the previous one + 0x100000; ids so far are round numbers.
- Saves made with an x3rw development build (an id between two releases) are refused by released objects.

A mod inherits this: whatever it ships must keep loading the saves the player already has, or say clearly that it
needs a new game.

## How a save loads (what decides compatibility)

1. **Header.** The save names its KC object (`x3story`) and that object's build id. The game resolves the object it
   would load now (the top layer: a mod's catalogue, x3rw's `01.cat`, the game's catalogues). The save loads only if
   the build ids are equal or the object carries a PTCH record for the save's build; otherwise the load menus show
   "Incompatible save" and refuse it (checked before anything is left; no crash).
2. **Script state.** Every KC object, array, table and string, the static fields of classes, the tasks with their
   stacks. With a different build the task addresses are remapped through the PTCH record, and a field is read from
   the save only if its **stamp** is at or below the save's build; other fields keep their initial values. An
   instance of a class the object no longer has crashes the load; static fields of a missing class fail it.
3. **Type tables** are re-read from the current files before the universe. Every object is saved as its id, class
   and **type row index**; the row is not checked against the table.
4. **Universe.** Every object of the world with its class data, and the galaxy map (each sector's gates and owner).
   Ships, docks and factories store their docking-port records with their count; the load reads every saved record
   and keeps as many as the **current** type's scene has ports (type files below). Every object's node tree (its parts, their bodies by
   name, positions, part indices) is saved and restored as saved, not rebuilt from the current scene.
5. **After loading**, the scripts restart: text pages are loaded again; MSCI scripts are re-read from the files and
   `init.*`, `!init.plugin.*`, `setup.*`, `!setup.*` run again; director files are re-read (cues refreshed with the
   new definitions, new top-level cues created, cues found in no file destroyed); `maps\WareTemplate.xml` is re-read.

A failure in steps 2-4 (a stream that no longer matches the data) ends the game with a load error. Only step 1 is
checked by the menus.

## What a mod may change, and what breaks saves

### KC objects (`x3story`, `x3galedit`, `x3intro`)

A KC mod replaces x3rw's whole object; only one `x3story` loads, so two KC mods must be merged into one object.

| Safe (with `x3kc compile --base`) | Breaks saves |
|---|---|
| Compile on the object the player's saves were made with: x3rw's release (first version of the mod) or the mod's previous version. The new object gets a new build id and PTCH records for its base and every record the base had. | A plain compile (no `--base`): every existing save is refused. |
| Add fields **at the end** of a class that already has fields of its own, with an explicit stamp (below). | Removing, reordering or inserting fields; adding a field to a class that had none of its own (old objects get null, B19 in x3kc's docs). |
| Add globals and classes (stamped). Change method bodies. | Removing or renumbering a class whose objects a save may hold; changing a class's parent. |
| Change code of a method no task can wait in. | A new local, or any frame change, in a method a task can be suspended in (x3kc stops with exit 3 and writes nothing). |
| Change an initial value (reaches only new objects). | - |

**Stamps: give every field and global the mod adds an explicit stamp, `@<id>`, and keep it forever.** `<id>` is
the build id of the mod version that first adds it (any value in (its base's build, that build]). Without an
explicit stamp x3kc stamps a new field only while it is new against the base; the next version, compiled on the
previous one, gives it the default stamp, and saves of the x3rw release under the mod then read a cell they do not
have. `compile --base` guards this: v1 prints the exact `@0x...` to write for every unpinned new field, and v2
compiled on v1 refuses a field still unpinned (exit 3). A decompiled object shows the stamps, so working from `x3kc decompile` of the previous version
keeps them.

**Build id.** Pass `--build` yourself. x3kc's default is the current time but above the base's builds, which today
is the base's id + 1 for every mod built on the same x3rw release: two mods would share an id, and a save of one
would load unremapped in the other (x3kc warns when it falls back to base + 1, and refuses a `--build` below a
build whose saves the base loads). Choose an id above the base and below the next possible x3rw release (base +
1 .. base + 0xFFFFF), not a round number, and keep later versions of the mod increasing. Ids must stay at or below
0x7FFFFFFF.

**When x3rw releases a new version** (say R2 after the mod's base R):
- The player who keeps the mod installed keeps running the mod's object: none of x3rw's KC changes since R arrive
  until the mod is updated.
- Update the mod by merging its changes into x3rw R2's sources (decompiled R2 object) and compile
  `--base <the mod's previous object>`. That keeps saves of the mod's previous version and of R and older releases
  loading. Saves made with plain x3rw R2 do not load in it (one base only); they were not made with the mod anyway.
- Fields x3rw added since R carry stamps chosen for x3rw's chain (e.g. R + 1). **Re-stamp each of them to the
  mod's new build**, else the mod's previous saves (build above R) would be read as holding those fields.
  `compile --base` refuses a new field whose stamp is at or below a build the base loads saves of (exit 3;
  `--force` overrides), so it names each one.
- Check with `x3kc savecheck <sources> <previous object> --target x3_src-ap|x3_src-fl` before compiling.

### Type files (`types\T*.txt`, `IconTypes`, ...)

| Safe | Breaks saves |
|---|---|
| **Append** rows at the end of a table. | **Inserting, removing or reordering rows**: every saved object and every script reference (wares in cargo, production, blueprints) points at a row index, which then names another type, or none (not checked: wrong objects or a crash). |
| Change values of existing rows: they apply to existing objects at the next load (speeds, prices, shields, lasers' damage, masks). | Changing the **order of docking ports** of a used type: saved dockings and scripts that address a port by number name another port. |
| Change a type's scene keeping its port count and order: saves load; existing objects keep their saved node trees (a changed body file shows on them, a changed scene layout only on objects created afterwards). | |
| Change the **number of docking ports** (the scene, or a scene column pointing at another scene): saves load. On existing objects, records past the new count are dropped, and added ports stay empty and unusable (nothing docks there) - only objects created afterwards get working new ports. A ship docked at such an object stays docked (a port record holds no docked ship); for a port that is gone the docking natives answer failure, and the ship's docking script decides what follows. Prefer an appended row when the ports matter. | |
| Change a ship's **cockpit scene**, the player's ship included: saves load; the player's cockpit is rebuilt from the new scene when the save's parts do not match it. | |

Values a script copies into a ship when it is created stay as created for existing ships: laser slot count and
per-slot arrays, shield slot count, laser energy. Changing a type's gun layout (gun groups, slots, turrets) leaves
existing ships with arrays of the old size; expect odd weapon menus on them. Prefer a new appended row for a
reworked ship.

### Texts (`t\`)

Not saved: pages are loaded again after every load. Adding, changing or removing texts never breaks a save; text
the game no longer finds shows as a missing-text placeholder. Do not ship x3rw's file numbers (9500, 9501) or a
whole stock page file ([texts_and_ids.md](texts_and_ids.md)).

### MSCI scripts and global variables

- Scripts are loaded by name from the files at every load. Changing a script is safe: new starts and calls use the
  new file. A script instance that is running when the game is saved keeps the code it started with (the script's
  code is part of the saved script state) until it ends.
- Keep script names stable. A renamed script is a new one: anything that looks up the old name finds nothing.
- `init.*` / `setup.*` scripts run at every load: write them so a second run changes nothing.
- Global variables and the local variables of objects live in the save. Removing a mod leaves
  them there (harmless unless another mod reuses the names).
- MSCI command ids are not saved, but scripts store them: do not take x3rw's ids 3400-3408 (FL).

### Mission Director

- Cue state and cue variables are saved with the script state; the files are re-read at every load. Changing a cue
  definition reaches existing saves (the existing cue gets the new definition). Removing a top-level cue from every
  file destroys it and its state at the next load.
- Renaming a cue is removing the old one and adding a new one: a mission in progress under the old name ends.
- Keep cue names unique across all director files (yours, x3rw's, the game's).

### Universe and maps

- The galaxy (sectors, gates, owners) and every object are in the save. A changed universe map (`maps\x3_universe`
  or a game start's map) affects **new games only**.
- `maps\WareTemplate.xml` is read at every load: a change applies to stations built afterwards.
- New sectors, gates or stations for existing saves need a script or a director cue that creates them in the game
  (`load_map`: [universe.md](universe.md#5-saves-and-running-games)).

### Models, textures, shaders, settings

Body and texture files are not saved: a changed file shows at the next load. Scenes: existing objects keep their
saved node trees; a changed docking-port count or cockpit scene loads with the limits given under type files above.
Shaders and `x3rw.ini` never affect saves.

## Uninstalling a mod

Uninstalling is deleting the mod's loose files and its catalogue pair from the mod folder, then closing the gap in
the numbering ([file_system.md](file_system.md#installing-a-mod)). What that does to saves made with the mod:

| The mod changed | A save made while it was installed, loaded without it |
|---|---|
| A KC object | Refused ("Incompatible save"): x3rw's object has no record of the mod's build. Keep a save made before installing the mod. |
| Appended type rows, and objects of those rows exist in the save | Not supported: the rows are gone, the objects point past the table (wrong objects or a crash). |
| The docking-port count of existing types | Loads; on existing objects the ports past the stock count are dropped, and ports the mod had removed come back empty and unusable. |
| MSCI scripts | Loads. Running instances finish with their saved code; nothing restarts them; global variables stay. |
| Director files | Loads. The mod's cues are destroyed at the load. |
| Texts, textures, shaders | Loads. |

Tell players which kind of mod they install: a KC or type-row mod ties their saves to it.

## Checks before release

- `x3kc compile --base ...` must end with `0 WRONG` and exit 0 (exit 3: nothing written, saves would break).
- `tools/x3validate.py <game> --mod <mod> --base-mod <previous release>` without errors: no stock row and no row of
  the previous release moved or removed ([data_types.md](data_types.md#checking-tables)).
- Load in the game ([testing.md](testing.md)): a copy of a save made with the x3rw release under the mod, and a copy
  of a save made with the mod's previous version. Fly, open the menus the mod touches, save, load that save again.
- Review the stamps of every field and global the mod added since its first version.
