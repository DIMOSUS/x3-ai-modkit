# TFactoriesWrecks (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 30 `FactoryWreck` (`SSTYPE_FACTORYWRECK`). File `addon2/types/TFactoriesWrecks.txt` or `.pck`.

Wrecks of factories.

Stock file: version 47, 441 rows. Columns below are those of version 47.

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
| 7 | `sceneId` | string | The type's scene. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions |  |
| 8 | `density` | int | Stored in the wreck object when it is created (named density; its use in play not established). | all versions |  |
| 9 | `referencedBodyId` | string | Body of the intact object this wreck stands for. (body: a body file name, a body number, or empty / NULL for none) | all versions |  |
| 10 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 11 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 12 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 13 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 14 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 15 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 16 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 17 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 18 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 19 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |
