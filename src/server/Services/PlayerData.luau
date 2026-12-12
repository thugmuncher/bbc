--!strict
-- Loads and saves each player's character (gear, stats, position) with a
-- session lock, so the same character can't be loaded in two servers at once.
-- The lock is also how the 30 second logout body is kept dupe-proof: while the
-- body is standing in this server, the lock stays ours and other servers wait.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local InventoryGrid = require(Shared.InventoryGrid)
local ItemDefs = require(Shared.ItemDefs)
local Skins = require(Shared.Skins)

type Item = InventoryGrid.Item

export type Stats = {
	Health: number,
	Food: number,
	Water: number,
	Stamina: number,
	Immunity: number,
	Warmth: number,
	Wetness: number,
	Bleeding: boolean,
	BrokenLeg: boolean,
	Sick: boolean,
	Infected: boolean,
	SickTime: number,
}

export type Data = {
	version: number,
	equipment: { [string]: Item },
	pockets: { Item },
	stats: Stats?, -- nil = fresh character, use defaults
	positions: { [string]: { number } }, -- per map: {x, y, z}
	hotbar: { [string]: { id: string, uid: string? } }?, -- keys "3".."9": item bound to that key
	lock: { jobId: string, time: number }?,
}

local PlayerData = {}

local store: DataStore? = nil
local ok, err = pcall(function()
	store = DataStoreService:GetDataStore(Config.Data.StoreName)
end)
if not ok then
	warn("[PlayerData] DataStores unavailable, progress will NOT save this session:", err)
end

local loaded: { [number]: Data } = {}

local function key(userId: number): string
	return "player_" .. userId
end

function PlayerData.newUid(): string
	return HttpService:GenerateGUID(false)
end

function PlayerData.newItem(id: string, amount: number?): Item
	return { uid = PlayerData.newUid(), id = id, amount = amount or 1, x = 0, y = 0, rot = false }
end

-- A freshly found item, filled in the way loot should be: guns come with a
-- partly loaded magazine, magazines with a few rounds, armor undamaged.
function PlayerData.lootItem(id: string, amount: number?): Item
	local WeaponDefs = require(ReplicatedStorage.Shared.WeaponDefs)
	local item = PlayerData.newItem(id, amount)
	local gun = WeaponDefs.Guns[id]
	if gun then
		local attachments: { [string]: Item } = {}
		item.attachments = attachments
		item.mode = gun.modes[1]
		if gun.mag then
			local mag = PlayerData.newItem(gun.mag)
			mag.rounds = math.random(0, math.ceil(WeaponDefs.Mags[gun.mag].capacity * 0.6))
			attachments.Mag = mag
		elseif gun.internal then
			item.rounds = math.random(0, gun.internal)
		end
	elseif WeaponDefs.Mags[id] then
		item.rounds = math.random(0, math.ceil(WeaponDefs.Mags[id].capacity / 2))
	end
	if WeaponDefs.Armor[id] then
		item.durability = 100
	end
	local def = ItemDefs.get(id)
	if def and def.skins then
		-- camos depend on the map: desert camo / tan in the desert, snow camo
		-- on the island, black on both
		item.skin = Skins.roll(def.skins, workspace:GetAttribute("Map") :: string?)
	end
	if def and def.grid then
		item.contents = {}
	end
	return item
end

-- A fresh character: a T-shirt, jeans, a rag and some water. Like Unturned,
-- you start with almost nothing.
function PlayerData.freshCharacter(previous: Data?): Data
	local shirt = PlayerData.newItem("TShirt")
	shirt.contents = {}
	shirt.skin = Skins.roll(Skins.CivilianColors, nil)
	local pants = PlayerData.newItem("Jeans")
	pants.contents = {}
	local rag = PlayerData.newItem("Rag", 2)
	local water = PlayerData.newItem("WaterBottle")
	water.x = 1
	return {
		version = 1,
		equipment = { Shirt = shirt, Pants = pants },
		pockets = { rag, water },
		stats = nil,
		positions = {},
		hotbar = {},
		lock = previous and previous.lock or nil,
	}
