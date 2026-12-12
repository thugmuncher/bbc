# Gear models: placement list

Built by `hats.py` (helmets in `helmets_hq.py`), `vests.py` and `backpacks.py` (shared code in `gearlib.py`). Files are in `out/`.

- Body: blocky R15, 1 unit = 1 stud. In the FBX the torso bottom is at Y=0: UpperTorso centre (0, 1.2, 0), Head centre (0, 2.6, 0).
- Axes below are Roblox part space: X = character's right, Y = up, -Z = front.
- `Offset` is the mesh bounding-box centre relative to the attach part's centre. `Size` is the bounding box.
- UVs on every mesh are box-projected at world scale, one repeat = 2.5 studs.
- Backpacks sit against a bare back (front face 0.56 studs behind the torso centre). `<Bag>_Straps` (shoulder straps, chest strap, hip belt) is separate so it can stay on the body when the bag is pushed out over a vest.
- Night vision: `NVG_Down_*` is over the eyes, `NVG_Up_*` is flipped up.

## Hats

| Item | Mesh | Role | Attach | Tris | Offset (X, Y, Z) | Size (X, Y, Z) |
|---|---|---|---|---|---|---|
| Shemagh | `Shemagh_Skin` | Skin | Head | 815 | 0.0, 0.035, -0.0 | 1.52, 1.27, 1.52 |
| Beanie | `Beanie_Skin` | Skin | Head | 360 | 0.0, 0.32, -0.0 | 1.344, 0.72, 1.344 |
| RiotHelmet | `RiotHelmet_Skin` | Skin | Head | 912 | 0.0, 0.33, -0.0 | 1.42, 0.94, 1.534 |
| RiotHelmet | `RiotHelmet_Dark` | Dark | Head | 1022 | 0.0, -0.043, -0.041 | 1.621, 0.925, 1.679 |
| RiotHelmet | `RiotHelmet_Glass` | Glass | Head | 134 | 0.0, -0.11, -0.531 | 1.52, 0.74, 0.639 |
| RiotHelmet | `RiotHelmet_Detail` | Dark | Head | 487 | 0.0, 0.035, 0.088 | 1.611, 1.11, 1.654 |
| RiotHelmet | `RiotHelmet_ChinStrap` | Dark | Head | 320 | 0.0, -0.245, -0.164 | 1.248, 0.661, 0.996 |
| TacticalHelmet | `TacticalHelmet_Skin` | Skin | Head | 912 | 0.0, 0.355, -0.0 | 1.4, 0.91, 1.526 |
| TacticalHelmet | `TacticalHelmet_Dark` | Dark | Head | 586 | 0.0, 0.341, -0.0 | 1.46, 0.909, 1.591 |
| TacticalHelmet | `TacticalHelmet_Detail` | Dark | Head | 652 | 0.0, 0.395, 0.029 | 1.509, 0.67, 1.487 |
| TacticalHelmet | `TacticalHelmet_Goggles` | Dark | Head | 362 | 0.0, 0.385, -0.039 | 1.422, 0.23, 1.663 |
| TacticalHelmet | `TacticalHelmet_Glass` | Glass | Head | 32 | 0.0, 0.385, -0.75 | 1.023, 0.15, 0.232 |
| TacticalHelmet | `TacticalHelmet_ChinStrap` | Dark | Head | 458 | 0.0, -0.193, -0.006 | 1.248, 0.765, 1.312 |
| MilitaryHelmet | `MilitaryHelmet_Skin` | Skin | Head | 1002 | 0.02, 0.315, 0.024 | 1.541, 0.97, 1.586 |
| MilitaryHelmet | `MilitaryHelmet_Dark` | Dark | Head | 980 | 0.004, 0.118, 0.024 | 1.568, 0.604, 1.653 |
| MilitaryHelmet | `MilitaryHelmet_Detail` | Dark | Head | 286 | 0.0, 0.18, 0.025 | 1.532, 0.64, 1.621 |
| MilitaryHelmet | `MilitaryHelmet_ChinStrap` | Dark | Head | 458 | 0.0, -0.272, -0.006 | 1.248, 0.606, 1.312 |
| AssaultHelmet | `AssaultHelmet_Skin` | Skin | Head | 1124 | 0.0, 0.325, -0.0 | 1.56, 0.99, 1.519 |
| AssaultHelmet | `AssaultHelmet_Dark` | Dark | Head | 1420 | 0.0, 0.027, -0.026 | 1.59, 0.786, 1.636 |
| AssaultHelmet | `AssaultHelmet_Visor` | Skin | Head | 184 | 0.0, -0.05, -0.577 | 1.416, 0.7, 0.505 |
| AssaultHelmet | `AssaultHelmet_Glass` | Glass | Head | 24 | 0.0, 0.06, -0.643 | 1.225, 0.15, 0.334 |
| AssaultHelmet | `AssaultHelmet_Detail` | Dark | Head | 390 | 0.01, 0.095, 0.03 | 1.546, 1.13, 1.601 |
| AssaultHelmet | `AssaultHelmet_ChinStrap` | Dark | Head | 320 | 0.0, -0.268, -0.164 | 1.248, 0.615, 0.995 |
| SpecOpsHelmet | `SpecOpsHelmet_Skin` | Skin | Head | 1072 | 0.0, 0.36, 0.053 | 1.399, 0.92, 1.645 |
| SpecOpsHelmet | `SpecOpsHelmet_Dark` | Dark | Head | 1266 | 0.057, 0.363, 0.027 | 1.572, 0.954, 1.715 |
| SpecOpsHelmet | `SpecOpsHelmet_Detail` | Dark | Head | 692 | 0.0, 0.48, 0.013 | 1.504, 0.44, 1.533 |
| SpecOpsHelmet | `SpecOpsHelmet_Headset` | Dark | Head | 1372 | 0.0, 0.062, -0.055 | 1.632, 0.794, 1.528 |
| SpecOpsHelmet | `SpecOpsHelmet_ChinStrap` | Dark | Head | 446 | 0.0, -0.147, -0.006 | 1.248, 0.856, 1.312 |
| NVG_Down | `NVG_Down_Dark` | Dark | Head | 578 | 0.0, 0.303, -0.152 | 1.252, 0.661, 1.707 |
| NVG_Down | `NVG_Down_Lens` | Lens | Head | 56 | 0.0, 0.06, -1.008 | 0.382, 0.132, 0.012 |
| NVG_Up | `NVG_Up_Dark` | Dark | Head | 578 | 0.0, 0.394, -0.102 | 1.252, 0.478, 1.607 |
| NVG_Up | `NVG_Up_Lens` | Lens | Head | 56 | 0.0, 0.597, -0.825 | 0.382, 0.046, 0.131 |

