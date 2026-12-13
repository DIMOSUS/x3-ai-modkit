# Game data tables (type files)

Describes x3rw at engine commit `f6e33559a` (AP and FL). The per-column reference is generated from the engine's own
loader: [reference/ap/types/](../reference/ap/types/README.md), [reference/fl/types/](../reference/fl/types/README.md),
machine-readable in `reference/<ap|fl>/types.json`. This page explains how to read and write the tables; the
reference tells you what each column is.

## Where the tables are

- Folder: `addon\types\` (AP) or `addon2\types\` (FL). Each table is `<Name>.pck` (gzip of the text) or
  `<Name>.txt`; in the same place the `.pck` is preferred. Which place wins (mod folder, loose files, catalogues)
  is in [file_system.md](file_system.md).
- The T* tables hold one row per type of an object class (`TShips` = class 7 Ship, `TLaser` = class 8 ...). The
  engine loads them once at startup, TCockpits before TShips. A missing T* table leaves its class without types.
- Other type files the engine reads (`Globals`, `Bodies`, `Components`, `Dummies`, `Flight`, `Videos`,
  `VideoLists`, `Matches`, `WareLists`, `effects`, `Sounds`, `Particles3`, ...) and the files only scripts read
  (`fonts.txt`, `Jobs.txt`, `JobWings.txt`, `hq.xml`, `WarStates.xml`, gamestart XMLs; FL: `TBoarding.txt`,
  `patch_globals.txt`) are listed in the reference index. `Bodies`, `Dummies`, `Flight`, `Matches`, `Videos`,
  `VideoLists`, `WareLists` are required: without one the game does not start.

## Text syntax

The engine reads a type file as a stream of values, not lines:

- Every value ends with `;`. Spaces, tabs and line breaks between values are skipped, so a record may span lines;
  keep one record per line anyway (all tools expect it).
- `/` starts a comment up to the end of the line, also in the middle of a value. Never put `/` in a value: paths
  use backslashes (`ships\argon\argon_TS_scene`).
- Integers: decimal, `-` for negative, `0x` hex, `%` binary. A value starting with `#` reads as 0.
- Fixed-point columns (`fixed` in the reference): a decimal number with a fraction (`0.42`); stored x65536.
- Strings: the text up to `;`; spaces are kept, tabs and line breaks are dropped.
- Enum columns accept a name from the column's name list or a number. A number must start with a digit: a negative
  number in an enum column is taken as a name. An unknown name is an error, except in FL in the icon columns and the
  TShips script class column, where it reads 0.
- Laser class sets (TShips, TCockpits): a decimal number gives classes 0..31; `0x` plus up to 16 hex digits gives
  all 64 classes (bit n = class n).

## Header, version and errors

- The file starts with `version;count;` then `count` records.
- The version selects the column layout: columns appear or disappear at version thresholds (the reference lists them
  as "read in"). FL reads some columns from every version that AP reads only from a threshold on (TDocks/TFactories
  icon, TShips variation and rotation acceleration, TLaser icon, TMissiles flags/launch delay/icon); the
  `columns_of_other_versions` in the reference shows what changes. Keep the version of the stock file you edit.
- TShips: an even version carries the view-point and gun-group blocks in the file (stock: 50); an odd version makes
  the engine build them from the ship scene and the `Components` file.
- There is no resynchronisation per line. A missing or extra value shifts every following value of the table. A
  value that is not a number where a number is expected (or the end of the file) stops the table: the rows not yet
  read stay unfilled. A count larger than the rows present ends the same way; rows beyond the count are ignored.
  After any edit, check that the record has exactly the reference's column count.

## Identity of a row

- A type is (class, row index). Objects, savegames and scripts keep it packed as `class << 16 | index`; the index
  is 16 bits. Rows are never looked up by position in the file other than this index, so **append new rows at the
  end; never insert, delete or reorder rows** (that renumbers every later type in existing savegames and in every
  script that names the type by number).
- The last column of every row, `idString` (`SS_SH_A_M3`, `SS_LASER_IRE`, ...), is the type's name for
  `WareLists`, scripts and tools that look a type up by name. Give every new row a new unique id string.
- `nameTextId` is the type's name on text page 17 ([texts_and_ids.md](texts_and_ids.md)).

## How tables refer to each other

