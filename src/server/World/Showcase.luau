--!nonstrict
-- Development prefab showcase (Phase 2A): every registry entry built once, laid out in labelled rows by category east of
-- the test sea, reachable through the admin menu (teleport / previous / next) and by flying.
--
-- Cost control: a prefab's Model is in Workspace only while a player is within Config.Showcase.StreamRadius of its slot
-- (plus its own radius); farther away it is parked in ServerStorage. Terrain (islands) stays stamped. So what a client
-- renders and simulates at any moment is a few neighbouring prefabs, close to a real voyage's load, not the whole
-- library. The admin menu shows the live count. This is also a first sketch of the Phase 2B chunk streamer.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PrefabRegistry = require(ReplicatedStorage.Shared.World.PrefabRegistry)
local PrefabService = require(script.Parent.PrefabService)
local TerrainStamp = require(script.Parent.TerrainStamp)

local Showcase = {}

export type Slot = {
	Id: string,
	Entry: any,
	CFrame: CFrame,
	Record: any?,
	Building: boolean,
	Fixed: boolean,
	Label: string?,
	Radius: number,
}

local slots: { Slot } = {}
local byId: { [string]: Slot } = {}
local extraSlots: { Slot } = {} -- fixed placements outside the showcase (the start harbour)
local folder: Folder? = nil
local parked: Folder? = nil
local built = false
local hub: CFrame = CFrame.new(Config.Showcase.Origin + Vector3.new(-120, 6, 120))
local MAX_ROW = 4200

Showcase.Status = { Total = 0, Built = 0, Loaded = 0, Failed = 0, Ready = false }

local function layout()
	local cfg = Config.Showcase
	local z = cfg.Origin.Z
	for _, category in PrefabRegistry.Categories do
		local list = PrefabRegistry.list(category)
		if #list == 0 then
			continue
		end
		local rowStart = 1
		while rowStart <= #list do
			-- fill a row up to MAX_ROW long
			local row = {}
			local len = 0
			local depth = 0
			for i = rowStart, #list do
				local e = list[i]
				local add = e.Size.X + (if #row > 0 then cfg.SlotGap else 0)
				if #row > 0 and len + add > MAX_ROW then
					break
				end
				table.insert(row, e)
				len += add
				depth = math.max(depth, e.Size.Z)
			end
			local x = cfg.Origin.X
			local rowZ = z - depth / 2
			for _, e in row do
				local cx = x + e.Size.X / 2
				local slot: Slot = {
					Id = e.Id,
					Entry = e,
					CFrame = CFrame.new(cx, 0, rowZ),
					Building = false,
					Fixed = false,
					Radius = math.max(e.Size.X, e.Size.Z) / 2,
				}
				table.insert(slots, slot)
				byId[e.Id] = slot
				x += e.Size.X + cfg.SlotGap
			end
			z -= depth + cfg.RowGap
			rowStart += #row
		end
	end
end
layout()

-- Bounding rectangle of the showcase (for the ocean fill).
local function extent(): (Vector3, Vector3)
	local lo = Vector3.new(math.huge, 0, math.huge)
	local hi = Vector3.new(-math.huge, 0, -math.huge)
	for _, s in slots do
		local p = s.CFrame.Position
		local half = Vector3.new(s.Entry.Size.X / 2, 0, s.Entry.Size.Z / 2)
		lo = lo:Min(p - half)
		hi = hi:Max(p + half)
	end
	lo = lo:Min(hub.Position) - Vector3.new(400, 0, 400)
	hi = hi:Max(hub.Position) + Vector3.new(400, 0, 400)
	return lo, hi
end

local function ocean()
	local lo, hi = extent()
	local depth = Config.Showcase.OceanDepth
	local strip = 512
	-- don't refill the test sea (TestWorld owns +-OceanHalfSize)
	for x = lo.X, hi.X, strip do
		for zz = lo.Z, hi.Z, 2048 do
			local w = math.min(strip, hi.X - x)
			local d = math.min(2048, hi.Z - zz)
			if w > 1 and d > 1 then
				TerrainStamp.ocean(CFrame.new(x + w / 2, 0, zz + d / 2), Vector2.new(w, d), depth)
			end
		end
		task.wait()
	end
end

local function label(parent: Instance, cf: CFrame, title: string, subtitle: string, big: boolean?)
	local p = Instance.new("Part")
	p.Name = "Label_" .. title
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.CFrame = cf
	p.Parent = parent
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(if big then 380 else 250, if big then 64 else 44)
	gui.AlwaysOnTop = false
	gui.MaxDistance = if big then 1800 else 700
	gui.LightInfluence = 0
	gui.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 0.62)
	t.Font = Enum.Font.Merriweather
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(240, 226, 190)
	t.TextStrokeTransparency = 0.35
	t.Text = title
	t.Parent = gui
	local s = Instance.new("TextLabel")
	s.BackgroundTransparency = 1
	s.Position = UDim2.fromScale(0, 0.62)
	s.Size = UDim2.fromScale(1, 0.38)
	s.Font = Enum.Font.GothamMedium
	s.TextScaled = true
	s.TextColor3 = Color3.fromRGB(200, 196, 184)
	s.TextStrokeTransparency = 0.5
	s.Text = subtitle
	s.Parent = gui
	return p
