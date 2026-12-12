# TPlanets (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 4 `Planet` (`SSTYPE_PLANET`). File `addon2/types/TPlanets.txt` or `.pck`.

Planets.

Stock file: version 747, 152 rows. Columns below are those of version 747.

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
| 7 | `colourR` | int | Colour, red. | all versions |  |
| 8 | `colourG` | int | Colour, green. | all versions |  |
| 9 | `colourB` | int | Colour, blue. | all versions |  |
| 10 | `sceneId` | string | The type's scene. (scene: a scene file name, a scene number, or empty / NULL for none) | all versions |  |
| 11 | `bodies[0]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 12 | `parameters[0]` | int | Parameter of body n. | versions >= 23 |  |
| 13 | `bodies[1]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 14 | `parameters[1]` | int | Parameter of body n. | versions >= 23 |  |
| 15 | `bodies[2]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 16 | `parameters[2]` | int | Parameter of body n. | versions >= 23 |  |
| 17 | `bodies[3]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 18 | `parameters[3]` | int | Parameter of body n. | versions >= 23 |  |
| 19 | `bodies[4]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 20 | `parameters[4]` | int | Parameter of body n. | versions >= 23 |  |
| 21 | `bodies[5]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 22 | `parameters[5]` | int | Parameter of body n. | versions >= 23 |  |
| 23 | `bodies[6]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 24 | `parameters[6]` | int | Parameter of body n. | versions >= 23 |  |
| 25 | `bodies[7]` | string | Body n of the planet (8 pairs of body and parameter, from version 23). (body: a body file name, a body number, or empty / NULL for none) | versions >= 23 |  |
| 26 | `parameters[7]` | int | Parameter of body n. | versions >= 23 |  |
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
