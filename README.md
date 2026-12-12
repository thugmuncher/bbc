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
| 1 / 2 | Draw primary / secondary (press again to holster) |
| Left / right mouse | Fire (or swing) / aim down sights |
| R | Reload (swaps in your fullest magazine) |
| B | Fire mode (AK: auto / semi) |
| V | Switch sight (ACOG hybrid: scope ↔ red dot) |
| Mouse wheel | Zoom while aiming (Blue Steel 4–8x) |
| T (hold) | Attachment screen: click a slot, pick a part |
| Drag ammo onto a magazine | Load it (or right-click the ammo) |

## Building real maps
| Thing | How |
|---|---|
| Loot spot | Part tagged `LootSpawn` with string attribute `Tier` (Civilian, Medical, Police, Military, Industrial, Winter) |
| Toxic zone | Part tagged `ToxicZone` (its box is the zone) |
| Fire / heat | Part tagged `HeatSource`, optional number attribute `Radius` (default 12) |
| Spawn points | SpawnLocations (Neutral) |
| Item 3D models | Put a Model named after the item id (e.g. `CannedBeans`) with a PrimaryPart in `ReplicatedStorage/ItemModels` |

Once a place has any `LootSpawn`, the test map no longer builds.

**Sounds:** gunshots and the cough are silent until you paste sound ids into
`Config.WeaponSounds` / `Config.Survival.CoughSoundId`.

## Code layout
```
src/shared/   Config (all numbers), ItemDefs, WeaponDefs (gun/attachment/armor stats),
              GunModels (3D guns + scopes), LootTables, InventoryGrid (grid math), Remotes
src/server/   Main (player lifecycle) + Services: PlayerData, InventoryService, GroundItems,
              LootService, SurvivalService, StanceService, WeaponService, CombatLogService,
              LightingSetup, DevMap
src/client/   Main + Controllers: InventoryUI, HUD, Effects, Movement, Stance, CharacterPoser,
              UseAnimations, WeaponController, ThirdPersonWeapons, AttachmentUI, DeathScreen, Theme
```
