# Universe: sectors, gates, galaxy map, jobs, economy

Describes x3rw at engine commit `66238bcd6` (KC `x3story` 1807700000), AP and FL unless a line says otherwise.
Rules come from the engine and the KC sources (`Galaxy`, `JobManager`, `GodEngine`, `Factory`, the galaxy map
code); a line marked *(inferred)* was not traced in code. Where a file is read from:
[file_system.md](file_system.md). `<data>` is `addon` (AP) or `addon2` (FL).

## 1. The universe map

### Grid and files

- The galaxy is a fixed grid of **24 columns (x 0..23) by 20 rows (y 0..19)**: 480 sector objects always exist;
  a sector is "in the game" when it has an owner. y grows to the south. No mod can enlarge the grid.
- New game: the scripts read `<data>/maps/<map>.xml`. `<map>` is `x3_universe`, or the `map` attribute of the chosen
  game start in `<data>/types/gamestarts` (FL's flight school starts use `x3_flight_school`). Only with
  `x3_universe` do the scripts also load `x3_universe_debris.xml` (asteroid debris) and run the KC patches that
  target the stock map. `<map>_war.xml` holds the war-map states (Shady Business plot).
- A game start (`<gamestart id=... map="...">`) names its start sector with `<sector x="" y=""/>` (grid cells) and
  the player ship with `<ship typename="SS_SH_..."/>`.
- Gates are checked once after the new-game build: a gate whose destination sector has no owner, whose destination
  gate is missing, or whose destination gate does not point back is destroyed.
- The galaxy is saved; a changed map file changes **new games only** ([savegames.md](savegames.md)). For running
  games see section 5.

### Format

Root `<universe>`; every object is `<o t="<class>" ...>`. `t` is the object class number (1 sector, 2 background,
3 sun, 4 planet, 5 dock, 6 factory, 7 ship, 8..16 lasers, shields, missiles and wares, 17 asteroid, 18 gate,
20 special object, 21 nebula, 23 container, 28 debris). `s` is the type: the row's `idString` (`SS_FAC_B_SHIP`) or a
row number. An attribute that is missing reads as its default (0 unless listed). Sector records are top-level;
everything else is a child of its sector.

**Sector** `t="1"`:

| Attr | Meaning |
|---|---|
| `x`, `y` | grid cell |
| `r` | owner race: 1 Argon, 2 Boron, 3 Split, 4 Paranid, 5 Teladi, 6 Xenon, 7 Kha'ak, 8 Pirates, 9 Goner, 10 player, 11..13 enemy/neutral/friendly, 14 unknown (abandoned), 15, 16 other, 17 ATF, 18 Terran, 19 Yaki; FL adds 20..30 (corporations, Duke's, ...). Sectors of 17 and 18 get no sector events |
| `size` | sector extent in engine units (500 = 1 m), default 10000000 *(radius: inferred)* |
| `m` | music track; FL `c` combat track |
| `p` | population, -1 = not set |
| `qtrade`, `qfight`, `qbuild`, `qthink` | mission quotas, default 100 |
| `f` | flags: 4 core sector; FL also 2 proposed, 8 sub-sector, 32 capital |
| `id` | handle for start commands in the same file |
| FL `planets`, `moons` | counts shown in the sector info (-1 = not set) |
| FL `nameid`, `descid` | name id on page 7, description id on page 19 (0 = the default ids below) |

Children of a sector:

