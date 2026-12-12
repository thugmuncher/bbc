# Design Decisions

Decisions made so far, in rough order.

| Area | Decision |
|---|---|
| Platform | First-person Roblox game that shouldn't look like Roblox; ~24 players |
| Inventory | Full Unturned grid ([[Grid Inventory]]) |
| Maps | [[Desert Map]] and a small [[Snowy Island]] |
| Logout | DayZ-style body that stays 30s ([[Death and Logout]]) |
| Survival | Health, bleeding, hunger, thirst, stamina, green Immunity bar; heat on the snow map |
| Healing | Forgiving, timed animations; rags slower than bandages ([[Healing]]) |
| Movement | Crouch C, prone Z, lean Q/E ([[Movement and Stances]]) |
| Death screen | Colorless and blurry |
| Guns | Unturned magazines, armor, hold-T attachment screen, see-through 3D [[Scopes]] |
| Camos | Per map ([[Camos and Skins]]) |
| Gear | 3D models made in Blender, DayZ look ([[Gear Models]]) |
| Characters | R15 but everyone is the blocky character |
| Animation | Brand-new procedural walk/run ([[Characters and Animation]]) |
| Zombies | Unturned AI; groups of 6–15 at locations; ~80 per server; only spawn when a player is near; respawn after cleared |
| Zombie types | Same health; type by location; matching loot ([[Zombie Variants]]) |
| Mega zombie | Rare tank that throws rocks; source of spec ops loot ([[Mega Zombie]]) |
| Nights | Dark; ~40 min day, 15 min night ([[Day and Night]]) |
| Weapon feel | Tarkov-like ([[Weapon Feel]]) |
| Hotbar | Primary any weapon, secondary small only, 3–9 any item ([[Hotbar]]) |
| Getting hit | Red effect + flinch by damage ([[Getting Hit]]) |

## Defaults picked (easy to change)
- Infection is curable with Antibiotics or a Vaccine.
- You get wet from swimming and rain; dry by fires, indoors, or slowly outside.
- Dropped items despawn after 15 minutes.
- Loot spawns refill 5–10 minutes after being emptied, never while a player is within 60 studs.
- The fire axe counts as a small weapon (fits [[Hotbar]] secondary).
