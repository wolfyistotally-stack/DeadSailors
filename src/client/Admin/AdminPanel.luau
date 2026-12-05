--!strict
-- The development admin menu: a compact ADMIN button in the top-right corner that opens a panel with
--   Movement    fly, noclip, third-person camera, flight speed (- / slider / +)
--   Prefabs     category filter, search, the list (from PrefabRegistry via the server's showcase catalog), current
--               prefab, Previous / Teleport / Next, Reset prefab, Showcase spawn, Back to ship
--   Atmosphere  Day / Sunset / Night, the eight biomes, Default lighting, auto-atmosphere on teleport
--   Inspect     loot / enemy / other markers, prefab bounds, live showcase stats
-- Only shown when the server marked this player IsAdmin; every action is re-checked by the server (AdminService).
-- Keys: F2 opens/closes the menu, F3 toggles flight, F4 noclip. Closing the menu keeps flight on. While the panel is
-- open the mouse is free (a Modal button), so the locked first-person camera stops turning until it is closed.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PrefabRegistry = require(ReplicatedStorage.Shared.World.PrefabRegistry)
local LightingPresets = require(ReplicatedStorage.Shared.World.LightingPresets)
local Theme = require(script.Parent.Parent.UI.Theme)
local FlightController = require(script.Parent.FlightController)
local MarkerView = require(script.Parent.MarkerView)

local AdminPanel = {}

local player = Players.LocalPlayer
local remote: RemoteFunction
local gui: ScreenGui
local panel: Frame
local listFrame: ScrollingFrame
local currentLabel: TextLabel
local statusLabel: TextLabel
local searchBox: TextBox
local open = false
local catalog: { any } = {}
local filtered: { any } = {}
local selected = 0
local category = "All"
local autoAtmosphere = true
local thirdPerson = false
local refreshers: { () -> () } = {}
local hudApi: any = nil

local BRASS = Theme.Brass
local ON = Color3.fromRGB(96, 150, 92)
local OFF = Color3.fromRGB(46, 48, 52)

local function call(action: string, ...): (any, any, any)
	local ok, a, b, c = pcall(remote.InvokeServer, remote, action, ...)
	if not ok then
		return false, "remote error"
	end
	return a, b, c
end

local function toast(text: string)
	if hudApi and hudApi.toast then
		hudApi.toast(text)
	end
end

-- UI helpers -----------------------------------------------------------------------------------------------------------

local function button(parent: Instance, text: string, size: UDim2, onClick: () -> (), color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color or OFF
	b.BackgroundTransparency = 0.1
	b.BorderSizePixel = 0
	b.Size = size
	b.Font = Theme.SansBold
	b.TextSize = 13
	b.TextColor3 = Theme.Text
	b.Text = text
	-- stable names (tests and the Explorer): "B_" + the label's letters, "SpeedDown"/"SpeedUp" for – and +
	local clean = string.gsub(text, "[^%w]", "")
	b.Name = if text == "–" then "SpeedDown" elseif text == "+" then "SpeedUp" else "B_" .. clean
	b.Parent = parent
	Theme.corner(b, 5)
	b.Activated:Connect(onClick)
	return b
end

local function header(parent: Instance, text: string, order: number)
	local l = Theme.label(parent, text, Theme.Serif, 15, BRASS)
	l.LayoutOrder = order
	l.Size = UDim2.new(1, 0, 0, 20)
	l.AutomaticSize = Enum.AutomaticSize.None
	l.TextXAlignment = Enum.TextXAlignment.Left
	return l
end

local function row(parent: Instance, order: number, height: number?): Frame
	local f = Instance.new("Frame")
	f.Name = "Row" .. order
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, height or 28)
	f.LayoutOrder = order
	f.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 5)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Parent = f
	return f
end

local function grid(parent: Instance, order: number, cell: Vector2, rows: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Grid" .. order
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, rows * (cell.Y + 5))
	f.LayoutOrder = order
	f.Parent = parent
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(5, 5)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = f
	return f
end

local function toggle(parent: Instance, text: string, size: UDim2, get: () -> boolean, set: (boolean) -> ())
	local b: TextButton
	b = button(parent, text, size, function()
		set(not get())
	end)
	table.insert(refreshers, function()
		b.BackgroundColor3 = if get() then ON else OFF
	end)
	return b
