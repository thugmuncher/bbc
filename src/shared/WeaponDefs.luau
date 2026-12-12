--!strict
-- Weapon, magazine, ammo, attachment and armor stats. The matching inventory
-- items (name, size, color) are in ItemDefs; this file is the combat numbers.
-- Health is 100. Tuned to feel fast and forgiving like Unturned.

export type Gun = {
	kind: "Gun",
	slot: string, -- Primary = big (primary slot only); Secondary = small (either slot)
	damage: number, -- per bullet (per pellet for shotguns)
	headMult: number,
	limbMult: number,
	rpm: number,
	modes: { string }, -- "Auto" | "Semi" | "Bolt" | "Pump"
	pellets: number,
	mag: string?, -- magazine item id it takes (nil = internal tube, loads loose ammo)
	ammo: string, -- ammo item id
	internal: number?, -- tube capacity for internal-magazine guns
	reload: number, -- seconds (per shell for tube guns)
	draw: number, -- seconds to pull it out
	ads: number, -- seconds to aim down sights
	recoilV: number, -- degrees of climb per shot
	recoilH: number, -- degrees of random sideways kick
	spreadHip: number, -- degrees
	spreadAds: number,
	speed: number, -- bullet speed, studs/s
	range: number, -- studs before the bullet is gone
	falloffStart: number, -- damage starts dropping after this distance...
	falloffMin: number, -- ...down to this fraction at max range
	slots: { [string]: { string } }, -- attachment slot -> allowed attachment ids
	soundRange: number,
}

export type Melee = {
	kind: "Melee",
	slot: string,
	damage: number,
	headMult: number,
	cooldown: number,
	range: number,
	draw: number,
}

export type Attachment = {
	slot: string, -- Optic | Grip | Muzzle
	zoom: number?, -- magnification (optics)
	zoomMax: number?, -- variable zoom optics
	altSight: boolean?, -- ACOG hybrid: has a red dot on top to switch to
	recoilV: number?, -- multipliers
	recoilH: number?,
	reload: number?,
	draw: number?,
	ads: number?,
	spreadHip: number?,
	soundRange: number?,
	speed: number?,
	hideFlash: boolean?,
	laser: boolean?, -- tactical: projects a laser
	light: boolean?, -- tactical: has a flashlight
}

export type Mag = { capacity: number, ammo: string }
-- reduction = share of bullet damage stopped, melee = share of melee and
-- zombie damage stopped. area: Head | Body | Limb.
export type Armor = { reduction: number, melee: number, area: string }

local OPTICS_ALL = { "CombatOptic", "Holographic", "ACOG", "ACOGHybrid", "PSO1", "BlueSteel" }
local OPTICS_CQB = { "CombatOptic", "Holographic" }
local OPTICS_LONG = { "ACOG", "ACOGHybrid", "PSO1", "BlueSteel" }
local GRIPS = { "VerticalGrip", "HorizontalGrip", "MobilityGrip" }
local MUZZLES = { "Suppressor", "SpecializedSuppressor" }
local TACTICAL = { "Laser", "TacticalLight", "LaserLight" }

local Guns: { [string]: Gun } = {
	Pistol = {
		kind = "Gun", slot = "Secondary", damage = 26, headMult = 2, limbMult = 0.75,
		rpm = 420, modes = { "Semi" }, pellets = 1, mag = "PistolMag", ammo = "Ammo9mm",
		reload = 1.6, draw = 0.35, ads = 0.16, recoilV = 1.6, recoilH = 0.7,
		spreadHip = 2.0, spreadAds = 0.25, speed = 1000, range = 400, falloffStart = 80, falloffMin = 0.5,
		slots = { Optic = { "CombatOptic" }, Muzzle = MUZZLES, Tactical = TACTICAL }, soundRange = 300,
	},
	Shotgun = {
		kind = "Gun", slot = "Primary", damage = 12, headMult = 1.5, limbMult = 0.8,
		rpm = 75, modes = { "Pump" }, pellets = 8, mag = nil, ammo = "Shells12g", internal = 6,
		reload = 0.5, draw = 0.6, ads = 0.22, recoilV = 5, recoilH = 1.5,
		spreadHip = 4.5, spreadAds = 3.2, speed = 750, range = 160, falloffStart = 25, falloffMin = 0.25,
		slots = { Optic = OPTICS_CQB, Grip = GRIPS, Muzzle = MUZZLES, Tactical = TACTICAL }, soundRange = 450,
	},
	AKRifle = {
		kind = "Gun", slot = "Primary", damage = 30, headMult = 2, limbMult = 0.75,
		rpm = 600, modes = { "Auto", "Semi" }, pellets = 1, mag = "AKMag", ammo = "Ammo762",
		reload = 2.3, draw = 0.65, ads = 0.24, recoilV = 1.5, recoilH = 0.8,
		spreadHip = 3.0, spreadAds = 0.22, speed = 1700, range = 1000, falloffStart = 200, falloffMin = 0.6,
		slots = { Optic = OPTICS_ALL, Grip = GRIPS, Muzzle = MUZZLES, Tactical = TACTICAL }, soundRange = 600,
	},
	MarksmanRifle = {
		kind = "Gun", slot = "Primary", damage = 48, headMult = 2.2, limbMult = 0.8,
		rpm = 260, modes = { "Semi" }, pellets = 1, mag = "DMRMag", ammo = "Ammo308",
		reload = 2.5, draw = 0.75, ads = 0.28, recoilV = 3, recoilH = 0.8,
		spreadHip = 3.5, spreadAds = 0.08, speed = 2300, range = 1600, falloffStart = 350, falloffMin = 0.7,
		slots = { Optic = OPTICS_ALL, Grip = GRIPS, Muzzle = MUZZLES, Tactical = TACTICAL }, soundRange = 800,
	},
	BoltRifle = {
		kind = "Gun", slot = "Primary", damage = 85, headMult = 2.5, limbMult = 0.85,
		rpm = 48, modes = { "Bolt" }, pellets = 1, mag = "SniperMag", ammo = "Ammo308",
		reload = 2.8, draw = 0.85, ads = 0.32, recoilV = 6, recoilH = 1.2,
		spreadHip = 5, spreadAds = 0.02, speed = 3000, range = 2600, falloffStart = 600, falloffMin = 0.8,
		slots = { Optic = OPTICS_LONG, Muzzle = MUZZLES }, soundRange = 1000,
	},
}

