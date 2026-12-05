--!nonstrict
-- Biome-exclusive prefabs. Each uses its biome's own terrain materials (TerrainStamp.MaterialColors) and props, so a
-- Volcanic island is black sand, ash and lava, not an Open Sea island with a filter. Variants of shared prefabs
-- (burned / infected / spectral villages, charred / frozen wrecks, the haunted lighthouse, the golden treasure island,
-- the quarantine ship) are registry entries that pass a style to the shared builder.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)
local Styles = require(script.Parent.Parent.Styles)
local Settlements = require(script.Parent.Settlements)

local Biome = {}

local rgb = Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function plume(kit, pos: Vector3, color: Color3, size: number, rate: number)
	kit:emitter(pos, {
		Color = ColorSequence.new(color),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(10, 16),
		Rate = rate,
		Speed = NumberRange.new(6, 10),
		SpreadAngle = Vector2.new(15, 15),
		Acceleration = Vector3.new(2, 1, 0.5),
	}, Vector3.new(size * 0.4, 1, size * 0.4))
end

local function obsidian(kit, cf: CFrame, size: number)
	if kit:hasMesh("obsidian_shard") then
		return kit:mesh("obsidian_shard", cf * CFrame.Angles(0, kit:rand(0, 6), 0), { scale = size / 10, color = rgb(24, 20, 30), material = Enum.Material.Glass, collide = "Hull" })
	end
	for _ = 1, 4 do
		local h = size * kit:rand(0.5, 1.2)
		local w = h * kit:rand(0.18, 0.3)
		kit:box(Vector3.new(w, h, w * 0.8), cf * CFrame.new(kit:rand(-size / 4, size / 4), h * 0.4, kit:rand(-size / 4, size / 4)) * CFrame.Angles(kit:rand(-0.5, 0.5), kit:rand(0, 3), kit:rand(-0.5, 0.5)), { Color = rgb(22, 18, 28), Material = Enum.Material.Glass, Reflectance = 0.2 }, { name = "Obsidian" })
	end
end

-- Volcanic Sea ----------------------------------------------------------------------------------------------------------

function Biome.volcanicIsland(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 10, 92 }, { -60, -40, 40 }, { 60, -36, 40 } }, height = 3, beach = 16, top = "Asphalt", beachMat = "Basalt" })
	-- the cone and its crater, lava seams down the slopes
	kit:terrainBall(Vector3.new(0, -34, 30), 78, "Basalt")
	kit:terrainBall(Vector3.new(0, 20, 34), 34, "Asphalt")
	kit:terrainBall(Vector3.new(0, 52, 34), 22, "Air")
	kit:terrainCylinder(0, 34, 30, 34, 15, "CrackedLava")
	for i = 0, 4 do
		local ang = math.rad(-150 + i * 60)
		local dir = Vector3.new(math.sin(ang), 0, math.cos(ang))
		local p0 = Vector3.new(0, 36, 34) + dir * 16
		local p1 = Vector3.new(0, 4, 34) + dir * 62
		local mid = (p0 + p1) / 2
		kit:terrainBlock(CFrame.lookAt(mid, p1) * CFrame.new(0, -1.5, 0), Vector3.new(3, 3, (p1 - p0).Magnitude), "CrackedLava")
	end
	-- the fissure cave in the cone's flank, lit by lava
	Landforms.tunnel(kit, { Vector3.new(0, H, -26), Vector3.new(-4, H, -6), Vector3.new(0, H, 8) }, 6, "Basalt")
	Landforms.chamber(kit, Vector3.new(0, H, 14), 10, "CrackedLava")
	local top = kit:at(CFrame.new(0, H, 0))
	local lava = top:box(Vector3.new(1, 1, 1), CFrame.new(0, 3, 14), "Ember", { detail = true, invisible = true })
	top:light(lava, rgb(255, 110, 40), 34, 1.8)
	top:marker("Valuable", CFrame.new(0, 0.5, 18), { Tier = 3, Kind = "Obsidian" })
	top:marker("Loot", CFrame.new(-4, 0.5, -4), { Tier = 2 })
	-- crater glow and the plume (visible from far off)
	local cg = kit:box(Vector3.new(1, 1, 1), CFrame.new(0, 40, 34), "Ember", { detail = true, invisible = true })
	kit:light(cg, rgb(255, 120, 50), 80, 2)
	plume(kit, Vector3.new(0, 42, 34), rgb(54, 48, 46), 40, 6)
	-- obsidian beach and charred trees
	for _, p in { Vector3.new(-50, 0, -40), Vector3.new(44, 0, -46), Vector3.new(-70, 0, 0), Vector3.new(72, 0, -6) } do
		obsidian(top, CFrame.new(p), kit:rand(6, 10))
	end
	for _, p in { Vector3.new(-40, 0, -20), Vector3.new(36, 0, -24), Vector3.new(-56, 0, 30) } do
		Props.deadTree(top, CFrame.new(p), 12, { color = rgb(26, 22, 20) })
	end
	top:marker("Enemy", CFrame.new(0, 0.5, -30), { Group = "Ash", Max = 3 })
	top:marker("Encounter", CFrame.new(0, 0, 0), { Kind = "Eruption", Radius = 120 })
	kit:marker("Sound", CFrame.new(0, 30, 34), { Kind = "LavaRumble" })
