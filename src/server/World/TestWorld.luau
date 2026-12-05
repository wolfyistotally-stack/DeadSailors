--!strict
-- Phase 1 development sea: a terrain ocean, a small island with a timber dock, marker buoys for handling tests, and the
-- maritime lighting. Built from code (idempotent: skipped when Workspace.DevWorld exists, e.g. saved in the place), so a
-- fresh Rojo-synced place is playable at once. Phase 2 replaces this with the harbor city; Phase 3 with the route.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local TestWorld = {}

TestWorld.IslandCenter = Vector3.new(240, 0, -520)
TestWorld.IslandRadius = 95
TestWorld.DockStart = Vector3.new(165, 0, -480) -- shore end
TestWorld.DockDirection = Vector3.new(-1, 0, 0.35).Unit
TestWorld.DockLength = 70
TestWorld.DockWidth = 12
TestWorld.DockHeight = 4.2

local WOOD = Color3.fromRGB(118, 86, 58)
local WOOD_DARK = Color3.fromRGB(72, 52, 36)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function TestWorld.applyLighting()
	-- Lighting.Technology (Future) is set in default.project.json: scripts cannot write it.
	Lighting.ClockTime = 16.6
	Lighting.GeographicLatitude = 38
	Lighting.Brightness = 2.4
	Lighting.Ambient = Color3.fromRGB(58, 62, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(112, 118, 128)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = 0.25
	Lighting.ExposureCompensation = 0.1
	for _, child in Lighting:GetChildren() do
		if child:IsA("PostEffect") or child:IsA("Atmosphere") or child:IsA("Sky") then
			child:Destroy()
		end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density = 0.34
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(186, 198, 206)
	atmosphere.Decay = Color3.fromRGB(96, 112, 124)
	atmosphere.Glare = 0.35
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting
	local sky = Instance.new("Sky")
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.StarCount = 1500
	sky.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "Grade"
	grade.Brightness = 0.01
	grade.Contrast = 0.12
	grade.Saturation = -0.08
	grade.TintColor = Color3.fromRGB(255, 246, 236)
	grade.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.45
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.06
	rays.Spread = 0.6
	rays.Parent = Lighting
	local terrain = workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(24, 66, 78)
	terrain.WaterTransparency = 0.35
	terrain.WaterReflectance = 0.55
	terrain.WaterWaveSize = 0.18
	terrain.WaterWaveSpeed = 9
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.5
	clouds.Color = Color3.fromRGB(230, 232, 236)
	clouds.Parent = terrain
end

local function buildOcean()
	local terrain = workspace.Terrain
	local half = Config.World.OceanHalfSize
	local depth = Config.World.OceanDepth
	-- Fill in strips so no single call is huge (and the server never stalls for long).
	local strip = 512
	for x = -half, half - strip, strip do
		local center = Vector3.new(x + strip / 2, Config.SeaLevel - depth / 2, 0)
		terrain:FillBlock(CFrame.new(center), Vector3.new(strip, depth, half * 2), Enum.Material.Water)
		terrain:FillBlock(CFrame.new(center.X, Config.SeaLevel - depth - 4, 0), Vector3.new(strip, 8, half * 2), Enum.Material.Sand)
		task.wait()
	end
end

local function buildIsland(folder: Folder)
	local terrain = workspace.Terrain
	local c = TestWorld.IslandCenter
	local r = TestWorld.IslandRadius
	-- Sand shelf rising from the seabed to a beach, a grassy crown, and rocks on the seaward side.
	-- The underwater shelf stays 8+ studs deep (a hull draws ~4) so ships only ground right at the beach.
	terrain:FillCylinder(CFrame.new(c.X, Config.SeaLevel - 20, c.Z), 24, r * 1.12, Enum.Material.Sand)
	-- A graded beach (about one stud of rise per three of run) so swimmers wade out instead of hitting a sand wall.
	for k = 0, 9 do
		local top = Config.SeaLevel - 6 + k
		local radius = r * (1.06 - 0.03 * k)
		local bottom = Config.SeaLevel - 20
		terrain:FillCylinder(CFrame.new(c.X, (top + bottom) / 2, c.Z), top - bottom, radius, Enum.Material.Sand)
	end
	terrain:FillBall(c + Vector3.new(10, -r * 0.62, 6), r * 0.95, Enum.Material.Grass)
	terrain:FillBall(c + Vector3.new(-30, -r * 0.45, 30), r * 0.7, Enum.Material.LeafyGrass)
	terrain:FillBall(c + Vector3.new(55, -12, -40), 26, Enum.Material.Rock)
	terrain:FillBall(c + Vector3.new(70, -4, -10), 16, Enum.Material.Basalt)
	terrain:FillBall(c + Vector3.new(-60, -6, -55), 14, Enum.Material.Rock)
	-- A sandy path down to the dock.
	terrain:FillBlock(CFrame.new(c.X - 70, 1.0, c.Z + 30) * CFrame.Angles(0, math.rad(-20), 0), Vector3.new(50, 4, 14), Enum.Material.Sand)

	-- Trees: crooked trunks with dark canopies (moody, not tropical).
	local rng = Random.new(7)
	for i = 1, 9 do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(0, r * 0.55)
		local base = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		local params = RaycastParams.new()
		params.IgnoreWater = true
		local rayResult = workspace:Raycast(base + Vector3.new(0, 80, 0), Vector3.new(0, -160, 0), params)
		local y = if rayResult then rayResult.Position.Y else 4
		local h = rng:NextNumber(12, 20)
		local lean = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-8, 8)))
		local trunkCf = CFrame.new(base.X, y + h / 2 - 0.5, base.Z) * lean
		part(folder, "Trunk", Vector3.new(h, 1.6, 1.6), trunkCf * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 54, 42), Enum.Material.Wood, Enum.PartType.Cylinder)
		local top = (trunkCf * CFrame.new(0, h / 2, 0)).Position
		for k = 1, 3 do
			local s = rng:NextNumber(7, 11)
			part(folder, "Canopy", Vector3.new(s, s * 0.8, s), CFrame.new(top + Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(-1, 2), rng:NextNumber(-2.5, 2.5))),
				Color3.fromRGB(46 + k * 6, 70 + k * 6, 48), Enum.Material.LeafyGrass, Enum.PartType.Ball)
		end
	end
