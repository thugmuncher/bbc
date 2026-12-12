--!strict
-- DayZ-style logout: when a player leaves, their character keeps standing in
-- the world for Config.CombatLog.BodyLingerSeconds. If someone kills it, it
-- drops all its loot and the character is dead next time they join. If it
-- survives, the character is saved and the body disappears.
--
-- The session lock is held the whole time, so the player can't grab their
-- gear in another server while the body is still killable here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local InventoryService = require(Services.InventoryService)

type Data = PlayerData.Data

export type Pending = {
	data: Data,
	body: Model,
	resolved: boolean,
}

local CombatLogService = {}
local pending: { [number]: Pending } = {}

local function stripScripts(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BaseScript") or d:IsA("ModuleScript") then
			d:Destroy()
		end
	end
end

-- Must be called synchronously inside PlayerRemoving (the character is about
-- to be destroyed). Returns true if a body was left behind.
function CombatLogService.leaveBody(player: Player, data: Data, mapName: string): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not hrp or humanoid.Health <= 0 then
		return false
	end

	character.Archivable = true
	local body = character:Clone()
	if not body then
		return false
	end
	stripScripts(body)
	body.Name = player.Name .. "_LoggingOut"
	body:SetAttribute("LoggingOutUserId", player.UserId)
	local bodyHumanoid = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	bodyHumanoid.DisplayName = player.DisplayName .. " (logging out)"
	bodyHumanoid.Health = humanoid.Health
	bodyHumanoid.WalkSpeed = 0
	bodyHumanoid.JumpPower = 0
	bodyHumanoid.BreakJointsOnDeath = true
	body.Parent = workspace
	local bodyRoot = body:FindFirstChild("HumanoidRootPart") :: BasePart?
	if bodyRoot then
		bodyRoot:SetNetworkOwner(nil)
	end

	local entry: Pending = { data = data, body = body, resolved = false }
	pending[player.UserId] = entry
	local userId = player.UserId

	bodyHumanoid.Died:Once(function()
		if entry.resolved then
			return
		end
		entry.resolved = true
		pending[userId] = nil
		local pos = bodyRoot and bodyRoot.Position or Vector3.zero
		InventoryService.dropAll(data, pos)
		local fresh = PlayerData.freshCharacter(data)
		PlayerData.save(userId, fresh, true)
		task.delay(10, function()
			body:Destroy()
		end)
	end)

	task.delay(Config.CombatLog.BodyLingerSeconds, function()
		if entry.resolved then
			return
		end
		entry.resolved = true
		pending[userId] = nil
		if bodyRoot then
			local p = bodyRoot.Position
			data.positions[mapName] = { p.X, p.Y, p.Z }
		end
		if data.stats then
			data.stats.Health = bodyHumanoid.Health
		end
		body:Destroy()
		PlayerData.save(userId, data, true)
	end)
	return true
end

-- Player rejoined this same server while their body is still standing:
-- hand the character back to them. Returns the data and where to spawn.
function CombatLogService.reclaim(userId: number): (Data?, Vector3?, number?)
	local entry = pending[userId]
	if not entry or entry.resolved then
		return nil, nil, nil
	end
	entry.resolved = true
	pending[userId] = nil
	local root = entry.body:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = entry.body:FindFirstChildOfClass("Humanoid")
	local pos = root and root.Position
	local health = humanoid and humanoid.Health
	entry.body:Destroy()
	return entry.data, pos, health
end

-- Server shutting down: save every pending body as-is.
function CombatLogService.flushAll()
	for userId, entry in pending do
		if not entry.resolved then
			entry.resolved = true
			PlayerData.save(userId, entry.data, true)
		end
	end
	table.clear(pending)
end

return CombatLogService
