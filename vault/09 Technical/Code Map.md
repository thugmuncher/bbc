# Code Map

Rojo project, strict Luau. The server decides everything that matters; clients only send requests.

## src/shared
| File | What |
|---|---|
| Config | Every tunable number ([[Config Reference]]) |
| ItemDefs | Every item: name, size, slot, grid, warmth, skins |
| WeaponDefs | Gun, melee, attachment, magazine and armor stats |
| LootTables | [[Loot Tiers]] and zombie drops |
| Skins | [[Camos and Skins]] |
| InventoryGrid | Grid math |
| GunModels | 3D guns, scopes, attachments built from parts |
| GearMeshData | Generated gear placement ([[Gear Models]]) |
| Remotes | Network events |

## src/server/Services
| Service | What |
|---|---|
| PlayerData | [[Saving]], item creation |
| InventoryService | All inventory actions, hotbar, mounts |
| GroundItems | Items lying in the world |
| LootService | Loot spawns and drops |
| SurvivalService | Stats, conditions, item effects |
| StanceService | Crouch, prone, lean |
| WeaponService | Shooting, hits, reloads, attachments |
| Armor | Damage reduction |
| GearService | Puts 3D gear on characters |
| ZombieService | [[Zombies]], [[Mega Zombie]] |
| Explosives | [[Grenades]] |
| CombatLogService | Logout bodies |
| LightingSetup | Lighting, [[Day and Night]] |
| DevMap | [[Test Map]] |

## src/client/Controllers
InventoryUI, Hotbar, HUD, Effects, Movement, Stance, CharacterPoser, UseAnimations, WeaponController, ThirdPersonWeapons, AttachmentUI, TacticalLights, NightVision, DeathScreen, Theme.

## tools
`blender/gear_models.py`, `make_camo.py`.
