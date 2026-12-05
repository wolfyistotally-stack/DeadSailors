--!nonstrict
-- Rare and supernatural locations: memorable, strange, rewarding. Strong silhouettes from the sea, composition and
-- light over prop density. Sculptures (leviathan skull and ribs, the Colossus, idols) come from the Blender prop kit
-- with part-built fallbacks.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)
local Styles = require(script.Parent.Parent.Styles)

local Supernatural = {}

local rgb = Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function torch(kit, pos: Vector3, color: Color3?)
	kit:box(Vector3.new(0.6, 4, 0.6), CFrame.new(pos + Vector3.new(0, 2, 0)), "DarkWood", { detail = true })
	local f = kit:box(Vector3.new(0.9, 0.6, 0.9), CFrame.new(pos + Vector3.new(0, 4.2, 0)), "Ember", { detail = true, name = "Torch" })
	local fire = Instance.new("Fire")
	fire.Size = 2.5
	fire.Heat = 4
	fire.Color = color or rgb(255, 150, 60)
	fire.SecondaryColor = rgb(255, 60, 20)
	fire.Parent = f
	return f
end
Supernatural.torch = torch

-- Ancient temple island: a stepped temple in the jungle.
function Supernatural.temple(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 24, 62 }, { -44, 0, 30 }, { 44, 4, 30 }, { 0, 70, 36 } }, height = 3, beach = 9, top = "LeafyGrass" })
	Landforms.path(kit, Vector3.new(0, 0, -50), Vector3.new(0, 0, 2), 12, "Ground", H)
	local a = kit:styled("Ancient")
	local top = a:at(CFrame.new(0, H, 0))
	-- the stepped pyramid
	local base = top:at(CFrame.new(0, 0, 30))
	Architecture.steppedBase(base, 60, 50, 5, 3, 4, "Stone")
	-- processional stair up the front (rise 15 over run 21)
	top:stairs(Vector3.new(0, 0, 0.2), Vector3.new(0, 0, 1), 15, 10, "StoneDark", { tread = 1.4 })
	-- carved bands on the step faces
	for i = 0, 3 do
		local w = 60 - i * 8
		for _, side in { -1, 1 } do
			Architecture.carving(base, CFrame.new(side * (w / 4 + 3), i * 3 + 1.5, -25 + i * 4 - 0.4) * CFrame.Angles(0, math.rad(180), 0), w / 2 - 8, 2.4, { glyph = if i % 2 == 0 then "Glow" else "StoneDark", role = "Stone" })
		end
	end
	-- sanctum on the summit: columned front, flat roof, idol and altar inside
	local s = base:at(CFrame.new(0, 15, 6))
	Architecture.house(s, {
		w = 18, d = 12, h = 9, floorY = 0.2, plinth = false, roof = "Flat", role = "Stone",
		doors = { { side = "front", x = 0, w = 5, h = 7, kind = "arch", leaf = false } }, windows = {},
		loot = 2, lootTier = 3, enemies = 2, fuel = 0, name = "Sanctum",
	})
	for _, x in { -7, -3.5, 3.5, 7 } do
		Architecture.column(s, Vector3.new(x, 0.2, -8), 9, 1.6, {})
	end
	s:box(Vector3.new(19, 1.2, 4), CFrame.new(0, 9.4, -8), "Stone", { name = "Entablature" })
	Props.idol(s, CFrame.new(0, 1.8, 3.4), 4)
	s:box(Vector3.new(6, 1.6, 3), CFrame.new(0, 1, 3.4), "StoneDark", { name = "Altar" })
	local glow = s:box(Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, 7.5, 2), { Color = rgb(120, 255, 190), Material = Enum.Material.Neon }, { detail = true })
	s:light(glow, rgb(120, 255, 190), 20, 1.2)
	s:marker("Valuable", CFrame.new(0, 2.8, 3.4), { Tier = 3, Kind = "Idol", Cursed = true })
	s:marker("Boss", CFrame.new(0, 0.5, -2), { Kind = "HighPriest" })
	-- the avenue of carved pillars leading from the beach
	for i = 0, 4 do
		for _, x in { -9, 9 } do
			local broken = (i + (if x < 0 then 0 else 1)) % 3 == 0
			Architecture.column(top, Vector3.new(x, 0, -44 + i * 9), if broken then 8 else 14, 2.4, { broken = broken, tilt = CFrame.Angles(math.rad(a:rand(-4, 4)), 0, math.rad(a:rand(-4, 4))) })
		end
	end
	torch(top, Vector3.new(-6.5, 15 + 0, 21), rgb(120, 255, 180))
	torch(top, Vector3.new(6.5, 15, 21), rgb(120, 255, 180))
	-- side shrines
	for _, x in { -38, 38 } do
		local sh = top:at(CFrame.new(x, 0, 12))
		Architecture.steppedBase(sh, 12, 12, 2, 1.2, 1.5, "Stone")
		Props.idol(sh, CFrame.new(0, 2.4, 0), 3)
		for _, cx in { -4, 4 } do
			Architecture.column(sh, Vector3.new(cx, 2.4, -3), 8, 1.4, { broken = cx > 0 })
		end
		sh:marker("Valuable", CFrame.new(0, 3, 1.5), { Tier = 2 })
	end
	-- jungle and creepers
	for _, p in { Vector3.new(-50, 0, 40), Vector3.new(48, 0, 44), Vector3.new(-30, 0, 62), Vector3.new(30, 0, 66), Vector3.new(-56, 0, 8), Vector3.new(54, 0, 2), Vector3.new(0, 0, 76) } do
		Props.tree(top, CFrame.new(p), a:rand(18, 24))
	end
	for _ = 1, 14 do
		Props.bush(top, CFrame.new(a:rand(-60, 60), 0, a:rand(-20, 70)))
	end
	for _ = 1, 10 do
		local i = a:int(0, 4)
		base:ball(a:rand(1.5, 3), Vector3.new(a:rand(-26 + i * 4, 26 - i * 4), i * 3 + 3, -25 + i * 4), "Weed", { detail = true })
	end
	top:marker("Enemy", CFrame.new(0, 0.5, -20), { Group = "Avenue", Max = 4, Kind = "Cultist" })
	top:marker("Encounter", CFrame.new(0, 0.5, -6), { Kind = "TempleWard", Radius = 30 })
