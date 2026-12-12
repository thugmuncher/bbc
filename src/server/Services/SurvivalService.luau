--!strict
-- Survival stats, all decided on the server and shown to clients through
-- Player attributes:
--   Food, Water, Stamina, Immunity, Warmth, Wetness   (numbers 0..100)
--   Bleeding, BrokenLeg, Sick, Infected, Cold          (booleans)
--   InToxic, NearFire, Indoors                          (booleans, for HUD)
-- Health lives on the Humanoid. Default Roblox regen is disabled by the
-- empty Health script in StarterCharacterScripts.
--
-- Map setup (attributes on Workspace):
--   Cold = true      turns on the heat system (Snowy Island)
--   Raining = true   rain makes you wet outdoors
-- Tags:
--   ToxicZone    Part volume that drains immunity unless wearing a gas mask
--   HeatSource   Part that warms/dries players within its Radius attribute (default 12)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local InventoryService = require(Services.InventoryService)

local S = Config.Survival
local M = Config.Movement

local SurvivalService = {}

type State = {
	sprintIntent: boolean,
	lastStaminaUse: number,
	airborne: boolean,
	peakY: number,
	envTimer: number,
	coughAt: number,
	-- cached environment (refreshed once per second)
	indoors: boolean,
	inWater: boolean,
	nearFire: boolean,
	inToxic: boolean,
	vals: { [string]: number },
	heals: { { rate: number, left: number } }, -- active heal-over-time effects
}

local states: { [Player]: State } = {}

local DEFAULTS: { [string]: any } = {
	Food = 100,
	Water = 100,
	Stamina = S.StaminaMax,
	Immunity = S.ImmunityMax,
	Warmth = S.WarmthMax,
	Wetness = 0,
	Bleeding = false,
	BrokenLeg = false,
	Sick = false,
	Infected = false,
}

-- Numeric stats are kept at full precision on the server (st.vals) and only
-- written to attributes when the rounded value changes, so 24 players don't
-- flood the network with tiny float updates.
local function newVals(): { [string]: number }
	return { Food = 100, Water = 100, Stamina = S.StaminaMax, Immunity = S.ImmunityMax, Warmth = S.WarmthMax, Wetness = 0, SickTime = 0 }
end

local function num(player: Player, name: string): number
	local st = states[player]
	if st and st.vals[name] ~= nil then
		return st.vals[name]
	end
	return (player:GetAttribute(name) :: number?) or 0
end

local function setNum(player: Player, name: string, value: number)
	local st = states[player]
	if st then
		st.vals[name] = value
	end
	local shown = math.floor(value * 10 + 0.5) / 10
	if player:GetAttribute(name) ~= shown then
		player:SetAttribute(name, shown)
	end
end

local function flag(player: Player, name: string): boolean
	return player:GetAttribute(name) == true
end

local function addNum(player: Player, name: string, delta: number, max: number)
	setNum(player, name, math.clamp(num(player, name) + delta, 0, max))
end

local function setAttr(player: Player, name: string, value: any)
	if typeof(value) == "number" then
		setNum(player, name, value)
	elseif player:GetAttribute(name) ~= value then
		player:SetAttribute(name, value)
	end
end

local function getParts(character: Model): (Humanoid?, BasePart?)
	return character:FindFirstChildOfClass("Humanoid"), character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- Public API (used by other systems: zombies, guns, items)
---------------------------------------------------------------------------

-- Resets every stat to a fresh character.
function SurvivalService.resetStats(player: Player)
	for k, v in DEFAULTS do
		setAttr(player, k, v)
	end
	setAttr(player, "SickTime", 0)
end

-- Restores saved stats (on join).
function SurvivalService.loadStats(player: Player, stats: PlayerData.Stats?)
	SurvivalService.resetStats(player)
	if not stats then
		return
	end
	for k, _ in DEFAULTS do
		local v = (stats :: any)[k]
		if v ~= nil then
			setAttr(player, k, v)
		end
	end
	setAttr(player, "SickTime", stats.SickTime or 0)
	setAttr(player, "SavedHealth", stats.Health)
end

function SurvivalService.getStats(player: Player): PlayerData.Stats
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return {
		Health = humanoid and humanoid.Health or 100,
		Food = num(player, "Food"),
		Water = num(player, "Water"),
		Stamina = num(player, "Stamina"),
		Immunity = num(player, "Immunity"),
		Warmth = num(player, "Warmth"),
		Wetness = num(player, "Wetness"),
		Bleeding = flag(player, "Bleeding"),
		BrokenLeg = flag(player, "BrokenLeg"),
		Sick = flag(player, "Sick"),
		Infected = flag(player, "Infected"),
		SickTime = num(player, "SickTime"),
	}
