--!strict
-- Builds 3D weapon models out of parts, with attachments mounted. Used for the
-- first-person viewmodel and for guns in other players' hands.
--
-- Gun space: origin = right hand on the pistol grip, -Z = forward (barrel),
-- +Y = up. Scopes are real geometry: a tube, glass lenses, a 3D reticle inside
-- and (for magnified scopes) an eyepiece ring that blacks out everything around
-- the lens while aiming, so you really look *through* the scope.
--
-- Swap in Blender models later: keep the same point names (see Info).

local WeaponDefs = require(script.Parent.WeaponDefs)

export type Info = {
	eye: Vector3, -- where your eye goes when aiming (camera position)
	eyeAlt: Vector3?, -- second sight (ACOG hybrid's red dot)
	muzzle: Vector3,
	leftHand: Vector3,
	slotPoints: { [string]: Vector3 }, -- Optic / Grip / Muzzle / Mag, for the attachment screen
	eyepiece: { BasePart }, -- black ring parts, only shown while scoped in
	magnified: boolean,
	lens: Vector3?, -- center of the rear lens (magnified scopes)
	lensRadius: number?,
}

local GunModels = {}

local METAL = Color3.fromRGB(38, 39, 41)
local METAL2 = Color3.fromRGB(58, 60, 62)
local WOOD = Color3.fromRGB(110, 66, 36)
local POLY = Color3.fromRGB(30, 31, 30)
local GLASS = Color3.fromRGB(150, 190, 210)
local RED = Color3.fromRGB(255, 40, 30)
local AMBER = Color3.fromRGB(255, 150, 30)
local BLACK = Color3.new(0, 0, 0)

type Builder = {
	model: Model,
	root: BasePart,
	base: CFrame, -- offset applied to everything added (for attachments)
}

local function newBuilder(name: string): Builder
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.05, 0.05, 0.05)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Massless = true
	root.Anchored = true
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root
	return { model = model, root = root, base = CFrame.identity }
end