local MeleeWeapons: { [string]: Melee } = {
	Knife = { kind = "Melee", slot = "Secondary", damage = 30, headMult = 1.5, cooldown = 0.45, range = 5.5, draw = 0.25 },
	Axe = { kind = "Melee", slot = "Secondary", damage = 52, headMult = 1.5, cooldown = 0.95, range = 6.5, draw = 0.5 },
}

local Attachments: { [string]: Attachment } = {
	-- Optics
	CombatOptic = { slot = "Optic", zoom = 1.25 },
	Holographic = { slot = "Optic", zoom = 1.25 },
	ACOG = { slot = "Optic", zoom = 4 },
	ACOGHybrid = { slot = "Optic", zoom = 4, altSight = true },
	PSO1 = { slot = "Optic", zoom = 4 },
	BlueSteel = { slot = "Optic", zoom = 4, zoomMax = 8 },
	-- Grips
	VerticalGrip = { slot = "Grip", recoilV = 0.72 },
	HorizontalGrip = { slot = "Grip", recoilH = 0.6, spreadHip = 0.85 },
	MobilityGrip = { slot = "Grip", reload = 0.8, draw = 0.65, ads = 0.65 },
	-- Muzzles
	Suppressor = { slot = "Muzzle", soundRange = 0.35, recoilV = 0.92, speed = 0.95, hideFlash = true },
	SpecializedSuppressor = { slot = "Muzzle", soundRange = 0.18, recoilV = 0.82, recoilH = 0.85, hideFlash = true },
	-- Tactical (rail): lasers tighten hipfire; lights light the way. L toggles.
	Laser = { slot = "Tactical", spreadHip = 0.7, laser = true },
	TacticalLight = { slot = "Tactical", light = true },
	LaserLight = { slot = "Tactical", spreadHip = 0.7, laser = true, light = true },
}

local Mags: { [string]: Mag } = {
	PistolMag = { capacity = 15, ammo = "Ammo9mm" },
	AKMag = { capacity = 30, ammo = "Ammo762" },
	DMRMag = { capacity = 10, ammo = "Ammo308" },
	SniperMag = { capacity = 5, ammo = "Ammo308" },
}

local Armor: { [string]: Armor } = {
	-- Helmets
	RiotHelmet = { reduction = 0.15, melee = 0.6, area = "Head" },
	TacticalHelmet = { reduction = 0.25, melee = 0.3, area = "Head" },
	MilitaryHelmet = { reduction = 0.35, melee = 0.35, area = "Head" },
	SpecOpsHelmet = { reduction = 0.5, melee = 0.45, area = "Head" },
	AssaultHelmet = { reduction = 0.6, melee = 0.6, area = "Head" },
	-- Vests
	TacticalVest = { reduction = 0.06, melee = 0.1, area = "Body" },
	AssaultVest = { reduction = 0.08, melee = 0.1, area = "Body" },
	StabVest = { reduction = 0.12, melee = 0.6, area = "Body" },
	CivilianVest = { reduction = 0.25, melee = 0.3, area = "Body" },
	MilitaryVest = { reduction = 0.4, melee = 0.4, area = "Body" },
	SpecOpsVest = { reduction = 0.48, melee = 0.45, area = "Body" },
	-- Militia kevlar clothing
	KevlarCoat = { reduction = 0.18, melee = 0.3, area = "Body" },
	KevlarPants = { reduction = 0.2, melee = 0.3, area = "Limb" },
}

local WeaponDefs = {
	Guns = Guns,
	Melee = MeleeWeapons,
	Attachments = Attachments,
	Mags = Mags,
	Armor = Armor,
	AttachSlots = { "Optic", "Grip", "Muzzle", "Tactical" },
}

function WeaponDefs.weapon(id: string): (Gun | Melee)?
	return Guns[id] or MeleeWeapons[id]
end

-- Gun stats with attachments applied. `attachments` maps slot -> item id.
function WeaponDefs.effective(id: string, attachments: { [string]: string? }): Gun?
	local base = Guns[id]
	if not base then
		return nil
	end
	local g = table.clone(base)
	for _, slot in WeaponDefs.AttachSlots do
		local aid = attachments[slot]
		local a = aid and Attachments[aid]
		if a then
			g.recoilV *= a.recoilV or 1
			g.recoilH *= a.recoilH or 1
			g.reload *= a.reload or 1
			g.draw *= a.draw or 1
			g.ads *= a.ads or 1
			g.spreadHip *= a.spreadHip or 1
			g.soundRange *= a.soundRange or 1
			g.speed *= a.speed or 1
		end
	end
	return g
end

-- Can this attachment go on this gun?
function WeaponDefs.allows(gunId: string, attachId: string): boolean
	local g = Guns[gunId]
	local a = Attachments[attachId]
	local allowed = g and a and g.slots[a.slot]
	return allowed ~= nil and table.find(allowed, attachId) ~= nil
end

-- Bullet gravity in studs/s^2 (lower than world gravity: 1 stud is small).
WeaponDefs.BulletGravity = 60

return WeaponDefs
