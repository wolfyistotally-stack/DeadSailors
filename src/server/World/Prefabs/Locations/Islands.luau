--!nonstrict
-- Ordinary islands: small, quick, worth a 30-90 second stop (Dead Rails' roadside houses at sea). Each is a terrain
-- island (Landforms) with a handful of props, one simple building at most, and markers for the future loot / fuel /
-- enemy systems. Top height H = 3 unless noted; the approach (beach or jetty) faces -Z.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)

local Islands = {}

-- Scatter helper: n points on the island top within radius r of (cx, cz), avoiding a clear circle (x, z, r) list.
local function scatter(kit, n: number, cx: number, cz: number, r: number, avoid: { any }?): { Vector3 }
	local out = {}
	local tries = 0
	while #out < n and tries < n * 20 do
		tries += 1
		local a = kit:rand(0, math.pi * 2)
		local d = math.sqrt(kit:rand(0, 1)) * r
		local p = Vector3.new(cx + math.cos(a) * d, 0, cz + math.sin(a) * d)
		local ok = true
		for _, c in avoid or {} do
			if (Vector3.new(c[1], 0, c[2]) - p).Magnitude < c[3] then
				ok = false
				break
			end
		end
		for _, q in out do
			if (q - p).Magnitude < 5 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(out, p)
		end
	end
	return out
end
Islands.scatter = scatter

local function driftwood(kit, cf: CFrame)
	kit:cyl(kit:rand(4, 7), kit:rand(0.7, 1.1), cf * CFrame.new(0, 0.35, 0) * CFrame.Angles(0, kit:rand(0, 3), 0), { Color = Color3.fromRGB(150, 138, 118), Material = Enum.Material.Wood }, { name = "Driftwood" })
	kit:marker("Fuel", cf * CFrame.new(0, 0.6, 0), { Kind = "Driftwood" })
end
Islands.driftwood = driftwood

function Islands.smallTrees(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 0, 26 }, { 18, 10, 16 }, { -17, -4, 14 } }, height = 3, beach = 9, hills = { { 6, 8, 10, 3 } } })
	local top = kit:at(CFrame.new(0, H, 0))
	for _, p in scatter(kit, 6, 2, 4, 17, { { 0, -14, 7 } }) do
		Props.palm(top, CFrame.new(p))
	end
	for _, p in scatter(kit, 4, 0, 6, 18) do
		Props.bush(top, CFrame.new(p))
	end
	Props.rock(kit, CFrame.new(-24, 0, 6), 9)
	Props.rock(kit, CFrame.new(26, 0, 16), 7)
	Props.rock(top, CFrame.new(12, 0, 16), 5)
	driftwood(kit, CFrame.new(-6, 1, -22))
	driftwood(kit, CFrame.new(10, 1, -21))
	top:marker("Loot", CFrame.new(4, 0.5, 2), { Tier = 1 })
	top:marker("Loot", CFrame.new(-8, 0.5, 10), { Tier = 1 })
	top:marker("Enemy", CFrame.new(0, 0.5, 12), { Group = "Beach", Max = 2 })
end

function Islands.smallShack(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 10, 28 }, { -15, -2, 15 }, { 16, 20, 14 } }, height = 3, beach = 7 })
	Landforms.path(kit, Vector3.new(0, 0, -9), Vector3.new(0, 0, 4), 4, "Ground", H)
	local top = kit:at(CFrame.new(0, H, 0))
	Architecture.shack(top:at(CFrame.new(0, 0, 14)), { loot = 3, enemies = 2 })
	Architecture.pier(kit, Vector3.new(0, 0, -9), Vector3.new(0, 0, -46), 6, H + 0.6, { lamp = true })
	Props.barrelStack(top, CFrame.new(8.5, 0, 6), 2, { pyramid = false })
	Props.crateStack(top, CFrame.new(-9, 0, 8), 2)
	top:lantern(CFrame.new(-4, 7.8, 8.3), { range = 16 })
	for _, p in scatter(kit, 3, 0, 14, 22, { { 0, 14, 12 }, { 0, -2, 6 } }) do
		Props.palm(top, CFrame.new(p))
	end
	Props.rock(kit, CFrame.new(24, 0, 0), 8)
	Props.rock(kit, CFrame.new(-26, 0, 14), 6)
	driftwood(kit, CFrame.new(-14, 1, -8))
	top:marker("Valuable", CFrame.new(2, 1.5, 17), { Tier = 2 })
