# TMissiles (AP)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition AP). Do not edit by hand.

Object class 10 `Missile` (`SSTYPE_MISSILE`). File `addon/types/TMissiles.txt` or `.pck`.

Missile types. The subtype column is the missile class: the bit a ship's missileMask must have.

Stock file: version 50, 36 rows. Columns below are those of version 50.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `compatibilityMaskBit` | int or subtype name | Missile class, 0..31 (names SG_MISSILE_* cover 0..15): the bit of TShips missileMask that allows the missile. | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `speed` | int | Maximum speed. | all versions | `SA_GetMissileTypeSpeed` |
| 8 | `acceleration` | int | Acceleration. | all versions |  |
| 9 | `fireSoundId` | int | Sound played when fired. (refers to: Sounds id) | all versions |  |
| 10 | `bodyDefault` | int | Default body flags of new objects. | all versions |  |
| 11 | `parameter54` | int | Read and kept; no reader in the engine (not established). | all versions |  |
| 12 | `strength` | int | Damage. | all versions | `SA_GetMissileTypeMaxDamage` |
| 13 | `blastRadius` | int | Blast radius. | all versions |  |
| 14 | `lifetime` | int | Flight time before self-destruction. | all versions |  |
| 15 | `engineEffect` | int | Engine effect. (refers to: effects row) | all versions |  |
| 16 | `detailLevel` | int | Level-of-detail setting of new objects. | all versions |  |
| 17 | `destructionSoundId` | int | Sound of the explosion. (refers to: Sounds id) | all versions |  |
| 18 | `parameter74` | int | Read and kept; no reader in the engine (not established). | all versions |  |
| 19 | `soundVolume` | int | Sound volume. | all versions |  |
| 20 | `impactEffect` | int | Impact effect. (refers to: effects row) | all versions |  |
| 21 | `destroyEffect` | int | Explosion effect when destroyed. (refers to: effects row) | all versions | `SA_ShowDummyExplosion` |
| 22 | `trail` | int | Particle trail of the moving object. (refers to: Particles3 type) | all versions |  |
| 23 | `flags` | int | Missile flags (0 when older than version 29). | versions >= 29 | `SA_GetMissileTypeGuidance` |
| 24 | `launchDelay` | int | Delay between launches (500 when older than version 31). | versions >= 31 | `SA_GetMissileTypeLaunchDelay` |
| 25 | `iconId` | int or C_ICON_NAMES name | HUD/menu icon: an ICON_* name or its number. | versions >= 43 |  |
| 26 | `splitScene` | string | Scene of a multi-warhead (split) missile. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions |  |
| 27 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 28 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 29 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 30 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 31 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 32 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 33 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 34 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 35 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 36 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |

Columns read only in other file versions:

| Column | Type | Read in | Meaning |
|---|---|---|---|
| `impactEffect` | int | versions < 49 | Impact effect. |

`C_ICON_NAMES`: 839 names, listed in `types.json` (`enums`).

`C_MISSILE_SUBTYPE_NAMES` (name = value): `SG_MISSILE_LIGHT`=0, `SG_MISSILE_MEDIUM`=1, `SG_MISSILE_HEAVY`=2, `SG_MISSILE_TR_LIGHT`=3, `SG_MISSILE_TR_MEDIUM`=4, `SG_MISSILE_TR_HEAVY`=5, `SG_MISSILE_KHAAK`=6, `SG_MISSILE_BOMBER`=7, `SG_MISSILE_TORP_CAPITAL`=8, `SG_MISSILE_AF_CAPITAL`=9, `SG_MISSILE_TR_BOMBER`=10, `SG_MISSILE_TR_TORP_CAPITAL`=11, `SG_MISSILE_TR_AF_CAPITAL`=12, `SG_MISSILE_BOARDINGPOD`=13, `SG_MISSILE_DMBF`=14, `SG_MISSILE_COUNTER`=15
