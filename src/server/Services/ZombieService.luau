--!strict
-- Zombies, Unturned style.
--
-- Spawning: map parts tagged "ZombieZone" hold a group each (attributes:
-- Variant = Civilian | Cop | Military | Militia, optional Count, Radius,
-- MegaChance, ActivateDistance). A group only exists while a player is near:
-- it spawns when someone walks up, goes back to sleep (keeping its size) when
-- everyone has left, and after being wiped out comes back RespawnSeconds later
-- on the next approach. At most Config.Zombies.MaxTotal exist per server.
--
-- Behaviour: idle and shuffle around their spot; notice players by sight
-- (field of view, line of sight; crouch, prone, night and stealth gear
-- shorten it, a light at night gives you away) and by sound (gunshots,
-- explosions); chase, swipe; lose you after a while out of sight and go
-- check where they last saw you.
--
-- Variants all have the same health and differ in look and loot.
--
-- Mega zombies: rare, huge, part of some groups. They slam the ground up
-- close and rip up rocks to throw at anyone further away. Killing one is the
-- main way (besides airdrops and toxic zones) to get spec ops loot.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)
local ItemDefs = require(Shared.ItemDefs)
local Skins = require(Shared.Skins)
local LootTables = require(Shared.LootTables)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local SurvivalService = require(Services.SurvivalService)
local LootService = require(Services.LootService)
local GearService = require(Services.GearService)
local Armor = require(Services.Armor)

local Z = Config.Zombies
local MEGA = Z.Mega
local MEGA_MAX_ALIVE = 2
local ROCK_GRAVITY = 60 -- rocks use their own gravity so they reach ~150 studs
local TICK = 0.25

local ZombieService = {}

type Zombie = {
	model: Model,
	humanoid: Humanoid,
	hrp: BasePart,
	variant: string,
	mega: boolean,
	zone: ZoneState?,
	state: string, -- Idle | Chase | Search
	target: Player?,
	lastSeen: number,
	lastKnown: Vector3?,
	home: Vector3,
	nextThink: number,
	nextAttack: number,
	nextThrow: number,
	busyUntil: number,
	wanderAt: number,
	lastPos: Vector3,
	stuckFor: number,
}

export type ZoneState = {
	part: BasePart,
	alive: { [Model]: boolean },
	active: boolean,
	pending: number?, -- size to come back at after going to sleep
	respawnAt: number,
	farSince: number?,
}

local zombies: { [Model]: Zombie } = {}
local zones: { [BasePart]: ZoneState } = {}
local total = 0
local megaAlive = 0

local folder = Instance.new("Folder")
folder.Name = "Zombies"
folder.Parent = workspace

local mapName = (workspace:GetAttribute("Map") :: string?) or "Desert"

---------------------------------------------------------------------------
-- Looks
---------------------------------------------------------------------------

local SKIN_TONES = {
	Color3.fromRGB(122, 138, 104),
	Color3.fromRGB(141, 146, 118),
	Color3.fromRGB(112, 120, 99),
	Color3.fromRGB(150, 138, 118),
	Color3.fromRGB(128, 128, 112),
}
local MEGA_SKIN = Color3.fromRGB(132, 116, 104)