end

function Biome.obsidian(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 6, 40 }, { -24, -14, 20 }, { 26, 18, 18 } }, height = 3, beach = 10, top = "Basalt", beachMat = "Asphalt" })
	local top = kit:at(CFrame.new(0, H, 0))
	for _, c in { { -14, 6, 16 }, { 12, 14, 20 }, { 0, -10, 10 }, { 24, -6, 12 }, { -26, 22, 14 }, { 4, 30, 18 } } do
		obsidian(top, CFrame.new(c[1], 0, c[2]), c[3])
		top:marker("Valuable", CFrame.new(c[1] + 2, 0.5, c[2] - 3), { Tier = 2, Kind = "Obsidian" })
	end
	-- the steaming vent
	kit:terrainCylinder(0, 8, H - 1, H + 0.4, 5, "CrackedLava")
	plume(top, Vector3.new(0, 1, 8), rgb(214, 210, 206), 16, 5)
	local g = top:box(Vector3.new(1, 1, 1), CFrame.new(0, 1, 8), "Ember", { detail = true, invisible = true })
	top:light(g, rgb(255, 120, 60), 20, 1.4)
	Props.bones(top, CFrame.new(-8, 0, -4), {})
	top:marker("Enemy", CFrame.new(0, 0.5, 0), { Group = "Vent", Max = 2 })
end

-- Frozen Sea ------------------------------------------------------------------------------------------------------------

function Biome.icebergs(kit)
	-- the great flat-topped berg (walkable), its ice cave, and growlers round it
	kit:terrainCylinder(0, 20, -30, 14, 44, "Glacier")
	kit:terrainCylinder(0, 20, 12, 16, 40, "Snow")
	kit:terrainBall(Vector3.new(-20, 14, 30), 18, "Glacier")
	kit:terrainBall(Vector3.new(-20, 24, 30), 10, "Snow")
	kit:terrainWedge(CFrame.new(10, 4, -26) * CFrame.Angles(0, math.rad(180), 0), Vector3.new(16, 14, 22), "Ice")
	Landforms.tunnel(kit, { Vector3.new(14, 3, -30), Vector3.new(10, 4, -12), Vector3.new(4, 4, 6) }, 5, "Ice")
	Landforms.chamber(kit, Vector3.new(2, 4, 12), 10, "Ice")
	for _, g in { { -70, -40, 14 }, { 60, -50, 18 }, { 80, 40, 12 }, { -60, 70, 16 }, { 30, 90, 10 }, { -90, 10, 9 } } do
		kit:terrainBall(Vector3.new(g[1], -g[3] * 0.45, g[2]), g[3], "Glacier")
		kit:terrainBall(Vector3.new(g[1] + 2, g[3] * 0.3, g[2]), g[3] * 0.5, "Snow")
	end
	if kit:hasMesh("iceberg_a") then
		kit:mesh("iceberg_a", CFrame.new(-30, -6, -70) * CFrame.Angles(0, 1.1, 0), { scale = 1.2, color = rgb(196, 226, 240), material = Enum.Material.Glacier, collide = "Hull" })
	end
	-- a ramp of ice from the water onto the berg
	kit:terrainWedge(CFrame.new(28, 6, -28) * CFrame.Angles(0, math.rad(225), 0), Vector3.new(12, 12, 26), "Glacier")
	local top = kit:at(CFrame.new(0, 16, 20))
	top:marker("Loot", CFrame.new(-10, 0.5, 0), { Tier = 1 })
	top:marker("Valuable", CFrame.new(2, -11.5, -8), { Tier = 3, Kind = "FrozenCache" })
	Props.bones(top, CFrame.new(6, 0, 6), {})
	top:post(Vector3.new(0, 0, -6), 6, 0.4, "DarkWood", { name = "Marker" })
	top:box(Vector3.new(2.4, 1.4, 0.1), CFrame.new(1.2, 5.2, -6), { Color = rgb(150, 40, 36), Material = Enum.Material.Fabric }, { detail = true })
	top:marker("Enemy", CFrame.new(0, 0.5, 0), { Group = "Ice", Max = 2 })
