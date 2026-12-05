--!strict
-- The in-game HUD, following the Dead Rails hierarchy (docs/research/dead-rails-analysis.md section 7) in a maritime
-- skin: almost nothing on screen until it matters.
--
--   top-right      thin health bar; under it a one-line voyage readout while aboard (distance, fuel), and a swim
--                  timer while in the sea
--   bottom-right   contextual control stack ("label  [key]"), rebuilt by whoever owns the moment (helm, carrying,
--                  aiming at cargo). On touch screens every row IS the button.
--   bottom-centre  hotbar (infrastructure; Phase 1 has only Hands), and above it the helm panel - only for the captain
--   centre         one-line action tip and short toasts
--   world          proximity prompts drawn in the same style (Custom prompt style)
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)
local Theme = require(script.Parent.Theme)

local HUD = {}

export type Hint = { key: string, label: string, action: (() -> ())?, holdAction: ((boolean) -> ())?, highlight: boolean? }
export type HelmData = { telegraph: number, speed: number, rudder: number, heading: number }

local player = Players.LocalPlayer
local gui: ScreenGui
local hintFrame: Frame
local tipLabel: TextLabel
local toastFrame: Frame
local healthFill: Frame
local voyageLabel: TextLabel
local swimLabel: TextLabel
local helmFrame: Frame
local helmCells: { Frame } = {}
local helmSpeed: TextLabel
local helmRudder: Frame
local helmHeading: TextLabel
local hotbar: Frame
local statusHolder: Frame? = nil
local sections: { [string]: { Hint } } = {}
local SECTION_ORDER = { "Ladder", "Helm", "Carry", "Aim", "Water", "Base" }
local dirty = false
local shipProvider: () -> Model? = function()
	return nil
end

local function isTouch(): boolean
	-- Player attribute ForceTouchUI lets Studio testing show the phone layout even with a keyboard attached.
	return (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) or player:GetAttribute("ForceTouchUI") == true
end
HUD.isTouch = isTouch

local function frame(parent: Instance, name: string, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Theme.Panel
	f.BackgroundTransparency = Theme.PanelTransparency
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

-- Health + voyage + swim (top right) ----------------------------------------------------------------------------------
local function buildStatus()
	local holder = Instance.new("Frame")
	holder.Name = "Status"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = UDim2.new(1, -22, 0, 18)
	holder.Size = UDim2.new(0, 240, 0, 90)
	holder.Parent = gui
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = holder

	statusHolder = holder
	local bar = frame(holder, "Health", { Size = UDim2.new(0, 200, 0, 9), LayoutOrder = 1 })
	Theme.corner(bar, 4)
	healthFill = frame(bar, "Fill", { Size = UDim2.new(1, 0, 1, 0), BackgroundColor3 = Theme.Health, BackgroundTransparency = 0.05 })
	Theme.corner(healthFill, 4)

	voyageLabel = Theme.label(holder, "", Theme.Serif, 17, Theme.Text)
	voyageLabel.LayoutOrder = 2
	voyageLabel.TextXAlignment = Enum.TextXAlignment.Right
	voyageLabel.RichText = true
	voyageLabel.TextStrokeTransparency = 0.6
	voyageLabel.Visible = false

	swimLabel = Theme.label(holder, "", Theme.Sans, 15, Theme.Water)
	swimLabel.LayoutOrder = 3
	swimLabel.TextStrokeTransparency = 0.6
	swimLabel.Visible = false
end

-- Control stack (bottom right) -------------------------------------------------------------------------------------
local function keyBadge(parent: Instance, key: string): Frame
	local badge = Instance.new("Frame")
	badge.Name = "Key"
	badge.BackgroundColor3 = Theme.Panel
	badge.BackgroundTransparency = 0.25
	badge.Size = UDim2.new(0, 34, 0, 34)
	badge.Parent = parent
	Theme.corner(badge, 17)
	Theme.stroke(badge, Theme.Text, 1.5, 0.15)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 1, 0)
	t.Font = Theme.SansBold
	t.TextScaled = #key > 2
	t.TextSize = 14
	t.TextColor3 = Theme.Text
	t.Text = key
	t.Parent = badge
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.Parent = t
	return badge
