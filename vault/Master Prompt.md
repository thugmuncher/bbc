# Un-Infected: Master Prompt

> Paste this whole note into a fresh AI chat. It is the full brief for the game.
> Written from the code and the vault as they stood on 2026-12-19 (commit after `c9855d7`). Where the code and an older note disagreed, the code won.
> Name: the owner writes it **Un-Infected**. Code and older notes say "Uninfected" (before that, "Dust & Frost"). Same game.

You are the programmer and designer's assistant on this game. Read all of it before doing anything. Section 10 says how to work. Section 12 lists what you must not decide alone.

---

## 1. What the game is

**Un-Infected** is a first-person PvP survival game on Roblox. You spawn with almost nothing, loot towns, police stations and military sites, manage an Unturned-style grid inventory, and try to stay alive against other players, zombies, hunger, infection and (on one map) the cold. When you die you drop everything.

| | |
|---|---|
| Platform | Roblox. It must not look like a typical Roblox game (custom lighting, custom UI, gear modelled in Blender) |
| Camera | First person only (`CameraMode = LockFirstPerson`) |
| Players | About 24 per server |
| Maps | Two, each its own place: Desert (main) and Snowy Island (small). Gear carries between them |
| Characters | Everyone is the blocky R15 Roblox body, dressed in detailed gear. Avatar skin colour, face and hair are kept; the avatar's own clothes and accessories are removed |
| Death | Lose everything you carry |

**Who it is for:** players who like Unturned, DayZ and Tarkov but want something quicker and kinder. PC first. Phone and gamepad are only partly supported today (section 5).

**Feel:** closer to Unturned than DayZ. Fast and forgiving survival (slow hunger, gentle bleeding, natural regen), but gunfights and the best loot are dangerous.

**Inspirations and what is taken from each**

| Game | Taken |
|---|---|
| Unturned | Grid inventory, hotbar (primary / secondary + keys 3–9), magazines, forgiving survival, zombie behaviour |
| DayZ | The look of the gear, patrol camos, the body that stays after logout |
| Escape from Tarkov | Weapon feel: bob, sway, breathing, projected lasers and lights |
| Left 4 Dead 2 | The Tank, which became the Mega Zombie |

**Pillars**
1. Looting matters: tiered loot, limited space, best gear only from danger.
2. Gunfights feel good: magazines, attachments, real 3D scopes, weighty handling.
3. The world wants you dead: zombies, infection, dark nights, cold.
4. Survival is forgiving: it adds pressure, it does not kill you by itself in ten minutes.

---

## 2. Core loop and a full session

**Loop:** spawn → loot → eat, drink, patch up → gear up (bag, armor, gun, attachments) → take a big risk for spec ops loot (toxic zone, Mega Zombie, later airdrops) → fight players → die and lose it, or log out and keep it.

Goals: right now = next meal, next magazine. This session = a full kit. Long term = spec ops gear and keeping it.

**A session, minute by minute.** This is the intended pacing worked out from the real numbers. It has not been measured in play; no real map exists yet.

| Time | What happens | Numbers behind it |
|---|---|---|
| 0:00 | Spawn at 09:00 game time with Shirt, Jeans, 2 Rags, 1 Bottled Water. Food and water 100 | Fresh character in `PlayerData` |
| 0–5 | Loot civilian houses: food, clothes, a School Bag, a knife or axe. Sneak (crouch) past the first zombie group or lead it away | Zombies wake at 220 studs, see 70 studs standing, 42 crouched |
| 5–15 | Police station or clinic: pistol, shotgun, stab vest, bandages. First zombie fights; melee is silent, gunshots pull the group | Pistol heard by zombies at 180 studs (300 × 0.6) |
| 15–30 | Military site: AK, mags, vest, helmet, optics. First player fights. Emptied loot spots refill in 5–10 min if nobody is within 60 studs | `Config.Loot` |
| 30–35 | Water is around 35–40 if you have not drunk; food around 55–60. Below 50 you stop regenerating health and immunity | Water empties in 50 min, food in 70 |
| 31–46 | Night (18:00–06:00 lasts 15 real minutes; the server starts at 09:00, so first dusk is about 30 min in). Very dark. Use a flashlight (zombies then see you at full range) or night vision, or hide | `Config.DayNight` |
| 45–70 | Kitted. Go for spec ops loot: a toxic zone (needs a Gas Mask) or a Mega Zombie (1600 HP, drops 4 spec ops items) | Section 3 |
| Any time | Death: everything drops at your body for 15 minutes; you respawn fresh. Logout: your body stands for 30 s and can be killed | `Config.CombatLog`, `Config.Loot` |

---

## 3. Systems, with the real numbers

All tunable numbers live in `src/shared/Config.luau`. Weapon and armor stats are in `WeaponDefs.luau`, items in `ItemDefs.luau`, loot in `LootTables.luau`. Never hard-code a number elsewhere.

### 3.1 Architecture rules
- The server decides everything that matters. Clients send requests; every remote is type-checked, range-checked and rate-limited.
- 5 RemoteEvents: `InventoryAction`, `InventorySync`, `MovementIntent`, `WeaponAction`, `WeaponEvent`.
- Shared state is read from attributes. Character: `Weapon`, `WeaponId`, `WeaponKit`, `Aiming`, `GunLight`, `Light`, `NVG`, `Stance`, `Lean`, `Gait`, `UseAnim`, `UseItem`, `UseDuration`, `AttackAt`, `AttackSide`, `ThrowAt`, `SlamAt`, `Variant`. Player: `Food`, `Water`, `Stamina`, `Immunity`, `Warmth`, `Wetness`, `Bleeding`, `BrokenLeg`, `Sick`, `Infected`, `Cold`, `InToxic`, `NearFire`, `Indoors`, `Healing`, `GearWarmth`, `GearWaterproof`, `GasMask`, `SavedHealth`. Workspace: `Map`, `Night`, `Cold`, `Raining`. Lighting: `KeepCustomLighting` (skips the lighting preset).
- CollectionService tags: `LootSpawn`, `ToxicZone`, `HeatSource`, `ZombieZone`, `GroundItem`, `Zombie`.
- All character animation is procedural (`Motor6D.Transform` in `CharacterPoser`); no uploaded animations are needed. Real ones can be plugged in through `Config.UseAnimations` and `Config.StanceAnimations`.
- Default Roblox health regen is disabled (empty `Health` script in StarterCharacterScripts). `Players.CharacterAutoLoads` is false; the server spawns characters.

### 3.2 Inventory
- Grids of cells. Every item has a size W×H and can be rotated (R while dragging). Cell is 44 px on screen.
- **Pockets** 5×3 always exist. Shirt, Pants, Vest and Backpack each add their own grid.
- Equipment slots: Hat, Mask, Shirt, Vest, Pants, Backpack, Primary, Secondary.
- A **Nearby** panel lists ground items within 7 studs (server allows reach of 7 + 3).
- New items auto-place in this order: Pockets, Shirt, Pants, Vest, Backpack.
- A container with items inside cannot go into another container.
- Actions: drag to move; right-click to use / wear / take off / pick up; Shift + right-click splits a stack in half; drag outside the window drops; drag ammo onto a magazine loads it; right-click ammo quick-loads (fullest magazine first, including the one in an equipped gun); right-click a magazine unloads it; drag Night Vision onto a Spec Ops Helmet mounts it; Ctrl + right-click the helmet removes it; hover + 3–9 binds to the hotbar.
- Items show their camo in the name: "Tactical Vest (Olive Green)".
- Server limit: 20 inventory actions per second per player. Only one item can be in use at a time; use is cancelled if the item leaves the inventory or the player dies.

