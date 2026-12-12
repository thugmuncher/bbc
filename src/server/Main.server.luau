--!strict
-- Server entry point: wires every system together and owns the player
-- lifecycle (join -> load -> spawn -> die -> respawn -> leave).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Services = script.Parent:WaitForChild("Services")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local PlayerData = require(Services.PlayerData)
local InventoryService = require(Services.InventoryService)
local SurvivalService = require(Services.SurvivalService)
local LootService = require(Services.LootService)
local CombatLogService = require(Services.CombatLogService)
local LightingSetup = require(Services.LightingSetup)
local DevMap = require(Services.DevMap)
local StanceService = require(Services.StanceService)
local WeaponService = require(Services.WeaponService)
local GearService = require(Services.GearService)
local ZombieService = require(Services.ZombieService)
local Explosives = require(Services.Explosives)

-- Each place sets Workspace attribute Map = "Desert" or "Snow".
local mapName = (workspace:GetAttribute("Map") :: string?) or "Desert"
if mapName == "Snow" and workspace:GetAttribute("Cold") == nil then
	workspace:SetAttribute("Cold", true)
end

DevMap.buildIfEmpty(mapName)
LightingSetup.apply(mapName)
InventoryService.start()
SurvivalService.start()
StanceService.start()
WeaponService.start()
GearService.start()
LootService.start()
ZombieService.start()

-- Gunshots wake zombies up; shooting one makes it (and its friends) come for you.
WeaponService.onNoise = function(pos, range, player)
	ZombieService.noise(pos, range * Config.Zombies.HearFactor, player)
end
WeaponService.onHitNpc = function(model, attacker)
	ZombieService.aggro(model, attacker)
end
InventoryService.throwHandler = Explosives.throw

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function snapshot(player: Player, data: PlayerData.Data)
	data.stats = SurvivalService.getStats(player)
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hrp and humanoid and humanoid.Health > 0 then
		local p = hrp.Position
		data.positions[mapName] = { p.X, p.Y, p.Z }
	end
end

-- Everyone spawns as the blocky R15 character (see GearService).
local function loadCharacter(player: Player)
	local desc = GearService.blockyDescription(player)
	local ok = pcall(function()
		(player :: any):LoadCharacterWithHumanoidDescriptionAsync(desc)
	end)
	if not ok then
		player:LoadCharacterWithHumanoidDescription(desc) -- older engine builds
	end
end

local function onDied(player: Player, character: Model)
	local data = PlayerData.get(player)
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not data then
		return
	end
	-- Everything you had drops where you died. You come back with nothing.
	InventoryService.dropAll(data, hrp and hrp.Position or Vector3.zero)
	local fresh = PlayerData.freshCharacter(data)
	PlayerData.adopt(player.UserId, fresh)
	SurvivalService.resetStats(player)
	task.spawn(PlayerData.save, player.UserId, fresh, false)

	task.delay(Players.RespawnTime, function()
		if player.Parent and PlayerData.get(player) == fresh then
			loadCharacter(player)
		end
	end)
end

local function spawnCharacter(player: Player, at: Vector3?)
	local conn: RBXScriptConnection
	conn = player.CharacterAdded:Connect(function(character)
		conn:Disconnect()
		if at then
			local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
			if hrp then
				character:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
			end
		end
	end)
	loadCharacter(player)
end

---------------------------------------------------------------------------
-- Join
---------------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		WeaponService.reset(player)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Once(function()
			onDied(player, character)
		end)
		task.defer(InventoryService.sendState, player)
	end)

	-- Rejoined this server while the logout body was still standing?
	local data, bodyPos, bodyHealth = CombatLogService.reclaim(player.UserId)
	if data then
		PlayerData.adopt(player.UserId, data)
	else
		data = PlayerData.load(player)
	end
	if not player.Parent then
		return
	end
	if not data then
		player:Kick("Your character is still in another server (logging out). Try again in a minute.")
		return
	end

	SurvivalService.track(player)
	SurvivalService.loadStats(player, data.stats)
	if bodyHealth then
		player:SetAttribute("SavedHealth", bodyHealth)
	end

	local saved = data.positions[mapName]
	local at = bodyPos or (saved and Vector3.new(saved[1], saved[2], saved[3])) or nil
	spawnCharacter(player, at)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

---------------------------------------------------------------------------
-- Leave
---------------------------------------------------------------------------

Players.PlayerRemoving:Connect(function(player)
	local data = PlayerData.get(player)
	SurvivalService.untrack(player)
	if not data then
		return
	end
	-- Everything up to leaveBody must run without yielding: the character is
	-- destroyed right after this event.
	snapshot(player, data)
	PlayerData.forget(player.UserId)
	if not CombatLogService.leaveBody(player, data, mapName) then
		PlayerData.save(player.UserId, data, true)
	end
end)

---------------------------------------------------------------------------
-- Autosave & shutdown
---------------------------------------------------------------------------

task.spawn(function()
	while true do
		task.wait(Config.Data.AutosaveInterval)
		for _, player in Players:GetPlayers() do
			local data = PlayerData.get(player)
			if data then
				snapshot(player, data)
				task.spawn(PlayerData.save, player.UserId, data, false)
			end
		end
	end
end)

game:BindToClose(function()
	local threads = 0
	for _, player in Players:GetPlayers() do
		local data = PlayerData.get(player)
		if data then
			snapshot(player, data)
			threads += 1
			task.spawn(function()
				PlayerData.save(player.UserId, data, true)
				threads -= 1
			end)
		end
	end
	CombatLogService.flushAll()
	local deadline = os.clock() + (RunService:IsStudio() and 3 or 25)
	while threads > 0 and os.clock() < deadline do
		task.wait(0.1)
	end
end)
