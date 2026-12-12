# Handoff: Uninfected (formerly "Dust & Frost")

Give this file to the next chat. It says what the project is, where things stand, and how to keep working.

## What this is
A first-person PvP survival game for Roblox with an Unturned-style grid inventory.
Repo: `thugmuncher/bbc`. All work is on branch **`claude/kind-pasteur-3egqge`** (not merged to main, no PR opened).

Read first:
- `vault/Home.md`: Obsidian vault with everything about the game (55 notes, numbers taken from the code)
- `docs/SPEC.md`: design decisions
- `README.md`: setup, controls, map-building tags

## Working rules
- Develop, commit and push on `claude/kind-pasteur-3egqge`. No pull request unless the user asks.
- End commit messages with the attribution lines the session gives you. Never put model names in code or files.
- The user's email is private.
- The user writes short, typo-heavy messages, often several ideas at once, and wants things built rather than discussed. Pick sensible defaults, say what you picked, and keep going.
- Report honestly: only part of the game has been playtested in Studio (see vault note Missing Assets and To Do).

## State of the game (all built, type-checked, pushed)
| Area | Status |
|---|---|
| Grid inventory, loot spawns and tiers, ground items | Done |
| Survival: health, bleeding, hunger, thirst, stamina, immunity/infection, heat on snow map | Done |
| Healing with timed animations, death drops, death screen, 30s logout body, saving | Done |
| Stances (crouch, prone, lean) | Done |
| Guns (pistol, shotgun, AK, marksman, bolt), knife, axe, magazines, armor, attachments (hold T), 3D scopes | Done |
| Camos by map, patrol camos, new clothing/vests/helmets/backpacks | Done |
| 3D gear generated in Blender, blocky R15 characters | Done |
| Procedural walk/run, Tarkov-like weapon feel, lasers and lights | Done |
| Day/night (40/15 min), night vision | Done |
| Zombies (spawn only near players, 4 variants), mega zombie (rock throw, slam), frag grenades | Done |
| Hotbar (1 any weapon, 2 small weapons, 3–9 any item), hit flash and flinch | Done |
| Obsidian vault | Done |

## Not done / known gaps
- **First Studio run done (2026-12-12):** walk, inventory, loot, AK shooting and zombie spawning work on the test map. Most other systems still unchecked; expect bugs and tuning (rock throws, zombie sight, flinch, sway, night darkness).
- Code is put into the user's open Studio place directly with the Studio tools (no Rojo; the user does not want it). Keep `src/` and the place in step.
- User still has to: import `assets/models/GearModels.fbx` into ReplicatedStorage as `GearModels` (gear is boxes until then); upload `assets/camo/*.png` and paste ids into `Config.CamoTextures`.
- No sounds at all (gunshots, cough, zombies, explosions): ids are empty in Config.
- Real maps (Desert, Snowy Island) not built; only the self-building test map (`DevMap`).
- Airdrops, buildable fires, crafting (Matches, Scrap), Binoculars, map-select menu: not built.
- No SMGs yet (offered: a compact one for the secondary slot and a full-size one).
- Zombies walk straight at targets and hop when stuck; no pathfinding.
- Gun models are part-built in code (`GunModels.luau`); the mega zombie body is blocks. The user now has a `roblox-military-gear-modeling` skill that should be used for better gun and gear models.
- The vault is a snapshot: update it when the game changes.

## How the code is laid out
```
src/shared/   Config (all numbers), ItemDefs, WeaponDefs, LootTables, Skins,
              InventoryGrid, GunModels, GearMeshData (generated), Remotes
src/server/   Main + Services: PlayerData, InventoryService, GroundItems, LootService,
              SurvivalService, StanceService, WeaponService, Armor, GearService,
              ZombieService, Explosives, CombatLogService, LightingSetup, DevMap
src/client/   Main + Controllers: InventoryUI, Hotbar, HUD, Effects, Movement, Stance,
              CharacterPoser, UseAnimations, WeaponController, ThirdPersonWeapons,
              AttachmentUI, TacticalLights, NightVision, DeathScreen, Theme
tools/        blender/gear_models.py, make_camo.py
assets/       camo/*.png, models/GearModels.fbx, models/previews/gear_sheet.png
vault/        Obsidian vault
```
Conventions: strict Luau; server is the authority and validates every remote; shared state goes through character/player attributes (e.g. `Weapon`, `WeaponKit`, `GunLight`, `Light`, `NVG`, `Stance`, `Lean`, `Gait`) and workspace attributes (`Map`, `Night`, `Cold`); animation is procedural via `Motor6D.Transform` in `CharacterPoser`.

## Tooling (must be reinstalled in a new session; the old scratch folder is gone)
- **Rojo 7.4.4** (`rokit.toml`) and **luau-lsp** with Roblox `globalTypes.d.luau` for type checking:
  `rojo sourcemap default.project.json -o sourcemap.json` then
  `luau-lsp analyze --definitions=@roblox=globalTypes.d.luau --sourcemap=sourcemap.json --platform=roblox src`
- Known harmless warnings: `HUD.luau` (~265, `..` on unknown type), `InventoryUI.luau` (~884, InputObject comparison), `Main.server.luau` deprecated `LoadCharacterWithHumanoidDescription` fallback.
- **Blender** as the `bpy` pip package in a Python venv (import `bpy` before `bmesh`). No GPU: render previews with Cycles on CPU.
  `GEAR_RENDER_DIR=<dir> python tools/blender/gear_models.py` rebuilds the FBX and `GearMeshData.luau`.
- `python tools/make_camo.py` regenerates camo textures.

## Good next steps
1. Help the user get it running in Studio and fix what breaks.
2. Sounds.
3. SMGs, airdrops.
4. Real gun and gear models with the military gear modelling skill.
5. Build the Desert map.
