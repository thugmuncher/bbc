# Saving

- Saved per player: equipment, pockets, everything inside containers, stats and conditions, position per map, [[Hotbar]] bindings.
- Autosave every 120 seconds, on leave and on server shutdown.
- **Session lock** stops the same data loading on two servers at once (a lock older than 90s is treated as stale).
- Old item ids are migrated automatically (e.g. Plate Carrier → Military Vest); unknown items are dropped from the save.
- In Studio, saving needs "Enable Studio Access to API Services" ([[Setup]]).

Store name: `PlayerData_v1`.
