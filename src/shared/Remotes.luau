--!strict
-- Creates (server) or finds (client) the RemoteEvents used by the game.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NAMES = {
	"InventoryAction", -- client -> server: { type = "Move" | "Pickup" | "Drop" | "Use" | "Split" , ... }
	"InventorySync", -- server -> client: { kind = "State" | "UseStarted" | "UseEnded" | "Notify", ... }
	"MovementIntent", -- client -> server: sprinting (bool), jumped, stance, lean
	"WeaponAction", -- client -> server: Equip, Fire, Hit, Reload, Melee, Attach, Detach, FireMode, Aim
	"WeaponEvent", -- server -> client: Shot (others' shots), ShotAck, HitConfirm, Damaged, Reload...
}

local folder: Folder
if RunService:IsServer() then
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing then
		folder = existing :: Folder
	else
		folder = Instance.new("Folder")
		folder.Name = "Remotes"
		folder.Parent = ReplicatedStorage
	end
	for _, name in NAMES do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
else
	folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

local Remotes = {}
for _, name in NAMES do
	Remotes[name] = folder:WaitForChild(name) :: RemoteEvent
end

return Remotes :: { [string]: RemoteEvent }