end

local function buildHub(parent: Folder)
	-- a timber platform with a sign: the showcase spawn ("Return to showcase spawn")
	local p = Instance.new("Part")
	p.Name = "ShowcaseHub"
	p.Anchored = true
	p.Size = Vector3.new(40, 2, 40)
	p.CFrame = hub * CFrame.new(0, -1, 0)
	p.Material = Enum.Material.WoodPlanks
	p.Color = Color3.fromRGB(116, 88, 62)
	p.Parent = parent
	for _, x in { -18, 18 } do
		for _, z in { -18, 18 } do
			local pile = Instance.new("Part")
			pile.Anchored = true
			pile.Shape = Enum.PartType.Cylinder
			pile.Size = Vector3.new(40, 2, 2)
			pile.CFrame = hub * CFrame.new(x, -20, z) * CFrame.Angles(0, 0, math.rad(90))
			pile.Material = Enum.Material.Wood
			pile.Color = Color3.fromRGB(70, 56, 44)
			pile.Parent = parent
		end
	end
	label(parent, hub * CFrame.new(0, 14, 0), "PREFAB SHOWCASE", "Admin menu (top right): fly, teleport, atmosphere", true)
end

-- Registers a placement that lives outside the showcase rows (the start harbour at the voyage origin), so the admin
-- menu can list and teleport to it too. It is never streamed out.
function Showcase.registerFixed(id: string, record: any, labelText: string)
	local entry = PrefabRegistry.get(id)
	local slot: Slot = { Id = id .. "@Start", Entry = entry, CFrame = record.CFrame, Record = record, Building = false, Fixed = true, Label = labelText, Radius = 0 }
	table.insert(extraSlots, slot)
	byId[slot.Id] = slot
end

local function buildSlot(slot: Slot)
	if slot.Record or slot.Building then
		while slot.Building do
			task.wait(0.1)
		end
		return slot.Record
	end
	slot.Building = true
	local record = PrefabService.spawn(slot.Id, slot.CFrame, { Parent = parked, Name = slot.Id })
	slot.Record = record
	slot.Building = false
	if record then
		Showcase.Status.Built += 1
		if not record.Model:GetAttribute("BuildOk") then
			Showcase.Status.Failed += 1
		end
	else
		Showcase.Status.Failed += 1
	end
	return record
end

-- Makes sure a slot is built and in Workspace (teleport target). Yields while building.
function Showcase.ensure(id: string): any
	local slot = byId[id]
	if not slot then
		return nil
	end
	local record = buildSlot(slot)
	if record and record.Model and folder and not slot.Fixed then
		record.Model.Parent = folder
	end
	return record
end

function Showcase.slot(id: string): Slot?
	return byId[id]
end

-- Ids in menu order (start harbour first, then the showcase rows).
function Showcase.order(): { string }
	local out = {}
	for _, s in extraSlots do
		table.insert(out, s.Id)
	end
	for _, s in slots do
		table.insert(out, s.Id)
	end
	return out
end

function Showcase.hubCFrame(): CFrame
	return hub
end