end

local function refresh()
	for _, fn in refreshers do
		fn()
	end
end

-- Prefab list ----------------------------------------------------------------------------------------------------------

local function entryOf(slot: any)
	return PrefabRegistry.get(slot.PrefabId)
end

local function nameOf(slot: any): string
	local e = entryOf(slot)
	if slot.Fixed then
		return (e and e.DisplayName or slot.PrefabId) .. " — " .. (slot.Label or "fixed")
	end
	return e and e.DisplayName or slot.PrefabId
end

local function rebuildList()
	for _, c in listFrame:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	table.clear(filtered)
	local q = string.lower(searchBox.Text)
	for _, slot in catalog do
		local e = entryOf(slot)
		local okCat = category == "All" or (e and e.Category == category)
		local okSearch = q == "" or string.find(string.lower(nameOf(slot)), q, 1, true) ~= nil or string.find(string.lower(slot.PrefabId), q, 1, true) ~= nil
		if okCat and okSearch then
			table.insert(filtered, slot)
		end
	end
	for i, slot in filtered do
		local e = entryOf(slot)
		local b = Instance.new("TextButton")
		b.Name = slot.Id
		b.LayoutOrder = i
		b.AutoButtonColor = true
		b.BackgroundColor3 = if i == selected then BRASS else OFF
		b.BackgroundTransparency = if i == selected then 0.25 else 0.35
		b.BorderSizePixel = 0
		b.Size = UDim2.new(1, -8, 0, 24)
		b.Font = Theme.Sans
		b.TextSize = 13
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextColor3 = Theme.Text
		b.Text = "  " .. nameOf(slot) .. (if e then "   ·  " .. (PrefabRegistry.CategoryNames[e.Category] or e.Category) else "")
		b.TextTruncate = Enum.TextTruncate.AtEnd
		b.Parent = listFrame
		Theme.corner(b, 4)
		b.Activated:Connect(function()
			selected = i
			rebuildList()
		end)
	end
	if selected > #filtered then
		selected = if #filtered > 0 then 1 else 0
	end
	local cur = filtered[selected]
	currentLabel.Text = if cur then nameOf(cur) else (if #catalog == 0 then "Loading showcase…" else "No match")
end

local function loadCatalog()
	local result = call("Catalog")
	if type(result) == "table" then
		catalog = result.Slots or {}
		if selected == 0 and #catalog > 0 then
			selected = 1
		end
		rebuildList()
	end
end

local function teleportTo(index: number)
	local slot = filtered[index]
	if not slot then
		return
	end
	selected = index
	rebuildList()
	currentLabel.Text = nameOf(slot) .. "  (teleporting…)"
	local ok, atmosphere, lookAt = call("Teleport", slot.Id, false)
	if ok then
		currentLabel.Text = nameOf(slot)
		-- face the prefab: turn the (first-person) camera toward the inspection target
		if typeof(lookAt) == "Vector3" then
			task.defer(function()
				local cam = workspace.CurrentCamera
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, lookAt)
			end)
		end
		if autoAtmosphere then
			call("Atmosphere", atmosphere or "OpenSea", nil)
		end
	else
		currentLabel.Text = nameOf(slot) .. "  (failed: " .. tostring(atmosphere) .. ")"
	end
end

