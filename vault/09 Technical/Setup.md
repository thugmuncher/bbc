# Setup

1. Install Rokit, run `rokit install` (gets Rojo 7.4.4).
2. Install the Rojo plugin in Roblox Studio.
3. `rojo serve`, open a Baseplate place, click **Connect**.
4. Set the avatar type to **R15** (Game Settings → Avatar).
5. For saving in Studio: Game Settings → Security → Enable Studio Access to API Services.
6. **Gear models:** import `assets/models/GearModels.fbx` with the 3D Importer, put it in ReplicatedStorage, name it `GearModels`.
7. **Camos:** upload the PNGs in `assets/camo/`, paste the ids into `Config.CamoTextures`.
8. Press Play. The [[Test Map]] builds itself.

Test the snow rules: Workspace attribute `Map` = `Snow`. Rain: `Raining` = true.

More: [[Missing Assets and To Do]], [[Code Map]].