local function pick<T>(list: { T }): T
	return list[math.random(1, #list)]
end

local function chance(p: number): boolean
	return math.random() < p
end

-- What each kind of zombie is wearing. Matches the loot it drops.
local function outfit(variant: string): { [string]: GearService.Worn }
	local o: { [string]: GearService.Worn } = {}
	if variant == "Cop" then
		o.Shirt = { id = "TShirt", skin = pick({ "Navy", "Blue" }) }
		o.Pants = { id = "CargoPants", skin = "Black" }
		if chance(0.7) then
			o.Vest = { id = "StabVest", skin = pick({ "Navy", "Black" }) }
		end
		if chance(0.3) then
			o.Hat = { id = "RiotHelmet", skin = "Black" }
		end
	elseif variant == "Military" then
		local patrol = chance(0.35)
		local camo = if patrol then Skins.roll(Skins.PatrolCamos, mapName) else Skins.roll(Skins.MapCamos, mapName)
		o.Shirt = { id = if patrol then "PatrolJacket" else pick({ "MilitaryShirt", "TacticalShirt", "AssaultJacket" }), skin = camo }
		o.Pants = { id = if patrol then "PatrolPants" else "MilitaryPants", skin = camo }
		if chance(0.45) then
			o.Hat = { id = pick({ "MilitaryHelmet", "TacticalHelmet" }), skin = Skins.roll(Skins.MilitaryColors, mapName) }
		end
		local vest = math.random()
		if vest < 0.3 then
			o.Vest = { id = "MilitaryVest", skin = Skins.roll(Skins.MapCamos, mapName) }
		elseif vest < 0.5 then
			o.Vest = { id = "TacticalVest", skin = Skins.roll(Skins.MilitaryColors, mapName) }
		end
		if chance(0.15) then
			o.Backpack = { id = "AssaultBag", skin = camo }
		end
	elseif variant == "Militia" then
		if chance(0.6) then
			o.Shirt = { id = "ThiefTop", skin = "Black" }
			o.Pants = { id = "ThiefPants", skin = "Black" }
		else
			o.Shirt = { id = "KevlarCoat" }
			o.Pants = { id = "KevlarPants" }
		end
		if chance(0.5) then
			o.Mask = { id = pick({ "SkiMask", "Bandana" }), skin = "Black" }
		elseif mapName == "Desert" and chance(0.4) then
			o.Hat = { id = "Shemagh" }
		end
	else -- Civilian
		local top = if mapName == "Snow" then pick({ "Parka", "Hoodie", "Jacket" }) else pick({ "TShirt", "Hoodie", "Jacket", "TShirt" })
		o.Shirt = { id = top, skin = Skins.roll(Skins.CivilianColors, mapName) }
		o.Pants = { id = pick({ "Jeans", "CargoPants" }) }
		if mapName == "Snow" and chance(0.4) then
			o.Hat = { id = "Beanie", skin = pick(Skins.CivilianColors) }
		end
		if chance(0.2) then
			o.Backpack = { id = pick({ "SchoolBag", "HikingBag", "DuffleBag" }), skin = pick(Skins.BagColors) }
		end
	end
	return o
end

local function blockyDesc(skin: Color3, mega: boolean): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor, d.TorsoColor = skin, skin
	d.LeftArmColor, d.RightArmColor, d.LeftLegColor, d.RightLegColor = skin, skin, skin, skin
	d.Head, d.Torso, d.LeftArm, d.RightArm, d.LeftLeg, d.RightLeg = 0, 0, 0, 0, 0, 0
	d.Shirt, d.Pants, d.GraphicTShirt, d.Face = 0, 0, 0, 0
	d.BodyTypeScale, d.ProportionScale = 0, 0
	if mega then
		d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = 1.55, 1.75, 1.6, 0.85
	else
		d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale = 1, 1, 1, 1
	end
	return d
end

-- Rigs take a moment to build, so each look is built once and cloned.
local templateFolder = Instance.new("Folder")
templateFolder.Name = "ZombieTemplates"
templateFolder.Parent = ServerStorage
local templates: { [string]: Model } = {}

local function weldTo(p: BasePart, to: BasePart, cf: CFrame)
	p.CFrame = to.CFrame * cf
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = p
	w.Parent = p
end

-- Dead-eyed face built from parts (no decal ids needed).
local function addFace(model: Model, mega: boolean)
	local head = model:FindFirstChild("Head") :: BasePart?
	if not head then
		return
	end
	local face = head:FindFirstChild("face")
	if face then
		face:Destroy()
	end
	local s = head.Size
	local function bit(name: string, size: Vector3, offset: Vector3, color: Color3, mat: Enum.Material)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanQuery = false
		p.CastShadow = false
		weldTo(p, head, CFrame.new(offset))
		p.Parent = head
	end
	local eye = if mega then Color3.fromRGB(190, 60, 40) else Color3.fromRGB(200, 190, 120)
	for _, sx in { -1, 1 } do
		bit("Eye", Vector3.new(s.X * 0.16, s.Y * 0.08, 0.05), Vector3.new(sx * s.X * 0.2, s.Y * 0.1, -s.Z / 2 - 0.01), eye, Enum.Material.Neon)
		bit("Socket", Vector3.new(s.X * 0.24, s.Y * 0.15, 0.04), Vector3.new(sx * s.X * 0.2, s.Y * 0.1, -s.Z / 2 + 0.005),
			Color3.fromRGB(40, 30, 30), Enum.Material.SmoothPlastic)
	end
	bit("Mouth", Vector3.new(s.X * (if mega then 0.55 else 0.4), s.Y * 0.1, 0.05), Vector3.new(0, -s.Y * 0.22, -s.Z / 2 - 0.01),
		Color3.fromRGB(45, 20, 20), Enum.Material.SmoothPlastic)
end

-- The mega zombie's tank build: huge shoulders and forearms, a hunched
-- back, a head sunk between the shoulders. Bulk parts are hittable.
local function addBulk(model: Model)
	local bulk = Instance.new("Folder")
	bulk.Name = "Bulk"
	local function mass(on: string, name: string, size: Vector3, cf: CFrame, color: Color3?)
		local to = model:FindFirstChild(on) :: BasePart?
		if not to then
			return
		end
		local p = Instance.new("Part")
		p.Name = name -- Torso = body hits, anything else = limb hits
		p.Size = size
		p.Color = color or MEGA_SKIN
		p.Material = Enum.Material.SmoothPlastic
		p.CanQuery = true
		weldTo(p, to, cf)
		p.Parent = bulk
	end
	local ut = model:FindFirstChild("UpperTorso") :: BasePart?
	if not ut then
		return
	end
	local t = ut.Size
	-- hunched back and traps
	mass("UpperTorso", "Torso", Vector3.new(t.X * 1.05, t.Y * 0.55, t.Z * 0.9), CFrame.new(0, t.Y * 0.38, t.Z * 0.28) * CFrame.Angles(math.rad(-18), 0, 0))
	mass("UpperTorso", "Torso", Vector3.new(t.X * 0.75, t.Y * 0.5, t.Z * 0.5), CFrame.new(0, -t.Y * 0.05, -t.Z * 0.42))
	for _, side in { "Left", "Right" } do
		local sx = if side == "Left" then -1 else 1
		local ua = model:FindFirstChild(side .. "UpperArm") :: BasePart?
		local la = model:FindFirstChild(side .. "LowerArm") :: BasePart?
		local hand = model:FindFirstChild(side .. "Hand") :: BasePart?
		if ua and la and hand then
			mass(side .. "UpperArm", "Limb", Vector3.new(ua.Size.X * 1.9, ua.Size.Y * 1.25, ua.Size.Z * 1.8), CFrame.new(sx * ua.Size.X * 0.25, ua.Size.Y * 0.1, 0))
			mass(side .. "LowerArm", "Limb", Vector3.new(la.Size.X * 2.4, la.Size.Y * 1.3, la.Size.Z * 2.3), CFrame.new(0, -la.Size.Y * 0.15, 0))
			mass(side .. "Hand", "Limb", Vector3.new(hand.Size.X * 2.6, hand.Size.Y * 2.2, hand.Size.Z * 2.4), CFrame.new(0, -hand.Size.Y * 0.4, 0),
				Color3.fromRGB(110, 96, 88))
		end
	end
	bulk.Parent = model
end

local function buildTemplate(key: string, skin: Color3, mega: boolean): Model?
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(blockyDesc(skin, mega), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[Zombies] could not build a zombie rig:", model)
		return nil
	end
	local m = model :: Model
	m.Name = if mega then "MegaZombie" else "Zombie"
	addFace(m, mega)
	if mega then
		addBulk(m)
	end
	for _, name in { "Animate", "Health" } do
		local sc = m:FindFirstChild(name)
		if sc then
			sc:Destroy() -- the pose system animates zombies; no health regen
		end
	end
	m.Archivable = true
	m.Parent = templateFolder
	templates[key] = m
	return m
end

local function newModel(mega: boolean): Model?
	local key = if mega then "Mega" else "Z" .. math.random(1, #SKIN_TONES)
	local t: Model? = templates[key]
	if not t then
		local skin = if mega then MEGA_SKIN else SKIN_TONES[tonumber(string.sub(key, 2)) or 1]
		t = buildTemplate(key, skin, mega)
	end
	if t then
		return t:Clone()
	end
	return nil
end

---------------------------------------------------------------------------
-- Perception
---------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshFilter()
	local list: { Instance } = { folder }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	local gi = workspace:FindFirstChild("GroundItems")
	if gi then
		table.insert(list, gi)
	end
	rayParams.FilterDescendantsInstances = list
end

local function clearLine(from: Vector3, to: Vector3): boolean
	local hit = workspace:Raycast(from, to - from, rayParams)
	return hit == nil or not hit.Instance.CanCollide or hit.Instance.Transparency > 0.8
end

local function stealthOf(player: Player): number
	local data = PlayerData.get(player)
	local s = 0
	if data then
		for _, it in data.equipment do
			local def = ItemDefs.get(it.id)
			s += (def and def.stealth) or 0
		end
	end
	return math.min(s, 0.5)
end

local function alivePlayer(p: Player): (BasePart?, Humanoid?)
	local c = p.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hrp and hum and hum.Health > 0 then
		return hrp, hum
	end
	return nil, nil
end

-- Can this zombie see that player right now?
local function canSee(z: Zombie, p: Player): boolean
	local hrp = alivePlayer(p)
	if not hrp then
		return false
	end
	local eye = z.hrp.Position + Vector3.new(0, if z.mega then 4 else 2, 0)
	local to = hrp.Position - eye
	local dist = to.Magnitude
	if dist <= Z.TouchRange then
		return true
	end
	local c = p.Character :: Model
	local range = if z.mega then MEGA.SightRange else Z.SightRange
	local stance = c:GetAttribute("Stance")
	if stance == "Crouch" then
		range *= Z.SightCrouch
	elseif stance == "Prone" then
		range *= Z.SightProne
	end
	local lit = c:GetAttribute("Light") == true or c:GetAttribute("GunLight") ~= nil
	if workspace:GetAttribute("Night") == true and not lit then
		range *= Z.SightNight
	end
	range *= 1 - stealthOf(p)
	if dist > range then
		return false
	end
	-- field of view (already chasing = they keep tracking you all round)
	if z.state ~= "Chase" then
		local look = z.hrp.CFrame.LookVector
		local flat = Vector3.new(to.X, 0, to.Z)
		if flat.Magnitude > 0.1 and look:Dot(flat.Unit) < math.cos(math.rad(Z.FOV / 2)) then
			return false
		end
	end
	return clearLine(eye, hrp.Position + Vector3.new(0, 1, 0))
end

local function setChase(z: Zombie, p: Player, pos: Vector3?)
	z.state = "Chase"
	z.target = p
	z.lastSeen = os.clock()
	local hrp = alivePlayer(p)
	z.lastKnown = pos or (hrp and hrp.Position) or z.lastKnown
end

---------------------------------------------------------------------------
-- Damage helpers
---------------------------------------------------------------------------

local function shake(pos: Vector3, radius: number, strength: number)
	for _, p in Players:GetPlayers() do
		local hrp = alivePlayer(p)
		if hrp then
			local d = (hrp.Position - pos).Magnitude
			if d < radius then
				Remotes.WeaponEvent:FireClient(p, { kind = "Shake", amount = strength * (1 - d / radius) })
			end
		end
	end
end

local function hurt(p: Player, amount: number, from: Vector3, area: string, kind: string)
	local dmg = Armor.apply(p, area, amount, kind)
	SurvivalService.damage(p, dmg, "Zombie")
	Remotes.WeaponEvent:FireClient(p, { kind = "Damaged", from = from })
end

---------------------------------------------------------------------------
-- Mega zombie attacks
---------------------------------------------------------------------------

local function makeRock(): BasePart
	local rock = Instance.new("Part")
	rock.Name = "MegaRock"
	rock.Shape = Enum.PartType.Ball
	rock.Size = Vector3.new(4.2, 4.2, 4.2)
	rock.Material = Enum.Material.Slate
	rock.Color = Color3.fromRGB(96, 90, 82)
	rock.Anchored = true
	rock.CanCollide = false
	rock.CanQuery = false
	rock.CanTouch = false
	for i = 1, 3 do
		local lump = Instance.new("Part")
		lump.Shape = Enum.PartType.Ball
		local s = 2 + math.random() * 1.4
		lump.Size = Vector3.new(s, s, s)
		lump.Material = Enum.Material.Slate
		lump.Color = Color3.fromRGB(88 + i * 6, 84 + i * 4, 78)
		lump.CanCollide = false
		lump.CanQuery = false
		lump.CanTouch = false
		lump.Massless = true
		lump.CFrame = rock.CFrame * CFrame.new((math.random() - 0.5) * 2.4, (math.random() - 0.5) * 2.4, (math.random() - 0.5) * 2.4)
		local w = Instance.new("WeldConstraint")
		w.Part0 = rock
		w.Part1 = lump
		w.Parent = lump
		lump.Parent = rock
	end
	return rock
end

local function shatter(pos: Vector3)
	for _ = 1, 7 do
		local chunk = Instance.new("Part")
		local s = 0.6 + math.random() * 1.1
		chunk.Size = Vector3.new(s, s * 0.8, s)
		chunk.Material = Enum.Material.Slate
		chunk.Color = Color3.fromRGB(92, 86, 78)
		chunk.CFrame = CFrame.new(pos + Vector3.new(0, 1, 0)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 40, 18 + math.random() * 20, (math.random() - 0.5) * 40)
		chunk.Parent = workspace
		Debris:AddItem(chunk, 4)
	end
	local dust = Instance.new("Part")
	dust.Anchored, dust.CanCollide, dust.CanQuery, dust.CanTouch = true, false, false, false
	dust.Transparency = 1
	dust.Position = pos
	local fx = Instance.new("ParticleEmitter")
	fx.Color = ColorSequence.new(Color3.fromRGB(150, 140, 125))
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 9) })
	fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	fx.Lifetime = NumberRange.new(1.2, 2)
	fx.Speed = NumberRange.new(6, 14)
	fx.SpreadAngle = Vector2.new(180, 180)
	fx.Enabled = false
	fx.Parent = dust
	dust.Parent = workspace
	fx:Emit(25)
	Debris:AddItem(dust, 3)
end

-- Launch velocity that lands on `to` (low arc), or a 40 degree lob if out of reach.
local function aimArc(from: Vector3, to: Vector3, speed: number, g: number): Vector3
	local d = to - from
	local flat = Vector3.new(d.X, 0, d.Z)
	local x = flat.Magnitude
	local y = d.Y
	local dir = if x > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local v2 = speed * speed
	local disc = v2 * v2 - g * (g * x * x + 2 * y * v2)
	local angle = if disc >= 0 then math.atan((v2 - math.sqrt(disc)) / (g * x)) else math.rad(40)
	return dir * math.cos(angle) * speed + Vector3.new(0, math.sin(angle) * speed, 0)
end

local function throwRock(z: Zombie, target: Player)
	local now = os.clock()
	z.busyUntil = now + 1.35
	z.nextThrow = now + MEGA.ThrowCooldown * (0.8 + math.random() * 0.5)
	z.model:SetAttribute("ThrowAt", workspace:GetServerTimeNow())
	local rock = makeRock()
	local function overhead(): CFrame
		return z.hrp.CFrame * CFrame.new(0, 7.5, 0.5)
	end
	rock.CFrame = overhead()
	rock.Parent = workspace
	-- hold it overhead while winding up
	local t0 = os.clock()
	while os.clock() - t0 < 1.0 do
		if not z.model.Parent or z.humanoid.Health <= 0 then
			rock:Destroy()
			return
		end
		local thrp = alivePlayer(target)
		if thrp then
			local flat = Vector3.new(thrp.Position.X, z.hrp.Position.Y, thrp.Position.Z)
			if (flat - z.hrp.Position).Magnitude > 0.5 then
				z.hrp.CFrame = CFrame.lookAt(z.hrp.Position, flat)
			end
		end
		rock.CFrame = overhead()
		RunService.Heartbeat:Wait()
	end
	local thrp = alivePlayer(target)
	local aimAt = if thrp then thrp.Position + thrp.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * 0.5 else (z.lastKnown or z.hrp.Position + z.hrp.CFrame.LookVector * 40)
	local start = z.hrp.CFrame * CFrame.new(0, 6, -2.5)
	local pos = start.Position
	local vel = aimArc(pos, aimAt, MEGA.RockSpeed, ROCK_GRAVITY)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, rock }
	local spin = CFrame.Angles(math.random() * 0.3, math.random() * 0.3, 0)
	local cf = CFrame.new(pos)
	local alive = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		local nextVel = vel - Vector3.new(0, ROCK_GRAVITY * dt, 0)
		local step = (vel + nextVel) * 0.5 * dt
		vel = nextVel
		local hitPos: Vector3? = nil
		local direct: Player? = nil
		-- players in the way
		for _, p in Players:GetPlayers() do
			local hrp = alivePlayer(p)
			if hrp then
				local rel = hrp.Position - pos
				local t = math.clamp(rel:Dot(step) / math.max(step:Dot(step), 1e-6), 0, 1)
				if (pos + step * t - hrp.Position).Magnitude < 4.5 then
					direct = p
					hitPos = pos + step * t
					break
				end
			end
		end
		if not hitPos then
			local res = workspace:Raycast(pos, step, params)
			if res and res.Instance.CanCollide then
				hitPos = res.Position
			end
		end
		if hitPos or os.clock() - alive > 6 then
			conn:Disconnect()
			local at = hitPos or pos
			rock:Destroy()
			shatter(at)
			shake(at, 60, 0.9)
			for _, p in Players:GetPlayers() do
				local hrp = alivePlayer(p)
				if hrp then
					local d = (hrp.Position - at).Magnitude
					if p == direct then
						hurt(p, MEGA.RockDamage, start.Position, "Body", "Melee")
					elseif d < MEGA.RockRadius then
						hurt(p, MEGA.RockSplash * (1 - d / MEGA.RockRadius), at, "Body", "Melee")
					end
				end
			end
			return
		end
		pos += step
		cf = cf * spin
		rock.CFrame = CFrame.new(pos) * cf.Rotation
	end)
