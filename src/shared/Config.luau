--!strict
-- All tunable numbers for the core mechanics live here.
-- Change a value, sync with Rojo, playtest. Nothing else needs editing.

local Config = {}

Config.Inventory = {
	CellSize = 44, -- pixels per grid cell in the UI
	PocketsSize = { w = 5, h = 3 }, -- the grid you always have, even naked
	PickupRadius = 7, -- studs: how close ground items must be to show in "Nearby"
	MaxActionsPerSecond = 20, -- remote rate limit per player
}

Config.Loot = {
	RespawnMin = 300, -- seconds before an emptied loot spawn can refill
	RespawnMax = 600,
	PlayerBlockRadius = 60, -- a spawn won't refill while a player is this close
	DroppedItemLifetime = 900, -- seconds a player-dropped item stays on the ground
	CheckInterval = 10,
}

Config.Movement = {
	WalkSpeed = 12,
	SprintSpeed = 20,
	BrokenLegSpeed = 7,
	JumpPower = 42,
}

Config.Survival = {
	TickRate = 1, -- server survival update every N seconds

	-- Food / water drain per second (100 = full)
	FoodDrain = 100 / (45 * 60), -- empty after ~45 min
	WaterDrain = 100 / (30 * 60), -- empty after ~30 min
	StarvingDamage = 0.5, -- hp per second when food or water is 0

	-- Natural healing only when well fed and hydrated
	RegenThreshold = 70,
	RegenPerSecond = 0.15,

	-- Stamina
	StaminaMax = 100,
	SprintDrain = 12, -- per second
	JumpCost = 10,
	StaminaRegen = 18, -- per second after the delay
	StaminaRegenDelay = 1.2,
	HungryStaminaRegenMult = 0.5, -- regen when food or water < 25

	-- Bleeding
	BleedDamage = 0.6, -- hp per second
	BleedChanceZombie = 0.25,
	BleedChanceGun = 1.0,
	BleedChanceMelee = 0.5,
	BleedChanceFall = 0.3,

	-- Falling
	FallSafeHeight = 18, -- studs
	FallDamagePerStud = 2.2,
	FallBreakLegHeight = 32,

	-- Immunity (green bar)
	ImmunityMax = 100,
	ImmunityRegen = 0.08, -- per second, only when fed/hydrated above RegenThreshold
	ImmunityZombieHitMin = 6,
	ImmunityZombieHitMax = 14,
	ToxicDrain = 2.5, -- per second inside a toxic zone without a gas mask
	SickDuration = 60, -- seconds at 0 immunity with debuffs before becoming Infected
	InfectedDamage = 0.5, -- hp per second while Infected
	CoughIntervalMin = 7,
	CoughIntervalMax = 14,
	CoughSoundId = "", -- TODO: put a cough sound asset id here (rbxassetid://...)

	-- Heat (only on maps with workspace attribute Cold = true)
	WarmthMax = 100,
	ColdBaseLoss = 0.9, -- per second outdoors with zero clothing warmth
	WarmthFromClothingPerPoint = 0.012, -- each clothing warmth point reduces loss
	WetLossMult = 2.5, -- fully soaked multiplies warmth loss by this
	FireWarmGain = 4, -- per second near a fire
	IndoorWarmGain = 0.4,
	FreezingDamage = 0.6, -- hp per second at 0 warmth
	WetFromRain = 1.2, -- wetness per second outdoors while raining
	DryNearFire = 6,
	DryIndoors = 0.6,
	DryOutdoors = 0.15,
}

Config.CombatLog = {
	BodyLingerSeconds = 30,
}

Config.Data = {
	StoreName = "PlayerData_v1",
	AutosaveInterval = 120,
	SessionLockTimeout = 90, -- a lock older than this is considered stale
}

return Config
