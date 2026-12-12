--!strict
-- Unturned-style grid inventory.
--   Tab / I         open & close
--   Drag            move items between grids, gear slots and the Nearby panel
--   R (dragging)    rotate
--   Right-click     use / wear / take off / pick up
--   Shift+Right     split a stack
--   Drag outside    drop on the ground
-- The UI never changes the inventory itself; it asks the server and redraws
-- from the State the server sends back.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ItemDefs = require(Shared.ItemDefs)
local InventoryGrid = require(Shared.InventoryGrid)
local Remotes = require(Shared.Remotes)
local WeaponDefs = require(Shared.WeaponDefs)
local Theme = require(script.Parent.Theme)

type Item = InventoryGrid.Item

local player = Players.LocalPlayer
local CELL = Config.Inventory.CellSize
local NEARBY_W = 6

local InventoryUI = {}

local function sizeOf(id: string): { w: number, h: number }
	local def = ItemDefs.get(id)
	return def and def.size or { w = 1, h = 1 }
end

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

export type HotbarEntry = { id: string, uid: string?, count: number }
local state: { equipment: { [string]: Item }, pockets: { Item }, hotbar: { [string]: HotbarEntry }? } = { equipment = {}, pockets = {}, hotbar = {} }
local hovered: { item: Item, source: string }? = nil
local nearbyItems: { Item } = {}
local nearbySignature = ""

-- Grids currently on screen, for drop hit-testing.
type GridView = { id: string, frame: Frame, gw: number, gh: number, items: { Item } }
local grids: { GridView } = {}
local slotFrames: { [string]: Frame } = {}

local open = false

type Drag = {
	item: Item,
	source: string, -- container id, "Equip:<Slot>" or "Ground"
	rot: boolean,
	grabX: number, -- grabbed cell inside the item (0-based, unrotated space ignored: we re-center on rotate)
	grabY: number,
	ghost: Frame,
	touch: InputObject?,
}
local drag: Drag? = nil

---------------------------------------------------------------------------
-- Build static UI
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "Inventory"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 10
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")


-- Modal button frees the mouse in first person while the inventory is open.
local modal = Instance.new("TextButton")
modal.Name = "Backdrop"
modal.Modal = true
modal.AutoButtonColor = false
modal.Text = ""
modal.BackgroundColor3 = Color3.new(0, 0, 0)
modal.BackgroundTransparency = 0.35
modal.Size = UDim2.fromScale(1, 1)
modal.Parent = gui

local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Size = UDim2.fromOffset(1240, 760)
root.Parent = gui

-- Scales the panels to the screen; stays centered because of the AnchorPoint.
local scale = Instance.new("UIScale")
scale.Parent = root

-- Unscaled overlay for things that follow the pointer (drag ghost, tooltip).
local overlay = Instance.new("ScreenGui")
overlay.Name = "InventoryOverlay"
overlay.IgnoreGuiInset = true
overlay.ResetOnSpawn = false
overlay.DisplayOrder = 11
overlay.Enabled = false
overlay.Parent = gui.Parent

local function panel(name: string, title: string, x: number, w: number): (Frame, ScrollingFrame)
	local f = Theme.panel(name)
	f.Position = UDim2.fromOffset(x, 0)
	f.Size = UDim2.fromOffset(w, 760)
	f.Parent = root
	local header = Theme.label(title, 18, Theme.Fonts.Header)
	header.Position = UDim2.fromOffset(14, 8)
	header.Size = UDim2.new(1, -28, 0, 26)
	header.TextColor3 = Theme.Colors.Accent
	header.Parent = f
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Content"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(12, 42)
	scroll.Size = UDim2.new(1, -18, 1, -54)
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = Theme.Colors.Accent
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = f
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	return f, scroll
end

local _gearPanel, gearScroll = panel("Gear", "GEAR", 0, 250)
local _invPanel, invScroll = panel("Inventory", "INVENTORY", 262, 600)
local nearbyPanel, nearbyScroll = panel("Nearby", "NEARBY", 874, 366)