-- World inspection point of a slot.
function Showcase.inspect(id: string): CFrame?
	local slot = byId[id]
	if not slot then
		return nil
	end
	return slot.CFrame * slot.Entry.Inspect
end

-- Rebuilds a slot (admin "Reset prefab").
function Showcase.reset(id: string): boolean
	local slot = byId[id]
	if not slot or not slot.Record then
		return false
	end
	local record = PrefabService.rebuild(slot.Record)
	slot.Record = record
	if record and folder and not slot.Fixed then
		record.Model.Parent = folder
	end
	return record ~= nil
end

local function stream()
	local cfg = Config.Showcase
	while true do
		task.wait(1)
		local positions = {}
		for _, plr in Players:GetPlayers() do
			local root = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
			if root then
				table.insert(positions, (root :: BasePart).Position)
			end
		end
		local loaded = 0
		for _, slot in slots do
			local record = slot.Record
			if not record or not record.Model then
				continue
			end
			local nearest = math.huge
			local c = slot.CFrame.Position
			for _, p in positions do
				nearest = math.min(nearest, (Vector3.new(p.X, 0, p.Z) - c).Magnitude)
			end
			local inside = record.Model.Parent == folder
			if not inside and nearest < cfg.StreamRadius + slot.Radius then
				record.Model.Parent = folder
				inside = true
			elseif inside and nearest > cfg.StreamRadius + slot.Radius + 300 then
				record.Model.Parent = parked
				inside = false
			end
			if inside then
				loaded += 1
			end
		end
		Showcase.Status.Loaded = loaded
	end
end

function Showcase.build()
	if built then
		return
	end
	built = true
	folder = Instance.new("Folder")
	folder.Name = "Showcase"
	folder.Parent = workspace
	parked = Instance.new("Folder")
	parked.Name = "ShowcaseParked"
	parked.Parent = ServerStorage
	Showcase.Status.Total = #slots
	ocean()
	buildHub(folder)
	-- labels: a row title per category and a name per slot (labels stay in Workspace; they are cheap)
	local labels = Instance.new("Folder")
	labels.Name = "Labels"
	labels.Parent = folder
	local seenCategory = {}
	for _, slot in slots do
		local e = slot.Entry
		local near = slot.CFrame * CFrame.new(0, 24, -e.Size.Z / 2 - 10)
		label(labels, near, e.DisplayName, PrefabRegistry.CategoryNames[e.Category] or e.Category)
		if not seenCategory[e.Category] then
			seenCategory[e.Category] = true
			label(labels, slot.CFrame * CFrame.new(-e.Size.X / 2 - 70, 40, 0), string.upper(PrefabRegistry.CategoryNames[e.Category] or e.Category), "showcase row", true)
		end
	end
	task.spawn(stream)
	-- build everything in the background, nearest the hub first; admin teleports jump the queue (Showcase.ensure)
	local order = table.clone(slots)
	table.sort(order, function(a, b)
		return (a.CFrame.Position - hub.Position).Magnitude < (b.CFrame.Position - hub.Position).Magnitude
	end)
	for _, slot in order do
		buildSlot(slot)
		task.wait()
	end
	Showcase.Status.Ready = true
	print(`[Showcase] built {Showcase.Status.Built}/{Showcase.Status.Total} prefabs ({Showcase.Status.Failed} with errors)`)
end

-- A summary for the admin menu.
function Showcase.stats(): { [string]: any }
	local parts, lights = 0, 0
	if folder then
		for _, d in folder:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			elseif d:IsA("Light") then
				lights += 1
			end
		end
	end
	return {
		Total = Showcase.Status.Total,
		Built = Showcase.Status.Built,
		Loaded = Showcase.Status.Loaded,
		Failed = Showcase.Status.Failed,
		Ready = Showcase.Status.Ready,
		ShowcaseParts = parts,
		ShowcaseLights = lights,
	}
end

-- Per-slot info for the admin client: id -> { built }.
function Showcase.catalog(): { any }
	local out = {}
	for _, id in Showcase.order() do
		local s = byId[id]
		table.insert(out, { Id = id, PrefabId = s.Entry.Id, Fixed = s.Fixed, Label = s.Label, Built = s.Record ~= nil })
	end
	return out
end

return Showcase