| Column | Refers to |
|---|---|
| TLaser `bulletType` | TBullets row index |
| TBullets `ammunitionWareIndex` (flag 0x40) | TWareT row index |
| TBullets `fragmentType` | TBullets row index |
| TShips `maxShieldType` | TShields row index (the strongest shield the ship takes) |
| TShips `turretCockpit[n]` | TCockpits row index of turret n+1 |
| TShips `compatibleLaserClasses`, TCockpits `compatibleLaserClasses` | TLaser subtype column (laser class) |
| TShips `missileMask` | TMissiles subtype column (missile class = bit number) |
| TShips `maxCargoSize` | `transportClass` of every ware, laser, shield, missile it carries or mounts |
| TShips `wareListIndex` | list in `WareLists` (lists of `idString`s) |
| `engineEffect`, `impactEffect`, `launchEffect`, `destroyEffect`, `debrisEffect` | row id in `effects` |
| `fireSoundId`, `impactSoundId`, `destructionSoundId` | id in `Sounds` |
| `trail` | particle type (`Particles3`) |
| `iconId` | `ICON_*` name (list in `types.json`) |
| `videoId` | `Videos` |
| `skinId` | `Skins` |
| `race` | race id |
| TShips `shipClass` | script class `OBJ_SHIP_*` etc.: which script object runs the ship |
| TFactories products and resources | not a column: the scripts take them from `WareTemplate.xml` in the maps folder, per TFactories row |