local dragLayer = Instance.new("Frame")
dragLayer.Name = "DragLayer"
dragLayer.BackgroundTransparency = 1
dragLayer.Size = UDim2.fromScale(1, 1)
dragLayer.ZIndex = 50
dragLayer.Parent = overlay

local tooltip = Theme.panel("Tooltip")
tooltip.Size = UDim2.fromOffset(260, 0)
tooltip.AutomaticSize = Enum.AutomaticSize.Y
tooltip.Visible = false
tooltip.ZIndex = 60
tooltip.Parent = overlay
local tipPad = Instance.new("UIPadding")
tipPad.PaddingLeft = UDim.new(0, 10)
tipPad.PaddingRight = UDim.new(0, 10)
tipPad.PaddingTop = UDim.new(0, 8)
tipPad.PaddingBottom = UDim.new(0, 8)
tipPad.Parent = tooltip
local tipText = Theme.label("", 14, Theme.Fonts.Body)
tipText.RichText = true
tipText.TextWrapped = true
tipText.AutomaticSize = Enum.AutomaticSize.Y
tipText.Size = UDim2.new(1, 0, 0, 0)
tipText.ZIndex = 61
tipText.Parent = tooltip

local hint = Theme.label("Drag to move  ·  R rotate  ·  Right-click use / wear / load  ·  Shift+Right-click split  ·  Drag ammo onto a mag to load  ·  Drag outside to drop", 14, Theme.Fonts.Body)
hint.TextColor3 = Theme.Colors.Muted
hint.TextXAlignment = Enum.TextXAlignment.Center
hint.AnchorPoint = Vector2.new(0.5, 0)
hint.Position = UDim2.new(0.5, 0, 1, 8)
hint.Size = UDim2.fromOffset(1000, 20)
hint.Parent = root

---------------------------------------------------------------------------
-- Item visuals
---------------------------------------------------------------------------

local function describe(item: Item): string
	local def = ItemDefs.get(item.id)
	if not def then
		return item.id
	end
	local lines = { string.format('<font size="17"><b>%s</b></font>', ItemDefs.displayName(item)) }
	table.insert(lines, string.format('<font color="#9a9a8e">%s · %dx%d</font>', def.category, def.size.w, def.size.h))
	table.insert(lines, def.desc)
	if def.grid then
		table.insert(lines, string.format("Storage: %dx%d", def.grid.w, def.grid.h))
	end
	if def.warmth and def.warmth > 0 then
		table.insert(lines, "Warmth: " .. def.warmth)
	end
	if def.waterproof then
		table.insert(lines, string.format("Waterproof: %d%%", def.waterproof * 100))
	end
	if def.stack > 1 then
		table.insert(lines, string.format("Stack: %d / %d", item.amount, def.stack))
	end
	local mag = WeaponDefs.Mags[item.id]
	if mag then
		table.insert(lines, string.format("Loaded: %d / %d", item.rounds or 0, mag.capacity))
		table.insert(lines, '<font color="#9a9a8e">Drag ammo onto it to load · right-click to unload</font>')
	end
	if def.category == "Ammo" then
		table.insert(lines, '<font color="#9a9a8e">Right-click to load into your magazines</font>')
	end
	local armor = WeaponDefs.Armor[item.id]
	if armor then
		table.insert(lines, string.format("Protects %s: bullets -%d%%, melee/bites -%d%%",
			armor.area:lower(), armor.reduction * 100, armor.melee * 100))
		table.insert(lines, string.format("Armor condition: %d%%", item.durability or 100))
	end
	if def.stealth then
		table.insert(lines, string.format("Stealth: zombies spot you %d%% later", def.stealth * 100))
	end
	if def.mounts then
		local nvg = item.attachments and item.attachments.NVG
		if nvg then
			table.insert(lines, "Mounted: " .. ItemDefs.displayName(nvg))
			table.insert(lines, '<font color="#9a9a8e">Ctrl + right-click to take it off</font>')
		else
			table.insert(lines, '<font color="#9a9a8e">Drag night vision onto it to mount</font>')
		end
	end
	local gun = WeaponDefs.Guns[item.id]
	if gun then
		local a: { [string]: Item } = item.attachments or {}
		if a.Mag then
			table.insert(lines, string.format("Magazine: %d / %d", a.Mag.rounds or 0, WeaponDefs.Mags[a.Mag.id].capacity))
		elseif gun.internal then
			table.insert(lines, string.format("Loaded: %d / %d", item.rounds or 0, gun.internal))
		else
			table.insert(lines, "No magazine")
		end
		for _, slot in WeaponDefs.AttachSlots do
			local att = a[slot]
			if att then
				local ad = ItemDefs.get(att.id)
				table.insert(lines, slot .. ": " .. (ad and ad.name or att.id))
			end
		end
	end
	return table.concat(lines, "\n")
