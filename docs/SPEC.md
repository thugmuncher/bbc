# Game spec: Uninfected (PvP survival, formerly "Dust & Frost")

## Summary
A first-person PvP survival game on Roblox. You spawn with almost nothing, loot towns
and military sites, manage an Unturned-style grid inventory, and survive other players,
zombies, hunger, sickness and the cold. When you die you drop everything.

## Decided
| Area | Decision |
|---|---|
| Platform | Roblox, styled to look like its own game (custom lighting, Blender-built maps/props, custom UI). Default Roblox characters are fine. |
| Camera | First person only |
| Inventory | Full Unturned grid: items have W×H sizes and rotate; Shirt, Pants, Vest and Backpack each add their own grid; Pockets (5×3) always exist |
| Loot | Tiered world spawns, zombies, airdrops/events, dead players |
| Maps | Two separate maps/servers: **Desert** (Afghanistan-style: mountains, mud-brick villages, outposts) and a small **Snowy Island**. Your gear carries between them. |
| Players | ~24 per server |
| Logging out | Gear saves (DayZ-like). Your character stands in the world for 30s after you leave and can be killed and looted. |
| Survival stats | Health, Bleeding, Broken leg, Hunger, Thirst, Stamina, **Immunity** (green bar) |
| Immunity | Drops from infected hits and toxic zones → at 0 you get debuffs (Sick: blur, coughing others can hear) → then **Infected** (health drain) until cured |
| Snowy Island | Heat system: warm clothes + fires keep you warm, getting wet makes you lose heat much faster |
| First version | Small core loop first, then guns |
| Feel | **Closer to Unturned: fast and forgiving** (slow hunger, gentle bleeding, quick natural regen) |
| Healing | Takes time, with an animation. **Rag** = slow (4s wrap, +15 HP over 10s). **Bandage** = fast (2s wrap, +25 HP over 5s). Medkit = 5s, +60 HP over 6s. You can walk but not sprint while using items. |
| Animations | Every item use is animated: first-person arms for you, and arm poses plus the item in hand for other players. Real Animation Editor animations can replace them via `Config.UseAnimations`. |

| Stances | Crouch (C), prone (Z), lean (hold Q/E), with crouch-walk, crawl and lean animations seen by everyone |
| Death | All HUD disappears; the screen fades to colorless and blurry |
| Ammo | Unturned magazines: load loose rounds into mags; reload swaps in your fullest mag. Shotgun loads shells one by one |
| Armor | Helmets cut headshot damage, plate carrier cuts body damage; armor wears down |
| Hotbar | Unturned-style: 1 Primary (any weapon), 2 Secondary (small weapons only: pistols, compact SMGs, melee), 3–9 any item you carry (hover + number to bind) |
| Getting hit | Red flash and a camera flinch scaled by the damage, kicked away from the attacker |
| Attachments | Hold T with a gun out: gun comes up close, click a slot, pick a part |
| Scopes | Real 3D scopes you look through (lens, reticle inside, eyepiece ring), not an image overlay. Combat Optic (red dot), Holographic, ACOG 4x, ACOG Hybrid (4x + red dot on top, V to switch), PSO-1 4x, Blue Steel 4–8x (scroll) |
| Grips | Vertical (less climb), Horizontal (less side kick, tighter hipfire), Mobility (faster reload, draw, aiming) |
| Muzzles | Suppressor (decent), Specialized Suppressor (rare, bigger, better) |
| Guns | Service Pistol, Pump Shotgun, AK Rifle, Marksman Rifle (DMR), Bolt-Action Rifle; Knife and Fire Axe |
| Weapon feel | Tarkov-like: footstep-synced bob, mouse-inertia sway, strafe tilt, landing dip, breathing sway while aiming (hold Shift to steady), real projected lasers and weapon lights |
| Characters | Blocky R15 for everyone (avatar skin colour, face and hair kept). Procedural realistic walk/run gait |
| Gear | DayZ-style 3D gear built in Blender: helmets (riot, tactical, military, assault visor, spec ops + flip-down NVG), vests (tactical, assault, stab, civilian, military, spec ops), backpacks (school, duffle, hiking, assault, ALICE, rucksack), layered clothing |
| Camos | Desert map: desert camo, tan. Snow map: snow camo, snow woodland. Both: black. Patrol gear: oak green/brown, Flora, Berezka, TTsKO, Partizan |
| Day/night | 40 min day, 15 min night; nights are really dark (flashlights, NVG) |
| Zombies | Groups of 6–15 at locations, only while a player is near; ~80 per server; respawn after a group is cleared. Variants by location (civilian, cop, military, militia), same health, matching loot. Unturned-style: sight + hearing, crouch/prone/night/stealth help, lights at night give you away |
| Mega zombies | Rare, huge, tank-like: ground slam up close, throws rocks at range. With airdrops and toxic zones, the only source of spec ops loot (ALICE packs, rucksacks, spec ops gear, rare attachments, explosives) |

## Defaults I picked (easy to change)
- Infection is curable with Antibiotics or a Vaccine. Dying of it drops your loot like any other death.
- You get wet from swimming and from rain, and dry off by fires, indoors, or slowly outdoors.
- Fresh spawn: T-shirt, jeans, 2 rags, 1 bottle of water.
- Death drops every item around your body. Dropped items despawn after 15 minutes.
- Loot spawns refill 5–10 minutes after being emptied, but never while a player is within 60 studs.
- All numbers live in `src/shared/Config.luau`.

## Build plan
1. **Core mechanics** ✅ + healing animations ✅: grid inventory, looting, survival stats, death drops, saving, logout body, lighting, test map
2. **Stances, lean, death screen** ✅
3. **Guns & melee** ✅: 5 guns + 2 melee, magazines, armor, attachment screen, 3D scopes, grips, suppressors, recoil, bullet drop, hitmarkers
   - Still needed: gunshot sounds (asset ids), real Blender gun models, Animation Editor animations to replace the built-in ones
4. **Gear, camos, weapon feel, day/night, zombies** ✅: Blender gear, camo textures, lasers/lights, NVG, zombies + mega zombie, grenades
   - Still needed: import the FBX and upload camo PNGs (see README), zombie sounds, playtesting and tuning
5. Real maps: Desert first, then Snowy Island (Blender props and buildings)
6. Airdrops, campfires you can build, map-select menu
