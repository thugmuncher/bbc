--!strict
-- Local stance controls and camera:
--   C toggle crouch · Z toggle prone · hold Q / E to lean
--   Space stands you up (prone -> crouch -> stand), Shift stands you up to sprint
-- The camera drops for crouch/prone, slides and tilts when leaning, and never
-- pokes through a wall while leaning.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local M = Config.Movement
local Stance = {}

local leanLeft, leanRight = false, false
local sentLean = 0

local function stance(): string
	local c = player.Character
	return (c and c:GetAttribute("Stance") :: string?) or "Stand"
end

local function request(s: string)
	Remotes.MovementIntent:FireServer("Stance", s)
end

local function updateLean()
	local lean = (if leanRight then 1 else 0) - (if leanLeft then 1 else 0)
	if lean ~= sentLean then
		sentLean = lean
		Remotes.MovementIntent:FireServer("Lean", lean)
	end
end

local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude

local offset = Vector3.zero
local roll = 0

local function cameraStep(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end
	local s = stance()
	local lean = (character:GetAttribute("Lean") :: number?) or 0
	local target = Vector3.zero
	if s == "Prone" then
		target = Vector3.new(0, -1.55, -1.6)
	elseif lean ~= 0 then
		-- don't slide the camera into a wall
		wallParams.FilterDescendantsInstances = { character }
		local side = hrp.CFrame.RightVector * lean
		local head = hrp.Position + Vector3.new(0, 1.5, 0)
		local hit = workspace:Raycast(head, side * (M.LeanOffset + 0.4), wallParams)
		local dist = if hit then math.max(0, (hit.Position - head).Magnitude - 0.4) else M.LeanOffset
		target = Vector3.new(lean * dist, -0.15, 0)
	end
	local k = 1 - math.exp(-dt * 10)
	offset = offset:Lerp(target, k)
	humanoid.CameraOffset = offset
	roll += ((-lean * math.rad(M.LeanAngle) * 0.55) - roll) * k
end

function Stance.start()
	ContextActionService:BindAction("Crouch", function(_, state)
		if state == Enum.UserInputState.Begin then
			request(if stance() == "Crouch" then "Stand" else "Crouch")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle("Crouch", "Crouch")

	ContextActionService:BindAction("Prone", function(_, state)
		if state == Enum.UserInputState.Begin then
			request(if stance() == "Prone" then "Crouch" else "Prone")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Z)
	ContextActionService:SetTitle("Prone", "Prone")

	ContextActionService:BindAction("Lean", function(_, state, input)
		local down = state == Enum.UserInputState.Begin
		if state == Enum.UserInputState.Begin or state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			if input.KeyCode == Enum.KeyCode.Q then
				leanLeft = down
			elseif input.KeyCode == Enum.KeyCode.E then
				leanRight = down
			end
			updateLean()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.Q, Enum.KeyCode.E)

	-- Space gets you up a level instead of jumping while low.
	UserInputService.JumpRequest:Connect(function()
		local s = stance()
		if s == "Prone" then
			request("Crouch")
		elseif s == "Crouch" then
			request("Stand")
		end
	end)
	-- Sprinting stands you up.
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.LeftShift and stance() ~= "Stand" then
			request("Stand")
		end
	end)

	RunService:BindToRenderStep("StanceCamera", Enum.RenderPriority.Camera.Value - 1, cameraStep)
	-- After the camera has updated, tilt it for leaning.
	RunService:BindToRenderStep("LeanRoll", Enum.RenderPriority.Camera.Value + 1, function()
		local cam = workspace.CurrentCamera
		if cam and math.abs(roll) > 0.0005 then
			cam.CFrame = cam.CFrame * CFrame.Angles(0, 0, roll)
		end
	end)

	player.CharacterAdded:Connect(function()
		leanLeft, leanRight, sentLean = false, false, 0
		offset, roll = Vector3.zero, 0
	end)
end

return Stance