end

-- Call this whenever a player takes damage from something that can make them
-- bleed. kind = "Zombie" | "Gun" | "Melee" | "Fall".
function SurvivalService.damage(player: Player, amount: number, kind: string)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	humanoid:TakeDamage(amount)
	local chance = (kind == "Zombie" and S.BleedChanceZombie)
		or (kind == "Gun" and S.BleedChanceGun)
		or (kind == "Melee" and S.BleedChanceMelee)
		or (kind == "Fall" and S.BleedChanceFall)
		or 0
	if math.random() < chance then
		setAttr(player, "Bleeding", true)
	end
	if kind == "Zombie" then
		local hit = S.ImmunityZombieHitMin + math.random() * (S.ImmunityZombieHitMax - S.ImmunityZombieHitMin)
		addNum(player, "Immunity", -hit, S.ImmunityMax)
	end
end

-- Applies an item's use effect. Returns false + reason if it would do nothing,
-- so the item isn't wasted.
local function applyUse(player: Player, e: any): (boolean, string?)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false, nil
	end
	if e.fixLeg and not flag(player, "BrokenLeg") then
		return false, "Your legs are fine"
	end
	if e.food then
		addNum(player, "Food", e.food, 100)
	end
	if e.water then
		addNum(player, "Water", e.water, 100)
	end
	if e.stamina then
		addNum(player, "Stamina", e.stamina, S.StaminaMax)
	end
	if e.immunity then
		addNum(player, "Immunity", e.immunity, S.ImmunityMax)
	end
	if e.warmth then
		addNum(player, "Warmth", e.warmth, S.WarmthMax)
	end
	if e.health then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + e.health)
	end
	if e.heal then
		local st = states[player]
		local over = math.max(e.healOver or 1, 0.1)
		if st then
			table.insert(st.heals, { rate = e.heal / over, left = over })
		end
	end
	if e.stopBleed then
		setAttr(player, "Bleeding", false)
	end
	if e.fixLeg then
		setAttr(player, "BrokenLeg", false)
	end
	if e.cureInfection then
		setAttr(player, "Infected", false)
		setAttr(player, "Sick", false)
		setAttr(player, "SickTime", 0)
	end
	return true
end

---------------------------------------------------------------------------
-- Environment checks (once per second per player)
---------------------------------------------------------------------------

local envParams = RaycastParams.new()
envParams.FilterType = Enum.RaycastFilterType.Exclude

local function insidePart(part: BasePart, pos: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(pos)
	local half = part.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

local function inTerrainWater(pos: Vector3): boolean
	local region = Region3.new(pos - Vector3.new(2, 2, 2), pos + Vector3.new(2, 2, 2)):ExpandToGrid(4)
	local materials, occupancies = workspace.Terrain:ReadVoxels(region, 4)
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] > 0.5 then
					return true
				end
			end
		end
	end
	return false
end

local function refreshEnvironment(player: Player, st: State, character: Model, hrp: BasePart)
	local ignore: { Instance } = { workspace:FindFirstChild("GroundItems") or character }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	envParams.FilterDescendantsInstances = ignore
	st.indoors = workspace:Raycast(hrp.Position + Vector3.new(0, 2, 0), Vector3.new(0, 80, 0), envParams) ~= nil
	st.inWater = inTerrainWater(hrp.Position)

	st.nearFire = false
	for _, src in CollectionService:GetTagged("HeatSource") do
		if src:IsA("BasePart") and src:GetAttribute("Lit") ~= false then
			local radius = (src:GetAttribute("Radius") :: number?) or 12
			if (src.Position - hrp.Position).Magnitude <= radius then
				st.nearFire = true
				break
			end
		end
	end

	st.inToxic = false
	for _, zone in CollectionService:GetTagged("ToxicZone") do
		if zone:IsA("BasePart") and insidePart(zone, hrp.Position) then
			st.inToxic = true
			break
		end
	end

	setAttr(player, "Indoors", st.indoors)
	setAttr(player, "NearFire", st.nearFire)
	setAttr(player, "InToxic", st.inToxic)
end

---------------------------------------------------------------------------
-- Per-frame update
---------------------------------------------------------------------------

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false

local function cough(character: Model)
	if S.CoughSoundId == "" then
		return
	end
	local head = character:FindFirstChild("Head")
	if not head then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = S.CoughSoundId
	sound.RollOffMaxDistance = 60 -- others nearby can hear you
	sound.Volume = 0.8
	sound.Parent = head
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
end

