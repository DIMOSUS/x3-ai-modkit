# TShips (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 7 `Ship` (`SSTYPE_SHIP`). File `addon2/types/TShips.txt` or `.pck`.

Ship types (also satellites, mines, drones, beacons, UFOs: the script class column decides what the object is).

Stock file: version 50, 427 rows. Columns below are those of version 50.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

- Odd file versions have no view-point and gun-group blocks: the loader builds them from the ship scene and the Components file (one gun group per turret, turrets 2..7 only when their TCockpits row has laser classes). Even versions carry the blocks in the file. Stock files are even (50).

- Gun groups take their laser classes from the TCockpits row of their turret; the main group (and any group whose cockpit has no classes) takes the ship's compatibleLaserClasses.

- viewPoints, gunGroups and slots have 7, 10 and 12 entries in the row: larger counts in the file are not checked by the loader and overwrite the row. Keep viewPointCount <= 7, gunGroupCount <= 10, slotCount <= 12.

- Version 31 and later: missileMask is a bit mask over missile classes (TMissiles subtype column); the loader sets bit 15 on every non-zero mask. Older versions: the column is the highest missile class allowed.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `classCode` | int or subtype name | Ship subtype group (SG_SH_*). | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `speed` | int | Base maximum speed. | all versions |  |
| 8 | `acceleration` | int | Base acceleration. | all versions |  |
| 9 | `bodyDefault` | int | Default body flags of new objects. | all versions |  |
| 10 | `reactionDelay` | int | Pilot reaction delay in 50 ms steps. | all versions |  |
| 11 | `engineEffect` | int | Engine effect. (refers to: effects row) | all versions |  |
| 12 | `detailLevel` | int | Level-of-detail setting of new objects. | all versions |  |
| 13 | `energyBudget` | int | Generator power per second that recharges the shields (SA_GetTypeShieldPowerGeneration). | all versions | `SA_GetTypeShieldPowerGeneration` |
| 14 | `engineGlowAtRest` | int | Engine glow at rest. | all versions |  |
| 15 | `engineGlowAtMaxSpeed` | int | Engine glow at maximum speed. | all versions |  |
| 16 | `sceneId` | string | The type's scene. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions |  |
| 17 | `cockpitSceneId` | string | Cockpit scene. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions | `SA_GetShipTypeCockpitBody` |
| 18 | `compatibleLaserClasses` | laser class set (int or 0x hex, 64 bits) | Laser classes of the main gun group (and of every group whose turret cockpit has none). A number is the low 32 classes; 0x followed by up to 16 hex digits gives all 64. | all versions |  |
| 19 | `gunCount` | int | Number of laser slots (odd versions recount it from the scene). | all versions | `SA_GetMaxShipTypeLasers` |
| 20 | `maxLaserEnergy` | int | Laser energy capacity. 10000 when the file is older than version 37. | versions >= 37 | `SA_GetShipTypeLaserPowerMax`, `SA_ReloadShipLasers` |
| 21 | `laserRecharge` | fixed (decimal; x65536) | Laser energy recharge rate. | versions >= 37 | `SA_GetShipTypeLaserPowerReload` |
| 22 | `maxShieldType` | int | Strongest shield type: a TShields row index. (refers to: TShields row) | all versions | `SA_GetShipTypeMaxShieldType` |
| 23 | `maxShieldCount` | int | Number of shield slots. | all versions | `SA_GetShipTypeMaxNumShields` |
| 24 | `missileMask` | int | Missile classes the ship can fire: bit n allows TMissiles rows of class n. | all versions | `SA_GetShipTypeMissileMask` |
| 25 | `maxMissileCount` | int | Maximum missile count (SA_GetShipTypeMaxNumMissiles). | all versions | `SA_GetShipTypeMaxNumMissiles` |
| 26 | `speedUpgradeLimit` | int | Maximum engine tunings. | all versions | `SA_GetShipTypeMaxExtraSpeed` |
| 27 | `rotationUpgradeLimit` | int | Maximum rudder tunings. | all versions | `SA_GetShipTypeMaxExtraRotSpeed` |
| 28 | `minCargoVolume` | int | Base cargo bay size. | all versions | `SA_GetShipTypeTradeContainerSize` |
| 29 | `maxCargoVolume` | int | Maximum cargo bay size with upgrades. | all versions | `SA_GetShipTypeMaxTradeContainerSize` |
| 30 | `wareListIndex` | int | Predefined ware list: an index into WareLists (0 when the file is older than version 39). (refers to: WareLists list) | versions >= 39 | `SA_GetShipTypePredefinedWareCount` |
| 31 | `turretCockpit[0]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 32 | `turretPosition[0]` | int | Position (direction) of turret n+1. | all versions |  |
| 33 | `turretCockpit[1]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 34 | `turretPosition[1]` | int | Position (direction) of turret n+1. | all versions |  |
| 35 | `turretCockpit[2]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 36 | `turretPosition[2]` | int | Position (direction) of turret n+1. | all versions |  |
| 37 | `turretCockpit[3]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 38 | `turretPosition[3]` | int | Position (direction) of turret n+1. | all versions |  |
| 39 | `turretCockpit[4]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 40 | `turretPosition[4]` | int | Position (direction) of turret n+1. | all versions |  |
| 41 | `turretCockpit[5]` | int | TCockpits row of turret n+1 (turrets 1..6 after the main cockpit). (refers to: TCockpits row) | all versions |  |
| 42 | `turretPosition[5]` | int | Position (direction) of turret n+1. | all versions |  |
| 43 | `dockBaySize` | int | Docking bay size for carried ships. A large-class ship type with a value above 0 also gets the engine's gate-bypass flag. | all versions |  |
| 44 | `maxCargoSize` | int | Largest cargo size class the ship carries or mounts (compared with transportClass). | all versions | `SA_GetShipTypeMaxTKClass` |
| 45 | `race` | int | Race id of the type. | all versions |  |
| 46 | `maxHull` | int | Hull strength. | all versions |  |
| 47 | `destroyEffect` | int | Explosion effect when destroyed. (refers to: effects row) | all versions | `SA_ShowDummyExplosion` |
| 48 | `debrisEffect` | int | Debris effect when destroyed. (refers to: effects row) | all versions |  |
| 49 | `trail` | int | Particle trail of the moving object. (refers to: Particles3 type) | all versions |  |
| 50 | `variationIndex` | int | Variation index read by the scripts (SA_GetShipTypeVariation). | all versions | `SA_GetShipTypeVariation` |
| 51 | `rotationAcceleration` | int | Rotation acceleration. 100 when absent. | all versions |  |
| 52 | `shipClass` | int or C_OBJECT_CLASS_NAMES name (unknown name reads 0) | Script class of the object (OBJ_SHIP_*, OBJ_SATELLITE ...): which KC class runs the ship. Use a name from the list below or its number. | all versions | `SA_GetShipTypeClass` |
| 53 | `viewPointCount` | int | Number of view points (cockpits) that follow. | even versions | `SA_GetShipTypeCockpitTextID`, `SA_GetShipTypeNumCockpits`, `SA_GetShipTypeTurretIDFromCockpitID` |
| ... | *repeated `viewPointCount` times:* | | View points (cockpits): main cockpit first, then the turrets. | even versions | |
| +0 | `turretNumber` | int | Turret number: 1 = main cockpit, 2..7 = turrets 1..6. |  |  |
| +1 | `gunGroup` | int | Gun group index of this view point, -1 none. |  |  |
| +2 | `bodyId` | string | Body of the scene part the view sits on. (body: a body file name, a body number, or empty / NULL for none) |  |  |
| +3 | `clipIndex` | int | Index of that part in the ship scene. |  |  |
| ... | *end of repeat* | | | | |
| -11 | `gunGroupCount` | int | Number of gun groups that follow. | even versions | `SA_GetShipTypeLaserPosFromTurretID`, `SA_GetShipTypeNumGunsInTurret`, `SA_GetShipTypeNumLasersInTurret`, `SA_GetShipTypeNumTurrets`, `SA_GetShipTypeTurretTextID` |
| ... | *repeated `gunGroupCount` times:* | | Gun groups (one per turret with lasers). | even versions | |
| +0 | `firstGunSlot` | int | First laser slot (1-based) of the group. |  |  |
| +1 | `gunSlotCount` | int | Number of laser slots in the group. |  |  |
| +2 | `turretNumber` | int | Turret number of the group (1 = main). |  |  |
| +3 | `slotCount` | int | Number of weapon-part entries that follow. |  |  |
| +... | *repeated `slotCount` times:* | |  |  | |
| ++0 | `firstWeaponSlot` | int | First laser slot of the part. |  |  |
| ++1 | `weaponSlotCount` | int | Laser slots on the part. |  |  |
| ++2 | `bodyId` | string | Body of the scene part. (body: a body file name, a body number, or empty / NULL for none) |  |  |
| ++3 | `clipIndex` | int | Index of that part in the ship scene. |  |  |
| ++4 | `bodyId2` | string | Body of the gun-dummy part placed on it, -1 none. (body: a body file name, a body number, or empty / NULL for none) |  |  |
| ++5 | `subClipIndex` | int | Index of that gun-dummy part, -1 none. |  |  |
| +... | *end of repeat* | | | | |
| ... | *end of repeat* | | | | |
| -10 | `volume` | int | Cargo volume of one unit. | all versions |  |
| -9 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| -8 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| -7 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| -6 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| -5 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| -4 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| -3 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| -2 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| -1 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |

`C_OBJECT_CLASS_NAMES` (name = value): `OBJ_SHIP_M0`=2020, `OBJ_SHIP_M1`=2021, `OBJ_SHIP_M2`=2022, `OBJ_SHIP_M3`=2023, `OBJ_SHIP_M4`=2024, `OBJ_SHIP_M5`=2025, `OBJ_SHIP_M6`=2026, `OBJ_SHIP_M7`=2027, `OBJ_SHIP_M8`=2142, `OBJ_SHIP_TP`=2030, `OBJ_SHIP_TS`=2031, `OBJ_SHIP_TL`=2032, `OBJ_SHIP_TM`=2141, `OBJ_SHIP_TS_PIRATE`=2035, `OBJ_SHIP_TL_PIRATE`=2036, `OBJ_SHIP_GONER`=2039, `OBJ_SHIP_UFO`=2068, `OBJ_SHIP_ASTRONAUT`=2064, `OBJ_SATELLITE`=2065, `OBJ_SATELLITE2`=2080, `OBJ_BEACON`=2060, `OBJ_JUMPBEACON`=2062, `OBJ_RELAYBEACON`=2063, `OBJ_MINE`=2066, `OBJ_MINE2`=2143, `OBJ_MINE3`=2144, `OBJ_MINETR`=2145, `OBJ_ORBITALLASER`=2011, `OBJ_ORBITALLASER2`=2149, `OBJ_FIGHTDRONE`=2067, `OBJ_FIGHTDRONE2`=2146, `OBJ_FIGHTDRONEUSC`=2147, `OBJ_FREIGHTDRONE`=2092, `OBJ_RECONDRONE`=2150, `OBJ_SPACEFLY`=2070, `OBJ_SHIP_KHAAKCLUSTER`=2131, `OBJ_SHIP_SPECIALDRONE`=2151, `OBJ_SHIP_DRONECARRIER`=2152, `OBJ_SHIP_MISSILE_FRIGATE`=2153

`C_SHIP_SUBTYPE_NAMES` (name = value): `SG_SH_TL`=0, `SG_SH_TS`=1, `SG_SH_M0`=2, `SG_SH_M1`=3, `SG_SH_M2`=4, `SG_SH_M3`=5, `SG_SH_M4`=6, `SG_SH_M5`=7, `SG_SH_TL_P`=8, `SG_SH_TS_P`=9, `SG_SH_GO`=10, `SG_SH_M6`=11, `SG_SH_TP`=12, `SG_SH_M7`=13, `SG_SH_TM`=14, `SG_SH_M8`=15
