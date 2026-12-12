--!strict
-- Night vision: when your helmet's NVG is flipped down (character attribute
-- NVG, toggled with N), the screen goes bright green with a tube vignette.
-- Lifts the darkness at night; in daylight it's washed out, like the real thing.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local NightVision = {}

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "NightVisionGrade"
grade.Enabled = false
grade.Parent = Lighting

local bloom = Instance.new("BloomEffect")
bloom.Name = "NightVisionBloom"
bloom.Enabled = false
bloom.Intensity = 0.8
bloom.Size = 18
bloom.Threshold = 0.9
bloom.Parent = Lighting

local gui = Instance.new("ScreenGui")
gui.Name = "NightVision"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.ResetOnSpawn = false
gui.Enabled = false

-- Dark edges fading in from all four sides make a rough tube vignette.
for _, rot in { 0, 90, 180, 270 } do
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(0, 0, 0)
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	local g = Instance.new("UIGradient")
	g.Rotation = rot
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.16, 0.25),
		NumberSequenceKeypoint.new(0.32, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = f
	f.Parent = gui
end

function NightVision.start()
	gui.Parent = player:WaitForChild("PlayerGui")
	local t = 0
	RunService.RenderStepped:Connect(function(dt)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local on = character ~= nil and character:GetAttribute("NVG") == true and humanoid ~= nil and humanoid.Health > 0
		grade.Enabled = on
		bloom.Enabled = on
		gui.Enabled = on
		if on then
			t += dt
			grade.TintColor = Color3.fromRGB(120, 255, 140)
			grade.Saturation = -0.6
			grade.Contrast = 0.25
			-- a faint flicker, like an image intensifier
			grade.Brightness = 0.32 + math.sin(t * 37) * 0.008 + math.sin(t * 11) * 0.01
		end
	end)
end

return NightVision