-- Panel ----------------------------------------------------------------------------------------------------------------

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "AdminMenu"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	local openButton = Instance.new("TextButton")
	openButton.Name = "AdminButton"
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(1, -22, 0, 14)
	openButton.Size = UDim2.fromOffset(84, 26)
	openButton.BackgroundColor3 = Theme.Panel
	openButton.BackgroundTransparency = 0.25
	openButton.Font = Theme.SansBold
	openButton.TextSize = 13
	openButton.TextColor3 = BRASS
	openButton.Text = "ADMIN"
	openButton.Parent = gui
	Theme.corner(openButton, 6)
	Theme.stroke(openButton, BRASS, 1, 0.4)

	-- the panel is a TextButton with Modal = true: while it is visible the mouse is released from first person
	local p = Instance.new("TextButton")
	p.Name = "Panel"
	p.Text = ""
	p.AutoButtonColor = false
	p.Modal = true
	p.AnchorPoint = Vector2.new(1, 0)
	p.Position = UDim2.new(1, -22, 0, 46)
	p.Size = UDim2.new(0, 360, 1, -110)
	p.BackgroundColor3 = Theme.Panel
	p.BackgroundTransparency = 0.12
	p.Visible = false
	p.Parent = gui
	Theme.corner(p, 8)
	Theme.stroke(p, BRASS, 1, 0.6)
	panel = p

	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(10, 8)
	scroll.Size = UDim2.new(1, -20, 1, -16)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 4
	scroll.Parent = p
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	-- Movement
	header(scroll, "Movement", 1)
	local r1 = row(scroll, 2)
	toggle(r1, "Fly  [F3]", UDim2.fromOffset(104, 26), function()
		local f = FlightController.state()
		return f
	end, function(v)
		FlightController.setFlying(v)
	end)
	toggle(r1, "Noclip  [F4]", UDim2.fromOffset(104, 26), function()
		local _, n = FlightController.state()
		return n
	end, function(v)
		FlightController.setNoclip(v)
	end)
	toggle(r1, "3rd person", UDim2.fromOffset(104, 26), function()
		return thirdPerson
	end, function(v)
		thirdPerson = v
		player:SetAttribute("AdminFreeCamera", v)
		refresh()
	end)
	local r2 = row(scroll, 3)
	local speedLabel = Theme.label(r2, "Speed", Theme.Sans, 13, Theme.TextDim)
	speedLabel.LayoutOrder = 1
	button(r2, "–", UDim2.fromOffset(28, 24), function()
		local _, _, s = FlightController.state()
		FlightController.setSpeed(s - (if s > 100 then 25 else 10))
	end).LayoutOrder = 2
	local track = Instance.new("TextButton")
	track.Text = ""
	track.AutoButtonColor = false
	track.LayoutOrder = 3
	track.Size = UDim2.fromOffset(150, 8)
	track.BackgroundColor3 = OFF
	track.Parent = r2
	Theme.corner(track, 4)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = BRASS
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0.2, 1)
	fill.Parent = track
	Theme.corner(fill, 4)
	local function setFromX(x: number)
		local a = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		FlightController.setSpeed(FlightController.MinSpeed + (FlightController.MaxSpeed - FlightController.MinSpeed) * a * a)
	end
	local dragging = false
	track.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	button(r2, "+", UDim2.fromOffset(28, 24), function()
		local _, _, s = FlightController.state()
		FlightController.setSpeed(s + (if s >= 100 then 25 else 10))
	end).LayoutOrder = 4
	local speedValue = Theme.label(r2, "60", Theme.SansBold, 13, Theme.Text)
	speedValue.LayoutOrder = 5
	table.insert(refreshers, function()
		local _, _, s = FlightController.state()
		speedValue.Text = tostring(s)
		local a = math.sqrt((s - FlightController.MinSpeed) / (FlightController.MaxSpeed - FlightController.MinSpeed))
		fill.Size = UDim2.fromScale(math.clamp(a, 0.02, 1), 1)
	end)
	local hint = Theme.label(scroll, "WASD move · Space up · Ctrl down · Shift ×2", Theme.Sans, 12, Theme.TextDim)
	hint.LayoutOrder = 4

	-- Prefabs
	header(scroll, "Prefabs", 10)
	local cats = { "All" }
	for _, c in PrefabRegistry.Categories do
		table.insert(cats, c)
	end
	local catScroll = Instance.new("ScrollingFrame")
	catScroll.BackgroundTransparency = 1
	catScroll.BorderSizePixel = 0
	catScroll.LayoutOrder = 11
	catScroll.Size = UDim2.new(1, 0, 0, 30)
	catScroll.CanvasSize = UDim2.new()
	catScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	catScroll.ScrollBarThickness = 3
	catScroll.ScrollingDirection = Enum.ScrollingDirection.X
	catScroll.Parent = scroll
	local catLayout = Instance.new("UIListLayout")
	catLayout.FillDirection = Enum.FillDirection.Horizontal
	catLayout.Padding = UDim.new(0, 4)
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Parent = catScroll
	for i, c in cats do
		local label = if c == "All" then "All" else (PrefabRegistry.CategoryNames[c] or c)
		local b = toggle(catScroll, label, UDim2.fromOffset(0, 24), function()
			return category == c
		end, function()
			category = c
			selected = 1
			rebuildList()
			refresh()
		end)
		b.AutomaticSize = Enum.AutomaticSize.X
		b.LayoutOrder = i
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.PaddingRight = UDim.new(0, 8)
		pad.Parent = b
	end
	searchBox = Instance.new("TextBox")
	searchBox.LayoutOrder = 12
	searchBox.Size = UDim2.new(1, 0, 0, 26)
	searchBox.BackgroundColor3 = OFF
	searchBox.BackgroundTransparency = 0.1
	searchBox.Font = Theme.Sans
	searchBox.TextSize = 13
	searchBox.TextColor3 = Theme.Text
	searchBox.PlaceholderText = "Search prefabs…"
	searchBox.PlaceholderColor3 = Theme.TextDim
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.Parent = scroll
	Theme.corner(searchBox, 5)
	local sp = Instance.new("UIPadding")
	sp.PaddingLeft = UDim.new(0, 8)
	sp.Parent = searchBox
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		selected = 1
		rebuildList()
	end)

	listFrame = Instance.new("ScrollingFrame")
	listFrame.LayoutOrder = 13
	listFrame.Size = UDim2.new(1, 0, 0, 190)
	listFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	listFrame.BackgroundTransparency = 0.6
	listFrame.BorderSizePixel = 0
	listFrame.CanvasSize = UDim2.new()
	listFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listFrame.ScrollBarThickness = 4
	listFrame.Parent = scroll
	Theme.corner(listFrame, 5)
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 3)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = listFrame
	local lp = Instance.new("UIPadding")
	lp.PaddingTop = UDim.new(0, 4)
	lp.PaddingLeft = UDim.new(0, 4)
	lp.Parent = listFrame

	currentLabel = Theme.label(scroll, "Loading showcase…", Theme.Serif, 14, Theme.Text)
	currentLabel.LayoutOrder = 14
	currentLabel.AutomaticSize = Enum.AutomaticSize.None
	currentLabel.Size = UDim2.new(1, 0, 0, 34)
	currentLabel.TextWrapped = true
	currentLabel.TextXAlignment = Enum.TextXAlignment.Left

	local nav = row(scroll, 15)
	button(nav, "◀  Previous", UDim2.fromOffset(104, 28), function()
		if #filtered > 0 then
			teleportTo(((selected - 2) % #filtered) + 1)
		end
	end).LayoutOrder = 1
	button(nav, "Teleport", UDim2.fromOffset(104, 28), function()
		teleportTo(math.max(selected, 1))
	end, Color3.fromRGB(120, 92, 46)).LayoutOrder = 2
	button(nav, "Next  ▶", UDim2.fromOffset(104, 28), function()
		if #filtered > 0 then
			teleportTo((selected % #filtered) + 1)
		end
	end).LayoutOrder = 3
	local nav2 = row(scroll, 16)
	button(nav2, "Reset prefab", UDim2.fromOffset(104, 26), function()
		local slot = filtered[selected]
		if slot then
			currentLabel.Text = nameOf(slot) .. "  (rebuilding…)"
			local ok = call("Reset", slot.Id)
			currentLabel.Text = nameOf(slot) .. (if ok then "  (rebuilt)" else "  (reset failed: build it first)")
		end
	end).LayoutOrder = 1
	button(nav2, "Showcase spawn", UDim2.fromOffset(104, 26), function()
		call("Hub")
	end).LayoutOrder = 2
	button(nav2, "Back to ship", UDim2.fromOffset(104, 26), function()
		call("Ship")
	end).LayoutOrder = 3

	-- Atmosphere
	header(scroll, "Atmosphere", 20)
	local times = row(scroll, 21)
	for i, t in LightingPresets.Times do
		toggle(times, if t == "Day" then "Daytime" elseif t == "Night" then "Nighttime" else t, UDim2.fromOffset(104, 26), function()
			return (workspace:GetAttribute("AtmosphereTime") or "Day") == t
		end, function()
			call("Atmosphere", nil, t)
		end).LayoutOrder = i
	end
	local biomeGrid = grid(scroll, 22, Vector2.new(80, 26), 2)
	local NAMES = { OpenSea = "Open Sea", Volcanic = "Volcanic", Frozen = "Frozen", Blood = "Blood", Ghost = "Ghost", Enchanted = "Enchanted", Sunken = "Sunken", Abyss = "Abyss" }
	for i, b in LightingPresets.Biomes do
		toggle(biomeGrid, NAMES[b] or b, UDim2.new(), function()
			return (workspace:GetAttribute("AtmosphereBiome") or "OpenSea") == b
		end, function()
			call("Atmosphere", b, nil)
		end).LayoutOrder = i
	end
	local arow = row(scroll, 23)
	button(arow, "Default lighting", UDim2.fromOffset(150, 26), function()
		call("Atmosphere", LightingPresets.Default.Biome, LightingPresets.Default.Time)
	end).LayoutOrder = 1
	toggle(arow, "Auto on teleport", UDim2.fromOffset(160, 26), function()
		return autoAtmosphere
	end, function(v)
		autoAtmosphere = v
		refresh()
	end).LayoutOrder = 2

	-- Inspect
	header(scroll, "Inspect", 30)
	local ins = grid(scroll, 31, Vector2.new(164, 26), 2)
	for i, pair in { { "Loot", "Loot / fuel markers" }, { "Enemy", "Enemy markers" }, { "Other", "Other markers" }, { "Bounds", "Prefab bounds" } } do
		toggle(ins, pair[2], UDim2.new(), function()
			return MarkerView.get(pair[1])
		end, function(v)
			MarkerView.set(pair[1], v)
			refresh()
		end).LayoutOrder = i
	end
	statusLabel = Theme.label(scroll, "", Theme.Sans, 12, Theme.TextDim)
	statusLabel.LayoutOrder = 32
	statusLabel.AutomaticSize = Enum.AutomaticSize.Y
	statusLabel.Size = UDim2.new(1, 0, 0, 0)
	statusLabel.TextWrapped = true
	statusLabel.TextXAlignment = Enum.TextXAlignment.Left

	local function setOpen(v: boolean)
		open = v
		panel.Visible = v
		openButton.TextColor3 = if v then Theme.Text else BRASS
		if v then
			loadCatalog()
			refresh()
		end
	end
	openButton.Activated:Connect(function()
		setOpen(not open)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.F2 then
			setOpen(not open)
		elseif input.KeyCode == Enum.KeyCode.F3 then
			FlightController.setFlying(not (FlightController.state()))
		elseif input.KeyCode == Enum.KeyCode.F4 then
			local _, n = FlightController.state()
			FlightController.setNoclip(not n)
		end
		local _ = processed
	end)
	FlightController.onChanged(refresh)
	workspace:GetAttributeChangedSignal("AtmosphereBiome"):Connect(refresh)
	workspace:GetAttributeChangedSignal("AtmosphereTime"):Connect(refresh)

	-- live status (only while open)
	task.spawn(function()
		while gui.Parent do
			task.wait(2)
			if open then
				local s = call("Stats")
				local c = MarkerView.counts()
				if type(s) == "table" then
					statusLabel.Text = string.format(
						"Showcase: %d/%d built%s · %d loaded near you · %d parts, %d lights in the showcase\nMarkers here: %d loot · %d enemy · %d other",
						s.Built, s.Total, if s.Failed > 0 then string.format(" (%d errors)", s.Failed) else "", s.Loaded, s.ShowcaseParts, s.ShowcaseLights, c.Loot, c.Enemy, c.Other
					)
					if not s.Ready then
						loadCatalog()
					end
				end
			end
		end
	end)
end

function AdminPanel.start(hud: any)
	hudApi = hud
	remote = Remotes.get("AdminAction")
	FlightController.start()
	MarkerView.start()
	local function check()
		if player:GetAttribute("IsAdmin") == true and not gui then
			build()
			if hud and hud.setStatusOffset then
				hud.setStatusOffset(34)
			end
		end
	end
	player:GetAttributeChangedSignal("IsAdmin"):Connect(check)
	check()
end

return AdminPanel
