# What differs from vanilla X3

Describes **x3rw at engine commit `c6c320928`** (2026-12-14): KC objects `x3story` build **1807700000**, `x3galedit` build **1805500000**, `x3intro` build **1804400000**, `x3config` stock, in both editions. Vanilla = X3: Albion Prelude 3.3
(AP) and X3: Farnham's Legacy 1.3 with the FL community patch (FL). Each item says what changed, what a vanilla mod
relying on the old behaviour hits, and how to adapt. Savegame rules are in [savegames.md](savegames.md).

## The program and its baseline

| What changed | A vanilla mod hits | Adapt |
|---|---|---|
| x3rw is its own 64-bit exe (`X3AP_x3.exe`, `X3FL_x3.exe`) beside the untouched stock exe. | Anything that patches or hooks `X3AP.exe` / `X3FL.exe` (hex edits, exe patchers such as X3 Customizer's exe edits, 4 GB patches, injected DLLs) has no effect. | Engine behaviour can only change in x3rw itself. Data-file and script parts of such mods still apply. |
| FL baseline is FL 1.3 **plus the community patch** (`addon2\06.cat` must exist); x3rw's FL scripts are built on the patch's. | A mod written for unpatched FL may collide with the patch's scripts, director files and KC. | Diff against the patched game, not against FL 1.3. |
| x3rw's content lives in the **mod folder** `addon_mod\` (AP) / `addon2_mod\` (FL): one catalogue pair `01.cat/01.dat` holding only the files x3rw changed, compiled shaders, fonts, `x3rw.ini`, `x3rw.log`. The mod folder is read **above** every catalogue and loose file of the game, including the mods menu's `addon\mods\*.cat`. | A vanilla mod installed as loose files or as a mods-menu catalogue loses every file that x3rw also changes (table below): x3rw's version wins. | Install mods the x3rw way ([file_system.md](file_system.md), [game_layout.md](game_layout.md)). If a mod must change one of x3rw's files, start from x3rw's version of it, not from stock. |
| The game requires a DirectX 12 Ultimate GPU and Windows 11. | Nothing for content; testers need such a machine. | - |

### Files x3rw changes (a mod that ships one of these replaces x3rw's version)

| Kind | AP (`addon\`) | FL (`addon2\`) |
|---|---|---|
| KC objects | `L\x3story.obj`, `L\x3galedit.obj`, `L\x3intro.obj` | `addon2\L\x3story.obj`, `x3galedit.obj`, `x3intro.obj` |
| Text pages | `t\0001-L007/033/034/039/042/044/048/049` (one entry added: 6011 "Invert throttle axis"), `t\9500*` (11 languages + neutral), `t\9501`, `t\9501-L007` | the same, without 0001-L042 |
| MSCI scripts | `!lib.fleet.shipsfortarget`, `!move.follow.template`, `!plugin.acp.fight.attack.object`, `init.x3rw.carrier.escort`, `plugin.autotrade.checksector` | `!agent.cmd.stealequipment`, `!agent.cmd.stealstation`, `!init.ship.globalcommmap`, `!job.xenon.incursion`, `!lib.graph.station.menu`, `!lib.packstation.dropped`, `!move.follow.template`, `!patch`, `!plugin.acp.fight.attack.object`, `!plugin.x3rw.cargo.beam`, `!setup.x3rw.cargo.beam`, `!station.comm.x3rw.shipupgrade`, `init.x3rw.carrier.escort`, `plugin.autotrade.checksector`, `plugin.expguild.comm`, `plugin.expguild.npcclaim` |
| Director files | `0.83 Dual Convoy`, `2.024 Player Corp`, `2.183 Dual Convoy` | `0.83 Dual Convoy`, `2.050 Farnhams Legacy Plot`, `2.050 HUB Escort` (new), `2.051 Terran Plot`, `2.183 Dual Convoy`, `mdfiles` (the required-file list, stock `mdfiles.pck`) |
| Type resources | - | `types\gamestarts-L007.xml` (Russian New Game menu fix) |

Text file numbers **9500** and **9501** are x3rw's in both editions; do not use them for a mod
([texts_and_ids.md](texts_and_ids.md)). A text file replaces the whole file of its number and language, so a mod
shipping `0001-L044` drops x3rw's entry 6011 (one menu label); put mod texts in a page file of their own. A text
the player's language lacks is read in English (`-L044`) before it shows as `ReadText<page>-<id>`
([texts_and_ids.md](texts_and_ids.md#english-fallback)).

## Engine limits

Raised or removed (the loader grows instead of failing, truncating or crashing):

| Limit in vanilla | Vanilla behaviour at the limit | x3rw |
|---|---|---|
| 32 laser compatibility classes | - | **64** (classes 0..63; "Type files") |
| Body: 200 parts, 20 LODs, 100 materials, 100 material groups per part, 200 000 triangles per material | truncated model, reader error or memory corruption | no limit |
| 10 000 bodies in one type-file body list | fatal exit | no limit |
| 50 marked components of one kind in a model | fatal exit | no limit |
| Effects table: row index below 1000 | a row at 1000+ silently stopped the whole file | rows up to 65 535 |
| Cut scenes: 100 notes, 4096 parts | the cut failed to parse | no limit |
| 20 animated textures per material | the rest silently dropped | no limit |
| 1024 animated nodes per pass | the rest not animated | no limit |
| 50 scanner-occluding nebulae in scanner range | the rest ignored | no limit |
| 50 pending operands in one script expression | overflow | grows |
| 32 sound voices | voices stolen | 128 voices (the save still holds 32 records) |
| 256 lines in the resolutions file, 29 command-line arguments | rest ignored | no limit |
| Catalogue `.dat` of 2 GB | members past 2 GB unreadable | no limit (64-bit offsets) |

Unchanged (format or game rules): 32 object classes; 7 view points, 10 gun groups, 12 slots per group, turrets
1..6 per ship type; 1000 light types; 100 particle types; fixed body ids below 20 000 (dynamic from 20 000), fixed
scene ids below 15 000 (dynamic from 50 000); 480 sectors (24 x 20 grid), 6 gates per sector; object names up to 1000
characters (longer fails the save load); script stack 16 384 cells; text wrapped to at most 100 lines; 5 tracked
collision obstacles per ship.

Damaged-data fixes a mod author may notice: an empty type file no longer corrupts memory; a text that references
itself (`{page,id}` loops) stops at depth 16 instead of crashing; a truncated catalogue member or gzip header fails
the read instead of hanging or overrunning; the exit message for a broken body or type table names the error; a
broken catalogue is named in `x3rw.log` (a mod folder one is skipped); a save loads after a mod changed a type's
docking-port count or a cockpit scene ([savegames.md](savegames.md#type-files-typesttxt-icontypes-)).

## Type files

| What changed | A vanilla mod hits | Adapt |
|---|---|---|
| **Laser compatibility masks are 64 bits.** The TShips main-gun mask and the TCockpits turret mask (same columns as before) accept a hex value up to 16 digits: `0x0000000100000001` = classes 0 and 32, `0x8000000000000000` = class 63. A decimal or short value still means classes 0..31. | Nothing: old masks keep their meaning. | Use classes 32..63 for new weapon families instead of reusing a stock class. |
| TLaser's class column takes a number 0..63 as well as the `SG_LASER_*` names (which exist only for the stock classes). | - | Give a new class a number; name it in your texts. |
| `IconTypes` may give a laser icon per numeric class 0..63; a class without its own icon uses the generic laser icon. | - | - |
| Type tables are read again from the current files at every save load; objects refer to type rows by index. | Same as vanilla, but see [savegames.md](savegames.md) for what breaks existing saves. | Append rows; never insert or reorder. |

KC and MSCI readers of laser compatibility (weapon menu, equipment dock marks, "can install", the compatible-laser
array commands) take all 64 classes. A **number** that a script reads as a mask (`get turret laser mask` style
commands, `SA_GetShipTypeTurretLaserMask` without its new third argument) still carries only classes 0..31; a
third argument non-zero to `SA_GetShipTypeTurretLaserMask` returns `[low 32 bits, high 32 bits]` when the high
word is set. The weapon menu can show the class markers in two rows (classes 0..31 above, 32..63 below).

Field layouts of all other type files are those of vanilla ([data_types.md](data_types.md)).

## KC objects

x3rw ships its own `x3story`, `x3galedit` and `x3intro` (compiled with x3kc), with save-compatible release build
ids ([savegames.md](savegames.md)). `x3config` is stock. What differs from vanilla, by topic:

- **AP script fixes** (KC): shields counted before hull damage on hits (stations and ships); TL crew slot 1;
  mission director cue fixes (default order no longer "follow", ware ejection draws then removes, rebinding a cue
  object name, percent of an empty container, start/stop of tasks); Headquarters fixes (upgrade index range, typelist
  parsing, refunds and queues of reverse engineering / recycling, loadout upgrades kept); God engine rebuild
  orders and alerted-ware averages; sector and galaxy searches (core/border filter, owner of the nearest object,
  race-logic flag); random planets of every subtype; notoriety penalties per subtype; marines unload and count;
  lasers without ammunition and repair lasers on enemies; unfocused jump into a non-jumpable sector; war ship
  moves; event listeners; MSCI 1063/1064/1065/1359/1489/1537/1543 results. The AP FPS-counter KC mod is gone (the exe
  draws the counter). AP MSCI and director fixes: fleet role typo, an out-of-sector missile no longer costs the laser
  round, Dual Convoy stations do not stay invincible, the Player Corp balance is capped.
- **Both editions, MSCI and director fixes**: a failed blueprint theft costs notoriety (FL), a hired TL without a
  homebase flies home (FL), autotraders with Fight Command blacklist foe-owned sectors, Dual Convoy skips stations
  that are already invincible.
- **FL**: the community patch's objects are the base; on top: fixes of plot bugs of the Farnham's Legacy and
  Terran plots; recovery of lost ship job scripts and of a stalled HUB escort docking; area weapons (PSG, PD, ion
  disruptor) not chosen when they would hit a friend (player ships with laser switching on); per-ship **ship mods**
  (a key-value table stored with each ship; keys 1..7 = extra laser classes per weapon group) and the **shipyard
  upgrade** comm dialogue that sells them; a cargo transporter hotkey ("Beam cargo aboard").
- **Both editions**: 64 laser classes; the nearest military outpost is searched among the race's docks (new last
  field of the race class); carrier escorts stay aboard while the carrier docks at a station; SETA keeps the
  player's roll and the target camera controllable; options menu lines for x3rw's video settings and the FPS
  counter; the chase view (view mode 16386: external view 2 with camera bit 16384, on F2); controller bindings per
  device and role, axis capture, throttle inversion; ship inspection preview; load menus mark saves that cannot
  load ("Incompatible save") and the main menu shows the story object's build.
- No KC method is replaced by native code: an edited method runs as written.

A KC mod must start from x3rw's object of the edition, not from vanilla's: a vanilla-based object loses all of the
above and cannot load x3rw saves. Decompile the shipped object with x3kc (`x3kc decompile <object> <dir> --split
--names auto`; the object holds no field or local names) and compile with
`--base <that object> --target x3_src-ap|x3_src-fl` ([scripts.md](scripts.md), [savegames.md](savegames.md)).
A decompiled release object compiled with `--base` on itself gives the identical object.

## MSCI commands and natives

Full references: x3kc's [MSCI command lists](https://github.com/DIMOSUS/x3kc/tree/main/docs) and
[natives reference](https://github.com/DIMOSUS/x3kc/blob/main/docs/natives/README.md) (it covers the
`x3_src-ap` / `x3_src-fl` targets). Only what x3rw adds or changes:

**New MSCI commands, FL only** (AP has none; editor texts on page 2003 inside file 9500; editor group "General Object
Commands"). Arguments are numbers; a non-ship or missing object reads as 0 / empty and changes nothing.

| Id | Text |
|---|---|
| 3400 | `$ret = <RefObj> -> get ship mod: key=<Var/Number>` (keys 1..7 return classes 0..31) |
| 3401 | `<RefObj> -> set ship mod: key=<Var/Number>, value=<Var/Number>` (0, null or a non-number removes the mod; for keys 1..7 a number replaces classes 0..31 and keeps 32..63) |
| 3402 | `$ret = <RefObj> -> has ship mod: key=<Var/Number>` |
| 3403 | `$ret = <RefObj> -> get ship upgrade state: shipyard=<Var/Ship/Station>, offers=<Var/Number>` (0 possible, 1 not here, 2 enemy, 3 limit reached, 4 nothing to offer) |
| 3404 | `$ret = <RefObj> -> get ship upgrade offers: group=<Var/Number>` |
| 3405 | `$ret = <RefObj> -> get ship upgrade text: group=<Var/Number>, laser class=<Var/Number>, line=<Var/Number>` |
| 3406 | `$ret = <RefObj> -> get ship upgrade price: group=<Var/Number>, laser class=<Var/Number>` |
| 3407 | `$ret = <RefObj> -> buy ship upgrade: group=<Var/Number>, laser class=<Var/Number>, shipyard=<Var/Ship/Station>` (1 bought, 0 no money, -1 no offer) |
| 3408 | `$ret = get laser marker position: laser type=<laser ware>` (`[row, column]`, zero-based; row 0 = classes 0..31, row 1 = 32..63 in the two-row layout; null for a ware without a visible marker) |

Do not give mod commands these ids. x3kc's `msci-setup` reads x3rw's mod folder by default, so its database has
them ([scripts.md](scripts.md#msci-scripts-on-x3rw)).

**Changed MSCI behaviour**: "fits laser into turret", "turret can use laser", "get compatible laser array" take all
64 classes; `get laser column` (1999, FL) keeps returning the flat catalogue index.

**New natives** (both editions; x3kc target `x3_src-ap` / `x3_src-fl`): `X2_GetStoryBuild`, `SA_GetBulletTypeHalfZ`,
`KN_GetSectorShipRadiusCandidates`, `B3D_CreateShipPreview`, `B3D_UpdateShipPreview`, `P_ResetJoyBindings`,
`P_SetJoyDevice`, `P_GetJoyDevice`, `P_SetJoyRole`, `P_GetJoyRole`, `P_GetJoyRoleName`, `P_CaptureJoyAxis`,
`P_GetUpscalerSharpness`, `P_SetUpscalerSharpness`. A native the engine does not know answers 0 at once.

**Changed natives**:
- `B3D_ScreenGetWidth` / `B3D_ScreenGetHeight` return **logical** pixels (physical divided by the UI scale); INS
  natives with screen coordinates and `X2_UpdateCursorSteering` convert. At 100 % nothing changes.
- `SA_GetShipTypeTurretLaserMask`: optional third argument (above).
- `X2_SetNextLocation(7, 0, slot)` answers 0 and loads nothing for a save that cannot load, else 1 (vanilla: always 0);
  `X2_LoadSaveNames` gives each slot a sixth element, 1 when it loads.
- `P_GetSysD3DFlags2` / `P_SetSysD3DFlags2` carry x3rw's video bits (indirect light off 0x20000, SSAO 0x40000, RT
  shadows off 0x80000, UI scale 0x700000).
- `INS_CockpitSetViewMode` knows the chase view; `INS_CockpitGetCursorAim` aims along the chase camera in it.
- Random numbers come from separate streams (simulation, scripts per task, MD, timers): same ranges, other sequences.
- `B3D_SetScreenOverlay` draws nothing unless both `<name>_diff` and `<name>_alpha8` textures exist (vanilla crashed).
- `SFX_FreeSample` on a playing sample stops it at once; `SFX_SetMasterVolume` scales the game's whole mix.
- `X2_IsXboxPadConnected`, `X2_Get/SetControlMatrix`, `P_GetKeyName` use GameInput and know buttons of every device.
- Natives that crashed or hung on bad arguments in vanilla answer their failure value instead (null objects,
  missing cockpits, non-string arguments, `INS_AutoDoc`, regex replace-all on an empty match).

## Mission Director

The director (a KC class) behaves as in vanilla: required files from `mdfiles`, then every other `.xml`/`.pck` in
`director\`; signatures checked only while the game is not marked modified; files re-read at every save load (cues
refreshed, new cues created, cues missing from every file destroyed). x3rw ships a changed `x3story` and changed
required director files (table above), whose signatures no longer match, so expect an x3rw game to be marked
modified as soon as it starts; in a modified game unsigned mod director files load.
Do not ship your own FL `mdfiles` (x3rw's lists the new `2.050 HUB Escort`); an extra director file loads without
being listed. Unlike vanilla, load errors (with the file and XML line) and runtime cue errors go to `x3rw.log`
([scripts.md](scripts.md#mission-director-on-x3rw)). x3rw's MD changes are fixes in the files listed above and in the KC `Cue` class (AP). Text form and
debugging: x3kc [md.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/md.md),
[debugging.md](https://github.com/DIMOSUS/x3kc/blob/main/docs/debugging.md).

## HUD and interface

- **UI scale** (Options - Video: 100-300 %, Auto). Scripts lay out in logical pixels: `B3D_ScreenGetWidth/Height`
  report the screen divided by the scale, and the engine scales everything drawn. A KC HUD mod that positions by the
  reported screen size scales by itself; one that assumes a fixed resolution sees a smaller logical screen at higher
  scales.
- The HUD and every script-drawn texture (paint, lines, text, blits) are drawn on the GPU in one pass; text may
  differ from vanilla by a few colour levels. UI fonts for scales above 100 % come from the mod folder's `fonts\`.
- New options-menu lines (x3rw texts in page 9500): FPS counter, indirect lighting, ray-traced shadows (hard / soft),
  UI scale, image sharpness, volumetric fog, screen-space reflections; launcher page 9501: temporal reconstruction
  (TAA, DLSS, DLAA, FSR). A mod that rebuilds the options menu must keep them.
- Load menus show "Incompatible save" (text 9500:200) for saves that cannot load.
- See [hud.md](hud.md) for adding HUD elements.

## Rendering and content

- **DirectX 12, no fixed function, no Direct3D 9.** The `.fx` file a material names is not read: its name (and
  technique) only selects one of x3rw's effects. The 25 lit surface effects of vanilla (argon, boron, khaak, paranid,
  split, teladi, terran, standard_lighting, xt_*, asteroid, glass and their `2s`) are drawn by one surface shader
  with per-effect values; a material naming an **unknown effect is not drawn** (`x3rw.log`: `model warning: effect
'<name>' has no row in surface.remap ...`; a vanilla mod's
  own `.fx` makes its parts invisible; give the name `surface.remap` rows: [shaders.md](shaders.md#a-new-effect-name)).
- Mods **cannot ship D3D9 `.fx` shaders** (in `shader\3_0` or anywhere): they are never loaded. Content shaders are
  x3rw's HLSL effects compiled to DXIL in the mod folder's `shaders\effects\`, and only the effects its
  `deployed_effects.txt` lists load; every x3rw update replaces that set. See [shaders.md](shaders.md).
- Lighting is deferred with PBR conversion of the old materials, HDR and bloom, ray-traced sun shadows, optional SSAO
  or ray-traced GI, screen-space reflections, TAA / DLSS / FSR. Old textures look different under it: check new
  textures in the game, not against vanilla screenshots.
- Sector dust billboards are replaced by volumetric fog in the sector's colour (video setting Off / Low / High).
- Effects (the `effects` and `engine` families) draw blended only; their opaque techniques are gone.
- Texture and body caches in `%LOCALAPPDATA%\Egosoft\X3AP|X3FL\texcache|meshcache` are keyed by the file's bytes: a
  changed texture or body is picked up without clearing them.
- Models and scenes keep their formats ([scenes.md](scenes.md)); the body loader's limits are gone (above).

## Removed or replaced

- Direct3D 9, D3DX, DirectShow audio, DirectSound (sound is XAudio2 through x3rw's own layer), DxDiag at start, the
  memory benchmark, the `-renderthread` switch, `X3Crash.dmp` (x3rw writes `crash\X3Crash_*.dmp/.txt` in the mod
  folder; `X3Crash.log` stays).
- Saves of the stock games and of x3rw builds before 1800000000 do not load ([savegames.md](savegames.md)).
- The 32-bit build: no x86 plugins or DLLs of any kind.

## Settings that change behaviour

x3rw's settings are in `x3rw.ini` in the mod folder (template `x3rw.default.ini`; [game_layout.md](game_layout.md)).
None changes game rules. Behaviour-relevant ones:
- `[core] exact = 1` (`-exact`): one shared random sequence in the original order and synchronous content loads
  (default 0: separate random streams, first-use textures and bodies made in the background and drawn a few frames
  later). Scripts never depend on either.
- `[cache] asyncLoad = 0` (`-asyncload 0`): every load synchronous, as vanilla.
- `[render] fpsCounter`, `[sound] distanceLowPass`, `[camera]` (chase camera numbers): presentation only.

Gameplay changes come from x3rw's scripts (the KC list above): FL ship mods and shipyard upgrades, the FL area-weapon
rule, the carrier escort and SETA control changes, and the fixes.
