--!strict
-- Shared UI look: dark, desaturated, military-survival style with one amber
-- accent. Every UI module pulls colors and fonts from here.

local Theme = {}

Theme.Colors = {
	Panel = Color3.fromRGB(18, 19, 17),
	PanelEdge = Color3.fromRGB(58, 60, 52),
	Cell = Color3.fromRGB(26, 27, 24),
	CellLine = Color3.fromRGB(44, 46, 40),
	Text = Color3.fromRGB(222, 220, 208),
	Muted = Color3.fromRGB(150, 150, 138),
	Faint = Color3.fromRGB(80, 82, 74),
	Accent = Color3.fromRGB(226, 168, 72),
	Good = Color3.fromRGB(90, 190, 100),
	Bad = Color3.fromRGB(200, 60, 50),

	Health = Color3.fromRGB(196, 52, 46),
	Food = Color3.fromRGB(214, 140, 60),
	Water = Color3.fromRGB(70, 150, 215),
	Stamina = Color3.fromRGB(225, 205, 90),
	Immunity = Color3.fromRGB(80, 200, 90),
	Warmth = Color3.fromRGB(235, 120, 70),
}

Theme.Fonts = {
	Header = Enum.Font.Oswald,
	Body = Enum.Font.Gotham,
	Mono = Enum.Font.RobotoMono,
}

function Theme.corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

function Theme.panel(name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Theme.Colors.Panel
	f.BackgroundTransparency = 0.08
	f.BorderSizePixel = 0
	Theme.corner(f, 4)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.Colors.PanelEdge
	stroke.Thickness = 1
	stroke.Parent = f
	return f
end

function Theme.label(text: string, size: number, font: Enum.Font): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.Font = font
	l.TextColor3 = Theme.Colors.Text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextYAlignment = Enum.TextYAlignment.Center
	return l
end

return Theme