| Element | Attributes read |
|---|---|
| background `t="2"` | `s` (TBackgrounds row), `neb`, `stars` (background nebula and star field indices) |
| sun `t="3"` | `s` (TSuns), `x y z`, `color` (0xRRGGBB as a decimal), `f` |
| planet `t="4"` | `s` (TPlanets), `x y z`, `color`, `fn` (fog), `f` |
| gate `t="18"` | `s` (TGates), `x y z`, `a b g`, `gid` (this gate's slot), `gx gy` (destination cell), `gtid` (destination gate's slot), `r`, `id`, `n`, `f` |
| asteroid `t="17"`, debris `t="28"` | `s`, `x y z`, `atype` (resource ware subtype), `aamount` (yield), `a b g`, `id`, `n`, `f` |
| dock `t="5"`, factory `t="6"` | `s`, `x y z`, `r` (owner), `a b g`, `id`, `n`, `f`; children: containers (below) |
| ship `t="7"` | `s`, `x y z`, `r`, `id`, `n`, `f`; children: equipment containers, command `t="24"` |
| special `t="20"` | `s` (TSpecial: signs, ...), `x y z`, `a b g`, `id`, `n`, `v` (video channel), `f` |
| nebula `t="21"` | `x y z`, `id`, `size`, `outer`, `b`, `fn`, `ff`, `hue`, `n`, `shield`, `hull`, `v`, `d0..d7`, `f` |
| ware in space `t="8".."16"` | `s`, `x y z`, `n` (amount), `id`, `f` |

- Positions in engine units (500 = 1 m). Angles `a b g`: 65536 = one turn *(inferred from the values)*. Rotation is
  applied only when the `g` attribute is present: write all three.
- `n` on objects: a text id that overrides the type's name (-1 or absent: none).
- Station flag `f & 2`: no default shields, no start of its tasks, nested objects skipped (editor use).
- **Containers** `t="23" s="k"` group a station's or ship's lists. On stations: `s="1"` shields (`t="9"` with `n`),
  `s="5"` docked objects, `s="6"` resources, `s="7"` products, `s="8"` secondary resources (on docks: the wares
  traded). Entries are `<o t="<class>" s="<type>"/>`.

### Gates

- Slots: `gid` 0 north, 1 south, 2 west, 3 east. The engine's route table has 6 slots per sector; the galaxy map
  draws slots 0..3 only. A gate may lead to any cell, not only a neighbour.
- A pair: gate A in sector (x1,y1) with `gid=a gx=x2 gy=y2 gtid=b`, and gate B in (x2,y2) with `gid=b gx=x1 gy=y1
  gtid=a`. Both sectors must be owned. One gate per slot.
- Without `gid` the slot comes from the gate type: types 0, 5, 21 slot 0; 1, 6, 22 slot 1; 2, 7, 24 slot 2;
  3, 8, 23 slot 3, and the destination slot is the opposite one.
- Place a gate near the sector edge it names and turn it to face the centre (copy `a b g` from a stock gate of the
  same slot).

### AP and FL

- FL sector records carry `c`, `planets`, `moons`, `nameid`, `descid` and more flag bits (table). FL gates: `f & 16`
  makes the gate discoverable.
- Galaxy map scene (section 2): FL's has parts for the whole grid, AP's for x 0..21, y 0..16 only.
- FL ships `x3_universe_patch.xml`, loaded into running games by its director file `patch.xml` (section 5).
- FL owners include races 20..30.

### Sector name and description

Text page 7 id `1020101 + 100*y + x` (name) and page 19 id `1030101 + 100*y + x` (description); FL's `nameid` /
`descid` replace them. A sector without a name text shows `Sector XX-YY`. Pick the text file per
[texts_and_ids.md](texts_and_ids.md); in AP the ids are fixed by the cell, so the mod writes ids on stock pages 7
and 19 (check with `tools/x3texts.py get 7 <id>` that the id is free).

### Recipe: add a sector (new games)

1. Pick an empty cell in the target edition: no sector record there in `x3_universe.xml`, and none added by a
   director `load_map` (AP: 12,4 Player HQ sector and 23,19).
2. Add a sector record with `r`, `size`, `m`, `p`, quotas, a background, a sun, planets, asteroids and stations
   (copy the structure of a stock sector of the same owner).
3. For every connection: a gate in the new sector and its partner in the other sector, in free slots, with the
   pair rule above. Edit the neighbour's own record in the same map (never a second record for the same cell).
4. Name and description texts (above).
5. Galaxy map: add the sector, label and both gate parts to `objects/cut/00749` (section 2).
6. Ship the whole `x3_universe.xml` (files never merge across layers) in the mod folder: `<data>/maps/` loose or in
   the mod's catalogue.