local function updatePlayer(player: Player, st: State, dt: number)
	local character = player.Character
	if not character then
		return
	end
	local humanoid, hrp = getParts(character)
	if not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end

	local cold = workspace:GetAttribute("Cold") == true
	local raining = workspace:GetAttribute("Raining") == true

	st.envTimer -= dt
	if st.envTimer <= 0 then
		st.envTimer = 1
		refreshEnvironment(player, st, character, hrp)
	end

	local food, water = num(player, "Food"), num(player, "Water")
	local damage = 0

	-- Hunger & thirst ---------------------------------------------------
	food = math.max(0, food - S.FoodDrain * dt)
	water = math.max(0, water - S.WaterDrain * dt)
	setAttr(player, "Food", food)
	setAttr(player, "Water", water)
	if food <= 0 or water <= 0 then
		damage += S.StarvingDamage * dt
	end

	-- Stamina & speed -----------------------------------------------------
	local now = os.clock()
	local stamina = num(player, "Stamina")
	local brokenLeg = flag(player, "BrokenLeg")
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local usingItem = character:GetAttribute("UseAnim") ~= nil
	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	local sprinting = st.sprintIntent and moving and stamina > 0 and not brokenLeg and not usingItem and stance == "Stand"
	if sprinting then
		stamina = math.max(0, stamina - S.SprintDrain * dt)
		st.lastStaminaUse = now
	elseif now - st.lastStaminaUse >= S.StaminaRegenDelay then
		local mult = (food < 25 or water < 25) and S.HungryStaminaRegenMult or 1
		stamina = math.min(S.StaminaMax, stamina + S.StaminaRegen * mult * dt)
	end
	setAttr(player, "Stamina", stamina)
	local speed = sprinting and M.SprintSpeed or M.WalkSpeed
	if usingItem then
		speed = math.min(speed, Config.Use.WalkSpeed)
	end
	if brokenLeg then
		speed = math.min(speed, M.BrokenLegSpeed)
	end
	if stance == "Crouch" then
		speed = math.min(speed, M.CrouchSpeed)
	elseif stance == "Prone" then
		speed = math.min(speed, M.ProneSpeed)
	end
	humanoid.WalkSpeed = speed
	humanoid.UseJumpPower = true
	humanoid.JumpPower = (stamina >= S.JumpCost and not brokenLeg and stance == "Stand") and M.JumpPower or 0

	-- Falling (server-side ground raycast, so clients can't skip fall damage)
	groundParams.FilterDescendantsInstances = { character }
	local down = workspace:Raycast(hrp.Position, Vector3.new(0, -6, 0), groundParams)
	local onGround = down ~= nil and (hrp.Position.Y - down.Position.Y) <= humanoid.HipHeight + hrp.Size.Y / 2 + 0.6
	if not onGround then
		if not st.airborne then
			st.airborne = true
			st.peakY = hrp.Position.Y
		end
		st.peakY = math.max(st.peakY, hrp.Position.Y)
	elseif st.airborne then
		st.airborne = false
		local drop = st.peakY - hrp.Position.Y
		local inWater = down and down.Material == Enum.Material.Water
		if drop > S.FallSafeHeight and not inWater and humanoid:GetState() ~= Enum.HumanoidStateType.Swimming then
			SurvivalService.damage(player, (drop - S.FallSafeHeight) * S.FallDamagePerStud, "Fall")
			if drop >= S.FallBreakLegHeight then
				setAttr(player, "BrokenLeg", true)
			end
		end
	end

	-- Bleeding --------------------------------------------------------------
	if flag(player, "Bleeding") then
		damage += S.BleedDamage * dt
	end

	-- Immunity / sickness / infection --------------------------------------
	local immunity = num(player, "Immunity")
	local infected = flag(player, "Infected")
	if st.inToxic and not flag(player, "GasMask") then
		immunity = math.max(0, immunity - S.ToxicDrain * dt)
	elseif immunity > 0 and not infected and food >= S.RegenThreshold and water >= S.RegenThreshold then
		immunity = math.min(S.ImmunityMax, immunity + S.ImmunityRegen * dt)
	end
	setAttr(player, "Immunity", immunity)

	if immunity <= 0 and not infected then
		-- Stage 1: sick. Blurry vision + coughing (client effects), then infection.
		setAttr(player, "Sick", true)
		local sickTime = num(player, "SickTime") + dt
		setAttr(player, "SickTime", sickTime)
		if sickTime >= S.SickDuration then
			setAttr(player, "Infected", true)
			infected = true
		end
	elseif immunity > 0 and not infected and flag(player, "Sick") then
		setAttr(player, "Sick", false)
		setAttr(player, "SickTime", 0)
	end
	if infected then
		-- Stage 2: infected. Health drains until cured with antibiotics/vaccine.
		setAttr(player, "Sick", true)
		damage += S.InfectedDamage * dt
	end
	if flag(player, "Sick") and now >= st.coughAt then
		st.coughAt = now + S.CoughIntervalMin + math.random() * (S.CoughIntervalMax - S.CoughIntervalMin)
		cough(character)
	end

	-- Heat & wetness (cold maps only) ---------------------------------------
	if cold then
		local wet = num(player, "Wetness")
		local waterproof = num(player, "GearWaterproof")
		if st.inWater then
			wet = 100
		elseif st.nearFire then
			wet -= S.DryNearFire * dt
		elseif raining and not st.indoors then
			wet += S.WetFromRain * (1 - waterproof) * dt
		elseif st.indoors then
			wet -= S.DryIndoors * dt
		else
			wet -= S.DryOutdoors * dt
		end
		wet = math.clamp(wet, 0, 100)
		setAttr(player, "Wetness", wet)

		local warmth = num(player, "Warmth")
		local gear = num(player, "GearWarmth")
		local loss = S.ColdBaseLoss * math.max(0.05, 1 - gear * S.WarmthFromClothingPerPoint)
		loss *= 1 + (S.WetLossMult - 1) * (wet / 100)
		if st.nearFire then
			warmth += S.FireWarmGain * dt
		elseif st.indoors then
			warmth += (S.IndoorWarmGain - loss * 0.25) * dt
		else
			warmth -= loss * dt
		end
		warmth = math.clamp(warmth, 0, S.WarmthMax)
		setAttr(player, "Warmth", warmth)
		setAttr(player, "Cold", warmth < 30)
		if warmth <= 0 then
			damage += S.FreezingDamage * dt
		end
	end

	-- Heal over time (rags, bandages, medkits) ------------------------------
	local healing = 0
	for i = #st.heals, 1, -1 do
		local h = st.heals[i]
		local step = math.min(dt, h.left)
		healing += h.rate * step
		h.left -= step
		if h.left <= 0 then
			table.remove(st.heals, i)
		end
	end
	if healing > 0 then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + healing)
	end
	setAttr(player, "Healing", #st.heals > 0)

	-- Natural regen ---------------------------------------------------------
	if
		damage == 0
		and food >= S.RegenThreshold
		and water >= S.RegenThreshold
		and not flag(player, "Bleeding")
		and humanoid.Health < humanoid.MaxHealth
	then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + S.RegenPerSecond * dt)
	end

	if damage > 0 then
		humanoid:TakeDamage(damage)
	end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.MaxHealth = 100
	local saved = player:GetAttribute("SavedHealth") :: number?
	humanoid.Health = saved or 100
	setAttr(player, "SavedHealth", nil)
	humanoid.WalkSpeed = M.WalkSpeed
	humanoid.UseJumpPower = true
	humanoid.JumpPower = M.JumpPower
	local st = states[player]
	if st then
		st.airborne = false
		st.sprintIntent = false
		table.clear(st.heals)
	end