end

local SNOWY_PINE = { pieceColors = { Leaves = rgb(206, 220, 226) }, leaf = { Color = rgb(196, 210, 214), Material = Enum.Material.Snow } }

function Biome.snowIsland(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 10, 50 }, { -34, -10, 24 }, { 32, 26, 26 } }, height = 3, beach = 8, top = "Snow", beachMat = "Slate", hills = { { -16, 30, 16, 6, "Snow" } } })
	local fz = kit:styled("Frozen")
	local top = fz:at(CFrame.new(0, H, 0))
	kit:terrainCylinder(18, -6, H - 1, H + 0.2, 11, "Ice")
	Architecture.shack(top:at(CFrame.new(-12, 0, 10) * CFrame.Angles(0, math.rad(20), 0)), { w = 12, d = 10, loot = 3, enemies = 2, name = "TrapperCabin" })
	Settlements.smoke(top, Vector3.new(-7, 13, 13), false)
	for _, p in { Vector3.new(-30, 0, 24), Vector3.new(26, 0, 30), Vector3.new(36, 0, 14), Vector3.new(-36, 0, -4), Vector3.new(6, 0, 40), Vector3.new(-6, 0, 38), Vector3.new(16, 0, 22) } do
		Props.pine(top, CFrame.new(p), kit:rand(16, 24), SNOWY_PINE)
	end
	-- sled and firewood
	local sled = top:at(CFrame.new(4, 0, -10) * CFrame.Angles(0, 0.6, 0))
	for _, x in { -1.2, 1.2 } do
		sled:box(Vector3.new(0.3, 0.4, 7), CFrame.new(x, 0.2, 0), "Trim", { detail = true })
	end
	sled:box(Vector3.new(3, 0.3, 5.6), CFrame.new(0, 0.9, 0), "Plank", { name = "Sled" })
	Props.sacks(sled, CFrame.new(0, 1, 0), 2)
	for i = 0, 2 do
		top:box(Vector3.new(6, 0.8, 0.8), CFrame.new(-20, 0.4 + i * 0.8, 6 + (i % 2) * 0.3), "DarkWood", { detail = true, name = "Firewood" })
	end
	top:marker("Fuel", CFrame.new(-20, 1, 6), { Kind = "Firewood", Count = 3 })
	top:marker("Loot", CFrame.new(4, 1, -10), { Tier = 1, Kind = "Sled" })
	top:marker("Enemy", CFrame.new(0, 0.5, 0), { Group = "Woods", Max = 3 })
end

