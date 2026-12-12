--!strict
-- Crouch / prone / lean. The server owns the stance (it changes speed and the
-- hitbox height), every client animates it from these character attributes:
--   Stance = "Stand" | "Crouch" | "Prone"
--   Lean   = -1 (left) | 0 | 1 (right)
--
-- Only the HumanoidRootPart collides with the world. The rest of the body is in
-- a "CharacterBody" collision group, so a posed body (lying down, leaning)
-- never shoves the character around or gets stuck in the floor.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local M = Config.Movement
local StanceService = {}

local GROUP = "CharacterBody"
pcall(function()
	PhysicsService:RegisterCollisionGroup(GROUP)
end)
PhysicsService:CollisionGroupSetCollidable(GROUP, "Default", false)
PhysicsService:CollisionGroupSetCollidable(GROUP, GROUP, false)

local VALID = { Stand = true, Crouch = true, Prone = true }

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

-- Is there room above to rise to `target` stance?
local function hasHeadroom(character: Model, target: string): boolean
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return false
	end
	params.FilterDescendantsInstances = { character }
	local need = if target == "Stand" then 4.5 else 2.6
	return workspace:Raycast(hrp.Position, Vector3.new(0, need, 0), params) == nil
end

local function applyStance(character: Model, stance: string)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local base = character:GetAttribute("BaseHipHeight") :: number?
	if not humanoid or not base then
		return
	end
	character:SetAttribute("Stance", stance)
	if stance == "Stand" then
		humanoid.HipHeight = base
	elseif stance == "Crouch" then
		humanoid.HipHeight = math.max(0, base - M.CrouchHipDrop)
	else
		humanoid.HipHeight = 0
		character:SetAttribute("Lean", 0)
	end
end

function StanceService.setStance(player: Player, stance: string)
	local character = player.Character
	if not character or not VALID[stance] then
		return
	end
	local current = (character:GetAttribute("Stance") :: string?) or "Stand"
	if stance == current then
		return
	end
	-- Rising needs room (no standing up into a ceiling).
	local order = { Prone = 0, Crouch = 1, Stand = 2 }
	if order[stance] > order[current] and not hasHeadroom(character, stance) then
		return
	end
	applyStance(character, stance)
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:SetAttribute("BaseHipHeight", humanoid.HipHeight)
	character:SetAttribute("Stance", "Stand")
	character:SetAttribute("Lean", 0)
	local function group(d: Instance)
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			d.CollisionGroup = GROUP
		end
	end
	for _, d in character:GetDescendants() do
		group(d)
	end
	character.DescendantAdded:Connect(group)
end

function StanceService.start()
	Players.PlayerAdded:Connect(function(p)
		p.CharacterAdded:Connect(onCharacter)
	end)
	for _, p in Players:GetPlayers() do
		p.CharacterAdded:Connect(onCharacter)
		if p.Character then
			task.spawn(onCharacter, p.Character)
		end
	end

	Remotes.MovementIntent.OnServerEvent:Connect(function(player, kind, value)
		local character = player.Character
		if not character then
			return
		end
		if kind == "Stance" and typeof(value) == "string" then
			StanceService.setStance(player, value)
		elseif kind == "Lean" and typeof(value) == "number" then
			local lean = math.clamp(math.round(value), -1, 1)
			if character:GetAttribute("Stance") == "Prone" then
				lean = 0
			end
			character:SetAttribute("Lean", lean)
		end
	end)
end

return StanceService