end

local function buildHintRow(hint: Hint, order: number): GuiObject
	local touch = isTouch()
	local row: GuiObject
	if touch and (hint.action or hint.holdAction) then
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		row = b
	else
		row = Instance.new("Frame")
	end
	row.Name = "Hint"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(0, 260, 0, if touch then 48 else 38)
	row.LayoutOrder = order
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local pill = frame(row, "Label", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 0, if touch then 40 else 28), LayoutOrder = 1 })
	if hint.highlight then
		pill.BackgroundColor3 = Theme.Brass
		pill.BackgroundTransparency = 0.35
	end
	Theme.corner(pill, 4)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = pill
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.AutomaticSize = Enum.AutomaticSize.X
	text.Size = UDim2.new(0, 0, 1, 0)
	text.Font = Theme.Sans
	text.TextSize = if touch then 18 else 16
	text.TextColor3 = Theme.Text
	text.Text = hint.label
	text.Parent = pill
	local badge = keyBadge(row, if touch then "" else hint.key)
	badge.LayoutOrder = 2
	if touch then
		badge.Size = UDim2.new(0, 40, 0, 40)
		Theme.corner(badge, 20)
		local glyph = badge:FindFirstChildOfClass("TextLabel") :: TextLabel
		glyph.Text = "●"
		glyph.TextScaled = false
		glyph.TextSize = 14
	end
	if row:IsA("TextButton") then
		if hint.holdAction then
			row.MouseButton1Down:Connect(function()
				(hint.holdAction :: any)(true)
			end)
			row.MouseButton1Up:Connect(function()
				(hint.holdAction :: any)(false)
			end)
			row.MouseLeave:Connect(function()
				(hint.holdAction :: any)(false)
			end)
		else
			row.Activated:Connect(function()
				(hint.action :: any)()
			end)
		end
	end
	return row
end

local function rebuildHints()
	dirty = false
	for _, c in hintFrame:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local order = 0
	for _, name in SECTION_ORDER do
		local list = sections[name]
		if list then
			for _, hint in list do
				order += 1
				buildHintRow(hint, order).Parent = hintFrame
			end
		end
	end
end

local function buildHints()
	hintFrame = Instance.new("Frame")
	hintFrame.Name = "Controls"
	hintFrame.BackgroundTransparency = 1
	hintFrame.AnchorPoint = Vector2.new(1, 1)
	hintFrame.Position = UDim2.new(1, -18, 1, -24)
	hintFrame.Size = UDim2.new(0, 280, 0, 420)
	hintFrame.Parent = gui
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = hintFrame
end

-- Sets (or clears with nil) one section of the control stack. Sections render in SECTION_ORDER.
function HUD.setHints(section: string, hints: { Hint }?)
	local old = sections[section]
	if old == nil and hints == nil then
		return
	end
	if old and hints and #old == #hints then
		local same = true
		for i, h in hints do
			if old[i].label ~= h.label or old[i].key ~= h.key or old[i].highlight ~= h.highlight then
				same = false
				break
			end
		end
		if same then
			sections[section] = hints -- keep the newest callbacks without rebuilding
			return
		end
	end
	sections[section] = hints
	dirty = true
end

-- Tip + toast (centre) ----------------------------------------------------------------------------------------------
local function buildCentre()
	tipLabel = Theme.label(gui, "", Theme.SansBold, 18, Theme.Text)
	tipLabel.AnchorPoint = Vector2.new(0.5, 0)
	tipLabel.Position = UDim2.new(0.5, 0, 0.6, 0)
	tipLabel.TextStrokeTransparency = 0.45
	tipLabel.Visible = false
	tipLabel.RichText = true

	toastFrame = Instance.new("Frame")
	toastFrame.Name = "Toasts"
	toastFrame.BackgroundTransparency = 1
	toastFrame.AnchorPoint = Vector2.new(0.5, 0)
	toastFrame.Position = UDim2.new(0.5, 0, 0.18, 0)
	toastFrame.Size = UDim2.new(0, 520, 0, 140)
	toastFrame.Parent = gui
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = toastFrame
end

