# Dust & Frost (working title)

A first-person PvP survival game for Roblox with an Unturned-style grid inventory.
See [docs/SPEC.md](docs/SPEC.md) for the design.

## Setup
1. Install [Rokit](https://github.com/rojo-rbx/rokit), then run `rokit install` in this folder (gets Rojo 7.4.4).
2. Install the Rojo plugin in Roblox Studio.
3. Run `rojo serve`, open a **Baseplate** place in Studio and click **Connect** in the Rojo plugin.
4. Press Play. On an empty place a greybox **test map** builds itself, with loot of every tier,
   a toxic zone, a campfire, a tower (fall damage), a pond, an **armory table** with every
   gun, scope, grip, suppressor, magazine and ammo type, and target dummies at 25/75/200 studs.
   Set the game's avatar type to **R15** (Game Settings → Avatar) for the crouch/prone animations.
5. For saving to work in Studio: Game Settings → Security → **Enable Studio Access to API Services**.
6. **Gear models** (helmets, vests, packs, clothing): in Studio, use 3D Importer (Avatar → Import 3D,
   or File → Import 3D) on `assets/models/GearModels.fbx`. Put the imported model in
   **ReplicatedStorage** and name it `GearModels` (the MeshParts inside keep their names, e.g.
   `ShellTorso`). Until then gear shows as plain boxes of the right size and colour.
   The models are generated: edit `tools/blender/gear_models.py` and run it with Blender's Python
   (`python tools/blender/gear_models.py` with the `bpy` package) to rebuild the FBX and
   `src/shared/GearMeshData.luau`.
7. **Camo patterns**: upload each PNG in `assets/camo/` (Creator Hub → Development Items → Decals)
   and paste the image ids into `Config.CamoTextures`. Until then camo items use a flat colour.
   `tools/make_camo.py` regenerates the PNGs.

The test map also has zombie groups at its edges (civilian, cop, military, militia, and a
mega zombie in the far south-west corner), a wardrobe rack at z=80 with every piece of gear,
and spec ops crates in the toxic zone.

Test the Snowy Island rules: select **Workspace**, add the attribute `Map` = `Snow` (string).
Add `Raining` = `true` (boolean) to test rain.

## Controls
| Key | Action |
|---|---|
| Tab / I | Inventory |
| Drag | Move items between grids, gear slots and the Nearby panel |
| R while dragging | Rotate |
| Right-click | Use / wear / take off / pick up |
| Shift + Right-click | Split a stack |
| Drag outside the panels | Drop |
| F | Pick up the item you're looking at |
| Shift | Sprint |
| C / Z | Crouch / prone (toggle). Space gets you back up |
| Q / E (hold) | Lean left / right |
| 1 / 2 | Draw primary / secondary (press again to holster). Primary takes any weapon; secondary only pistols and melee |
| 3–9 | Hotbar: use what's on that key (meds, food, grenade, flashlight, night vision) |
| 3–9 over an item (inventory open) | Put that item on the key (same key again takes it off) |
| Left / right mouse | Fire (or swing) / aim down sights |
| R | Reload (swaps in your fullest magazine) |
| B | Fire mode (AK: auto / semi) |
| V | Switch sight (ACOG hybrid: scope ↔ red dot) |
| Mouse wheel | Zoom while aiming (Blue Steel 4–8x) |
| T (hold) | Attachment screen: click a slot, pick a part |
| Drag ammo onto a magazine | Load it (or right-click the ammo) |
| Shift (hold) while aiming and still | Hold your breath: steadies the sway for a few seconds |
| L | Gun light / laser (cycles light, laser, both, off) or your clip-on flashlight |
| N | Flip your helmet's night vision down / up |
| G | Throw a frag grenade |
| Drag night vision onto a helmet | Mount it (spec ops helmet). Ctrl + right-click the helmet takes it off |

## Building real maps
| Thing | How |
|---|---|
| Loot spot | Part tagged `LootSpawn` with string attribute `Tier` (Civilian, Medical, Police, Military, Industrial, Winter) |
| Toxic zone | Part tagged `ToxicZone` (its box is the zone) |
| Fire / heat | Part tagged `HeatSource`, optional number attribute `Radius` (default 12) |
| Spawn points | SpawnLocations (Neutral) |
| Zombie group | Part tagged `ZombieZone`: string `Variant` (Civilian, Cop, Military, Militia); optional numbers `Count` (default 6–15), `Radius` (40), `MegaChance` (5%, 10% military), `ActivateDistance` (220). Zombies only exist while a player is near |
| Loot spot with a fixed camo | Add string attribute `Skin` (e.g. `SnowWoodland`) to the `LootSpawn` |
| Item 3D models | Put a Model named after the item id (e.g. `CannedBeans`) with a PrimaryPart in `ReplicatedStorage/ItemModels` |

Once a place has any `LootSpawn`, the test map no longer builds.

**Sounds:** gunshots and the cough are silent until you paste sound ids into
`Config.WeaponSounds` / `Config.Survival.CoughSoundId`.

## Code layout
```
src/shared/   Config (all numbers), ItemDefs, WeaponDefs (gun/attachment/armor stats),
              GunModels (3D guns + scopes), LootTables, InventoryGrid (grid math), Remotes
              Skins (camos/colours), GearMeshData (generated gear placement)
src/server/   Main (player lifecycle) + Services: PlayerData, InventoryService, GroundItems,
              LootService, SurvivalService, StanceService, WeaponService, Armor, GearService,
              ZombieService, Explosives, CombatLogService, LightingSetup (day/night), DevMap
src/client/   Main + Controllers: InventoryUI, HUD, Effects, Movement, Stance, CharacterPoser
              (procedural walk/run + zombie animation), UseAnimations, WeaponController,
              ThirdPersonWeapons, AttachmentUI, TacticalLights, NightVision, DeathScreen, Theme
tools/        blender/gear_models.py (gear meshes), make_camo.py (camo textures)
```