end

function Islands.smallResources(kit)
	local H = Landforms.island(kit, { lobes = { { -32, 0, 16 }, { 0, 2, 20 }, { 32, 6, 15 } }, height = 2.5, beach = 8 })
	local top = kit:at(CFrame.new(0, H, 0))
	-- a stove-in rowing boat, half buried on the beach
	Props.lifeboat(kit, CFrame.new(-14, 0.4, -14) * CFrame.Angles(math.rad(8), math.rad(30), math.rad(-14)), { parts = false })
	kit:marker("Loot", CFrame.new(-14, 1.5, -14), { Kind = "Boat" })
	-- lean-to of driftwood over coal sacks and a timber stack
	local lean = top:at(CFrame.new(10, 0, 6))
	for _, x in { -4, 4 } do
		lean:box(Vector3.new(0.6, 6, 0.6), CFrame.new(x, 3, -3), "DarkWood", { name = "Post" })
		lean:box(Vector3.new(0.6, 3, 0.6), CFrame.new(x, 1.5, 3), "DarkWood", { name = "Post" })
	end
	lean:box(Vector3.new(10, 0.5, 7.4), CFrame.new(0, 4.6, 0) * CFrame.Angles(math.rad(22), 0, 0), "Plank", { name = "Roof" })
	Props.sacks(lean, CFrame.new(-1, 0, 0), 4)
	lean:marker("Fuel", CFrame.new(-1, 1, 0), { Kind = "Coal", Count = 3 })
	-- timber piles and driftwood: this island is fuel
	for i = -2, 2 do
		lean:box(Vector3.new(7, 0.9, 0.9), CFrame.new(-12, 0.45 + (i % 2) * 0.9, i * 1.0), "Plank", { name = "Timber" })
	end
	lean:marker("Fuel", CFrame.new(-12, 1.5, 0), { Kind = "Timber", Count = 3 })
	for _, x in { -36, -26, 22, 34 } do
		driftwood(kit, CFrame.new(x, 1, kit:rand(-14, -10)))
	end
	Props.barrelStack(top, CFrame.new(28, 0, 8), 2, { pyramid = false })
	top:marker("Fuel", CFrame.new(28, 1, 4), { Kind = "Barrel" })
	Props.campfire(top, CFrame.new(0, 0, -4), { lit = false })
	Props.palm(top, CFrame.new(-30, 0, 4))
	Props.palm(top, CFrame.new(34, 0, 12))
	Props.rock(kit, CFrame.new(-48, 0, 4), 6)
	top:marker("Enemy", CFrame.new(0, 0.5, 4), { Group = "Beach", Max = 2 })
end

function Islands.smallHidden(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 0, 22 }, { 14, 16, 13 }, { -14, 14, 10 } }, height = 3, beach = 7 })
	-- boulders on the far side hide the cache
	Landforms.outcrop(kit, Vector3.new(4, 0, 18), 12, 14, H, "Rock")
	Landforms.outcrop(kit, Vector3.new(-12, 0, 14), 8, 9, H, "Rock")
	local top = kit:at(CFrame.new(0, H, 0))
	-- cairn at the landing and an X of stones in the clearing (the misdirection; the cache is behind the boulders)
	for i = 0, 4 do
		top:box(Vector3.new(2.2 - i * 0.3, 1, 2 - i * 0.3), CFrame.new(-6, 0.5 + i, -10) * CFrame.Angles(0, i * 0.7, 0), "Stone", { name = "Cairn" })
	end
	for _, a in { 45, -45 } do
		for d = -4, 4, 1.6 do
			local p = CFrame.Angles(0, math.rad(a), 0) * CFrame.new(0, 0, d)
			top:box(Vector3.new(0.9, 0.5, 1.1), CFrame.new(2, 0.2, 0) * p, "Stone", { detail = true })
		end
	end
	Props.deadTree(top, CFrame.new(-12, 0, 2), 12)
	Props.bones(top, CFrame.new(10, 0, 4), {})
	-- the cache: a gap between the boulders, a rotten chest lid in the sand
	top:box(Vector3.new(3, 0.3, 2), CFrame.new(14, 0.1, 22) * CFrame.Angles(0, 0.4, math.rad(8)), "DarkWood", { detail = true, name = "ChestLid" })
	top:marker("Valuable", CFrame.new(14, 0.5, 23), { Tier = 3, Hidden = true, Dig = true })
	top:marker("Loot", CFrame.new(2, 0.5, 0), { Tier = 1 })
	Props.rock(kit, CFrame.new(-22, 0, -6), 7)
	Props.palm(top, CFrame.new(-4, 0, -2))
	top:marker("Enemy", CFrame.new(0, 0.5, 6), { Group = "Guardians", Max = 2, Dormant = true })