end

local function itemFrame(item: Item, w: number, h: number, cellPx: number?): Frame
	local cell = cellPx or CELL
	local color = ItemDefs.colorOf(item)
	local f = Instance.new("Frame")
	f.Name = item.uid
	f.Size = UDim2.fromOffset(w * cell - 4, h * cell - 4)
	f.BackgroundColor3 = color:Lerp(Theme.Colors.Panel, 0.55)
	f.BorderSizePixel = 0
	Theme.corner(f, 3)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 1
	stroke.Transparency = 0.2
	stroke.Parent = f

	local name = Theme.label(ItemDefs.displayName(item), 12, Theme.Fonts.Body)
	name.Position = UDim2.fromOffset(4, 2)
	name.Size = UDim2.new(1, -8, 1, -4)
	name.TextWrapped = true
	name.TextYAlignment = Enum.TextYAlignment.Top
	name.TextScaled = false
	name.Parent = f

	local roundsText: string? = nil
	if WeaponDefs.Mags[item.id] then
		roundsText = tostring(item.rounds or 0)
	elseif WeaponDefs.Guns[item.id] then
		local m = item.attachments and item.attachments.Mag
		roundsText = if m then tostring(m.rounds or 0) elseif WeaponDefs.Guns[item.id].internal then tostring(item.rounds or 0) else "-"
	end
	if roundsText then
		local r = Theme.label(roundsText, 12, Theme.Fonts.Mono)
		r.TextXAlignment = Enum.TextXAlignment.Right
		r.TextYAlignment = Enum.TextYAlignment.Bottom
		r.Size = UDim2.new(1, -4, 1, -2)
		r.TextColor3 = Theme.Colors.Accent
		r.Parent = f
	end
	if item.amount > 1 then
		local amt = Theme.label("x" .. item.amount, 13, Theme.Fonts.Mono)
		amt.TextXAlignment = Enum.TextXAlignment.Right
		amt.TextYAlignment = Enum.TextYAlignment.Bottom
		amt.Position = UDim2.fromOffset(0, 0)
		amt.Size = UDim2.new(1, -4, 1, -2)
		amt.TextColor3 = Theme.Colors.Accent
		amt.Parent = f
	end
	if item.contents and #item.contents > 0 then
		local badge = Theme.label("■ " .. #item.contents, 11, Theme.Fonts.Mono)
		badge.TextXAlignment = Enum.TextXAlignment.Left
		badge.TextYAlignment = Enum.TextYAlignment.Bottom
		badge.Size = UDim2.new(1, -4, 1, -2)
		badge.Position = UDim2.fromOffset(4, 0)
		badge.TextColor3 = Theme.Colors.Muted
		badge.Parent = f
	end
	return f
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

local function send(req: { [string]: any })
	Remotes.InventoryAction:FireServer(req)
end

local function containerList(): { { id: string, items: { Item }, gw: number, gh: number } }
	local list = {
		{ id = "Pockets", items = state.pockets, gw = Config.Inventory.PocketsSize.w, gh = Config.Inventory.PocketsSize.h },
	}
	for _, slot in ItemDefs.GridSlots do
		local worn = state.equipment[slot]
		local def = worn and ItemDefs.get(worn.id)
		if worn and def and def.grid then
			table.insert(list, { id = slot, items = worn.contents or {}, gw = def.grid.w, gh = def.grid.h })
		end
	end
	return list
end

-- Right-click behaviour.
local function quickAction(item: Item, source: string)
	local def = ItemDefs.get(item.id)
	if not def then
		return
	end
	if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and item.amount > 1 and source ~= "Ground" then
		send({ type = "Split", uid = item.uid })
		return
	end
	if source == "Ground" then
		send({ type = "Pickup", uid = item.uid })
	elseif def.mounts and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
		send({ type = "Unmount", uid = item.uid })
	elseif def.category == "Ammo" then
		send({ type = "QuickLoad", uid = item.uid })
	elseif def.category == "Magazine" then
		send({ type = "Unload", uid = item.uid })
	elseif def.use then
		send({ type = "Use", uid = item.uid })
	elseif def.slot and source:sub(1, 6) ~= "Equip:" then
		send({ type = "Move", uid = item.uid, to = "Equip:" .. (ItemDefs.slotFor(item.id, state.equipment) or def.slot) })
	elseif source:sub(1, 6) == "Equip:" then
		-- Take off: first free spot in another container.
		for _, c in containerList() do
			if "Equip:" .. c.id ~= source then
				local x, y, rot = InventoryGrid.findSpace(c.items, c.gw, c.gh, def.size, sizeOf)
				if x then
					send({ type = "Move", uid = item.uid, to = c.id, x = x, y = y, rot = rot })
					return
				end
			end
		end
		send({ type = "Drop", uid = item.uid })
	end
end

---------------------------------------------------------------------------
-- Dragging
---------------------------------------------------------------------------

local function pointerPos(): Vector2
	if drag and drag.touch then
		local inset = GuiService:GetGuiInset()
		return Vector2.new(drag.touch.Position.X, drag.touch.Position.Y) + inset
	end
	return UserInputService:GetMouseLocation()
end

local function within(f: GuiObject, p: Vector2): boolean
	local a, s = f.AbsolutePosition, f.AbsoluteSize
	return p.X >= a.X and p.Y >= a.Y and p.X <= a.X + s.X and p.Y <= a.Y + s.Y
end

local preview = Instance.new("Frame")
preview.Name = "Preview"
preview.BorderSizePixel = 0
preview.BackgroundTransparency = 0.6
preview.Visible = false
preview.ZIndex = 40

type Target = { kind: string, id: string, x: number?, y: number?, valid: boolean }

local function currentTarget(): Target?
	local d = drag
	if not d then
		return nil
	end
	local p = pointerPos()
	local uiScale = scale.Scale
	local def = ItemDefs.get(d.item.id)
	if not def then
		return nil
	end
	local w, h = InventoryGrid.dims(def.size, d.rot)

	for slot, frame in slotFrames do
		if within(frame, p) then
			local ok = ItemDefs.fitsSlot(d.item.id, slot) and state.equipment[slot] == nil
			return { kind = "slot", id = "Equip:" .. slot, valid = ok }
		end
	end
	for _, g in grids do
		if within(g.frame, p) then
			local local_ = (p - g.frame.AbsolutePosition) / (CELL * uiScale)
			local x = math.floor(local_.X) - d.grabX
			local y = math.floor(local_.Y) - d.grabY
			local under = InventoryGrid.itemAt(g.items, math.floor(local_.X), math.floor(local_.Y), sizeOf)
			local merge = under ~= nil and under.uid ~= d.item.uid and under.id == d.item.id and def.stack > 1
			local fits = InventoryGrid.fits(g.items, g.gw, g.gh, w, h, x, y, sizeOf, d.item.uid)
			if merge and under then
				return { kind = "grid", id = g.id, x = math.floor(local_.X), y = math.floor(local_.Y), valid = true }
			end
			-- can't place a worn container inside itself
			if d.source == "Equip:" .. g.id then
				fits = false
			end
			if d.item.contents and #d.item.contents > 0 then
				fits = false
			end
			return { kind = "grid", id = g.id, x = x, y = y, valid = fits }
		end
	end
	if within(nearbyPanel, p) then
		return { kind = "ground", id = "Ground", valid = d.source ~= "Ground" }
	end
	return { kind = "outside", id = "Ground", valid = d.source ~= "Ground" }
end

local function updatePreview()
	local d = drag
	if not d then
		preview.Visible = false
		return
	end
	local t = currentTarget()
	local def = ItemDefs.get(d.item.id)
	if not t or not def or t.kind == "outside" then
		preview.Visible = false
		return
	end
	preview.BackgroundColor3 = t.valid and Theme.Colors.Good or Theme.Colors.Bad
	if t.kind == "grid" then
		for _, g in grids do
			if g.id == t.id then
				local w, h = InventoryGrid.dims(def.size, d.rot)
				preview.Parent = g.frame
				preview.Position = UDim2.fromOffset((t.x :: number) * CELL, (t.y :: number) * CELL)
				preview.Size = UDim2.fromOffset(w * CELL, h * CELL)
				preview.Visible = true
				return
			end
		end
	elseif t.kind == "slot" then
		local frame = slotFrames[t.id:sub(7)]
		preview.Parent = frame
		preview.Position = UDim2.new()
		preview.Size = UDim2.fromScale(1, 1)
		preview.Visible = true
	elseif t.kind == "ground" then
		preview.Parent = nearbyScroll
		preview.Visible = false
	end
end

local function rebuildGhost()
	local d = drag
	if not d then
		return
	end
	local def = ItemDefs.get(d.item.id)
	local w, h = InventoryGrid.dims(def and def.size or { w = 1, h = 1 }, d.rot)
	d.ghost:Destroy()
	local ghost = itemFrame(d.item, w, h, CELL * scale.Scale)
	ghost.BackgroundTransparency = 0.2
	ghost.ZIndex = 55
	for _, c in ghost:GetDescendants() do
		if c:IsA("GuiObject") then
			c.ZIndex = 56
		end
	end
	ghost.Parent = dragLayer
	d.ghost = ghost
	d.grabX = math.min(d.grabX, w - 1)
	d.grabY = math.min(d.grabY, h - 1)
end

local function moveGhost()
	local d = drag
	if not d then
		return
	end
	local p = pointerPos()
	local cell = CELL * scale.Scale
	local topLeft = p - Vector2.new((d.grabX + 0.5) * cell, (d.grabY + 0.5) * cell)
	d.ghost.Position = UDim2.fromOffset(topLeft.X, topLeft.Y)
end

local function beginDrag(item: Item, source: string, frame: GuiObject, input: InputObject)
	if drag then
		return
	end
	local p = if input.UserInputType == Enum.UserInputType.Touch
		then Vector2.new(input.Position.X, input.Position.Y) + GuiService:GetGuiInset()
		else UserInputService:GetMouseLocation()
	local rel = (p - frame.AbsolutePosition) / (CELL * scale.Scale)
	local def = ItemDefs.get(item.id)
	local w, h = InventoryGrid.dims(def and def.size or { w = 1, h = 1 }, item.rot)
	if source:sub(1, 6) == "Equip:" then
		w, h = InventoryGrid.dims(def and def.size or { w = 1, h = 1 }, false)
		rel = Vector2.zero
	end
	local isEquip = source:sub(1, 6) == "Equip:"
	drag = {
		item = item,
		source = source,
		rot = if isEquip then false else item.rot,
		grabX = math.clamp(math.floor(rel.X), 0, w - 1),
		grabY = math.clamp(math.floor(rel.Y), 0, h - 1),
		ghost = Instance.new("Frame"),
		touch = if input.UserInputType == Enum.UserInputType.Touch then input else nil,
	}
	frame.BackgroundTransparency = 0.8
	rebuildGhost()
	moveGhost()
	tooltip.Visible = false
end

local function endDrag()
	local d = drag
	if not d then
		return
	end
	local t = currentTarget()
	drag = nil
	d.ghost:Destroy()
	preview.Visible = false
	if t and t.valid then
		if d.source == "Ground" then
			if t.kind == "grid" or t.kind == "slot" then
				send({ type = "Pickup", uid = d.item.uid, to = t.id, x = t.x, y = t.y, rot = d.rot })
			end
		elseif t.kind == "ground" or t.kind == "outside" then
			send({ type = "Drop", uid = d.item.uid })
		else
			send({ type = "Move", uid = d.item.uid, to = t.id, x = t.x, y = t.y, rot = d.rot })
		end
	end
	InventoryUI.redraw()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function hookItem(f: GuiObject, item: Item, source: string)
	f.Active = true
	f.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			beginDrag(item, source, f, input)
		elseif t == Enum.UserInputType.MouseButton2 then
			quickAction(item, source)
		end
	end)
	f.MouseEnter:Connect(function()
		hovered = { item = item, source = source }
		if not drag then
			tipText.Text = describe(item)
			tooltip.Visible = true
		end
	end)
	f.MouseLeave:Connect(function()
		if hovered and hovered.item == item then
			hovered = nil
		end
		tooltip.Visible = false
	end)
