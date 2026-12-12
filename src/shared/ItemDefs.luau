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
	skins: { string }?, -- camos / colours it can come in (Skins.luau)
	stealth: number?, -- 0..1: zombies spot you this much later
	mounts: { string }?, -- item ids that can be mounted on it (helmet NVG)
	use: UseEffect?,
}

local Skins = require(script.Parent.Skins)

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
-- Clothing & gear (grid = storage it adds; skins = camos / colours it can
-- roll, see Skins.luau; armor stats are in WeaponDefs.Armor)
---------------------------------------------------------------------------
local MAP_CAMOS = Skins.MapCamos
local MIL_COLORS = Skins.MilitaryColors
local PATROL = Skins.PatrolCamos
local CIV = Skins.CivilianColors
local BAGS = Skins.BagColors

-- Head: hats and helmets
add({ id = "Shemagh", name = "Shemagh", desc = "Head wrap. A little warmth.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Hat", warmth = 5, color = Color3.fromRGB(200, 180, 140) })
add({ id = "Beanie", name = "Wool Beanie", desc = "Keeps your head warm.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Hat", warmth = 12, color = Color3.fromRGB(60, 60, 70) })
add({ id = "RiotHelmet", name = "Riot Helmet", desc = "Police helmet with a visor. Great against melee and bites, weak against bullets.",
	category = "Armor", size = { w = 2, h = 2 }, slot = "Hat", warmth = 3, color = Color3.fromRGB(30, 30, 34),
	skins = { "Black", "Navy" } })
add({ id = "TacticalHelmet", name = "Tactical Helmet", desc = "Light bump helmet. Some protection.",
	category = "Armor", size = { w = 2, h = 2 }, slot = "Hat", warmth = 3, color = Color3.fromRGB(40, 40, 42),
	skins = { "Black", "Tan", "Olive", "Sage", "DesertCamo", "SnowCamo", "SnowWoodland" } })
add({ id = "MilitaryHelmet", name = "Military Helmet", desc = "Standard combat helmet.",
	category = "Armor", size = { w = 2, h = 2 }, slot = "Hat", warmth = 4, color = Color3.fromRGB(80, 85, 60),
	skins = MIL_COLORS })
add({ id = "AssaultHelmet", name = "Assault Helmet", desc = "Heavy helmet with an armored visor. Very tough.",
	category = "Armor", size = { w = 2, h = 3 }, slot = "Hat", warmth = 5, color = Color3.fromRGB(70, 76, 52),
	skins = { "Olive", "Black", "Tan", "SnowCamo", "SnowWoodland" } })
add({ id = "SpecOpsHelmet", name = "Spec Ops Helmet", desc = "Top-tier helmet with a night vision mount. Drag night vision onto it.",
	category = "Armor", size = { w = 2, h = 2 }, slot = "Hat", warmth = 4, color = Color3.fromRGB(34, 36, 36),
	skins = { "Black", "Tan", "Olive", "DesertCamo", "SnowCamo", "SnowWoodland" }, mounts = { "NightVision" } })

-- Face
add({ id = "GasMask", name = "Gas Mask", desc = "Protects you in toxic zones.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Mask", gasMask = true, color = Color3.fromRGB(50, 55, 50) })
add({ id = "Bandana", name = "Bandana", desc = "Covers your face.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Mask", warmth = 2, color = Color3.fromRGB(150, 34, 34),
	skins = { "Red", "Black", "Navy", "Olive" } })
add({ id = "SkiMask", name = "Ski Mask", desc = "Warm, and nobody knows who you are.", category = "Clothing",
	size = { w = 1, h = 1 }, slot = "Mask", warmth = 8, stealth = 0.05, color = Color3.fromRGB(24, 24, 26) })

-- Tops: civilian
add({ id = "TShirt", name = "Shirt", desc = "Small pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 2, h = 2 }, warmth = 4,
	color = Color3.fromRGB(170, 170, 160), skins = CIV })
add({ id = "Hoodie", name = "Hoodie", desc = "Comfy, a bit warm.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 15,
	color = Color3.fromRGB(90, 90, 96), skins = CIV })
add({ id = "Jacket", name = "Jacket", desc = "Warm and a little water resistant.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 22, waterproof = 0.35,
	color = Color3.fromRGB(80, 70, 60), skins = CIV })
add({ id = "Parka", name = "Parka", desc = "Very warm, mostly waterproof.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Shirt", grid = { w = 3, h = 3 }, warmth = 45, waterproof = 0.7,
	color = Color3.fromRGB(70, 80, 95), skins = CIV })
add({ id = "Raincoat", name = "Raincoat", desc = "Keeps you dry.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Shirt", grid = { w = 2, h = 2 }, warmth = 10, waterproof = 0.95,
	color = Color3.fromRGB(220, 190, 40) })

-- Tops: militia
add({ id = "ThiefTop", name = "Thief Top", desc = "Dark, quiet clothing. Harder to spot.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 8, stealth = 0.1,
	color = Color3.fromRGB(22, 22, 24) })
add({ id = "KevlarCoat", name = "Kevlar Coat", desc = "Long black coat with kevlar lining.", category = "Armor",
	size = { w = 3, h = 3 }, slot = "Shirt", grid = { w = 3, h = 3 }, warmth = 25, waterproof = 0.3,
	color = Color3.fromRGB(20, 20, 22) })

-- Tops: military
add({ id = "TacticalShirt", name = "Tactical Shirt", desc = "Long-sleeve combat shirt.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 10,
	color = Color3.fromRGB(110, 110, 80), skins = MIL_COLORS })
add({ id = "MilitaryShirt", name = "Military Shirt", desc = "Uniform shirt with chest pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Shirt", grid = { w = 3, h = 2 }, warmth = 8,
	color = Color3.fromRGB(190, 165, 120), skins = MAP_CAMOS })
add({ id = "AssaultJacket", name = "Assault Jacket", desc = "Rugged jacket, lots of pockets.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Shirt", grid = { w = 4, h = 3 }, warmth = 18, waterproof = 0.2,
	color = Color3.fromRGB(100, 104, 74), skins = MIL_COLORS })
add({ id = "PatrolJacket", name = "Patrol Jacket", desc = "Warm field jacket in Russian-style camo.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Shirt", grid = { w = 4, h = 2 }, warmth = 24, waterproof = 0.3,
	color = Color3.fromRGB(150, 154, 106), skins = PATROL })

-- Bottoms
add({ id = "Jeans", name = "Jeans", desc = "Basic pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 2, h = 2 }, warmth = 6,
	color = Color3.fromRGB(60, 80, 120) })
add({ id = "CargoPants", name = "Cargo Pants", desc = "Lots of pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 4, h = 2 }, warmth = 8,
	color = Color3.fromRGB(150, 135, 100) })
add({ id = "SnowPants", name = "Insulated Snow Pants", desc = "Warm and water resistant.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Pants", grid = { w = 3, h = 2 }, warmth = 30, waterproof = 0.5,
	color = Color3.fromRGB(230, 230, 235) })
add({ id = "ThiefPants", name = "Thief Pants", desc = "Dark, quiet clothing. Harder to spot.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 2, h = 2 }, warmth = 6, stealth = 0.1,
	color = Color3.fromRGB(22, 22, 24) })
add({ id = "KevlarPants", name = "Kevlar Pants", desc = "Black pants with kevlar panels.", category = "Armor",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 2, h = 2 }, warmth = 10,
	color = Color3.fromRGB(20, 20, 22) })
add({ id = "MilitaryPants", name = "Military Pants", desc = "Uniform pants with cargo pockets.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Pants", grid = { w = 4, h = 2 }, warmth = 10,
	color = Color3.fromRGB(190, 165, 120), skins = MAP_CAMOS })
add({ id = "PatrolPants", name = "Patrol Pants", desc = "Warm field pants in Russian-style camo.", category = "Clothing",
	size = { w = 2, h = 3 }, slot = "Pants", grid = { w = 4, h = 2 }, warmth = 14, waterproof = 0.2,
	color = Color3.fromRGB(150, 154, 106), skins = PATROL })

-- Vests. Tactical / assault = storage, barely any protection.
add({ id = "TacticalVest", name = "Tactical Vest", desc = "Lots of pouches, almost no protection.", category = "Armor",
	size = { w = 3, h = 2 }, slot = "Vest", grid = { w = 5, h = 2 }, warmth = 2, color = Color3.fromRGB(92, 98, 60),
	skins = { "Olive", "Sage", "DesertCamo", "Tan", "SnowCamo", "SnowWoodland", "Black", "JetBlackWhite" } })
add({ id = "AssaultVest", name = "Assault Vest", desc = "Big storage vest, almost no protection.", category = "Armor",
	size = { w = 3, h = 3 }, slot = "Vest", grid = { w = 6, h = 3 }, warmth = 3, color = Color3.fromRGB(100, 96, 70),
	skins = MIL_COLORS })
add({ id = "StabVest", name = "Stab Vest", desc = "Stops knives and bites well. Not bullets.", category = "Armor",
	size = { w = 2, h = 2 }, slot = "Vest", grid = { w = 2, h = 1 }, warmth = 3, color = Color3.fromRGB(30, 40, 70),
	skins = { "Navy", "Black" } })
add({ id = "CivilianVest", name = "Civilian Vest", desc = "Soft body armor. Light protection.", category = "Armor",
	size = { w = 2, h = 2 }, slot = "Vest", grid = { w = 2, h = 2 }, warmth = 3, color = Color3.fromRGB(110, 112, 116),
	skins = { "Gray", "Black", "Khaki" } })
add({ id = "MilitaryVest", name = "Military Vest", desc = "Armored plate vest.", category = "Armor",
	size = { w = 3, h = 3 }, slot = "Vest", grid = { w = 4, h = 3 }, warmth = 4, color = Color3.fromRGB(80, 75, 60),
	skins = MAP_CAMOS })
add({ id = "SpecOpsVest", name = "Spec Ops Vest", desc = "Rare. Better plates than the military vest.", category = "Armor",
	size = { w = 3, h = 3 }, slot = "Vest", grid = { w = 4, h = 3 }, warmth = 4, color = Color3.fromRGB(34, 36, 36),
	skins = { "Black", "DesertCamo", "Tan", "SnowCamo", "SnowWoodland", "Olive" } })

-- Backpacks: civilian
add({ id = "SchoolBag", name = "School Bag", desc = "Small backpack.", category = "Clothing",
	size = { w = 2, h = 2 }, slot = "Backpack", grid = { w = 4, h = 3 }, color = Color3.fromRGB(40, 40, 44), skins = BAGS })
add({ id = "DuffleBag", name = "Duffle Bag", desc = "Wide shoulder bag.", category = "Clothing",
	size = { w = 3, h = 2 }, slot = "Backpack", grid = { w = 6, h = 3 }, color = Color3.fromRGB(40, 40, 44), skins = BAGS })
add({ id = "HikingBag", name = "Hiking Bag", desc = "A decent backpack.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Backpack", grid = { w = 6, h = 4 }, color = Color3.fromRGB(40, 40, 44), skins = BAGS })
-- Backpacks: military
add({ id = "AssaultBag", name = "Assault Bag", desc = "Compact military pack.", category = "Clothing",
	size = { w = 3, h = 3 }, slot = "Backpack", grid = { w = 5, h = 4 }, color = Color3.fromRGB(92, 98, 60), skins = MIL_COLORS })
add({ id = "ALICEPack", name = "ALICE Pack", desc = "Large military pack. Second biggest.", category = "Clothing",
	size = { w = 4, h = 3 }, slot = "Backpack", grid = { w = 7, h = 5 }, warmth = 2, color = Color3.fromRGB(92, 98, 60),
	skins = MIL_COLORS })
add({ id = "Rucksack", name = "Military Rucksack", desc = "Huge. The biggest bag there is.", category = "Clothing",
	size = { w = 4, h = 4 }, slot = "Backpack", grid = { w = 8, h = 6 }, warmth = 3, color = Color3.fromRGB(85, 90, 60),
	skins = { "Olive", "Black", "Khaki" } })

-- Gear
add({ id = "NightVision", name = "Night Vision", desc = "Drag onto a Spec Ops helmet. Press N to flip it down.", category = "Gear",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(30, 34, 30) })
add({ id = "Flashlight", name = "Flashlight", desc = "Clip-on light. Press L to switch it on while you carry it.", category = "Gear",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(50, 50, 54) })

---------------------------------------------------------------------------
-- Weapons (stats in WeaponDefs). Guns keep their attachments and magazine.
---------------------------------------------------------------------------
add({ id = "Knife", name = "Combat Knife", desc = "Quick melee.", category = "Weapon",
	size = { w = 1, h = 2 }, slot = "Secondary", color = Color3.fromRGB(90, 90, 95) })
add({ id = "Axe", name = "Fire Axe", desc = "Slow, heavy melee.", category = "Weapon",
	size = { w = 1, h = 3 }, slot = "Secondary", color = Color3.fromRGB(170, 40, 35) })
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
add({ id = "Laser", name = "Laser Sight", desc = "Projects a red laser. Tighter hipfire. Press L to switch on.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(60, 30, 30) })
add({ id = "TacticalLight", name = "Weapon Light", desc = "Gun-mounted flashlight. Press L to switch on.", category = "Attachment",
	size = { w = 1, h = 1 }, color = Color3.fromRGB(45, 45, 50) })
add({ id = "LaserLight", name = "Laser-Light Combo", desc = "Rare. Light and laser in one. Press L to cycle.", category = "Attachment",
	size = { w = 2, h = 1 }, color = Color3.fromRGB(40, 44, 40) })

-- Explosives
add({ id = "FragGrenade", name = "Frag Grenade", desc = "Press G to throw. Explodes after 3.5s. Loud.", category = "Explosive",
	size = { w = 1, h = 1 }, stack = 3, color = Color3.fromRGB(70, 80, 50) })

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

-- Old item ids from earlier versions -> what they became. Applied on load.
M.Renamed = {
	ChestRig = "TacticalVest",
	PlateCarrier = "MilitaryVest",
	BallisticHelmet = "SpecOpsHelmet",
	WinterCoat = "Parka",
	DesertShirt = "MilitaryShirt",
	Satchel = "SchoolBag",
	Daypack = "HikingBag",
	MilitaryPack = "Rucksack",
}

type ItemLike = { id: string, skin: string? }

-- Can this item go in that equipment slot? Weapons follow Unturned's rule:
-- Primary takes any weapon; Secondary only small ones (slot = "Secondary":
-- pistols, compact SMGs, melee).
function M.fitsSlot(id: string, slot: string): boolean
	local def = M.get(id)
	if not def or not def.slot then
		return false
	end
	if slot == "Primary" then
		return def.slot == "Primary" or def.slot == "Secondary"
	end
	return def.slot == slot
end

-- Where right-click / pickup puts it: its own slot, or Primary if that's taken.
function M.slotFor(id: string, equipment: { [string]: any }): string?
	local def = M.get(id)
	if not def or not def.slot then
		return nil
	end
	if equipment[def.slot] == nil then
		return def.slot
	end
	if def.slot == "Secondary" and equipment.Primary == nil then
		return "Primary"
	end
	return nil
end

-- "Tactical Vest (Olive Green)"
function M.displayName(item: ItemLike): string
	local def = ItemDefs[item.id]
	local name = def and def.name or item.id
	local skin = Skins.get(item.skin)
	return if skin then name .. " (" .. skin.name .. ")" else name
end

-- Colour to draw the item with (its skin colour if it has one).
function M.colorOf(item: ItemLike): Color3
	local skin = Skins.get(item.skin)
	if skin then
		return skin.color
	end
	local def = ItemDefs[item.id]
	return def and def.color or Color3.new(0.5, 0.5, 0.5)
end

return M
