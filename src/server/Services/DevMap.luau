--!strict
-- A throwaway greybox test area, built only when the place has no real map
-- yet (no parts tagged "LootSpawn"). It lets you test every core mechanic in
-- an empty baseplate right after syncing:
--   * houses with roofs (indoors), shelves with loot of every tier
--   * a toxic zone (green fog) for immunity, a campfire for heat
--   * a tower for fall damage, a pond for getting wet
-- Delete this module's call in Main once the real maps exist.

local CollectionService = game:GetService("CollectionService")

local DevMap = {}

local folder: Folder

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

local function lootSpawn(pos: Vector3, tier: string)
	local p = part({ Name = "LootSpawn_" .. tier, Size = Vector3.new(1, 1, 1), Position = pos })
	p:SetAttribute("Tier", tier)
	CollectionService:AddTag(p, "LootSpawn")
end

-- A simple room with a door gap and a roof. Loot spawns on the floor inside.
local function house(origin: Vector3, size: Vector3, color: Color3, material: Enum.Material, tier: string, lootCount: number)
	local wall = 1
	local h = size.Y
	local function w(pos: Vector3, sz: Vector3)
		part({ Size = sz, Position = origin + pos, Color = color, Material = material })
	end
	-- back, left, right walls
	w(Vector3.new(0, h / 2, -size.Z / 2), Vector3.new(size.X, h, wall))
	w(Vector3.new(-size.X / 2, h / 2, 0), Vector3.new(wall, h, size.Z))
	w(Vector3.new(size.X / 2, h / 2, 0), Vector3.new(wall, h, size.Z))
	-- front wall with a 5 stud door gap
	local side = (size.X - 5) / 2
	w(Vector3.new(-(5 / 2 + side / 2), h / 2, size.Z / 2), Vector3.new(side, h, wall))
	w(Vector3.new(5 / 2 + side / 2, h / 2, size.Z / 2), Vector3.new(side, h, wall))
	w(Vector3.new(0, h - 1, size.Z / 2), Vector3.new(5, 2, wall))
	-- roof
	w(Vector3.new(0, h + 0.5, 0), Vector3.new(size.X + 2, 1, size.Z + 2))
	for i = 1, lootCount do
		local x = (i / (lootCount + 1) - 0.5) * (size.X - 4)
		lootSpawn(origin + Vector3.new(x, 0.6, -size.Z / 2 + 2.5), tier)
	end
end

function DevMap.buildIfEmpty(mapName: string)
	if #CollectionService:GetTagged("LootSpawn") > 0 or workspace:FindFirstChild("DevMap") then
		return
	end
	folder = Instance.new("Folder")
	folder.Name = "DevMap"
	folder.Parent = workspace

	local snow = mapName == "Snow"
	local groundColor = snow and Color3.fromRGB(225, 230, 235) or Color3.fromRGB(196, 168, 120)
	local groundMat = snow and Enum.Material.Snow or Enum.Material.Sand
	local wallColor = snow and Color3.fromRGB(120, 110, 100) or Color3.fromRGB(178, 140, 100)
	local wallMat = snow and Enum.Material.WoodPlanks or Enum.Material.Concrete

	-- Ground (removes the default baseplate look)
	local base = workspace:FindFirstChild("Baseplate")
	if base and base:IsA("BasePart") then
		base.Transparency = 1
		base.CanCollide = false
		local tex = base:FindFirstChildOfClass("Texture")
		if tex then
			tex:Destroy()
		end
	end
	part({ Name = "Ground", Size = Vector3.new(400, 2, 400), Position = Vector3.new(0, -1, 0), Color = groundColor, Material = groundMat })

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Anchored = true
	spawnLoc.Size = Vector3.new(6, 1, 6)
	spawnLoc.Position = Vector3.new(0, 0.5, 30)
	spawnLoc.Transparency = 1
	spawnLoc.CanCollide = false
	spawnLoc.Neutral = true
	spawnLoc.Duration = 0
	spawnLoc.Parent = folder
	local oldSpawn = workspace:FindFirstChild("SpawnLocation")
	if oldSpawn and oldSpawn ~= spawnLoc then
		oldSpawn:Destroy()
	end

	-- Houses: one per loot tier
	house(Vector3.new(-40, 0, 0), Vector3.new(20, 10, 16), wallColor, wallMat, "Civilian", 4)
	house(Vector3.new(-12, 0, -10), Vector3.new(16, 10, 14), Color3.fromRGB(220, 220, 215), Enum.Material.Plaster, "Medical", 3)
	house(Vector3.new(14, 0, -10), Vector3.new(18, 10, 14), Color3.fromRGB(70, 80, 110), Enum.Material.Concrete, "Police", 3)
	house(Vector3.new(42, 0, 0), Vector3.new(22, 11, 18), Color3.fromRGB(90, 95, 70), Enum.Material.Metal, "Military", 5)
	house(Vector3.new(0, 0, -45), Vector3.new(24, 12, 16), Color3.fromRGB(110, 105, 100), Enum.Material.CorrodedMetal, "Industrial", 3)
	if snow then
		house(Vector3.new(-40, 0, -40), Vector3.new(16, 10, 14), Color3.fromRGB(100, 70, 50), Enum.Material.WoodPlanks, "Winter", 4)
	end

	-- Toxic zone (gas masks drop in Military and Industrial buildings)
	local toxic = part({
		Name = "ToxicZone",
		Size = Vector3.new(30, 14, 30),
		Position = Vector3.new(70, 7, 50),
		Color = Color3.fromRGB(110, 200, 60),
		Material = Enum.Material.ForceField,
		Transparency = 0.6,
		CanCollide = false,
		CanQuery = false,
	})
	CollectionService:AddTag(toxic, "ToxicZone")

	-- Campfire
	local fire = part({
		Name = "Campfire",
		Size = Vector3.new(3, 0.6, 3),
		Position = Vector3.new(-20, 0.3, 40),
		Color = Color3.fromRGB(60, 40, 30),
		Material = Enum.Material.Wood,
	})
	Instance.new("Fire", fire).Size = 5
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 160, 80)
	light.Range = 16
	light.Brightness = 2
	light.Parent = fire
	fire:SetAttribute("Radius", 12)
	CollectionService:AddTag(fire, "HeatSource")

	-- Fall-damage tower with stairs of blocks
	for i = 0, 9 do
		part({
			Name = "Step",
			Size = Vector3.new(6, 1, 4),
			Position = Vector3.new(-70, 2 + i * 4, 40 + (i % 2) * 6),
			Color = Color3.fromRGB(90, 90, 90),
			Material = Enum.Material.Concrete,
		})
	end

	-- Pond (terrain water sitting on the ground; it doesn't flow in Roblox)
	workspace.Terrain:FillBlock(CFrame.new(20, 3, 60), Vector3.new(24, 6, 24), Enum.Material.Water)
end

return DevMap