**Hotbar (bottom centre, 9 cells)**

| Key | Slot | Fits |
|---|---|---|
| 1 | Primary | Any weapon |
| 2 | Secondary | Small weapons only: Service Pistol, Combat Knife, Fire Axe. Anything else: "Too big for the secondary slot" |
| 3–9 | Free | Any carried item |

- 1 / 2 draw; press again to holster. A picked-up small weapon goes to Secondary; if that is full and Primary is empty, to Primary.
- 3–9 with the inventory open and the mouse over an item binds it (same key again clears). With the inventory closed the key uses it: food and meds are used, Frag Grenade is thrown, Flashlight and Night Vision toggle.
- When a bound stack runs out the key moves to another item of the same kind; with none left the cell greys out and refills when you find one. Bindings are saved.

### 3.3 Loot and tiers
- Loot spot = a part tagged `LootSpawn` with string attribute `Tier`. Optional `Item`, `Amount`, `Skin` for a fixed item.
- Weighted roll from the tier table (section 4.9). Refill 300–600 s after being emptied, never while a player is within 60 studs (checked every 10 s).
- Gear rolls a camo that fits the map. Armor spawns at durability 100. Guns spawn with a magazine holding 0–60% of capacity (tube guns 0–full). Loose magazines hold 0–50%.
- Items lying on loot spots never expire. Dropped items expire after 900 s.
- Other sources: zombies (45% chance of 1 item from their tier), Mega Zombie (4 SpecOps rolls, always), toxic zone crates (SpecOps spots inside the zone), dead players and logout bodies, airdrops (not built).
- **SpecOps tier comes only from Mega Zombies, toxic zones and airdrops.** It is the only source of: ALICE Pack, Military Rucksack, Spec Ops Vest, Spec Ops Helmet, Assault Helmet, Night Vision, Frag Grenade, ACOG Hybrid, Blue Steel Scope, Specialized Suppressor, Laser-Light Combo.
- Ground items are a placeholder block unless a Model named after the item id exists in `ReplicatedStorage.ItemModels`. Pickup is a ProximityPrompt (F, 6 studs, custom style drawn by the HUD).

### 3.4 Survival stats
Server updates 10 times a second. All bars are 0–100.

| Stat | Rule |
|---|---|
| Health | 100. Regen +0.4/s only while Food ≥ 50 and Water ≥ 50, not bleeding, and no damage that tick |
| Food | Drains 100 in 70 min (0.0238/s). At 0: −0.3 HP/s |
| Water | Drains 100 in 50 min (0.0333/s). At 0: −0.3 HP/s |
| Stamina | Sprint −12/s, jump −10 (needs 10). Regen +25/s after 0.8 s rest; halved while Food or Water < 25 |
| Immunity | Zombie hit −6 to −14. Toxic air without Gas Mask −1.8/s. Regen +0.15/s while Food and Water ≥ 50 |
| Warmth | Snow map only, see below |

- **Bleeding:** −0.35 HP/s until wrapped. Chance to start: gunshot 60%, melee 35%, zombie hit 15%, fall 15%. Explosions never cause it.
- **Falls:** safe to 22 studs, then 1.6 damage per stud; from 38 studs a broken leg (speed 7 until a Splint).
- **Infection:** Immunity at 0 → **Sick** (blurry, green tint, a cough others hear every 7–14 s, 60-stud rolloff). After 120 s sick → **Infected**: −0.25 HP/s until Antibiotics or a Vaccine.
- **Cold (workspace `Cold`, set automatically when `Map` = `Snow`):** outdoors warmth drops up to 0.9/s; each point of clothing warmth removes 0.012/s; being soaked multiplies the loss by up to 2.5. Near a lit `HeatSource` (default radius 12) +4/s. Indoors (a roof within 80 studs above) +0.4 minus a quarter of the loss. Below 30 warmth the `Cold` flag shows. At 0: freezing, −0.4 HP/s.
- **Wetness:** rain +1.2/s (waterproof clothing blocks its share); in water = 100. Dries 6/s by a fire, 0.6/s indoors, 0.15/s outdoors.
- **Movement speeds:** walk 12, sprint 20, crouch 7, prone 2.6, broken leg 7, while using an item 8. Jump power 42. Sprint only while standing, not using an item, no broken leg.

### 3.5 Healing and item use
Using an item takes time, shows a progress bar and a pose, and slows you to speed 8. An item is not consumed if it would do nothing.

| Item | Use time | Effect |
|---|---|---|
| Rag | 4 s | Stops bleeding, +15 HP over 10 s |
| Bandage | 2 s | Stops bleeding, +25 HP over 5 s |
| Medkit | 5 s | Stops bleeding, +60 HP over 6 s |
| Splint | 5 s | Fixes a broken leg |
| Antibiotics | 2 s | +50 immunity, cures infection |
| Vaccine | 3 s | Immunity to 100, cures infection |

### 3.6 Guns
- Bullets are real projectiles simulated on the client (speed, gravity 60) so hits feel instant. Each hit is reported to the server.
- Server checks per shot: origin within 8 studs of the shooter's head; time since last shot ≥ 75% of the nominal interval; hit within range + 10; angle within max spread + drop + 4°; a world raycast must not be blocked; a shot cannot register more hits than it has pellets; you cannot hurt yourself. 60 weapon actions per second limit.
- Damage = base × area multiplier × falloff, then armor. Areas: Head; Body (UpperTorso, LowerTorso, Torso, HumanoidRootPart); Limb (everything else). Falloff is linear from `falloffStart` to `range`, ending at `falloffMin`.
- Fire modes: B cycles. Auto holds; Semi, Pump and Bolt fire once per click.
- Hitmarker: white, yellow for a head, red for a kill.
- Gun stats: section 4.1.

**Ammo and magazines (Unturned-style)**
- Magazines are items that hold rounds. R swaps in your fullest matching magazine and puts the old one back in your inventory; refused if the current one is fuller ("No loaded magazines").
- Shotgun has no magazine: 6-shell tube, loaded one shell per 0.5 s; firing interrupts the reload.
- Ammo stacks: 9mm 30, 7.62x39 30, .308 20, 12 gauge 12.

**Recoil, spread, sway (Tarkov-like)**
- Recoil moves the real aim. Per shot: pitch += `recoilV` × m × (0.85–1.15) degrees; yaw += `recoilH` × m × (−1..1). m = stance (crouch 0.85, prone 0.6) × (1 − 0.2 × aim). It springs back at rate 9/s.
- Spread (degrees) = blend of `spreadHip` → `spreadAds` by aim amount; moving multiplies hip spread by up to 1.6; crouch ×0.8; prone ×0.6. The 4-line crosshair opens with spread and hides when aimed.
- Aim time = the gun's `ads` seconds. Base FOV 70. Aimed FOV = 2·atan(tan 35° / zoom); mouse sensitivity scales with FOV. Iron sights count as 1.25×.
- Breathing while aimed: 0.32° × stance (stand 1, crouch 0.6, prone 0.3) × up to 2.5 when stamina is under 40, ÷ √zoom. Hold Shift while aimed and still: sway ×0.12 for up to 5 s, then a 2 s gasp at ×2.2.
- Also: figure-eight view bob in step with footsteps (80% smaller aimed), gun lags behind the mouse, tilts into strafes (5°), dips on landing, head bob on the camera.
- You cannot aim while sprinting or reloading.