local function add(b: Builder, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = b.base * cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Anchored = false
	if shape then
		p.Shape = shape
	end
	local w = Instance.new("WeldConstraint")
	w.Part0 = b.root
	w.Part1 = p
	w.Parent = p
	p.Parent = b.model
	return p
end

-- Cylinder along Z (Roblox cylinders run along X, so rotate).
local function cyl(b: Builder, name: string, radius: number, length: number, center: Vector3, color: Color3, material: Enum.Material?): Part
	return add(
		b,
		name,
		Vector3.new(length, radius * 2, radius * 2),
		CFrame.new(center) * CFrame.Angles(0, math.pi / 2, 0),
		color,
		material,
		Enum.PartType.Cylinder
	)
end

-- Hollow tube along Z (you can see through it): a ring of thin slats.
local function tube(b: Builder, name: string, radius: number, length: number, center: Vector3, color: Color3, material: Enum.Material?)
	local n = 14
	local width = 2 * radius * math.tan(math.pi / n) * 1.12
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		add(b, name, Vector3.new(width, 0.018, length), CFrame.new(center) * CFrame.Angles(0, 0, a) * CFrame.new(0, radius, 0), color, material)
	end
end

-- Hollow square housing along Z.
local function box(b: Builder, name: string, w: number, h: number, length: number, center: Vector3, color: Color3, material: Enum.Material?)
	local t = 0.02
	add(b, name, Vector3.new(w, t, length), CFrame.new(center + Vector3.new(0, h / 2, 0)), color, material)
	add(b, name, Vector3.new(w, t, length), CFrame.new(center - Vector3.new(0, h / 2, 0)), color, material)
	add(b, name, Vector3.new(t, h, length), CFrame.new(center + Vector3.new(w / 2, 0, 0)), color, material)
	add(b, name, Vector3.new(t, h, length), CFrame.new(center - Vector3.new(w / 2, 0, 0)), color, material)
end

-- Thin glowing/flat reticle bar in the lens plane (XY), centered at `at`.
local function bar(b: Builder, at: Vector3, w: number, h: number, angle: number, color: Color3, neon: boolean)
	local p = add(b, "Reticle", Vector3.new(w, h, 0.001), CFrame.new(at) * CFrame.Angles(0, 0, angle), color, if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	p.CastShadow = false
end

local function dot(b: Builder, at: Vector3, r: number, color: Color3)
	-- flat disc facing the eye (cylinder axis along Z)
	add(b, "Reticle", Vector3.new(0.001, r * 2, r * 2), CFrame.new(at) * CFrame.Angles(0, math.pi / 2, 0), color, Enum.Material.Neon, Enum.PartType.Cylinder)
end

local function glass(b: Builder, radius: number, at: Vector3)
	local g = cyl(b, "Lens", radius, 0.004, at, GLASS, Enum.Material.Glass)
	g.Transparency = 0.82
end

-- Black ring around the eyepiece: N boxes whose inner edges form the opening.
local function eyepiece(b: Builder, center: Vector3, inner: number): { BasePart }
	local parts: { BasePart } = {}
	local n = 28
	local outer = 4
	local width = 2 * outer * math.tan(math.pi / n) * 1.08
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local mid = (inner + outer) / 2
		local p = add(
			b,
			"Eyepiece",
			Vector3.new(width, outer - inner, 0.002),
			CFrame.new(center) * CFrame.Angles(0, 0, a) * CFrame.new(0, mid, 0),
			BLACK,
			Enum.Material.SmoothPlastic
		)
		p.Transparency = 1
		table.insert(parts, p)
	end
	return parts
end

---------------------------------------------------------------------------
-- Optics. Built at the optic mount (origin), sight axis at +height.
-- Return eye point(s) in mount space and the eyepiece ring.
---------------------------------------------------------------------------

type OpticResult = { eye: Vector3, eyeAlt: Vector3?, eyepiece: { BasePart }, magnified: boolean, lens: Vector3?, lensRadius: number? }

local Optics: { [string]: (b: Builder) -> OpticResult } = {}

Optics.CombatOptic = function(b)
	local h = 0.13
	add(b, "Mount", Vector3.new(0.12, 0.08, 0.28), CFrame.new(0, 0.04, 0), METAL)
	tube(b, "Body", 0.085, 0.34, Vector3.new(0, h, 0), POLY, Enum.Material.Metal)
	glass(b, 0.07, Vector3.new(0, h, -0.17))
	dot(b, Vector3.new(0, h, -0.172), 0.0045, RED)
	return { eye = Vector3.new(0, h, 1.05), eyepiece = {}, magnified = false }
end

Optics.Holographic = function(b)
	local h = 0.15
	add(b, "Base", Vector3.new(0.2, 0.06, 0.42), CFrame.new(0, 0.03, 0), POLY, Enum.Material.Metal)
	-- open window frame (top + sides) like a real holo
	add(b, "Hood", Vector3.new(0.22, 0.025, 0.28), CFrame.new(0, h + 0.1, -0.02), POLY, Enum.Material.Metal)
	add(b, "SideL", Vector3.new(0.025, 0.2, 0.28), CFrame.new(-0.11, h, -0.02), POLY, Enum.Material.Metal)
	add(b, "SideR", Vector3.new(0.025, 0.2, 0.28), CFrame.new(0.11, h, -0.02), POLY, Enum.Material.Metal)
	local win = add(b, "Lens", Vector3.new(0.19, 0.16, 0.004), CFrame.new(0, h, -0.14), GLASS, Enum.Material.Glass)
	win.Transparency = 0.85
	-- ring of dots + center dot
	for i = 0, 23 do
		local a = i / 24 * math.pi * 2
		dot(b, Vector3.new(math.cos(a) * 0.032, h + math.sin(a) * 0.032, -0.142), 0.0028, RED)
	end
	dot(b, Vector3.new(0, h, -0.142), 0.0035, RED)
	return { eye = Vector3.new(0, h, 1.0), eyepiece = {}, magnified = false }
end

local function acogBody(b: Builder, h: number)
	add(b, "Mount", Vector3.new(0.16, 0.08, 0.36), CFrame.new(0, 0.04, 0), METAL)
	box(b, "Body", 0.2, 0.2, 0.42, Vector3.new(0, h, -0.02), Color3.fromRGB(70, 66, 52), Enum.Material.Metal)
	tube(b, "Objective", 0.11, 0.14, Vector3.new(0, h, -0.28), Color3.fromRGB(70, 66, 52), Enum.Material.Metal)
	tube(b, "Ocular", 0.08, 0.1, Vector3.new(0, h, 0.24), Color3.fromRGB(60, 56, 45), Enum.Material.Metal)
	glass(b, 0.07, Vector3.new(0, h, 0.29))
	glass(b, 0.095, Vector3.new(0, h, -0.35))
	-- amber chevron + drop line
	local z = -0.3
	bar(b, Vector3.new(-0.0055, h - 0.006, z), 0.0016, 0.014, math.rad(-35), AMBER, true)
	bar(b, Vector3.new(0.0055, h - 0.006, z), 0.0016, 0.014, math.rad(35), AMBER, true)
	bar(b, Vector3.new(0, h - 0.03, z), 0.0012, 0.035, 0, BLACK, false)
	for i = 1, 4 do
		bar(b, Vector3.new(0, h - 0.014 - i * 0.008, z), 0.012 - i * 0.002, 0.0011, 0, BLACK, false)
	end
end

Optics.ACOG = function(b)
	local h = 0.17
	acogBody(b, h)
	return { eye = Vector3.new(0, h, 1.2), eyepiece = eyepiece(b, Vector3.new(0, h, 0.3), 0.07), magnified = true, lens = Vector3.new(0, h, 0.3), lensRadius = 0.07 }
end

Optics.ACOGHybrid = function(b)
	local h = 0.17
	acogBody(b, h)
	-- mini red dot on top
	local h2 = h + 0.2
	add(b, "DotMount", Vector3.new(0.08, 0.06, 0.12), CFrame.new(0, h + 0.12, 0.08), METAL)
	tube(b, "DotBody", 0.05, 0.12, Vector3.new(0, h2, 0.08), POLY, Enum.Material.Metal)
	glass(b, 0.042, Vector3.new(0, h2, 0.02))
	dot(b, Vector3.new(0, h2, 0.018), 0.003, RED)
	return {
		eye = Vector3.new(0, h, 1.2),
		eyeAlt = Vector3.new(0, h2, 0.9),
		eyepiece = eyepiece(b, Vector3.new(0, h, 0.3), 0.07),
		magnified = true,
		lens = Vector3.new(0, h, 0.3),
		lensRadius = 0.07,
	}
end

Optics.PSO1 = function(b)
	local h = 0.2
	add(b, "SideRail", Vector3.new(0.05, 0.18, 0.4), CFrame.new(-0.12, 0.09, 0), METAL)
	tube(b, "Tube", 0.075, 0.75, Vector3.new(0, h, 0), POLY, Enum.Material.Metal)
	tube(b, "Objective", 0.1, 0.12, Vector3.new(0, h, -0.42), POLY, Enum.Material.Metal)
	tube(b, "Eyecup", 0.1, 0.12, Vector3.new(0, h, 0.42), Color3.fromRGB(20, 20, 20), Enum.Material.Rubber)
	add(b, "Turret", Vector3.new(0.09, 0.1, 0.09), CFrame.new(0, h + 0.1, 0), POLY, Enum.Material.Metal)
	glass(b, 0.068, Vector3.new(0, h, 0.37))
	glass(b, 0.09, Vector3.new(0, h, -0.47))
	-- chevron + horizontal stadia + rangefinder curve
	local z = -0.45
	bar(b, Vector3.new(-0.005, h - 0.006, z), 0.0013, 0.013, math.rad(-35), BLACK, false)
	bar(b, Vector3.new(0.005, h - 0.006, z), 0.0013, 0.013, math.rad(35), BLACK, false)
	for i = 1, 3 do
		bar(b, Vector3.new(0, h - 0.012 - i * 0.012, z), 0.0013, 0.008, math.rad(-35), BLACK, false)
		bar(b, Vector3.new(0.0046, h - 0.012 - i * 0.012, z), 0.0013, 0.008, math.rad(35), BLACK, false)
	end
	bar(b, Vector3.new(-0.04, h, z), 0.045, 0.0012, 0, BLACK, false)
	bar(b, Vector3.new(0.04, h, z), 0.045, 0.0012, 0, BLACK, false)
	for i = 0, 6 do
		local x = -0.06 + i * 0.006
		bar(b, Vector3.new(x, h - 0.035 + (i * 0.003) ^ 1.5 * 2, z), 0.0011, 0.0011, 0, BLACK, false)
	end
	return { eye = Vector3.new(0, h, 1.25), eyepiece = eyepiece(b, Vector3.new(0, h, 0.38), 0.068), magnified = true, lens = Vector3.new(0, h, 0.38), lensRadius = 0.068 }
end

Optics.BlueSteel = function(b)
	local h = 0.22
	local steel = Color3.fromRGB(32, 44, 64)
	add(b, "Rings", Vector3.new(0.12, 0.16, 0.5), CFrame.new(0, 0.08, 0), METAL)
	tube(b, "Tube", 0.07, 1.0, Vector3.new(0, h, 0), steel, Enum.Material.Metal)
	tube(b, "Objective", 0.12, 0.3, Vector3.new(0, h, -0.62), steel, Enum.Material.Metal)
	tube(b, "Ocular", 0.095, 0.22, Vector3.new(0, h, 0.56), steel, Enum.Material.Metal)
	tube(b, "ZoomRing", 0.1, 0.06, Vector3.new(0, h, 0.4), Color3.fromRGB(90, 110, 140), Enum.Material.Metal)
	add(b, "TurretTop", Vector3.new(0.08, 0.1, 0.08), CFrame.new(0, h + 0.1, -0.05), steel, Enum.Material.Metal)
	add(b, "TurretSide", Vector3.new(0.1, 0.08, 0.08), CFrame.new(0.1, h, -0.05), steel, Enum.Material.Metal)
	glass(b, 0.08, Vector3.new(0, h, 0.67))
	glass(b, 0.11, Vector3.new(0, h, -0.77))
	-- mil-dot crosshair
	local z = -0.75
	bar(b, Vector3.new(0, h, z), 0.22, 0.0008, 0, BLACK, false)
	bar(b, Vector3.new(0, h, z), 0.0008, 0.22, 0, BLACK, false)
	for i = -4, 4 do
		if i ~= 0 then
			dot(b, Vector3.new(i * 0.008, h, z - 0.0005), 0.0012, BLACK)
			dot(b, Vector3.new(0, h + i * 0.008, z - 0.0005), 0.0012, BLACK)
		end
	end
	-- thicker outer posts
	bar(b, Vector3.new(0.08, h, z), 0.06, 0.003, 0, BLACK, false)
	bar(b, Vector3.new(-0.08, h, z), 0.06, 0.003, 0, BLACK, false)
	bar(b, Vector3.new(0, h - 0.08, z), 0.003, 0.06, 0, BLACK, false)
	return { eye = Vector3.new(0, h, 1.5), eyepiece = eyepiece(b, Vector3.new(0, h, 0.68), 0.08), magnified = true, lens = Vector3.new(0, h, 0.68), lensRadius = 0.08 }
end

---------------------------------------------------------------------------
-- Grips and muzzles (origin at the mount)
---------------------------------------------------------------------------

local Grips: { [string]: (b: Builder) -> () } = {
	VerticalGrip = function(b)
		add(b, "Clamp", Vector3.new(0.12, 0.05, 0.2), CFrame.new(0, -0.025, 0), METAL)
		add(b, "Grip", Vector3.new(0.4, 0.11, 0.11), CFrame.new(0, -0.22, 0) * CFrame.Angles(0, 0, math.pi / 2), POLY, nil, Enum.PartType.Cylinder)
	end,
	HorizontalGrip = function(b)
		add(b, "Grip", Vector3.new(0.13, 0.1, 0.45), CFrame.new(0, -0.07, 0), Color3.fromRGB(70, 64, 50))
		add(b, "Stop", Vector3.new(0.13, 0.12, 0.05), CFrame.new(0, -0.12, -0.2), Color3.fromRGB(70, 64, 50))
	end,
	MobilityGrip = function(b)
		add(b, "Clamp", Vector3.new(0.12, 0.05, 0.2), CFrame.new(0, -0.025, 0), METAL)
		add(b, "Grip", Vector3.new(0.09, 0.26, 0.1), CFrame.new(0, -0.15, 0) * CFrame.Angles(math.rad(-20), 0, 0), Color3.fromRGB(70, 90, 70))
	end,
}

local Muzzles: { [string]: (b: Builder) -> number } = {
	Suppressor = function(b)
		cyl(b, "Suppressor", 0.075, 0.55, Vector3.new(0, 0, -0.27), POLY, Enum.Material.Metal)
		return 0.55
	end,
	SpecializedSuppressor = function(b)
		cyl(b, "Suppressor", 0.095, 0.85, Vector3.new(0, 0, -0.42), Color3.fromRGB(28, 32, 40), Enum.Material.Metal)
		cyl(b, "Cap", 0.1, 0.06, Vector3.new(0, 0, -0.84), METAL2, Enum.Material.Metal)
		return 0.85
	end,
}

---------------------------------------------------------------------------
-- Guns. Each returns its mount points; iron sight parts are named
-- "IronSight" and hidden when an optic is mounted.
---------------------------------------------------------------------------

type GunPoints = {
	eye: Vector3, -- iron sights
	muzzle: Vector3,
	leftHand: Vector3,
	optic: Vector3,
	grip: Vector3?,
	mag: Vector3?,
}

local Guns: { [string]: (b: Builder, hasMag: boolean) -> GunPoints } = {}

Guns.Pistol = function(b, hasMag)
	add(b, "Grip", Vector3.new(0.16, 0.42, 0.22), CFrame.new(0, -0.12, 0.02) * CFrame.Angles(math.rad(-12), 0, 0), POLY)
	add(b, "Frame", Vector3.new(0.16, 0.12, 0.7), CFrame.new(0, 0.13, -0.22), POLY)
	add(b, "Slide", Vector3.new(0.17, 0.15, 0.82), CFrame.new(0, 0.26, -0.26), METAL, Enum.Material.Metal)
	add(b, "Guard", Vector3.new(0.1, 0.04, 0.22), CFrame.new(0, 0.02, -0.2), POLY)
	add(b, "IronSight", Vector3.new(0.1, 0.04, 0.04), CFrame.new(0, 0.355, 0.1), METAL)
	add(b, "IronSight", Vector3.new(0.03, 0.04, 0.03), CFrame.new(0, 0.355, -0.63), METAL)
	if hasMag then
		add(b, "Mag", Vector3.new(0.12, 0.08, 0.16), CFrame.new(0, -0.34, 0.06), METAL)
	end
	return {
		eye = Vector3.new(0, 0.37, 0.85),
		muzzle = Vector3.new(0, 0.26, -0.7),
		leftHand = Vector3.new(-0.06, -0.1, 0.06),
		optic = Vector3.new(0, 0.335, -0.2),
		mag = Vector3.new(0, -0.32, 0.05),
	}
end

local function rifleCommon(b: Builder, wood: Color3, long: number)
	add(b, "Grip", Vector3.new(0.15, 0.42, 0.2), CFrame.new(0, -0.14, 0.04) * CFrame.Angles(math.rad(-18), 0, 0), POLY)
	add(b, "Receiver", Vector3.new(0.24, 0.28, 1.3), CFrame.new(0, 0.2, -0.45), METAL, Enum.Material.Metal)
	add(b, "Stock", Vector3.new(0.2, 0.32, 1.1), CFrame.new(0, 0.12, 0.75) * CFrame.Angles(math.rad(4), 0, 0), wood, Enum.Material.Wood)
	add(b, "Butt", Vector3.new(0.21, 0.42, 0.08), CFrame.new(0, 0.1, 1.3), POLY)
	add(b, "Handguard", Vector3.new(0.25, 0.24, 0.8 + long * 0.3), CFrame.new(0, 0.18, -1.45 - long * 0.15), wood, Enum.Material.Wood)
end

Guns.AKRifle = function(b, hasMag)
	rifleCommon(b, WOOD, 0)
	cyl(b, "Barrel", 0.055, 1.0, Vector3.new(0, 0.24, -2.3), METAL, Enum.Material.Metal)
	cyl(b, "GasTube", 0.05, 0.7, Vector3.new(0, 0.37, -1.6), METAL)
	add(b, "IronSight", Vector3.new(0.12, 0.08, 0.1), CFrame.new(0, 0.38, -0.45), METAL)
	add(b, "IronSight", Vector3.new(0.03, 0.13, 0.03), CFrame.new(0, 0.41, -2.55), METAL)
	if hasMag then
		add(b, "Mag", Vector3.new(0.14, 0.4, 0.28), CFrame.new(0, -0.12, -0.75) * CFrame.Angles(math.rad(14), 0, 0), Color3.fromRGB(110, 70, 40))
		add(b, "Mag", Vector3.new(0.14, 0.3, 0.26), CFrame.new(0, -0.42, -0.62) * CFrame.Angles(math.rad(30), 0, 0), Color3.fromRGB(110, 70, 40))
	end
	return {
		eye = Vector3.new(0, 0.475, 1.1),
		muzzle = Vector3.new(0, 0.24, -2.8),
		leftHand = Vector3.new(-0.02, 0.06, -1.5),
		optic = Vector3.new(0, 0.34, -0.55),
		grip = Vector3.new(0, 0.06, -1.55),
		mag = Vector3.new(0, -0.2, -0.75),
	}
end

Guns.MarksmanRifle = function(b, hasMag)
	rifleCommon(b, POLY, 1)
	cyl(b, "Barrel", 0.055, 1.3, Vector3.new(0, 0.24, -2.6), METAL, Enum.Material.Metal)
	add(b, "Rail", Vector3.new(0.14, 0.04, 1.4), CFrame.new(0, 0.36, -0.8), METAL)
	add(b, "IronSight", Vector3.new(0.1, 0.08, 0.06), CFrame.new(0, 0.42, -0.2), METAL)
	add(b, "IronSight", Vector3.new(0.03, 0.12, 0.03), CFrame.new(0, 0.44, -1.6), METAL)
	if hasMag then
		add(b, "Mag", Vector3.new(0.14, 0.38, 0.24), CFrame.new(0, -0.12, -0.7) * CFrame.Angles(math.rad(6), 0, 0), POLY)
	end
	return {
		eye = Vector3.new(0, 0.5, 1.1),
		muzzle = Vector3.new(0, 0.24, -3.25),
		leftHand = Vector3.new(-0.02, 0.06, -1.6),
		optic = Vector3.new(0, 0.38, -0.55),
		grip = Vector3.new(0, 0.06, -1.7),
		mag = Vector3.new(0, -0.2, -0.7),
	}
end

Guns.BoltRifle = function(b, hasMag)
	add(b, "Stock", Vector3.new(0.22, 0.3, 2.6), CFrame.new(0, 0.12, -0.3), WOOD, Enum.Material.Wood)
	add(b, "Grip", Vector3.new(0.15, 0.36, 0.2), CFrame.new(0, -0.1, 0.05) * CFrame.Angles(math.rad(-20), 0, 0), WOOD, Enum.Material.Wood)
	add(b, "Butt", Vector3.new(0.22, 0.46, 0.5), CFrame.new(0, 0.05, 1.05), WOOD, Enum.Material.Wood)
	cyl(b, "Action", 0.09, 0.9, Vector3.new(0, 0.3, -0.45), METAL, Enum.Material.Metal)
	cyl(b, "Barrel", 0.055, 1.9, Vector3.new(0, 0.3, -1.95), METAL, Enum.Material.Metal)
	add(b, "Bolt", Vector3.new(0.22, 0.04, 0.04), CFrame.new(0.13, 0.28, -0.1), METAL2, Enum.Material.Metal)
	add(b, "IronSight", Vector3.new(0.03, 0.1, 0.03), CFrame.new(0, 0.38, -2.8), METAL)
	add(b, "IronSight", Vector3.new(0.1, 0.06, 0.04), CFrame.new(0, 0.4, -0.95), METAL)
	if hasMag then
		add(b, "Mag", Vector3.new(0.13, 0.14, 0.3), CFrame.new(0, 0.0, -0.55), METAL)
	end
	return {
		eye = Vector3.new(0, 0.43, 0.9),
		muzzle = Vector3.new(0, 0.3, -2.9),
		leftHand = Vector3.new(-0.02, 0.05, -1.3),
		optic = Vector3.new(0, 0.39, -0.45),
		mag = Vector3.new(0, -0.05, -0.55),
	}
end

Guns.Shotgun = function(b, _hasMag)
	add(b, "Grip", Vector3.new(0.15, 0.4, 0.2), CFrame.new(0, -0.12, 0.04) * CFrame.Angles(math.rad(-18), 0, 0), POLY)
	add(b, "Receiver", Vector3.new(0.24, 0.3, 0.9), CFrame.new(0, 0.2, -0.3), METAL, Enum.Material.Metal)
	add(b, "Stock", Vector3.new(0.2, 0.32, 1.1), CFrame.new(0, 0.12, 0.7) * CFrame.Angles(math.rad(4), 0, 0), POLY)
	cyl(b, "Barrel", 0.07, 1.8, Vector3.new(0, 0.28, -1.65), METAL, Enum.Material.Metal)
	cyl(b, "Tube", 0.06, 1.5, Vector3.new(0, 0.12, -1.5), METAL)
	add(b, "Pump", Vector3.new(0.22, 0.2, 0.55), CFrame.new(0, 0.12, -1.35), WOOD, Enum.Material.Wood)
	add(b, "IronSight", Vector3.new(0.03, 0.03, 0.03), CFrame.new(0, 0.37, -2.5), Color3.fromRGB(230, 230, 220), Enum.Material.Neon)
	return {
		eye = Vector3.new(0, 0.39, 1.0),
		muzzle = Vector3.new(0, 0.28, -2.55),
		leftHand = Vector3.new(-0.02, 0.05, -1.35),
		optic = Vector3.new(0, 0.35, -0.35),
		grip = nil,
		mag = nil,
	}
end

-- Tactical (rail): emitters are named LaserEmitter / LightEmitter and face
-- forward (-Z); TacticalLights finds them to project the beam and light.
local function emitter(b: Builder, name: string, z: number, color: Color3, y: number?)
	local e = add(b, name, Vector3.new(0.05, 0.05, 0.02), CFrame.new(0, y or 0, z), color, Enum.Material.Neon)
	e.Transparency = 0.2
end

local Tacticals: { [string]: (b: Builder) -> () } = {
	Laser = function(b)
		add(b, "Laser", Vector3.new(0.08, 0.08, 0.2), CFrame.new(0, 0, 0), POLY)
		emitter(b, "LaserEmitter", -0.105, RED)
	end,
	TacticalLight = function(b)
		cyl(b, "Light", 0.05, 0.24, Vector3.new(0, 0, 0), POLY, Enum.Material.Metal)
		cyl(b, "Bezel", 0.06, 0.05, Vector3.new(0, 0, -0.12), METAL2, Enum.Material.Metal)
		emitter(b, "LightEmitter", -0.15, Color3.fromRGB(255, 250, 225))
	end,
	LaserLight = function(b)
		add(b, "Body", Vector3.new(0.12, 0.11, 0.26), CFrame.new(0, 0, 0), Color3.fromRGB(40, 44, 40))
		emitter(b, "LightEmitter", -0.135, Color3.fromRGB(255, 250, 225), 0.02)
		emitter(b, "LaserEmitter", -0.135, RED, -0.035)
	end,
}

local Melee: { [string]: (b: Builder) -> GunPoints } = {
	Knife = function(b)
		add(b, "Handle", Vector3.new(0.1, 0.12, 0.4), CFrame.new(0, 0, 0.05), POLY)
		add(b, "Guard", Vector3.new(0.22, 0.05, 0.04), CFrame.new(0, 0, -0.16), METAL)
		add(b, "Blade", Vector3.new(0.03, 0.14, 0.55), CFrame.new(0, 0.02, -0.45), Color3.fromRGB(180, 182, 185), Enum.Material.Metal)
		return { eye = Vector3.new(0, 0.3, 1), muzzle = Vector3.new(0, 0, -0.7), leftHand = Vector3.new(-0.5, -0.3, 0.3), optic = Vector3.zero }
	end,
	Axe = function(b)
		add(b, "Handle", Vector3.new(0.1, 0.1, 2.2), CFrame.new(0, 0, -0.75), WOOD, Enum.Material.Wood)
		add(b, "Head", Vector3.new(0.06, 0.5, 0.25), CFrame.new(0, 0.12, -1.8), Color3.fromRGB(170, 40, 35), Enum.Material.Metal)
		add(b, "Edge", Vector3.new(0.04, 0.55, 0.06), CFrame.new(0, 0.12, -1.95), Color3.fromRGB(190, 190, 195), Enum.Material.Metal)
		return { eye = Vector3.new(0, 0.3, 1), muzzle = Vector3.new(0, 0, -1.9), leftHand = Vector3.new(0, 0, -0.5), optic = Vector3.zero }
	end,
}

---------------------------------------------------------------------------

-- Side rail spot for lasers / lights: right side, near the front.
local function tacticalPoint(points: GunPoints): Vector3
	local back = if points.grip then points.grip.Z else points.optic.Z
	return Vector3.new(0.1, points.muzzle.Y - 0.04, back + (points.muzzle.Z - back) * 0.55)
end

-- attachments: slot -> item id ("Mag" only needs to be present)
function GunModels.build(weaponId: string, attachments: { [string]: string? }): (Model, Info)
	local b = newBuilder(weaponId)
	local gunBuilder = Guns[weaponId]
	local meleeBuilder = Melee[weaponId]
	local points: GunPoints
	if gunBuilder then
		points = gunBuilder(b, attachments.Mag ~= nil or (WeaponDefs.Guns[weaponId] and WeaponDefs.Guns[weaponId].internal ~= nil) == true)
	elseif meleeBuilder then
		points = meleeBuilder(b)
	else
		add(b, "Unknown", Vector3.new(0.2, 0.2, 1), CFrame.new(0, 0, -0.4), METAL)
		points = { eye = Vector3.new(0, 0.2, 1), muzzle = Vector3.new(0, 0, -1), leftHand = Vector3.new(0, 0, -0.6), optic = Vector3.zero }
	end

	local info: Info = {
		eye = points.eye,
		eyeAlt = nil,
		muzzle = points.muzzle,
		leftHand = points.leftHand,
		slotPoints = {},
		eyepiece = {},
		magnified = false,
	}
	if gunBuilder then
		info.slotPoints.Optic = points.optic + Vector3.new(0, 0.08, 0)
		info.slotPoints.Muzzle = points.muzzle
		if points.grip then
			info.slotPoints.Grip = points.grip
		end
		if points.mag then
			info.slotPoints.Mag = points.mag
		end
		info.slotPoints.Tactical = tacticalPoint(points)
	end

	-- Optic
	local opticId = attachments.Optic
	if opticId and Optics[opticId] then
		for _, p in b.model:GetChildren() do
			if p.Name == "IronSight" then
				(p :: BasePart).Transparency = 1
			end
		end
		b.base = CFrame.new(points.optic)
		local r = Optics[opticId](b)
		info.eye = points.optic + r.eye
		info.eyeAlt = if r.eyeAlt then points.optic + r.eyeAlt else nil
		info.eyepiece = r.eyepiece
		info.magnified = r.magnified
		info.lens = if r.lens then points.optic + r.lens else nil
		info.lensRadius = r.lensRadius
		b.base = CFrame.identity
	end
	-- Grip
	local gripId = attachments.Grip
	if gripId and Grips[gripId] and points.grip then
		b.base = CFrame.new(points.grip)
		Grips[gripId](b)
		b.base = CFrame.identity
		info.leftHand = points.grip + Vector3.new(0, -0.18, 0)
	end
	-- Tactical
	local tacId = attachments.Tactical
	if tacId and Tacticals[tacId] and gunBuilder then
		b.base = CFrame.new(tacticalPoint(points))
		Tacticals[tacId](b)
		b.base = CFrame.identity
	end
	-- Muzzle
	local muzzleId = attachments.Muzzle
	if muzzleId and Muzzles[muzzleId] then
		b.base = CFrame.new(points.muzzle)
		local len = Muzzles[muzzleId](b)
		b.base = CFrame.identity
		info.muzzle = points.muzzle + Vector3.new(0, 0, -len)
	end
	return b.model, info
end

return GunModels
