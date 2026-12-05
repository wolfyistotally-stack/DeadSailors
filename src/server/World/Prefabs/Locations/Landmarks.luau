--!nonstrict
-- The two story landmarks: Dagon's Island (after Lovecraft's "Dagon": a vast slimy upheaval of the sea floor, black mire,
-- rotting fish, and a monolith carved with fish-men above a chasm of water) and R'lyeh (the corpse-city at the end of
-- the voyage). No encounters yet: Boss / Encounter markers reserve the space.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)

local Landmarks = {}

local rgb = Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local GLOW = rgb(110, 255, 200)

local function fog(kit, pos: Vector3, area: Vector3, color: Color3, rate: number?)
	kit:emitter(pos, {
		Color = ColorSequence.new(color),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 10), NumberSequenceKeypoint.new(1, 20) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.92), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(10, 16),
		Rate = rate or 4,
		Speed = NumberRange.new(0.5, 1.5),
		SpreadAngle = Vector2.new(180, 4),
		LightEmission = 0,
	}, area)
end

-- A rough block (rock or ruin) at a skewed angle.
local function slab(kit, size: Vector3, cf: CFrame, role: any, opt: any?)
	return kit:box(size, cf, role, opt)
end

-- Monolith: the sculpted mesh, or a carved basalt slab with fish-men reliefs.
local function monolith(kit, cf: CFrame, height: number)
	if kit:hasMesh("monolith_dagon") then
		kit:mesh("monolith_dagon", cf, { scale = height / 60, color = rgb(46, 52, 50), material = Enum.Material.Basalt, collide = "Hull" })
		return
	end
	local k = kit:at(cf)
	local w, d = height * 0.24, height * 0.1
	k:box(Vector3.new(w, height, d), CFrame.new(0, height / 2, 0) * CFrame.Angles(math.rad(3), 0, math.rad(-2)), "StoneDark", { name = "Monolith" })
	k:wedge(Vector3.new(d, height * 0.08, w), CFrame.new(0, height + height * 0.04, 0) * CFrame.Angles(0, math.rad(90), 0), "StoneDark", { detail = true })
	-- reliefs: rows of hunched fish-man figures and wave glyphs
	for row = 1, 4 do
		local y = height * (0.15 + row * 0.17)
		for i = -1, 1 do
			local f = CFrame.new(i * w * 0.28, y, -d / 2 - 0.3)
			k:box(Vector3.new(w * 0.12, height * 0.09, 0.6), f, "Stone", { detail = true, name = "Relief" })
			k:ball(w * 0.1, (f * CFrame.new(0, height * 0.06, -0.1)).Position, "Stone", { detail = true })
			k:box(Vector3.new(w * 0.2, 0.5, 0.5), f * CFrame.new(0, -height * 0.05, 0) * CFrame.Angles(0, 0, math.rad(20 * i)), "Stone", { detail = true })
		end
		Architecture.carving(k, CFrame.new(0, y - height * 0.08, -d / 2 - 0.2), w * 0.9, 1.6, { glyph = if row == 2 then "Glow" else "StoneDark", role = "StoneDark" })
	end
end