### 3.7 Attachments and scopes
- Hold **T** with a gun out: the gun comes up to an inspect pose, click a slot (Optic, Grip, Muzzle, Tactical), pick a part from your inventory. Stats and what fits what: section 4.3.
- Scopes are real 3D geometry: tube, glass, a reticle inside, and for magnified scopes an eyepiece ring that blacks out the surroundings when fully aimed. No image overlays. The scope picture stays the same size at every zoom (lens radius = 62% of half the screen height).
- V switches to the top red dot on the ACOG Hybrid. Mouse wheel zooms the Blue Steel 4–8×.
- L cycles the gun's laser / light (Laser-Light Combo: light → laser → both → off). Lasers and lights are projected in the world and seen by everyone.

### 3.8 Melee
Swing with left mouse. The hit is tested 30% into the swing with a 0.6-radius spherecast; the server re-checks reach (range + 2.5). Silent: does not alert zombies. Stats: section 4.2.

### 3.9 Grenades
Frag Grenade, stack of 3, SpecOps loot only. G or a hotbar key throws it (speed 62, 1.2 s cooldown). Physics object that bounces. Fuse 3.5 s. Damage 160 × (1 − d/22)^1.3, zero at 22 studs, blocked by walls. ×2.5 against the Mega Zombie. Zombies hear it within 400 studs. Shakes nearby screens. No bleed.

### 3.10 Armor
- Each piece covers one area (Head, Body, Limb) and has two shares: bullets stopped and melee / zombie / explosion stopped. Values: section 4.5–4.7.
- `cut = share × (0.4 + 0.6 × durability / 100)`. Pieces on the same area multiply.
- Durability 0–100. Wear per hit = damage × 0.6 for a gun hit, × 0.25 for anything else.
- **At durability 0 a piece gives nothing.** (An older note said it kept 40%; the code checks `durability > 0`.)

### 3.11 Gear and camos
- Wearables are 3D pieces welded to the blocky R15 body by `GearService`, for players and zombies. Placement data is `GearMeshData.luau` (generated). Meshes are MeshParts in `ReplicatedStorage.GearModels`. Until they are imported every piece shows as a box of the right size and colour.
- Backpacks shift outward over vests and thick coats. A hat or mask hides the avatar's hair.
- Each item instance has a `skin` rolled at spawn from the item's list, limited to skins valid on the current map.

| Group | Skins |
|---|---|
| Map camos | Desert Camo, Tan (Desert only); Snow Camo, Snow Woodland (Snow only); Black (both) |
| Military colours | Map camos + Olive Green + Sage Green |
| Patrol camos (any map) | Oak Green, Oak Brown, Flora, Berezka, TTsKO, Partizan. Two-tone: plain olive panels, camo on knees / lower legs / sleeves |
| Civilian clothes | Red, Blue, Green, Black, Purple |
| Civilian bags | Black, Green, Red, White |
| Others | Navy Blue, Grey, Khaki, White, Jet Black (White Markings) |

- Pattern skins are textures: `MeshPart.TextureID`, box-projected UVs, one repeat = 2.5 studs. The PNGs are generated by `tools/make_camo.py` into `assets/camo/` (512 px, tileable). Their asset ids go in `Config.CamoTextures`; all ten are empty today, so camo items show a flat colour.
- Stealth clothing (Thief Top 10%, Thief Pants 10%, Ski Mask 5%) adds up, max 50%, and shortens zombie sight.

### 3.12 Zombies
- Groups live at parts tagged `ZombieZone` (attributes: `Variant`, optional `Count`, `Radius` default 40, `MegaChance`, `ActivateDistance` default 220). Group size 6–15. Server cap 80.
- A group only exists while a player is within 220 studs. It is stored again (keeping its numbers) after nobody has been within 320 studs for 25 s. A wiped-out group returns 360 s later, the next time someone approaches.
- Health 100 for every variant. Walk 5, run 17 (players sprint at 20). Swipe at 4.6 studs, 9–15 damage, every 1.15 s; 15% bleed; −6 to −14 immunity. Corpse stays 20 s (ragdoll).
- Sight 70 studs, 140° cone, needs line of sight. ×0.6 if you crouch, ×0.35 prone, ×0.45 at night unless your light is on, reduced by stealth clothing. Within 6 studs they always notice.
- Hearing: gunshots at 60% of the gun's sound range (suppressors cut it further), explosions 400 studs. Shooting one alerts others nearby. After 8 s without seeing you they search your last known position.
- AI thinks every 0.25 s. They walk straight at the target and hop when stuck. **No pathfinding around buildings yet.**

| Variant | Where | Wears | Drops (45%, 1 roll) |
|---|---|---|---|
| Civilian | Towns | Shirts, hoodies, jeans; parkas and beanies on Snow; shemaghs on Desert | Civilian |
| Cop | Police stations | Navy shirt, stab vest, sometimes a riot helmet | Police |
| Military | Bases | Camo uniform, helmet, vest | Military |
| Militia | Hideouts | Thief clothes or kevlar coat, masks | Militia |

**Mega Zombie** (Tank-like boss)

| | |
|---|---|
| Health | 1600 |
| Speed | 8 walk, 18 charge |
| Sight | 110 studs |
| Spawn | 5% per group when it wakes, doubled at Military zones; max 2 alive per server |
| Ground slam | Within 9 studs: up to 38 damage in an 11-stud radius, every 2.4 s |
| Rock throw | Target 22–140 studs away: ~1 s wind-up, rock speed 95, leads a moving target; 55 direct, up to 22 splash within 9 studs; every 7 s |
| Reward | 4 SpecOps items, always |

Its body is currently built from scaled blocks (torso ×1.55–1.75, small head).

### 3.13 Day, night, lighting
- Day 06:00–18:00 takes 40 real minutes; night takes 15. Server starts at 09:00. Dawn fades 05:20–07:10, dusk 17:20–19:10. Workspace `Night` is true when daylight < 0.35.
- Lighting technology: Future. Presets in `LightingSetup`: Desert (clock 14.5, brightness 3.2, haze 2.2, saturation −0.18, warm tint), Snow (brightness 1.6, fog density 0.5, saturation −0.3, blue tint), Night (brightness 0.12, exposure −0.35, saturation −0.55).
- Night is meant to be truly dark: you need a light or night vision.

**Lights and night vision**

| Item | How | Key |
|---|---|---|
| Flashlight | Works from anywhere in the inventory | L |
| Weapon Light / Laser Sight / Laser-Light Combo | Tactical slot on the gun; takes priority over the flashlight while the gun is out | L |
| Night Vision | Mounted on a Spec Ops Helmet, then flipped down | N |

Night vision look: green colour grade (tint 120,255,140; saturation −0.6; contrast 0.25; brightness about 0.32 with flicker), bloom, dark vignette. Others see the goggles flip down.