7. Start a new game; fly through both gates; open the galaxy map.

Self-made example: sector (10,10), owner Argon, linked west to an existing sector (9,10) whose east slot is free.

```xml
<o t="1" x="10" y="10" r="1" size="15000000" m="0" p="-1" qtrade="100" qfight="100" qbuild="100" qthink="100">
  <o t="2" s="3" neb="0" stars="0"/>
  <o t="3" s="0" x="500000000" y="200000000" z="0" color="16777215"/>
  <o t="18" s="2" x="-14000000" y="0" z="0" gid="2" gx="9" gy="10" gtid="3" a="16384" b="0" g="0"/>
  <o t="6" s="SS_FAC_A_POWER" x="2000000" y="0" z="3000000" r="1" a="0" b="0" g="0"></o>
</o>
<!-- inside the existing record of sector (9,10): -->
  <o t="18" s="3" x="14000000" y="0" z="0" gid="3" gx="10" gy="10" gtid="2" a="49152" b="0" g="0"/>
```

## 2. The galaxy map scene: `objects/cut/00749`

The 3D galaxy map menu is the scene with fixed id 749 (`objects/cut/00749.bod`, stock as `.pbd`: gzip of a text
scene). The engine builds one map node per sector and gate connection from it; positions are **only** here, the
universe map has no map coordinates. AP's is a 3D layout with a camera part (ignored); FL's is a flat grid.

Parts are found by their **body number** `B` (digits; `P` numbers, order and `N` names do not matter). With the
grid cell `X = x + 1`, `Y = y + 1` (1-based, two digits each):

| Part | `B` | Use |
|---|---|---|
| sector | `XXYY` (`B 1011` = sector x=9, y=10) | the sector's ring; its first key's position is the sector's place on the map and the camera's focus |
| label | `1XXYY` | the anchor of the sector name (first key position; FL puts it at +800, +/-2500 from the sector) |
| connection | `XXYYxxyy` (from XXYY to xxyy) | the line of a gate from sector XXYY to sector xxyy; position and rotation from its first key |

- Part ids: sector `101 + 100x + y`, label `10101 + 100x + y`, connection `1010101 + 1000000x + 10000y + 100dx +
  dy` (0-based cells).
