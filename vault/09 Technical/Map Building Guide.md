# Map Building Guide

Tag parts in Studio (Tag Editor) and set attributes.

| Thing | How |
|---|---|
| Loot spot | Part tagged `LootSpawn`, string attribute `Tier` ([[Loot Tiers]]). Optional `Skin` for a fixed camo |
| Toxic zone | Part tagged `ToxicZone` (its box is the zone) |
| Fire / heat | Part tagged `HeatSource`, optional `Radius` (default 12) |
| Zombie group | Part tagged `ZombieZone`; `Variant` = Civilian, Cop, Military or Militia. Optional `Count`, `Radius` (40), `MegaChance`, `ActivateDistance` (220) |
| Spawn points | Neutral SpawnLocations |
| Item 3D models | A Model named after the item id in `ReplicatedStorage/ItemModels` |
| Which map | Workspace attribute `Map` = `Desert` or `Snow` |

Once a place has any `LootSpawn`, the [[Test Map]] stops building.

Guidance: military zombie zones at bases (double mega chance), cop zones at stations, militia at hideouts. Spec ops loot spawns only inside [[Toxic Zones]].