function Biome.polarCamp(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 8, 46 }, { -30, -16, 22 }, { 30, -12, 22 } }, height = 2.5, beach = 10, top = "Snow", beachMat = "Glacier" })
	local fz = kit:styled("Frozen")
	local top = fz:at(CFrame.new(0, H, 0))
	for i, p in { Vector3.new(-16, 0, 4), Vector3.new(-4, 0, 14), Vector3.new(12, 0, 6) } do
		Architecture.tent(top:at(CFrame.lookAt(p, Vector3.new(0, 0, -10))), { w = 7, d = 8, h = 5, role = if i == 2 then "CanvasDark" else "Canvas" })
	end
	Architecture.shack(top:at(CFrame.new(18, 0, 22) * CFrame.Angles(0, math.rad(-30), 0)), { w = 12, d = 10, loot = 4, enemies = 1, name = "SupplyHut" })
	-- the expedition's flag, sledges, crates, a theodolite on its tripod, a frozen-in longboat
	top:post(Vector3.new(0, 0, -6), 14, 0.5, "DarkWood", { name = "FlagPole" })
	top:box(Vector3.new(4.5, 2.8, 0.1), CFrame.new(2.3, 12.4, -6) * CFrame.Angles(0, 0, math.rad(-4)), { Color = rgb(30, 50, 110), Material = Enum.Material.Fabric }, { detail = true, name = "Flag" })
	Props.crateStack(top, CFrame.new(-6, 0, 22), 3)
	Props.sacks(top, CFrame.new(-18, 0, 20), 3)
	for i = -1, 1, 2 do
		top:beam(Vector3.new(8, 0, -14), Vector3.new(8 + i * 0.8, 4.6, -14 + 0.5), 0.15, 0.15, "Trim", { detail = true })
	end
	top:beam(Vector3.new(8, 0, -14), Vector3.new(8, 4.6, -15), 0.15, 0.15, "Trim", { detail = true })
	top:box(Vector3.new(0.8, 0.8, 1.4), CFrame.new(8, 5, -14.4), "Brass", { detail = true, name = "Theodolite" })
	Props.lifeboat(kit, CFrame.new(-36, 0.6, -34) * CFrame.Angles(math.rad(6), math.rad(30), math.rad(-10)))
	kit:terrainCylinder(-36, -34, -1.5, 0.8, 14, "Ice")
	Props.bones(top, CFrame.new(4, 0, 18), {})
	Props.campfire(top, CFrame.new(-2, 0, 0), { lit = false })
	top:marker("Fuel", CFrame.new(-6, 1, 22), { Kind = "Crate", Count = 3 })
	top:marker("Valuable", CFrame.new(8, 1, -13), { Tier = 2, Kind = "Instrument" })
	top:marker("Interaction", CFrame.new(-4, 0.5, 14), { Kind = "Lore", Note = "ExpeditionJournal" })
	top:marker("Enemy", CFrame.new(0, 0.5, 8), { Group = "Camp", Max = 3, Kind = "FrozenSkeleton" })
end

-- Blood Sea -------------------------------------------------------------------------------------------------------------

function Biome.deadForest(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 10, 50 }, { -34, -14, 24 }, { 34, 24, 24 } }, height = 3, beach = 8, top = "Salt", beachMat = "Mud" })
	local top = kit:at(CFrame.new(0, H, 0))
	for _, p in require(script.Parent.Islands).scatter(kit, 22, 0, 12, 44, { { 0, 6, 9 } }) do
		Props.deadTree(top, CFrame.new(p), kit:rand(14, 24), { color = rgb(56, 48, 46) })
	end
	-- the hanging tree in the clearing
	Props.deadTree(top, CFrame.new(0, 0, 6), 20, { color = rgb(40, 34, 32) })
	top:rod(Vector3.new(3, 15, 6), Vector3.new(3, 9, 6), 0.2, "Rope", { detail = true, name = "Noose" })
	top:box(Vector3.new(1.4, 0.4, 1.4), CFrame.new(3, 8.8, 6), "Rope", { detail = true })
	-- hunter's lean-to
	local lean = top:at(CFrame.new(-18, 0, -6) * CFrame.Angles(0, 0.4, 0))
	for _, x in { -3, 3 } do
		lean:box(Vector3.new(0.5, 5, 0.5), CFrame.new(x, 2.5, -2), "DarkWood", { detail = true })
	end
	lean:box(Vector3.new(7.4, 0.4, 6), CFrame.new(0, 3.6, 0.4) * CFrame.Angles(math.rad(30), 0, 0), "Plank", { name = "LeanTo" })
	lean:marker("Loot", CFrame.new(0, 0.5, 0), { Tier = 1 })
	Props.bones(top, CFrame.new(8, 0, -4), {})
	Props.bones(top, CFrame.new(-6, 0, 18), { skull = false })
	Settlements.mist(top, Vector3.new(0, 2, 10), Vector3.new(80, 1, 70), rgb(150, 70, 66))
	top:marker("Enemy", CFrame.new(0, 0.5, 10), { Group = "Woods", Max = 4, Kind = "Infected" })
	top:marker("Encounter", CFrame.new(0, 0.5, 6), { Kind = "HangingTree" })
