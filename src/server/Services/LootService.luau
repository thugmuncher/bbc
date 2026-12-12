--!strict
-- Fills tagged loot spawns with items from LootTables and refills them over
-- time, but never while a player is close (no farming one spot).
--
-- Map setup: tag any Part "LootSpawn", give it a string attribute Tier
-- (Civilian, Medical, Police, Military, Industrial, Winter). The part itself
-- is made invisible; put it on a shelf, table or floor where loot should be.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ItemDefs = require(Shared.ItemDefs)
local LootTables = require(Shared.LootTables)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local GroundItems = require(Services.GroundItems)

local LootService = {}

type Spawn = { part: BasePart, uid: string?, refillAt: number? }
local spawns: { [BasePart]: Spawn } = {}

local function roll(tier: string): (string?, number)
	local tbl = LootTables.Tables[tier]
	if not tbl then
		warn("[Loot] unknown tier", tier)
		return nil, 0
	end
	local total = 0
	for _, e in tbl do
		total += e.weight
	end
	local pick = math.random() * total
	for _, e in tbl do
		pick -= e.weight
		if pick <= 0 then
			local def = ItemDefs.get(e.id)
			if not def then
				warn("[Loot] loot table references unknown item", e.id)
				return nil, 0
			end
			local amount = math.random(e.min or 1, e.max or 1)
			return e.id, math.clamp(amount, 1, def.stack)
		end
	end
	return nil, 0
end

local function fill(s: Spawn)
	local tier = (s.part:GetAttribute("Tier") :: string?) or "Civilian"
	local id, amount = roll(tier)
	-- A spawn with an Item attribute always spawns that exact item (test armory).
	local fixed = s.part:GetAttribute("Item") :: string?
	if fixed and ItemDefs.get(fixed) then
		id, amount = fixed, (s.part:GetAttribute("Amount") :: number?) or 1
	end
	if not id then
		return
	end
	local item = PlayerData.lootItem(id, amount)
	local skin = s.part:GetAttribute("Skin") :: string?
	if fixed and skin then
		item.skin = skin -- test armory: show a specific camo
	end
	GroundItems.spawn(item, s.part.Position, nil) -- loot spawns never expire
	s.uid = item.uid
	s.refillAt = nil
end

local function playerNear(pos: Vector3): boolean
	for _, p in Players:GetPlayers() do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp and (hrp.Position - pos).Magnitude < Config.Loot.PlayerBlockRadius then
			return true
		end
	end
	return false
end

local function register(inst: Instance)
	if not inst:IsA("BasePart") or spawns[inst] then
		return
	end
	inst.Transparency = 1
	inst.CanCollide = false
	inst.CanQuery = false
	inst.CanTouch = false
	inst.Anchored = true
	local s: Spawn = { part = inst, uid = nil, refillAt = nil }
	spawns[inst] = s
	fill(s)
end

-- Rolls `rolls` times on a tier and drops what comes up around `position`
-- (zombie and mega zombie drops, airdrops). Dropped loot despawns normally.
function LootService.dropTier(tier: string, rolls: number, chance: number, position: Vector3)
	for i = 1, rolls do
		if math.random() <= chance then
			local id, amount = roll(tier)
			if id then
				local a = (i / rolls) * math.pi * 2
				local offset = Vector3.new(math.cos(a), 0, math.sin(a)) * (if rolls > 1 then 2 else 0)
				GroundItems.spawn(PlayerData.lootItem(id, amount), position + offset, Config.Loot.DroppedItemLifetime)
			end
		end
	end
end

function LootService.start()
	for _, inst in CollectionService:GetTagged("LootSpawn") do
		register(inst)
	end
	CollectionService:GetInstanceAddedSignal("LootSpawn"):Connect(register)
	CollectionService:GetInstanceRemovedSignal("LootSpawn"):Connect(function(inst)
		spawns[inst :: BasePart] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(Config.Loot.CheckInterval)
			local now = os.clock()
			for _, s in spawns do
				if s.uid and GroundItems.get(s.uid) then
					continue -- still has its item
				end
				s.uid = nil
				local fixed = s.part:GetAttribute("Item") ~= nil -- test armory: refill fast
				if not s.refillAt then
					s.refillAt = now + (if fixed then 5 else math.random(Config.Loot.RespawnMin, Config.Loot.RespawnMax))
				elseif now >= s.refillAt and (fixed or not playerNear(s.part.Position)) then
					fill(s)
				end
			end
		end
	end)
end

return LootService