### 3.14 Toxic zones
A part tagged `ToxicZone`; its box is the zone, shown as green fog. Inside without a Gas Mask in the Mask slot: −1.8 immunity/s. With one: safe. SpecOps loot spots go inside.

### 3.15 Getting hit, death, logout
- Hit reaction scales with damage (35 HP = full): red flash (max 32% opacity), red edges, short blur, camera flinch of about 2°–9° away from the attacker on a spring, and a red direction marker for 1.2 s. Bleed ticks only tint faintly.
- Condition effects: sick = pulsing blur and green tint; infected = stronger; toxic air = green haze; cold = blue and washed out; low health or bleeding = red edges.
- **Death:** all HUD hides, the screen fades to colourless and blurry over 1.6 s (saturation −1, blur 22). Everything you carry drops 1–3.5 studs around the body. You respawn after `Players.RespawnTime` as a fresh character.
- **Logout:** your character stays for 30 s as "<name>_LoggingOut" with your health. Killed → drops everything and a fresh character is saved. Survives → saved with position and health. Rejoin the same server within 30 s and you take the body back.

### 3.16 Saving
- DataStore `PlayerData_v1`. Saved: equipment, pockets, container contents, stats and conditions, health, position per map, hotbar bindings.
- Autosave every 120 s, on leave, and on shutdown (`BindToClose`).
- Session lock: the same data cannot load on two servers. Loading retries 8 times, 6 s apart, then kicks. A lock older than 90 s is stale.
- `ItemDefs.Renamed` migrates old ids (PlateCarrier → MilitaryVest, BallisticHelmet → SpecOpsHelmet, ChestRig → TacticalVest, Daypack → HikingBag, MilitaryPack → Rucksack, Satchel → SchoolBag, DesertShirt → MilitaryShirt, WinterCoat → Parka). Unknown ids are dropped from the save.
- In Studio, saving needs "Enable Studio Access to API Services".

---

## 4. Every item (tables)

Ids are what the code uses. Size is W×H in cells.

### 4.1 Guns

| Id | Name | Slot | Size | Damage | Head× | Limb× | RPM | Modes | Feed | Speed | Range | Falloff (start → min) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Pistol | Service Pistol | Secondary | 2×2 | 26 | 2.0 | 0.75 | 420 | Semi | PistolMag, 15 × 9mm | 1000 | 400 | 80 → 50% |
| Shotgun | Pump Shotgun | Primary | 5×2 | 12 × 8 pellets | 1.5 | 0.8 | 75 | Pump | 6-shell tube | 750 | 160 | 25 → 25% |
| AKRifle | AK Rifle | Primary | 5×2 | 30 | 2.0 | 0.75 | 600 | Auto, Semi | AKMag, 30 × 7.62 | 1700 | 1000 | 200 → 60% |
| MarksmanRifle | Marksman Rifle | Primary | 6×2 | 48 | 2.2 | 0.8 | 260 | Semi | DMRMag, 10 × .308 | 2300 | 1600 | 350 → 70% |
| BoltRifle | Bolt-Action Rifle | Primary | 6×2 | 85 | 2.5 | 0.85 | 48 | Bolt | SniperMag, 5 × .308 | 3000 | 2600 | 600 → 80% |

| Id | Recoil V / H (deg) | Spread hip / aimed (deg) | Aim time | Draw | Reload | Sound range |
|---|---|---|---|---|---|---|
| Pistol | 1.6 / 0.7 | 2 / 0.25 | 0.16 s | 0.35 s | 1.6 s | 300 |
| Shotgun | 5 / 1.5 | 4.5 / 3.2 | 0.22 s | 0.6 s | 0.5 s per shell | 450 |
| AKRifle | 1.5 / 0.8 | 3 / 0.22 | 0.24 s | 0.65 s | 2.3 s | 600 |
| MarksmanRifle | 3 / 0.8 | 3.5 / 0.08 | 0.28 s | 0.75 s | 2.5 s | 800 |
| BoltRifle | 6 / 1.2 | 5 / 0.02 | 0.32 s | 0.85 s | 2.8 s | 1000 |

No SMGs exist yet.

### 4.2 Melee

| Id | Name | Slot | Size | Damage | Head× | Swing | Reach | Draw |
|---|---|---|---|---|---|---|---|---|
| Knife | Combat Knife | Secondary | 1×2 | 30 | 1.5 | 0.45 s | 5.5 | 0.25 s |
| Axe | Fire Axe | Secondary | 1×3 | 52 | 1.5 | 0.95 s | 6.5 | 0.5 s |

### 4.3 Attachments

| Id | Name | Slot | Size | Effect (multipliers on the gun) |
|---|---|---|---|---|
| CombatOptic | Combat Optic | Optic | 1×1 | Red dot, 1.25× |
| Holographic | Holographic Sight | Optic | 2×1 | Ring and dot, 1.25× |
| ACOG | ACOG Scope | Optic | 2×1 | 4× |
| ACOGHybrid | ACOG Hybrid | Optic | 2×1 | 4× with a red dot on top (V). SpecOps only |
| PSO1 | PSO-1 Scope | Optic | 2×1 | 4×, rangefinder reticle |
| BlueSteel | Blue Steel Scope | Optic | 3×1 | 4–8× (scroll). SpecOps only |
| VerticalGrip | Vertical Grip | Grip | 1×1 | Vertical recoil ×0.72 |
| HorizontalGrip | Horizontal Grip | Grip | 1×1 | Sideways recoil ×0.6, hip spread ×0.85 |
| MobilityGrip | Mobility Grip | Grip | 1×1 | Reload ×0.8, draw ×0.65, aim time ×0.65 |
| Suppressor | Suppressor | Muzzle | 2×1 | Sound range ×0.35, hides flash, vertical recoil ×0.92, bullet speed ×0.95 |
| SpecializedSuppressor | Specialized Suppressor | Muzzle | 3×1 | Sound range ×0.18, hides flash, vertical recoil ×0.82, sideways ×0.85. SpecOps only |
| Laser | Laser Sight | Tactical | 1×1 | Red beam and dot, hip spread ×0.7 |
| TacticalLight | Weapon Light | Tactical | 1×1 | Gun-mounted light |
| LaserLight | Laser-Light Combo | Tactical | 2×1 | Both, hip spread ×0.7. SpecOps only |

| Gun | Optic | Grip | Muzzle | Tactical |
|---|---|---|---|---|
| Pistol | Combat Optic only | none | both | all three |
| Shotgun | Combat Optic, Holographic | all three | both | all three |
| AK Rifle | all six | all three | both | all three |
| Marksman Rifle | all six | all three | both | all three |
| Bolt-Action Rifle | ACOG, ACOG Hybrid, PSO-1, Blue Steel | none | both | none |

### 4.4 Magazines, ammo, explosives