end

local function drawGrid(parent: Instance, id: string, title: string, items: { Item }, gw: number, gh: number, order: number, source: string)
	local section = Instance.new("Frame")
	section.Name = id
	section.BackgroundTransparency = 1
	section.LayoutOrder = order
	section.Size = UDim2.fromOffset(gw * CELL, gh * CELL + 24)
	section.Parent = parent

	local label = Theme.label(string.format("%s  <font color=\"#7c7c70\">%dx%d</font>", title, gw, gh), 15, Theme.Fonts.Header)
	label.RichText = true
	label.Size = UDim2.new(1, 0, 0, 20)
	label.Parent = section

	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.Position = UDim2.fromOffset(0, 24)
	grid.Size = UDim2.fromOffset(gw * CELL, gh * CELL)
	grid.BackgroundColor3 = Theme.Colors.Cell
	grid.BorderSizePixel = 0
	grid.ClipsDescendants = false
	grid.Parent = section
	-- cell lines
	for cx = 0, gw - 1 do
		for cy = 0, gh - 1 do
			local cell = Instance.new("Frame")
			cell.BackgroundTransparency = 1
			cell.Position = UDim2.fromOffset(cx * CELL, cy * CELL)
			cell.Size = UDim2.fromOffset(CELL, CELL)
			local st = Instance.new("UIStroke")
			st.Color = Theme.Colors.CellLine
			st.Thickness = 1
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = cell
			cell.Parent = grid
		end
	end
	for _, item in items do
		local w, h = InventoryGrid.dims(sizeOf(item.id), item.rot)
		local f = itemFrame(item, w, h)
		f.Position = UDim2.fromOffset(item.x * CELL + 2, item.y * CELL + 2)
		f.ZIndex = 5
		for _, c in f:GetDescendants() do
			if c:IsA("GuiObject") then
				c.ZIndex = 6
			end
		end
		if drag and drag.item.uid == item.uid then
			f.BackgroundTransparency = 0.8
		end
		f.Parent = grid
		hookItem(f, item, source)
	end
	table.insert(grids, { id = id, frame = grid, gw = gw, gh = gh, items = items })
	return grid