function HUD.tip(text: string?)
	tipLabel.Text = text or ""
	tipLabel.Visible = text ~= nil and text ~= ""
end

local toastCount = 0
local lastToast = ""
local lastToastAt = 0
function HUD.toast(text: string, kind: string?)
	local now = os.clock()
	if text == lastToast and now - lastToastAt < 1.5 then
		return -- no spam (Dead Rails' repeated "New objectives" toast was noise)
	end
	lastToast, lastToastAt = text, now
	toastCount += 1
	local pill = frame(toastFrame, "Toast", { AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.new(), LayoutOrder = toastCount })
	Theme.corner(pill, 5)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.PaddingRight = UDim.new(0, 14)
	pad.PaddingTop = UDim.new(0, 7)
	pad.PaddingBottom = UDim.new(0, 7)
	pad.Parent = pill
	local color = if kind == "Warn" then Theme.Warn elseif kind == "Bad" then Theme.Invalid elseif kind == "Good" then Theme.Valid else Theme.Text
	local l = Theme.label(pill, text, Theme.SansBold, 17, color)
	l.Parent = pill
	local children = toastFrame:GetChildren()
	local toasts = 0
	for _, c in children do
		if c:IsA("Frame") then
			toasts += 1
		end
	end
	if toasts > 3 then
		for _, c in children do
			if c:IsA("Frame") and c ~= pill then
				c:Destroy()
				break
			end
		end
	end
	task.delay(2.6, function()
		if pill.Parent then
			TweenService:Create(pill, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
			task.wait(0.45)
			pill:Destroy()
		end
	end)
end

-- Hotbar (bottom centre) ---------------------------------------------------------------------------------------------
local function buildHotbar()
	hotbar = Instance.new("Frame")
	hotbar.Name = "Hotbar"
	hotbar.BackgroundTransparency = 1
	hotbar.AnchorPoint = Vector2.new(0.5, 1)
	hotbar.Position = UDim2.new(0.5, 0, 1, -10)
	hotbar.Size = UDim2.new(0, 4 * 66, 0, 62)
	hotbar.Parent = gui
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = hotbar
	local names = { "Hands", "", "", "" }
	for i, name in names do
		local slot = frame(hotbar, "Slot" .. i, { Size = UDim2.new(0, 58, 0, 58) })
		slot.BackgroundTransparency = if name ~= "" then 0.35 else 0.65
		Theme.corner(slot, 5)
		if i == 1 then
			Theme.stroke(slot, Theme.Brass, 1.5, 0.2)
		end
		local num = Theme.label(slot, tostring(i), Theme.SansBold, 12, Theme.TextDim)
		num.Position = UDim2.new(0, 5, 0, 3)
		local l = Theme.label(slot, name, Theme.Sans, 13, Theme.Text)
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.new(0.5, 0, 0.6, 0)
	end
end

-- Helm panel (captain only) -----------------------------------------------------------------------------------------
local function buildHelm()
	-- Top-left under Roblox's menu buttons: clear of the status (top right), the control stack, the hotbar and the
	-- touch thumbstick on every screen size, phones included.
	helmFrame = frame(gui, "Helm", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 14, 0, 60),
		Size = UDim2.new(0, 420, 0, 70),
		Visible = false,
	})
	Theme.corner(helmFrame, 8)
	local cells = Instance.new("Frame")
	cells.BackgroundTransparency = 1
	cells.Position = UDim2.new(0, 10, 0, 8)
	cells.Size = UDim2.new(1, -150, 0, 30)
	cells.Parent = helmFrame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.Padding = UDim.new(0, 4)
	list.Parent = cells
	for i, order in ShipDefinitions.Telegraph do
		local cell = frame(cells, "Order" .. i, { Size = UDim2.new(1 / #ShipDefinitions.Telegraph, -4, 1, 0), BackgroundTransparency = 0.7 })
		Theme.corner(cell, 4)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -4, 1, -4)
		t.Position = UDim2.new(0, 2, 0, 2)
		t.Font = Theme.SansBold
		t.TextSize = 11
		t.TextWrapped = true
		t.TextColor3 = Theme.TextDim
		t.Text = order.Name
		t.Parent = cell
		helmCells[i] = cell
	end
	-- rudder indicator
	local track = frame(helmFrame, "Rudder", { Position = UDim2.new(0, 10, 0, 48), Size = UDim2.new(1, -150, 0, 6), BackgroundTransparency = 0.55 })
	Theme.corner(track, 3)
	local centre = frame(track, "Centre", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 2, 0, 14), BackgroundColor3 = Theme.TextDim, BackgroundTransparency = 0.2 })
	local _ = centre
	helmRudder = frame(track, "Marker", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, 10, 0, 16), BackgroundColor3 = Theme.Brass, BackgroundTransparency = 0 })
	Theme.corner(helmRudder, 3)
	helmSpeed = Theme.label(helmFrame, "0 kn", Theme.Serif, 26, Theme.Text)
	helmSpeed.AnchorPoint = Vector2.new(1, 0)
	helmSpeed.Position = UDim2.new(1, -14, 0, 6)
	helmHeading = Theme.label(helmFrame, "000 N", Theme.Sans, 15, Theme.TextDim)
	helmHeading.AnchorPoint = Vector2.new(1, 0)
	helmHeading.Position = UDim2.new(1, -14, 0, 44)