end

function Islands.fisherman(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 30, 28 }, { -24, 36, 16 }, { 22, 40, 14 } }, height = 3, beach = 8 })
	local top = kit:at(CFrame.new(0, H, 0))
	-- the fisherman's shack stands on stilts at the waterline, porch facing the dock
	local shackCf = CFrame.new(0, 0, 12)
	Architecture.fishingHouse(kit:at(shackCf), { floorY = 4.5, stilts = true, stiltBottom = -10, porch = 4, loot = 3, enemies = 2, chimney = true, noPorchSteps = true })
	-- dock from the porch out to deep water, with a moored boat
	Architecture.pier(kit, Vector3.new(0, 0, 1.5), Vector3.new(0, 0, -62), 6, 4.5, { lamp = true })
	Props.lifeboat(kit, CFrame.new(6.5, 0.2, -36))
	kit:rod(Vector3.new(3, 4.6, -34), Vector3.new(6, 1.2, -33), 0.2, "Rope", { detail = true })
	-- walkway from the porch back to the island
	Architecture.walkway(kit, Vector3.new(-7.5, 0, 14), Vector3.new(-12, 0, 26), 4, 4.5)
	kit:stairs(Vector3.new(-13.5, H, 28.5), Vector3.new(0.35, 0, -1), 1.5, 4, "Plank", { tread = 1.2 })
	-- smokehouse, net racks, drying fish, crab pots, barrels
	Architecture.shack(top:at(CFrame.new(-22, 0, 36) * CFrame.Angles(0, math.rad(60), 0)), { w = 8, d = 8, h = 7, loot = 1, enemies = 0, name = "Smokehouse" })
	for i = 0, 1 do
		Props.net(top, CFrame.new(14 + i * 7, 0, 30) * CFrame.Angles(0, math.rad(20), 0))
	end
	Props.netPile(kit, CFrame.new(-2, 4.5, -10))
	Props.barrelStack(kit, CFrame.new(2, 4.5, -18) * CFrame.Angles(0, math.rad(90), 0), 2, { pyramid = false })
	for i = 1, 3 do
		kit:box(Vector3.new(1.6, 1.2, 1.6), CFrame.new(-2, 5.1, -22 - i * 2.2) * CFrame.Angles(0, i, 0), { Color = Color3.fromRGB(92, 84, 64), Material = Enum.Material.Fabric }, { detail = true, name = "CrabPot" })
	end
	Props.buoy(kit, CFrame.new(-14, 0, -48), Color3.fromRGB(176, 60, 44))
	Props.palm(top, CFrame.new(-18, 0, 22))
	Props.tree(top, CFrame.new(24, 0, 44), 16)
	Props.rock(kit, CFrame.new(30, 0, 24), 7)
	-- fishing spots at the dock end (future fishing equipment), fuel in the smokehouse
	kit:marker("Interaction", CFrame.new(3, 4.5, -60), { Kind = "FishingSpot" })
	kit:marker("Interaction", CFrame.new(-3, 4.5, -44), { Kind = "FishingSpot" })
	kit:marker("Fuel", CFrame.new(2, 5.5, -16), { Kind = "Barrel" })
	top:marker("Fuel", CFrame.new(-22, 1.5, 36), { Kind = "Firewood", Count = 2 })
end