end

function Biome.crimsonIsland(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 8, 46 }, { -30, -16, 22 }, { 32, -10, 22 } }, height = 3, beach = 8, top = "Salt", beachMat = "Sandstone" })
	-- red rock stacks
	for _, s in { { -26, 20, 10, 26 }, { 24, 24, 12, 32 }, { 30, -14, 8, 18 }, { -10, 36, 9, 22 } } do
		kit:terrainCylinder(s[1], s[2], H - 2, H + s[4], s[3], "Sandstone")
		kit:terrainBall(Vector3.new(s[1], H + s[4], s[2]), s[3] * 0.9, "Sandstone")
	end
	local top = kit:at(CFrame.new(0, H, 0))
	-- blood pools
	for _, p in { { -8, -4, 7 }, { 10, 8, 5 }, { -16, 10, 4 } } do
		top:cyl(0.2, p[3] * 2, CFrame.new(p[1], 0.05, p[2]) * UPRIGHT, { Color = rgb(96, 8, 12), Material = Enum.Material.Glass, Transparency = 0.1 }, { detail = true, name = "BloodPool" })
	end
	-- pulsing growths (dim neon cores in dark flesh)
	for _ = 1, 14 do
		local p = Vector3.new(kit:rand(-36, 36), 0, kit:rand(-20, 40))
		top:ball(kit:rand(2, 5), p, "Growth", { detail = true })
		if kit:chance(0.35) then
			top:ball(kit:rand(0.8, 1.4), p + Vector3.new(0, 1.2, 0), { Color = rgb(220, 40, 50), Material = Enum.Material.Neon }, { detail = true })
		end
	end
	-- the bone altar
	local alt = top:at(CFrame.new(0, 0, 14))
	alt:box(Vector3.new(8, 2.4, 4), CFrame.new(0, 1.2, 0), "StoneDark", { name = "Altar" })
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		alt:cyl(kit:rand(3, 5), 0.5, CFrame.new(math.cos(a) * 6, 1.6, math.sin(a) * 6) * CFrame.Angles(0, a, math.rad(70)), "Bone", { detail = true })
	end
	Props.skull(alt, CFrame.new(-2, 2.4, 0))
	Props.skull(alt, CFrame.new(2, 2.4, 0.3))
	local g = alt:box(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 3.4, 0), { Color = rgb(255, 40, 50), Material = Enum.Material.Neon }, { detail = true })
	alt:light(g, rgb(255, 50, 50), 22, 1.4)
	alt:marker("Valuable", CFrame.new(0, 2.8, 0), { Tier = 3, Kind = "BloodRelic", Cursed = true })
	top:marker("Enemy", CFrame.new(0, 0.5, 4), { Group = "Altar", Max = 4, Kind = "Infected" })
end

-- Ghost Sea -------------------------------------------------------------------------------------------------------------

function Biome.hauntedIsland(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 12, 50 }, { -34, -12, 22 }, { 32, 30, 24 } }, height = 4, beach = 8, top = "Pavement" })
	-- the misty hollow
	kit:terrainBall(Vector3.new(22, H + 1, -6), 12, "Air")
	kit:terrainCylinder(22, -6, H - 6, H - 5, 10, "Pavement")
	local sp = kit:styled("Spectral")
	local top = sp:at(CFrame.new(0, H, 0))
	-- the ruined manor
	Architecture.maritimeHouse(top:styled(Styles.make("Manor", { Wall = Styles.Spectral.Wall, WallAlt = Styles.Spectral.WallAlt, Roof = Styles.Spectral.Roof, Trim = Styles.Spectral.Trim, WindowLit = Styles.Spectral.WindowLit, LitWindows = true, Damage = 0.5 })):at(CFrame.new(-6, 0, 24)), { w = 24, d = 16, loot = 5, enemies = 3 })
	for _, p in { Vector3.new(-30, 0, 4), Vector3.new(26, 0, 30), Vector3.new(-24, 0, 40), Vector3.new(10, 0, -16), Vector3.new(36, 0, 10) } do
		Props.deadTree(top, CFrame.new(p), kit:rand(14, 22), { color = rgb(176, 182, 186) })
	end
	-- an iron fence round the garden and a few graves
	Props.fence(top, Vector3.new(-22, 0, 8), Vector3.new(10, 0, 8))
	for i = 0, 2 do
		Props.gravestone(top, CFrame.new(-16 + i * 6, 0, 2))
	end
	-- will-o'-wisps
	for i, p in { Vector3.new(20, 5, -6), Vector3.new(-14, 6, 0), Vector3.new(4, 7, 12) } do
		local w = top:ball(0.9, p, { Color = rgb(170, 255, 240), Material = Enum.Material.Neon }, { detail = true, name = "Wisp" })
		if i < 3 then
			top:light(w, rgb(150, 255, 236), 18, 1.4)
		end
	end
	Settlements.mist(top, Vector3.new(22, -4, -6), Vector3.new(20, 1, 20))
	Settlements.mist(top, Vector3.new(0, 1, 10), Vector3.new(70, 1, 60))
	top:marker("Enemy", CFrame.new(22, -4.5, -6), { Group = "Hollow", Max = 3, Kind = "Ghost" })
	top:marker("Encounter", CFrame.new(-6, 0.5, 24), { Kind = "Manor" })
