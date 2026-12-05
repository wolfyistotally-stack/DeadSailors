--!strict
-- Client presentation of every ship (tag "Ship"): the Blender mesh, effects, animation and audio.
--
--   * Visual: MeshParts from ShipMeshBuilder welded (legacy Weld, so moving pieces can animate through C0) to the
--     server's Root. When the mesh is in place the server colliders are hidden locally (LocalTransparencyModifier).
--   * Effects (adapted from Boat Rivals BoatVisuals.buildWake): funnel smoke scaled by the engine, stern foam, bow
--     spray and flat wake ribbons scaled by speed, a flickering firebox glow, the mast lamp.
--   * Animation: the propeller spins with the engine, the helm wheel turns with the rudder.
--   * Audio (Boat Rivals EngineAudio mix, re-voiced for steam): bow-wash rumble + a low engine thrum whose RPM follows
--     speed through a lagging spring + steam chuffs; whistle on the captain's horn; ship's bell on telegraph orders.
--   * Dashboard: a SurfaceGui on the wheelhouse console (speed, telegraph, heading, fuel), Dead Rails-style diegetic.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)
local ShipMeshBuilder = require(script.Parent.ShipMeshBuilder)

local ShipVisuals = {}

local SOUNDS = {
	Rumble = "rbxassetid://9112750448", -- Boat Rivals EngineAudio: bow wash, slow trolling (ProSoundEffects)
	Thrum = "rbxassetid://9112886237", -- Boat Rivals EngineAudio DriveHeavy, pitched down into a steam engine's beat
	Chuff = "rbxassetid://9120247081", -- Train Chugs 1 (ProSoundEffects)
	Whistle = "rbxassetid://9119628070", -- Steam Train Whistle Single Blows Airy 2 (ProSoundEffects)
	Bell = "rbxassetid://9113416044", -- Boat Rivals ship's bell
}
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local SPRAY_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local FOAM_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

type Visual = {
	model: Model,
	root: BasePart,
	def: ShipDefinitions.ShipDefinition,
	folder: Folder,
	pieces: { [string]: MeshPart },
	welds: { [string]: Weld },
	centers: { [string]: Vector3 },
	rotations: { [string]: CFrame },
	smoke: ParticleEmitter?,
	foam: ParticleEmitter?,
	spray: { ParticleEmitter },
	wake: { Trail },
	fireLight: PointLight?,
	rumble: Sound?,
	thrum: Sound?,
	chuff: Sound?,
	rpm: number,
	propAngle: number,
	lastTelegraph: number,
	dashboard: { [string]: TextLabel },
	meshReady: boolean,
}

local visuals: { [Model]: Visual } = {}

local function anchor(root: BasePart, name: string): Attachment?
	return root:FindFirstChild(name) :: Attachment?
end