end

function HUD.setHelm(data: HelmData?)
	helmFrame.Visible = data ~= nil
	if not data then
		return
	end
	for i, cell in helmCells do
		local active = i == data.telegraph
		cell.BackgroundTransparency = if active then 0.05 else 0.7
		cell.BackgroundColor3 = if active then (if i < ShipDefinitions.TelegraphStopIndex then Theme.Warn elseif i == ShipDefinitions.TelegraphStopIndex then Theme.TextDim else Theme.Brass) else Theme.Panel
		local t = cell:FindFirstChildOfClass("TextLabel") :: TextLabel
		t.TextColor3 = if active then Theme.Panel else Theme.TextDim
	end
	helmRudder.Position = UDim2.new(0.5 + data.rudder * 0.5, 0, 0.5, 0)
	helmSpeed.Text = string.format("%d kn", math.round(math.abs(data.speed) * ShipDefinitions.KnotsPerStudPerSecond)) .. (if data.speed < -0.5 then " ⟲" else "")
	local dirs = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
	helmHeading.Text = string.format("%03d° %s", math.round(data.heading) % 360, dirs[math.round(data.heading / 45) % 8 + 1])
end

-- Proximity prompts in the HUD style ---------------------------------------------------------------------------------
local function promptAllowed(_prompt: ProximityPrompt): boolean
	return true
end

local function onPromptShown(prompt: ProximityPrompt)
	if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
		return
	end
	local adornee = prompt.Parent
	if not adornee then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "PromptUI"
	bb.AlwaysOnTop = true
	bb.Size = UDim2.new(0, 240, 0, if isTouch() then 56 else 44)
	bb.StudsOffset = Vector3.new(0, 1.5, 0)
	bb.Adornee = adornee :: any
	bb.Active = true
	bb.Parent = gui
	local row = Instance.new("TextButton")
	row.Text = ""
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 1, 0)
	row.Parent = bb
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = row
	local key = if isTouch() then "TAP" else (if prompt.KeyboardKeyCode == Enum.KeyCode.E then "E" else prompt.KeyboardKeyCode.Name)
	keyBadge(row, key)
	local pill = frame(row, "Label", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 0, 30) })
	Theme.corner(pill, 4)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = pill
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.new(0, 0, 1, 0)
	l.Font = Theme.SansBold
	l.TextSize = 17
	l.TextColor3 = Theme.Text
	l.Text = prompt.ActionText
	l.Parent = pill
	local holding = false
	row.MouseButton1Down:Connect(function()
		holding = true
		prompt:InputHoldBegin()
	end)
	local function release()
		if holding then
			holding = false
			prompt:InputHoldEnd()
		end
	end
	row.MouseButton1Up:Connect(release)
	row.MouseLeave:Connect(release)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		bb.Enabled = promptAllowed(prompt)
	end)
	prompt.PromptHidden:Once(function()
		conn:Disconnect()
		bb:Destroy()
	end)
