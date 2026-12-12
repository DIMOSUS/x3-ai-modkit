# TBackgrounds (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 2 `Background` (`SSTYPE_BACKGROUND`). File `addon2/types/TBackgrounds.txt` or `.pck`.

Sector backgrounds: a nebula family whose bodies are found by name (environments\nebulae\<family>\nebula_<family>_stars_NN, _background_NN, _outside_partNN, _dust_partNN) and fog and dust settings.

Stock file: version 25, 110 rows. Columns below are those of version 25.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

- The stock file is version 25: videoId and skinId of the common tail are not read (versions 33 and 47).

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `subtypeId` | int | Subtype group of the row (a plain number for classes without a name table). | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `familyName` | string | Nebula family: the folder and prefix of the background bodies. | all versions |  |
| 8 | `starBodyCount` | int | Star layers (1..16; other values become 16). | all versions |  |
| 9 | `nebulaBodyCount` | int | Background layers (1..16; other values become 16). | all versions |  |
| 10 | `outsideCount` | int | Outside parts (1..8; other values become 8; 1 before version 25). | versions >= 25 |  |
| 11 | `dustWeight[0]` | int | Weight of dust part n. | all versions |  |
| 12 | `dustWeight[1]` | int | Weight of dust part n. | all versions |  |
| 13 | `dustWeight[2]` | int | Weight of dust part n. | all versions |  |
| 14 | `dustWeight[3]` | int | Weight of dust part n. | all versions |  |
| 15 | `dustWeight[4]` | int | Weight of dust part n. | all versions |  |
| 16 | `dustWeight[5]` | int | Weight of dust part n. | all versions |  |
| 17 | `dustWeight[6]` | int | Weight of dust part n. | all versions |  |
| 18 | `dustWeight[7]` | int | Weight of dust part n. | all versions |  |
| 19 | `numDust` | int | Number of dust particles. | all versions |  |
| 20 | `colour[0]` | int | Ambient colour (R, G, B). | all versions |  |
| 21 | `colour[1]` | int | Ambient colour (R, G, B). | all versions |  |
| 22 | `colour[2]` | int | Ambient colour (R, G, B). | all versions |  |
| 23 | `hue` | int | Hue. | all versions |  |
| 24 | `fogNear` | int | Fog start (both fog values become 0 when fogFar < fogNear). | all versions |  |
| 25 | `fogFar` | int | Fog end. | all versions |  |
| 26 | `stardustPercent` | int | Stardust amount, percent (50 before version 24). | versions >= 24 |  |
| 27 | `dustColor[0]` | int | Dust colour (R, G, B); the ambient colour before version 24. | versions >= 24 |  |
| 28 | `dustColor[1]` | int | Dust colour (R, G, B); the ambient colour before version 24. | versions >= 24 |  |
| 29 | `dustColor[2]` | int | Dust colour (R, G, B); the ambient colour before version 24. | versions >= 24 |  |
| 30 | `volume` | int | Cargo volume of one unit. | all versions |  |
| 31 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 32 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 33 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 34 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 35 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 36 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 37 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |

Columns read only in other file versions:

| Column | Type | Read in | Meaning |
|---|---|---|---|
| `videoId` | int | versions >= 33 | Video id (Videos table). 0 when the file is older than version 33. |
| `skinId` | int | versions >= 47 | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. |