function Landmarks.dagon(kit)
	local a = kit:styled("Ancient")
	-- the upheaval: black mud flats over a slate edge, low mounds
	Landforms.flats(kit, { { 0, 0, 200 }, { -150, -80, 110 }, { 150, -60, 110 }, { -120, 140, 110 }, { 140, 150, 100 }, { 0, -180, 80 } }, 2.5, "Mud", "Slate")
	for _ = 1, 22 do
		local p = Vector3.new(a:rand(-220, 220), 0, a:rand(-200, 220))
		if math.abs(p.X) < 26 and p.Z < 60 then
			continue -- keep the causeway clear
		end
		kit:terrainBall(Vector3.new(p.X, 2.5 - a:rand(4, 9), p.Z), a:rand(8, 16), "Mud")
	end
	-- the ridge the monolith stands on (rising toward +Z) and the chasm of water behind it
	for i = 0, 7 do
		local t = i / 7
		kit:terrainBall(Vector3.new(math.sin(t * 3) * 14, -18 + t * 34, 50 + t * 80), 30 - t * 6, if i % 2 == 0 then "Basalt" else "Slate")
	end
	kit:terrainBall(Vector3.new(-60, -10, 120), 34, "Basalt")
	kit:terrainBall(Vector3.new(60, -12, 110), 32, "Slate")
	local ridgeTop = 26
	kit:terrainCylinder(0, 130, ridgeTop - 4, ridgeTop, 34, "Slate")
	-- the chasm: carved out and flooded at sea level, where the thing will rise
	kit:terrainBall(Vector3.new(0, -10, 215), 62, "Air")
	kit:terrainCylinder(0, 215, -26, 0, 58, "Water")
	kit:terrainCylinder(0, 215, -30, -26, 64, "Mud")
	-- the route: a basalt causeway from the beach winding to the foot of the ridge, then steps up its face
	local route = { Vector3.new(0, 0, -240), Vector3.new(-18, 0, -170), Vector3.new(12, 0, -100), Vector3.new(-10, 0, -30), Vector3.new(4, 0, 40) }
	for i = 1, #route - 1 do
		Landforms.path(kit, route[i], route[i + 1], 12, "Basalt", 3.2)
	end
	local steps = a:at(CFrame.new(2, 0, 44))
	steps:stairs(Vector3.new(0, 2.5, 0), Vector3.new(0, 0, 1), ridgeTop - 2.5, 10, "StoneDark", { tread = 2.2, stepHeight = 1.2 })
	-- the monolith at the crest, facing the sea it came from; glyph glow
	local crest = a:at(CFrame.new(0, ridgeTop, 140))
	monolith(crest, CFrame.Angles(0, math.rad(180), 0), 62)
	crest:box(Vector3.new(26, 3, 14), CFrame.new(0, 1.5, 0), "StoneDark", { name = "Plinth" })
	local glow = crest:box(Vector3.new(1, 1, 1), CFrame.new(0, 20, -9), { Color = GLOW, Material = Enum.Material.Neon }, { detail = true })
	crest:light(glow, GLOW, 50, 1.2)
	crest:marker("Valuable", CFrame.new(0, 3.5, -8), { Tier = 4, Kind = "MonolithOffering" })
	crest:marker("Encounter", CFrame.new(0, 0.5, 20), { Kind = "DagonArena", Radius = 70 })
	a:marker("Boss", CFrame.new(0, 0, 215), { Kind = "Dagon", Radius = 58 })
	a:marker("Encounter", CFrame.new(0, 0, 215), { Kind = "DagonEmerges" })
	-- unnatural rock: leaning basalt columns, a natural arch, toothed spires
	for _ = 1, 12 do
		local p = Vector3.new(a:rand(-200, 200), 0, a:rand(-180, 200))
		if math.abs(p.X) < 30 and p.Z < 140 then
			continue
		end
		local h = a:rand(14, 36)
		for j = 1, a:int(3, 6) do
			local off = Vector3.new(a:rand(-5, 5), 0, a:rand(-5, 5))
			slab(a, Vector3.new(a:rand(3, 5), h * a:rand(0.5, 1), a:rand(3, 5)), CFrame.new(p + off + Vector3.new(0, h / 2 - 2, 0)) * CFrame.Angles(math.rad(a:rand(-14, 14)), a:rand(0, 3), math.rad(a:rand(-14, 14))), "StoneDark", { name = "BasaltColumn" })
			local _ = j
		end
	end
	for _, arch in { { Vector3.new(-90, 0, -60), 0.4 }, { Vector3.new(110, 0, 40), -0.7 } } do
		local k = a:at(CFrame.new(arch[1]) * CFrame.Angles(0, arch[2], math.rad(6)))
		k:box(Vector3.new(6, 30, 8), CFrame.new(-12, 13, 0), "StoneDark", { name = "ArchLeg" })
		k:box(Vector3.new(6, 24, 8), CFrame.new(12, 10, 0) * CFrame.Angles(0, 0, math.rad(-10)), "StoneDark", { name = "ArchLeg" })
		k:box(Vector3.new(34, 6, 8), CFrame.new(0, 27, 0) * CFrame.Angles(0, 0, math.rad(-7)), "StoneDark", { name = "ArchSpan" })
	end
	-- the dead sea: fish, a whale's skeleton, shells, things that are not fish
	for _ = 1, 40 do
		local p = Vector3.new(a:rand(-200, 200), 2.7, a:rand(-220, 200))
		a:box(Vector3.new(a:rand(0.8, 1.6), 0.5, a:rand(2, 5)), CFrame.new(p) * CFrame.Angles(0, a:rand(0, 6), math.rad(90)), { Color = rgb(120, 130, 120), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "DeadFish" })
	end
	for i = 0, 6 do
		Props.rib(a, CFrame.new(-120 + i * 6, 1.5, -120 + i * 2) * CFrame.Angles(0, math.rad(80), math.rad(-15)), 22, { color = rgb(190, 186, 170) })
	end
	for _ = 1, 8 do
		Props.bones(a, CFrame.new(a:rand(-160, 160), 2.5, a:rand(-160, 160)), { count = 6 })
	end
	for _ = 1, 10 do
		local p = Vector3.new(a:rand(-180, 180), 2.5, a:rand(-180, 180))
		for j = 1, 3 do
			a:rod(p + Vector3.new(0, 0, j), p + Vector3.new(a:rand(-4, 4), a:rand(2, 6), j + a:rand(-3, 3)), a:rand(0.6, 1.2), { Color = rgb(64, 52, 66), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "Remains" })
		end
	end
	fog(a, Vector3.new(0, 3, 0), Vector3.new(360, 1, 360), rgb(110, 124, 112), 4)
	a:marker("Dock", CFrame.new(0, 0, -250), { Kind = "Beach" })
	for _, p in { Vector3.new(-60, 3, -120), Vector3.new(70, 3, -60), Vector3.new(-40, 3, 40), Vector3.new(80, 3, 120) } do
		a:marker("Loot", CFrame.new(p), { Tier = 2 })
	end
	a:marker("Enemy", CFrame.new(0, 3, -60), { Group = "DeepOnes", Max = 6, Kind = "DeepOne" })
	kit.shared.root:SetAttribute("Supernatural", true)