end

-- Per-frame status ------------------------------------------------------------------------------------------------------
local function headingOf(cf: CFrame): number
	local look = cf.LookVector
	return (math.deg(math.atan2(look.X, -look.Z)) + 360) % 360
end

local function updateStatus()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.MaxHealth > 0 then
		healthFill.Size = UDim2.new(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 0, 1, 0)
	end
	local ship = shipProvider()
	if ship and ship.PrimaryPart and not helmFrame.Visible then
		local v = Config.Voyage
		local along = (ship.PrimaryPart.Position - v.RouteOrigin):Dot(v.RouteDirection)
		local km = math.max(along, 0) / v.StudsPerKm
		local fuel = (ship:GetAttribute("Fuel") :: number?) or 0
		local pct = math.round(fuel / Config.Fuel.Capacity * 100)
		local fuelText = if ship:GetAttribute("FuelPlaceholder") then `Coal {pct}%<font color="#9a9488" size="12"> (not burning yet)</font>` else `Coal {pct}%`
		voyageLabel.Text = string.format("%.1f / %d km to %s   ·   ", km, v.TotalDistanceKm, v.DestinationName) .. fuelText
		voyageLabel.Visible = true
	else
		voyageLabel.Visible = false
	end
	local since = player:GetAttribute("WaterSince") :: number?
	if player:GetAttribute("InWater") and since then
		local secs = math.floor(workspace:GetServerTimeNow() - since)
		swimLabel.Text = `Swimming  {secs}s`
		swimLabel.TextColor3 = if secs >= 20 then Theme.Warn else Theme.Water
		swimLabel.Visible = true
	else
		swimLabel.Visible = false
	end
end

function HUD.headingOf(cf: CFrame): number
	return headingOf(cf)
end

-- Centre dot (first person, Dead Rails style): the aim point for dragging, prompts and the helm. It grows into a
-- brass ring while it rests on something usable.
local crosshair: Frame
local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "CentreDot"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(6, 6)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.BackgroundTransparency = 0.05
	crosshair.BorderSizePixel = 0
	crosshair.ZIndex = 20
	Theme.corner(crosshair, 3)
	Theme.stroke(crosshair, Color3.new(0, 0, 0), 1, 0.5)
	crosshair.Parent = gui
end

function HUD.setCrosshair(active: boolean)
	if not crosshair then
		return
	end
	crosshair.Size = if active then UDim2.fromOffset(12, 12) else UDim2.fromOffset(6, 6)
	crosshair.BackgroundTransparency = if active then 1 else 0.05
	local corner = crosshair:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0.5, 0)
	end
	local stroke = crosshair:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if active then Theme.Brass else Color3.new(0, 0, 0)
		stroke.Thickness = if active then 2 else 1
		stroke.Transparency = if active then 0 else 0.5
	end
end

-- Moves the top-right status column down (the admin button sits above it for admins).
function HUD.setStatusOffset(pixels: number)
	if statusHolder then
		statusHolder.Position = UDim2.new(1, -22, 0, 18 + pixels)
	end
end

function HUD.start(currentShip: () -> Model?)
	shipProvider = currentShip
	local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
	gui = Instance.new("ScreenGui")
	gui.Name = "DeadSailorsHUD"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	buildStatus()
	buildHints()
	buildCentre()
	buildHotbar()
	buildHelm()
	buildCrosshair()
	ProximityPromptService.PromptShown:Connect(onPromptShown)
	player:GetAttributeChangedSignal("ForceTouchUI"):Connect(function()
		dirty = true
	end)
	Remotes.get("Notify").OnClientEvent:Connect(function(text: string, kind: string?)
		HUD.toast(text, kind)
	end)
	RunService.RenderStepped:Connect(function()
		if dirty then
			rebuildHints()
		end
		updateStatus()
	end)
end

return HUD
