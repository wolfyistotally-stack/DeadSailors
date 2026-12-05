--!strict
-- One small visual language for every HUD element: dark translucent pills, warm off-white text, brass accents,
-- a serif for numbers and names (nautical), a clean sans for controls. Nothing glossy, no gradients.
local Theme = {}

Theme.Text = Color3.fromRGB(238, 232, 216)
Theme.TextDim = Color3.fromRGB(176, 170, 156)
Theme.Panel = Color3.fromRGB(14, 16, 18)
Theme.PanelTransparency = 0.42
Theme.Brass = Color3.fromRGB(214, 170, 86)
Theme.Valid = Color3.fromRGB(118, 208, 128)
Theme.Invalid = Color3.fromRGB(228, 92, 80)
Theme.Lashed = Color3.fromRGB(236, 144, 56)
Theme.Warn = Color3.fromRGB(236, 184, 72)
Theme.Health = Color3.fromRGB(206, 64, 56)
Theme.Water = Color3.fromRGB(96, 170, 206)

Theme.Serif = Enum.Font.Merriweather
Theme.Sans = Enum.Font.GothamMedium
Theme.SansBold = Enum.Font.GothamBold

function Theme.corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
	return c
end

function Theme.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Text
	s.Thickness = thickness or 1.5
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Theme.label(parent: Instance, text: string, font: Enum.Font, size: number, color: Color3?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = color or Theme.Text
	l.Text = text
	l.AutomaticSize = Enum.AutomaticSize.XY
	l.Size = UDim2.new()
	l.Parent = parent
	return l
end

return Theme