end

-- Leviathan graveyard: exposed seabed and the skeletons of things far bigger than the ship.
function Supernatural.leviathanGraveyard(kit)
	Landforms.flats(kit, { { 0, 0, 92 }, { -80, 30, 54 }, { 80, 30, 50 }, { 0, -80, 44 }, { -40, 90, 40 } }, 2, "Mud", "Slate")
	-- tide pools
	for _, p in { { -30, -20, 10 }, { 40, -40, 8 }, { 20, 60, 12 } } do
		kit:terrainCylinder(p[1], p[2], -1, 1.4, p[3], "Water")
	end
	local g = kit:at(CFrame.new(0, 2, 0))
	-- the great skeleton: a spine curving from the sea onto the flats, ribs either side, the skull at the head
	local spine = {}
	for i = 0, 20 do
		local t = i / 20
		local x = -150 + t * 200
		local z = -60 + math.sin(t * math.pi * 0.9) * 50 + t * 70
		local y = -6 + math.sin(math.min(t * 1.6, 1) * math.pi * 0.5) * 8
		table.insert(spine, Vector3.new(x, y, z))
	end
	for i = 1, #spine - 1 do
		local p0, p1 = spine[i], spine[i + 1]
		local dir = (p1 - p0).Unit
		local mid = (p0 + p1) / 2
		if g:hasMesh("bone_vertebra") then
			g:mesh("bone_vertebra", CFrame.lookAt(mid, mid + dir) * CFrame.Angles(0, math.rad(90), 0), { scale = 1.4, color = rgb(206, 196, 170), collide = "Hull" })
		else
			g:beam(p0, p1, 4.2, 4.2, "Bone", { name = "Vertebra" })
			g:ball(6, p0, "Bone", { detail = true })
		end
		-- ribs over the middle of the spine (the walkable cathedral)
		if i >= 6 and i <= 15 then
			local size = 36 - math.abs(i - 10) * 2.6
			local side = dir:Cross(Vector3.yAxis).Unit
			for _, s in { -1, 1 } do
				local cf = CFrame.lookAt(mid, mid + side * s) * CFrame.Angles(0, math.rad(90), 0)
				Props.rib(g, CFrame.new(mid) * CFrame.fromMatrix(Vector3.zero, side * s, Vector3.yAxis), size, {})
				local _ = cf
			end
		end
	end
	-- the skull
	local head = spine[#spine]
	local dirH = (spine[#spine] - spine[#spine - 1]).Unit
	local skullCf = CFrame.lookAt(head + dirH * 34 + Vector3.new(0, 4, 0), head + dirH * 80 + Vector3.new(0, 4, 0))
	if g:hasMesh("leviathan_skull") then
		g:mesh("leviathan_skull", skullCf, { scale = 1, color = rgb(214, 204, 176), collide = "Default" })
	else
		g:box(Vector3.new(34, 18, 60), skullCf * CFrame.new(0, 5, 0), "Bone", { name = "Skull" })
		g:wedge(Vector3.new(30, 12, 26), skullCf * CFrame.new(0, 8, -42), "Bone", { name = "Snout" })
		for _, s in { -1, 1 } do
			g:ball(10, (skullCf * CFrame.new(s * 12, 10, -10)).Position, { Color = rgb(20, 18, 16), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "EyeSocket" })
		end
	end
	g:marker("Valuable", skullCf * CFrame.new(0, 0.5, 6), { Tier = 3, Kind = "LeviathanPearl" })
	-- a second, smaller skeleton half sunk, tusks and teeth, dead fish, an anchor chain
	for i = 0, 5 do
		Props.rib(g, CFrame.new(90 - i * 7, -1, -70 + i * 2) * CFrame.Angles(0, math.rad(80), math.rad(-20)), 18, {})
	end
	for _ = 1, 8 do
		local p = Vector3.new(g:rand(-100, 100), 0, g:rand(-80, 100))
		g:wedge(Vector3.new(2, g:rand(6, 12), 3), CFrame.new(p) * CFrame.Angles(math.rad(g:rand(-25, 25)), g:rand(0, 6), 0) * CFrame.new(0, 3, 0), "Bone", { name = "Tooth" })
	end
	for _ = 1, 16 do
		local p = Vector3.new(g:rand(-110, 110), 0.2, g:rand(-90, 110))
		g:box(Vector3.new(0.8, 0.4, g:rand(1.6, 3)), CFrame.new(p) * CFrame.Angles(0, g:rand(0, 6), math.rad(90)), { Color = rgb(150, 160, 150), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "DeadFish" })
	end
	Props.anchor(g, CFrame.new(-60, 0, 30) * CFrame.Angles(math.rad(70), 0.4, 0), 9)
	g:marker("Loot", CFrame.new(-20, 0.5, 0), { Tier = 2 })
	g:marker("Loot", CFrame.new(30, 0.5, 30), { Tier = 2 })
	g:marker("Enemy", CFrame.new(0, 0.5, 20), { Group = "Scavengers", Max = 4, Kind = "DeepOne" })
	g:marker("Encounter", CFrame.new(0, 0.5, 0), { Kind = "LeviathanBones", Radius = 120 })
	kit.shared.root:SetAttribute("Supernatural", true)
end

-- Abandoned research facility: an oceanographic station on piles.
function Supernatural.research(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 40, 34 }, { -30, 50, 18 } }, height = 4, beach = 6, top = "Rock" })
	local st = kit:styled("Research")
	-- the station platform on piles over the water, joined to the rock
	Architecture.platform(st, 70, 44, 6, { legBottom = -20, legD = 2, gaps = { front = { x = -20, w = 4 }, back = { x = 0, w = 6 } } })
	-- laboratory hall
	local lab = st:at(CFrame.new(-10, 6, 4))
	Architecture.house(lab, {
		w = 30, d = 18, h = 11, floorY = 0.2, plinth = false, roof = "Gable", ridge = "X", pitch = 22, role = "Wall",
		doors = { { side = "front", x = 6, w = 5, h = 8 } },
		windows = { { side = "front", x = -8, w = 4, h = 3.5, sill = 3.4 }, { side = "front", x = -2, w = 4, h = 3.5, sill = 3.4 }, { side = "back", x = -8 }, { side = "back", x = 0 }, { side = "back", x = 8 }, { side = "left", x = 0 }, { side = "right", x = 0 } },
		loot = 3, lootTier = 2, enemies = 2, fuel = 1, name = "Laboratory",
	})
	-- specimen tanks along the back wall: glass over green liquid, something curled inside
	for i = -2, 2 do
		local t = lab:at(CFrame.new(i * 5, 0.2, 5.6))
		t:box(Vector3.new(3.2, 0.6, 3.2), CFrame.new(0, 0.3, 0), "Brass", { name = "TankBase" })
		t:cyl(4.4, 2.8, CFrame.new(0, 2.8, 0) * UPRIGHT, { Color = rgb(90, 220, 160), Material = Enum.Material.Neon, Transparency = 0.55 }, { detail = true, name = "TankFluid" })
		t:cyl(4.8, 3.1, CFrame.new(0, 2.9, 0) * UPRIGHT, "Glass", { name = "TankGlass" })
		if i % 2 == 0 then
			for j = 1, 3 do
				t:cyl(2.2, 0.35, CFrame.new(math.sin(j * 2) * 0.5, 2.4 + j * 0.4, math.cos(j * 2) * 0.5) * CFrame.Angles(j, j * 0.7, 0.4), { Color = rgb(70, 40, 60), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "Specimen" })
			end
		end
	end
	local tankGlow = lab:box(Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 5.8, 5.6), { Color = rgb(90, 220, 160), Material = Enum.Material.Neon }, { detail = true })
	lab:light(tankGlow, rgb(110, 255, 180), 22, 1)
	Props.workbench(lab, CFrame.new(-8, 0.2, -4))
	Props.machinery(lab, CFrame.new(9, 0.2, -3))
	lab:sign("SOUNDINGS — 1,400 fathoms. Signal persists. Do not descend.", CFrame.new(-12, 6, 8.6), Vector2.new(9, 2.4), { textColor = rgb(40, 34, 30), role = "Paint1" })
	lab:marker("Interaction", CFrame.new(-12, 4, 7.6), { Kind = "Lore", Note = "Soundings" })
	lab:marker("Valuable", CFrame.new(-8, 3.6, -4), { Tier = 3, Kind = "ExperimentalEquipment" })
	-- wireless hut and its mast
	local hut = st:at(CFrame.new(22, 6, -6))
	Architecture.shack(hut, { w = 10, d = 9, h = 8, loot = 1, enemies = 0 })
	hut:box(Vector3.new(3, 2.4, 1.6), CFrame.new(0, 3.6, 2.6), "Brass", { name = "Wireless" })
	hut:marker("Interaction", CFrame.new(0, 4, 2), { Kind = "Lore", Note = "WirelessLog" })
	local mast = st:at(CFrame.new(28, 6, 14))
	if mast:hasMesh("env_radio_mast") then
		mast:mesh("env_radio_mast", CFrame.new(), { collide = "Box", scale = 0.8 })
	else
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				mast:beam(Vector3.new(sx * 2.5, 0, sz * 2.5), Vector3.new(sx * 0.4, 34, sz * 0.4), 0.4, 0.4, "Metal", { name = "MastLeg" })
			end
		end
		mast:rod(Vector3.new(0, 34, 0), Vector3.new(-30, 6, 6), 0.12, "Rope", { detail = true })
	end
	-- sounding winch: a drum and a boom out over the water, cable into the deep
	local w = st:at(CFrame.new(-10, 6, -20))
	w:cyl(3.6, 3, CFrame.new(0, 2.2, 0), "Iron", { name = "WinchDrum" })
	w:box(Vector3.new(4.4, 1.4, 2.4), CFrame.new(0, 0.7, 0), "Metal", { name = "WinchBase" })
	w:beam(Vector3.new(0, 1, -0.6), Vector3.new(0, 9, -12), 0.6, 0.6, "Metal", { detail = true, name = "Boom" })
	w:rod(Vector3.new(0, 9, -12), Vector3.new(0, -20, -12), 0.12, "Iron", { detail = true, name = "Cable" })
	-- dive platform at the waterline with a ladder up
	st:box(Vector3.new(10, 0.8, 8), CFrame.new(-20, 1.2, -28), "Floor", { name = "DivePlatform" })
	st:ladder(Vector3.new(-20, 1.6, -22.6), 4.6, Vector3.new(0, 0, 1), { role = "Iron" })
	st:box(Vector3.new(1.8, 2.6, 1.8), CFrame.new(-23, 2.9, -28), "Brass", { name = "DivingHelmetStand" })
	st:ball(1.8, Vector3.new(-23, 4.9, -28), "Brass", { detail = true, name = "DivingHelmet" })
	st:marker("Valuable", CFrame.new(-23, 3, -26), { Tier = 3, Kind = "DivingSuit" })
	st:marker("Dock", CFrame.new(-20, 0, -34), { Kind = "Pier" })
	-- walkway up onto the rock
	Architecture.walkway(st, Vector3.new(0, 0, 22), Vector3.new(0, 0, 30), 5, 6)
	Props.crateStack(st, CFrame.new(10, 6, 16), 3)
	Props.barrelStack(st, CFrame.new(-28, 6, 14), 2, { pyramid = false })
	st:marker("Fuel", CFrame.new(-28, 7, 14), { Kind = "Barrel", Count = 2 })
	st:marker("Enemy", CFrame.new(0, 6.5, -10), { Group = "Station", Max = 3 })
	st:marker("Encounter", CFrame.new(-10, 0, -20), { Kind = "SignalFromBelow" })
	Props.lampPost(st, CFrame.new(0, 6, -20), 7, { range = 18, brightness = 0.9 })