- The engine replaces each part's model: sectors get the ring bodies `effects/menugfx/galaxy_map_sector_0..6`
  (state: visited, player's, attacked, ...), connections the line body 551.
- A connection is drawn for each gate in slots 0..3 of a visible sector whose destination gate exists, and only if
  the part for that exact (source, destination) pair exists. Each direction has its own part: a two-way link needs
  `XXYYxxyy` and `xxyyXXYY`.
- A sector without a part is not drawn, gets no label and cannot be picked on the map; the game itself is not
  affected. Parts for cells without a sector are ignored.
- The map nodes are rebuilt each time the map menu opens, so a shipped file reaches existing saves at once (the
  file is not saved).

Key line of a part (text scene format: [x3model scene_format.md](https://github.com/DIMOSUS/x3model/blob/main/docs/scene_format.md)):

```
P 1257; B 1111; N B1111; b
{ 0x2002;  120000; -120000; 0;  0.000000; 0.000000; 0.000000; 0.000000;  -1; 1; }
```

`0x2002` = position and absolute axis-angle rotation; then `x; y; z;` (map units), `angle` (turns), `ax; ay; az`
(axis, stored negated), `dt; extra` (`-1` for a single key).

Stock conventions to copy (FL; AP follows the same pattern in 3D):

- Sector at `x = 10000 * (column)`, `y = -10000 * (row)` plus an offset, `z = 0` (FL places by hand; read the
  neighbours' values and continue their spacing).
- Connection part 3500 units from the source sector toward the destination. Rotation: east `0; 0; 0; 0`, west
  `0.5; 0; 0; -1`, north (up on the map) `0.25; 0; 0; 1`, south `0.25; 0; 0; -1`. For other directions turn by the
  angle of the line in the map plane *(inferred from the stock files: the line body points along +x)*.

### Recipe: add or move a sector on the map

1. Extract the effective file: `python tools/x3files.py "<game>" --edition fl extract objects/cut/00749.* <scratch>`
   (written unpacked, as plain text).
2. Add or move the sector part, its label part, and one connection part per gate direction (both directions for
   every pair you add in the universe map). Moving a sector: move its sector and label parts and recompute every
   connection part from or to it.
3. Keep every stock part: the file replaces the whole map. Two mods that change the map must be merged.
4. Ship it as `objects/cut/00749.bod` (plain text; a `.pbd` is gzip of the same text) in the mod's catalogue
   (`objects/` is outside the data folder, so not loose in the mod folder: [file_system.md](file_system.md)). AP and
   FL each read their own file; ship one per edition.
5. Check: every gate pair of the universe map has both connection parts; every owned sector has a sector and a
   label part; no `B` appears twice.

x3model reads and writes these scenes (FBX round trip), but plain text editing is simpler for this file.

## 3. Jobs: NPC ships

- Files: `<data>/types/Jobs.txt` (one job per line) and `JobWings.txt` (wing groups: `group;job;job;...`). For a
  map other than `x3_universe` the scripts read `Jobs.<map>.txt`; FL falls back to `Jobs.all.txt`. Both are re-read
  at every load.
- Format: line 1 is the file version (AP 16, FL 26); lines starting with `#` are comments; fields are separated by
  `;`. The **last line is never read**: end the file with a line break (CRLF, as the stock file). Columns depend on the version and are long
  (AP: about 130). The exact order is `JobManager.LoadConfigFile` of the decompiled `x3story` (`x3kc decompile`,
  [scripts.md](scripts.md)); the first ones:
  `id; comment; quota; maxPerSector; jobScript; configScript; textId; unameId; nameOverrideId; ...`, then flag
  columns (0/1), ship type and size masks, the race mask, the fixed sector (`x;y`, `-1;-1` = none), sector filter
  flags (core / border, own race, friendly, war sectors, with a shipyard or station of the race), upgrade
  percentages, skills, and group columns.
- Scripts: `jobScript` names an MSCI script `!job.<name>` or `job.<name>`; a job whose script is missing is skipped.
  `configScript` (`!config.<name>` / `config.<name>`, `0` = none) is optional.
- Spawning: at a new game each rebuildable job gets its quota spread over the sectors that pass its filters and
  per-sector limit. A job ship that dies is queued for rebuild after about `spawnTime/2 + random(spawnTime)`; a
  background task creates it at a shipyard or dock of its race in a chosen sector, else at a gate. After every load
  the scripts compare each job's quota with live ships plus queued rebuilds and queue the missing ones; "local" jobs
  are counted per sector and trimmed when over quota.
- New sectors become candidates automatically once owned (the sector list is built from the grid when a ship is
  placed).
- Recipe, new job: copy a stock line of the same version with a similar role, give it a new unique id (stock ids
  go up to 7302 in AP and 12104 in FL; no range is reserved for mods), change quota, script, races and ship
  type; ship the whole `Jobs.txt`. Takes effect in existing saves at the next load (the missing ships are queued).
- Limits: cost grows with the total quota (every ship runs a script); quota changes downwards remove surplus only
  for local jobs; ships of a removed job keep flying.

## 4. Economy

### How a station gets its wares

1. A station in a map with its own containers (`t="23" s="6|7|8"`) gets exactly those lists.
2. Otherwise, at creation, the scripts give it the template of its type from `<data>/maps/WareTemplate.xml`.
3. The template file has the universe format: any sector record, holding one dock or factory per type with its
   containers; only the type (`t` + `s`) and the containers count. Factories: `s="7"` products, `s="6"` resources,
   `s="8"` secondary resources; the last product listed is the type's default product. Docks: `s="8"` the traded
   wares (equipment docks: lasers, shields, missiles, ...).
4. Shipyards (factory types of the shipyard class) sell the ships and station kits of their `s="7"` list in the map.
   After the new-game build, station kits in shipyard lists are dropped unless the factory type has a template with
   exactly one product and a builder race among Argon, Boron, Split, Paranid, Teladi, Goner, Terran.
5. Stations built later (rebuild logic, scripts; player stations *inferred*) take the template; `WareTemplate.xml` is re-read at every
   load, so template changes reach stations built afterwards in existing saves, not existing stations.

### Prices and production (from the T* rows)

- Average price = `4 * relativeValue * factor(class)`: factor 1.0 for E and N, 1.3125 for B and M, 3.035 for F,
  7.02 for T and missiles, 16.23 for lasers, shields, ships and stations.
- Range: average +/- `primaryPriceFactor` percent for products and resources, `secondaryPriceFactor` for secondary
  resources. An NPC station moves inside the range on a curve of its stock against its storage target *(full = cheap:
  inferred)*.
- Production cycle and amount: from the least common multiple of the product's and the resources' `relativeValue`
  (cycles under 60 s are scaled up), times TFactories `scaleFactor`; player factories use `playerRelativeValue`.
  Energy cells depend on the suns. Computed when the factory's production starts *(running factories keep their
  cycle until it restarts: inferred)*.
- Docks consume and produce traded wares at rates scaled by `relativeValue`.

### Rebalancing

- Price level: `relativeValue` (moves price, production time and amount together), or the price factors (range
  only). `playerRelativeValue`: player factories' output.
- What a factory makes or needs: `WareTemplate.xml` (new stations) and the map's station containers (new games).
- Who trades, rebuilds and restocks: MSCI job scripts (traders), `GodEngine` in `x3story` (station rebuild after
  destruction, new stations for wares in short supply, job ship rebuild), the factories' own KC code. Change these
  through MSCI/MD where possible ([scripts.md](scripts.md)).
- Changed row values apply to existing saves at the next load ([savegames.md](savegames.md)).

## 5. Saves and running games

| Change | Existing saves | New games |
|---|---|---|
| `x3_universe.xml`, game-start maps | no effect | yes |
| `objects/cut/00749` | yes (next time the map opens) | yes |
| Sector texts | yes | yes |
| `Jobs.txt`, `JobWings.txt` | yes (re-read at load; missing ships queued) | yes |
| `WareTemplate.xml` | stations created afterwards | yes |
| T* values (prices, `relativeValue`) | yes, at the next load | yes |

**Adding sectors to a running game**: a director cue runs `<load_map file="<name>"/>`, which builds
`<data>/maps/<name>.xml` into the running galaxy (stock uses it: AP's Player HQ sector, FL's `x3_universe_patch`).
FL MSCI command 3215 does the same from a script.

- A sector record for an **unowned** cell creates the sector: owner, size, music, population, background and all
  objects.
- A record for an **owned** cell adds its child objects (gates, stations, ...) and **sets its quotas**
  (`qtrade`..`qthink`, default 100); owner, size, music and background are ignored. To add the partner gate of a new
  link, write a record of the existing cell holding only that gate and its current quotas.
- No gate check runs: both gates of every pair must be in the file, in free slots.
- It adds objects every time it runs: make the cue run once (a top-level cue that completes is saved as complete)
  and guard against sectors that already exist (another mod, a previous version).
- Ship the matching `00749` parts and the texts with it; jobs pick the new sector up by themselves.

Example cue (self-made, the pattern of FL's `patch.xml`). A top-level cue that completes stays complete in the save,
so the map is loaded once per game:

```xml
<cue name="MyMod_AddSector" check="cancel">
  <condition>
    <check_value value="{player.age}" min="10s"/>
  </condition>
  <timing>
    <time exact="1s"/>
  </timing>
  <action>
    <do_all>
      <load_map file="mymod_sector"/>
    </do_all>
  </action>
</cue>
```

Check it with `x3kc md asm` ([scripts.md](scripts.md#mission-director-on-x3rw)); test on a copy of a save made
before the mod ([testing.md](testing.md)).
