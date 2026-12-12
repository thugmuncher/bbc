--!strict
-- Server authority for the grid inventory. Clients only *ask* to move, pick
-- up, drop, use or split items; every request is validated here.
--
-- Containers a player has:
--   "Pockets"                      always there (Config.Inventory.PocketsSize)
--   "Shirt" "Pants" "Vest" "Backpack"  only while clothing with a grid is worn
-- Equipment slots are addressed as "Equip:<Slot>", the ground as "Ground".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ItemDefs = require(Shared.ItemDefs)
local InventoryGrid = require(Shared.InventoryGrid)
local Remotes = require(Shared.Remotes)
local WeaponDefs = require(Shared.WeaponDefs)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local GroundItems = require(Services.GroundItems)

type Item = InventoryGrid.Item
type Data = PlayerData.Data

local InventoryService = {}

-- Set by SurvivalService: applies an item's use effect. Returns false to refuse
-- (e.g. using a splint with no broken leg).
InventoryService.applyUse = nil :: ((player: Player, effect: ItemDefs.UseEffect) -> (boolean, string?))?

-- Set by Main (Explosives.throw): throws a grenade; false = can't right now.
InventoryService.throwHandler = nil :: ((player: Player, dir: Vector3) -> boolean)?

-- Called after every inventory change (WeaponService, GearService listen).
local changedListeners: { (player: Player) -> () } = {}
function InventoryService.onChanged(fn: (player: Player) -> ())
	table.insert(changedListeners, fn)
end

local AUTO_ORDER = { "Pockets", "Shirt", "Pants", "Vest", "Backpack" }

local function sizeOf(id: string): { w: number, h: number }
	local def = ItemDefs.get(id)
	return def and def.size or { w = 1, h = 1 }
end

---------------------------------------------------------------------------
-- Lookup helpers
---------------------------------------------------------------------------

-- Returns the item list and grid size for a container, or nil if the player
-- doesn't have that container right now.
local function getContainer(data: Data, containerId: string): ({ Item }?, number, number)
	if containerId == "Pockets" then
		return data.pockets, Config.Inventory.PocketsSize.w, Config.Inventory.PocketsSize.h
	end
	if ItemDefs.isGridSlot(containerId) then
		local worn = data.equipment[containerId]
		local def = worn and ItemDefs.get(worn.id)
		if worn and def and def.grid then
			worn.contents = worn.contents or {}
			return worn.contents, def.grid.w, def.grid.h
		end
	end
	return nil, 0, 0
end

-- Finds an item the player owns. Returns the item and where it lives:
-- a container id (and its list) or "Equip:<Slot>".
local function findItem(data: Data, uid: string): (Item?, string?, { Item }?)
	for slot, worn in data.equipment do
		if worn.uid == uid then
			return worn, "Equip:" .. slot, nil
		end
	end
	for _, containerId in AUTO_ORDER do
		local list = getContainer(data, containerId)
		if list then
			for _, it in list do
				if it.uid == uid then
					return it, containerId, list
				end
			end
		end
	end
	return nil, nil, nil
end

local function removeFrom(data: Data, item: Item, where: string, list: { Item }?)
	if where:sub(1, 6) == "Equip:" then
		data.equipment[where:sub(7)] = nil
	elseif list then
		local i = table.find(list, item)
		if i then
			table.remove(list, i)
		end
	end
end

local function hasContents(item: Item): boolean
	return item.contents ~= nil and #item.contents > 0
end

---------------------------------------------------------------------------
-- Sync
---------------------------------------------------------------------------

-- Recomputes gear-derived attributes the survival system reads.
local function updateGearAttributes(player: Player, data: Data)
	local warmth, waterproof, gasMask = 0, 0, false
	for _, worn in data.equipment do
		local def = ItemDefs.get(worn.id)
		if def then
			warmth += def.warmth or 0
			waterproof = math.max(waterproof, def.waterproof or 0)
			gasMask = gasMask or def.gasMask == true
		end
	end
	player:SetAttribute("GearWarmth", warmth)
	player:SetAttribute("GearWaterproof", waterproof)
	player:SetAttribute("GasMask", gasMask)
end

