# Scenes and models: what the engine does with them

Describes x3rw at engine commit `66238bcd6` (AP and FL, unless a line says otherwise). The behaviour below is the
engine's; a line marked *(inferred)* follows from it but was not traced end to end, and nothing here has been
observed in the game yet (section 19).

This document covers what the engine does with bodies and scenes: which part becomes which node, what the type
files make of a body, and what a model must satisfy. The file formats themselves (`BOB1`, text bodies, `CUT1`, text
scenes, keys, interpolation) and the FBX round trip are documented in
[x3model](https://github.com/DIMOSUS/x3model): [scene_format.md](https://github.com/DIMOSUS/x3model/blob/main/docs/scene_format.md),
[formats.md](https://github.com/DIMOSUS/x3model/blob/main/docs/formats.md). They are not repeated here.

Related documents: [data_types.md](data_types.md) (the `T*` columns), [shaders.md](shaders.md) (the surface shader),
[file_system.md](file_system.md) (where a file is read from), [savegames.md](savegames.md).

## 1. Words

| Word | Meaning |
|---|---|
| body | a model file (`.bob/.pbb/.bod/.pbd` with a `BOB1` or text body): LODs, parts, material groups |
| scene (cut) | a file of parts (`CUT1` or text `VER:`). Each part names a body (`B`), a parent (`F`), a mode word (`C`) and keys |
| part index | the zero-based position of a part in the scene file. This is **not** the `P` number. The engine stores it on the node as its *clip index*, and `TShips` refers to parts by it |
| node | the runtime object built from one part |
| root | the object's own node. Its model is the type's head `body` column. For ships that column is usually `0`, meaning no model: the hull is then a scene part |
| type file | a table in `types\` (AP `addon\types\`, FL `addon2\types\`): `TShips`, `Dummies`, `Bodies`, `Components`, ... |

## 2. Names and ids

Type files and scenes name bodies and scenes by path, without the extension (`ships\argon\argon_M3_scene`).

- **Bodies**:
  - a name made of digits, or starting with `-`, is the id itself;
  - `""`, `0`, `NULL`, `Null` and `null` mean no body (id 0);
  - ids below 1000 and 1000..19999 are the fixed slots that `types\BodyData` names (unnamed fixed ids load
    `v\%05d`, see x3model);
  - any other name gets a dynamic id from 20000 up, in the order the names are first seen.
- **Scenes**: `types\CutData` names the fixed ids below 15000 (cutscenes, dock and gun sub-scenes); any other name
  gets an id from 50000 up.
- **Files**: a body or scene `<name>` is read as `objects\<name>`. Extensions are tried in the order
  `pbb bob pbd bod`, and the content picks the parser.
  `objects\` and `dds\` are paths at the game root, not under `addon\`. For where a mod puts them, see
  [file_system.md](file_system.md).
- A missing or broken body is marked as failed and not drawn, without a log line. A text body with a parse error
  ends the game with "Error in a game data file (<path>)". A scene that fails to load gives the object no scene
  parts.
- The type's head `body` column is passed to the root node as a 16-bit value. A type's own body must therefore have
  an id below 32768. Scene parts and dummies are not limited this way.

## 3. Type entry to scene

| Class (`T*` file) | Scene column(s) | Built as child nodes? |
|---|---|---|
| Ship (`TShips`) | ship scene, cockpit scene | ship scene: yes. The cockpit scene is used for the player's view (section 8) |
| Dock / Factory (`TDocks`, `TFactories`) | scene | yes |
| Gate (`TGates`), Special (`TSpecial`) | scene | yes |
| Sun (`TSuns`), Planet (`TPlanets`) | scene | yes |
| Cockpit (`TCockpits`) | turret view scene | for the turret view (section 8) |
| Asteroid (`TAsteroids`), Debris (`TDebris`) | scene (+ debris map cut) | **no**. Only the type's body is drawn. The scene id serves as the type's key, for example for a cutscene part that names it |
| Wrecks (`T*Wrecks`) | scene | the wreck uses the body `<name>_wreck` (section 7.5) |
| Missile (`TMissiles`) | split scene | used by split missiles |

When the type files load, ship, dock and factory scenes are already walked once to collect the docking ports of
the type. A broken scene therefore shows up at game start.

## 4. How a part becomes a node

Building an object walks its scene's parts in file order. The part's body decides what each becomes:

| Part body | Result |
|---|---|
| `-1` | skipped (in cutscenes it is a camera) |
| equal to the root's body (when that is not 0) | not built. The part's first position key, negated, becomes the scene offset |
| `-2` | point light, range 600 m |
| 1000..1999 | light of `types\LightTypes` row `body-1000` (section 9) |
| listed under `SBTYPE_CONTAINER` in `types\Bodies` | skipped, no node |
| a `types\Dummies` body | dummy node with its sub-scene (section 5) |
| anything else | model node |

Then, for every node:

- **Parent**: `F` names the parent's `P` number. Without `F`, the node hangs under the root. Parents listed after
  their children are re-attached after the build.
- **Mode word**: `C` is stored on the node (`cutPartMode`). It is read by jets (section 7.4) and by turret
  derivation (section 7.2).
- **Animation**: a part with more than one key of any track and a clip longer than 2 ms animates. It starts at a
  random phase unless the object has the fixed-phase flag.
- **Classification by `types\Bodies` list**:

| List | Effect on the node |
|---|---|
| `SBTYPE_2D` | faces the camera, no collision |
| `SBTYPE_2D2` | faces the camera with roll, no collision |
| `SBTYPE_2DY` | billboard about one axis |
| `SBTYPE_FC` | billboard |
| `SBTYPE_JET` | engine jet (section 7.4), no collision, initial scale z 0.005 |
| `SBTYPE_SMALLJET` | hidden when small on screen. Not driven as a jet |
| `SBTYPE_TURRET` | hidden when small on screen |
| `SBTYPE_DOCKPOINT` (and body 19030 `stations\docks\spawn_dummy`) | hidden, no collision |
| `SBTYPE_LOGO` | on factories owned by the player's race (race 10): replaced by the player logo body |
| `SBTYPE_CONTAINER` | the part is skipped |
| `SBTYPE_RADAR`, `SBTYPE_DISPLAY`, `SBTYPE_FACECAMERA` | no engine effect. Scripts can only query them |

- **Collision tree**: each model node builds one (section 11), unless it is a jet, a camera-facing node (`2D`,
  `2D2`), a dock point, or a hidden dummy.

## 5. Dummies (`types\Dummies`)

A dummy is a body listed in `Dummies` under one of five kinds. Each record has these fields:

1. the body;
2. its flags;
3. for kinds that have states: a count, then pairs of (state, sub-scene);
4. for guns: a count, then up to 3 pairs of (part body, `GUNPARTF_*` rotation axes).

When a scene part uses a dummy body, the dummy's default-state sub-scene is built as the node's children.
The dummy's own body is not drawn for ports and docks.

| Kind | Used for | Default state |
|---|---|---|
| `SDTYPE_ANIMATED` | docking ports when any `ANIMATEDF_DOCKPORT_*` class bit (low 16 bits) is set; otherwise animated props | 0 |
| `SDTYPE_DOCK` | dock arm assemblies (hidden node, children built) | 0 |
| `SDTYPE_DOORWAY` | doors (`DWF_OUTERDOCK`, `DWF_INNERDOCK`, `DWF_PLATFORM`, `DWF_CARRIER`) with OPENING/CLOSING/OPEN/CLOSED cuts | 3 (closed) |
| `SDTYPE_GUN` | gun mounts and turrets (`GUNF_FIXED`, `GUNF_ROTATE`), states `GUNSTATUS_INITIAL`, `GUNSTATUS_FIRING` | 0 |
| `SDTYPE_CONNECTION` | complex connection points (stations) | none |

The sub-scenes are ordinary scenes, named by `CutData` id or by name.

## 6. `types\Components`

A table of points per body, in three sections:

| Section | Meaning |
|---|---|
| `SCTYPE_LASER` | muzzles: one record per laser the body carries |
| `SCTYPE_COCKPIT` | the eye point of a view |
| `SCTYPE_DOCKING` | a docking point |

Each record holds flags (`LASERF_ROTATE` or `NULL`), a position, and a direction.

- **Units**: position and direction are fractions of the body's size (LOD 0 value). The engine multiplies them by
  the node's size.
- **Direction**: used only with `LASERF_ROTATE`. Otherwise the muzzle fires along the node's +Z.
- **Regeneration**: the engine regenerates `Components` only when no layer has the file. The stock catalogues always
  have it, so **a new body that needs a muzzle or an eye point needs a hand-written row** in a modded copy of
  `Components`.
- **How regeneration would derive the points** *(inferred, background only)*: from mesh part flags (`0x200` laser,
  `0x8000` cockpit, `0x1000` docking; position = part bounds centre), and directions from triangles flagged `0x20`
  or `0x40`.

## 7. Ships

### 7.1 View points and gun groups come from `TShips`

`TShips` in AP and FL is file version 50. Even versions carry the tables explicitly, after the class column:

- **View points**: per view point, `turret number; gun group; body; part index`. View point 0 is the main cockpit;
  1..6 are turrets 1..6.
- **Gun groups**: per group:
  - `first gun slot; gun slot count; turret number; mount count`;
  - then per mount: `first weapon slot; weapon slot count; mount body; mount part index; barrel body; barrel part
    index`. The barrel index is an index inside the gun dummy's sub-scene, or `-1`.

The engine finds each node as **the first direct child of the root whose part index and body both match**. The
root itself is checked first.

- A gun or camera part parented to another part (`F`) is not found *(inferred: the search only covers direct
  children)*.
- If you insert, delete or reorder parts in a ship scene, every later part index in the ship's `TShips` row is
  wrong. Update the indices, or append new parts at the end of the scene.

Other columns that feed these tables:

- `TShips` turret columns (6 pairs of `TCockpits index; position`) give each turret view point its `TCockpits` row.
  That row supplies the turret's compatible laser classes and its view scene.
- The `position` value is read only by scripts.

### 7.2 Odd-version `TShips`: tables derived from the scene

If the file version is odd, the loader derives the tables from the scene instead:

- the part's `C` word is the turret number: 1 is the main cockpit, 2..7 are turrets 1..6, and values below 1 count
  as 1;
- turret numbers must be contiguous, because the scan stops at the first number with no parts;
- a turret is skipped if its `TCockpits` row has no laser classes;
- a part whose body has a `SCTYPE_COCKPIT` component becomes that turret's view point;
- a part whose body has `SCTYPE_LASER` components adds a mount with one weapon slot per record;
- a gun-dummy part adds one mount per part of its sub-scene that has laser components. Only the dummy part's own
  `C` word counts.

Stock files never take this path. Use it only if you write the whole `TShips` file yourself.

### 7.3 Guns and turrets at run time

- **Muzzles**: one weapon slot per `SCTYPE_LASER` record of the barrel body if there is one, otherwise of the mount
  body. The muzzle sits at the component position × node size.
- **Direction**: the barrel's +Z, or the component direction with `LASERF_ROTATE`, otherwise +Z.
- **Visibility**: gun mount nodes start hidden and are shown when a laser is installed in that slot.
- **Gun dummies with `GUNF_ROTATE`**: the dummy node is hidden. Each `GUNPARTF_*` part of its sub-scene turns to
  aim:
  - `ROTATEALPHA`: yaw;
  - `ROTATEBETA`: pitch;
  - `ROTATEGAMMA`: polar.
- **Gun dummies with `GUNF_FIXED`**: these play their `GUNSTATUS_FIRING` cut when firing.
- **Rotation limits**: fixed at ±90° yaw and pitch. No column changes them.
- **Turn rate**: the slowest yaw/pitch cap among the lasers installed in the group, 0.25 turn/s by default.
- **Turret aim frame**: the view-point node's rotation, with its origin at that body's `SCTYPE_COCKPIT` point.

### 7.4 Engine jets: the `C` word of a jet part

Only **direct children of the root** whose body is in `SBTYPE_JET` are driven. Their length (z scale) follows
speed and turning.

| `C` bit | Meaning |
|---|---|
| `0x1` (or `C` = 0) | main jet: length grows with speed |
| `0x2` | braking jet: longer while decelerating |
| `0x4` / `0x8` | yaw + / yaw − |
| `0x10` / `0x20` | pitch + / pitch − |
| `0x40` / `0x80` | roll + / roll − |
| `0x1000` | main and alternate jets: the jet's own mesh is shown. Without it the mesh is always hidden; only the effect and trail run |
| `0x8000` | alternate set: shown instead of the main set while the ship's `Flight` mode has entry flag 1 |
| `0x2000` | no `TShips` trail on this jet |
| `0x4000` | no `TShips` engine effect on this jet |

- One `TShips` engine effect (an `effects` row) and one trail are created per main jet, at the jet's position. This
  applies to jets whose `C & 0xffe` is 0.
- Stock nozzles commonly use `C 0x7001`. Steering jets with no `0x1000` scale but stay invisible *(inferred from the
  hide rule; check in game)*.

### 7.5 Destruction, debris, wreck, hits

| Event | What happens |
|---|---|
| Destruction | spawns the `TShips` destroy effect, default `effects` row 0x30 |
| Breakup | each **direct child of the root** with a body becomes a flying debris piece, unless it is a jet or its `BodyData` "explosion effect" column is `0` (the default `-1` counts). The type's debris effect must be non-zero |
| Wreck | needs a `TShipsWrecks` row at the same index as the ship, with a loadable body, and a destroy effect element flagged Wreck. A wreck body named `<original>_wreck` takes the original body's size |
| Hits and shields | the projectile's impact effect plays at the hit point. The ship scene needs nothing for hits or shields |

### 7.6 Chase view

The chase camera is new in x3rw. It uses only the ship's radius and needs nothing in the scene.

## 8. Cockpits and views

- **Cockpit scenes**:
  - the player's main view loads the `TShips` cockpit scene;
  - a turret view loads `TCockpits[turret cockpit].scene`;
  - parts with bodies 1000..1999 become lights; other parts are models with a LOD 0 collision tree.
- **The eye**:
  - it sits at the view-point node's `SCTYPE_COCKPIT` record 0 × node size, rotated by the node;
  - it looks along the view node's rotation; the component's direction is not used;
  - a view node without a cockpit component falls back to the outside view.
- **Changing a cockpit scene** is save-safe: when a save's cockpit parts do not match the current scene, the player's
  cockpit is rebuilt from the scene on load.

## 9. Lights in scenes

- Part body `B 1nnn` uses row `nnn` of `types\LightTypes`. The row's fields are
  index, kind (0 off, 1 directional, 2 point, 3 spot), RGB, two flag values, a lens parameter and a range.
- A row the file does not list is a directional light whose colour is the three digits of `nnn` (0..9 each,
  scaled to 255).
- A row of kind 0 makes no node.
- x3rw draws at most 8 point lights per draw.

## 10. Docks, stations, complexes, gates, asteroids

### 10.1 Docking ports

A port is a scene part whose body is an `SDTYPE_ANIMATED` dummy with any `ANIMATEDF_DOCKPORT_*` class bit set.

- **Port number**: the type's ports are numbered in build order: file order, depth first through dummy
  sub-scenes. Scripts and saves address ports by that number. Changing the order of ports in a used type changes
  which port is which. Changing their count keeps saves loading, but existing objects get no working added ports
  ([savegames.md](savegames.md#type-files-typesttxt-icontypes-)).
- **Approach nodes** come from the port dummy's sub-scene:

  | Part body | Approach slot | Used by |
  |---|---|---|
  | 535 | 0 | M3/M4/M5 |
  | 10495 | 1 | TS/TS_P/GO/TP (and fighters when slot 0 is missing) |
  | 10496 | 2 | everything else, and the last fallback |

- **Hangar and quick-launch ports** (`ANIMATEDF_DOCKPORT_HANGAR` / `QUICKLAUNCH`) instead take up to 4 parts with
  body 535, in order, as a list of tubes.
- **Moving sub-parts**: sub-scene parts with more than one key (doors, arms; up to 6 per port) are the port's
  animation. Their range is the `start 1` / `end 1` notes of the dummy's first state cut.
- **Flags**:

  | Flag | Meaning |
  |---|---|
  | `TL TS M0..M8 TL_P TS_P GO M6 TP M7 TM` | which ship classes may use the port. Groups: `FIGHTER`, `TRANSPORT`, `LITTLESHIP`, `BIGSHIP`, `HUGESHIP`, `STANDARD` |
  | `UDFWD` (0x20000) | when a ship backs out, the approach side flips to the node's +Z |
  | `STARTONLY` / `LANDONLY` | the port answers a script's query only when it asks for a launch / a landing *(the flag argument's meaning is inferred from the names)* |
  | `HANGAR` (0x100000) | inner port: the ship is carried inside, doors and guide lights sit on the parent |
  | `BELOW30` / `BELOW60` | the approach line is tilted 30° / 60° downward in the port node's frame |
  | none of the tilt flags | the approach point lies on the port node's −Z side |

- **Approach point**: the engine steps out from the port node along the approach line until it clears the
  station's radius.
- **Guide lights and arrows**: placed by the engine. They need nothing in the scene.

### 10.2 Station parts

- `SDTYPE_DOCK` dummies (dock arm assemblies) build their sub-scene with a hidden node.
- `SDTYPE_DOORWAY` dummies hold door animations.
- Dock and factory collision trees are built from LOD 1 of each part (section 11).

### 10.3 Complex connection points

A connection point is a **direct child of the factory root** whose body is the `SDTYPE_CONNECTION` dummy (stock:
`dummy_connection`). Up to 32 count.

- **Placement**: the tube leaves from the point pushed 0.4 × the node's size along the part's local +Y.
- **Special hub bodies**: 10444 gives 4 fixed points (±X, ±Y of the part); 10524 gives 3 points.
- **Edge cases**: a station with exactly one point duplicates it. A station with none makes the complex build fail.
- The tube pieces are placed by the engine.

### 10.4 Gates

The scene builds as usual. The activation ring lights are placed from the gate's radius along its local +Z, closer
together for subtypes 5..8. The gate's opening therefore faces +Z.

### 10.5 Asteroids

Only the `TAsteroids` body is drawn (section 3). Asteroid materials use the surface shader's asteroid variant (see
[shaders.md](shaders.md)).

## 11. Collision

A node's collision tree is built from one LOD of its body:

| Case | LOD used |
|---|---|
| ship parts (not large classes) | the coarsest LOD |
| dock parts and large-ship parts (TL, M0, M1, M2, TL_P, M6, M7, TM, M8) | LOD 1 |
| a root's own model (non-zero type body) | LOD 0 at creation. After a script command that rebuilds all collision trees: LOD 1, and its model parts LOD 0 |
| cockpit parts | LOD 0 |
| `BodyData` collision column: `-1` | no collision tree |
| `BodyData` collision column: `n` ≥ 0 | LOD `n & 0xff` |
| `BodyData` collision column: `0x100` bit | also take every group |

- A LOD past the body's count clamps to the last.
- Parts with mesh flags `0xa0` and transparent groups are left out unless every group is taken.
- A LOD with no triangles left gives no collision.
- Give every body a closed, reasonably sized coarse LOD: that is what ships collide with.

## 12. LODs

LOD selection is by screen size:

- **LOD 0's value** is the body's size. Its switch value is fixed.
- **LOD n's value** is its switch threshold for the metric `radius × 640 / distance`, scaled by 1.0 (high quality)
  to 1.2 (low).
- **Adjustments**: the view-distance setting can force LOD 0. A LOD whose GPU data is not ready yet is replaced by
  a neighbour.
- **Small-detail cull**: nodes of guns, docks, turrets and small jets carry a size threshold and are hidden when
  they become small on screen.
- **Coarse LODs**: from LOD 3 on, effect materials use their plain technique instead of the bump-mapped one
  *(inferred)*.

## 13. Materials

Bodies keep the original material records. x3rw maps them onto its own shaders; the shader side is in
[shaders.md](shaders.md).

- **Classic materials** (MAT1/3/5, classic MAT6) are drawn with `standard_lighting`. Their blend mode comes from the
  material flags:

  | Flags | Mode |
  |---|---|
  | none | opaque |
  | `0x1` | alpha test |
  | `0x2` | additive |
  | `0x4` | alpha blend |
  | `0x40` / `0x80` | multiply ×2 / multiply |
  | `0x400` | source colour |
  | `0x10` | two-sided |

- **Effect materials** (MAT6 flag `0x02000000`):
  - The effect name is used with a trailing `.fx` removed and lowercased. `max_standard_lighting` counts as
    `standard_lighting`.
  - The name is mapped through `shaders/effects/surface.remap` onto the `surface` shader:
    `standard_lighting`, the race effects (`argon`, `boron`, `khaak`, `xenon`, `paranid`, `split`, `teladi`,
    `terran`), `xt_standard_lighting`, `xt_standard_lighting_damage`, `xt_terraformer`, `asteroid`.
  - `glass` maps to the transparent surface shader.
  - A few effects keep their own shader (planets, nebulae, particles, `gui2d`, ...).
  - The MAT6 technique number is ignored.
  - `g_CullMode = 1` makes the material two-sided (the `…2s` variant).
- **Unknown effect name** (no `surface.remap` row names it and the shader set has no effect of that name): the
  part is **not drawn**; `x3rw.log` names the effect once (`model warning: effect '<name>' ...`). Use only stock effect names, or give the new name remap rows
  ([shaders.md, "A new effect name"](shaders.md#a-new-effect-name)).
- **Parameters**:
  - a parameter the stock effect does not declare is dropped silently;
  - an unknown parameter *type* fails the whole body;
  - textures are read from `t_DiffuseTexture`, `t_BumpTexture`, `t_SpecularTexture`, `t_LightMapTexture`,
    `t_CubeMapTexture`, `t_DetailTexture`, `t_OcclusionTexture`;
  - blending is controlled by `g_AlphaBlendEnable` / `g_SrcBlend` / `g_DestBlend` and `g_ALPHATESTENABLE`.
    `g_ALPHATESTENABLE=1` makes the material opaque with alpha test.
- **Blended draws** need an effect with a transparent pair. One without it is not drawn, and
  `x3 gpu: not drawn: effect …` goes to `%TEMP%\x3_gpu.log`.

## 14. Textures

- **Lookup**: for a texture named `foo` (path and extension
  dropped):
  1. `dds\foo` (`.pck` then `.dds`);
  2. `textures\<path>` (`.pck`, `.dds`);
  3. `.tga`;
  4. `.jpg`.
  A name ending in `.jpg`/`.tga` is tried as that file first. `.png`/`.bmp` are not looked up. A texture name
  that contains `\Desktop\` (an exporter's absolute path) skips the lookup and gets the placeholder.
- **DDS formats**:
  - DXT1–DXT5 and the D3D9 uncompressed formats (A8R8G8B8, X8R8G8B8, R5G6B5, A8, L8, V8U8, ...);
  - a DX10 header only for BC6H and BC7, with sides that are multiples of 4;
  - cubemaps for `t_CubeMapTexture`;
  - volume textures are refused.
- **Mips**:
  - a DDS keeps its own mip chain; missing levels are **not** generated, so ship full mip chains;
  - JPG/TGA get box-filtered mips;
  - lower texture quality drops top levels but keeps at least 7.
- **Sizes**: non-power-of-two is accepted but resampled up to a power of two, except BC6H/BC7. Prefer
  power-of-two DXT or BC7.
- **Missing texture**: a gray, flat-normal, white, black or neutral placeholder by name suffix (`diff`, `bump`,
  `spec`, `light`, `occl`, `envi`). There is no log line.
- **Bump textures**: `_bump` becomes `_low_bump` when the low-detail bump setting is on, so ship both if you name
  textures that way.
- **Refused images**: logged as `image refused …` in `verify.log` of the texture cache
  (`%LOCALAPPDATA%\Egosoft\X3AP|X3FL\texcache\`).
- **Cache**: decoded textures are cached there, keyed by name and checked against the source.
- **Paths**: texture paths must be under 252 characters.

## 15. GPU-side requirements (x3rw only)

- **Meshlets and instancing**:
  - every material group of every LOD becomes one GPU mesh, split into meshlets of at most 64 vertices / 124
    triangles (meshoptimizer);
  - groups above 65535 unique vertices use 32-bit indices; there is no per-body vertex cap;
  - there are scene-wide pools (4M vertices, 8M triangles, 512K meshlets, 64K meshes, 64K instances); a full pool
    drops draws and logs once;
  - a group with no triangles is skipped;
  - no grouping by "same body" is needed from the model.
- **Ray tracing (shadows, reflections, GI)**:
  - one BLAS per mesh, cached on disk by a hash of the geometry, so an edited body rebuilds by itself;
  - an **alpha-tested** material is traced with its diffuse alpha: put the cut-out in the diffuse alpha and mark the
    material alpha-test (`g_ALPHATESTENABLE=1` or classic flag `0x1`), not alpha-blend;
  - **blended** materials are not ray-traced at all: they cast no RT shadow and do not appear in RT reflections;
  - degenerate triangles are harmless;
  - out-of-range indices are clamped to 0, which degenerates the triangle.
- **Skinning**: `BONE`/`WEIG` data is read, but geometry is drawn rigid (no GPU skinning). No stock body uses it.

## 16. Limits

| Item | Limit |
|---|---|
| fixed body ids / scene ids | `BodyData`: < 20000; `CutData`: < 15000 (dynamic ids above) |
| type head body id | < 32768 |
| view points / gun groups / mounts per group / turrets | 7 / 10 / 12 / 6 |
| gun parts per gun dummy | 3 |
| approach nodes per port / port animation parts | 4 / 6 |
| connection points per station | 32 |
| point lights per draw | 8 |
| keys per track | 20 000 |
| material parameters | 72 per material, names ≤ 40 chars, effect name < 64 chars |
| textures per part material | 12 |
| texture ids / live images | 32768 / 16384 |
| meshlet | 64 vertices, 124 triangles |

## 17. Recipes

### 17.1 A new ship model, end to end

1. **Model**: export a similar stock ship and its scene with x3model (`x3model export "<game>|objects/ships/…_scene.pbd" s.fbx`). Edit in a DCC. Import the body (`x3model import hull.fbx ships_mymod_hull.pbb`) and the scene (`… scene.fbx mymod_scene.pbb`). Use new names, not stock ones, so stock ships stay untouched.
2. **Hull**: keep the hull as part 0 (`C 1`) under the root, as stock ships do. Leave the `TShips` head body at `0`.
3. **Mounts**:
   - weapon mounts: parts using existing gun bodies (`ships\props\weapondummy`, a gun dummy from `Dummies`), or your
     own body plus a `Components` `SCTYPE_LASER` row;
   - a camera part for each turret (a body with an `SCTYPE_COCKPIT` row; stock uses `ships\props\cameradummy`);
   - all of these as **direct children of the root** (no `F`).
4. **Jets**: parts with a body from `SBTYPE_JET` (or add your body to that list in `Bodies`), as direct children of
   the root, with `C` bits from section 7.4.
5. **Files**: bodies, scene and textures lie outside the data folder, so they go into the mod's catalogue
   ([file_system.md](file_system.md#installing-a-mod)). Use full-mip DDS (`dds\<name>.dds`), and only stock effect
   names (or a new name with its remap rows, section 13).
6. **`TShips` row** (columns in [data_types.md](data_types.md)):
   - scene and cockpit-scene names;
   - turret `TCockpits` pairs;
   - the view-point table: body + part index of the hull for view 0, of each camera part for turrets;
   - the gun-group table: per mount, first weapon slot, count = its laser records, mount body + part index, barrel
     body + index or `-1`.
   - Count part indices in file order from 0. `x3model info <scene>` lists the parts.
7. **Check**: run the game on a copy of a save ([testing.md](testing.md)). Spawn the ship, fly it, open every turret
   view, fire every group, and dock it at a station.

### 17.2 Add or move a turret or gun

- **Move**: change the part's position keys. Nothing else changes.
- **Add**:
  1. Append the part at the end of the scene, so earlier part indices keep their numbers.
  2. Add the mount to the right gun group in `TShips`, renumbering first-weapon-slot / first-gun-slot after it.
  3. For a new turret, add a view point and fill the next turret `TCockpits` pair.
- A rotating turret is a `GUNF_ROTATE` gun dummy. Its yaw and pitch parts are listed in `Dummies` with
  `GUNPARTF_*`. The limit is ±90°.

### 17.3 Add or move a docking port

- **Move**: change the port part's keys.
- **Add**:
  1. Place a part whose body is an existing port dummy of the right class (`Dummies`, `SDTYPE_ANIMATED`), or a new
     dummy record with its own sub-scene containing approach parts 535 / 10495 / 10496.
  2. The approach runs along the part's −Z unless tilt flags are set.
  3. Append it after the existing ports, so their numbers stay.
- **Saves**: a changed port count still loads. On objects that exist in the save, added ports stay empty and
  nothing docks there, and removed ports are dropped with their state ([savegames.md](savegames.md)); only objects
  created afterwards have the new ports. When existing stations must get them, add a new type (an appended row with
  its own scene) or state that the mod needs a new game.

### 17.4 Replace a station model

1. Keep the scene name or change the `TDocks` / `TFactories` scene column.
2. Keep every port dummy part and its order. For factories, keep the `dummy_connection` parts as direct children of
   the root, with +Y pointing where tubes should leave.
3. Give the bodies a LOD 1 that is a good collision hull (docks collide on LOD 1), or set the `BodyData` collision
   column.
4. **Saves**: the save loads; with another port count an existing station has only its old ports working (17.3). An existing station keeps the node tree saved with it (its parts, their bodies by name,
   positions and part indices): a changed body file shows on it, a changed scene layout only on stations created
   afterwards *(inferred from the save format)*.

## 18. Mistakes vanilla modders make that break here

- **Scene edits shift part indices.** `TShips` refers to parts by position. Inserting a part in the middle of a ship
  scene moves guns and cameras to wrong nodes or loses them. Append instead. This includes copies made in a DCC:
  x3model orders new parts parent-first.
- **Guns, cameras and jets must be direct children of the root.** Nested under another part, they are not found or
  not driven.
- **New bodies with muzzles or eye points need `Components` rows.** The file is never regenerated, because a stock
  copy exists.
- **Effect names**: a custom `.fx` name without remap rows makes the part invisible in x3rw. A misspelled parameter
  is ignored. A wrong parameter type fails the whole body.
- **Transparency**:
  - use alpha test, not alpha blend, for cut-outs: blended parts cast no ray-traced shadow;
  - blended parts with a material that has no transparent pair are not drawn.
- **DDS without mips** shimmers and is never fixed by the engine. Non-power-of-two DXT gets resampled.
- **Jets without `0x1000` in `C`** never show their mesh.
- **Collision**: ships collide on their coarsest LOD, docks on LOD 1. A placeholder coarse LOD gives wrong
  collisions.

## 19. Not verified

- In-game appearance of any recipe above. The behaviour was read from code, not observed.
- The exact visual result of steering jets without `0x1000`.
- Whether a scene part can be marked as a nozzle by scene data: nothing that sets the engine's nozzle flag was
  found.