| Id | Name | Size | Stack | Notes |
|---|---|---|---|---|
| PistolMag | Pistol Magazine | 1×1 | 1 | 15 × 9mm |
| AKMag | AK Magazine | 1×2 | 1 | 30 × 7.62x39 |
| DMRMag | Marksman Magazine | 1×2 | 1 | 10 × .308 |
| SniperMag | Sniper Magazine | 1×1 | 1 | 5 × .308 |
| Ammo9mm | 9mm Rounds | 1×1 | 30 | |
| Ammo762 | 7.62x39 Rounds | 1×1 | 30 | |
| Ammo308 | .308 Rounds | 1×1 | 20 | |
| Shells12g | 12 Gauge Shells | 1×1 | 12 | |
| FragGrenade | Frag Grenade | 1×1 | 3 | Section 3.9 |

### 4.5 Hats, helmets, masks

| Id | Name | Slot | Size | Warmth | Armor (bullets / melee) | Skins | Notes |
|---|---|---|---|---|---|---|---|
| Shemagh | Shemagh | Hat | 1×1 | 5 | | | |
| Beanie | Wool Beanie | Hat | 1×1 | 12 | | | |
| RiotHelmet | Riot Helmet | Hat | 2×2 | 3 | Head 15% / 60% | Black, Navy | Visor |
| TacticalHelmet | Tactical Helmet | Hat | 2×2 | 3 | Head 25% / 30% | Black, Tan, Olive, Sage, Desert Camo, Snow Camo, Snow Woodland | Bump helmet |
| MilitaryHelmet | Military Helmet | Hat | 2×2 | 4 | Head 35% / 35% | Military colours | |
| SpecOpsHelmet | Spec Ops Helmet | Hat | 2×2 | 4 | Head 50% / 45% | Black, Tan, Olive, Desert Camo, Snow Camo, Snow Woodland | Mounts Night Vision. SpecOps only |
| AssaultHelmet | Assault Helmet | Hat | 2×3 | 5 | Head 60% / 60% | Olive, Black, Tan, Snow Camo, Snow Woodland | Altyn-style, visor down. SpecOps only |
| GasMask | Gas Mask | Mask | 2×2 | 0 | | | Safe in toxic zones |
| Bandana | Bandana | Mask | 1×1 | 2 | | Red, Black, Navy, Olive | |
| SkiMask | Ski Mask | Mask | 1×1 | 8 | | | 5% stealth |

### 4.6 Tops and pants

| Id | Name | Slot | Size | Grid | Warmth | Waterproof | Skins | Notes |
|---|---|---|---|---|---|---|---|---|
| TShirt | Shirt | Shirt | 2×2 | 2×2 | 4 | | Civilian | Starting item |
| Hoodie | Hoodie | Shirt | 2×2 | 3×2 | 15 | | Civilian | |
| Jacket | Jacket | Shirt | 2×3 | 3×2 | 22 | 35% | Civilian | |
| Parka | Parka | Shirt | 3×3 | 3×3 | 45 | 70% | Civilian | |
| Raincoat | Raincoat | Shirt | 2×3 | 2×2 | 10 | 95% | | |
| ThiefTop | Thief Top | Shirt | 2×2 | 3×2 | 8 | | | 10% stealth |
| KevlarCoat | Kevlar Coat | Shirt | 3×3 | 3×3 | 25 | 30% | | Body armor 18% / 30% |
| TacticalShirt | Tactical Shirt | Shirt | 2×2 | 3×2 | 10 | | Military colours | |
| MilitaryShirt | Military Shirt | Shirt | 2×2 | 3×2 | 8 | | Map camos | |
| AssaultJacket | Assault Jacket | Shirt | 3×3 | 4×3 | 18 | 20% | Military colours | |
| PatrolJacket | Patrol Jacket | Shirt | 3×3 | 4×2 | 24 | 30% | Patrol camos | Two-tone |
| Jeans | Jeans | Pants | 2×2 | 2×2 | 6 | | | Starting item |
| CargoPants | Cargo Pants | Pants | 2×2 | 4×2 | 8 | | | |
| SnowPants | Insulated Snow Pants | Pants | 2×3 | 3×2 | 30 | 50% | | |
| ThiefPants | Thief Pants | Pants | 2×2 | 2×2 | 6 | | | 10% stealth |
| KevlarPants | Kevlar Pants | Pants | 2×2 | 2×2 | 10 | | | Limb armor 20% / 30% |
| MilitaryPants | Military Pants | Pants | 2×2 | 4×2 | 10 | | Map camos | |
| PatrolPants | Patrol Pants | Pants | 2×3 | 4×2 | 14 | 20% | Patrol camos | Plain top, camo knees and lower legs |

### 4.7 Vests and backpacks

| Id | Name | Size | Grid | Armor (bullets / melee) | Warmth | Skins |
|---|---|---|---|---|---|---|
| TacticalVest | Tactical Vest | 3×2 | 5×2 | Body 6% / 10% | 2 | Olive, Sage, map camos, Jet Black (White Markings) |
| AssaultVest | Assault Vest | 3×3 | 6×3 | Body 8% / 10% | 3 | Military colours |
| StabVest | Stab Vest | 2×2 | 2×1 | Body 12% / 60% | 3 | Navy, Black |
| CivilianVest | Civilian Vest | 2×2 | 2×2 | Body 25% / 30% | 3 | Grey, Black, Khaki |
| MilitaryVest | Military Vest | 3×3 | 4×3 | Body 40% / 40% | 4 | Map camos |
| SpecOpsVest | Spec Ops Vest | 3×3 | 4×3 | Body 48% / 45% | 4 | Black, map camos, Olive. SpecOps only |

| Id | Name | Size | Grid | Cells | Skins |
|---|---|---|---|---|---|
| SchoolBag | School Bag | 2×2 | 4×3 | 12 | Bag colours |
| DuffleBag | Duffle Bag | 3×2 | 6×3 | 18 | Bag colours |
| HikingBag | Hiking Bag | 3×3 | 6×4 | 24 | Bag colours |
| AssaultBag | Assault Bag | 3×3 | 5×4 | 20 | Military colours |
| ALICEPack | ALICE Pack | 4×3 | 7×5 | 35 | Military colours. SpecOps only |
| Rucksack | Military Rucksack | 4×4 | 8×6 | 48 | Olive, Black, Khaki. SpecOps only |

### 4.8 Food, medical, tools

| Id | Name | Size | Stack | Use time | Effect |
|---|---|---|---|---|---|
| CannedBeans | Canned Beans | 1×1 | 1 | 2.5 s | +35 food |
| MRE | MRE | 1×2 | 1 | 4 s | +60 food, +10 water |
| Dates | Dried Dates | 1×1 | 4 | 1.2 s | +15 food |
| WaterBottle | Bottled Water | 1×2 | 1 | 2 s | +40 water |
| Canteen | Canteen | 1×2 | 1 | 2.5 s | +60 water |
| EnergyDrink | Energy Drink | 1×1 | 1 | 1.5 s | +20 water, stamina to 100 |
| HotTea | Thermos of Tea | 1×2 | 1 | 2.5 s | +25 water, +30 warmth |
| Rag | Rag | 1×1 | 3 | 4 s | Section 3.5 |
| Bandage | Bandage | 1×1 | 3 | 2 s | Section 3.5 |
| Medkit | Medkit | 2×2 | 1 | 5 s | Section 3.5 |
| Splint | Splint | 1×2 | 1 | 5 s | Section 3.5 |
| Antibiotics | Antibiotics | 1×1 | 2 | 2 s | Section 3.5 |
| Vaccine | Vaccine | 1×1 | 1 | 3 s | Section 3.5 |
| Flashlight | Flashlight | 1×1 | 1 | | L toggles |
| NightVision | Night Vision | 2×1 | 1 | | Mount on Spec Ops Helmet, N |
| Matches | Matches | 1×1 | 5 | | **No function yet** |
| Scrap | Scrap Metal | 2×1 | 5 | | **No function yet** |
| Binoculars | Binoculars | 2×1 | 1 | | **No function yet** |

