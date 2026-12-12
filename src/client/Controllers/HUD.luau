--!strict
-- Survival HUD: stat bars (bottom left), status chips, item-use progress,
-- notifications, the pickup prompt and a small crosshair dot.
-- Reads the Player attributes SurvivalService writes.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)

local player = Players.LocalPlayer
local HUD = {}

local gui = Instance.new("ScreenGui")
gui.Name = "HUD"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

---------------------------------------------------------------------------
-- Stat bars
---------------------------------------------------------------------------

local barsFrame = Instance.new("Frame")
barsFrame.Name = "Bars"
barsFrame.BackgroundTransparency = 1
barsFrame.AnchorPoint = Vector2.new(0, 1)
barsFrame.Position = UDim2.new(0, 24, 1, -24)
barsFrame.Size = UDim2.fromOffset(260, 0)
barsFrame.AutomaticSize = Enum.AutomaticSize.Y
barsFrame.Parent = gui
local barsLayout = Instance.new("UIListLayout")
barsLayout.Padding = UDim.new(0, 5)
barsLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
barsLayout.SortOrder = Enum.SortOrder.LayoutOrder
barsLayout.Parent = barsFrame

type Bar = { row: Frame, fill: Frame, value: TextLabel, shown: number }
local bars: { [string]: Bar } = {}

local function makeBar(key: string, label: string, color: Color3, order: number)
	local row = Instance.new("Frame")
	row.Name = key
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 16)
	row.Parent = barsFrame

	local name = Theme.label(label, 13, Theme.Fonts.Header)
	name.TextColor3 = Theme.Colors.Muted
	name.Size = UDim2.fromOffset(64, 16)
	name.Parent = row

	local back = Instance.new("Frame")
	back.BackgroundColor3 = Theme.Colors.Panel
	back.BackgroundTransparency = 0.25
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(66, 3)
	back.Size = UDim2.new(1, -106, 0, 10)
	back.Parent = row
	Theme.corner(back, 2)

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	Theme.corner(fill, 2)

	local value = Theme.label("100", 13, Theme.Fonts.Mono)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, 0, 0, 0)
	value.Size = UDim2.fromOffset(36, 16)
	value.Parent = row

	bars[key] = { row = row, fill = fill, value = value, shown = 100 }
end

makeBar("Warmth", "HEAT", Theme.Colors.Warmth, 1)
makeBar("Immunity", "IMMUNITY", Theme.Colors.Immunity, 2)
makeBar("Stamina", "STAMINA", Theme.Colors.Stamina, 3)
makeBar("Water", "WATER", Theme.Colors.Water, 4)
makeBar("Food", "FOOD", Theme.Colors.Food, 5)
makeBar("Health", "HEALTH", Theme.Colors.Health, 6)

---------------------------------------------------------------------------
-- Status chips (above the bars)
---------------------------------------------------------------------------

local chips = Instance.new("Frame")
chips.Name = "Status"
chips.BackgroundTransparency = 1
chips.LayoutOrder = 0
chips.Size = UDim2.new(1, 0, 0, 22)
chips.Parent = barsFrame
local chipLayout = Instance.new("UIListLayout")
chipLayout.FillDirection = Enum.FillDirection.Horizontal
chipLayout.Padding = UDim.new(0, 4)
chipLayout.Parent = chips

local STATUS = {
	{ key = "Healing", text = "HEALING", color = Color3.fromRGB(60, 150, 80) },
	{ key = "Bleeding", text = "BLEEDING", color = Color3.fromRGB(190, 40, 40) },
	{ key = "BrokenLeg", text = "BROKEN LEG", color = Color3.fromRGB(200, 120, 40) },
	{ key = "Infected", text = "INFECTED", color = Color3.fromRGB(70, 150, 40) },
	{ key = "Sick", text = "SICK", color = Color3.fromRGB(120, 160, 60) },
	{ key = "InToxic", text = "TOXIC AIR", color = Color3.fromRGB(150, 200, 40) },
	{ key = "Cold", text = "COLD", color = Color3.fromRGB(90, 150, 220) },
	{ key = "Wet", text = "WET", color = Color3.fromRGB(60, 110, 190) },
}
local chipFrames: { [string]: TextLabel } = {}
for i, s in STATUS do
	local l = Theme.label(s.text, 12, Theme.Fonts.Header)
	l.LayoutOrder = i
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.BackgroundColor3 = s.color
	l.BackgroundTransparency = 0.15
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 20)
	l.Visible = false
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = l
	Theme.corner(l, 3)
	l.Parent = chips
	chipFrames[s.key] = l
end

---------------------------------------------------------------------------
-- Center: crosshair, use progress, prompt
---------------------------------------------------------------------------

local dot = Instance.new("Frame")
dot.Name = "Crosshair"
dot.AnchorPoint = Vector2.new(0.5, 0.5)
dot.Position = UDim2.fromScale(0.5, 0.5)
dot.Size = UDim2.fromOffset(3, 3)
dot.BackgroundColor3 = Color3.new(1, 1, 1)
dot.BackgroundTransparency = 0.3
dot.BorderSizePixel = 0
dot.Parent = gui
Theme.corner(dot, 2)