function InventoryService.sendState(player: Player)
	local data = PlayerData.get(player)
	if not data then
		return
	end
	local equipment = {}
	for slot, worn in data.equipment do
		equipment[slot] = InventoryGrid.copy(worn)
	end
	local pockets = {}
	for i, it in data.pockets do
		pockets[i] = InventoryGrid.copy(it)
	end
	Remotes.InventorySync:FireClient(player, { kind = "State", equipment = equipment, pockets = pockets, hotbar = InventoryService.resolveHotbar(data) })
	updateGearAttributes(player, data)
	for _, fn in changedListeners do
		fn(player)
	end
end

-- Hotbar keys 3-9 are bound to an item. When that exact item is gone (used
-- up, dropped) the key moves on to another of the same kind you carry.
function InventoryService.resolveHotbar(data: Data): { [string]: { id: string, uid: string?, count: number } }
	local out = {}
	local hotbar: { [string]: { id: string, uid: string? } } = data.hotbar or {}
	data.hotbar = hotbar
	for key, b in hotbar do
		local count = 0
		local stillThere = false
		local other: string? = nil
		local function scan(it: Item)
			if it.id == b.id then
				count += it.amount
				if it.uid == b.uid then
					stillThere = true
				end
				other = other or it.uid
			end
		end
		for _, worn in data.equipment do
			scan(worn)
		end
		for _, containerId in AUTO_ORDER do
			local list = getContainer(data, containerId)
			if list then
				for _, it in list do
					scan(it)
				end
			end
		end
		if not stillThere then
			b.uid = other
		end
		out[key] = { id = b.id, uid = b.uid, count = count }
	end
	return out
end

local function notify(player: Player, text: string)
	Remotes.InventorySync:FireClient(player, { kind = "Notify", text = text })
end

---------------------------------------------------------------------------
-- Core placement: puts `item` (already detached from wherever it was) into a
-- target. Returns true if placed. On false the caller must put it back.
---------------------------------------------------------------------------

-- Tries to merge a stack onto an existing stack of the same item at (x, y).
-- Returns how many were moved.
local function mergeInto(target: Item, item: Item): number
	local def = ItemDefs.get(item.id)
	if not def or def.stack <= 1 or target.id ~= item.id or target.uid == item.uid then
		return 0
	end
	local room = def.stack - target.amount
	local moved = math.clamp(item.amount, 0, room)
	target.amount += moved
	item.amount -= moved
	return moved
end

local function placeAt(data: Data, item: Item, target: string, x: number?, y: number?, rot: boolean?): (boolean, string?)
	local def = ItemDefs.get(item.id)
	if not def then
		return false, "Unknown item"
	end

	if target:sub(1, 6) == "Equip:" then
		local slot = target:sub(7)
		if not ItemDefs.fitsSlot(item.id, slot) then
			if slot == "Secondary" and def.slot == "Primary" then
				return false, "Too big for the secondary slot"
			end
			return false, "That doesn't go there"
		end
		if data.equipment[slot] then
			return false, "Take off your " .. (ItemDefs.get(data.equipment[slot].id) or def).name .. " first"
		end
		item.x, item.y, item.rot = 0, 0, false
		if def.grid then
			item.contents = item.contents or {}
		end
		data.equipment[slot] = item
		return true
	end

	local list, gw, gh = getContainer(data, target)
	if not list then
		return false, "You don't have that container"
	end
	if hasContents(item) then
		return false, "Empty it first, or wear it"
	end
	if typeof(x) ~= "number" or typeof(y) ~= "number" then
		return false, "Bad position"
	end
	local w, h = InventoryGrid.dims(def.size, rot == true)
	if InventoryGrid.fits(list, gw, gh, w, h, x, y, sizeOf) then
		item.x, item.y, item.rot = x, y, rot == true
		item.contents = nil
		table.insert(list, item)
		return true
	end
	return false, "No room there"
end

-- Puts an item anywhere it fits: merges stacks first, then wears clothing into
-- an empty slot, then the first free grid space. Returns leftover (or nil).
local function autoPlace(data: Data, item: Item): (boolean, string?)
	local def = ItemDefs.get(item.id)
	if not def then
		return false, "Unknown item"
	end
	if def.stack > 1 then
		for _, containerId in AUTO_ORDER do
			local list = getContainer(data, containerId)
			if list then
				for _, other in list do
					mergeInto(other, item)
					if item.amount <= 0 then
						return true
					end
				end
			end
		end
	end
	local slot = ItemDefs.slotFor(item.id, data.equipment)
	if slot then
		return placeAt(data, item, "Equip:" .. slot)
	end
	if hasContents(item) then
		return false, "Take off your " .. (def.slot or "gear") .. " first"
	end
	-- Try bigger storage first for big items? Keep it predictable: fixed order.
	for _, containerId in AUTO_ORDER do
		local list, gw, gh = getContainer(data, containerId)
		if list then
			local x, y, rot = InventoryGrid.findSpace(list, gw, gh, def.size, sizeOf)
			if x then
				return placeAt(data, item, containerId, x, y, rot)
			end
		end
	end
	return false, "No room"
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