end

-- Sunken village: stone houses drowned to their upper floors, a leaning bell tower, beams between the roofs.
function Supernatural.sunkenVillage(kit, variant)
	-- a shallow drowned shelf (seabed at -7) so the ruins stand in water rather than in the deep
	kit:terrainCylinder(0, 0, -26, -7, 95, "Mud")
	local st = kit:styled(variant.Style or "Sunken")
	local houses = {
		{ Vector3.new(-40, 0, -20), 20, 14, 0.4 },
		{ Vector3.new(-8, 0, -28), 16, 12, -0.2 },
		{ Vector3.new(30, 0, -18), 18, 14, 0.3 },
		{ Vector3.new(-36, 0, 22), 18, 14, -0.5 },
		{ Vector3.new(4, 0, 18), 22, 16, 0.1 },
		{ Vector3.new(44, 0, 24), 16, 12, -0.3 },
	}
	for i, h in houses do
		local k = st:at(CFrame.new(h[1]) * CFrame.Angles(0, h[4], math.rad(st:rand(-3, 3))))
		-- the ground floor is under water: the stone plinth rises from the drowned street to the upper floor (y 1.2)
		Architecture.house(k, {
			w = h[2], d = h[3], h = 9, floorY = 1.2, role = "Stone", roof = "Gable", ridge = if i % 2 == 0 then "X" else "Z", pitch = 38,
			doors = { { side = "front", x = 0, w = 4, h = 6.5, kind = "door", leaf = false } },
			windows = { { side = "left", x = 0, w = 2.4, h = 2.4, sill = 3 }, { side = "right", x = 0, w = 2.4, h = 2.4, sill = 3 }, { side = "back", x = 2, w = 2.4, h = 2.4, sill = 3 } },
			loot = 2, lootTier = 2, enemies = 1, fuel = 1, name = "DrownedHouse",
		})
		k:box(Vector3.new(h[2] + 1, 8, h[3] + 1), CFrame.new(0, -6.5, 0), "Foundation", { name = "DrownedStorey" })
		for _ = 1, 4 do
			k:ball(k:rand(1, 2.4), Vector3.new(k:rand(-h[2] / 2, h[2] / 2), k:rand(-1, 3), -h[3] / 2 - 0.4), "Weed", { detail = true })
		end
	end
	-- roofs of houses that sank deeper: just ridges breaking the surface
	for _, p in { Vector3.new(-62, -8, -2), Vector3.new(64, -8, -4), Vector3.new(-12, -8, 52) } do
		Architecture.gableRoof(st:at(CFrame.new(p) * CFrame.Angles(0, st:rand(0, 3), 0)), 14, 12, 6.5, { pitch = 40 })
	end
	-- the bell tower, leaning, its bell still hanging
	local tower = st:at(CFrame.new(10, -7, -2) * CFrame.Angles(math.rad(7), 0, math.rad(5)))
	Architecture.stoneTower(tower, { size = 9, height = 30, role = "Stone", door = false })
	tower:ball(3, Vector3.new(0, 27, 0), "Brass", { detail = true, name = "Bell" })
	tower:marker("Valuable", CFrame.new(0, 30.5, 0), { Tier = 3, Kind = "ChurchSilver" })
	-- walkways of fallen beams between the upper floors
	local links = { { 1, 2 }, { 2, 3 }, { 1, 4 }, { 4, 5 }, { 5, 6 }, { 2, 5 }, { 3, 6 } }
	for _, l in links do
		local a, b = houses[l[1]][1], houses[l[2]][1]
		local dir = (b - a).Unit
		local p0 = a + dir * (houses[l[1]][2] / 2 + 0.5)
		local p1 = b - dir * (houses[l[2]][2] / 2 + 0.5)
		Architecture.walkway(st, p0, p1, 3, 1.6, { pileDepth = 8, role = "DarkWood" })
	end
	require(script.Parent.Settlements).mist(st, Vector3.new(0, 1.5, 0), Vector3.new(140, 1, 140), rgb(150, 180, 170))
	st:marker("Enemy", CFrame.new(0, 0, 0), { Group = "Water", Max = 6, Kind = "DeepOne", Water = true })
	st:marker("Encounter", CFrame.new(0, 0, 0), { Kind = "DrownedBells", Radius = 70 })
	st:marker("Dock", CFrame.new(-8, 0, -45), { Kind = "Rooftops" })