end

local function retry<T>(fn: () -> T, tries: number): (boolean, T | string)
	local lastErr: any
	for i = 1, tries do
		local okCall, result = pcall(fn)
		if okCall then
			return true, result
		end
		lastErr = result
		task.wait(1.5 * i)
	end
	return false, tostring(lastErr)
end

-- Loads a player's data and takes the session lock. Returns nil if the
-- character is still locked by another server (e.g. their logout body is
-- standing there) after waiting.
function PlayerData.load(player: Player): Data?
	local userId = player.UserId
	if not store then
		local data = PlayerData.freshCharacter()
		loaded[userId] = data
		return data
	end

	for attempt = 1, 8 do
		local lockedElsewhere = false
		local okUpdate, result = retry(function()
			return (store :: DataStore):UpdateAsync(key(userId), function(old: Data?)
				lockedElsewhere = false
				if
					old
					and old.lock
					and old.lock.jobId ~= game.JobId
					and os.time() - old.lock.time < Config.Data.SessionLockTimeout
				then
					lockedElsewhere = true
					return nil -- cancel the write, someone else holds it
				end
				local data = old or PlayerData.freshCharacter()
				data.lock = { jobId = game.JobId, time = os.time() }
				return data
			end)
		end, 3)

		if not player.Parent then
			-- Left while loading: give the lock back so they can rejoin right away.
			if okUpdate and not lockedElsewhere and result then
				PlayerData.save(userId, result :: Data, true)
			end
			return nil
		end
		if not okUpdate then
			warn("[PlayerData] load failed for", userId, result)
			return nil
		end
		if not lockedElsewhere and result then
			local data = result :: Data
			data.positions = data.positions or {}
			data.pockets = data.pockets or {}
			data.equipment = data.equipment or {}
			data.hotbar = data.hotbar or {}
			PlayerData.migrate(data)
			loaded[userId] = data
			return data
		end
		task.wait(6) -- wait for the other server's logout body to resolve
	end
	return nil
end

-- Old saves: renames items that changed id and drops items that no longer
-- exist, so a removed item can never break someone's inventory.
local function migrateItem(item: Item): boolean
	item.id = ItemDefs.Renamed[item.id] or item.id
	if not ItemDefs.get(item.id) then
		return false
	end
	if item.contents then
		local keep = {}
		for _, sub in item.contents do
			if migrateItem(sub) then
				table.insert(keep, sub)
			end
		end
		item.contents = keep
	end
	if item.attachments then
		for slot, a in item.attachments do
			if not migrateItem(a) then
				item.attachments[slot] = nil
			end
		end
	end
	return true
end

function PlayerData.migrate(data: Data)
	for slot, worn in data.equipment do
		if not migrateItem(worn) then
			data.equipment[slot] = nil
		end
	end
	local keep = {}
	for _, it in data.pockets do
		if migrateItem(it) then
			table.insert(keep, it)
		end
	end
	data.pockets = keep
end

-- Takes over a data table that is already in memory (rejoin within 30s).
function PlayerData.adopt(userId: number, data: Data)
	loaded[userId] = data
end

function PlayerData.get(player: Player): Data?
	return loaded[player.UserId]
end

function PlayerData.forget(userId: number)
	loaded[userId] = nil
end

-- Saves data. release = true drops the session lock (player is fully gone).
function PlayerData.save(userId: number, data: Data, release: boolean): boolean
	if not store then
		return true
	end
	local okSave, result = retry(function()
		return (store :: DataStore):UpdateAsync(key(userId), function(old: Data?)
			if old and old.lock and old.lock.jobId ~= game.JobId then
				-- Another server owns this character now. Never overwrite it.
				return nil
			end
			local copy = table.clone(data)
			if release then
				copy.lock = nil
			else
				copy.lock = { jobId = game.JobId, time = os.time() }
			end
			return copy
		end)
	end, 4)
	if not okSave then
		warn("[PlayerData] save failed for", userId, result)
	end
	return okSave
end

return PlayerData