local function dropPosition(player: Player): Vector3?
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	local forward = hrp.CFrame.LookVector * 2
	local jitter = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
	return hrp.Position + forward + jitter
end

-- Loads loose ammo into a magazine or a tube-fed gun. Returns rounds moved.
local function loadInto(target: Item, ammo: Item): number
	local capacity: number? = nil
	local mag = WeaponDefs.Mags[target.id]
	if mag and mag.ammo == ammo.id then
		capacity = mag.capacity
	else
		local gun = WeaponDefs.Guns[target.id]
		if gun and gun.internal and gun.ammo == ammo.id then
			capacity = gun.internal
		end
	end
	if not capacity then
		return 0
	end
	local room = capacity - (target.rounds or 0)
	local moved = math.clamp(ammo.amount, 0, room)
	target.rounds = (target.rounds or 0) + moved
	ammo.amount -= moved
	return moved
end

local actions = {}

-- Sync {}: client asks for a fresh copy of its inventory (e.g. on load).
-- Mounts night vision (or another mountable) onto a helmet. Returns true if
-- it was mounted; the caller removes `item` from where it was.
local function mountInto(target: Item, item: Item): boolean
	local def = ItemDefs.get(target.id)
	if not def or not def.mounts or not table.find(def.mounts, item.id) then
		return false
	end
	local att: { [string]: Item } = target.attachments or {}
	if att.NVG then
		return false
	end
	att.NVG = item
	item.x, item.y, item.rot = 0, 0, false
	target.attachments = att
	return true
end

function actions.Sync(_player: Player, _data: Data, _req: any): (boolean, string?)
	return true
end

-- Move { uid, to, x, y, rot }
function actions.Move(player: Player, data: Data, req: any): (boolean, string?)
	local item, where, list = findItem(data, req.uid)
	if not item or not where then
		return false, nil
	end
	local to = req.to
	if typeof(to) ~= "string" then
		return false, nil
	end
	if to == "Ground" then
		return actions.Drop(player, data, req)
	end
	-- A worn item can't go into its own storage.
	if where == "Equip:" .. to then
		return false, "Can't put that inside itself"
	end

	-- Night vision dropped onto a helmet (worn or in a grid) mounts on it.
	if to:sub(1, 6) == "Equip:" then
		local worn = data.equipment[to:sub(7)]
		if worn and worn.uid ~= item.uid and mountInto(worn, item) then
			removeFrom(data, item, where, list)
			return true
		end
	end

	-- Dropping a stack onto the same item merges them.
	local targetList = getContainer(data, to)
	if targetList and typeof(req.x) == "number" and typeof(req.y) == "number" then
		local under = InventoryGrid.itemAt(targetList, req.x, req.y, sizeOf)
		if under and under.uid ~= item.uid and mountInto(under, item) then
			removeFrom(data, item, where, list)
			return true
		end
		if under and under.uid ~= item.uid and loadInto(under, item) > 0 then
			if item.amount <= 0 then
				removeFrom(data, item, where, list)
			end
			return true
		end
		if under and under.uid ~= item.uid and under.id == item.id then
			local moved = mergeInto(under, item)
			if moved > 0 then
				if item.amount <= 0 then
					removeFrom(data, item, where, list)
				end
				return true
			end
		end
	end

	local oldX, oldY, oldRot, oldContents = item.x, item.y, item.rot, item.contents
	removeFrom(data, item, where, list)
	local ok, reason = placeAt(data, item, to, req.x, req.y, req.rot)
	if not ok then
		-- put it back exactly where it was
		item.x, item.y, item.rot, item.contents = oldX, oldY, oldRot, oldContents
		if where:sub(1, 6) == "Equip:" then
			data.equipment[where:sub(7)] = item
		elseif list then
			table.insert(list, item)
		end
	end
	return ok, reason
end