end

local function drawGear()
	for _, c in gearScroll:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
	table.clear(slotFrames)
	for i, slot in ItemDefs.Slots do
		local row = Instance.new("Frame")
		row.Name = slot
		row.LayoutOrder = i
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -6, 0, 70)
		row.Parent = gearScroll

		local label = Theme.label(slot:upper(), 13, Theme.Fonts.Header)
		label.TextColor3 = Theme.Colors.Muted
		label.Size = UDim2.new(1, 0, 0, 16)
		label.Parent = row

		local box = Instance.new("Frame")
		box.Name = "Box"
		box.Position = UDim2.fromOffset(0, 18)
		box.Size = UDim2.new(1, 0, 0, 50)
		box.BackgroundColor3 = Theme.Colors.Cell
		box.BorderSizePixel = 0
		Theme.corner(box, 3)
		local st = Instance.new("UIStroke")
		st.Color = Theme.Colors.CellLine
		st.Parent = box
		box.Parent = row
		slotFrames[slot] = box

		local worn = state.equipment[slot]
		if worn then
			local def = ItemDefs.get(worn.id)
			local f = itemFrame(worn, 1, 1)
			f.Size = UDim2.new(1, -4, 1, -4)
			f.Position = UDim2.fromOffset(2, 2)
			f.Parent = box
			if def and def.grid then
				local sub = Theme.label(string.format("%dx%d", def.grid.w, def.grid.h), 12, Theme.Fonts.Mono)
				sub.TextColor3 = Theme.Colors.Muted
				sub.TextXAlignment = Enum.TextXAlignment.Right
				sub.TextYAlignment = Enum.TextYAlignment.Bottom
				sub.Size = UDim2.new(1, -4, 1, -2)
				sub.Parent = f
			end
			hookItem(f, worn, "Equip:" .. slot)
		else
			local empty = Theme.label(slot == "Primary" and "Any weapon" or slot == "Secondary" and "Pistol / melee" or "Empty", 12, Theme.Fonts.Body)
			empty.TextColor3 = Theme.Colors.Faint
			empty.TextXAlignment = Enum.TextXAlignment.Center
			empty.Size = UDim2.fromScale(1, 1)
			empty.Parent = box
		end
	end