## Vests

| Item | Mesh | Role | Attach | Tris | Offset (X, Y, Z) | Size (X, Y, Z) |
|---|---|---|---|---|---|---|
| TacticalVest | `TacticalVest_Skin` | Skin | UpperTorso | 1342 | 0.0, -0.022, 0.002 | 2.092, 1.817, 1.776 |
| TacticalVest | `TacticalVest_Dark` | Dark | UpperTorso | 530 | 0.0, -0.095, 0.002 | 2.118, 1.27, 1.772 |
| MilitaryVest | `MilitaryVest_Skin` | Skin | UpperTorso | 1336 | 0.0, -0.054, 0.01 | 2.102, 1.912, 1.808 |
| MilitaryVest | `MilitaryVest_Dark` | Dark | UpperTorso | 664 | 0.0, -0.105, 0.01 | 2.128, 1.29, 1.804 |
| AssaultVest | `AssaultVest_Skin` | Skin | UpperTorso | 1050 | 0.0, -0.024, -0.011 | 2.07, 1.752, 1.474 |
| AssaultVest | `AssaultVest_Dark` | Dark | UpperTorso | 434 | 0.0, -0.21, -0.011 | 1.8, 1.38, 1.47 |
| StabVest | `StabVest_Skin` | Skin | UpperTorso | 312 | 0.0, -0.1, -0.0 | 1.84, 1.52, 1.184 |
| StabVest | `StabVest_Dark` | Dark | UpperTorso | 942 | 0.0, 0.081, -0.021 | 2.068, 1.522, 1.278 |
| CivilianVest | `CivilianVest_Skin` | Skin | UpperTorso | 896 | 0.0, -0.028, -0.005 | 2.06, 1.744, 1.236 |
| CivilianVest | `CivilianVest_Dark` | Dark | UpperTorso | 190 | 0.0, -0.408, -0.561 | 1.18, 0.985, 0.121 |
| SpecOpsVest | `SpecOpsVest_Skin` | Skin | UpperTorso | 1044 | 0.0, -0.017, -0.005 | 1.91, 1.747, 1.538 |
| SpecOpsVest | `SpecOpsVest_Dark` | Dark | UpperTorso | 1352 | 0.0, 0.215, -0.003 | 2.072, 1.91, 1.502 |

