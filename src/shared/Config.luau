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

	-- Stances (C = crouch, Z = prone) and leaning (hold Q / E)
	CrouchSpeed = 7,
	ProneSpeed = 2.6,
	CrouchHipDrop = 1.05, -- how much lower the body sits when crouched
	LeanAngle = 16, -- degrees the upper body and camera tilt
	LeanOffset = 1.15, -- studs the camera slides sideways
}

-- Optional real stance animations (Animation Editor ids). Empty = the built-in
-- procedural poses are used.
Config.StanceAnimations = {
	CrouchIdle = "",
	CrouchWalk = "",
	ProneIdle = "",
	ProneCrawl = "",
}

Config.Survival = {
	TickRate = 1, -- server survival update every N seconds

	-- Food / water drain per second (100 = full)
	FoodDrain = 100 / (70 * 60), -- empty after ~70 min
	WaterDrain = 100 / (50 * 60), -- empty after ~50 min
	StarvingDamage = 0.3, -- hp per second when food or water is 0

	-- Natural healing only when well fed and hydrated
	RegenThreshold = 50,
	RegenPerSecond = 0.4,

	-- Stamina
	StaminaMax = 100,
	SprintDrain = 12, -- per second
	JumpCost = 10,
	StaminaRegen = 25, -- per second after the delay
	StaminaRegenDelay = 0.8,
	HungryStaminaRegenMult = 0.5, -- regen when food or water < 25

	-- Bleeding
	BleedDamage = 0.35, -- hp per second
	BleedChanceZombie = 0.15,
	BleedChanceGun = 0.6,
	BleedChanceMelee = 0.35,
	BleedChanceFall = 0.15,

	-- Falling
	FallSafeHeight = 22, -- studs
	FallDamagePerStud = 1.6,
	FallBreakLegHeight = 38,

	-- Immunity (green bar)
	ImmunityMax = 100,
	ImmunityRegen = 0.15, -- per second, only when fed/hydrated above RegenThreshold
	ImmunityZombieHitMin = 6,
	ImmunityZombieHitMax = 14,
	ToxicDrain = 1.8, -- per second inside a toxic zone without a gas mask
	SickDuration = 120, -- seconds at 0 immunity with debuffs before becoming Infected
	InfectedDamage = 0.25, -- hp per second while Infected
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
	FreezingDamage = 0.4, -- hp per second at 0 warmth
	WetFromRain = 1.2, -- wetness per second outdoors while raining
	DryNearFire = 6,
	DryIndoors = 0.6,
	DryOutdoors = 0.15,
}

-- While using an item (eating, wrapping a rag...) you can walk but not sprint.
Config.Use = {
	WalkSpeed = 8,
}

-- Optional real animations. Make one in Studio's Animation Editor, publish it,
-- and paste its id here (e.g. "rbxassetid://123"). Left empty, the built-in
-- procedural animation is used instead, so everything works without uploads.
Config.UseAnimations = {
	Wrap = "", -- rags, bandages, splints
	Eat = "",
	Drink = "",
	Pills = "", -- antibiotics, vaccine
	Medkit = "",
}

-- Gunshot sounds per weapon id (rbxassetid://...). Empty = silent.
-- Pick sounds in the Creator Store and paste their ids here.
Config.WeaponSounds = {
	Pistol = "",
	Shotgun = "",
	AKRifle = "",
	MarksmanRifle = "",
	BoltRifle = "",
}

-- Day / night. Nights are truly dark: bring a flashlight or night vision.
Config.DayNight = {
	Enabled = true,
	DayMinutes = 40, -- real minutes from 06:00 to 18:00
	NightMinutes = 15, -- real minutes from 18:00 to 06:00
	StartTime = 9, -- clock time when a server starts
}

-- Camo pattern images. Upload each PNG from assets/camo/ (Creator Hub >
-- Decals or Images) and paste its id here, e.g. DesertCamo = "1234567".
-- Empty = the item shows the pattern's base colour instead.
Config.CamoTextures = {
	DesertCamo = "",
	SnowCamo = "",
	SnowWoodland = "",
	JetBlackWhite = "",
	OakGreen = "",
	OakBrown = "",
	Flora = "",
	Berezka = "",
	TTsKO = "",
	Partizan = "",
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