end

local function clearScroll(scroll: ScrollingFrame)
	for _, c in scroll:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

function InventoryUI.redraw()
	-- The item frames are rebuilt, so a tooltip for the old ones would stick.
	hovered = nil
	tooltip.Visible = false
	table.clear(grids)
	drawGear()
	clearScroll(invScroll)
	for i, c in containerList() do
		local worn = state.equipment[c.id]
		local title = c.id:upper()
		if worn then
			title = ItemDefs.displayName(worn):upper()
		end
		drawGrid(invScroll, c.id, title, c.items, c.gw, c.gh, i, c.id)
	end
	clearScroll(nearbyScroll)
	local nh = 1
	for _, it in nearbyItems do
		local _, h = InventoryGrid.dims(sizeOf(it.id), it.rot)
		nh = math.max(nh, it.y + h)
	end
	nh = math.max(nh, 10)
	local nearbyGrid = drawGrid(nearbyScroll, "Nearby", "ON THE GROUND", nearbyItems, NEARBY_W, nh, 1, "Ground")
	-- The nearby grid isn't a real container: remove it from drop targets
	-- (dropping there is handled by the panel hit-test instead).
	for i, g in grids do
		if g.frame == nearbyGrid then
			table.remove(grids, i)
			break
		end
	end
end