end

function SurvivalService.start()
	InventoryService.applyUse = applyUse

	Remotes.MovementIntent.OnServerEvent:Connect(function(player, kind, value)
		local st = states[player]
		if not st then
			return
		end
		if kind == "Sprint" and typeof(value) == "boolean" then
			st.sprintIntent = value
		elseif kind == "Jump" then
			local stamina = num(player, "Stamina")
			if stamina >= S.JumpCost then
				setAttr(player, "Stamina", stamina - S.JumpCost)
				st.lastStaminaUse = os.clock()
			end
		end
	end)

	-- 10 updates per second is plenty for survival stats.
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = math.min(acc, 0.5)
		acc = 0
		for player, st in states do
			updatePlayer(player, st, step)
		end
	end)
end

-- Called by Main once the player's data is loaded.
function SurvivalService.track(player: Player)
	states[player] = {
		sprintIntent = false,
		lastStaminaUse = 0,
		airborne = false,
		peakY = 0,
		envTimer = 0,
		coughAt = 0,
		indoors = false,
		inWater = false,
		nearFire = false,
		inToxic = false,
		vals = newVals(),
		heals = {},
	}
	player.CharacterAdded:Connect(function(c)
		onCharacter(player, c)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

function SurvivalService.untrack(player: Player)
	states[player] = nil
end

return SurvivalService
