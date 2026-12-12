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
add({ id = "PlateCarrier", name = "Plate Carrier", desc = "Armored vest: cuts body damage by 40%.", category = "Clothing",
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
-- Weapons (stats in WeaponDefs). Guns keep their attachments and magazine.
---------------------------------------------------------------------------
add({ id = "Knife", name = "Combat Knife", desc = "Quick melee.", category = "Weapon",
	size = { w = 1, h = 2 }, slot = "Secondary", color = Color3.fromRGB(90, 90, 95) })
add({ id = "Axe", name = "Fire Axe", desc = "Slow, heavy melee.", category = "Weapon",
	size = { w = 1, h = 3 }, slot = "Primary", color = Color3.fromRGB(170, 40, 35) })
add({ id = "Pistol", name = "Service Pistol", desc = "9mm sidearm. 15-round mags.", category = "Weapon",
	size = { w = 2, h = 2 }, slot = "Secondary", color = Color3.fromRGB(45, 45, 48) })
add({ id = "Shotgun", name = "Pump Shotgun", desc = "12 gauge, loads shells one by one.", category = "Weapon",
	size = { w = 5, h = 2 }, slot = "Primary", color = Color3.fromRGB(60, 50, 40) })
add({ id = "AKRifle", name = "AK Rifle", desc = "7.62x39 assault rifle. Auto / semi.", category = "Weapon",
	size = { w = 5, h = 2 }, slot = "Primary", color = Color3.fromRGB(120, 75, 40) })
add({ id = "MarksmanRifle", name = "Marksman Rifle", desc = ".308 DMR. Semi-auto, accurate.", category = "Weapon",
	size = { w = 6, h = 2 }, slot = "Primary", color = Color3.fromRGB(70, 75, 60) })
add({ id = "BoltRifle", name = "Bolt-Action Rifle", desc = ".308 sniper rifle. Hits very hard.", category = "Weapon",
	size = { w = 6, h = 2 }, slot = "Primary", color = Color3.fromRGB(85, 60, 40) })

-- Ammo (drag onto a matching magazine to load it)
add({ id = "Ammo9mm", name = "9mm Rounds", desc = "For pistol magazines.", category = "Ammo",
	size = { w = 1, h = 1 }, stack = 30, color = Color3.fromRGB(200, 170, 80) })
add({ id = "Ammo762", name = "7.62x39 Rounds", desc = "For AK magazines.", category = "Ammo",
	size = { w = 1, h = 1 }, stack = 30, color = Color3.fromRGB(190, 140, 60) })
add({ id = "Ammo308", name = ".308 Rounds", desc = "For marksman and sniper magazines.", category = "Ammo",
	size = { w = 1, h = 1 }, stack = 20, color = Color3.fromRGB(210, 160, 70) })
add({ id = "Shells12g", name = "12 Gauge Shells", desc = "Shotgun shells.", category = "Ammo",
	size = { w = 1, h = 1 }, stack = 12, color = Color3.fromRGB(180, 40, 30) })

-- Magazines (hold rounds; reloading swaps in your fullest one)
add({ id = "PistolMag", name = "Pistol Magazine", desc = "15 rounds of 9mm.", category = "Magazine",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(55, 55, 58) })
add({ id = "AKMag", name = "AK Magazine", desc = "30 rounds of 7.62x39.", category = "Magazine",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(110, 70, 40) })
add({ id = "DMRMag", name = "Marksman Magazine", desc = "10 rounds of .308.", category = "Magazine",
	size = { w = 1, h = 2 }, color = Color3.fromRGB(60, 62, 55) })
add({ id = "SniperMag", name = "Sniper Magazine", desc = "5 rounds of .308.", category = "Magazine",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(70, 55, 40) })

-- Attachments (hold T with a gun out to put them on)
add({ id = "CombatOptic", name = "Combat Optic", desc = "Compact red dot. 1x.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(40, 40, 40) })
add({ id = "Holographic", name = "Holographic Sight", desc = "Ring-and-dot holo. 1x.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(50, 50, 52) })
add({ id = "ACOG", name = "ACOG Scope", desc = "4x combat scope.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(60, 58, 50) })
add({ id = "ACOGHybrid", name = "ACOG Hybrid", desc = "4x scope with a red dot on top. Press V to switch.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(70, 66, 55) })
add({ id = "PSO1", name = "PSO-1 Scope", desc = "4x marksman scope with rangefinder.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(35, 38, 35) })
add({ id = "BlueSteel", name = "Blue Steel Scope", desc = "Military 4-8x sniper/DMR scope. Scroll to zoom.", category = "Attachment",
	size = { w = 3, h = 1 }, color = Color3.fromRGB(40, 55, 80) })
add({ id = "VerticalGrip", name = "Vertical Grip", desc = "Less vertical recoil.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(45, 45, 45) })
add({ id = "HorizontalGrip", name = "Horizontal Grip", desc = "Less sideways recoil, tighter hipfire.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(60, 55, 45) })
add({ id = "MobilityGrip", name = "Mobility Grip", desc = "Faster reload, draw and aiming.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(70, 90, 70) })
add({ id = "Suppressor", name = "Suppressor", desc = "Quieter shots, hides the flash.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(30, 30, 32) })
add({ id = "SpecializedSuppressor", name = "Specialized Suppressor", desc = "Rare. Much quieter, less recoil.", category = "Attachment",
	size = { w = 3, h = 1 }, color = Color3.fromRGB(25, 28, 35) })

-- Helmets (armor)
add({ id = "MilitaryHelmet", name = "Military Helmet", desc = "Cuts headshot damage by 35%.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Hat", warmth = 4, color = Color3.fromRGB(80, 85, 60) })
add({ id = "BallisticHelmet", name = "Ballistic Helmet", desc = "Cuts headshot damage by 50%.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Hat", warmth = 4, color = Color3.fromRGB(50, 55, 50) })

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
