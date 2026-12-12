--!strict
-- Screen effects for the player's condition:
--   Sick      -> pulsing blur + sickly green tint
--   Infected  -> stronger blur, darker
--   Toxic air -> green haze
--   Cold      -> desaturated blue
--   Low HP / bleeding -> red vignette pulse

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Effects = {}

local blur = Instance.new("BlurEffect")
blur.Name = "ConditionBlur"
blur.Size = 0
blur.Parent = Lighting

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "ConditionGrade"
grade.Parent = Lighting

-- Vignette made of 4 gradient edges (no image assets needed).
local gui = Instance.new("ScreenGui")
gui.Name = "Vignette"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1
gui.Parent = player:WaitForChild("PlayerGui")

local edges: { Frame } = {}
local function edge(rotation: number, size: UDim2, pos: UDim2, anchor: Vector2)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(140, 0, 0)
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor
	f.BackgroundTransparency = 1
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new(0, 1)
	g.Parent = f
	f.Parent = gui
	table.insert(edges, f)
end
edge(0, UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(0, 0), Vector2.new(0, 0)) -- left
edge(180, UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(1, 0), Vector2.new(1, 0)) -- right
edge(90, UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0), Vector2.new(0, 0)) -- top
edge(270, UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 1), Vector2.new(0, 1)) -- bottom

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

function Effects.start()
	local blurNow, satNow, tintNow = 0, 0, Color3.new(1, 1, 1)
	local vigNow = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock()
		local sick = player:GetAttribute("Sick") == true
		local infected = player:GetAttribute("Infected") == true
		local toxic = player:GetAttribute("InToxic") == true and player:GetAttribute("GasMask") ~= true
		local cold = player:GetAttribute("Cold") == true
		local bleeding = player:GetAttribute("Bleeding") == true
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hp = humanoid and humanoid.Health or 100

		local blurTarget = 0
		local satTarget = 0
		local tint = Color3.new(1, 1, 1)
		if sick then
			blurTarget = 3 + 3 * (0.5 + 0.5 * math.sin(t * 1.7))
			tint = Color3.fromRGB(225, 245, 205)
			satTarget = -0.15
		end
		if infected then
			blurTarget = 6 + 4 * (0.5 + 0.5 * math.sin(t * 2.3))
			tint = Color3.fromRGB(205, 230, 185)
			satTarget = -0.3
		end
		if toxic then
			tint = tint:Lerp(Color3.fromRGB(200, 255, 150), 0.6)
		end
		if cold then
			satTarget -= 0.25
			tint = tint:Lerp(Color3.fromRGB(210, 225, 255), 0.5)
		end

		local k = math.min(1, dt * 3)
		blurNow = lerp(blurNow, blurTarget, k)
		satNow = lerp(satNow, satTarget, k)
		tintNow = tintNow:Lerp(tint, k)
		blur.Size = blurNow
		grade.Saturation = satNow
		grade.TintColor = tintNow

		local vig = 0
		if hp < 40 then
			vig = (1 - hp / 40) * 0.7
		end
		if bleeding then
			vig = math.max(vig, 0.25 + 0.2 * math.max(0, math.sin(t * 4)))
		end
		vigNow = lerp(vigNow, vig, math.min(1, dt * 6))
		for _, e in edges do
			e.BackgroundTransparency = 1 - vigNow
		end
	end)
end

return Effects
