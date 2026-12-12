# Weapon models: object list

Built by `guns.py` and `attachments.py` (shared code in `weaponlib.py`). One FBX per model in `out/`, named after the item id.

- Scale: 1 stud = 0.28 m. Y up, muzzle along -Z, transforms applied.
- Guns: `Body` (origin at the grip) plus `Body_<Role>` meshes for other colour zones, the moving part (`Slide`, `Bolt`, `Pump`) and `Mag`.
- `Position` is the object's origin relative to the model's first object (the `Body` for guns), in studs, Roblox axes (X right, Y up, -Z forward).
- Mount points are empties ending `_Att`.
- Optics and tactical units sit on top of their origin (the rail surface); grips hang below theirs; muzzle devices start at their origin on the bore axis.
- `NightVision`: the `NightVision` mesh fixes to the Spec Ops helmet's front plate; `Goggles` has its origin at the hinge (`Hinge_Att`) and is modelled flipped down.
- Roles used: Metal, Dark, Wood, Rubber, Glass, Lens, Brass, Skin, Paint (the axe head).


## Gun

| Model | Object | Role | Tris | Position (X, Y, Z) |
|---|---|---|---|---|
| Pistol | `Body` | Dark | 314 | 0.0, 0.0, -0.0 |
| Pistol | `Body_Metal` | Metal | 188 | 0.0, 0.0, -0.0 |
| Pistol | `Slide` | Metal | 344 | 0.0, 0.257, 0.043 |
| Pistol | `Mag` | Metal | 72 | 0.0, 0.157, -0.05 |
| Pistol | `Muzzle_Att` | Attachment |  | 0.0, 0.257, -0.636 |
| Pistol | `Optic_Att` | Attachment |  | 0.0, 0.332, -0.079 |
| Pistol | `Mag_Att` | Attachment |  | 0.0, 0.157, -0.05 |
| Pistol | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |
| Pistol | `Tactical_Att` | Attachment |  | 0.0, 0.159, -0.475 |
| Shotgun | `Body` | Metal | 836 | 0.0, 0.0, -0.0 |
| Shotgun | `Body_Dark` | Dark | 150 | 0.0, 0.0, -0.0 |
| Shotgun | `Body_Rubber` | Rubber | 36 | 0.0, 0.0, -0.0 |
| Shotgun | `Pump` | Dark | 892 | 0.0, 0.132, -1.632 |
| Shotgun | `Muzzle_Att` | Attachment |  | 0.0, 0.229, -2.614 |
| Shotgun | `Optic_Att` | Attachment |  | 0.0, 0.312, -0.543 |
| Shotgun | `Grip_Att` | Attachment |  | 0.0, 0.037, -1.632 |
| Shotgun | `Mag_Att` | Attachment |  | 0.0, 0.082, -0.525 |
| Shotgun | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |
| Shotgun | `Tactical_Att` | Attachment |  | 0.054, 0.132, -2.293 |
| AKRifle | `Body` | Metal | 3704 | 0.0, 0.0, -0.0 |
| AKRifle | `Body_Wood` | Wood | 564 | 0.0, 0.0, -0.0 |
| AKRifle | `Body_Dark` | Dark | 384 | 0.0, 0.0, -0.0 |
| AKRifle | `Bolt` | Metal | 132 | 0.0, 0.321, -0.429 |
| AKRifle | `Mag` | Metal | 1072 | 0.0, 0.186, -0.421 |
| AKRifle | `Muzzle_Att` | Attachment |  | 0.0, 0.321, -2.157 |
| AKRifle | `Optic_Att` | Attachment |  | 0.0, 0.468, -0.186 |
| AKRifle | `Grip_Att` | Attachment |  | 0.0, 0.185, -1.007 |
| AKRifle | `Mag_Att` | Attachment |  | 0.0, 0.186, -0.421 |
| AKRifle | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |
| AKRifle | `Tactical_Att` | Attachment |  | 0.087, 0.279, -1.15 |
| MarksmanRifle | `Body` | Metal | 1402 | 0.0, 0.0, -0.0 |
| MarksmanRifle | `Body_Dark` | Dark | 454 | 0.0, 0.0, -0.0 |
| MarksmanRifle | `Body_Rubber` | Rubber | 36 | 0.0, 0.0, -0.0 |
| MarksmanRifle | `Bolt` | Metal | 24 | 0.0, 0.329, -0.371 |
| MarksmanRifle | `Mag` | Metal | 96 | 0.0, 0.143, -0.561 |
| MarksmanRifle | `Muzzle_Att` | Attachment |  | 0.0, 0.329, -2.657 |
| MarksmanRifle | `Optic_Att` | Attachment |  | 0.0, 0.445, -0.336 |
| MarksmanRifle | `Grip_Att` | Attachment |  | 0.0, 0.216, -1.568 |
| MarksmanRifle | `Mag_Att` | Attachment |  | 0.0, 0.143, -0.561 |
| MarksmanRifle | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |
| MarksmanRifle | `Tactical_Att` | Attachment |  | 0.098, 0.329, -1.639 |
| BoltRifle | `Body` | Metal | 768 | 0.0, 0.0, -0.0 |
| BoltRifle | `Body_Dark` | Dark | 352 | 0.0, 0.0, -0.0 |
| BoltRifle | `Body_Rubber` | Rubber | 36 | 0.0, 0.0, -0.0 |
| BoltRifle | `Bolt` | Metal | 180 | 0.0, 0.343, 0.114 |
| BoltRifle | `Mag` | Metal | 72 | 0.0, 0.179, -0.586 |
| BoltRifle | `Muzzle_Att` | Attachment |  | 0.0, 0.343, -3.0 |
| BoltRifle | `Optic_Att` | Attachment |  | 0.0, 0.423, -0.279 |
| BoltRifle | `Mag_Att` | Attachment |  | 0.0, 0.179, -0.586 |
| BoltRifle | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |

## Magazine

| Model | Object | Role | Tris | Position (X, Y, Z) |
|---|---|---|---|---|
| PistolMag | `PistolMag` | Metal | 132 | 0.0, 0.0, -0.0 |
| PistolMag | `PistolMag_Round` | Brass | 60 | 0.0, 0.0, -0.0 |
| AKMag | `AKMag` | Metal | 1180 | 0.0, 0.0, -0.0 |
| AKMag | `AKMag_Round` | Brass | 60 | 0.0, 0.0, -0.0 |
| DMRMag | `DMRMag` | Metal | 96 | 0.0, 0.0, -0.0 |
| DMRMag | `DMRMag_Round` | Brass | 60 | 0.0, 0.0, -0.0 |
| SniperMag | `SniperMag` | Metal | 72 | 0.0, 0.0, -0.0 |
| SniperMag | `SniperMag_Round` | Brass | 60 | 0.0, 0.0, -0.0 |

## Attachment

| Model | Object | Role | Tris | Position (X, Y, Z) |
|---|---|---|---|---|
| CombatOptic | `CombatOptic` | Dark | 372 | 0.0, 0.0, -0.0 |
| CombatOptic | `CombatOptic_Glass` | Glass | 72 | 0.0, 0.0, -0.0 |
| Holographic | `Holographic` | Dark | 404 | 0.0, 0.0, -0.0 |
| Holographic | `Holographic_Glass` | Glass | 12 | 0.0, 0.0, -0.0 |
| ACOG | `ACOG` | Dark | 496 | 0.0, 0.0, -0.0 |
| ACOG | `ACOG_Glass` | Glass | 72 | 0.0, 0.0, -0.0 |
| ACOGHybrid | `ACOGHybrid` | Dark | 716 | 0.0, 0.0, -0.0 |
| ACOGHybrid | `ACOGHybrid_Glass` | Glass | 84 | 0.0, 0.0, -0.0 |
| PSO1 | `PSO1` | Dark | 476 | 0.0, 0.0, -0.0 |
| PSO1 | `PSO1_Rubber` | Rubber | 92 | 0.0, 0.0, -0.0 |
| PSO1 | `PSO1_Glass` | Glass | 72 | 0.0, 0.0, -0.0 |
| BlueSteel | `BlueSteel` | Dark | 1080 | 0.0, 0.0, -0.0 |
| BlueSteel | `BlueSteel_Glass` | Glass | 72 | 0.0, 0.0, -0.0 |
| VerticalGrip | `VerticalGrip` | Dark | 536 | 0.0, 0.0, -0.0 |
| HorizontalGrip | `HorizontalGrip` | Dark | 212 | 0.0, 0.0, -0.0 |
| MobilityGrip | `MobilityGrip` | Dark | 174 | 0.0, 0.0, -0.0 |
| Suppressor | `Suppressor` | Dark | 440 | 0.0, 0.0, -0.0 |
| Suppressor | `Suppressor_Bore` | Rubber | 28 | 0.0, 0.0, -0.0 |
| SpecializedSuppressor | `SpecializedSuppressor` | Dark | 828 | 0.0, 0.0, -0.0 |
| SpecializedSuppressor | `SpecializedSuppressor_Bore` | Rubber | 148 | 0.0, 0.0, -0.0 |
| Laser | `Laser` | Dark | 308 | 0.0, 0.0, -0.0 |
| Laser | `Laser_Rubber` | Rubber | 36 | 0.0, 0.0, -0.0 |
| Laser | `Laser_Lens` | Lens | 36 | 0.0, 0.0, -0.0 |
| TacticalLight | `TacticalLight` | Dark | 632 | 0.0, 0.0, -0.0 |
| TacticalLight | `TacticalLight_Rubber` | Rubber | 44 | 0.0, 0.0, -0.0 |
| TacticalLight | `TacticalLight_Glass` | Glass | 36 | 0.0, 0.0, -0.0 |
| LaserLight | `LaserLight` | Dark | 400 | 0.0, 0.0, -0.0 |
| LaserLight | `LaserLight_Rubber` | Rubber | 72 | 0.0, 0.0, -0.0 |
| LaserLight | `LaserLight_Glass` | Glass | 36 | 0.0, 0.0, -0.0 |
| LaserLight | `LaserLight_Lens` | Lens | 36 | 0.0, 0.0, -0.0 |