end

local function buildDock(folder: Folder)
	local dir = TestWorld.DockDirection
	local right = dir:Cross(Vector3.yAxis).Unit
	local start = TestWorld.DockStart
	local length, width, height = TestWorld.DockLength, TestWorld.DockWidth, TestWorld.DockHeight
	local frame = CFrame.lookAt(start, start + dir)
	local dock = Instance.new("Model")
	dock.Name = "Dock"
	dock.Parent = folder
	-- deck planks across the dock
	local plank = 2
	for i = 0, length / plank - 1 do
		local cf = frame * CFrame.new(0, height - 0.3, -(i + 0.5) * plank)
		local p = part(dock, "Plank", Vector3.new(width, 0.6, plank - 0.12), cf, WOOD:Lerp(WOOD_DARK, (i % 3) * 0.12), Enum.Material.WoodPlanks)
		p.CanCollide = false
	end
	-- one collider under the planks (smooth walking)
	part(dock, "DockFloor", Vector3.new(width, 0.6, length), frame * CFrame.new(0, height - 0.3, -length / 2), WOOD, Enum.Material.WoodPlanks).Transparency = 1
	-- stringers, piles and bollards
	for _, side in { -1, 1 } do
		part(dock, "Stringer", Vector3.new(0.8, 1.0, length), frame * CFrame.new(side * (width / 2 - 0.4), height - 1.1, -length / 2), WOOD_DARK, Enum.Material.Wood)
		for i = 0, length, 10 do
			part(dock, "Pile", Vector3.new(height + 22, 1.4, 1.4), frame * CFrame.new(side * (width / 2 + 0.3), height - 11 + 0.8, -i) * CFrame.Angles(0, 0, math.rad(90)), WOOD_DARK, Enum.Material.Wood, Enum.PartType.Cylinder)
		end
		for _, i in { 15, 40, 65 } do
			part(dock, "Bollard", Vector3.new(1.4, 1.1, 1.1), frame * CFrame.new(side * (width / 2 - 1.2), height + 0.7, -i) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(40, 40, 44), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- ladders down into the water on both sides near the end (truss for climbing, rails for looks)
	for _, side in { -1, 1 } do
		local cf = frame * CFrame.new(side * (width / 2 + 1.2), height - 5, -(length - 6))
		local truss = Instance.new("TrussPart")
		truss.Name = "DockLadder"
		truss.Anchored = true
		truss.Size = Vector3.new(2, 10, 2)
		truss.CFrame = cf
		truss.Transparency = 1
		truss.Parent = dock
		for _, dz in { -0.8, 0.8 } do
			part(dock, "LadderRail", Vector3.new(0.2, 10.6, 0.2), cf * CFrame.new(side * -0.5, 0.3, dz), Color3.fromRGB(150, 148, 140), Enum.Material.Metal)
		end
		for y = -4.5, 4.5, 1.05 do
			part(dock, "LadderRung", Vector3.new(0.14, 0.14, 1.6), cf * CFrame.new(side * -0.5, y, 0), Color3.fromRGB(150, 148, 140), Enum.Material.Metal).CanCollide = false
		end
	end
	-- a lamp post at the end, for mood
	local lampCf = frame * CFrame.new(width / 2 - 1, height + 4, -length + 2)
	part(dock, "LampPost", Vector3.new(0.4, 8, 0.4), lampCf, WOOD_DARK, Enum.Material.Wood)
	local lamp = part(dock, "Lamp", Vector3.new(1, 1.2, 1), lampCf * CFrame.new(0, 4.4, 0), Color3.fromRGB(255, 214, 150), Enum.Material.Neon)
	lamp.CanCollide = false
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 130)
	light.Range = 22
	light.Brightness = 1.2
	light.Parent = lamp