end

-- Crystal island: violet and cyan crystal spires through the rock and a glowing grotto.
function Supernatural.crystal(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 10, 44 }, { -30, -10, 22 }, { 30, -6, 22 }, { 10, 40, 26 } }, height = 4, beach = 8, top = "Limestone", hills = { { 8, 26, 26, 14, "Rock" }, { -20, 30, 18, 9, "Rock" } } })
	Landforms.tunnel(kit, { Vector3.new(4, H, 4), Vector3.new(6, H, 16) }, 5, "Rock")
	Landforms.chamber(kit, Vector3.new(8, H, 26), 11, "Rock")
	local top = kit:at(CFrame.new(0, H, 0))
	local colors = { rgb(176, 120, 255), rgb(110, 200, 255), rgb(220, 140, 255) }
	-- big spires round the island, clusters in the grotto
	for _, c in { { -24, 10, 22 }, { 26, 8, 18 }, { -10, -14, 14 }, { 34, 30, 26 }, { -34, 36, 20 }, { 0, 52, 16 } } do
		Props.crystal(top, CFrame.new(c[1], 0, c[2]), c[3], { color = kit:pick(colors), asset = "crystal_spire" })
	end
	for _ = 1, 10 do
		Props.crystal(top, CFrame.new(kit:rand(-40, 40), 0, kit:rand(-20, 50)), kit:rand(3, 7), { color = kit:pick(colors), asset = "crystal_cluster" })
	end
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		Props.crystal(top, CFrame.new(8 + math.cos(a) * 8, 0, 26 + math.sin(a) * 8), kit:rand(4, 8), { color = kit:pick(colors), asset = "crystal_cluster" })
		top:marker("Valuable", CFrame.new(8 + math.cos(a) * 6, 0.5, 26 + math.sin(a) * 6), { Tier = 3, Kind = "Crystal" })
	end
	for _, p in { Vector3.new(8, 5, 26), Vector3.new(-24, 10, 10), Vector3.new(26, 9, 8) } do
		local g = top:box(Vector3.new(0.6, 0.6, 0.6), CFrame.new(p), { Color = rgb(190, 140, 255), Material = Enum.Material.Neon }, { detail = true })
		top:light(g, rgb(190, 140, 255), 26, 1.4)
	end
	Props.rock(kit, CFrame.new(-44, 0, 20), 8, { color = rgb(90, 84, 110) })
	top:marker("Loot", CFrame.new(-8, 0.5, -6), { Tier = 1 })
	top:marker("Enemy", CFrame.new(8, 0.5, 20), { Group = "Grotto", Max = 2 })