end

local function slam(z: Zombie)
	local now = os.clock()
	z.busyUntil = now + 1.0
	z.nextAttack = now + MEGA.SlamCooldown
	z.model:SetAttribute("SlamAt", workspace:GetServerTimeNow())
	task.delay(0.55, function()
		if not z.model.Parent or z.humanoid.Health <= 0 then
			return
		end
		local at = (z.hrp.CFrame * CFrame.new(0, -z.humanoid.HipHeight, -4)).Position
		shatter(at)
		shake(at, 45, 1)
		for _, p in Players:GetPlayers() do
			local hrp = alivePlayer(p)
			if hrp then
				local d = (hrp.Position - at).Magnitude
				if d < MEGA.SlamRadius then
					hurt(p, MEGA.SlamDamage * (1 - 0.6 * d / MEGA.SlamRadius), at, "Body", "Melee")
				end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- Brain
---------------------------------------------------------------------------

local function swipe(z: Zombie, p: Player)
	z.nextAttack = os.clock() + Z.AttackCooldown * (0.85 + math.random() * 0.3)
	z.model:SetAttribute("AttackSide", if math.random() < 0.5 then -1 else 1)
	z.model:SetAttribute("AttackAt", workspace:GetServerTimeNow())
	task.delay(0.3, function()
		if not z.model.Parent or z.humanoid.Health <= 0 then
			return
		end
		local hrp = alivePlayer(p)
		if hrp and (hrp.Position - z.hrp.Position).Magnitude <= Z.AttackRange + 1.8 then
			hurt(p, Z.DamageMin + math.random() * (Z.DamageMax - Z.DamageMin), z.hrp.Position, "Body", "Melee")
		end
	end)
end

local function moveTo(z: Zombie, pos: Vector3, run: boolean)
	local h = z.humanoid
	h.WalkSpeed = if z.mega then (if run then MEGA.RunSpeed else MEGA.WalkSpeed) else (if run then Z.RunSpeed else Z.WalkSpeed)
	h:MoveTo(pos)
end

local function stop(z: Zombie)
	z.humanoid:MoveTo(z.hrp.Position)
end

local function think(z: Zombie, now: number)
	if now < z.busyUntil then
		stop(z)
		return
	end
	-- look for players (target first, then anyone)
	if z.target and z.state == "Chase" then
		if canSee(z, z.target) then
			setChase(z, z.target)
		end
	end
	if z.state ~= "Chase" or now - z.lastSeen > 1.5 then
		for _, p in Players:GetPlayers() do
			if p ~= z.target and canSee(z, p) then
				setChase(z, p)
				break
			end
		end
	end

	if z.state == "Chase" and z.target then
		local thrp = alivePlayer(z.target)
		if not thrp or now - z.lastSeen > Z.LoseTargetAfter then
			-- lost them: go look where they were last seen
			z.state = "Search"
			z.target = nil
			z.wanderAt = now + 6
		else
			local seenRecently = now - z.lastSeen < 0.6
			local goal = if seenRecently then thrp.Position else (z.lastKnown or thrp.Position)
			local dist = (thrp.Position - z.hrp.Position).Magnitude
			if z.mega then
				if dist <= MEGA.SlamRange and now >= z.nextAttack then
					stop(z)
					slam(z)
					return
				end
				if seenRecently and now >= z.nextThrow and dist >= MEGA.ThrowRangeMin and dist <= MEGA.ThrowRangeMax then
					stop(z)
					local target = z.target :: Player
					task.spawn(throwRock, z, target)
					return
				end
			elseif dist <= Z.AttackRange and now >= z.nextAttack then
				swipe(z, z.target :: Player)
			end
			moveTo(z, goal, true)
			-- stuck on something: hop
			local moved = (z.hrp.Position - z.lastPos).Magnitude
			z.stuckFor = if moved < 0.6 and dist > 4 then z.stuckFor + TICK else 0
			if z.stuckFor > 0.8 then
				z.humanoid.Jump = true
				z.stuckFor = 0
			end
			z.lastPos = z.hrp.Position
			return
		end
	end

	if z.state == "Search" then
		local spot = z.lastKnown
		if spot and (spot - z.hrp.Position).Magnitude > 4 and now < z.wanderAt then
			moveTo(z, spot, false)
			return
		end
		z.state = "Idle"
		z.lastKnown = nil
		z.wanderAt = now + 2 + math.random() * 4
	end

	-- idle: shuffle around their spot now and then
	if now >= z.wanderAt then
		z.wanderAt = now + 5 + math.random() * 9
		local zone = z.zone
		local radius = if zone then ((zone.part:GetAttribute("Radius") :: number?) or Z.ZoneRadius) else 20
		local home = z.home
		if (z.hrp.Position - home).Magnitude > radius * 1.3 then
			moveTo(z, home, false)
		elseif math.random() < 0.65 then
			local a = math.random() * math.pi * 2
			local r = 4 + math.random() * 12
			moveTo(z, z.hrp.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), false)
		else
			stop(z)
		end
	end
