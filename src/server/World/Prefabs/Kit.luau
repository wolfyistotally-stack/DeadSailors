--!nonstrict
-- The prefab construction kit: every location is built through one of these so geometry, markers, terrain and meshes
-- follow the same rules.
--
--   * Prefab space: Y = 0 is the waterline (sea level), X/Z centred on the footprint, the main approach (dock, gate,
--     door) faces -Z. A builder writes everything in prefab space; the kit turns it into world space at build time.
--   * kit:at(cf) returns a kit whose local frame is offset by cf (modules build in their own frame).
--   * kit:into(name) returns a kit that parents into a new sub-Model (keeps the Explorer readable).
--   * Roles: geometry asks for a ROLE ("Wall", "Trim"...) and the kit's style (Styles.luau) supplies material + colour.
--   * Collision: solid parts collide; anything built with { detail = true } is visual only (no collision, no queries,
--     no shadow for small pieces). Players walk on simple boxes, never on detail.
--   * Markers: kit:marker(kind, cf, attrs) adds an invisible Attachment to the prefab's "Markers" part. Kinds:
--     Loot, Fuel, Valuable, Enemy, Boss, Merchant, Display, Dock, Board, Encounter, Sound, Interaction, Inspect.
--     They do nothing at runtime; the future loot / enemy / shop systems read them, and the admin menu draws them.
--   * Terrain: kit:terrainBall / Block / Cylinder / Wedge record operations; PrefabService stamps them in world space
--     (and can clear them again), so islands stay part of the prefab without living in the Model.
--   * Meshes: kit:mesh(asset, cf, opts) places an uploaded mesh asset from MeshLibrary (Blender kit or Boat Rivals).
local CollectionService = game:GetService("CollectionService")

local Styles = require(script.Parent.Styles)
local MeshLibrary = require(script.Parent.MeshLibrary)

local Kit = {}
Kit.__index = Kit

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a Roblox cylinder runs along X; this stands it on Y

export type Shared = {
	root: Model,
	origin: CFrame,
	rng: Random,
	terrain: { any },
	markers: BasePart,
	meshJobs: { () -> () },
	parts: number,
	lights: number,
}

function Kit.new(root: Model, origin: CFrame, seed: number?, style: any?)
	local markers = Instance.new("Part")
	markers.Name = "Markers"
	markers.Anchored = true
	markers.CanCollide = false
	markers.CanQuery = false
	markers.CanTouch = false
	markers.Transparency = 1
	markers.Size = Vector3.new(1, 1, 1)
	markers.CFrame = origin
	markers.Parent = root
	CollectionService:AddTag(markers, "PrefabMarkers")
	local shared: Shared = {
		root = root,
		origin = origin,
		rng = Random.new(seed or 1),
		terrain = {},
		markers = markers,
		meshJobs = {},
		parts = 0,
		lights = 0,
	}
	return setmetatable({ shared = shared, frame = CFrame.identity, parent = root, style = style or Styles.Weathered }, Kit)
end

local function derive(self, changes)
	local k = setmetatable({ shared = self.shared, frame = self.frame, parent = self.parent, style = self.style }, Kit)
	for key, v in changes do
		k[key] = v
	end
	return k
end

-- A kit whose local frame is offset by cf.
function Kit:at(cf: CFrame)
	return derive(self, { frame = self.frame * cf })
end

-- A kit parenting into a new sub-Model.
function Kit:into(name: string)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = self.parent
	return derive(self, { parent = m })
end

function Kit:styled(style)
	if type(style) == "string" then
		style = Styles.get(style)
	end
	return derive(self, { style = style })
end

function Kit:world(cf: CFrame): CFrame
	return self.shared.origin * self.frame * cf
end

function Kit:toPrefab(cf: CFrame): CFrame
	return self.frame * cf
end

-- Random helpers (deterministic per prefab seed).
function Kit:rand(a: number, b: number): number
	return self.shared.rng:NextNumber(a, b)
end
function Kit:int(a: number, b: number): number
	return self.shared.rng:NextInteger(a, b)