---------------------------------------------------------------------------
-- Nearby scan
---------------------------------------------------------------------------

local function scanNearby()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local found: { { uid: string, id: string, amount: number, dist: number } } = {}
	if hrp then
		for _, part in CollectionService:GetTagged("GroundItem") do
			if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
				local dist = (part.Position - hrp.Position).Magnitude
				if dist <= Config.Inventory.PickupRadius then
					local uid = part:GetAttribute("Uid") :: string?
					local id = part:GetAttribute("ItemId") :: string?
					if uid and id then
						table.insert(found, { uid = uid, id = id, amount = (part:GetAttribute("Amount") :: number?) or 1, dist = dist })
					end
				end
			end
		end
	end
	table.sort(found, function(a, b)
		return a.uid < b.uid
	end)
	local sig = {}
	for _, f in found do
		table.insert(sig, f.uid .. ":" .. f.amount)
	end
	local signature = table.concat(sig, ",")
	if signature == nearbySignature then
		return
	end
	nearbySignature = signature
	-- Pack into a NEARBY_W wide grid, biggest first.
	table.sort(found, function(a, b)
		local sa, sb = sizeOf(a.id), sizeOf(b.id)
		return sa.w * sa.h > sb.w * sb.h
	end)
	local packed: { Item } = {}
	for _, f in found do
		local x, y, rot = InventoryGrid.findSpace(packed, NEARBY_W, 200, sizeOf(f.id), sizeOf)
		if x then
			table.insert(packed, { uid = f.uid, id = f.id, amount = f.amount, x = x, y = y :: number, rot = rot == true })
		end
	end
	nearbyItems = packed
	if open and not drag then
		InventoryUI.redraw()
	end