## Melee

| Model | Object | Role | Tris | Position (X, Y, Z) |
|---|---|---|---|---|
| Knife | `Body` | Metal | 236 | 0.0, 0.0, -0.0 |
| Knife | `Body_Dark` | Dark | 196 | 0.0, 0.0, -0.0 |
| Knife | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |
| Axe | `Body` | Wood | 76 | 0.0, 0.0, -0.0 |
| Axe | `Body_Rubber` | Rubber | 84 | 0.0, 0.0, -0.0 |
| Axe | `Body_Metal` | Paint | 114 | 0.0, 0.0, -0.0 |
| Axe | `Body_Edge` | Metal | 56 | 0.0, 0.0, -0.0 |
| Axe | `Handle_Att` | Attachment |  | 0.0, 0.0, -0.0 |

## Other

| Model | Object | Role | Tris | Position (X, Y, Z) |
|---|---|---|---|---|
| FragGrenade | `FragGrenade` | Skin | 404 | 0.0, 0.0, -0.0 |
| FragGrenade | `FragGrenade_Metal` | Metal | 270 | 0.0, 0.0, -0.0 |
| Flashlight | `Flashlight` | Dark | 508 | 0.0, 0.0, -0.0 |
| Flashlight | `Flashlight_Rubber` | Rubber | 88 | 0.0, 0.0, -0.0 |
| Flashlight | `Flashlight_Metal` | Metal | 56 | 0.0, 0.0, -0.0 |
| Flashlight | `Flashlight_Glass` | Glass | 36 | 0.0, 0.0, -0.0 |
| NightVision | `NightVision` | Dark | 142 | 0.0, 0.0, -0.0 |
| NightVision | `Goggles` | Dark | 640 | 0.0, -0.036, -0.093 |
| NightVision | `Goggles_Rubber` | Rubber | 136 | 0.0, -0.036, -0.093 |
| NightVision | `Goggles_Lens` | Lens | 72 | 0.0, -0.036, -0.093 |
| NightVision | `Hinge_Att` | Attachment |  | 0.0, -0.036, -0.093 |
| Binoculars | `Binoculars` | Dark | 548 | 0.0, 0.0, -0.0 |
| Binoculars | `Binoculars_Rubber` | Rubber | 368 | 0.0, 0.0, -0.0 |
| Binoculars | `Binoculars_Glass` | Glass | 144 | 0.0, 0.0, -0.0 |
