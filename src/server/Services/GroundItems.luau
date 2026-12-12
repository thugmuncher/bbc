--!strict
-- Items lying in the world. The server keeps the real item data; the part in
-- the world only carries display attributes (ItemId, Amount, Uid).
--
-- If ReplicatedStorage.ItemModels has a Model named after the item id (with a
-- PrimaryPart), that model is used. Otherwise a plain placeholder block is made,
-- sized from the item's grid size and colored by its definition.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Skins = require(ReplicatedStorage:WaitForChild("Shared").Skins)
local ItemDefs = require(Shared.ItemDefs)
local InventoryGrid = require(Shared.InventoryGrid)

type Item = InventoryGrid.Item

export type Entry = {
	item: Item,
	root: BasePart,
	model: Instance,
	expiresAt: number?,
}

local GroundItems = {}
GroundItems.Tag = "GroundItem"

-- Set by InventoryService: called when someone presses F on an item.
GroundItems.onPrompt = nil :: ((player: Player, uid: string) -> ())?

local entries: { [string]: Entry } = {}

local folder = Instance.new("Folder")
folder.Name = "GroundItems"
folder.Parent = workspace

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function displayName(item: Item): string
	local name = ItemDefs.displayName(item)
	if item.amount > 1 then
		name ..= " x" .. item.amount
	end
	return name
end

local function makeVisual(item: Item): (Instance, BasePart)
	local models = ReplicatedStorage:FindFirstChild("ItemModels")
	local template = models and models:FindFirstChild(item.id)
	if template and template:IsA("Model") and template.PrimaryPart then
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanTouch = false
			end
		end
		return model, model.PrimaryPart :: BasePart
	end

	local def = ItemDefs.get(item.id)
	local part = Instance.new("Part")
	local w = def and def.size.w or 1
	local h = def and def.size.h or 1
	part.Size = Vector3.new(0.55 * w, 0.3, 0.55 * h)
	part.Color = ItemDefs.colorOf(item)
	part.Material = Enum.Material.SmoothPlastic
	local tex = Skins.texture(item.skin)
	if tex then
		local t = Instance.new("Texture")
		t.Texture = tex
		t.Face = Enum.NormalId.Top
		t.StudsPerTileU, t.StudsPerTileV = 2, 2
		t.Parent = part
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	return part, part
end

-- Puts an item into the world near `position`, snapped onto the ground.
function GroundItems.spawn(item: Item, position: Vector3, lifetime: number?): Entry
	local model, root = makeVisual(item)

	rayParams.FilterDescendantsInstances = { folder }
	local hit = workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -25, 0), rayParams)
	local groundY = hit and hit.Position.Y or position.Y
	local yaw = CFrame.Angles(0, math.rad(math.random(0, 359)), 0)
	local cf = CFrame.new(position.X, groundY + root.Size.Y / 2, position.Z) * yaw
	if model:IsA("Model") then
		model:PivotTo(cf)
	else
		root.CFrame = cf
	end

	root:SetAttribute("Uid", item.uid)
	root:SetAttribute("ItemId", item.id)
	root:SetAttribute("Amount", item.amount)
	root:SetAttribute("HasContents", item.contents ~= nil and #item.contents > 0)
	CollectionService:AddTag(root, GroundItems.Tag)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Pick up"
	prompt.ObjectText = displayName(item)
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by our own HUD
	prompt.Parent = root
	prompt.Triggered:Connect(function(player)
		if GroundItems.onPrompt then
			GroundItems.onPrompt(player, item.uid)
		end
	end)

	model.Name = item.id
	model.Parent = folder

	local entry: Entry = {
		item = item,
		root = root,
		model = model,
		expiresAt = lifetime and (os.clock() + lifetime) or nil,
	}
	entries[item.uid] = entry
	return entry
end

function GroundItems.get(uid: string): Entry?
	return entries[uid]
end

-- Removes the item from the world and returns its data.
function GroundItems.take(uid: string): Item?
	local entry = entries[uid]
	if not entry then
		return nil
	end
	entries[uid] = nil
	entry.model:Destroy()
	return entry.item
end

-- Refreshes the label after an amount changed (partial pickup of a stack).
function GroundItems.refresh(uid: string)
	local entry = entries[uid]
	if not entry then
		return
	end
	entry.root:SetAttribute("Amount", entry.item.amount)
	local prompt = entry.root:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.ObjectText = displayName(entry.item)
	end
end

-- Is the player close enough to touch this ground item?
function GroundItems.inReach(player: Player, uid: string): boolean
	local entry = entries[uid]
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not entry or not hrp then
		return false
	end
	-- small allowance over the client radius for latency
	return (entry.root.Position - hrp.Position).Magnitude <= Config.Inventory.PickupRadius + 3
end

-- Despawn dropped items that have been lying around too long.
task.spawn(function()
	while true do
		task.wait(15)
		local now = os.clock()
		for uid, entry in entries do
			if entry.expiresAt and now >= entry.expiresAt then
				GroundItems.take(uid)
			end
		end
	end
end)

return GroundItems