Lasers: a laser fits a gun group when its class is in the group's laser class set and its `transportClass` is not
above the ship's `maxCargoSize`. The main gun group uses the ship's `compatibleLaserClasses`; turret groups use the
classes of their TCockpits row (a turret whose cockpit has none falls back to the ship's set). Missiles: allowed when
`missileMask` has the bit of the missile's class and the transport class fits; the loader sets bit 15 on every
non-zero mask (version 31 and later).

## Scenes and bodies

Body and scene columns (marked "body:" / "scene:" in the reference) take a file name relative to `objects\`
without extension (`ships\argon\argon_TS_scene`), a number (an existing body or scene id), or empty / `NULL` for
none. A name is matched case-insensitively against the names of the `Bodies` table and otherwise registered as a new
name; a new body needs no other registration (but see `Components` below). Models and scenes: [scenes.md](scenes.md) and
[x3model](https://github.com/DIMOSUS/x3model).

`Components` lists the laser, cockpit and docking components of each body (positions and directions). The engine
regenerates it from the bodies and scenes of all T* types only when the file is missing. A mod that adds a body
with weapon, cockpit or docking components ships a `Components` file that contains the stock entries plus the new
ones.

## Limits

From the code, per edition in `reference/<ed>/types.json` (`limits`):

- Rows per table: 16-bit index; stay below 32767.
- Laser classes: 64 (0..63). Class names `SG_LASER_*` exist for 0..31; use the number for 32..63.
- Missile classes: 32 bits of the mask; bit 15 is forced on (see above).
- TShips: at most 7 view points, 10 gun groups, 12 weapon parts per group. The loader does not check these counts;
  larger ones corrupt the row.
- Object classes are fixed (32); a mod cannot add a class or a T* table.
- Effects ids up to 65535; particle types 100; light types 1000.

## Checking tables

[tools/x3validate.py](../tools/x3validate.py) reads the tables the game reads (the layers of
[x3files.py](../tools/x3files.py): mod folder, `--install`, ...) with the engine's syntax and checks them before the
game runs. Exit code 1 when there is an error; `--json` for agents.

```
python tools/x3validate.py "<game>" --mod "<mod folder>"                                  the mod's tables
python tools/x3validate.py "<game>" --install "<mod in game layout>"                      a vanilla-style install
python tools/x3validate.py "<game>" --mod "<mod folder>" --base-mod "<previous release>"  rows of the last release kept
python tools/x3validate.py "<game>" --baseline                                            the stock tables' own findings
python tools/x3types.py "<game>" --mod "<mod folder>" TShips --rows                        what the reader takes per row
```

- **syntax**: a value that is not a number (the table stops there), fewer rows than the header's count, values after
  the last row, unknown enum names, text after a number.
- **layout**: a file version other than the stock file's; TShips view points, gun groups and slots above 7, 10, 12.
- **identity**: an empty or repeated `idString` in a table; more than 32767 rows.
- **stock-rows**: a stock row no longer at its index with its `idString` (inserted, removed or reordered rows).
  **base-rows** (`--base-mod`): the same for every row of the mod's previous version, so players' saves of that
  version keep loading ([savegames.md](savegames.md#type-files-typesttxt-icontypes-)). `--base-mod` takes the place of
  `--mod` (or of the `--install` folders when there is no `--mod`).
- **references**: TLaser `bulletType`, TBullets `fragmentType` and ammunition ware, TShips `maxShieldType`,
  `turretCockpit[n]`, `wareListIndex`; `WareLists` id strings; laser classes 0..63 (a decimal set holds 0..31 only:
  write 32..63 in `0x` hex), a laser no ship or turret takes; missile classes and masks; effect ids and particle
  types.
- **files**: a body or scene column whose file (`objects\<name>`) no layer has.
- **texts**: a `nameTextId` that does not resolve in a playable language (error), its description `nameTextId + 1`
  (warning), with the load order of [x3texts.py](../tools/x3texts.py).

The stock tables have oddities of their own (cockpit scenes under the wrong race folder, bodies that were never
shipped, missing descriptions, mask bits without a missile). They are reported as baseline, counted but never an
error. Files the game folder holds loose count as stock: check a vanilla-style mod with `--install`, not copied in.

## Recipes

Always: append rows, keep the file version, write the new texts ([texts_and_ids.md](texts_and_ids.md)), run
`x3validate.py` ([Checking tables](#checking-tables)), then start the game on a copy of a savegame
([testing.md](testing.md)).

**New ship.**
1. Model and scene (body files, the `_scene` with turret parts); add their components to `Components`.
2. Append a TShips row: copy a similar stock row of the same version, then change what differs, at least the
   bodies and scenes, `nameTextId` and `idString`. Set
   `shipClass` (the script class), `classCode` (SG_SH_*), `race`, `maxShieldType` (a TShields index),
   `turretCockpit[n]` (TCockpits indices), `compatibleLaserClasses`, `missileMask`, `maxCargoSize`.
   In an even version fill the view-point and gun-group blocks consistently with the scene (or copy them from a
   ship with the same scene layout).
3. If a turret needs its own laser classes, append a TCockpits row and point `turretCockpit[n]` at it.
4. Name on page 17 (`nameTextId`). Where the ship appears and is sold is decided by the scripts and the galaxy
   map, not by the table.

**New laser.**
1. Append a TBullets row (projectile, damage, speed, `energyUse`, effects) and a TLaser row with `bulletType` =
   that TBullets index.
2. Pick the laser class (TLaser subtype column): an existing class to make the laser fit every ship that takes that
   class, or a free class 32..63 to make it fit only ships you choose.
3. Add the class to the laser class sets that should take it: TShips `compatibleLaserClasses` (main guns) and the
   TCockpits rows of the turrets. For classes 32..63 write the set as `0x` hex (bit n = class n).
4. `transportClass` of the laser must not exceed the ships' `maxCargoSize`.
5. x3rw's scripts handle all 64 classes; the ship-mod script command 3400 reports classes
   0..31 only (x3kc documents the script commands). Ammunition weapons: TBullets flag 0x40 and
   `ammunitionWareIndex` = a TWareT row.

**New ware.**
1. Append a row to the TWare* table of its class (E, N, B, F, M, T): common columns only (`volume`,
   `relativeValue`, price spreads, `transportClass`, `nameTextId`, `idString`).
2. Where it is produced and sold is decided by the scripts and maps (factory templates, station ware lists):
   [universe.md](universe.md#4-economy). Its price comes from `relativeValue` and the price spreads there.

**New factory.**
1. Scene and bodies of the station; append a TFactories row (`sceneId`, `race`, `scaleFactor` = size, `iconId`,
   `shieldPower`, `idString`).
2. Products and resources: add the factory to `WareTemplate.xml` (maps folder) with its product and resource wares;
   the scripts give a factory the products of its template ([universe.md](universe.md#4-economy)). To place it in
   the galaxy or sell it at a shipyard, see [universe.md](universe.md#1-the-universe-map).
3. Docks (no production) go to TDocks the same way.

## Savegames

What breaks a savegame (row order, removed rows, column values copied into objects at creation) is in
[savegames.md](savegames.md). Short form: only append rows; never insert, delete or reorder.
