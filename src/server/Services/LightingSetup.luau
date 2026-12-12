--!strict
-- Per-map lighting and post-processing so the game doesn't look like a
-- default Roblox place: Future lighting, haze, color grading, soft bloom.
-- Tweak the numbers per map below.

local Lighting = game:GetService("Lighting")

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
end

return LightingSetup