local function sound(parent: Instance, id: string, volume: number, looped: boolean, rolloff: number?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.Looped = looped
	s.RollOffMaxDistance = rolloff or 220
	s.RollOffMinDistance = 12
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.Parent = parent
	return s
end

local function setColliderVisibility(v: Visual, hidden: boolean)
	local colliders = v.model:FindFirstChild("Colliders")
	if not colliders then
		return
	end
	for _, p in colliders:GetDescendants() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = if hidden and not Config.Debug.ShowColliders then 1 else 0
		end
	end
end

-- Visual mesh -------------------------------------------------------------------------------------------------------
local function buildMesh(v: Visual)
	local meshModule = v.def.MeshModule
	local pieces = require(meshModule) :: { ShipMeshBuilder.Piece }
	local built = ShipMeshBuilder.build(v.def.Id, pieces, meshModule.Parent and meshModule.Parent:FindFirstChild("MeshData"))
	if not built or not v.model.Parent then
		warn("[ShipVisuals] mesh unavailable, showing collider fallback for", v.model.Name)
		return
	end
	for _, b in built do
		local weld = Instance.new("Weld")
		weld.Part0 = v.root
		weld.Part1 = b.Part
		weld.C0 = CFrame.new(b.Center) * b.Rotation
		weld.Parent = b.Part
		b.Part.CFrame = v.root.CFrame * weld.C0
		b.Part.Parent = v.folder
		v.welds[b.Name] = weld
		v.pieces[b.Name] = b.Part
		v.centers[b.Name] = b.Center
		v.rotations[b.Name] = b.Rotation
	end
	v.meshReady = true
	setColliderVisibility(v, true)
end

-- Effects ----------------------------------------------------------------------------------------------------------
local function buildEffects(v: Visual)
	local root = v.root
	local outlet = anchor(root, "SmokeOutlet")
	if outlet then
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "FunnelSmoke"
		smoke.Texture = SMOKE_TEXTURE
		smoke.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(42, 40, 40)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(88, 86, 86)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 152)),
		})
		smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.6), NumberSequenceKeypoint.new(0.5, 7), NumberSequenceKeypoint.new(1, 12) })
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1) })
		smoke.Lifetime = NumberRange.new(4, 6.5)
		smoke.Speed = NumberRange.new(6, 9)
		smoke.SpreadAngle = Vector2.new(8, 8)
		smoke.Acceleration = Vector3.new(0.6, 1.2, 0.4)
		smoke.Drag = 0.6
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-20, 20)
		smoke.LightInfluence = 0.9
		smoke.EmissionDirection = Enum.NormalId.Top
		smoke.Rate = 2
		smoke.Parent = outlet
		v.smoke = smoke
	end
	local stern = anchor(root, "SternFoam")
	if stern then
		local at = Instance.new("Attachment")
		at.Name = "FoamEmitter"
		at.CFrame = stern.CFrame * CFrame.Angles(math.pi / 2, 0, 0)
		at.Parent = root
		local foam = Instance.new("ParticleEmitter")
		foam.Texture = FOAM_TEXTURE
		foam.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		foam.EmissionDirection = Enum.NormalId.Front
		foam.Color = ColorSequence.new(Color3.fromRGB(232, 244, 246))
		foam.LightEmission = 0.15
		foam.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 11) })
		foam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
		foam.Lifetime = NumberRange.new(1.2, 1.8)
		foam.Speed = NumberRange.new(0.05)
		foam.Rotation = NumberRange.new(0, 360)
		foam.RotSpeed = NumberRange.new(-25, 25)
		foam.Rate = 0
		foam.Parent = at
		v.foam = foam
	end
	for _, name in { "BowSprayPort", "BowSprayStarboard" } do
		local a = anchor(root, name)
		if a then
			local side = if name == "BowSprayPort" then -1 else 1
			local dir = Vector3.new(side, 0.6, 0.35).Unit
			local at = Instance.new("Attachment")
			at.Name = name .. "Emitter"
			at.CFrame = CFrame.lookAt(a.Position, a.Position + dir)
			at.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPRAY_TEXTURE
			e.EmissionDirection = Enum.NormalId.Front
			e.Color = ColorSequence.new(Color3.new(1, 1, 1))
			e.LightEmission = 0.25
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 2.2) })
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.4, 0.7)
			e.Speed = NumberRange.new(10, 16)
			e.SpreadAngle = Vector2.new(18, 14)
			e.Acceleration = Vector3.new(0, -50, 0)
			e.Drag = 1.5
			e.Rate = 0
			e.Parent = at
			table.insert(v.spray, e)
		end
	end
	local port, star = anchor(root, "WakePort"), anchor(root, "WakeStarboard")
	if port and star then
		local function ribbon(x0: number, x1: number, opacity: number, spread: number, lifetime: number): Trail
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(x0, 0.1, port.Position.Z)
			a0.Parent = root
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(x1, 0.1, port.Position.Z)
			a1.Parent = root
			local trail = Instance.new("Trail")
			trail.Attachment0 = a0
			trail.Attachment1 = a1
			trail.FaceCamera = false
			trail.Color = ColorSequence.new(Color3.fromRGB(236, 246, 248))
			trail.LightEmission = 0.15
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - opacity),
				NumberSequenceKeypoint.new(0.5, 1 - opacity * 0.5),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, spread) })
			trail.Lifetime = lifetime
			trail.MinLength = 0.5
			trail.Enabled = false
			trail.Parent = root
			return trail
		end
		local px, sx = port.Position.X, star.Position.X
		v.wake = {
			ribbon(px * 0.8, sx * 0.8, 0.3, 2.4, 3.5),
			ribbon(px - 1.2, px, 0.7, 1.8, 2.8),
			ribbon(sx, sx + 1.2, 0.7, 1.8, 2.8),
		}
	end
	local mouth = anchor(root, "FurnaceMouth")
	if mouth then
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 140, 60)
		light.Range = 14
		light.Brightness = 1.6
		light.Shadows = false
		light.Parent = mouth
		v.fireLight = light
	end
	local lampAt = Instance.new("Attachment")
	lampAt.Name = "MastLamp"
	lampAt.Position = Vector3.new(0, 29.7, 1.6)
	lampAt.Parent = root
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 214, 150)
	lamp.Range = 16
	lamp.Brightness = 0.8
	lamp.Parent = lampAt