local useFrame = Theme.panel("Use")
useFrame.AnchorPoint = Vector2.new(0.5, 0)
useFrame.Position = UDim2.new(0.5, 0, 0.5, 60)
useFrame.Size = UDim2.fromOffset(240, 36)
useFrame.Visible = false
useFrame.Parent = gui
local useLabel = Theme.label("", 13, Theme.Fonts.Header)
useLabel.TextXAlignment = Enum.TextXAlignment.Center
useLabel.Size = UDim2.new(1, 0, 0, 20)
useLabel.Parent = useFrame
local useBack = Instance.new("Frame")
useBack.BackgroundColor3 = Theme.Colors.Cell
useBack.BorderSizePixel = 0
useBack.Position = UDim2.fromOffset(10, 22)
useBack.Size = UDim2.new(1, -20, 0, 6)
useBack.Parent = useFrame
local useFill = Instance.new("Frame")
useFill.BackgroundColor3 = Theme.Colors.Accent
useFill.BorderSizePixel = 0
useFill.Size = UDim2.fromScale(0, 1)
useFill.Parent = useBack

local promptFrame = Instance.new("Frame")
promptFrame.Name = "Prompt"
promptFrame.BackgroundTransparency = 1
promptFrame.AnchorPoint = Vector2.new(0, 0.5)
promptFrame.Position = UDim2.new(0.5, 18, 0.5, 0)
promptFrame.Size = UDim2.fromOffset(300, 24)
promptFrame.Visible = false
promptFrame.Parent = gui
local keyBox = Theme.label("F", 14, Theme.Fonts.Header)
keyBox.TextXAlignment = Enum.TextXAlignment.Center
keyBox.BackgroundColor3 = Theme.Colors.Accent
keyBox.BackgroundTransparency = 0
keyBox.TextColor3 = Theme.Colors.Panel
keyBox.Size = UDim2.fromOffset(22, 22)
keyBox.Parent = promptFrame
Theme.corner(keyBox, 3)
local promptText = Theme.label("", 15, Theme.Fonts.Header)
promptText.Position = UDim2.fromOffset(30, 0)
promptText.Size = UDim2.new(1, -30, 1, 0)
promptText.TextStrokeTransparency = 0.6
promptText.Parent = promptFrame

---------------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------------

local toast = Theme.label("", 16, Theme.Fonts.Header)
toast.TextXAlignment = Enum.TextXAlignment.Center
toast.AnchorPoint = Vector2.new(0.5, 0)
toast.Position = UDim2.new(0.5, 0, 0, 70)
toast.Size = UDim2.fromOffset(600, 24)
toast.TextStrokeTransparency = 0.5
toast.TextTransparency = 1
toast.TextStrokeTransparency = 1
toast.Parent = gui
local toastToken = 0

function HUD.notify(text: string)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextTransparency = 0
	toast.TextStrokeTransparency = 0.5
	task.delay(2.2, function()
		if token == toastToken then
			TweenService:Create(toast, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

---------------------------------------------------------------------------
-- Update loop
---------------------------------------------------------------------------

local function attr(name: string): number
	return (player:GetAttribute(name) :: number?) or 0
end

local function setBar(key: string, value: number, dt: number)
	local b = bars[key]
	b.shown += (value - b.shown) * math.min(1, dt * 10)
	b.fill.Size = UDim2.fromScale(math.clamp(b.shown / 100, 0, 1), 1)
	b.value.Text = tostring(math.floor(value + 0.5))
	-- low values pulse
	if value < 20 then
		b.fill.BackgroundTransparency = 0.25 + 0.25 * math.sin(os.clock() * 8)
	else
		b.fill.BackgroundTransparency = 0
	end
end

local useStart, useDuration = 0, 0

function HUD.start()
	Remotes.InventorySync.OnClientEvent:Connect(function(msg)
		if typeof(msg) ~= "table" then
			return
		end
		if msg.kind == "Notify" then
			HUD.notify(msg.text)
		elseif msg.kind == "UseStarted" then
			useLabel.Text = "USING " .. string.upper(msg.name or "")
			useStart, useDuration = os.clock(), msg.duration or 1
			useFrame.Visible = true
		elseif msg.kind == "UseEnded" then
			useFrame.Visible = false
		end
	end)

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Style == Enum.ProximityPromptStyle.Custom then
			promptText.Text = prompt.ActionText:upper() .. "  " .. prompt.ObjectText
			keyBox.Text = prompt.KeyboardKeyCode.Name
			promptFrame.Visible = true
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function()
		promptFrame.Visible = false
	end)

	RunService.RenderStepped:Connect(function(dt)
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		setBar("Health", humanoid and humanoid.Health or 0, dt)
		setBar("Food", attr("Food"), dt)
		setBar("Water", attr("Water"), dt)
		setBar("Stamina", attr("Stamina"), dt)
		setBar("Immunity", attr("Immunity"), dt)
		local cold = workspace:GetAttribute("Cold") == true
		bars.Warmth.row.Visible = cold
		if cold then
			setBar("Warmth", attr("Warmth"), dt)
		end

		for key, chip in chipFrames do
			if key == "Wet" then
				local wet = attr("Wetness")
				chip.Visible = cold and wet > 10
				chip.Text = string.format("WET %d%%", math.floor(wet))
			elseif key == "Sick" then
				chip.Visible = player:GetAttribute("Sick") == true and player:GetAttribute("Infected") ~= true
			else
				chip.Visible = player:GetAttribute(key) == true
			end
		end

		if useFrame.Visible then
			local t = math.clamp((os.clock() - useStart) / math.max(useDuration, 0.01), 0, 1)
			useFill.Size = UDim2.fromScale(t, 1)
		end
	end)
end

return HUD
