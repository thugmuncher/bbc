--!strict
-- Per-map lighting and post-processing so the game doesn't look like a
-- default Roblox place: Future lighting, haze, color grading, soft bloom.
-- Tweak the numbers per map below.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local LightingSetup = {}

type Preset = {
	clockTime: number,
	brightness: number,
	ambient: Color3,
	outdoorAmbient: Color3,
	exposure: number,
	atmosphere: { density: number, offset: number, color: Color3, decay: Color3, glare: number, haze: number },
	grade: { brightness: number, contrast: number, saturation: number, tint: Color3 },
	bloom: { intensity: number, size: number, threshold: number },
	sunRays: number,
}

local PRESETS: { [string]: Preset } = {
	-- Harsh sun, dusty haze, warm and slightly bleached.
	Desert = {
		clockTime = 14.5,
		brightness = 3.2,
		ambient = Color3.fromRGB(70, 60, 50),
		outdoorAmbient = Color3.fromRGB(150, 130, 105),
		exposure = 0.1,
		atmosphere = {
			density = 0.38,
			offset = 0.1,
			color = Color3.fromRGB(214, 190, 150),
			decay = Color3.fromRGB(160, 120, 80),
			glare = 0.4,
			haze = 2.2,
		},
		grade = { brightness = 0.02, contrast = 0.12, saturation = -0.18, tint = Color3.fromRGB(255, 240, 220) },
		bloom = { intensity = 0.35, size = 28, threshold = 1.6 },
		sunRays = 0.06,
	},
	-- Overcast, cold blue, thick fog.
	Snow = {
		clockTime = 11,
		brightness = 1.6,
		ambient = Color3.fromRGB(70, 78, 90),
		outdoorAmbient = Color3.fromRGB(140, 150, 165),
		exposure = 0,
		atmosphere = {
			density = 0.5,
			offset = 0.2,
			color = Color3.fromRGB(200, 210, 222),
			decay = Color3.fromRGB(120, 135, 155),
			glare = 0,
			haze = 2.6,
		},
		grade = { brightness = 0, contrast = 0.08, saturation = -0.3, tint = Color3.fromRGB(225, 235, 255) },
		bloom = { intensity = 0.25, size = 30, threshold = 1.8 },
		sunRays = 0,
	},
}

-- Night: truly dark. Moonlight only; you need a flashlight or night vision.
local NIGHT = {
	brightness = 0.12,
	ambient = Color3.fromRGB(5, 6, 9),
	outdoorAmbient = Color3.fromRGB(14, 17, 26),
	exposure = -0.35,
	atmColor = Color3.fromRGB(26, 30, 40),
	atmDecay = Color3.fromRGB(14, 16, 22),
	grade = { brightness = -0.02, contrast = 0.1, saturation = -0.55, tint = Color3.fromRGB(200, 212, 255) },
}

local function get<T>(className: string, name: string): T
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing :: any
	end
	local inst = Instance.new(className :: any)
	inst.Name = name
	inst.Parent = Lighting
	return inst :: any
end

function LightingSetup.apply(mapName: string)
	if Lighting:GetAttribute("KeepCustomLighting") then
		return -- the map builder tuned it by hand in Studio
	end
	local p = PRESETS[mapName] or PRESETS.Desert

	-- Lighting.Technology = Future is set by default.project.json (scripts can't set it).
	Lighting.ClockTime = p.clockTime
	Lighting.Brightness = p.brightness
	Lighting.Ambient = p.ambient
	Lighting.OutdoorAmbient = p.outdoorAmbient
	Lighting.ExposureCompensation = p.exposure
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	Lighting.GlobalShadows = true

	local atm = get("Atmosphere", "MapAtmosphere") :: Atmosphere
	atm.Density = p.atmosphere.density
	atm.Offset = p.atmosphere.offset
	atm.Color = p.atmosphere.color
	atm.Decay = p.atmosphere.decay
	atm.Glare = p.atmosphere.glare
	atm.Haze = p.atmosphere.haze

	local cc = get("ColorCorrectionEffect", "MapGrade") :: ColorCorrectionEffect
	cc.Brightness = p.grade.brightness
	cc.Contrast = p.grade.contrast
	cc.Saturation = p.grade.saturation
	cc.TintColor = p.grade.tint

	local bloom = get("BloomEffect", "MapBloom") :: BloomEffect
	bloom.Intensity = p.bloom.intensity
	bloom.Size = p.bloom.size
	bloom.Threshold = p.bloom.threshold

	local rays = get("SunRaysEffect", "MapSunRays") :: SunRaysEffect
	rays.Intensity = p.sunRays
	rays.Spread = 0.6

	LightingSetup.startCycle(p, atm, cc, rays)
end

-- 0 at night .. 1 in full day, with soft dawn and dusk.
local function daylight(clock: number): number
	local function smooth(a: number, b: number, x: number): number
		local t = math.clamp((x - a) / (b - a), 0, 1)
		return t * t * (3 - 2 * t)
	end
	return smooth(5.3, 7.2, clock) * (1 - smooth(17.3, 19.2, clock))
end
LightingSetup.daylight = daylight

-- Day / night cycle: Config.DayNight.DayMinutes of daylight (06:00-18:00),
-- NightMinutes of night (18:00-06:00). Sets workspace attribute Night.
function LightingSetup.startCycle(p: Preset, atm: Atmosphere, cc: ColorCorrectionEffect, rays: SunRaysEffect)
	local cfg = Config.DayNight
	if not cfg.Enabled then
		return
	end
	local clock = cfg.StartTime
	local acc = 0
	local function apply()
		local d = daylight(clock)
		Lighting.ClockTime = clock
		Lighting.Brightness = NIGHT.brightness + (p.brightness - NIGHT.brightness) * d
		Lighting.Ambient = NIGHT.ambient:Lerp(p.ambient, d)
		Lighting.OutdoorAmbient = NIGHT.outdoorAmbient:Lerp(p.outdoorAmbient, d)
		Lighting.ExposureCompensation = NIGHT.exposure + (p.exposure - NIGHT.exposure) * d
		atm.Color = NIGHT.atmColor:Lerp(p.atmosphere.color, d)
		atm.Decay = NIGHT.atmDecay:Lerp(p.atmosphere.decay, d)
		atm.Glare = p.atmosphere.glare * d
		cc.Brightness = NIGHT.grade.brightness + (p.grade.brightness - NIGHT.grade.brightness) * d
		cc.Contrast = NIGHT.grade.contrast + (p.grade.contrast - NIGHT.grade.contrast) * d
		cc.Saturation = NIGHT.grade.saturation + (p.grade.saturation - NIGHT.grade.saturation) * d
		cc.TintColor = NIGHT.grade.tint:Lerp(p.grade.tint, d)
		rays.Intensity = p.sunRays * d
		workspace:SetAttribute("Night", d < 0.35)
	end
	apply()
	RunService.Heartbeat:Connect(function(dt: number)
		local day = clock >= 6 and clock < 18
		local hoursPerSecond = 12 / ((if day then cfg.DayMinutes else cfg.NightMinutes) * 60)
		clock = (clock + dt * hoursPerSecond) % 24
		acc += dt
		if acc >= 0.5 then -- lighting changes replicate; don't spam them
			acc = 0
			apply()
		end
	end)
end

return LightingSetup
