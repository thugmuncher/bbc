--!strict
-- When you die: every HUD element disappears and the world fades to a
-- colorless blur. Everything comes back when you respawn.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local DeathScreen = {}

-- These manage their own visibility; never force them back on.
local SELF_MANAGED = { Inventory = true, InventoryOverlay = true }

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "DeathGrade"
grade.Enabled = false
grade.Parent = Lighting

local blur = Instance.new("BlurEffect")
blur.Name = "DeathBlur"
blur.Size = 0
blur.Enabled = false
blur.Parent = Lighting

local hidden: { ScreenGui } = {}
local tweens: { Tween } = {}

local function stopTweens()
	for _, t in tweens do
		t:Cancel()
	end
	table.clear(tweens)
end

local function onDied()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if gui then
		for _, sg in gui:GetChildren() do
			if sg:IsA("ScreenGui") and sg.Enabled then
				sg.Enabled = false
				if not SELF_MANAGED[sg.Name] then
					table.insert(hidden, sg)
				end
			end
		end
	end
	stopTweens()
	grade.Enabled, blur.Enabled = true, true
	grade.Saturation, grade.Brightness, grade.Contrast = 0, 0, 0
	blur.Size = 0
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	table.insert(tweens, TweenService:Create(grade, info, { Saturation = -1, Brightness = -0.06, Contrast = 0.1 }))
	table.insert(tweens, TweenService:Create(blur, info, { Size = 22 }))
	for _, t in tweens do
		t:Play()
	end
end

local function onSpawn(character: Model)
	stopTweens()
	grade.Enabled, blur.Enabled = false, false
	for _, sg in hidden do
		if sg.Parent then
			sg.Enabled = true
		end
	end
	table.clear(hidden)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Once(onDied)
end

function DeathScreen.start()
	player.CharacterAdded:Connect(onSpawn)
	if player.Character then
		task.spawn(onSpawn, player.Character)
	end
end

return DeathScreen