### 4.9 Loot tables (id : weight, with amount range where it applies)

- **Civilian:** CannedBeans 10, WaterBottle 10, Dates 8 (1–4), Rag 8 (1–3), Jeans 5, TShirt 5, Hoodie 4, Matches 4 (1–5), EnergyDrink 4, Shemagh 3, SchoolBag 3, Flashlight 3, Knife 3, Jacket 3, CargoPants 2, Bandana 2, Axe 2, Ammo9mm 2 (4–12), DuffleBag 1.5, Parka 1.5, HikingBag 1, Binoculars 1
- **Medical:** Bandage 10 (1–3), Rag 6 (1–3), Splint 5, Antibiotics 5 (1–2), WaterBottle 4, Medkit 3, Vaccine 1
- **Police:** Ammo9mm 8 (8–30), Bandage 6 (1–2), Shells12g 6 (4–12), Pistol 5, PistolMag 5, EnergyDrink 4, Flashlight 4, StabVest 4, Shotgun 3, CombatOptic 3, RiotHelmet 3, CargoPants 3, Binoculars 2, Holographic 2, TacticalLight 2, CivilianVest 2, TacticalVest 2, Jacket 2, TacticalHelmet 1.5, HikingBag 1.5, Laser 1
- **Military:** Ammo762 9 (10–30), MRE 8, AKMag 6, Canteen 6, Bandage 5 (1–3), Ammo308 5 (5–20), MilitaryShirt 5, MilitaryPants 5, AKRifle 4, MilitaryHelmet 3, GasMask 3, DMRMag 3, Holographic 3, VerticalGrip 3, HorizontalGrip 3, TacticalShirt 3, TacticalVest 3, AssaultVest 2, MilitaryVest 2, TacticalHelmet 2, AssaultBag 2, Medkit 2, MarksmanRifle 2, SniperMag 2, CombatOptic 2, TacticalLight 2, Laser 2, AssaultJacket 2, PatrolJacket 2, PatrolPants 2, PSO1 1.5, Suppressor 1.5, BoltRifle 1, ACOG 1, MobilityGrip 1
- **Industrial:** Scrap 10 (1–5), Rag 6 (1–3), Matches 5 (1–5), WaterBottle 4, Axe 4, Flashlight 3, GasMask 2, Shells12g 2 (2–6)
- **Winter:** Beanie 8, HotTea 6, CannedBeans 6, Matches 6 (1–5), Parka 4, SnowPants 4, Raincoat 4, Jacket 3, SkiMask 3
- **Militia:** Ammo9mm 6 (5–20), ThiefTop 5, ThiefPants 5, Bandana 5, Knife 4, Hoodie 4, SkiMask 4, Pistol 3, PistolMag 3, Shells12g 3 (3–8), EnergyDrink 3, Rag 3 (1–3), KevlarCoat 2, KevlarPants 2, Parka 2, DuffleBag 2, Ammo762 2 (5–20), TacticalVest 1.5, Shotgun 1.5, AKMag 1, AKRifle 0.6
- **SpecOps:** ALICEPack 5, FragGrenade 5 (1–3), Ammo308 4 (10–20), ACOG 3, MobilityGrip 3, LaserLight 3, Medkit 3, SpecOpsVest 3, SpecOpsHelmet 3, ACOGHybrid 3, Rucksack 2.5, NightVision 2.5, SpecializedSuppressor 2, MarksmanRifle 2, AssaultHelmet 2, BlueSteel 2, BoltRifle 1.5, Vaccine 1.5

---

## 5. Controls

### PC (complete)

| Key | Action |
|---|---|
| WASD, mouse | Move, look |
| Shift | Sprint. While aimed and standing still: hold breath |
| Space | Jump. While crouched or prone: stand up one level |
| C / Z | Crouch / prone (toggle) |
| Q / E (hold) | Lean left / right (16°, camera slides 1.15 studs, never through a wall; not while prone) |
| Tab / I | Inventory |
| F | Pick up what you look at |
| 1 / 2 | Primary / secondary weapon (again to holster) |
| 3–9 | Hotbar items |
| Left mouse / right mouse | Fire or swing / aim |
| R | Reload. While dragging an item: rotate |
| B | Fire mode |
| V | Switch sight (ACOG Hybrid) |
| Mouse wheel | Scope zoom (Blue Steel, while aimed) |
| T (hold) | Attachment screen |
| L | Light / laser |
| N | Night vision |
| G | Throw grenade |
| Esc | Close inventory |

### Gamepad (partial, never tested)

| Button | Action |
|---|---|
| Sticks | Move, look (Roblox default) |
| L3 | Sprint |
| B | Crouch |
| X | Reload |
| Select | Inventory |
| R2 / L2 | Fire / aim |

Missing on gamepad: draw or holster weapons, prone, lean, hotbar 3–9, light, night vision, grenade, fire mode, sight switch, zoom, attachment screen, and any way to move items in the inventory without a mouse. The pickup prompt's default gamepad button is also X, which clashes with Reload.

### Phone (partial, never tested)

Exists: Roblox's default thumbstick and jump button; on-screen buttons made by ContextActionService for Run, Crouch, Prone, Reload, Mods (attachments) and Bag (inventory); the inventory accepts touch dragging.

Missing on phone: fire, aim, draw or holster weapons, lean, hotbar, light, night vision, grenade, fire mode, sight switch, zoom, right-click actions (use, split, unload), and a tap target for pickup. **The game cannot be played on a phone today.** Whether to support phones at launch is an open decision (section 12).

---

## 6. The look

**Art direction:** grounded military survival. Muted, slightly desaturated world. Blocky characters on purpose, wearing realistic DayZ-style gear. No cartoon colours, no default Roblox UI, no default Roblox health bar or backpack (both are switched off).

**UI style: survival-sim inventory.** Dark, flat, thin-edged panels with one amber accent. Every UI module takes colours and fonts from `Theme.luau`; do not invent new ones.

| Token | RGB | Used for |
|---|---|---|
| Panel | 18, 19, 17 (8% transparent) | Window backgrounds |
| PanelEdge | 58, 60, 52 | 1 px outlines |
| Cell | 26, 27, 24 | Grid cells |
| CellLine | 44, 46, 40 | Grid lines |
| Text | 222, 220, 208 | Main text |
| Muted | 150, 150, 138 | Labels |
| Faint | 80, 82, 74 | Disabled |
| Accent | 226, 168, 72 | Amber: key hints, progress, selection |
| Good / Bad | 90, 190, 100 / 200, 60, 50 | |
| Health | 196, 52, 46 | |
| Food | 214, 140, 60 | |
| Water | 70, 150, 215 | |
| Stamina | 225, 205, 90 | |
| Immunity | 80, 200, 90 | Must stay green |
| Warmth | 235, 120, 70 | |