end

---------------------------------------------------------------------------
-- Spawning
---------------------------------------------------------------------------

local function groundAt(pos: Vector3): Vector3?
	local res = workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -160, 0), rayParams)
	if res and res.Material ~= Enum.Material.Water then
		return res.Position
	end
	return nil
end

local function ragdoll(model: Model)
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") and m.Part0 and m.Part1 then
			local a0 = Instance.new("Attachment")
			a0.CFrame = m.C0
			a0.Parent = m.Part0
			local a1 = Instance.new("Attachment")
			a1.CFrame = m.C1
			a1.Parent = m.Part1
			local b = Instance.new("BallSocketConstraint")
			b.Attachment0, b.Attachment1 = a0, a1
			b.LimitsEnabled = true
			b.UpperAngle = 60
			b.Parent = m.Part0
			m.Enabled = false
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Parent and p.Parent:IsA("Model") then
			p.CollisionGroup = "Default"
			p.CanCollide = p.Name ~= "HumanoidRootPart"
		end
	end
end

local function remove(z: Zombie)
	if zombies[z.model] then
		zombies[z.model] = nil
		total -= 1
		if z.mega then
			megaAlive -= 1
		end
		if z.zone then
			z.zone.alive[z.model] = nil
		end
	end
end

local function spawnZombie(variant: string, mega: boolean, pos: Vector3, zone: ZoneState?): Zombie?
	local model = newModel(mega)
	if not model then
		return nil
	end
	local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then
		model:Destroy()
		return nil
	end
	humanoid.MaxHealth = if mega then MEGA.Health else Z.Health
	humanoid.Health = humanoid.MaxHealth
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	model:SetAttribute("Gait", if mega then "Mega" else "Zombie")
	model:SetAttribute("Variant", if mega then "Mega" else variant)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.CollisionGroup = "CharacterBody"
		end
	end
	model:PivotTo(CFrame.new(pos + Vector3.new(0, humanoid.HipHeight + hrp.Size.Y / 2 + 0.2, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	if mega then
		GearService.dress(model, { Pants = { id = "CargoPants", skin = "Black" } })
	else
		GearService.dress(model, outfit(variant))
	end
	model.Parent = folder
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)
	CollectionService:AddTag(model, "Zombie")

	local now = os.clock()
	local z: Zombie = {
		model = model,
		humanoid = humanoid,
		hrp = hrp,
		variant = variant,
		mega = mega,
		zone = zone,
		state = "Idle",
		target = nil,
		lastSeen = 0,
		lastKnown = nil,
		home = pos,
		nextThink = now + math.random() * TICK,
		nextAttack = 0,
		nextThrow = now + 2,
		busyUntil = 0,
		wanderAt = now + math.random() * 6,
		lastPos = pos,
		stuckFor = 0,
	}
	zombies[model] = z
	total += 1
	if mega then
		megaAlive += 1
	end
	if zone then
		zone.alive[model] = true
	end

	humanoid.Died:Connect(function()
		remove(z)
		local drop = LootTables.ZombieDrops[if mega then "Mega" else variant] or LootTables.ZombieDrops.Civilian
		if drop then
			LootService.dropTier(drop.tier, drop.rolls, drop.chance, hrp.Position - Vector3.new(0, humanoid.HipHeight, 0))
		end
		CollectionService:RemoveTag(model, "Zombie")
		ragdoll(model)
		Debris:AddItem(model, Z.CorpseSeconds)
	end)
	return z
end

local function nearestPlayer(pos: Vector3): number
	local best = math.huge
	for _, p in Players:GetPlayers() do
		local hrp = alivePlayer(p)
		if hrp then
			best = math.min(best, (hrp.Position - pos).Magnitude)
		end
	end
	return best
end

local function wakeZone(zs: ZoneState)
	local part = zs.part
	local variant = (part:GetAttribute("Variant") :: string?) or "Civilian"
	local count = zs.pending or (part:GetAttribute("Count") :: number?) or math.random(Z.GroupMin, Z.GroupMax)
	count = math.min(count, Z.MaxTotal - total)
	if count <= 0 then
		return
	end
	zs.active = true
	zs.pending = nil
	zs.farSince = nil
	local radius = (part:GetAttribute("Radius") :: number?) or Z.ZoneRadius
	local megaChance = (part:GetAttribute("MegaChance") :: number?) or (MEGA.Chance * (if variant == "Military" then 2 else 1))
	local withMega = megaAlive < MEGA_MAX_ALIVE and math.random() < megaChance
	for i = 1, count do
		local a = math.random() * math.pi * 2
		local r = math.sqrt(math.random()) * radius
		local spot = groundAt(part.Position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		if spot then
			spawnZombie(variant, withMega and i == 1, spot, zs)
		end
		if i % 4 == 0 then
			task.wait() -- spread the work over a few frames
		end
	end
end

local function sleepZone(zs: ZoneState)
	local n = 0
	for model in zs.alive do
		local z = zombies[model]
		if z then
			remove(z)
			model:Destroy()
			n += 1
		end
	end
	zs.active = false
	zs.pending = if n > 0 then n else nil
	zs.farSince = nil
end

local function registerZone(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	inst.Transparency = 1
	inst.CanCollide = false
	inst.CanQuery = false
	inst.CanTouch = false
	inst.Anchored = true
	zones[inst] = { part = inst, alive = {}, active = false, pending = nil, respawnAt = 0, farSince = nil }
end

local busyZones = false
local function updateZones()
	if busyZones then
		return
	end
	busyZones = true
	local now = os.clock()
	for _, zs in zones do
		local dist = nearestPlayer(zs.part.Position)
		local wake = (zs.part:GetAttribute("ActivateDistance") :: number?) or Z.ActivateDistance
		if not zs.active then
			if dist <= wake and now >= zs.respawnAt and total < Z.MaxTotal then
				wakeZone(zs)
			end
		elseif next(zs.alive) == nil then
			-- wiped out
			zs.active = false
			zs.pending = nil
			zs.respawnAt = now + Z.RespawnSeconds
		elseif dist > math.max(Z.DespawnDistance, wake + 60) then
			zs.farSince = zs.farSince or now
			if now - (zs.farSince :: number) > Z.DespawnDelay then
				sleepZone(zs)
			end
		else
			zs.farSince = nil
		end
	end
	busyZones = false
end

---------------------------------------------------------------------------
-- Public hooks
---------------------------------------------------------------------------

-- A loud sound (gunshot, explosion) at pos, heard out to `range`.
function ZombieService.noise(pos: Vector3, range: number, player: Player?)
	for _, z in zombies do
		if (z.hrp.Position - pos).Magnitude <= range then
			if player and alivePlayer(player) then
				if z.state ~= "Chase" or z.target == nil then
					setChase(z, player, pos)
					z.lastSeen = os.clock() - Z.LoseTargetAfter * 0.4 -- heard, not seen: they search sooner
				end
			else
				z.state = "Search"
				z.lastKnown = pos
				z.wanderAt = os.clock() + 8
			end
		end
	end
end

-- Something hit this zombie: it (and its friends nearby) go for the attacker.
function ZombieService.aggro(model: Model, attacker: Player)
	local z = zombies[model]
	if not z then
		return
	end
	setChase(z, attacker)
	for _, other in zombies do
		if other ~= z and other.state ~= "Chase" and (other.hrp.Position - z.hrp.Position).Magnitude < 35 then
			setChase(other, attacker)
		end
	end
end

function ZombieService.isZombie(model: Model): boolean
	return zombies[model] ~= nil
end

-- For testing / events: spawn one zombie anywhere (not tied to a zone).
function ZombieService.spawnAt(pos: Vector3, variant: string, mega: boolean?)
	return spawnZombie(variant, mega == true, pos, nil) ~= nil
end

function ZombieService.start()
	if not Z.Enabled then
		return
	end
	for _, inst in CollectionService:GetTagged("ZombieZone") do
		registerZone(inst)
	end
	CollectionService:GetInstanceAddedSignal("ZombieZone"):Connect(registerZone)
	CollectionService:GetInstanceRemovedSignal("ZombieZone"):Connect(function(inst)
		local zs = zones[inst :: BasePart]
		if zs then
			sleepZone(zs)
			zones[inst :: BasePart] = nil
		end
	end)

	task.spawn(function()
		while true do
			refreshFilter()
			updateZones()
			task.wait(1)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for model, z in zombies do
			if not model.Parent then
				remove(z)
			elseif now >= z.nextThink and z.humanoid.Health > 0 then
				z.nextThink = now + TICK
				think(z, now)
			end
		end
	end)
end

return ZombieService
