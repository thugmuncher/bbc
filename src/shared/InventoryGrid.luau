--!strict
-- Pure grid math for the Unturned-style inventory. No Roblox APIs, so it runs
-- the same on server and client (and in unit tests).
--
-- Coordinates are 0-based: x = column, y = row. An item at (x, y) with size
-- w x h covers columns x..x+w-1 and rows y..y+h-1.

export type Item = {
	uid: string,
	id: string,
	amount: number,
	x: number,
	y: number,
	rot: boolean,
	contents: { Item }?, -- items stored inside clothing / backpacks
	rounds: number?, -- magazines and tube-fed guns: bullets loaded
	durability: number?, -- armor: 0..100
	attachments: { [string]: Item }?, -- guns: Optic / Grip / Muzzle / Mag
	mode: string?, -- guns: selected fire mode
	skin: string?, -- clothing / gear: camo or colour id (Skins.luau)
}

local InventoryGrid = {}

-- Size of an item on the grid, taking rotation into account.
function InventoryGrid.dims(size: { w: number, h: number }, rot: boolean): (number, number)
	if rot then
		return size.h, size.w
	end
	return size.w, size.h
end

local function overlaps(ax: number, ay: number, aw: number, ah: number, bx: number, by: number, bw: number, bh: number): boolean
	return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

-- getSize(item) -> {w, h} of the item's definition. Passed in so this module
-- stays free of ItemDefs (keeps tests simple).
export type SizeLookup = (id: string) -> { w: number, h: number }

-- Can a w x h block go at (x, y)? ignoreUid lets an item "move onto itself".
function InventoryGrid.fits(
	items: { Item },
	gw: number,
	gh: number,
	w: number,
	h: number,
	x: number,
	y: number,
	getSize: SizeLookup,
	ignoreUid: string?
): boolean
	if x < 0 or y < 0 or x + w > gw or y + h > gh then
		return false
	end
	if x % 1 ~= 0 or y % 1 ~= 0 then
		return false
	end
	for _, other in items do
		if other.uid ~= ignoreUid then
			local ow, oh = InventoryGrid.dims(getSize(other.id), other.rot)
			if overlaps(x, y, w, h, other.x, other.y, ow, oh) then
				return false
			end
		end
	end
	return true
end

-- First free spot, scanning rows top to bottom. Tries unrotated, then rotated.
function InventoryGrid.findSpace(
	items: { Item },
	gw: number,
	gh: number,
	size: { w: number, h: number },
	getSize: SizeLookup
): (number?, number?, boolean?)
	for _, rot in { false, true } do
		local w, h = InventoryGrid.dims(size, rot)
		if w <= gw and h <= gh then
			for y = 0, gh - h do
				for x = 0, gw - w do
					if InventoryGrid.fits(items, gw, gh, w, h, x, y, getSize) then
						return x, y, rot
					end
				end
			end
		end
		if size.w == size.h then
			break -- square items look the same rotated
		end
	end
	return nil, nil, nil
end

-- Item covering cell (x, y), if any.
function InventoryGrid.itemAt(items: { Item }, x: number, y: number, getSize: SizeLookup): Item?
	for _, it in items do
		local w, h = InventoryGrid.dims(getSize(it.id), it.rot)
		if x >= it.x and x < it.x + w and y >= it.y and y < it.y + h then
			return it
		end
	end
	return nil
end

-- Deep copy (for sending snapshots and saving).
function InventoryGrid.copy(item: Item): Item
	local c: Item = {
		uid = item.uid,
		id = item.id,
		amount = item.amount,
		x = item.x,
		y = item.y,
		rot = item.rot,
	}
	c.rounds = item.rounds
	c.durability = item.durability
	c.mode = item.mode
	c.skin = item.skin
	if item.attachments then
		local att = {}
		for slot, a in item.attachments do
			att[slot] = InventoryGrid.copy(a)
		end
		c.attachments = att
	end
	if item.contents then
		local list = {}
		for i, sub in item.contents do
			list[i] = InventoryGrid.copy(sub)
		end
		c.contents = list
	end
	return c
end

return InventoryGrid
