--!strict
-- Hold T with a gun out: the gun comes up close and turns to show its side.
-- Each attachment slot (optic, grip, muzzle, magazine) gets a tag pinned to
-- its spot on the gun. Click a tag to see the parts you're carrying that fit,
-- click one to put it on (or Remove). Let go of T to put the gun back.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ItemDefs = require(Shared.ItemDefs)
local WeaponDefs = require(Shared.WeaponDefs)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local InventoryUI = require(script.Parent.InventoryUI)
local WeaponController = require(script.Parent.WeaponController)

local player = Players.LocalPlayer
local AttachmentUI = {}

local SLOT_ORDER = { "Optic", "Grip", "Muzzle", "Tactical", "Mag" }
local SLOT_NAMES = { Optic = "OPTIC", Grip = "GRIP", Muzzle = "MUZZLE", Tactical = "TACTICAL", Mag = "MAGAZINE" }

local gui = Instance.new("ScreenGui")
gui.Name = "Attachments"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 12
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

-- frees the mouse in first person
local modal = Instance.new("TextButton")
modal.Modal = true
modal.Text = ""
modal.BackgroundTransparency = 1
modal.Size = UDim2.fromScale(1, 1)
modal.Parent = gui

local title = Theme.label("ATTACHMENTS", 22, Theme.Fonts.Header)
title.TextColor3 = Theme.Colors.Accent
title.TextXAlignment = Enum.TextXAlignment.Center
title.AnchorPoint = Vector2.new(0.5, 0)
title.Position = UDim2.new(0.5, 0, 0, 60)
title.Size = UDim2.fromOffset(400, 28)
title.TextStrokeTransparency = 0.5
title.Parent = gui
local sub = Theme.label("Click a slot to change it · release T to finish", 14, Theme.Fonts.Body)
sub.TextColor3 = Theme.Colors.Muted
sub.TextXAlignment = Enum.TextXAlignment.Center
sub.AnchorPoint = Vector2.new(0.5, 0)
sub.Position = UDim2.new(0.5, 0, 0, 90)
sub.Size = UDim2.fromOffset(500, 18)
sub.TextStrokeTransparency = 0.6
sub.Parent = gui

type Tag = { frame: TextButton, dot: Frame, label: TextLabel, slot: string, offset: Vector2 }
local tags: { [string]: Tag } = {}
local menu: Frame? = nil
local openSlot: string? = nil
local open = false

-- where each tag sits relative to its point on the gun
local OFFSETS = {
	Optic = Vector2.new(-40, -120),
	Muzzle = Vector2.new(60, -70),
	Grip = Vector2.new(40, 90),
	Mag = Vector2.new(-150, 80),
}

local function closeMenu()
	if menu then
		menu:Destroy()
		menu = nil
	end
	openSlot = nil
end

local function heldGun(): (string?, any?, WeaponDefs.Gun?)
	local slot, id = WeaponController.held()
	local gun = id and WeaponDefs.Guns[id]
	local st = InventoryUI.getState()
	local item = slot and st.equipment[slot]
	return slot, item, gun
end

-- Everything you carry that fits this slot of this gun.
local function candidates(gunId: string, gun: WeaponDefs.Gun, slot: string): { any }
	local st = InventoryUI.getState()
	local out = {}
	local function scan(list: { any }?)
		for _, it in (list or {}) :: { any } do
			if slot == "Mag" then
				if it.id == gun.mag then
					table.insert(out, it)
				end
			elseif WeaponDefs.Attachments[it.id] and WeaponDefs.Attachments[it.id].slot == slot and WeaponDefs.allows(gunId, it.id) then
				table.insert(out, it)
			end
		end
	end
	scan(st.pockets)
	for _, s in ItemDefs.GridSlots do
		local worn = st.equipment[s]
		scan(worn and worn.contents)
	end
	if slot == "Mag" then
		table.sort(out, function(a, b)
			return (a.rounds or 0) > (b.rounds or 0)
		end)
	end
	return out
end

local function itemLabel(it: any): string
	local def = ItemDefs.get(it.id)
	local name = def and def.name or it.id
	local mag = WeaponDefs.Mags[it.id]
	if mag then
		name ..= string.format("  %d/%d", it.rounds or 0, mag.capacity)
	end
	return name
end