## Backpacks

| Item | Mesh | Role | Attach | Tris | Offset (X, Y, Z) | Size (X, Y, Z) |
|---|---|---|---|---|---|---|
| SchoolBag | `SchoolBag_Skin` | Skin | UpperTorso | 280 | 0.0, -0.08, 0.855 | 1.3, 1.44, 0.59 |
| SchoolBag | `SchoolBag_Dark` | Dark | UpperTorso | 358 | 0.0, 0.017, 0.887 | 1.36, 1.495, 0.574 |
| SchoolBag | `SchoolBag_Straps` | Dark | UpperTorso | 352 | 0.0, 0.371, 0.03 | 1.76, 0.942, 1.169 |
| DuffleBag | `DuffleBag_Skin` | Skin | UpperTorso | 198 | 0.0, -0.48, 0.992 | 1.9, 0.773, 0.836 |
| DuffleBag | `DuffleBag_Dark` | Dark | UpperTorso | 292 | 0.0, -0.391, 0.993 | 1.96, 0.973, 0.862 |
| DuffleBag | `DuffleBag_Straps` | Dark | UpperTorso | 120 | -0.03, 0.087, -0.011 | 1.787, 1.521, 1.09 |
| HikingBag | `HikingBag_Skin` | Skin | UpperTorso | 578 | 0.0, 0.02, 0.925 | 1.72, 1.62, 0.73 |
| HikingBag | `HikingBag_Dark` | Dark | UpperTorso | 512 | 0.0, -0.127, 0.972 | 1.516, 2.145, 0.664 |
| HikingBag | `HikingBag_Bedroll` | Bedroll | UpperTorso | 76 | 0.0, -1.0, 0.86 | 1.45, 0.375, 0.375 |
| HikingBag | `HikingBag_Straps` | Dark | UpperTorso | 662 | 0.0, 0.013, 0.026 | 2.068, 1.657, 1.177 |
| AssaultBag | `AssaultBag_Skin` | Skin | UpperTorso | 342 | 0.0, -0.05, 0.855 | 1.26, 1.46, 0.59 |
| AssaultBag | `AssaultBag_Dark` | Dark | UpperTorso | 586 | 0.0, 0.127, 0.877 | 1.336, 1.355, 0.574 |
| AssaultBag | `AssaultBag_Straps` | Dark | UpperTorso | 408 | 0.0, 0.371, 0.03 | 1.76, 0.942, 1.169 |
| ALICEPack | `ALICEPack_Skin` | Skin | UpperTorso | 668 | 0.0, -0.135, 0.947 | 1.56, 1.33, 0.775 |
| ALICEPack | `ALICEPack_Dark` | Dark | UpperTorso | 388 | 0.0, -0.02, 0.955 | 1.2, 1.959, 0.79 |
| ALICEPack | `ALICEPack_Metal` | Metal | UpperTorso | 80 | 0.0, -0.17, 0.61 | 1.66, 1.58, 0.058 |
| ALICEPack | `ALICEPack_Bedroll` | Bedroll | UpperTorso | 76 | 0.0, 0.75, 0.94 | 1.5, 0.395, 0.395 |
| ALICEPack | `ALICEPack_Straps` | Dark | UpperTorso | 662 | 0.0, 0.013, 0.026 | 2.068, 1.657, 1.177 |
| Rucksack | `Rucksack_Skin` | Skin | UpperTorso | 578 | 0.0, -0.07, 0.995 | 1.96, 1.76, 0.87 |
| Rucksack | `Rucksack_Dark` | Dark | UpperTorso | 548 | 0.0, 0.077, 1.076 | 1.636, 1.715, 0.792 |
| Rucksack | `Rucksack_Bedroll` | Bedroll | UpperTorso | 60 | 0.0, 0.32, 1.31 | 1.1, 0.22, 0.22 |
| Rucksack | `Rucksack_Straps` | Dark | UpperTorso | 662 | 0.0, 0.013, 0.026 | 2.068, 1.657, 1.177 |