end

local function buildAudio(v: Visual)
	local engine = anchor(v.root, "EngineRoom") or v.root
	v.rumble = sound(engine, SOUNDS.Rumble, 0.25, true, 260)
	v.thrum = sound(engine, SOUNDS.Thrum, 0.08, true, 200)
	v.chuff = sound(engine, SOUNDS.Chuff, 0.0, true, 180)
	for _, s in { v.rumble, v.thrum, v.chuff } do
		(s :: Sound):Play()
	end
end

-- Dashboard (diegetic gauges on the console) -------------------------------------------------------------------------
local function buildDashboard(v: Visual)
	local cf = v.def.Layout.Anchors.Dashboard
	if not cf then
		return
	end
	local panel = Instance.new("Part")
	panel.Name = "Dashboard"
	panel.Size = Vector3.new(6.2, 1.5, 0.05)
	panel.Transparency = 1
	panel.CanCollide = false
	panel.CanQuery = false
	panel.CanTouch = false
	panel.Massless = true
	panel.CFrame = v.root.CFrame * cf
	local weld = Instance.new("Weld")
	weld.Part0 = v.root
	weld.Part1 = panel
	weld.C0 = cf
	weld.Parent = panel
	panel.Parent = v.folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.2
	gui.Brightness = 1.4
	gui.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 12)
	layout.Parent = gui
	local function gauge(key: string, title: string)
		local frame = Instance.new("Frame")
		frame.Size = UDim2.new(0, 80, 0, 74)
		frame.BackgroundColor3 = Color3.fromRGB(232, 224, 200)
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(176, 136, 62)
		stroke.Thickness = 4
		stroke.Parent = frame
		local value = Instance.new("TextLabel")
		value.BackgroundTransparency = 1
		value.Size = UDim2.new(1, -8, 0.62, 0)
		value.Position = UDim2.new(0, 4, 0, 4)
		value.Font = Enum.Font.Merriweather
		value.TextScaled = true
		value.TextColor3 = Color3.fromRGB(32, 28, 24)
		value.Text = "-"
		value.Parent = frame
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.new(1, 0, 0.3, 0)
		label.Position = UDim2.new(0, 0, 0.68, 0)
		label.Font = Enum.Font.GothamBold
		label.TextScaled = true
		label.TextColor3 = Color3.fromRGB(96, 70, 40)
		label.Text = title
		label.Parent = frame
		frame.Parent = gui
		v.dashboard[key] = value
	end
	gauge("Speed", "KNOTS")
	gauge("Telegraph", "ENGINE")
	gauge("Heading", "HEADING")
	gauge("Fuel", "FUEL")