function Islands.cave(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 6, 42 }, { -26, -12, 16 }, { 24, -14, 14 } }, height = 3, beach = 10, top = "Rock" })
	-- the dome: rock balls over the island's back half
	kit:terrainBall(Vector3.new(0, H + 30 - 40, 18), 40, "Rock")
	kit:terrainBall(Vector3.new(-18, H + 18 - 24, 8), 24, "Rock")
	kit:terrainBall(Vector3.new(20, H + 16 - 22, 10), 22, "Basalt")
	kit:terrainBall(Vector3.new(0, H + 32, 22), 10, "Grass")
	-- one tunnel from the mouth (-Z) into a chamber, with a side pocket
	local mouth = Vector3.new(0, H, -22)
	Landforms.tunnel(kit, { Vector3.new(0, H, -30), mouth, Vector3.new(4, H, -8), Vector3.new(6, H, 6) }, 5.5, "Ground")
	Landforms.chamber(kit, Vector3.new(6, H, 14), 12, "Ground")
	Landforms.tunnel(kit, { Vector3.new(6, H, 14), Vector3.new(-8, H, 22), Vector3.new(-14, H, 26) }, 4, "Ground")
	Landforms.chamber(kit, Vector3.new(-14, H, 27), 6, "Ground")
	local top = kit:at(CFrame.new(0, H, 0))
	-- timber mine supports at the mouth so it reads as a way in from the boat
	for _, z in { -24, -17 } do
		for _, x in { -3.6, 3.6 } do
			top:box(Vector3.new(0.9, 7.5, 0.9), CFrame.new(x, 3.75, z), "DarkWood", { name = "Support" })
		end
		top:box(Vector3.new(8.6, 0.9, 1), CFrame.new(0, 7.6, z), "DarkWood", { name = "Lintel" })
	end
	top:lantern(CFrame.new(3.2, 6.4, -17.6), { range = 16, brightness = 0.9 })
	-- inside: a dim lantern in the chamber, glowing fungus in the pocket, an old campsite
	top:lantern(CFrame.new(6, 2, 14), { range = 24, brightness = 0.8 })
	for i = 1, 3 do
		top:ball(0.8, Vector3.new(-14 + i, 0.3, 28 - i * 0.6), { Color = Color3.fromRGB(120, 220, 170), Material = Enum.Material.Neon }, { detail = true })
	end
	Props.campfire(top, CFrame.new(10, 0, 10), { lit = false })
	Props.bones(top, CFrame.new(2, 0, 18), {})
	Props.crateStack(top, CFrame.new(12, 0, 20), 2)
	top:marker("Loot", CFrame.new(4, 0.5, 18), { Tier = 2 })
	top:marker("Loot", CFrame.new(12, 0.5, 14), { Tier = 2 })
	top:marker("Loot", CFrame.new(0, 0.5, 8), { Tier = 1 })
	top:marker("Valuable", CFrame.new(-15, 0.5, 28), { Tier = 3 })
	top:marker("Fuel", CFrame.new(12, 0.5, 20), { Kind = "Crate" })
	top:marker("Enemy", CFrame.new(6, 0.5, 12), { Group = "Cave", Max = 4 })
	top:marker("Enemy", CFrame.new(-10, 0.5, 24), { Group = "Cave", Max = 2 })
	top:marker("Encounter", CFrame.new(0, 0.5, -20), { Kind = "CaveMouth" })
	Props.rock(kit, CFrame.new(-30, 0, -26), 8)
	Props.palm(top, CFrame.new(-22, 0, -14))
	Props.palm(top, CFrame.new(20, 0, -18))
end