end

-- Enchanted Sea ---------------------------------------------------------------------------------------------------------

local function mushroom(kit, pos: Vector3, h: number, color: Color3)
	kit:cyl(h, h * 0.18, CFrame.new(pos + Vector3.new(0, h / 2, 0)) * UPRIGHT, { Color = rgb(220, 214, 200), Material = Enum.Material.SmoothPlastic }, { name = "Stem" })
	kit:ball(h * 0.9, pos + Vector3.new(0, h, 0), { Color = color, Material = Enum.Material.Neon }, { detail = h < 4, name = "Cap", shadow = false })
	kit:cyl(0.3, h * 0.92, CFrame.new(pos + Vector3.new(0, h - 0.15, 0)) * UPRIGHT, { Color = rgb(60, 40, 80), Material = Enum.Material.SmoothPlastic }, { detail = true })
end

function Biome.bioluminescent(kit)
	local H = Landforms.island(kit, { lobes = { { -24, 10, 34 }, { 24, 10, 34 }, { 0, 40, 30 }, { -34, -16, 18 }, { 34, -14, 18 } }, height = 3, beach = 8, top = "Limestone" })
	-- the lagoon in the middle, lit from below
	kit:terrainCylinder(0, 4, -8, 1.5, 16, "Air")
	kit:terrainCylinder(0, 4, -8, 0, 15, "Water")
	kit:terrainCylinder(0, 4, -12, -8, 16, "Sand")
	local top = kit:at(CFrame.new(0, H, 0))
	local colors = { rgb(90, 240, 220), rgb(190, 110, 255), rgb(120, 200, 255) }
	for _, p in require(script.Parent.Islands).scatter(kit, 14, 0, 12, 42, { { 0, 4, 19 } }) do
		mushroom(top, p, kit:rand(2, 7), kit:pick(colors))
	end
	for _ = 1, 16 do
		local p = Vector3.new(kit:rand(-44, 44), 0, kit:rand(-16, 44))
		if (p - Vector3.new(0, 0, 4)).Magnitude > 20 then
			top:wedge(Vector3.new(0.3, kit:rand(1.5, 3), 1.2), CFrame.new(p) * CFrame.Angles(math.rad(kit:rand(-30, 30)), kit:rand(0, 6), 0) * CFrame.new(0, 1, 0), { Color = rgb(110, 255, 160), Material = Enum.Material.Neon }, { detail = true, name = "Fern", shadow = false })
		end
	end
	for i = 1, 6 do
		local a = i / 6 * math.pi * 2
		Props.coral(kit, CFrame.new(math.cos(a) * 12, -1.5, 4 + math.sin(a) * 12), 3, { glow = true, color = kit:pick(colors) })
	end
	local under = kit:box(Vector3.new(1, 1, 1), CFrame.new(0, -3, 4), { Color = rgb(90, 240, 220), Material = Enum.Material.Neon }, { detail = true, invisible = true })
	kit:light(under, rgb(90, 240, 220), 30, 1.4)
	for _, p in { Vector3.new(-30, 0, 20), Vector3.new(30, 0, 24) } do
		Props.palm(top, CFrame.new(p))
	end
	top:marker("Valuable", CFrame.new(0, -6, 4), { Tier = 3, Kind = "GlowPearl", Underwater = true })
	top:marker("Loot", CFrame.new(-20, 0.5, 10), { Tier = 2 })
	top:marker("Loot", CFrame.new(20, 0.5, 30), { Tier = 2 })
end

function Biome.glowingCoral(kit)
	-- a sandbar with a shallow reef round it (the reef tops break the surface)
	Landforms.island(kit, { lobes = { { 0, 0, 16 } }, height = 1.5, beach = 6 })
	kit:terrainCylinder(0, 0, -14, -3.5, 62, "Sand")
	local colors = { rgb(255, 120, 170), rgb(110, 240, 220), rgb(190, 130, 255), rgb(255, 200, 110) }
	for i = 1, 28 do
		local a = kit:rand(0, math.pi * 2)
		local d = kit:rand(20, 58)
		Props.coral(kit, CFrame.new(math.cos(a) * d, -3.5, math.sin(a) * d), kit:rand(3, 7), { glow = i % 3 ~= 0, color = kit:pick(colors) })
	end
	local top = kit:at(CFrame.new(0, 1.5, 0))
	Props.palm(top, CFrame.new(2, 0, 2), 14)
	Props.bones(top, CFrame.new(-4, 0, 3), { skull = false, count = 3 })
	for _, p in { Vector3.new(30, -2, 10), Vector3.new(-28, -2, -24) } do
		local g = kit:box(Vector3.new(1, 1, 1), CFrame.new(p), { Color = rgb(150, 255, 230), Material = Enum.Material.Neon }, { detail = true, invisible = true })
		kit:light(g, rgb(150, 255, 230), 26, 1.2)
	end
	top:marker("Valuable", CFrame.new(0, 0.5, -2), { Tier = 2, Kind = "Pearl" })
	kit:marker("Valuable", CFrame.new(40, -3, -20), { Tier = 3, Kind = "Coral", Underwater = true })
	kit:marker("Interaction", CFrame.new(-30, 0, 30), { Kind = "FishingSpot", Rich = true })
end

-- Sunken Sea and Abyss ------------------------------------------------------------------------------------------------

function Biome.exposedSeabed(kit)
	Landforms.flats(kit, { { 0, 0, 70 }, { -50, 30, 40 }, { 50, -20, 40 } }, 1.5, "Mud", "Sand")
	for _, p in { { -20, -10, 7 }, { 26, 20, 9 }, { -40, 30, 6 } } do
		kit:terrainCylinder(p[1], p[2], -1, 1, p[3], "Water")
	end
	local g = kit:at(CFrame.new(0, 1.5, 0))
	-- the ribs of a buried ship, a drowned anchor and its chain, stranded fish and weed
	for i = 0, 6 do
		Props.rib(g, CFrame.new(10, -1, -20 + i * 5) * CFrame.Angles(0, 0, math.rad(10)), 12, { color = rgb(70, 56, 44) })
		Props.rib(g, CFrame.new(10, -1, -20 + i * 5) * CFrame.Angles(0, math.rad(180), math.rad(10)), 12, { color = rgb(70, 56, 44) })
	end
	g:box(Vector3.new(1.2, 1, 36), CFrame.new(10, 0, -5), "DarkWood", { name = "Keel" })
	Props.anchor(g, CFrame.new(-30, 0, -10) * CFrame.Angles(math.rad(60), 0.6, 0), 8)
	local prev = Vector3.new(-28, 2, -6)
	for i = 1, 12 do
		local p = Vector3.new(-28 + i * 3, 0.4, -6 + math.sin(i) * 3)
		g:rod(prev, p, 0.6, "Rust", { detail = true, name = "Chain" })
		prev = p
	end
	for _ = 1, 24 do
		local p = Vector3.new(g:rand(-60, 60), 0.2, g:rand(-50, 50))
		g:box(Vector3.new(0.8, 0.4, g:rand(1.4, 3)), CFrame.new(p) * CFrame.Angles(0, g:rand(0, 6), math.rad(90)), { Color = rgb(150, 164, 150), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "DeadFish" })
	end
	for _ = 1, 10 do
		g:ball(g:rand(1.5, 3), Vector3.new(g:rand(-60, 60), 0, g:rand(-50, 50)), "Weed", { detail = true })
	end
	g:marker("Loot", CFrame.new(10, 0.5, -5), { Tier = 2, Kind = "WreckRibs" })
	g:marker("Valuable", CFrame.new(-30, 0.5, -10), { Tier = 2 })
	g:marker("Enemy", CFrame.new(0, 0.5, 10), { Group = "Flats", Max = 3, Kind = "DeepOne" })