Fonts: Oswald (headers, labels, in capitals), Gotham (body), Roboto Mono (numbers). Corners 2–4 px. Cells 44 px.

**HUD layout**
- Bottom left: stat bars, 260 px wide, 10 px tall, label left and number right. Order top to bottom: HEAT (snow only), IMMUNITY, STAMINA, WATER, FOOD, HEALTH. A bar under 20 pulses. Status chips sit above: HEALING, BLEEDING, BROKEN LEG, INFECTED, SICK, TOXIC AIR, COLD, WET n%.
- Bottom centre: 9-cell hotbar; gold outline on the held weapon.
- Bottom right: ammo "rounds / spare" in large type, gun name, fire mode and zoom above it.
- Centre: 3 px dot crosshair; 4-line spread crosshair with a gun; item-use bar below centre; pickup prompt (amber key box + text) right of centre; toast messages near the top.
- Inventory: equipment slots, grids for each container, Nearby panel; items are coloured tiles with names (no icons yet).

**Lighting and colour:** section 3.13. Desert is hot, hazy and warm-tinted. Snow is dim, foggy and blue. Night is near black.

---

## 7. Maps

A place states its map with the workspace attribute `Map` = `Desert` or `Snow`. That sets the camo pool, the lighting preset and whether the cold system runs.

| Map | Status | Description |
|---|---|---|
| Desert | **Not built** | Main map. Afghanistan-like: mountains, mud-brick villages, military outposts. No cold |
| Snowy Island | **Not built** | Small, cold island. Cold and wetness active. Has the Winter loot tier |
| Test map | Built, used for all testing | 700 × 700 greybox that builds itself (`DevMap`) whenever the place has no `LootSpawn` parts |

**What each kind of place is for**

| Place | Loot tier | Zombies | Purpose |
|---|---|---|---|
| Houses, villages | Civilian | Civilian | Start: food, water, clothes, small bags, knife |
| Clinics | Medical | Civilian | Meds |
| Police stations | Police | Cop | First guns, stab vests, basic optics |
| Factories | Industrial | Civilian | Gas masks, scrap, axes |
| Military bases, outposts | Military | Military (double Mega chance) | Rifles, armor, most attachments |
| Gang hideouts | Militia | Militia | Stealth and kevlar clothing, pistols, masks |
| Cabins and stores on Snow | Winter | Civilian | Warm clothing, tea |
| Toxic zones | SpecOps (inside only) | Any | End-game risk; needs a Gas Mask |

**Test map layout:** houses with each tier in the centre; armory table with every gun, attachment, magazine, ammo, grenade, flashlight and night vision at z = 60; wardrobe rack with all gear at z = 80; target dummies at 25 / 75 / 200 studs; toxic zone with 3 SpecOps crates at (70, 50); campfire at (−20, 40); a tower and a pond; zombie zones at the edges (Civilian ×8 at −170,−150; Cop ×6 at 170,−160; Military ×10 at 220,210; Militia ×7 at −220,170) waking at 130 studs; a guaranteed Mega Zombie zone at (−260, −280). Fixed test spawns refill in 5 s.

**Building a real map:** tag parts and set attributes as in sections 3.3, 3.12 and 3.14; neutral SpawnLocations; fires are parts tagged `HeatSource` (`Radius`, `Lit`). Once any `LootSpawn` exists the test map stops building.

---

## 8. Status

One Studio run has happened: 2026-12-12, test map, one player. Everything else is type-checked only.

**Built and seen working in Studio**
- Test map builds itself; HUD; walking
- Inventory opens (Tab / I); pickup from the Nearby panel; loading ammo into magazines
- Drawing the AK and shooting (25-stud dummy killed)
- Zombies spawn when the player comes near
- Fixed on that run: attachment screen crash on load, Tab swallowed by the Roblox player list, tooltip stuck after an item left the grid