end

local function buildBuoys(folder: Folder)
	-- A slalom of marker buoys ahead of the start (turning tests), red to port and green to starboard.
	local points = {
		{ Vector3.new(-60, 0, -260), Color3.fromRGB(190, 40, 34) },
		{ Vector3.new(60, 0, -420), Color3.fromRGB(40, 140, 70) },
		{ Vector3.new(-60, 0, -580), Color3.fromRGB(190, 40, 34) },
		{ Vector3.new(60, 0, -740), Color3.fromRGB(40, 140, 70) },
		{ Vector3.new(-200, 0, -300), Color3.fromRGB(220, 170, 40) },
		{ Vector3.new(-320, 0, -100), Color3.fromRGB(220, 170, 40) },
	}
	for i, entry in points do
		local p, color = entry[1], entry[2]
		local buoy = Instance.new("Model")
		buoy.Name = "Buoy" .. i
		part(buoy, "Float", Vector3.new(3, 4, 4), CFrame.new(p + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.rad(90)), color, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		part(buoy, "Mast", Vector3.new(0.6, 6, 0.6), CFrame.new(p + Vector3.new(0, 5, 0)), Color3.fromRGB(40, 40, 44), Enum.Material.Metal)
		local lamp = part(buoy, "Lamp", Vector3.new(1.1, 1.1, 1.1), CFrame.new(p + Vector3.new(0, 8.3, 0)), color, Enum.Material.Neon, Enum.PartType.Ball)
		lamp.CanCollide = false
		buoy.Parent = folder
	end
end

function TestWorld.build()
	TestWorld.applyLighting()
	if workspace:FindFirstChild("DevWorld") then
		return
	end
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "DevWorld"
	buildOcean()
	buildIsland(folder)
	buildDock(folder)
	buildBuoys(folder)
	folder.Parent = workspace
end

-- Spawn points for loose test objects on the dock and the island (world CFrames).
function TestWorld.dockSpot(alongStuds: number, acrossStuds: number): CFrame
	local dir = TestWorld.DockDirection
	local frame = CFrame.lookAt(TestWorld.DockStart, TestWorld.DockStart + dir)
	return frame * CFrame.new(acrossStuds, TestWorld.DockHeight + 3, -alongStuds)
end

return TestWorld