end

function Biome.unnaturalRocks(kit)
	Landforms.island(kit, { lobes = { { 0, 6, 46 }, { -30, -16, 20 }, { 30, -10, 20 } }, height = 3, beach = 8, top = "Basalt", beachMat = "Mud" })
	local a = kit:styled("Ancient")
	local top = a:at(CFrame.new(0, 3, 0))
	-- spires that twist and lean the wrong way
	for _, sp in { { -24, 20, 40 }, { 26, 18, 52 }, { 0, 38, 34 }, { -36, -6, 26 } } do
		local k = top:at(CFrame.new(sp[1], 0, sp[2]))
		local y = -2
		local s = 9
		for i = 1, 6 do
			local h = sp[3] / 6
			k:box(Vector3.new(s, h + 1, s * 0.8), CFrame.new(math.sin(i) * 1.5, y + h / 2, math.cos(i) * 1.5) * CFrame.Angles(math.rad(i * 3), math.rad(i * 24), math.rad(-i * 4)), "StoneDark", { name = "Spire" })
			y += h
			s *= 0.84
		end
	end
	-- an arch whose halves don't meet
	top:box(Vector3.new(5, 26, 6), CFrame.new(-10, 12, -14) * CFrame.Angles(0, 0, math.rad(8)), "StoneDark", { name = "ArchLeg" })
	top:box(Vector3.new(5, 20, 6), CFrame.new(10, 9, -12) * CFrame.Angles(math.rad(-10), 0, math.rad(-12)), "StoneDark", { name = "ArchLeg" })
	top:box(Vector3.new(14, 5, 6), CFrame.new(-4, 26, -14) * CFrame.Angles(0, 0, math.rad(-18)), "StoneDark", { name = "ArchSpan" })
	top:box(Vector3.new(12, 5, 6), CFrame.new(8, 20, -10) * CFrame.Angles(math.rad(12), math.rad(20), math.rad(14)), "StoneDark", { name = "ArchSpan" })
	-- the ring of standing stones with a glowing glyph on each
	for i = 1, 11 do
		local ang = i / 11 * math.pi * 2
		local p = Vector3.new(math.sin(ang) * 16, 0, 10 + math.cos(ang) * 16)
		local cf = CFrame.lookAt(p, Vector3.new(0, 0, 10)) * CFrame.Angles(math.rad(a:rand(-8, 8)), 0, math.rad(a:rand(-6, 6)))
		local h = a:rand(9, 14)
		top:box(Vector3.new(3.2, h, 1.6), cf * CFrame.new(0, h / 2, 0), "StoneDark", { name = "StandingStone" })
		top:box(Vector3.new(0.6, 2, 0.1), cf * CFrame.new(0, h * 0.6, -0.85), { Color = rgb(120, 255, 200), Material = Enum.Material.Neon }, { detail = true })
	end
	top:box(Vector3.new(5, 1.6, 5), CFrame.new(0, 0.8, 10) * CFrame.Angles(0, 0.5, 0), "Stone", { name = "CentreStone" })
	top:marker("Valuable", CFrame.new(0, 2, 10), { Tier = 3, Kind = "EldritchSigil", Cursed = true })
	top:marker("Encounter", CFrame.new(0, 0.5, 10), { Kind = "StoneCircle", Radius = 18 })
	local g = top:box(Vector3.new(1, 1, 1), CFrame.new(0, 6, 10), { Color = rgb(120, 255, 200), Material = Enum.Material.Neon }, { detail = true, invisible = true })
	top:light(g, rgb(120, 255, 200), 30, 1)
	kit.shared.root:SetAttribute("Supernatural", true)
end

return Biome