-- Lighthouse island. Variant.Style ("Weathered" | "Spectral") and Variant.Haunted (green lamp, ruined cottage).
function Islands.lighthouse(kit, variant)
	local haunted = variant.Haunted == true
	local H = Landforms.island(kit, {
		lobes = { { 0, 10, 30 }, { -20, -4, 16 }, { 18, 24, 14, cliff = true } },
		height = 5,
		beach = 6,
		top = if haunted then "Pavement" else "Grass",
		hills = { { 18, 22, 10, 4, "Rock" } },
	})
	Landforms.outcrop(kit, Vector3.new(-26, 0, 20), 9, 8, 0, "Rock")
	local top = kit:at(CFrame.new(0, H, 0))
	local towerKit = top:at(CFrame.new(0, 0, 12))
	local bands = if haunted then { "Wall", "WallAlt" } else { "Paint1", "Paint3" }
	local info = Architecture.roundTower(towerKit, { levels = 4, levelH = 11, r0 = 7.5, r1 = 6, segments = 14, bands = bands })
	local y = info.topY
	-- lantern room: floor with a hatch at +X, a gallery railing, glass ring round the lamp, a dome
	local r = info.topRadius + 2.4
	towerKit:box(Vector3.new(r * 2 - 6, 1, r * 2), CFrame.new(-3, y + 0.5, 0), "Floor", { name = "GalleryFloor" })
	towerKit:box(Vector3.new(6, 1, r - 2), CFrame.new(r - 3, y + 0.5, (r + 2) / 2), "Floor", { name = "GalleryFloor" })
	towerKit:box(Vector3.new(6, 1, r - 2), CFrame.new(r - 3, y + 0.5, -(r + 2) / 2), "Floor", { name = "GalleryFloor" })
	for i = 0, 11 do
		local a1, a2 = i / 12 * math.pi * 2, (i + 1) / 12 * math.pi * 2
		Architecture.railing(towerKit, Vector3.new(math.sin(a1) * r, y + 1, math.cos(a1) * r), Vector3.new(math.sin(a2) * r, y + 1, math.cos(a2) * r), 3, "Iron", { postEvery = 6 })
	end
	local lampColor = if haunted then Color3.fromRGB(120, 255, 160) else Color3.fromRGB(255, 226, 160)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local p = Vector3.new(math.sin(a) * 3.2, y + 4, math.cos(a) * 3.2)
		if i ~= 4 then
			towerKit:box(Vector3.new(2.6, 5.6, 0.2), CFrame.lookAt(p, Vector3.new(0, y + 4, 0)), "Glass", { name = "LanternGlass" })
		end
		towerKit:box(Vector3.new(0.3, 6, 0.3), CFrame.new(Vector3.new(math.sin(a + 0.39) * 3.3, y + 4, math.cos(a + 0.39) * 3.3)), "Iron", { detail = true })
	end
	towerKit:box(Vector3.new(7.4, 0.6, 7.4), CFrame.new(0, y + 7.3, 0), "Iron", { name = "LanternRoof" })
	towerKit:ball(5, Vector3.new(0, y + 8, 0), if haunted then "Iron" else "Paint3", { detail = true, name = "Dome" })
	local lamp = towerKit:ball(2.4, Vector3.new(0, y + 3.4, 0), { Color = lampColor, Material = Enum.Material.Neon }, { detail = true, name = "Lamp" })
	towerKit:box(Vector3.new(1.4, 2, 1.4), CFrame.new(0, y + 1.8, 0), "Brass", { name = "LampPedestal" })
	towerKit:light(lamp, lampColor, 60, 2.2, false)
	-- the beam: a long faint neon cone pointing out to sea (static; Phase 2B can spin it)
	towerKit:box(Vector3.new(1.4, 1.4, 34), CFrame.new(0, y + 3.4, -19), { Color = lampColor, Material = Enum.Material.Neon, Transparency = 0.82 }, { detail = true, name = "Beam", shadow = false })
	towerKit:marker("Valuable", CFrame.new(-2, y + 1.5, 2), { Tier = 2 })
	towerKit:marker("Enemy", CFrame.new(0, 1.5, 0), { Group = "Keeper", Max = 1 })
	-- keeper's cottage (ruined when haunted) and landing stage
	local cottage = top:at(CFrame.new(-17, 0, -2) * CFrame.Angles(0, math.rad(30), 0))
	if haunted then
		cottage = cottage:styled(require(script.Parent.Parent.Styles).make("Ruin", { Damage = 0.75, Wall = require(script.Parent.Parent.Styles).Spectral.Wall, LitWindows = true, WindowLit = require(script.Parent.Parent.Styles).Spectral.WindowLit }))
	end
	Architecture.fishingHouse(cottage, { w = 13, d = 11, net = false, loot = 2, enemies = 1 })
	Architecture.pier(kit, Vector3.new(6, 0, -9), Vector3.new(6, 0, -48), 6, H + 0.6, { lamp = not haunted })
	Props.rock(kit, CFrame.new(28, 0, -6), 8)
	if haunted then
		Props.deadTree(top, CFrame.new(-6, 0, -8), 12, { color = Color3.fromRGB(150, 156, 160) })
		kit:emitter(Vector3.new(0, H + 2, 0), {
			Color = ColorSequence.new(Color3.fromRGB(190, 230, 226)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 16) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.85), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(8, 12),
			Rate = 3,
			Speed = NumberRange.new(0.5, 1.5),
			SpreadAngle = Vector2.new(180, 10),
			LightEmission = 0.2,
		}, Vector3.new(40, 1, 40))
	else
		Props.palm(top, CFrame.new(-10, 0, 22))
		Props.bush(top, CFrame.new(10, 0, -4))
	end