end
function Kit:chance(p: number): boolean
	return self.shared.rng:NextNumber() < p
end
function Kit:pick(list: { any }): any
	return list[self.shared.rng:NextInteger(1, #list)]
end

function Kit:swatch(role: any)
	if type(role) == "table" then
		return role
	end
	local sw = self.style[role]
	if type(sw) ~= "table" then
		sw = Styles.Base[role] or Styles.Base.Wall
	end
	return sw
end

function Kit:flag(name: string): any
	return self.style[name]
end

-- Geometry -------------------------------------------------------------------------------------------------------

local function finish(self, p: BasePart, size: Vector3, cf: CFrame, role: any, opt: any?)
	opt = opt or {}
	local sw = self:swatch(role)
	p.Anchored = true
	p.Size = size
	p.CFrame = self.shared.origin * self.frame * cf
	p.Color = opt.color or sw.Color
	p.Material = opt.material or sw.Material
	p.Transparency = opt.transparency or sw.Transparency or 0
	p.Reflectance = sw.Reflectance or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = opt.touch == true
	if opt.detail then
		p.CanCollide = false
		p.CanQuery = opt.query == true
		local m = math.max(size.X, size.Y, size.Z)
		p.CastShadow = opt.shadow ~= false and m > 2.5
	else
		p.CanCollide = opt.collide ~= false
		p.CanQuery = opt.query ~= false
		p.CastShadow = opt.shadow ~= false
	end
	if opt.invisible then
		p.Transparency = 1
		p.CastShadow = false
	end
	p.Name = opt.name or (type(role) == "string" and role) or "Part"
	p.Parent = opt.parent or self.parent
	self.shared.parts += 1
	return p
end

function Kit:box(size: Vector3, cf: CFrame, role: any, opt: any?): Part
	return finish(self, Instance.new("Part"), size, cf, role, opt)
end

function Kit:wedge(size: Vector3, cf: CFrame, role: any, opt: any?): WedgePart
	return finish(self, Instance.new("WedgePart"), size, cf, role, opt)
end

function Kit:cornerWedge(size: Vector3, cf: CFrame, role: any, opt: any?): CornerWedgePart
	return finish(self, Instance.new("CornerWedgePart"), size, cf, role, opt)
end

-- Cylinder along local X (Roblox convention).
function Kit:cyl(length: number, diameter: number, cf: CFrame, role: any, opt: any?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	return finish(self, p, Vector3.new(length, diameter, diameter), cf, role, opt)
end

-- Vertical cylinder standing on `base` (a point in the kit frame).
function Kit:post(base: Vector3, height: number, diameter: number, role: any, opt: any?): Part
	return self:cyl(height, diameter, CFrame.new(base + Vector3.new(0, height / 2, 0)) * UPRIGHT, role, opt)
end

function Kit:ball(diameter: number, pos: Vector3, role: any, opt: any?): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	return finish(self, p, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), role, opt)
end

-- A box spanning a -> b (centre line), w wide and h deep across it.
function Kit:beam(a: Vector3, b: Vector3, w: number, h: number, role: any, opt: any?): Part
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local up = if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return self:box(Vector3.new(w, h, len), CFrame.lookAt(mid, b, up), role, opt)
end

-- A round rod a -> b (ropes, pipes, spars).
function Kit:rod(a: Vector3, b: Vector3, diameter: number, role: any, opt: any?): Part
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	local up = if math.abs((b - a).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	return self:cyl(len, diameter, CFrame.lookAt(mid, b, up) * CFrame.Angles(0, math.rad(90), 0), role, opt)
end

-- Lights: a PointLight on a part. Shadows off unless asked (lights are the costliest thing in a prefab).
function Kit:light(part: BasePart, color: Color3, range: number, brightness: number, shadows: boolean?)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Shadows = shadows == true
	l.Parent = part
	self.shared.lights += 1
	return l
end

-- A lantern: iron cage, warm glow, one light. `hanging` adds a bracket arm toward -Z of cf.
function Kit:lantern(cf: CFrame, opt: any?)
	opt = opt or {}
	local color = opt.color or Color3.fromRGB(255, 196, 128)
	self:box(Vector3.new(0.9, 0.12, 0.9), cf * CFrame.new(0, 0.7, 0), "Iron", { detail = true })
	self:box(Vector3.new(0.9, 0.12, 0.9), cf * CFrame.new(0, -0.7, 0), "Iron", { detail = true })
	local glow = self:box(Vector3.new(0.6, 1.2, 0.6), cf, { Color = color, Material = Enum.Material.Neon }, { detail = true, name = "LanternGlow" })
	for _, x in { -0.4, 0.4 } do
		for _, z in { -0.4, 0.4 } do
			self:box(Vector3.new(0.1, 1.4, 0.1), cf * CFrame.new(x, 0, z), "Iron", { detail = true })
		end
	end
	if opt.light ~= false then
		self:light(glow, color, opt.range or 18, opt.brightness or 1.1, opt.shadows)
	end
	return glow
end

-- Climbable ladder (LadderController): rails and rungs for looks, plus a non-colliding climb volume tagged "Ladder"
-- whose X axis points INTO the wall (ClimbInward = +X in the volume's space). `base` is the foot of the rung line.
function Kit:ladder(base: Vector3, height: number, inward: Vector3, opt: any?)
	opt = opt or {}
	inward = Vector3.new(inward.X, 0, inward.Z).Unit
	local right = inward:Cross(Vector3.yAxis).Unit
	local cf = CFrame.fromMatrix(base + Vector3.new(0, height / 2, 0), inward, Vector3.yAxis, -right)
	local vol = self:box(Vector3.new(0.3, height, 1.6), cf, "Iron", { invisible = true, collide = false, query = false, name = "LadderVolume" })
	vol:SetAttribute("ClimbInward", Vector3.new(1, 0, 0))
	CollectionService:AddTag(vol, "Ladder")
	local role = opt.role or "Trim"
	for _, side in { -0.8, 0.8 } do
		self:box(Vector3.new(0.22, height + 0.6, 0.22), cf * CFrame.new(0, 0.3, side), role, { detail = true })
	end
	for y = -height / 2 + 0.6, height / 2 - 0.2, 1.1 do
		self:box(Vector3.new(0.16, 0.16, 1.6), cf * CFrame.new(0, y, 0), role, { detail = true })
	end
	return vol
end

-- Straight stair: `base` = bottom step's front-centre, rising along `dir` (horizontal) to `rise` studs.
function Kit:stairs(base: Vector3, dir: Vector3, rise: number, width: number, role: any, opt: any?)
	opt = opt or {}
	dir = Vector3.new(dir.X, 0, dir.Z).Unit
	local stepH = opt.stepHeight or 1
	local tread = opt.tread or 1.4
	local n = math.max(1, math.ceil(rise / stepH))
	stepH = rise / n
	local frame = CFrame.lookAt(base, base + dir)
	for i = 1, n do
		local h = stepH * i
		self:box(Vector3.new(width, stepH, tread), frame * CFrame.new(0, h - stepH / 2, -(i - 0.5) * tread), role, { name = "Step" })
	end
	if opt.stringers ~= false then
		local len = math.sqrt((n * tread) ^ 2 + rise ^ 2)
		local ang = math.atan2(rise, n * tread)
		for _, x in { -width / 2 - 0.2, width / 2 + 0.2 } do
			self:box(Vector3.new(0.4, 0.8, len), frame * CFrame.new(x, rise / 2, -n * tread / 2) * CFrame.Angles(ang, 0, 0), opt.stringerRole or "Trim", { detail = true })
		end
	end
	return n * tread
end

-- A signboard with painted serif text on its -Z face.
function Kit:sign(text: string, cf: CFrame, size: Vector2, opt: any?)
	opt = opt or {}
	local board = self:box(Vector3.new(size.X, size.Y, 0.3), cf, opt.role or "Sign", { detail = true, name = "Sign", query = true })
	local gui = Instance.new("SurfaceGui")
	gui.Face = opt.face or Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.MaxDistance = opt.maxDistance or 260
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = opt.font or Enum.Font.Merriweather
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = opt.textColor or Color3.fromRGB(232, 214, 170)
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.06, 0)
	pad.PaddingRight = UDim.new(0.06, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = label
	if opt.back then
		local g2 = gui:Clone()
		g2.Face = Enum.NormalId.Back
		g2.Parent = board
	end
	return board
end

-- Particle effect anchored at a point (smoke columns, ghost fog, embers). Keep rates low: prefabs repeat.
function Kit:emitter(pos: Vector3, props: { [string]: any }, size: Vector3?)
	local p = self:box(size or Vector3.new(1, 1, 1), CFrame.new(pos), "Iron", { invisible = true, collide = false, query = false, name = "Emitter" })
	local e = Instance.new("ParticleEmitter")
	-- the default emitter texture is a sparkle star; smoke, mist and plumes want Roblox's soft smoke puff
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = p
	return e
end

-- Markers -----------------------------------------------------------------------------------------------------------

function Kit:marker(kind: string, cf: CFrame | Vector3, attrs: { [string]: any }?)
	if typeof(cf) == "Vector3" then
		cf = CFrame.new(cf)
	end
	local a = Instance.new("Attachment")
	a.Name = kind
	a.CFrame = self.frame * (cf :: CFrame)
	a:SetAttribute("MarkerType", kind)
	for k, v in attrs or {} do
		a:SetAttribute(k, v)
	end
	a.Parent = self.shared.markers
	return a
end

-- Scatter `count` markers of a kind over a floor rectangle (centre cf, half extents), at floor height + 0.5.
function Kit:markerGrid(kind: string, cf: CFrame, halfX: number, halfZ: number, count: number, attrs: any?)
	for i = 1, count do
		local x = self:rand(-halfX, halfX)
		local z = self:rand(-halfZ, halfZ)
		self:marker(kind, cf * CFrame.new(x, 0.5, z), attrs)
	end
end

-- Terrain (recorded; stamped by PrefabService in world space) ------------------------------------------------------

local function mat(m: any): Enum.Material
	if typeof(m) == "EnumItem" then
		return m
	end
	return (Enum.Material :: any)[m]
end

function Kit:terrainBall(pos: Vector3, radius: number, material: any)
	table.insert(self.shared.terrain, { Kind = "Ball", CFrame = self.frame * CFrame.new(pos), Radius = radius, Material = mat(material) })
end
function Kit:terrainBlock(cf: CFrame, size: Vector3, material: any)
	table.insert(self.shared.terrain, { Kind = "Block", CFrame = self.frame * cf, Size = size, Material = mat(material) })
end
-- Vertical cylinder from y0 to y1 at (x, z).
function Kit:terrainCylinder(x: number, z: number, y0: number, y1: number, radius: number, material: any)
	table.insert(self.shared.terrain, {
		Kind = "Cylinder",
		CFrame = self.frame * CFrame.new(x, (y0 + y1) / 2, z),
		Height = y1 - y0,
		Radius = radius,
		Material = mat(material),
	})
end
function Kit:terrainWedge(cf: CFrame, size: Vector3, material: any)
	table.insert(self.shared.terrain, { Kind = "Wedge", CFrame = self.frame * cf, Size = size, Material = mat(material) })
end

-- Meshes ----------------------------------------------------------------------------------------------------------

-- Places an uploaded mesh asset (MeshLibrary). opts: scale, color, material, collide ("Box" | "Hull" | "Precise"),
-- pieceColors { [pieceName]: Color3 }, transparency, shadow. Fetching yields, so meshes are placed after the parts.
function Kit:mesh(asset: string, cf: CFrame, opts: any?): Model?
	local world = self.shared.origin * self.frame * cf
	local parent = self.parent
	local m = MeshLibrary.place(asset, parent, world, opts)
	return m
end

function Kit:hasMesh(asset: string): boolean
	return MeshLibrary.has(asset)
end

Kit.UPRIGHT = UPRIGHT
return Kit