end

-- Treasure island: the skull rock above a palm cove, a marked trail, the hoard behind a rockfall.
-- Variant.Golden: the Enchanted Sea's golden version.
function Supernatural.treasure(kit, variant)
	local golden = variant.Golden == true
	local H = Landforms.island(kit, { lobes = { { 0, 20, 52 }, { -36, -6, 24 }, { 36, -4, 24 }, { 0, 60, 30 } }, height = 3, beach = 12, top = if golden then "Limestone" else "Grass", hills = { { 0, 50, 22, 8, "Rock" } } })
	local top = kit:at(CFrame.new(0, H, 0))
	local skullColors = if golden then { SkullStone = rgb(226, 186, 96), SkullShade = rgb(190, 146, 64), PirStone = rgb(170, 140, 80), PirStoneDark = rgb(130, 104, 60), RockDark = rgb(120, 96, 58), Moss = rgb(200, 170, 80) } else nil
	local skullCf = CFrame.new(0, 2, 44) * CFrame.Angles(0, math.rad(180), 0)
	if top:hasMesh("pir_skull_rock") then
		top:mesh("pir_skull_rock", skullCf, { collide = "Default", pieceColors = skullColors })
	else
		top:ball(36, Vector3.new(0, 18, 46), if golden then "Gold" else "Stone", { name = "SkullRock" })
		for _, s in { -1, 1 } do
			top:ball(9, Vector3.new(s * 8, 22, 30), { Color = rgb(16, 14, 14), Material = Enum.Material.SmoothPlastic }, { detail = true })
		end
	end
	-- the hoard in the skull's mouth, behind a rockfall you climb over
	Props.rubble(top, CFrame.new(0, 0, 24), 9, "Stone")
	top:box(Vector3.new(12, 3, 3), CFrame.new(0, 1.5, 25), "StoneDark", { name = "Rockfall" })
	Props.goldPile(top, CFrame.new(0, 0, 31), if golden then 5 else 3)
	for i = -2, 2 do
		top:marker("Valuable", CFrame.new(i * 2.4, 0.5, 31), { Tier = 3, Hidden = true, Kind = "Hoard" })
	end
	if top:hasMesh("pir_crates") then
		top:mesh("pir_crates", CFrame.new(8, 0, 30), { scale = 0.7 })
	end
	-- palms (Boat Rivals palm cluster), a trail of stones and torches, a wrecked longboat
	if top:hasMesh("pir_palms") then
		top:mesh("pir_palms", CFrame.new(-30, 0, 8), { collide = "Box", pieceColors = if golden then { Foliage = rgb(220, 186, 80), FoliageDark = rgb(196, 150, 60), PalmYellow = rgb(236, 206, 110) } else nil })
		top:mesh("pir_palms", CFrame.new(32, 0, 14) * CFrame.Angles(0, 2, 0), { collide = "Box", pieceColors = if golden then { Foliage = rgb(220, 186, 80), FoliageDark = rgb(196, 150, 60), PalmYellow = rgb(236, 206, 110) } else nil })
	else
		Props.palm(top, CFrame.new(-30, 0, 8))
		Props.palm(top, CFrame.new(32, 0, 14))
	end
	for i = 0, 5 do
		local p = Vector3.new(math.sin(i) * 4, 0, -24 + i * 8)
		top:box(Vector3.new(1.6, 0.8, 1.2), CFrame.new(p) * CFrame.Angles(0, i, 0), "Stone", { detail = true, name = "TrailStone" })
		if i % 2 == 1 then
			torch(top, p + Vector3.new(3, 0, 0))
		end
	end
	Props.lifeboat(kit, CFrame.new(-14, 0.8, -40) * CFrame.Angles(math.rad(-6), math.rad(150), math.rad(18)))
	Props.bones(top, CFrame.new(-6, 0, -14), {})
	Props.signPost(top, CFrame.new(5, 0, -26) * CFrame.Angles(0, math.rad(180), 0), "DEAD MEN TELL NO TALES")
	if golden then
		for _ = 1, 6 do
			Props.goldPile(top, CFrame.new(kit:rand(-30, 30), 0, kit:rand(-20, 20)), kit:rand(1, 2))
		end
		local g = top:box(Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 4, 30), "Gold", { detail = true })
		top:light(g, rgb(255, 210, 120), 28, 1.6)
	end
	top:marker("Enemy", CFrame.new(0, 0.5, 18), { Group = "Guardians", Max = 4, Dormant = true })
	top:marker("Encounter", CFrame.new(0, 0.5, 20), { Kind = "HoardCurse", Radius = 20 })
