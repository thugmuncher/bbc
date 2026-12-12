# Missing Assets and To Do

## You need to do in Studio
- [ ] Import `GearModels.fbx` into ReplicatedStorage as `GearModels` (until then gear is boxes)
- [ ] Upload camo PNGs, paste ids into `Config.CamoTextures` (until then camo is a flat colour)

## Missing sounds (all silent now)
- [ ] Gunshots (`Config.WeaponSounds`)
- [ ] Cough (`Config.Survival.CoughSoundId`)
- [ ] Zombie sounds, explosion, footsteps

## Not built yet
- [ ] Real maps ([[Desert Map]], [[Snowy Island]])
- [ ] Airdrops
- [ ] Buildable fires, crafting (Matches, Scrap), Binoculars
- [ ] Map-select menu
- [ ] SMGs
- [ ] Zombie pathfinding around buildings
- [ ] Proper Blender models for guns and the [[Mega Zombie]]

## Playtest status
First Studio run on 2026-12-12 (test map, solo). Working: test map builds, HUD, walking, inventory (Tab / I), picking up from the Nearby panel, loading ammo, drawing the AK, shooting (25-stud dummy killed), zombies spawning near the player.
Fixed on that run: attachment screen crashed on load (missing Tactical label), Tab was swallowed by Roblox's player list, tooltip stuck after an item left the grid.
Not yet checked: melee, reloads, attachments screen, scopes, healing, stances, night, NVG, grenades, mega zombie, zombie attacks, death and respawn.
Likely to need tuning: rock throws, zombie sight, flinch strength, breathing sway, night darkness, first-person gun size.

See [[Roadmap]].
