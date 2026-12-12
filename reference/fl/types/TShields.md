# TShields (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 9 `Shield` (`SSTYPE_SHIELD`). File `addon2/types/TShields.txt` or `.pck`.

Shield types (equipment). TShips maxShieldType is a row index of this table.

Stock file: version 47, 6 rows. Columns below are those of version 47.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `subtypeId` | int | Subtype group of the row (a plain number for classes without a name table). | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `maxPowerUsed` | int | Power drawn per second while recharging. | all versions | `SA_GetShieldTypeMaxPowerUsed` |
| 8 | `strength` | int | Shield strength of one unit. | all versions | `SA_GetShieldTypeEnergyMax` |
| 9 | `parameter4c` | int | Read and kept; no reader in the engine (not established). | all versions |  |
| 10 | `efficiency` | fixed (decimal; x65536) | Recharge efficiency: shield points per unit of power. | all versions | `SA_GetShieldTypeEfficiency` |
| 11 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 12 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 13 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 14 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 15 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 16 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 17 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 18 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 19 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 20 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |
