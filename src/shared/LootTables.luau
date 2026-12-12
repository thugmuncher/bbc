--!strict
-- What each loot spawn tier can roll. weight = relative chance.
-- Tag a Part in the map "LootSpawn" and give it a string attribute Tier
-- (Civilian, Medical, Police, Military, Industrial, Winter).

export type Entry = { id: string, weight: number, min: number?, max: number? }

local LootTables: { [string]: { Entry } } = {
	Civilian = {
		{ id = "CannedBeans", weight = 10 },
		{ id = "Dates", weight = 8, min = 1, max = 4 },
		{ id = "WaterBottle", weight = 10 },
		{ id = "EnergyDrink", weight = 4 },
		{ id = "Rag", weight = 8, min = 1, max = 3 },
		{ id = "TShirt", weight = 5 },
		{ id = "Jeans", weight = 5 },
		{ id = "Shemagh", weight = 4 },
		{ id = "Satchel", weight = 3 },
		{ id = "Matches", weight = 4, min = 1, max = 5 },
		{ id = "Binoculars", weight = 1 },
	},
	Medical = {
		{ id = "Bandage", weight = 10, min = 1, max = 3 },
		{ id = "Rag", weight = 6, min = 1, max = 3 },
		{ id = "Splint", weight = 5 },
		{ id = "Medkit", weight = 3 },
		{ id = "Antibiotics", weight = 5, min = 1, max = 2 },
		{ id = "Vaccine", weight = 1 },
		{ id = "WaterBottle", weight = 4 },
	},
	Police = {
		{ id = "Bandage", weight = 6, min = 1, max = 2 },
		{ id = "ChestRig", weight = 4 },
		{ id = "CargoPants", weight = 4 },
		{ id = "Daypack", weight = 3 },
		{ id = "EnergyDrink", weight = 5 },
		{ id = "Binoculars", weight = 3 },
		-- Pistols and pistol ammo get added here in the guns update.
	},
	Military = {
		{ id = "MRE", weight = 8 },
		{ id = "Canteen", weight = 6 },
		{ id = "DesertShirt", weight = 5 },
		{ id = "CargoPants", weight = 5 },
		{ id = "PlateCarrier", weight = 3 },
		{ id = "MilitaryPack", weight = 2 },
		{ id = "GasMask", weight = 3 },
		{ id = "Medkit", weight = 2 },
		{ id = "Bandage", weight = 5, min = 1, max = 3 },
		-- Rifles and rifle ammo get added here in the guns update.
	},
	Industrial = {
		{ id = "Scrap", weight = 10, min = 1, max = 5 },
		{ id = "Matches", weight = 5, min = 1, max = 5 },
		{ id = "Rag", weight = 6, min = 1, max = 3 },
		{ id = "GasMask", weight = 2 },
		{ id = "WaterBottle", weight = 4 },
	},
	Winter = {
		{ id = "Beanie", weight = 8 },
		{ id = "WinterCoat", weight = 4 },
		{ id = "SnowPants", weight = 4 },
		{ id = "Raincoat", weight = 4 },
		{ id = "HotTea", weight = 6 },
		{ id = "CannedBeans", weight = 6 },
		{ id = "Matches", weight = 6, min = 1, max = 5 },
	},
}

return LootTables
