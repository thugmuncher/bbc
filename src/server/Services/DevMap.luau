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
	part({ Name = "Ground", Size = Vector3.new(700, 2, 700), Position = Vector3.new(0, -1, 0), Color = groundColor, Material = groundMat })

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

	-- Armory table: one of every weapon, attachment, magazine and ammo type,
	-- refilling, so every gun mechanic can be tested right away.
	part({ Name = "ArmoryTable", Size = Vector3.new(40, 3, 6), Position = Vector3.new(0, 1.5, 62), Color = Color3.fromRGB(80, 70, 55), Material = Enum.Material.WoodPlanks })
	local armory: { { any } } = {
		{ "AKRifle", 1 }, { "MarksmanRifle", 1 }, { "BoltRifle", 1 }, { "Shotgun", 1 }, { "Pistol", 1 },
		{ "Knife", 1 }, { "Axe", 1 },
		{ "AKMag", 1 }, { "AKMag", 1 }, { "DMRMag", 1 }, { "SniperMag", 1 }, { "PistolMag", 1 },
		{ "Ammo762", 30 }, { "Ammo762", 30 }, { "Ammo308", 20 }, { "Ammo9mm", 30 }, { "Shells12g", 12 },
		{ "CombatOptic", 1 }, { "Holographic", 1 }, { "ACOG", 1 }, { "ACOGHybrid", 1 }, { "PSO1", 1 }, { "BlueSteel", 1 },
		{ "VerticalGrip", 1 }, { "HorizontalGrip", 1 }, { "MobilityGrip", 1 },
		{ "Suppressor", 1 }, { "SpecializedSuppressor", 1 },
		{ "Laser", 1 }, { "TacticalLight", 1 }, { "LaserLight", 1 },
		{ "FragGrenade", 3 }, { "Flashlight", 1 }, { "NightVision", 1 },
		{ "Bandage", 3 }, { "Rag", 3 }, { "Medkit", 1 },
	}
	local function rack(list: { { any } }, origin: Vector3, tableName: string)
		local rows = math.ceil(#list / 12)
		part({ Name = tableName, Size = Vector3.new(40, 3, 2 + rows * 2), Position = origin + Vector3.new(0, 1.5, rows - 1),
			Color = Color3.fromRGB(80, 70, 55), Material = Enum.Material.WoodPlanks })
		for i, entry in list do
			local col = (i - 1) % 12
			local row = math.floor((i - 1) / 12)
			local p = part({
				Name = tableName .. "_" .. entry[1],
				Size = Vector3.new(1, 1, 1),
				Position = origin + Vector3.new(-18 + col * 3.3, 3.6, row * 2),
			})
			p:SetAttribute("Tier", "Military")
			p:SetAttribute("Item", entry[1])
			p:SetAttribute("Amount", entry[2])
			CollectionService:AddTag(p, "LootSpawn")
		end
	end
	rack(armory, Vector3.new(0, 0, 60), "ArmoryTable")
	-- Wardrobe: every piece of clothing and armor (camo rolled for this map).
	local wardrobe: { { any } } = {}
	for _, id in {
		"RiotHelmet", "TacticalHelmet", "MilitaryHelmet", "AssaultHelmet", "SpecOpsHelmet", "Beanie", "Shemagh",
		"GasMask", "Bandana", "SkiMask",
		"TShirt", "Hoodie", "Jacket", "Parka", "Raincoat", "ThiefTop", "KevlarCoat",
		"TacticalShirt", "MilitaryShirt", "AssaultJacket", "PatrolJacket",
		"Jeans", "CargoPants", "SnowPants", "ThiefPants", "KevlarPants", "MilitaryPants", "PatrolPants",
		"TacticalVest", "AssaultVest", "StabVest", "CivilianVest", "MilitaryVest", "SpecOpsVest",
		"SchoolBag", "DuffleBag", "HikingBag", "AssaultBag", "ALICEPack", "Rucksack",
	} do
		local entry: { any } = { id, 1 }
		table.insert(wardrobe, entry)
	end
	rack(wardrobe, Vector3.new(0, 0, 80), "Wardrobe")
	-- Shooting targets: dummies at 25, 75 and 200 studs (respawn 3s after dying)
	local function spawnDummy(pos: Vector3, name: string)
		local dummy = Instance.new("Model")
		dummy.Name = name
		local torso = part({ Name = "UpperTorso", Size = Vector3.new(2, 2, 1), Position = pos, Color = Color3.fromRGB(150, 140, 120) })
		local head = part({ Name = "Head", Size = Vector3.new(1.2, 1.2, 1.2), Position = pos + Vector3.new(0, 1.6, 0), Color = Color3.fromRGB(150, 140, 120) })
		local legs = part({ Name = "LowerTorso", Size = Vector3.new(2, 2.5, 1), Position = pos - Vector3.new(0, 2.25, 0), Color = Color3.fromRGB(120, 110, 95) })
		torso.Parent, head.Parent, legs.Parent = dummy, dummy, dummy
		local hum = Instance.new("Humanoid")
		hum.RequiresNeck = false
		hum.BreakJointsOnDeath = false
		hum.Parent = dummy
		dummy.PrimaryPart = torso
		dummy.Parent = folder
		hum.Died:Once(function()
			task.delay(3, function()
				dummy:Destroy()
				spawnDummy(pos, name)
			end)
		end)
	end
	for i, dist in { 25, 75, 200 } do
		spawnDummy(Vector3.new(-10 + i * 6, 3.5, 62 + dist), "TargetDummy" .. dist)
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
	-- Spec ops loot sits inside toxic zones: bring a gas mask.
	for i = 0, 2 do
		local crate = part({ Name = "SpecOpsCrate", Size = Vector3.new(3, 2, 2), Position = Vector3.new(62 + i * 8, 1, 50),
			Color = Color3.fromRGB(50, 55, 45), Material = Enum.Material.Metal })
		local spot = part({ Name = "SpecOpsLoot", Size = Vector3.new(1, 1, 1), Position = crate.Position + Vector3.new(0, 1.5, 0) })
		spot:SetAttribute("Tier", "SpecOps")
		CollectionService:AddTag(spot, "LootSpawn")
	end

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
	-- Zombie groups around the edges (walk up to them to wake them).
	local function zombieZone(name: string, pos: Vector3, variant: string, count: number, megaChance: number?)
		local z = part({ Name = "ZombieZone_" .. name, Size = Vector3.new(4, 1, 4), Position = pos, Transparency = 1, CanCollide = false })
		z:SetAttribute("Variant", variant)
		z:SetAttribute("Count", count)
		z:SetAttribute("Radius", 25)
		z:SetAttribute("ActivateDistance", 130)
		if megaChance then
			z:SetAttribute("MegaChance", megaChance)
		end
		CollectionService:AddTag(z, "ZombieZone")
	end
	zombieZone("Civilian", Vector3.new(-170, 1, -150), "Civilian", 8)
	zombieZone("Cop", Vector3.new(170, 1, -160), "Cop", 6)
	zombieZone("Military", Vector3.new(220, 1, 210), "Military", 10)
	zombieZone("Militia", Vector3.new(-220, 1, 170), "Militia", 7)
	zombieZone("Mega", Vector3.new(-260, 1, -280), "Military", 3, 1) -- always has a mega zombie

	workspace.Terrain:FillBlock(CFrame.new(20, 3, 60), Vector3.new(24, 6, 24), Enum.Material.Water)
end

return DevMap
