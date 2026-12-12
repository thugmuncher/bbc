--!strict
-- Sends sprint/jump intent to the server. The server decides the actual
-- speed (stamina, broken legs), so this can't be used to speed hack.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer
local Movement = {}

local sprinting = false

local function setSprint(value: boolean)
	if sprinting ~= value then
		sprinting = value
		Remotes.MovementIntent:FireServer("Sprint", value)
	end
end

local function hookCharacter(character: Model)
	setSprint(false)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping then
			Remotes.MovementIntent:FireServer("Jump")
		end
	end)
end

function Movement.start()
	ContextActionService:BindAction("Sprint", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			setSprint(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			setSprint(false)
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Sprint", "Run")

	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then
		task.spawn(hookCharacter, player.Character)
	end
end

return Movement
