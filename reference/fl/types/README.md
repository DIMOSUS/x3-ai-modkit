# Type files of FL

Generated from x3rw's loaders (engine commit f6e33559a, edition FL). Do not edit by hand. Folder: `addon2/types/`.

## T* tables (one row per type of an object class)

Loaded at startup in this order (TCockpits before TShips: ship turrets refer to cockpits). A missing table leaves its class without types.

| File | Class | Stock version | Stock rows | Columns |
|---|---|---|---|---|
| [TBullets](TBullets.md) | 0 `Bullet` | 55 | 45 | 49 |
| [TBackgrounds](TBackgrounds.md) | 2 `Background` | 25 | 110 | 38 |
| [TSuns](TSuns.md) | 3 `Sun` | 47 | 11 | 19 |
| [TPlanets](TPlanets.md) | 4 `Planet` | 747 | 152 | 37 |
| [TDocks](TDocks.md) | 5 `Dock` | 47 | 64 | 28 |
| [TFactories](TFactories.md) | 6 `Factory` | 47 | 490 | 29 |
| [TCockpits](TCockpits.md) | 25 `Cockpit` | 51 | 208 | 19 |
| [TLaser](TLaser.md) | 8 `Laser` | 50 | 39 | 23 |
| [TShields](TShields.md) | 9 `Shield` | 47 | 6 | 21 |
| [TMissiles](TMissiles.md) | 10 `Missile` | 50 | 36 | 37 |
| [TWareE](TWareE.md) | 11 `WareEnergy` | 47 | 1 | 17 |
| [TWareN](TWareN.md) | 12 `WareNatural` | 47 | 100 | 17 |
| [TWareB](TWareB.md) | 13 `WareBio` | 47 | 16 | 17 |
| [TWareF](TWareF.md) | 14 `WareFood` | 47 | 13 | 17 |
| [TWareM](TWareM.md) | 15 `WareMinerals` | 47 | 4 | 17 |
| [TWareT](TWareT.md) | 16 `WareTech` | 47 | 142 | 17 |
| [TAsteroids](TAsteroids.md) | 17 `Asteroid` | 47 | 10 | 21 |
| [TGates](TGates.md) | 18 `Warpgate` | 47 | 26 | 18 |
| [TSpecial](TSpecial.md) | 20 `Special` | 47 | 127 | 18 |
| [TShips](TShips.md) | 7 `Ship` | 50 | 427 | 79 + repeated |
| [TDebris](TDebris.md) | 28 `Debris` | 47 | 21 | 21 |
| [TDocksWrecks](TDocksWrecks.md) | 29 `DockWreck` | 47 | 62 | 20 |
| [TFactoriesWrecks](TFactoriesWrecks.md) | 30 `FactoryWreck` | 47 | 441 | 20 |
| [TShipsWrecks](TShipsWrecks.md) | 31 `ShipWreck` | 49 | 368 | 20 |

## Other type files the engine reads

| File | Required | Meaning |
|---|---|---|
| `Animations` | no | Texture animations. |
| `Bodies` | yes (the game does not start without it) | Named body lists (SBTYPE_* lists of body names). |
| `BodyData` | no | Per-body settings. |
| `BodyDummies` | no | Bodies that carry dummies. |
| `Components` | no | Laser, cockpit and docking components of bodies. Regenerated from the bodies and scenes and written back when missing. |
| `CutData` | no | Cut-scene data names. |
| `Dummies` | yes (the game does not start without it) | Dummy (animated part) definitions: gun dummies, docking dummies and their states. |
| `effects` | no | Effect rows (explosions, debris, impacts): the ids TShips/TBullets/... effect columns refer to. |
| `Flight` | yes (the game does not start without it) | Flight tables. |
| `Globals` | no | Global game parameters (name;value). Missing: defaults. |
| `IconData` | no | Icon texture data. |
| `icontypes` | no | Icon types of the cockpit and HUD. |
| `Lensflares` | no | Lens-flare sets. |
| `LightTypes` | no | Light types. |
| `Matches` | yes (the game does not start without it) | Match tables (type substitutions). |
| `Materials` | no | Material table. |
| `Particles3` | no | Particle types (trails). |
| `Skins` | no | Skins (paint variants) of bodies. |
| `Sounds` | no | Sound table: the sound ids the type columns refer to. |
| `VideoLists` | yes (the game does not start without it) | Video lists. |
| `Videos` | yes (the game does not start without it) | Videos (comm portraits): the ids of videoId. |
| `WareLists` | yes (the game does not start without it) | Ware lists: count, then per list a count and that many type id strings (SS_*); TShips wareListIndex refers to them. |

## Type files the scripts read

Read by the KC objects (x3story), not by the engine; their format is the scripts' business.

| File | Meaning |
|---|---|
| `fonts.txt` | HUD and menu fonts. |
| `hq.xml` | Player headquarters: blueprints and upgrade table. |
| `patch_globals.txt` | Community patch settings (FL). |
| `TBoarding.txt` | Boarding values per ship type (FL). |
| `WarStates.xml` | War states of the races. |

## Members of the stock `types` folder

`animations.pck`, `bodies.pck`, `bodydata.pck`, `bodydummies.pck`, `components.pck`, `cutdata.pck`, `dummies.pck`, `effects.pck`, `flight.pck`, `fonts-l007.pck`, `fonts-l034.pck`, `fonts-l081.pck`, `fonts.pck`, `gamestarts-l007.pck`, `gamestarts.pck`, `globals.pck`, `hq.pck`, `icondata.pck`, `icontypes.pck`, `jobs.pck`, `jobwings.pck`, `lensflares.pck`, `lighttypes.pck`, `matches.pck`, `materials.pck`, `particles3.pck`, `patch_globals.pck`, `skins.pck`, `sounds.pck`, `tasteroids.pck`, `tbackgrounds.pck`, `tboarding.pck`, `tbullets.pck`, `tcockpits.pck`, `tdebris.pck`, `tdocks.pck`, `tdockswrecks.pck`, `tfacsizes.pck`, `tfactories.pck`, `tfactorieswrecks.pck`, `tgates.pck`, `tlaser.pck`, `tmissiles.pck`, `tplanets.pck`, `tshields.pck`, `tships.pck`, `tshipswrecks.pck`, `tspecial.pck`, `tsuns.pck`, `tutorials.pck`, `twareb.pck`, `twaree.pck`, `twaref.pck`, `twarem.pck`, `twaren.pck`, `twaret.pck`, `videolists.pck`, `videos.pck`, `warelists.pck`, `warstates.pck`
