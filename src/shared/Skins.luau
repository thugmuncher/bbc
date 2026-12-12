--!strict
-- Camos and colours ("skins") that clothing, vests, helmets and backpacks come
-- in. An item instance stores its skin id in `item.skin`; the item def lists
-- which skins it can roll in `skins`.
--
-- Patterns use an uploaded image (see assets/camo/ and Config.CamoTextures).
-- Until an id is pasted there, the item just shows the pattern's base colour.
--
-- maps = which maps the skin can spawn on. nil = every map.
--   Desert: desert camo, tan.  Snow: snow camo.  Black: both.

local Config = require(script.Parent.Config)

export type Skin = {
	id: string,
	name: string,
	color: Color3, -- base colour (and the whole look when there's no pattern)
	pattern: boolean?, -- uses Config.CamoTextures[id]
	maps: { string }?,
	plain: Color3?, -- patrol gear: colour of the plain (uncamo'd) panels
}

local Skins: { [string]: Skin } = {}

local function add(s: Skin)
	Skins[s.id] = s
end

-- Map camos
add({ id = "DesertCamo", name = "Desert Camo", color = Color3.fromRGB(190, 166, 122), pattern = true, maps = { "Desert" } })
add({ id = "Tan", name = "Tan", color = Color3.fromRGB(176, 150, 108), maps = { "Desert" } })
add({ id = "SnowCamo", name = "Snow Camo", color = Color3.fromRGB(222, 226, 230), pattern = true, maps = { "Snow" } })
add({ id = "SnowWoodland", name = "Snow Woodland", color = Color3.fromRGB(140, 142, 136), pattern = true, maps = { "Snow" } })
add({ id = "Black", name = "Black", color = Color3.fromRGB(28, 28, 30) })

-- Russian-style patrol camos (any map). Patrol gear is two-tone: plain
-- panels on top, camo on the knees and lower legs / sleeves.
add({ id = "OakGreen", name = "Oak Green", color = Color3.fromRGB(70, 100, 60), pattern = true, plain = Color3.fromRGB(112, 116, 82) })
add({ id = "OakBrown", name = "Oak Brown", color = Color3.fromRGB(110, 96, 74), pattern = true, plain = Color3.fromRGB(122, 112, 88) })
add({ id = "Flora", name = "Flora", color = Color3.fromRGB(150, 154, 106), pattern = true, plain = Color3.fromRGB(126, 130, 92) })
add({ id = "Berezka", name = "Berezka", color = Color3.fromRGB(170, 178, 148), pattern = true, plain = Color3.fromRGB(128, 136, 106) })
add({ id = "TTsKO", name = "TTsKO", color = Color3.fromRGB(104, 118, 72), pattern = true, plain = Color3.fromRGB(104, 108, 76) })
add({ id = "Partizan", name = "Partizan", color = Color3.fromRGB(84, 82, 56), pattern = true, plain = Color3.fromRGB(98, 96, 70) })

-- Solid colours
add({ id = "Olive", name = "Olive Green", color = Color3.fromRGB(92, 98, 60) })
add({ id = "Sage", name = "Sage Green", color = Color3.fromRGB(140, 150, 118) })
add({ id = "JetBlackWhite", name = "Jet Black (White Markings)", color = Color3.fromRGB(16, 16, 18), pattern = true })
add({ id = "Navy", name = "Navy Blue", color = Color3.fromRGB(30, 40, 70) })
add({ id = "Red", name = "Red", color = Color3.fromRGB(150, 34, 34) })
add({ id = "Blue", name = "Blue", color = Color3.fromRGB(42, 76, 150) })
add({ id = "Green", name = "Green", color = Color3.fromRGB(46, 110, 58) })
add({ id = "Purple", name = "Purple", color = Color3.fromRGB(96, 52, 130) })
add({ id = "White", name = "White", color = Color3.fromRGB(225, 225, 222) })
add({ id = "Gray", name = "Grey", color = Color3.fromRGB(110, 112, 116) })
add({ id = "Khaki", name = "Khaki", color = Color3.fromRGB(160, 146, 108) })

local M = {}
M.Skins = Skins

-- Handy groups for ItemDefs.
M.MapCamos = { "DesertCamo", "Tan", "SnowCamo", "SnowWoodland", "Black" } -- filtered by map when rolling
M.MilitaryColors = { "DesertCamo", "Tan", "SnowCamo", "SnowWoodland", "Black", "Olive", "Sage" } -- "all camos and colours"
M.PatrolCamos = { "OakGreen", "OakBrown", "Flora", "Berezka", "TTsKO", "Partizan" }
M.CivilianColors = { "Red", "Blue", "Green", "Black", "Purple" }
M.BagColors = { "Black", "Green", "Red", "White" }

function M.get(id: string?): Skin?
	return if id then Skins[id] else nil
end

-- Image for a pattern skin, or nil (not uploaded yet / solid colour).
function M.texture(id: string?): string?
	local s = M.get(id)
	if not s or not s.pattern then
		return nil
	end
	local tex = (Config.CamoTextures :: any)[s.id]
	if typeof(tex) ~= "string" or tex == "" then
		return nil
	end
	if tonumber(tex) then
		return "rbxassetid://" .. tex
	end
	return tex
end

-- Picks a random skin from `list` that can spawn on `map`. If nothing in the
-- list fits the map (e.g. a civilian colour), any entry is fine.
function M.roll(list: { string }?, map: string?): string?
	if not list or #list == 0 then
		return nil
	end
	local fits = {}
	for _, id in list do
		local s = Skins[id]
		if s and (not s.maps or not map or table.find(s.maps, map)) then
			table.insert(fits, id)
		end
	end
	if #fits == 0 then
		fits = list
	end
	return fits[math.random(1, #fits)]
end

return M
