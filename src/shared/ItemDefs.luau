--!strict
-- Every item in the game. Add new items here.
--
-- size   = tiles the item takes up in a grid (w x h). Rotating swaps them.
-- stack  = max amount per stack (1 = not stackable).
-- slot   = equipment slot the item goes in (clothing / gear).
-- grid   = storage the item adds when equipped (clothing and backpacks).
-- warmth = how much the clothing protects from cold (Snowy Island).
-- waterproof = 0..1, how much it slows getting wet from rain.
-- use    = what happens when the item is used (right-click). Healing items
--          restore `heal` health gradually over `healOver` seconds.

export type UseEffect = {
	duration: number, -- seconds the use animation takes
	anim: string?, -- Wrap | Eat | Drink | Pills | Medkit (see Config.UseAnimations)
	heal: number?, -- health restored gradually after use...
	healOver: number?, -- ...over this many seconds
	food: number?,
	water: number?,
	health: number?,
	stamina: number?,
	immunity: number?,
	stopBleed: boolean?,
	fixLeg: boolean?,
	cureInfection: boolean?,
	warmth: number?,
}

export type ItemDef = {
	id: string,
	name: string,
	desc: string,
	category: string,
	size: { w: number, h: number },
	stack: number,
	color: Color3,
	slot: string?,
	grid: { w: number, h: number }?,
	warmth: number?,
	waterproof: number?,
	gasMask: boolean?,
	use: UseEffect?,
}

local ItemDefs: { [string]: ItemDef } = {}

local function add(def: any)
	def.stack = def.stack or 1
	ItemDefs[def.id] = def :: ItemDef
end

-- Equipment slots, in UI order. Slots with storage are marked in GridSlots.
local Slots = { "Hat", "Mask", "Shirt", "Vest", "Pants", "Backpack", "Primary", "Secondary" }
local GridSlots = { "Shirt", "Pants", "Vest", "Backpack" }

---------------------------------------------------------------------------
-- Food & drink
---------------------------------------------------------------------------
add({ id = "CannedBeans", name = "Canned Beans", desc = "Filling. +35 food.", category = "Food",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(168, 120, 72),
	use = { duration = 2.5, anim = "Eat", food = 35 } })
add({ id = "MRE", name = "MRE", desc = "Military ration. +60 food, +10 water.", category = "Food",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(120, 110, 70),
	use = { duration = 4, anim = "Eat", food = 60, water = 10 } })
add({ id = "Dates", name = "Dried Dates", desc = "A handful of dates. +15 food.", category = "Food",
	size = { w = 1, h = 1 }, stack = 4, color = Color3.fromRGB(110, 60, 40),
	use = { duration = 1.2, anim = "Eat", food = 15 } })
add({ id = "WaterBottle", name = "Bottled Water", desc = "+40 water.", category = "Food",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(80, 150, 210),
	use = { duration = 2, anim = "Drink", water = 40 } })
add({ id = "Canteen", name = "Canteen", desc = "+60 water.", category = "Food",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(70, 90, 60),
	use = { duration = 2.5, anim = "Drink", water = 60 } })
add({ id = "EnergyDrink", name = "Energy Drink", desc = "+20 water, refills stamina.", category = "Food",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(200, 220, 40),
	use = { duration = 1.5, anim = "Drink", water = 20, stamina = 100 } })
add({ id = "HotTea", name = "Thermos of Tea", desc = "+25 water, warms you up.", category = "Food",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(150, 60, 50),
	use = { duration = 2.5, anim = "Drink", water = 25, warmth = 30 } })

---------------------------------------------------------------------------
-- Medical
---------------------------------------------------------------------------
add({ id = "Rag", name = "Rag", desc = "Slow to wrap. Stops bleeding, heals 15 over 10s.", category = "Medical",
	size = { w = 1, h = 1 }, stack = 3, color = Color3.fromRGB(190, 180, 160),
	use = { duration = 4, anim = "Wrap", stopBleed = true, heal = 15, healOver = 10 } })
add({ id = "Bandage", name = "Bandage", desc = "Quick to wrap. Stops bleeding, heals 25 over 5s.", category = "Medical",
	size = { w = 1, h = 1 }, stack = 3, color = Color3.fromRGB(235, 235, 230),
	use = { duration = 2, anim = "Wrap", stopBleed = true, heal = 25, healOver = 5 } })
add({ id = "Medkit", name = "Medkit", desc = "Stops bleeding, heals 60 over 6s.", category = "Medical",
	size = { w = 2, h = 2 }, color = Color3.fromRGB(200, 40, 40),
	use = { duration = 5, anim = "Medkit", stopBleed = true, heal = 60, healOver = 6 } })
add({ id = "Splint", name = "Splint", desc = "Fixes a broken leg.", category = "Medical",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(150, 120, 80),
	use = { duration = 5, anim = "Wrap", fixLeg = true } })