end

-- Painted name on both bows and across the transom (the reference's "TUG").
local NAME_COLOR = Color3.fromRGB(226, 218, 196)
local LETTER_HEIGHT = 1.9
local LETTER_ADVANCE = 1.32

local function letterPart(v: Visual, name: string, size: Vector2, local_: CFrame, text: string): Part
	local board = Instance.new("Part")
	board.Name = name
	board.Size = Vector3.new(size.X, size.Y, 0.05)
	board.Transparency = 1
	board.CanCollide = false
	board.CanQuery = false
	board.CanTouch = false
	board.Massless = true
	board.CFrame = v.root.CFrame * local_
	local weld = Instance.new("Weld")
	weld.Part0 = v.root
	weld.Part1 = board
	weld.C0 = local_
	weld.Parent = board
	board.Parent = v.folder
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 48
	gui.LightInfluence = 1
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.Merriweather
	label.TextScaled = true
	label.TextColor3 = NAME_COLOR
	label.TextTransparency = 0.1
	label.Text = text
	label.Parent = gui
	return board
end

-- Bow name: one letter per slot along the hull-surface line the Blender build exports (NameLine01..), so the
-- lettering hugs the curved, flared bow. The port side mirrors the starboard line.
local function buildBowName(v: Visual, name: string)
	local anchors = v.def.Layout.Anchors
	local line: { CFrame } = {}
	for i = 1, 99 do
		local cf = anchors[string.format("NameLine%02d", i)]
		if not cf then
			break
		end
		table.insert(line, cf)
	end
	if #line < 2 then
		return
	end
	-- cumulative arc length along the line
	local arc = { 0 }
	for i = 2, #line do
		arc[i] = arc[i - 1] + (line[i].Position - line[i - 1].Position).Magnitude
	end
	local total = arc[#line]
	local function frameAt(s: number): CFrame
		s = math.clamp(s, 0, total)
		for i = 2, #line do
			if arc[i] >= s then
				local t = (s - arc[i - 1]) / math.max(arc[i] - arc[i - 1], 1e-6)
				return line[i - 1]:Lerp(line[i], t)
			end
		end
		return line[#line]
	end
	local letters = utf8.len(name) or #name
	local width = letters * LETTER_ADVANCE
	local start = math.max(0, total * 0.5 - width / 2)
	local mid = frameAt(total * 0.5)
	local tangent = (frameAt(total * 0.5 + 0.5).Position - frameAt(total * 0.5 - 0.5).Position).Unit
	for _, side in { 1, -1 } do
		local mirror = Vector3.new(side, 1, 1)
		-- The reader faces -look, so their right is (-look) x up; letters advance that way along the line.
		local readerRight = (-(mid.LookVector * mirror)):Cross(Vector3.yAxis)
		local forward = (tangent * mirror):Dot(readerRight) > 0
		for k = 1, letters do
			local char = string.sub(name, utf8.offset(name, k) or k, (utf8.offset(name, k + 1) or (k + 1)) - 1)
			if char == " " then
				continue
			end
			local along = if forward then (k - 0.5) * LETTER_ADVANCE else width - (k - 0.5) * LETTER_ADVANCE
			local f = frameAt(start + along)
			local pos, look = f.Position * mirror, f.LookVector * mirror
			local cf = CFrame.lookAt(pos, pos + look)
			letterPart(v, "NameLetter", Vector2.new(LETTER_ADVANCE * 1.05, LETTER_HEIGHT), cf, char)
		end
	end
end

local function buildNameBoards(v: Visual)
	local name = string.upper((v.model:GetAttribute("ShipName") :: string?) or v.model.Name)
	local stern = v.def.Layout.Anchors.NameStern
	if stern then
		letterPart(v, "NameStern", Vector2.new(8, 1.5), stern, name)
	end
	buildBowName(v, name)
end

-- Per-frame update -------------------------------------------------------------------------------------------------
local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

local function headingDegrees(cf: CFrame): number
	local look = cf.LookVector
	-- North is -Z in Dead Sailors' sea (the voyage heads "north").
	local deg = math.deg(math.atan2(look.X, -look.Z))
	return (deg + 360) % 360
end

local function updateVisual(v: Visual, dt: number, camPos: Vector3)
	local model = v.model
	local h = v.def.Handling
	local speed = (model:GetAttribute("Speed") :: number?) or 0
	local engine = (model:GetAttribute("Engine") :: number?) or 0
	local rudder = (model:GetAttribute("Rudder") :: number?) or 0
	local speedFrac = math.clamp(math.abs(speed) / h.MaxForwardSpeed, 0, 1)
	local near = (v.root.Position - camPos).Magnitude < 600

	-- Engine RPM spring (Boat Rivals EngineAudio): rises faster than it falls.
	local rpmTarget = math.clamp(math.abs(engine) * 0.85 + speedFrac * 0.15, 0, 1)
	local rate = if rpmTarget > v.rpm then 0.9 else 0.5
	v.rpm += math.clamp(rpmTarget - v.rpm, -rate * dt, rate * dt)

	if v.smoke then
		v.smoke.Rate = if near then 2 + 12 * v.rpm else 0
	end
	if v.foam then
		v.foam.Rate = if near and speedFrac > 0.08 then 6 + 22 * speedFrac else 0
	end
	for _, e in v.spray do
		e.Rate = if near and speed > 6 then 20 * speedFrac else 0
	end
	for _, t in v.wake do
		t.Enabled = speed > 3
	end
	if v.fireLight then
		v.fireLight.Brightness = 1.2 + v.rpm * 0.8 + math.noise(os.clock() * 3, 0.5) * 0.5
	end

	if v.meshReady then
		local prop = v.welds.Propeller
		if prop then
			v.propAngle = (v.propAngle + engine * dt * 9) % (math.pi * 2)
			prop.C0 = CFrame.new(v.centers.Propeller) * v.rotations.Propeller * CFrame.Angles(0, 0, v.propAngle)
		end
		local wheel = v.welds.HelmWheel
		if wheel then
			wheel.C0 = CFrame.new(v.centers.HelmWheel) * v.rotations.HelmWheel * CFrame.Angles(0, 0, -rudder * math.pi * 1.5)
		end
	end

	if v.rumble and v.thrum and v.chuff then
		v.rumble.Volume = 0.22 + 0.25 * speedFrac
		v.rumble.PlaybackSpeed = 0.8 + 0.25 * speedFrac
		v.thrum.Volume = 0.05 + 0.2 * v.rpm
		v.thrum.PlaybackSpeed = 0.42 + 0.3 * v.rpm
		v.chuff.Volume = 0.35 * v.rpm
		v.chuff.PlaybackSpeed = 0.7 + 0.6 * v.rpm
	end

	local dash = v.dashboard
	if dash.Speed then
		dash.Speed.Text = string.format("%d", math.round(math.abs(speed) * ShipDefinitions.KnotsPerStudPerSecond))
		local telegraph = (model:GetAttribute("Telegraph") :: number?) or ShipDefinitions.TelegraphStopIndex
		local order = ShipDefinitions.Telegraph[telegraph]
		dash.Telegraph.Text = if order then (string.gsub(order.Name, " ", "\n")) else "-"
		local hdg = headingDegrees(v.root.CFrame)
		dash.Heading.Text = string.format("%03d", math.round(hdg) % 360) .. "\n" .. COMPASS[math.round(hdg / 45) % 8 + 1]
		local fuel = (model:GetAttribute("Fuel") :: number?) or 0
		dash.Fuel.Text = string.format("%d%%", math.round(fuel / Config.Fuel.Capacity * 100))
	end
end

-- Lifecycle --------------------------------------------------------------------------------------------------------
local function add(model: Instance)
	if not model:IsA("Model") or visuals[model] then
		return
	end
	local root = model:WaitForChild("Root", 10) :: BasePart?
	if not root then
		return
	end
	local ok, def = pcall(ShipDefinitions.get, model:GetAttribute("ShipId") :: string?)
	if not ok then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Visual"
	folder.Parent = model
	local v: Visual = {
		model = model,
		root = root,
		def = def,
		folder = folder,
		pieces = {},
		welds = {},
		centers = {},
		rotations = {},
		smoke = nil,
		foam = nil,
		spray = {},
		wake = {},
		fireLight = nil,
		rumble = nil,
		thrum = nil,
		chuff = nil,
		rpm = 0,
		propAngle = 0,
		lastTelegraph = (model:GetAttribute("Telegraph") :: number?) or ShipDefinitions.TelegraphStopIndex,
		dashboard = {},
		meshReady = false,
	}
	visuals[model] = v
	-- Colliders stream in after the model: hide late arrivals too once the mesh is up.
	local colliders = model:WaitForChild("Colliders", 10)
	if colliders then
		colliders.DescendantAdded:Connect(function(d)
			if v.meshReady and d:IsA("BasePart") and not Config.Debug.ShowColliders then
				d.LocalTransparencyModifier = 1
			end
		end)
	end
	buildEffects(v)
	buildAudio(v)
	buildDashboard(v)
	buildNameBoards(v)
	task.spawn(buildMesh, v)
end

local function remove(model: Instance)
	local v = visuals[model :: Model]
	if v then
		visuals[model :: Model] = nil
		v.folder:Destroy()
	end
end

local function onShipFx(model: Model, kind: string, arg: any)
	local v = visuals[model]
	if not v then
		return
	end
	if kind == "Horn" then
		local at = anchor(v.root, "Whistle") or v.root
		local s = sound(at, SOUNDS.Whistle, 1.2, false, 900)
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		if v.smoke and at:IsA("Attachment") then
			local puff = v.smoke:Clone()
			puff.Color = ColorSequence.new(Color3.fromRGB(236, 236, 236))
			puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 3.5) })
			puff.Lifetime = NumberRange.new(1.2, 1.8)
			puff.Speed = NumberRange.new(10, 14)
			puff.Rate = 0
			puff.Parent = at
			puff:Emit(30)
			task.delay(3, function()
				puff:Destroy()
			end)
		end
	elseif kind == "Telegraph" then
		local helm = anchor(v.root, "HelmWheel") or v.root
		local s = sound(helm, SOUNDS.Bell, 0.7, false, 120)
		s.PlaybackSpeed = if typeof(arg) == "number" and arg > ShipDefinitions.TelegraphStopIndex then 1.05 else 0.95
		s:Play()
		s.Ended:Once(function()
			s:Destroy()
		end)
		if v.smoke and typeof(arg) == "number" and arg > v.lastTelegraph then
			v.smoke:Emit(10)
		end
		if typeof(arg) == "number" then
			v.lastTelegraph = arg
		end
	end
end

function ShipVisuals.getVisual(model: Model)
	return visuals[model]
end

function ShipVisuals.start()
	CollectionService:GetInstanceAddedSignal("Ship"):Connect(function(m)
		task.spawn(add, m)
	end)
	CollectionService:GetInstanceRemovedSignal("Ship"):Connect(remove)
	for _, m in CollectionService:GetTagged("Ship") do
		task.spawn(add, m)
	end
	Remotes.get("ShipFX").OnClientEvent:Connect(onShipFx)
	RunService.RenderStepped:Connect(function(dt)
		local cam = Workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		for model, v in visuals do
			if model.Parent then
				updateVisual(v, dt, camPos)
			else
				remove(model)
			end
		end
	end)
end

return ShipVisuals