end

-- A colossal pillar: the sculpted twisted mesh, or a leaning stack of skewed blocks.
local function pillar(kit, base: Vector3, height: number, lean: CFrame)
	if kit:hasMesh("rlyeh_pillar") then
		kit:mesh("rlyeh_pillar", CFrame.new(base) * lean, { scale = height / 100, color = rgb(52, 62, 58), material = Enum.Material.Slate, collide = "Hull" })
		return
	end
	local k = kit:at(CFrame.new(base) * lean)
	local n = 4
	local s = height * 0.14
	for i = 0, n - 1 do
		local h = height / n
		k:box(Vector3.new(s * (1 - i * 0.08), h, s * (1 - i * 0.08)), CFrame.new(0, h * (i + 0.5) - 20, 0) * CFrame.Angles(0, math.rad(i * 9), math.rad((i % 2) * 3 - 1.5)), "StoneDark", { name = "Pillar" })
	end
	k:box(Vector3.new(s * 1.3, height * 0.05, s * 1.3), CFrame.new(0, height - 20, 0) * CFrame.Angles(math.rad(12), math.rad(30), 0), "Stone", { name = "PillarCap" })
end

-- A titanic block at an angle that hurts to look at, half in the water.
local function block(kit, center: Vector3, size: Vector3, rot: CFrame, glyphs: boolean?)
	if kit:hasMesh("rlyeh_block") then
		-- the mesh's origin is its base; centre it like the part fallback
		kit:mesh("rlyeh_block", CFrame.new(center) * rot * CFrame.new(0, -size.Y / 2, 0), { scale = size / 40, color = rgb(46, 56, 52), material = Enum.Material.Slate, collide = "Box" })
		return
	end
	kit:box(size, CFrame.new(center) * rot, "StoneDark", { name = "TitanBlock" })
	if glyphs then
		Architecture.carving(kit, CFrame.new(center) * rot * CFrame.new(0, 0, -size.Z / 2 - 0.4), size.X * 0.7, size.Y * 0.4, { glyph = "Glow", role = "StoneDark" })
	end