-- Drop { uid }
function actions.Drop(player: Player, data: Data, req: any): (boolean, string?)
	local item, where, list = findItem(data, req.uid)
	local pos = dropPosition(player)
	if not item or not where or not pos then
		return false, nil
	end
	removeFrom(data, item, where, list)
	GroundItems.spawn(item, pos, Config.Loot.DroppedItemLifetime)
	return true
end

-- Pickup { uid, to?, x?, y?, rot? }  (no `to` = auto place)
function actions.Pickup(player: Player, data: Data, req: any): (boolean, string?)
	if typeof(req.uid) ~= "string" or not GroundItems.inReach(player, req.uid) then
		return false, nil
	end
	local entry = GroundItems.get(req.uid) :: GroundItems.Entry
	local item = entry.item
	local before = item.amount

	local ok, reason
	if typeof(req.to) == "string" then
		local targetList = getContainer(data, req.to)
		local under: Item? = nil
		if targetList and typeof(req.x) == "number" and typeof(req.y) == "number" then
			under = InventoryGrid.itemAt(targetList, req.x, req.y, sizeOf)
		end
		if under and under.id == item.id and mergeInto(under, item) > 0 then
			ok = true
		else
			ok, reason = placeAt(data, item, req.to, req.x, req.y, req.rot)
		end
	else
		ok, reason = autoPlace(data, item)
	end

	if item.amount <= 0 or findItem(data, item.uid) then
		-- Fully merged into stacks, or the item itself now lives in the
		-- inventory: it must leave the world (never exist in both places).
		GroundItems.take(item.uid)
		return true
	elseif item.amount ~= before then
		-- Part of the stack got merged; the rest stays on the ground.
		GroundItems.refresh(item.uid)
		return true
	end
	return ok, reason
end

-- Unload { uid }: empties a magazine back into loose ammo.
function actions.Unload(player: Player, data: Data, req: any): (boolean, string?)
	local item = findItem(data, req.uid)
	local mag = item and WeaponDefs.Mags[item.id]
	if not item or not mag or (item.rounds or 0) <= 0 then
		return false, nil
	end
	local ammo = PlayerData.newItem(mag.ammo, item.rounds)
	item.rounds = 0
	local ok = autoPlace(data, ammo)
	if not ok or ammo.amount > 0 and not findItem(data, ammo.uid) then
		local pos = dropPosition(player)
		if pos and ammo.amount > 0 then
			GroundItems.spawn(ammo, pos, Config.Loot.DroppedItemLifetime)
		end
	end
	return true
end

-- Unmount { uid }: takes the night vision off a helmet.
function actions.Unmount(player: Player, data: Data, req: any): (boolean, string?)
	local item = findItem(data, req.uid)
	local nvg = item and item.attachments and item.attachments.NVG
	if not item or not nvg then
		return false, nil
	end
	(item.attachments :: any).NVG = nil
	if player.Character then
		player.Character:SetAttribute("NVG", false)
	end
	InventoryService.giveOrDrop(player, data, nvg)
	return true
end

local function hasItem(data: Data, id: string): boolean
	for _, worn in data.equipment do
		if worn.id == id then
			return true
		end
	end
	for _, containerId in AUTO_ORDER do
		local list = getContainer(data, containerId)
		if list then
			for _, it in list do
				if it.id == id then
					return true
				end
			end
		end
	end
	return false
end

-- ToggleNVG: flip the helmet's night vision down / up.
function actions.ToggleNVG(player: Player, data: Data, _req: any): (boolean, string?)
	local hat = data.equipment.Hat
	local character = player.Character
	if not character then
		return false, nil
	end
	if not hat or not hat.attachments or not hat.attachments.NVG then
		character:SetAttribute("NVG", false)
		return false, "No night vision on your helmet"
	end
	character:SetAttribute("NVG", not character:GetAttribute("NVG"))
	return true
end

-- ToggleLight: clip-on flashlight on / off.
function actions.ToggleLight(player: Player, data: Data, _req: any): (boolean, string?)
	local character = player.Character
	if not character then
		return false, nil
	end
	if not hasItem(data, "Flashlight") then
		character:SetAttribute("Light", false)
		return false, "You don't have a flashlight"
	end
	character:SetAttribute("Light", not character:GetAttribute("Light"))
	return true
end

