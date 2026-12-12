--!strict
-- Armor from worn gear. Every worn piece that covers the hit area cuts the
-- damage (pieces stack multiplicatively, so a kevlar coat under a vest helps a
-- bit). Worn-out armor protects less and each hit wears it down.
--
-- kind: "Gun" uses the bullet reduction, "Melee" / "Zombie" the melee one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WeaponDefs = require(ReplicatedStorage:WaitForChild("Shared").WeaponDefs)
local PlayerData = require(script.Parent.PlayerData)

local Armor = {}

-- Returns damage after armor. Changes durability on the worn items; the
-- caller should resend the inventory if it cares about showing it.
function Armor.apply(target: Player?, area: string, damage: number, kind: string): number
	if not target or damage <= 0 then
		return damage
	end
	local data = PlayerData.get(target)
	if not data then
		return damage
	end
	local result = damage
	for _, worn in data.equipment do
		local armor = WeaponDefs.Armor[worn.id]
		if armor and armor.area == area then
			local dur = worn.durability or 100
			if dur > 0 then
				local share = if kind == "Gun" then armor.reduction else armor.melee
				local cut = share * (0.4 + 0.6 * dur / 100)
				result *= 1 - cut
				local wear = if kind == "Gun" then 0.6 else 0.25
				worn.durability = math.max(0, dur - damage * wear)
			end
		end
	end
	return result
end

return Armor
