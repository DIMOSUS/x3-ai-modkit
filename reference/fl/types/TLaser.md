# TLaser (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 8 `Laser` (`SSTYPE_LASER`). File `addon2/types/TLaser.txt` or `.pck`.

Laser (gun) types. The subtype column is the laser class (0..63) that ship gun groups and cockpits accept.

Stock file: version 50, 39 rows. Columns below are those of version 50.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

- A laser fits a gun group when its class is in the group's laser class set and its transportClass is not above the ship's maxCargoSize.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `laserClass` | int or subtype name | Laser class, 0..63 (names SG_LASER_* cover 0..31). Matched against the laser class sets of ships, gun groups and cockpits. | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `reloadTime` | int | Time between shots. | all versions | `SA_GetLaserTypeReloadTime` |
| 8 | `fireSoundId` | int | Sound played when fired. (refers to: Sounds id) | all versions |  |
| 9 | `bulletType` | int | Projectile: a TBullets row index. (refers to: TBullets row) | all versions | `SA_GetBulletTypeOfLaserType`, `SA_GetLaserTypeFlyFX`, `SA_GetLaserTypeHullDamage`, `SA_GetLaserTypeSectorHullDamage`, `SA_GetLaserTypeSectorShieldDamage`, `SA_GetLaserTypeShieldDamage` |
| 10 | `energyMax` | int | Energy store of the laser (SA_GetLaserTypeEnergyMax). | all versions | `SA_GetLaserTypeEnergyMax` |
| 11 | `rechargeRate` | fixed (decimal; x65536) | Recharge rate. | all versions |  |
| 12 | `iconId` | int or C_ICON_NAMES name (unknown name reads 0) | HUD/menu icon: an ICON_* name or its number. | all versions |  |
| 13 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 14 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 15 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 16 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 17 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 18 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 19 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 20 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 21 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 22 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |

`C_ICON_NAMES`: 898 names, listed in `types.json` (`enums`).

`C_LASER_SUBTYPE_NAMES` (name = value): `SG_LASER_IRE`=0, `SG_LASER_PAC`=1, `SG_LASER_MASS`=2, `SG_LASER_ARGON_LIGHT`=3, `SG_LASER_TELADI_LIGHT`=4, `SG_LASER_PARANID_LIGHT`=5, `SG_LASER_HEPT`=6, `SG_LASER_BORON_LIGHT`=7, `SG_LASER_PBE`=8, `SG_LASER_PIRATE_LIGHT`=9, `SG_LASER_TERRAN_LIGHT`=10, `SG_LASER_CIG`=11, `SG_LASER_BORON_MEDIUM`=12, `SG_LASER_SPLIT_MEDIUM`=13, `SG_LASER_TERRAN_MEDIUM`=14, `SG_LASER_TELADI_AF`=15, `SG_LASER_ARGON_AF`=16, `SG_LASER_SPLIT_AF`=17, `SG_LASER_PARANID_AF`=18, `SG_LASER_TERRAN_AF`=19, `SG_LASER_PPC`=20, `SG_LASER_BORON_HEAVY`=21, `SG_LASER_TELADI_HEAVY`=22, `SG_LASER_PIRATE_HEAVY`=23, `SG_LASER_TERRAN_HEAVY`=24, `SG_LASER_ARGON_BEAM`=25, `SG_LASER_PARANID_BEAM`=26, `SG_LASER_TERRAN_BEAM`=27, `SG_LASER_SPECIAL`=28, `SG_LASER_UNKNOWN1`=29, `SG_LASER_UNKNOWN2`=30, `SG_LASER_KYON`=31