-- Bind { slot = 3..9, uid }: put an item on a hotbar key (uid nil = clear).
function actions.Bind(_player: Player, data: Data, req: any): (boolean, string?)
	local slot = req.slot
	if typeof(slot) ~= "number" or slot ~= math.floor(slot) or slot < 3 or slot > 9 then
		return false, nil
	end
	local hotbar: { [string]: { id: string, uid: string? } } = data.hotbar or {}
	data.hotbar = hotbar
	local key = tostring(slot)
	if req.uid == nil then
		hotbar[key] = nil
		return true
	end
	local item = findItem(data, req.uid)
	if not item then
		return false, nil
	end
	for k, b in hotbar do
		if b.uid == item.uid then
			hotbar[k] = nil -- one key per item
		end
	end
	hotbar[key] = { id = item.id, uid = item.uid }
	return true
end

-- Throw { dir }: throw a frag grenade (G) along the camera's aim.
function actions.Throw(player: Player, data: Data, req: any): (boolean, string?)
	local dir = req.dir
	if typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 or dir.Magnitude > 1.5 or dir ~= dir then
		return false, nil
	end
	local throw = InventoryService.throwHandler
	if not throw then
		return false, nil
	end
	for _, containerId in AUTO_ORDER do
		local list = getContainer(data, containerId)
		if list then
			for _, it in list do
				if it.id == "FragGrenade" then
					if not throw(player, dir) then
						return false, nil
					end
					it.amount -= 1
					if it.amount <= 0 then
						removeFrom(data, it, containerId, list)
					end
					return true
				end
			end
		end
	end
	return false, "You don't have a grenade"
end

-- QuickLoad { uid }: right-click ammo to fill your magazines (fullest first).
function actions.QuickLoad(_player: Player, data: Data, req: any): (boolean, string?)
	local ammo, where, list = findItem(data, req.uid)
	if not ammo or not where then
		return false, nil
	end
	local targets: { Item } = {}
	for _, containerId in AUTO_ORDER do
		local l = getContainer(data, containerId)
		if l then
			for _, it in l do
				local mag = WeaponDefs.Mags[it.id]
				if mag and mag.ammo == ammo.id then
					table.insert(targets, it)
				end
			end
		end
	end
	-- also the magazines in your equipped guns, and tube-fed guns
	for _, slot in { "Primary", "Secondary" } do
		local gun = data.equipment[slot]
		if gun then
			if gun.attachments and gun.attachments.Mag then
				table.insert(targets, gun.attachments.Mag)
			end
			table.insert(targets, gun)
		end
	end
	table.sort(targets, function(a, b)
		return (a.rounds or 0) > (b.rounds or 0)
	end)
	local moved = 0
	for _, t in targets do
		moved += loadInto(t, ammo)
		if ammo.amount <= 0 then
			break
		end
	end
	if ammo.amount <= 0 then
		removeFrom(data, ammo, where, list)
	end
	if moved == 0 then
		return false, "No magazine for that ammo"
	end
	return true
end

-- Split { uid }: halves a stack into the first free spot of the same container.
function actions.Split(player: Player, data: Data, req: any): (boolean, string?)
	local item, where, list = findItem(data, req.uid)
	if not item or not list or not where or item.amount < 2 then
		return false, nil
	end
	local half = math.floor(item.amount / 2)
	local _, gw, gh = getContainer(data, where)
	local x, y, rot = InventoryGrid.findSpace(list, gw, gh, sizeOf(item.id), sizeOf)
	if not x then
		return false, "No room to split"
	end
	item.amount -= half
	local new = PlayerData.newItem(item.id, half)
	new.x, new.y, new.rot = x :: number, y :: number, rot == true
	table.insert(list, new)
	return true
end

-- Use { uid }: consumables. Takes def.use.duration seconds; cancelled if the
-- item leaves the inventory or the player dies meanwhile.
local using: { [Player]: boolean } = {}

