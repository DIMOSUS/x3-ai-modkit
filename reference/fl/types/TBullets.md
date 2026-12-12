# TBullets (FL)

Generated from the x3rw loader by `modkit_export.py` (x3_src 1912b4c4b, edition FL). Do not edit by hand.

Object class 0 `Bullet` (`SSTYPE_BULLET`). File `addon2/types/TBullets.txt` or `.pck`.

Projectile and beam types fired by lasers (TLaser bulletType) and by some effects.

Stock file: version 55, 45 rows. Columns below are those of version 55.

Index = position of the value in the record (0-based, each value ends with `;`). Negative index = counted from the end of the record (after a repeated block). `read in` = the file versions in which the loader reads the column.

- Files older than version 51 have no charge/slow/drain/damage-over-time/fragment columns: the loader derives them from typeFlags. Older than 53: chargeScale and beamGrowthTime are 4. Older than 55: shipShieldDamage/shipHullDamage copy shieldDamage/hullDamage.

| Index | Column | Type | Meaning | Read in | Scripts read it with |
|---|---|---|---|---|---|
| 0 | `bodyId` | string | The type's model body. Also identifies the type: a body is mapped back to its type by this column (or bodyId2). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetTypeBody` |
| 1 | `bodyId2` | string | A second body that also identifies the type (used when > 0). (body: a body file name, a body number, or empty / NULL for none) | all versions | `SA_GetCompBody`, `SA_GetTypeCompBody` |
| 2 | `yawRateCap` | fixed (decimal; x65536) | Yaw rate cap. | all versions |  |
| 3 | `pitchRateCap` | fixed (decimal; x65536) | Pitch rate cap. | all versions |  |
| 4 | `rollRateCap` | fixed (decimal; x65536) | Roll rate cap. | all versions |  |
| 5 | `subtypeId` | int | Subtype group of the row (a plain number for classes without a name table). | all versions |  |
| 6 | `nameTextId` | int | Text id of the type name on page 17. (refers to: text page 17) | all versions | `SA_GetTypeTextID` |
| 7 | `shieldDamage` | int | Shield damage of a hit (the engine applies shieldDamage/hullDamage on collision). | all versions | `SA_GetBulletTypeSectorShieldDamage` |
| 8 | `energyUse` | int | Laser energy used per shot. | all versions | `SA_GetBulletTypeEnergyConsumption` |
| 9 | `impactSoundId` | int | Impact sound. (refers to: Sounds id) | all versions |  |
| 10 | `lifetimeMs` | int | Lifetime in milliseconds (range = speed x lifetime). | all versions |  |
| 11 | `speed` | int | Projectile speed. | all versions |  |
| 12 | `typeFlags` | int | Flags: 0x2 beam, 0x4 lightning, 0x8 expanding, 0x20 bypasses shields, 0x40 uses ammunition, 0x80 heals hull, 0x200 slows the target, 0x400 drains laser energy, 0x800 damage over time, 0x1000 fragments, 0x2000 charged shot. | all versions | `SA_GetBulletTypeFlyFX` |
| 13 | `lightColor[0]` | int | Light colour (R, G, B). | all versions |  |
| 14 | `lightColor[1]` | int | Light colour (R, G, B). | all versions |  |
| 15 | `lightColor[2]` | int | Light colour (R, G, B). | all versions |  |
| 16 | `halfX` | fixed (decimal; x65536) | Half extent of the bullet model (multiple of the node size). | all versions |  |
| 17 | `halfY` | fixed (decimal; x65536) | Half extent of the bullet model. | all versions |  |
| 18 | `halfZ` | fixed (decimal; x65536) | Half extent of the bullet model. | all versions |  |
| 19 | `engineEffect` | int | Engine effect. (refers to: effects row) | all versions |  |
| 20 | `impactEffect` | int | Impact effect. (refers to: effects row) | all versions |  |
| 21 | `launchEffect` | int | Muzzle effect. (refers to: effects row) | all versions |  |
| 22 | `hullDamage` | int | Hull damage of a hit. | all versions | `SA_GetBulletTypeSectorHullDamage` |
| 23 | `trail` | int | Particle trail of the moving object. (refers to: Particles3 type) | all versions |  |
| 24 | `bodyDefault` | int | Default body flags of new objects. | all versions |  |
| 25 | `detailLevel` | int | Level-of-detail setting of new objects. | all versions |  |
| 26 | `soundVolume` | int | Sound volume. | all versions |  |
| 27 | `chargeTime` | int | Charge time of a charged or held beam. | versions >= 51 |  |
| 28 | `slowPercent` | int | Target slowdown percent (flag 0x200). | versions >= 51 |  |
| 29 | `slowTime` | int | Slowdown time. | versions >= 51 |  |
| 30 | `energyDrain` | int | Laser energy drained from the target (flag 0x400). | versions >= 51 |  |
| 31 | `dotDamage` | int | Damage over time (flag 0x800). | versions >= 51 |  |
| 32 | `dotTime` | int | Damage-over-time duration. | versions >= 51 |  |
| 33 | `fragmentType` | int | Bullet type of the fragments (flag 0x1000), a TBullets row index. (refers to: TBullets row) | versions >= 51 |  |
| 34 | `fragmentCount` | int | Number of fragments. | versions >= 51 |  |
| 35 | `chargeScale` | int | Size growth of a charged shot. | versions >= 53 |  |
| 36 | `beamGrowthTime` | int | Beam growth time. | versions >= 53 |  |
| 37 | `shipShieldDamage` | int | Second shield damage value read by the scripts (SA_GetLaserTypeShieldDamage). | versions >= 55 | `SA_GetBulletTypeShieldDamage`, `SA_GetLaserTypeShieldDamage` |
| 38 | `shipHullDamage` | int | Second hull damage value read by the scripts (SA_GetLaserTypeHullDamage). | versions >= 55 | `SA_GetBulletTypeHullDamage`, `SA_GetLaserTypeHullDamage` |
| 39 | `ammunitionWareIndex` | int | Ammunition ware: a TWareT row index, used when typeFlags has 0x40. (refers to: TWareT row) | all versions |  |
| 40 | `relativeValue` | int | Base value (price basis) read by the trade scripts. | all versions | `SA_GetTypeRelValue` |
| 41 | `primaryPriceFactor` | int | Price spread read by the trade scripts (SA_GetTypePriMaxP). | all versions | `SA_GetTypePriMaxP` |
| 42 | `secondaryPriceFactor` | int | Second price spread read by the trade scripts (SA_GetTypeSecMaxP). | all versions | `SA_GetTypeSecMaxP` |
| 43 | `transportClass` | int | Cargo size class. A ship carries or mounts the ware only when this is not above the ship's maxCargoSize. | all versions | `SA_GetTypeTK` |
| 44 | `playerRelativeValue` | int | Base value for the player (SA_GetTypePlayerRelValue). | all versions | `SA_GetTypePlayerRelValue` |
| 45 | `minimumNotoriety` | int | Minimum notoriety to buy (SA_GetTypeMinNotoriety). -1000000 when the file is older than version 25. | versions >= 25 | `SA_GetTypeMinNotoriety` |
| 46 | `videoId` | int | Video id (Videos table). 0 when the file is older than version 33. | versions >= 33 | `SA_GetTypeVideoID` |
| 47 | `skinId` | int | Skin (paint) id given to new objects of the type. 0 when the file is older than version 47. | versions >= 47 | `SA_GetTypeSkin` |
| 48 | `idString` | string | Id string (SS_*): the name scripts, WareLists and the galaxy map use to find the type. Keep it unique. | all versions | `SA_GetTypeSubTypeName` |
