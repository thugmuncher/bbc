--!strict
-- Unturned-style hotbar along the bottom of the screen.
--   1 = Primary (any weapon), 2 = Secondary (pistols, melee): keys handled by
--   WeaponController.
--   3-9 = anything you carry. With the inventory open, hover an item and
--   press 3-9 to put it on that key (press the same key again to take it
--   off). With the inventory closed, the key uses it: meds and food are used,
--   grenades thrown, a flashlight or night vision switched.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local ItemDefs = require(Shared.ItemDefs)

local Controllers = script.Parent
local InventoryUI = require(Controllers.InventoryUI)
local Theme = require(Controllers.Theme)

local player = Players.LocalPlayer
local Hotbar = {}

local SLOT = 52
local GAP = 4

local gui = Instance.new("ScreenGui")
gui.Name = "Hotbar"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2

local bar = Instance.new("Frame")
bar.Name = "Bar"
bar.BackgroundTransparency = 1
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -14)
bar.Size = UDim2.fromOffset(9 * SLOT + 8 * GAP, SLOT)
bar.Parent = gui

type Cell = { frame: Frame, swatch: Frame, name: TextLabel, count: TextLabel, stroke: UIStroke }
local cells: { Cell } = {}

for i = 1, 9 do
	local f = Instance.new("Frame")
	f.Name = "Slot" .. i
	f.Position = UDim2.fromOffset((i - 1) * (SLOT + GAP), 0)
	f.Size = UDim2.fromOffset(SLOT, SLOT)
	f.BackgroundColor3 = Theme.Colors.Panel
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	f.Parent = bar
	Theme.corner(f, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.PanelEdge
	stroke.Thickness = 1
	stroke.Parent = f

	local swatch = Instance.new("Frame")
	swatch.AnchorPoint = Vector2.new(0.5, 0.5)
	swatch.Position = UDim2.fromScale(0.5, 0.5)
	swatch.Size = UDim2.fromOffset(SLOT - 18, SLOT - 26)
	swatch.BorderSizePixel = 0
	swatch.Visible = false
	swatch.Parent = f
	Theme.corner(swatch, 3)

	local key = Theme.label(tostring(i), 12, Theme.Fonts.Mono)
	key.Position = UDim2.fromOffset(4, 1)
	key.Size = UDim2.fromOffset(12, 14)
	key.TextColor3 = Theme.Colors.Muted
	key.Parent = f

	local name = Theme.label("", 10, Theme.Fonts.Body)
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.new(0.5, 0, 1, -2)
	name.Size = UDim2.new(1, -4, 0, 12)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Parent = f

	local count = Theme.label("", 11, Theme.Fonts.Mono)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -4, 0, 1)
	count.Size = UDim2.fromOffset(30, 14)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Parent = f

	cells[i] = { frame = f, swatch = swatch, name = name, count = count, stroke = stroke }
end

local function shortName(id: string): string
	local def = ItemDefs.get(id)
	return if def then def.name else id
end

local function show(i: number, id: string?, color: Color3?, count: number?, empty: string)
	local c = cells[i]
	if id then
		c.swatch.Visible = true
		c.swatch.BackgroundColor3 = color or Theme.Colors.Faint
		c.swatch.BackgroundTransparency = if count == 0 then 0.75 else 0
		c.name.Text = shortName(id)
		c.name.TextColor3 = if count == 0 then Theme.Colors.Faint else Theme.Colors.Text
		c.count.Text = if count and count ~= 1 then tostring(count) else ""
	else
		c.swatch.Visible = false
		c.name.Text = empty
		c.name.TextColor3 = Theme.Colors.Faint
		c.count.Text = ""
	end
end

local function redraw()
	local st = InventoryUI.getState()
	for i, slot in { "Primary", "Secondary" } do
		local it = st.equipment[slot]
		show(i, it and it.id, it and ItemDefs.colorOf(it), nil, "")
	end
	local hotbar = st.hotbar or {}
	for i = 3, 9 do
		local b = hotbar[tostring(i)]
		local def = b and ItemDefs.get(b.id)
		show(i, b and b.id, def and def.color, b and b.count, "")
	end
end

local function highlight()
	local held = player.Character and player.Character:GetAttribute("Weapon")
	for i, c in cells do
		local on = (i == 1 and held == "Primary") or (i == 2 and held == "Secondary")
		c.stroke.Color = if on then Theme.Colors.Accent else Theme.Colors.PanelEdge
		c.stroke.Thickness = if on then 2 else 1
	end
end

local function useKey(i: number)
	local st = InventoryUI.getState()
	local hover = InventoryUI.getHovered()
	if hover then
		-- bind (or unbind if it's already on this key)
		if hover.source == "Ground" then
			return
		end
		local cur = st.hotbar and st.hotbar[tostring(i)]
		local same = cur ~= nil and cur.uid == hover.item.uid
		Remotes.InventoryAction:FireServer({ type = "Bind", slot = i, uid = if same then nil else hover.item.uid })
		return
	end
	if InventoryUI.isOpen() then
		return
	end
	local b = st.hotbar and st.hotbar[tostring(i)]
	if not b or not b.uid or b.count <= 0 then
		return
	end
	local def = ItemDefs.get(b.id)
	if b.id == "FragGrenade" then
		local cam = workspace.CurrentCamera
		if cam then
			Remotes.InventoryAction:FireServer({ type = "Throw", dir = cam.CFrame.LookVector })
		end
	elseif b.id == "Flashlight" then
		Remotes.InventoryAction:FireServer({ type = "ToggleLight" })
	elseif b.id == "NightVision" then
		Remotes.InventoryAction:FireServer({ type = "ToggleNVG" })
	elseif def and def.use then
		Remotes.InventoryAction:FireServer({ type = "Use", uid = b.uid })
	end
end

function Hotbar.start()
	gui.Parent = player:WaitForChild("PlayerGui")
	InventoryUI.onState(redraw)
	redraw()
	local keys = {
		Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six,
		Enum.KeyCode.Seven, Enum.KeyCode.Eight, Enum.KeyCode.Nine,
	}
	ContextActionService:BindAction("HotbarKeys", function(_, state, input)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local i = table.find(keys, input.KeyCode)
		if i then
			useKey(i + 2)
		end
		return Enum.ContextActionResult.Sink
	end, false, table.unpack(keys))
	local function watch(character: Model)
		character:GetAttributeChangedSignal("Weapon"):Connect(highlight)
		highlight()
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
	-- hidden when dead (the death screen takes over)
	game:GetService("RunService").Heartbeat:Connect(function()
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		gui.Enabled = h ~= nil and h.Health > 0
	end)
end

return Hotbar
