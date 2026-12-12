# Gear models: placement list

Built by `vests.py` and `backpacks.py` (shared code in `gearlib.py`). Files are in `out/`.

- Body: blocky R15, 1 unit = 1 stud. In the FBX the torso bottom is at Y=0, so the UpperTorso centre is (0, 1.2, 0).
- Axes below are Roblox part space: X = character's right, Y = up, -Z = front.
- `Offset` is the mesh bounding-box centre relative to the attach part's centre. `Size` is the bounding box.
- UVs on every mesh are box-projected at world scale, one repeat = 2.5 studs.
- Backpacks sit against a bare back (front face 0.56 studs behind the torso centre). `<Bag>_Straps` is separate so it can stay on the body when the bag is pushed out over a vest.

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
| SchoolBag | `SchoolBag_Skin` | Skin | UpperTorso | 192 | 0.0, -0.1, 0.849 | 1.35, 1.5, 0.578 |
| SchoolBag | `SchoolBag_Dark` | Dark | UpperTorso | 168 | 0.0, 0.282, 0.875 | 0.9, 0.965, 0.55 |
| SchoolBag | `SchoolBag_Straps` | Dark | UpperTorso | 276 | 0.0, 0.371, 0.039 | 1.72, 0.942, 1.151 |
| DuffleBag | `DuffleBag_Skin` | Skin | UpperTorso | 92 | 0.0, -0.48, 0.94 | 1.9, 0.734, 0.734 |
| DuffleBag | `DuffleBag_Dark` | Dark | UpperTorso | 178 | 0.0, -0.397, 0.94 | 1.5, 0.924, 0.757 |
| DuffleBag | `DuffleBag_Straps` | Dark | UpperTorso | 54 | -0.03, 0.087, -0.0 | 1.787, 1.521, 1.068 |
| HikingBag | `HikingBag_Skin` | Skin | UpperTorso | 294 | 0.0, 0.015, 0.929 | 1.78, 1.65, 0.738 |
| HikingBag | `HikingBag_Bedroll` | Bedroll | UpperTorso | 76 | 0.0, -1.01, 0.86 | 1.45, 0.375, 0.375 |
| HikingBag | `HikingBag_Dark` | Dark | UpperTorso | 284 | 0.0, -0.132, 0.917 | 0.91, 2.155, 0.554 |
| HikingBag | `HikingBag_Straps` | Dark | UpperTorso | 294 | 0.0, 0.371, 0.039 | 1.72, 0.942, 1.151 |
| AssaultBag | `AssaultBag_Skin` | Skin | UpperTorso | 190 | 0.0, -0.05, 0.852 | 1.3, 1.45, 0.583 |
| AssaultBag | `AssaultBag_Dark` | Dark | UpperTorso | 312 | 0.0, 0.135, 0.868 | 1.34, 1.33, 0.577 |
| AssaultBag | `AssaultBag_Straps` | Dark | UpperTorso | 294 | 0.0, 0.371, 0.039 | 1.72, 0.942, 1.151 |
| ALICEPack | `ALICEPack_Skin` | Skin | UpperTorso | 404 | 0.0, -0.133, 0.952 | 1.58, 1.345, 0.783 |
| ALICEPack | `ALICEPack_Dark` | Dark | UpperTorso | 306 | 0.0, 0.24, 1.032 | 1.05, 1.399, 0.643 |
| ALICEPack | `ALICEPack_Metal` | Metal | UpperTorso | 80 | 0.0, -0.17, 0.61 | 1.66, 1.58, 0.058 |
| ALICEPack | `ALICEPack_Bedroll` | Bedroll | UpperTorso | 76 | 0.0, 0.73, 0.92 | 1.5, 0.395, 0.395 |
| ALICEPack | `ALICEPack_Straps` | Dark | UpperTorso | 294 | 0.0, 0.371, 0.039 | 1.72, 0.942, 1.151 |
| Rucksack | `Rucksack_Skin` | Skin | UpperTorso | 294 | 0.0, -0.055, 0.997 | 1.98, 1.79, 0.873 |
| Rucksack | `Rucksack_Dark` | Dark | UpperTorso | 358 | 0.0, 0.087, 1.054 | 1.0, 1.715, 0.789 |
| Rucksack | `Rucksack_Straps` | Dark | UpperTorso | 294 | 0.0, 0.371, 0.039 | 1.8, 0.942, 1.151 |