end

function Landmarks.rlyeh(kit)
	local a = kit:styled("Ancient")
	-- drowned rubble shoals under the outer ruins (so blocks stand on something)
	for i = 1, 14 do
		local ang = i / 14 * math.pi * 2
		local r = a:rand(330, 460)
		local p = Vector3.new(math.sin(ang) * r, 0, math.cos(ang) * r)
		if p.Z < -250 and math.abs(p.X) < 90 then
			continue -- the avenue stays open
		end
		kit:terrainBall(Vector3.new(p.X, -22, p.Z), a:rand(26, 40), "Slate")
	end
	-- 1. the outer ring: leaning blocks and broken pillars in the fog
	for i = 1, 26 do
		local ang = (i / 26) * math.pi * 2 + a:rand(-0.08, 0.08)
		local r = a:rand(300, 500)
		local p = Vector3.new(math.sin(ang) * r, 0, math.cos(ang) * r)
		if p.Z < -200 and math.abs(p.X) < 90 then
			continue
		end
		if i % 3 == 0 then
			pillar(a, p + Vector3.new(0, -6, 0), a:rand(70, 130), CFrame.Angles(math.rad(a:rand(-18, 18)), a:rand(0, 3), math.rad(a:rand(-18, 18))))
		else
			local s = Vector3.new(a:rand(26, 60), a:rand(30, 80), a:rand(26, 60))
			block(a, p + Vector3.new(0, s.Y * 0.2, 0), s, CFrame.Angles(math.rad(a:rand(-30, 30)), a:rand(0, 3), math.rad(a:rand(-30, 30))), i % 4 == 0)
		end
	end
	-- 2. the processional avenue: colossal pillars either side of a 100-stud flooded channel
	for i = 0, 7 do
		local z = -520 + i * 55
		for _, s in { -1, 1 } do
			local h = 90 + a:rand(-15, 40)
			local lean = CFrame.Angles(math.rad(a:rand(-6, 6)), 0, math.rad(s * a:rand(4, 16)))
			pillar(a, Vector3.new(s * a:rand(58, 70), -10, z), h, lean)
		end
		a:marker("Dock", CFrame.new(0, 0, z), { Kind = "Avenue" })
	end
	-- 3. the middle ring: impossible buildings, stacks of skewed blocks with dark doorways
	local towers = { Vector3.new(-200, 0, -120), Vector3.new(210, 0, -90), Vector3.new(-250, 0, 120), Vector3.new(260, 0, 140), Vector3.new(-150, 0, 300), Vector3.new(170, 0, 320) }
	for ti, p in towers do
		local k = a:at(CFrame.new(p) * CFrame.Angles(0, a:rand(0, 3), math.rad(a:rand(-8, 8))))
		local y = -20
		local w = a:rand(50, 70)
		for lvl = 1, 4 do
			local h = a:rand(26, 40)
			k:box(Vector3.new(w, h, w * a:rand(0.7, 1)), CFrame.new(a:rand(-6, 6), y + h / 2, a:rand(-6, 6)) * CFrame.Angles(math.rad(a:rand(-12, 12)), math.rad(lvl * 13), math.rad(a:rand(-14, 14))), "StoneDark", { name = "Tower" })
			y += h * 0.85
			w *= 0.78
		end
		k:box(Vector3.new(14, 26, 2), CFrame.new(0, 2, -32) * CFrame.Angles(math.rad(-10), 0, math.rad(8)), { Color = rgb(6, 8, 8), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "Doorway" })
		Architecture.carving(k, CFrame.new(0, 30, -30) * CFrame.Angles(math.rad(-8), 0, 0), 34, 10, { glyph = if ti % 2 == 0 then "Glow" else "StoneDark", role = "StoneDark" })
		k:marker("Loot", CFrame.new(0, 0, -36), { Tier = 3, Kind = "Relic" })
	end
	-- arches that do not line up
	for _, ar in { { Vector3.new(-110, 0, -260), 0.5 }, { Vector3.new(120, 0, -240), -0.4 }, { Vector3.new(-310, 0, -20), 1.4 } } do
		local k = a:at(CFrame.new(ar[1]) * CFrame.Angles(0, ar[2], 0))
		if k:hasMesh("rlyeh_arch") then
			k:mesh("rlyeh_arch", CFrame.new(0, -8, 0), { scale = 1.2, color = rgb(50, 60, 56), material = Enum.Material.Slate, collide = "Default" })
		else
			k:box(Vector3.new(14, 80, 14), CFrame.new(-30, 30, 0) * CFrame.Angles(0, 0, math.rad(9)), "StoneDark", { name = "ArchLeg" })
			k:box(Vector3.new(14, 64, 14), CFrame.new(32, 22, 6) * CFrame.Angles(math.rad(-8), 0, math.rad(-14)), "StoneDark", { name = "ArchLeg" })
			k:box(Vector3.new(84, 12, 16), CFrame.new(0, 70, 2) * CFrame.Angles(math.rad(6), math.rad(8), math.rad(-11)), "StoneDark", { name = "ArchSpan" })
		end
	end
	-- 4. the acropolis: a stepped mound, the monumental stair from the water, the plaza and the great door
	local acro = a:at(CFrame.new(0, 0, 150))
	local steps, stepH = 6, 10
	for i = 0, steps - 1 do
		local w, d = 280 - i * 32, 240 - i * 28
		acro:box(Vector3.new(w, stepH + (if i == 0 then 30 else 0), d), CFrame.new(0, (i + 0.5) * stepH - (if i == 0 then 15 else 0) - 8, 0) * CFrame.Angles(0, math.rad(i * 1.5), 0), "Stone", { name = "Terrace" })
		-- glyph bands on each terrace face
		Architecture.carving(acro, CFrame.new(-w / 4 - 10, (i + 0.5) * stepH - 8, -d / 2 - 0.6), w * 0.3, stepH * 0.5, { glyph = if i % 2 == 0 then "Glow" else "StoneDark", role = "StoneDark" })
	end
	local plazaY = steps * stepH - 8
	-- the stair: 40 wide, from the water at the avenue's end up to the plaza
	-- (rise plazaY + 2 in 1-stud steps of 1.5 run: the top step meets the plaza's front edge at z -50)
	local stairRun = (plazaY + 2) * 1.5
	local stairZ = -50 - stairRun
	acro:stairs(Vector3.new(0, -2, stairZ), Vector3.new(0, 0, 1), plazaY + 2, 40, "StoneDark", { tread = 1.5, stepHeight = 1 })
	acro:box(Vector3.new(70, 4, 24), CFrame.new(0, -3, stairZ - 12), "Stone", { name = "Landing" })
	acro:marker("Dock", CFrame.new(0, 0, stairZ - 26), { Kind = "Stair" })
	-- the plaza (the arena in front of the door)
	acro:box(Vector3.new(120, 1, 90), CFrame.new(0, plazaY + 0.5, -10), "Stone", { name = "Plaza" })
	acro:marker("Encounter", CFrame.new(0, plazaY + 2, -10), { Kind = "FinalArena", Radius = 60 })
	-- the great door: a leaning wall with a carved, faintly glowing door, flanked by two outward-leaning obelisks
	local door = acro:at(CFrame.new(0, plazaY + 2, 50) * CFrame.Angles(math.rad(-10), 0, 0))
	door:box(Vector3.new(130, 110, 16), CFrame.new(0, 55, 0), "StoneDark", { name = "DoorWall" })
	door:box(Vector3.new(44, 76, 4), CFrame.new(0, 38, -8.5), "Stone", { name = "GreatDoor" })
	for i = 0, 5 do
		door:box(Vector3.new(40 - i * 4, 1.2, 0.6), CFrame.new(0, 6 + i * 12, -10.8), { Color = GLOW, Material = Enum.Material.Neon }, { detail = true, name = "DoorGlyph" })
	end
	Architecture.carving(door, CFrame.new(-44, 60, -8.4), 30, 70, { glyph = "StoneDark", role = "Stone" })
	Architecture.carving(door, CFrame.new(44, 60, -8.4), 30, 70, { glyph = "StoneDark", role = "Stone" })
	local doorGlow = door:box(Vector3.new(2, 2, 2), CFrame.new(0, 40, -14), { Color = GLOW, Material = Enum.Material.Neon }, { detail = true })
	door:light(doorGlow, GLOW, 80, 1.6)
	door:marker("Boss", CFrame.new(0, 0, -30), { Kind = "Cthulhu", Radius = 70 })
	for _, s in { -1, 1 } do
		pillar(acro, Vector3.new(s * 92, plazaY - 10, 40), 170, CFrame.Angles(math.rad(-4), 0, math.rad(s * -9)))
	end
	-- tentacle sculptures coiling up the terraces
	for _, t in { { Vector3.new(-110, 10, -40), 0.6 }, { Vector3.new(120, 20, 20), -0.9 }, { Vector3.new(-80, 36, 60), 2.2 } } do
		local k = acro:at(CFrame.new(t[1]) * CFrame.Angles(0, t[2], 0))
		if k:hasMesh("tentacle") then
			k:mesh("tentacle", CFrame.new(), { scale = 1.6, color = rgb(54, 66, 60), material = Enum.Material.Slate, collide = "Hull" })
		else
			local prev = Vector3.new(0, 0, 0)
			for j = 1, 8 do
				local p = Vector3.new(math.sin(j * 0.7) * 10, j * 6, j * 4)
				k:beam(prev, p, 8 - j * 0.8, 8 - j * 0.8, "StoneDark", { name = "Tentacle" })
				prev = p
			end
		end
	end
	-- kelp and weed on the lower terraces, green lights in the fog
	for _ = 1, 30 do
		local i = a:int(0, 2)
		local w = 280 - i * 32
		acro:ball(a:rand(3, 7), Vector3.new(a:rand(-w / 2, w / 2), (i + 1) * stepH - 8, -(240 - i * 28) / 2 + a:rand(-2, 6)), "Weed", { detail = true })
	end
	for _, p in { Vector3.new(-150, 30, -200), Vector3.new(160, 40, -160), Vector3.new(0, 90, 120) } do
		local g = a:box(Vector3.new(1, 1, 1), CFrame.new(p), { Color = GLOW, Material = Enum.Material.Neon }, { detail = true, invisible = true })
		a:light(g, GLOW, 90, 0.7)
	end
	fog(a, Vector3.new(0, 2, -150), Vector3.new(500, 1, 500), rgb(70, 84, 86), 4)
	a:marker("Enemy", CFrame.new(0, plazaY + 2, -40), { Group = "Plaza", Max = 8, Kind = "DeepOne" })
	kit.shared.root:SetAttribute("Supernatural", true)
end

return Landmarks