function actions.Use(player: Player, data: Data, req: any): (boolean, string?)
	local item = findItem(data, req.uid)
	local def = item and ItemDefs.get(item.id)
	if not item or not def or not def.use then
		return false, nil
	end
	if using[player] then
		return false, "Already using something"
	end
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, nil
	end
	local effect = def.use
	using[player] = true
	Remotes.InventorySync:FireClient(player, { kind = "UseStarted", uid = item.uid, name = def.name, duration = effect.duration })
	-- Everyone's client reads these to play the use animation on this character.
	local character = player.Character :: Model
	character:SetAttribute("UseAnim", effect.anim or "Pills")
	character:SetAttribute("UseItem", item.id)
	character:SetAttribute("UseDuration", effect.duration)

	task.delay(effect.duration, function()
		using[player] = nil
		Remotes.InventorySync:FireClient(player, { kind = "UseEnded" })
		if character.Parent then
			character:SetAttribute("UseAnim", nil)
			character:SetAttribute("UseItem", nil)
			character:SetAttribute("UseDuration", nil)
		end
		if not player.Parent or humanoid.Health <= 0 or PlayerData.get(player) ~= data then
			return
		end
		local stillItem, where, list = findItem(data, item.uid)
		if not stillItem or not where then
			return
		end
		local applyUse = InventoryService.applyUse
		local applied, why = true, nil
		if applyUse then
			applied, why = applyUse(player, effect)
		end
		if not applied then
			if why then
				notify(player, why)
			end
			return
		end
		stillItem.amount -= 1
		if stillItem.amount <= 0 then
			removeFrom(data, stillItem, where, list)
		end
		InventoryService.sendState(player)
	end)
	return true
end

---------------------------------------------------------------------------
-- Remote handling with rate limiting
---------------------------------------------------------------------------

local budget: { [Player]: { count: number, window: number } } = {}

local function allowed(player: Player): boolean
	local now = os.clock()
	local b = budget[player]
	if not b or now - b.window >= 1 then
		budget[player] = { count = 1, window = now }
		return true
	end
	b.count += 1
	return b.count <= Config.Inventory.MaxActionsPerSecond
end

local function handle(player: Player, req: any)
	if typeof(req) ~= "table" or typeof(req.type) ~= "string" or not allowed(player) then
		return
	end
	if req.uid ~= nil and typeof(req.uid) ~= "string" then
		return
	end
	if req.x ~= nil and (typeof(req.x) ~= "number" or req.x ~= req.x) then
		return -- also rejects NaN
	end
	if req.y ~= nil and (typeof(req.y) ~= "number" or req.y ~= req.y) then
		return
	end
	if req.rot ~= nil and typeof(req.rot) ~= "boolean" then
		return
	end
	local data = PlayerData.get(player)
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not data or not humanoid or humanoid.Health <= 0 then
		return
	end
	local fn = actions[req.type]
	if not fn then
		return
	end
	local ok, reason = fn(player, data, req)
	if not ok and reason then
		notify(player, reason)
	end
	if req.type == "ToggleNVG" or req.type == "ToggleLight" then
		return -- nothing in the inventory changed
	end
	if req.type ~= "Use" or not ok then
		InventoryService.sendState(player) -- also re-syncs the client after a refused move
	end
end

function InventoryService.start()
	Remotes.InventoryAction.OnServerEvent:Connect(handle)
	GroundItems.onPrompt = function(player, uid)
		handle(player, { type = "Pickup", uid = uid })
	end
	Players.PlayerRemoving:Connect(function(player)
		budget[player] = nil
		using[player] = nil
	end)
end

-- Helpers for WeaponService.
InventoryService.findItem = findItem
InventoryService.removeFrom = removeFrom
InventoryService.getContainer = getContainer
InventoryService.notify = notify
InventoryService.AUTO_ORDER = AUTO_ORDER

-- Puts an item into the inventory anywhere it fits, else on the ground.
function InventoryService.giveOrDrop(player: Player, data: Data, item: Item)
	local ok = autoPlace(data, item)
	if ok and (item.amount <= 0 or findItem(data, item.uid)) then
		return
	end
	if item.amount > 0 then
		local pos = dropPosition(player)
		if pos then
			GroundItems.spawn(item, pos, Config.Loot.DroppedItemLifetime)
		end
	end
end

-- Drops everything a player has around `position` (death / killed logout body).
function InventoryService.dropAll(data: Data, position: Vector3)
	local function scatter(): Vector3
		local a = math.random() * math.pi * 2
		local r = 1 + math.random() * 2.5
		return position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
	end
	for slot, worn in data.equipment do
		GroundItems.spawn(worn, scatter(), Config.Loot.DroppedItemLifetime)
		data.equipment[slot] = nil
	end
	for _, it in data.pockets do
		GroundItems.spawn(it, scatter(), Config.Loot.DroppedItemLifetime)
	end
	table.clear(data.pockets)
end

return InventoryService