local function openMenu(slot: string)
	closeMenu()
	local weaponSlot, item, gun = heldGun()
	local tag = tags[slot]
	if not weaponSlot or not item or not gun or not tag then
		return
	end
	openSlot = slot
	local list = candidates(item.id, gun, slot)
	local m = Theme.panel("Menu")
	m.ZIndex = 20
	m.Size = UDim2.fromOffset(230, 0)
	m.AutomaticSize = Enum.AutomaticSize.Y
	m.Position = UDim2.fromOffset(tag.frame.AbsolutePosition.X, tag.frame.AbsolutePosition.Y + tag.frame.AbsoluteSize.Y + 4)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.Parent = m
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 4), UDim.new(0, 4)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = m

	local function option(text: string, color: Color3, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.AutoButtonColor = true
		b.BackgroundColor3 = Theme.Colors.Cell
		b.BorderSizePixel = 0
		b.Size = UDim2.new(1, 0, 0, 28)
		b.Font = Theme.Fonts.Body
		b.TextSize = 14
		b.TextColor3 = color
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.Text = "  " .. text
		b.ZIndex = 21
		b.Parent = m
		b.Activated:Connect(onClick)
	end

	local current = item.attachments and item.attachments[slot]
	if current then
		option("Remove " .. itemLabel(current), Theme.Colors.Bad, function()
			Remotes.WeaponAction:FireServer({ type = "Detach", weapon = weaponSlot, slot = slot })
			closeMenu()
		end)
	end
	for _, it in list do
		option(itemLabel(it), Theme.Colors.Text, function()
			Remotes.WeaponAction:FireServer({ type = "Attach", weapon = weaponSlot, uid = it.uid })
			closeMenu()
		end)
	end
	if #list == 0 and not current then
		option("Nothing that fits", Theme.Colors.Faint, closeMenu)
	end
	m.Parent = gui
	menu = m
end

local function makeTag(slot: string): Tag
	local dot = Instance.new("Frame")
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Size = UDim2.fromOffset(8, 8)
	dot.BackgroundColor3 = Theme.Colors.Accent
	dot.BorderSizePixel = 0
	Theme.corner(dot, 4)
	dot.Parent = gui

	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.Text = ""
	b.BackgroundColor3 = Theme.Colors.Panel
	b.BackgroundTransparency = 0.1
	b.BorderSizePixel = 0
	b.Size = UDim2.fromOffset(190, 46)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	Theme.corner(b, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.PanelEdge
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = b
	local head = Theme.label(SLOT_NAMES[slot], 12, Theme.Fonts.Header)
	head.TextColor3 = Theme.Colors.Accent
	head.Position = UDim2.fromOffset(10, 4)
	head.Size = UDim2.new(1, -20, 0, 14)
	head.Parent = b
	local label = Theme.label("", 15, Theme.Fonts.Body)
	label.Position = UDim2.fromOffset(10, 20)
	label.Size = UDim2.new(1, -20, 0, 20)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = b
	b.Parent = gui
	b.Activated:Connect(function()
		if openSlot == slot then
			closeMenu()
		else
			openMenu(slot)
		end
	end)
	return { frame = b, dot = dot, label = label, slot = slot, offset = OFFSETS[slot] }
end

for _, slot in SLOT_ORDER do
	tags[slot] = makeTag(slot)
end

local function setOpen(on: boolean)
	if on then
		local _, item, gun = heldGun()
		if not item or not gun or InventoryUI.isOpen() then
			return
		end
	end
	open = on
	gui.Enabled = on
	WeaponController.setInspect(on)
	if not on then
		closeMenu()
	end
end

local function update()
	if not open then
		return
	end
	local _, item, gun = heldGun()
	local _, _, model, info = WeaponController.held()
	local cam = workspace.CurrentCamera
	if not item or not gun or not model or not info or not model.PrimaryPart or not cam then
		setOpen(false)
		return
	end
	for slot, tag in tags do
		local point = info.slotPoints[slot]
		local supported = (point :: any) ~= nil and ((slot == "Mag" and gun.mag ~= nil) or gun.slots[slot] ~= nil)
		tag.frame.Visible = supported
		tag.dot.Visible = supported
		if supported then
			local world = model.PrimaryPart.CFrame:PointToWorldSpace(point :: Vector3)
			local screen = cam:WorldToViewportPoint(world)
			tag.dot.Position = UDim2.fromOffset(screen.X, screen.Y)
			tag.frame.Position = UDim2.fromOffset(screen.X + tag.offset.X, screen.Y + tag.offset.Y)
			local current = item.attachments and item.attachments[slot]
			tag.label.Text = if current then itemLabel(current) else "— empty"
			tag.label.TextColor3 = if current then Theme.Colors.Text else Theme.Colors.Faint
		end
	end
end

function AttachmentUI.start()
	ContextActionService:BindAction("Attachments", function(_, state)
		if state == Enum.UserInputState.Begin then
			setOpen(true)
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			setOpen(false)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.T)
	ContextActionService:SetTitle("Attachments", "Mods")
	RunService.RenderStepped:Connect(update)
	InventoryUI.onState(function()
		if openSlot then
			openMenu(openSlot) -- refresh the list after a change
		end
	end)
	player.CharacterAdded:Connect(function()
		setOpen(false)
	end)
end

return AttachmentUI