end

---------------------------------------------------------------------------
-- Open / close & input
---------------------------------------------------------------------------

local stateListeners: { () -> () } = {}

-- Latest inventory snapshot from the server (read-only).
function InventoryUI.getState(): { equipment: { [string]: Item }, pockets: { Item }, hotbar: { [string]: HotbarEntry }? }
	return state
end

function InventoryUI.onState(fn: () -> ())
	table.insert(stateListeners, fn)
end

-- The item under the mouse in the open inventory (for hotbar binding).
function InventoryUI.getHovered(): { item: Item, source: string }?
	return if open then hovered else nil
end

function InventoryUI.isOpen(): boolean
	return open
end

function InventoryUI.setOpen(value: boolean)
	open = value
	gui.Enabled = value
	overlay.Enabled = value
	tooltip.Visible = false
	if not value and drag then
		drag.ghost:Destroy()
		drag = nil
		preview.Visible = false
	end
	if value then
		nearbySignature = ""
		scanNearby()
		InventoryUI.redraw()
	end
end

function InventoryUI.start()
	Remotes.InventorySync.OnClientEvent:Connect(function(msg)
		if typeof(msg) ~= "table" then
			return
		end
		if msg.kind == "State" then
			state.equipment = msg.equipment or {}
			state.pockets = msg.pockets or {}
			state.hotbar = msg.hotbar or {}
			for _, fn in stateListeners do
				task.spawn(fn)
			end
			if open and not drag then
				InventoryUI.redraw()
			end
		end
	end)

	ContextActionService:BindAction("ToggleInventory", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			InventoryUI.setOpen(not open)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.I, Enum.KeyCode.ButtonSelect)
	-- Roblox's player list takes Tab before any game binding sees it, so Tab is
	-- read straight from UserInputService (ignoring gameProcessed) instead.
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Tab and not UserInputService:GetFocusedTextBox() then
			InventoryUI.setOpen(not open)
		end
	end)
	ContextActionService:SetTitle("ToggleInventory", "Bag")
	ContextActionService:SetPosition("ToggleInventory", UDim2.new(1, -170, 0, 20))

	UserInputService.InputBegan:Connect(function(input)
		if not open then
			return
		end
		if input.KeyCode == Enum.KeyCode.R and drag then
			drag.rot = not drag.rot
			drag.grabX, drag.grabY = drag.grabY, drag.grabX
			rebuildGhost()
			moveGhost()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			InventoryUI.setOpen(false)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local d = drag
		if not d then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or (d.touch and input == d.touch) then
			endDrag()
		end
	end)

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			scale.Scale = math.clamp(cam.ViewportSize.Y / 900, 0.55, 1.25)
		end
		if open then
			moveGhost()
			updatePreview()
			if tooltip.Visible then
				local p = UserInputService:GetMouseLocation()
				tooltip.Position = UDim2.fromOffset(p.X + 16, p.Y + 16)
			end
		end
	end)

	task.spawn(function()
		while true do
			task.wait(0.25)
			if open then
				scanNearby()
			end
		end
	end)

	player.CharacterAdded:Connect(function()
		InventoryUI.setOpen(false)
		send({ type = "Sync" })
	end)
	send({ type = "Sync" })
end

return InventoryUI