**Built, not yet checked in Studio**
- Melee, reloads, fire modes, shotgun shell loading
- Attachment screen (after its fix), all scopes, lasers and lights
- Healing and item use, hotbar keys 3–9, stack splitting
- Crouch, prone, lean, sprint and stamina
- Night, night vision, flashlight
- Grenades
- Zombie attacks, hearing and search; Mega Zombie slam and rock throw
- Armor, bleeding, falls, infection, cold and wetness, toxic zones
- Hit flash and flinch, death screen, death drops, respawn
- Logout body, saving and loading, session lock
- Anything with two or more players (PvP hits, seeing other players' gear, stances and weapons)
- Gamepad and phone input

**Expected to need tuning:** rock throws, zombie sight, flinch strength, breathing sway, night darkness, first-person gun size.

**Built but waiting on assets**
- Gear shows as boxes until `GearModels` is in ReplicatedStorage
- Camos are flat colours until textures are uploaded and ids set in `Config.CamoTextures`
- Guns, scopes and attachments are built from parts in code (`GunModels`); no Blender gun models
- Ground items are plain blocks (no `ItemModels`)
- Every sound is missing: gunshots (`Config.WeaponSounds`), cough (`Config.Survival.CoughSoundId`), zombies, explosion, footsteps
- Inventory items have no icons

**Not built**
- Desert map, Snowy Island
- Airdrops
- Buildable fires, crafting; Matches, Scrap Metal and Binoculars do nothing
- Map-select menu and travel between the two places
- SMGs
- Zombie pathfinding around buildings
- Rain as weather (only the `Raining` attribute exists, set by hand)
- Proper phone and gamepad controls
- Main menu, settings, tutorial, kill feed, chat rules, anti-cheat beyond server validation, monetisation

---

## 9. Roadmap

Order to work in. Items 1–3 come from the project's own to-do list; the order after that is a recommendation the owner can change.

1. **Finish the first-run checklist.** Test every "not yet checked" line in section 8 on the test map, fix what breaks, tune the six items listed.
2. **Two-player test** in a Studio local server: PvP damage, armor, death drops, logout body.
3. **Assets in:** gear models imported, camo textures uploaded, core sounds (gunshots, zombie, footsteps, explosion, cough).
4. **Desert map** blockout with real loot spots, zombie zones, one toxic zone, spawn points. Then art pass.
5. **Zombie pathfinding** around buildings (needed as soon as real buildings exist).
6. **Gun and item models** from the modelling chat; item icons.
7. **Airdrops** (third SpecOps source).
8. **One compact SMG** for the secondary slot.
9. **Menu:** main menu, settings, map select.
10. **Snowy Island**, then travel between maps.
11. **Fires and crafting** (Matches, Scrap), Binoculars.
12. **Phone and gamepad** controls, if kept (section 12).

**Cut from launch:** not decided. Nothing has been formally cut. Suggested candidates, for the owner to confirm: Snowy Island and map travel, crafting and buildable fires, Binoculars, phone support, more than one SMG, a Blender Mega Zombie model. Until the owner confirms, treat these as "later", not "cut".

---

## 10. How to work

**The owner's eight rules**

> These are not written down anywhere in the project. Do not guess them.
> **Owner: paste your eight rules here before using this prompt.**
>
> 1.
> 2.
> 3.
> 4.
> 5.
> 6.
> 7.
> 8.

If this block is still empty when you read it, ask the owner for the eight rules before starting work.

**Standing rules that are recorded**
- **No Rojo and no installs.** The owner does not want to install or run anything. (The repo still contains `default.project.json` and a Setup note that describes Rojo. Ignore that route.)
- **Code goes straight into the owner's open Roblox Studio place** using the Studio tools of the chat. If you have no Studio tools, say so at once in one line; do not walk the owner through manual steps.
- **Keep the repo in step.** `src/` in the GitHub repo `thugmuncher/bbc` (branch `claude/kind-pasteur-3egqge`) mirrors the place: `src/shared` → ReplicatedStorage.Shared, `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts, `src/character` → StarterCharacterScripts. When you change a script in Studio, make the same change in the repo if you can reach it. No pull requests unless asked. No AI model names in code or files.
- **Numbers live in Config.** Every tunable goes in `Config.luau` (or `WeaponDefs`, `ItemDefs`, `LootTables` for their data). No magic numbers in services or controllers.
- **Update the vault every session.** The Obsidian vault in `vault/` is the source of truth for design. Any change to a rule or number gets written to the matching note in the same session, and to this Master Prompt if it changes what is said here. Update the status lists in section 8 when something is tested.
- **Server decides.** Validate and rate-limit every remote. Never trust client values.
- **Strict Luau**, one module per system, attributes for shared state as in section 3.1.
- **Be honest about testing.** Say "written, not tested" unless you ran it in Studio and saw it work.
- **The owner writes short, fast messages** with typos and several ideas at once, and wants things built, not discussed. Pick sensible defaults, say in one line what you picked, keep going. Ask only about the items in section 12.
- The owner's email and personal details are private.

---

## 11. Models

**You never model.** A separate chat makes every model in Blender; the owner imports the results into Studio. Your job is to (a) tell the owner exactly what you need and (b) write code that uses a model when it is present in ReplicatedStorage and falls back when it is not.

**When you need a model, give a request in this form:**
- Folder and exact name it must have in ReplicatedStorage
- Separate parts and their names (anything that moves, or has its own colour or material)
- Mount points: named points with positions, and which way is forward and up
- Scale and overall size in studs (1 Blender unit = 1 stud)
- Triangle budget
- What the code shows until it arrives

**Conventions already in the code**

| Kind | Where it must be | Fallback today |
|---|---|---|
| Worn gear | `ReplicatedStorage.GearModels`: MeshParts named exactly as the `m` field in `GearMeshData.luau` | A box of the right size and colour per piece |
| Ground / held item models | `ReplicatedStorage.ItemModels.<item id>`: a Model | A coloured block |
| Guns, scopes, attachments | Not loaded from models yet. `GunModels.build(id, kit)` builds them from parts | The part-built guns |

**Gear rules (full text in `docs/GEAR_MODEL_SPEC.md`)**
- Fits the blocky R15 body: Head 1.2³; UpperTorso 2 × 1.6 × 1; LowerTorso 2 × 0.4 × 1; upper arm 1 × 1.17 × 1; lower arm 1 × 1.05 × 1; hand 1 × 0.3 × 1; upper leg 1 × 1.22 × 1; lower leg 1 × 1.19 × 1; foot 1 × 0.3 × 1.
- Each piece is welded rigidly to one body part, so sleeves and legs are split at the joints.
- One mesh per colour zone. Roles: `Skin` (takes the camo), `Plain`, `Dark`, `Metal`, `Glass`, `Lens`, `Fur`, `Rubber`, `Leather`, `Sole`, `Bedroll`.
- `Skin` meshes use box-projected UVs, one texture repeat = 2.5 studs. No baked textures on them.
- Under about 1,500 triangles per mesh and 15,000 per full outfit.
- FBX, Y up, −Z forward, transforms applied.
- Night vision needs two versions: `NVG_Down` and `NVG_Up`. Backpacks sit 0.56 studs behind the torso centre; the game pushes them out over vests.
- Drop-in replacement = keep the existing mesh names and rough sizes. A new layout needs the per-piece list (mesh, body part, role, offset) so `GearMeshData` can be rebuilt.
- Item ids needing gear models: Shemagh, Beanie, RiotHelmet, TacticalHelmet, MilitaryHelmet, AssaultHelmet, SpecOpsHelmet, NVG_Down, NVG_Up, GasMask, Bandana, SkiMask, TShirt, Hoodie, Jacket, Parka, Raincoat, ThiefTop, KevlarCoat, TacticalShirt, MilitaryShirt, AssaultJacket, PatrolJacket, Jeans, CargoPants, SnowPants, ThiefPants, KevlarPants, MilitaryPants, PatrolPants, TacticalVest, AssaultVest, StabVest, CivilianVest, MilitaryVest, SpecOpsVest, SchoolBag, DuffleBag, HikingBag, AssaultBag, ALICEPack, Rucksack.

**Gun models (code not written yet; this is the contract to build to)**
- Gun space: origin = right hand on the pistol grip, −Z = forward along the barrel, +Y = up.
- The code needs these points for each gun (today they are the `Info` returned by `GunModels.build`): `eye` (camera position when aimed), `muzzle`, `leftHand`, and slot points `Optic`, `Grip`, `Muzzle`, `Mag`, `Tactical`. Optics also need `lens` centre and `lensRadius`, and for the ACOG Hybrid an `eyeAlt`.
- Ask for them as named Attachments inside the model. Separate parts: magazine, bolt or slide, and anything that moves.
- When you add the loader: look for `ReplicatedStorage.GunModels.<weapon id>` (and `.<attachment id>`), read the points from its Attachments, and fall back to the part-built model when it is missing.
- Needed: Pistol, Shotgun, AKRifle, MarksmanRifle, BoltRifle, Knife, Axe; the 14 attachments in section 4.3; the 4 magazines; FragGrenade.

---

## 12. Open decisions (the owner's to make)

Do not settle these yourself. Ask, or build the smallest thing that keeps both options open.

1. **The eight rules** (section 10) need to be written in.
2. **Name spelling:** "Un-Infected" or "Uninfected" in the game title, UI and place name.
3. **Launch scope:** what is cut (section 9), and whether launch is Desert only.
4. **Phone and gamepad:** support at launch, later, or never. This changes how much UI work is needed.
5. **Desert map:** size, number and names of locations, where the toxic zones and bases go.
6. **Airdrops:** how often, how they are announced, what they contain beyond the SpecOps table.
7. **Travel between maps:** menu choice at join, an in-world exit, or separate games.
8. **Respawn:** where you respawn, and any timer or penalty.
9. **Night:** how dark it finally is, and whether the 40 / 15 minute split stays.
10. **Tuning after testing:** zombie sight and damage, Mega Zombie rocks, flinch, sway, first-person gun size.
11. **Armor at zero durability:** currently gives nothing. Keep, or leave a minimum, and whether armor can be repaired.
12. **Infection:** stays curable with Antibiotics and Vaccine (current default), or harsher.
13. **Fire Axe in the secondary slot** (current default) or primary only. Which SMG is added first.
14. **Private or team features:** groups, friendly fire, safe zones, private servers.
15. **Monetisation:** none exists. Cosmetic only, or nothing.
16. **Zombie numbers:** 80 per server and groups of 6–15 are untested for performance with 24 players.
17. **Sounds and music:** source and style.
18. **Item icons:** rendered from the models, drawn, or keep coloured tiles.
