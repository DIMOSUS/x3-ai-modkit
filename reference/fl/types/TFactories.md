# TFactories (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 6 `Factory` (`SSTYPE_FACTORY`). File `addon2/types/TFactories.txt` or `.pck`.

Factory and complex types. Products and resources are not columns here: the scripts take them from the ware template map (WareTemplate.xml in the maps folder), per factory row.

Stock file: version 47, 490 rows. Columns below are those of version 47.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

- The scene's docking ports are built from the scene when the table loads.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `subtypeId` | int or subtype name | Subtype group of the row (a plain number for classes without a name table). | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `bodyDefault` | int | Default body flags of new objects. | all versions |  |
| 8 | `passA` | fixed (decimal; x65536) | Station motion value A: the z component of the station's first pass vector (meaning in play not established). | all versions |  |
| 9 | `passB` | fixed (decimal; x65536) | Station motion value B: the z component of the second pass vector (not established). | all versions |  |
| 10 | `soundVolume` | int | Sound volume. | all versions |  |
| 11 | `sceneId` | string | The type's scene. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions |  |
| 12 | `stationFlags` | int | Station flags (read and kept). | all versions |  |
| 13 | `race` | int | Race id of the type. | all versions |  |
| 14 | `destroyEffect` | int | Explosion effect when destroyed. (refers to: effects row) | all versions | `SA_ShowDummyExplosion` |
| 15 | `debrisEffect` | int | Debris effect when destroyed. (refers to: effects row) | all versions |  |
| 16 | `shieldPower` | int | Generator power per second that recharges the station shields. | all versions | `SA_GetTypeShieldPowerGeneration` |
| 17 | `scaleFactor` | fixed (decimal; x65536) | Factory size (1 = S, up to 3 = M, 5 = L, 10 = XL, larger = XXL in the size names). | all versions | `SA_GetFactoryTypeScaleFactor` |
| 18 | `iconId` | int or C_ICON_NAMES name (unknown name reads 0) | HUD/menu icon: an ICON_* name or its number. | all versions |  |
| 19 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 20 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 21 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 22 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 23 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 24 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 25 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 26 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 27 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 28 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |

`C_FACTORY_SUBTYPE_NAMES` (name = value): `SG_FAC_SHIP`=0, `SG_FAC_TECH`=1, `SG_FAC_BIO`=2, `SG_FAC_FOOD`=3, `SG_FAC_POWER`=4, `SG_FAC_MINE`=5, `SG_FAC_STORAGE`=6, `SG_FAC_COMPLEX`=7, `SG_FAC_CCKIT`=8

`C_ICON_NAMES`: 898 names, listed in `types.json` (`enums`).