add({ id = "Antibiotics", name = "Antibiotics", desc = "+50 immunity, cures infection.", category = "Medical",
	size = { w = 1, h = 1 }, stack = 2, color = Color3.fromRGB(80, 200, 120),
	use = { duration = 2, anim = "Pills", immunity = 50, cureInfection = true } })
add({ id = "Vaccine", name = "Vaccine", desc = "Full immunity, cures infection.", category = "Medical",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(40, 230, 140),
	use = { duration = 3, anim = "Pills", immunity = 100, cureInfection = true } })

---------------------------------------------------------------------------
-- Clothing & gear (grid = storage it adds)
---------------------------------------------------------------------------
add({ id = "Shemagh", name = "Shemagh", desc = "Head wrap. A little warmth.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Hat", warmth = 5, color = Color3.fromRGB(200, 180, 140) })
add({ id = "Beanie", name = "Wool Beanie", desc = "Keeps your head warm.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Hat", warmth = 12, color = Color3.fromRGB(60, 60, 70) })
add({ id = "GasMask", name = "Gas Mask", desc = "Protects you in toxic zones.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Mask", gasMask = true, color = Color3.fromRGB(50, 55, 50) })

add({ id = "TShirt", name = "T-Shirt", desc = "Small pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 2, h = 2 }, warmth = 3,
	color = Color3.fromRGB(170, 170, 160) })
add({ id = "DesertShirt", name = "Desert Combat Shirt", desc = "Roomy chest pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 6,
	color = Color3.fromRGB(190, 165, 120) })
add({ id = "WinterCoat", name = "Winter Parka", desc = "Very warm, mostly waterproof.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Shirt", grid = { w = 3, h = 3 }, warmth = 45, waterproof = 0.7,
	color = Color3.fromRGB(70, 80, 95) })
add({ id = "Raincoat", name = "Raincoat", desc = "Keeps you dry.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Shirt", grid = { w = 2, h = 2 }, warmth = 10, waterproof = 0.95,
	color = Color3.fromRGB(220, 190, 40) })

add({ id = "Jeans", name = "Jeans", desc = "Basic pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 2, h = 2 }, warmth = 6,
	color = Color3.fromRGB(60, 80, 120) })
add({ id = "CargoPants", name = "Cargo Pants", desc = "Lots of pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 4, h = 2 }, warmth = 8,
	color = Color3.fromRGB(150, 135, 100) })
add({ id = "SnowPants", name = "Insulated Snow Pants", desc = "Warm and water resistant.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Pants", grid = { w = 3, h = 2 }, warmth = 30, waterproof = 0.5,
	color = Color3.fromRGB(230, 230, 235) })

add({ id = "ChestRig", name = "Chest Rig", desc = "Quick-access pouches.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Vest", grid = { w = 4, h = 2 }, warmth = 2,
	color = Color3.fromRGB(100, 95, 70) })
add({ id = "PlateCarrier", name = "Plate Carrier", desc = "Armored vest with pouches.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Vest", grid = { w = 4, h = 3 }, warmth = 4,
	color = Color3.fromRGB(80, 75, 60) })

add({ id = "Satchel", name = "Satchel", desc = "Small shoulder bag.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Backpack", grid = { w = 4, h = 3 },
	color = Color3.fromRGB(120, 85, 55) })
add({ id = "Daypack", name = "Daypack", desc = "A decent backpack.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Backpack", grid = { w = 5, h = 4 },
	color = Color3.fromRGB(70, 90, 70) })
add({ id = "MilitaryPack", name = "Military Rucksack", desc = "Huge storage.", category = "Clothing",
	size = { w = 4, h = 4 }, slot = "Backpack", grid = { w = 8, h = 5 }, warmth = 3,
	color = Color3.fromRGB(85, 90, 60) })

---------------------------------------------------------------------------
-- Misc / survival
---------------------------------------------------------------------------
add({ id = "Matches", name = "Matches", desc = "Used to light fires (coming soon).", category = "Misc",
	size = { w = 1, h = 1 }, stack = 5, color = Color3.fromRGB(210, 120, 60) })
add({ id = "Scrap", name = "Scrap Metal", desc = "Crafting material (coming soon).", category = "Misc",
	size = { w = 2, h = 1 }, stack = 5, color = Color3.fromRGB(130, 130, 135) })
add({ id = "Binoculars", name = "Binoculars", desc = "For scouting (coming soon).", category = "Misc",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(40, 40, 40) })

local M = {}
M.Items = ItemDefs
M.Slots = Slots
M.GridSlots = GridSlots

function M.get(id: string): ItemDef?
	return ItemDefs[id]
end

function M.isGridSlot(slot: string): boolean
	return table.find(GridSlots, slot) ~= nil
end

return M