end

-- Island of the Colossus: a hooded colossus half buried in a steep island, one arm raised.
function Supernatural.colossus(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 18, 62 }, { -36, -18, 30 }, { 34, -22, 26 } }, height = 6, beach = 10, top = "Grass", hills = { { 0, 36, 44, 22, "Rock" } } })
	Landforms.path(kit, Vector3.new(0, 0, -40), Vector3.new(0, 0, 4), 8, "Ground", H)
	local top = kit:at(CFrame.new(0, H, 0))
	-- the statue stands buried to the knees in the hill, facing the sea (-Z)
	local base = CFrame.new(0, 4, 30)
	if top:hasMesh("colossus") then
		top:mesh("colossus", base, { collide = "Hull", color = rgb(104, 108, 100), material = Enum.Material.Slate })
	else
		local s = top:at(base)
		s:cyl(60, 40, CFrame.new(0, 30, 0) * UPRIGHT, "Stone", { name = "Robe" })
		s:box(Vector3.new(34, 36, 20), CFrame.new(0, 76, 0), "Stone", { name = "Torso" })
		s:ball(26, Vector3.new(0, 104, 0), "Stone", { name = "Hood" })
		s:box(Vector3.new(16, 18, 2), CFrame.new(0, 102, -11.2), { Color = rgb(12, 12, 14), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "FaceShadow" })
		s:beam(Vector3.new(16, 86, 0), Vector3.new(26, 128, -12), 9, 9, "Stone", { name = "RaisedArm" })
		s:beam(Vector3.new(-16, 86, 0), Vector3.new(-20, 60, -6), 9, 9, "Stone", { name = "Arm" })
	end
	-- eyes that glow faintly in the hood
	for _, x in { -3.6, 3.6 } do
		local eye = top:box(Vector3.new(1.4, 0.8, 0.4), CFrame.new(x, 4 + 104, 30 - 11.6), { Color = rgb(150, 255, 210), Material = Enum.Material.Neon }, { detail = true, name = "Eye" })
		if x < 0 then
			top:light(eye, rgb(150, 255, 210), 40, 1)
		end
	end
	-- the broken hand on the beach (sculpted when the mesh exists)
	local hand = CFrame.new(-22, -1, -20) * CFrame.Angles(math.rad(-12), math.rad(40), math.rad(70))
	if top:hasMesh("colossus_hand") then
		top:mesh("colossus_hand", hand, { collide = "Hull", color = rgb(104, 108, 100), material = Enum.Material.Slate })
	else
		local hk = top:at(hand)
		hk:box(Vector3.new(14, 6, 12), CFrame.new(0, 3, 0), "Stone", { name = "Palm" })
		for i = -2, 1 do
			hk:box(Vector3.new(2.6, 2.6, 9), CFrame.new(i * 3.2 + 1.6, 3, -10), "Stone", { name = "Finger" })
		end
	end
	-- a stone stair up the hill to the plinth at the statue's knees, carved stones, offerings
	top:stairs(Vector3.new(0, 0, 4), Vector3.new(0, 0, 1), 14, 6, "Stone", { tread = 1.2 })
	top:box(Vector3.new(20, 2, 10), CFrame.new(0, 13, 26), "Stone", { name = "Plinth" })
	Architecture.carving(top:styled("Ancient"), CFrame.new(0, 7, 21.4) * CFrame.Angles(0, math.rad(180), 0), 16, 10, { glyph = "Glow" })
	Props.idol(top, CFrame.new(-6, 14, 24), 2.4)
	Props.idol(top, CFrame.new(6, 14, 24), 2.4)
	top:marker("Valuable", CFrame.new(0, 14.5, 24), { Tier = 3, Kind = "Relic", Cursed = true })
	top:marker("Encounter", CFrame.new(0, 14, 20), { Kind = "Colossus", Radius = 60 })
	top:marker("Enemy", CFrame.new(0, 0.5, -10), { Group = "Pilgrims", Max = 4, Kind = "Cultist" })
	Props.rock(kit, CFrame.new(40, 0, -20), 10)
	Props.rock(kit, CFrame.new(-50, 0, 0), 9)
	for _, p in { Vector3.new(-30, 0, 4), Vector3.new(28, 0, 0), Vector3.new(-16, 0, 50) } do
		Props.deadTree(top, CFrame.new(p), 14)
	end
	kit.shared.root:SetAttribute("Supernatural", true)
end

return Supernatural