end

function Islands.graveyard(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 4, 34 }, { -22, -10, 16 }, { 20, -12, 14 } }, height = 4, beach = 7, top = "Ground" })
	local top = kit:at(CFrame.new(0, H, 0))
	-- low broken churchyard wall round the graves, a gap for the gate
	local wallKit = top:styled("Abandoned")
	local ring = 22
	for i = 0, 15 do
		local a1, a2 = i / 16 * math.pi * 2, (i + 1) / 16 * math.pi * 2
		if (i == 12 or i == 11) or kit:chance(0.2) then
			continue -- gate gap facing -Z, and a few collapsed stretches
		end
		local p1 = Vector3.new(math.sin(a1) * ring, 0, math.cos(a1) * ring + 2)
		local p2 = Vector3.new(math.sin(a2) * ring, 0, math.cos(a2) * ring + 2)
		local h = kit:rand(2.2, 3.6)
		wallKit:beam(p1 + Vector3.new(0, h / 2, 0), p2 + Vector3.new(0, h / 2, 0), 1.4, h, "Stone", { name = "GraveyardWall" })
	end
	-- graves in crooked rows, some opened
	for row = 0, 2 do
		for col = -3, 3 do
			local p = CFrame.new(col * 5 + kit:rand(-0.8, 0.8), 0, -10 + row * 8) * CFrame.Angles(0, kit:rand(-0.15, 0.15), 0)
			if kit:chance(0.2) then
				top:box(Vector3.new(2.6, 0.2, 5), p * CFrame.new(0, 0.02, 2.8), { Color = Color3.fromRGB(26, 22, 20), Material = Enum.Material.Ground }, { detail = true, name = "OpenGrave" })
				top:box(Vector3.new(2.4, 1, 3), p * CFrame.new(2.6, 0.5, 2.8), { Color = Color3.fromRGB(80, 66, 52), Material = Enum.Material.Ground }, { detail = true, name = "Spoil" })
				top:marker("Enemy", p * CFrame.new(0, 0.5, 2.8), { Group = "Graves", Kind = "Skeleton" })
				Props.gravestone(top, p, { mound = false })
			else
				Props.gravestone(top, p)
			end
		end
	end
	-- the ruined chapel at the back, dead trees, bones
	Architecture.chapel(top:styled(require(script.Parent.Parent.Styles).make("RuinedChapel", { Damage = 0.6, Wall = require(script.Parent.Parent.Styles).Base.Stone })):at(CFrame.new(0, 0, 17)), { floorY = 0.6 })
	for _, p in { Vector3.new(-16, 0, -2), Vector3.new(15, 0, 6), Vector3.new(-12, 0, 18), Vector3.new(20, 0, -14) } do
		Props.deadTree(top, CFrame.new(p), kit:rand(10, 16))
	end
	Props.bones(top, CFrame.new(-6, 0, 4), {})
	Props.bones(top, CFrame.new(9, 0, -4), { skull = false })
	top:lantern(CFrame.new(-3.5, 3, -19.5), { range = 18, color = Color3.fromRGB(170, 210, 255), brightness = 0.8 })
	top:box(Vector3.new(0.5, 3.6, 0.5), CFrame.new(-3.5, 1.8, -20.5), "DarkWood", { detail = true })
	top:marker("Loot", CFrame.new(-10, 0.5, -6), { Tier = 1 })
	top:marker("Loot", CFrame.new(10, 0.5, 2), { Tier = 1 })
	top:marker("Valuable", CFrame.new(0, 0.5, -2), { Tier = 2, Kind = "GraveGoods" })
	top:marker("Encounter", CFrame.new(0, 0.5, -18), { Kind = "GraveRise", Radius = 24 })
end

return Islands
