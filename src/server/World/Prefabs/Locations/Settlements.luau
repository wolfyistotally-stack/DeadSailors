--!nonstrict
-- Settlements and hostile locations: bigger stops with several buildings, more enemies and better loot. Still compact
-- (Dead Rails' towns: you can see every door from the street). All built from the shared modules.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)
local Styles = require(script.Parent.Parent.Styles)

local Settlements = {}

local function facing(pos: Vector3, at: Vector3): CFrame
	return CFrame.lookAt(pos, Vector3.new(at.X, pos.Y, at.Z))
end

local function mist(kit, pos: Vector3, area: Vector3, color: Color3?)
	kit:emitter(pos, {
		Color = ColorSequence.new(color or Color3.fromRGB(196, 230, 226)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 8), NumberSequenceKeypoint.new(1, 18) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.9), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(8, 12),
		Rate = 2,
		Speed = NumberRange.new(0.4, 1.2),
		SpreadAngle = Vector2.new(180, 4),
		LightEmission = 0,
	}, area)
end
Settlements.mist = mist

local function smoke(kit, pos: Vector3, dark: boolean?)
	return kit:emitter(pos, {
		Color = ColorSequence.new(if dark then Color3.fromRGB(40, 36, 34) else Color3.fromRGB(150, 146, 140)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3), NumberSequenceKeypoint.new(1, 14) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(6, 9),
		Rate = 4,
		Speed = NumberRange.new(5, 8),
		SpreadAngle = Vector2.new(12, 12),
		Acceleration = Vector3.new(1.5, 0.5, 0),
	})
end
Settlements.smoke = smoke

-- Small fishing village: four houses round a cove, a boardwalk, two piers. Variant.Style: Weathered (Open Sea),
-- Burned (Volcanic), Infected (Blood), Spectral (Ghost).
function Settlements.fishingVillage(kit, variant)
	local styleName = variant.Style or "Weathered"
	local ground = ({ Weathered = { "Grass", "Sand" }, Burned = { "Asphalt", "Basalt" }, Infected = { "Salt", "Mud" }, Spectral = { "Pavement", "Sand" } })[styleName] or { "Grass", "Sand" }
	local H = Landforms.island(kit, {
		lobes = { { -60, 24, 24 }, { 0, 64, 26 }, { 60, 24, 24 }, { -78, -4, 16 }, { 78, -4, 16 }, { -30, 50, 18 }, { 30, 50, 18 } },
		height = 3,
		beach = 7,
		top = ground[1],
		beachMat = ground[2],
	})
	local st = kit:styled(styleName)
	local center = Vector3.new(0, 0, 0)
	-- boardwalk round the cove on stilts (y 4.5) joining the houses' porches
	local walk = { Vector3.new(-62, 0, -4), Vector3.new(-48, 0, 12), Vector3.new(-20, 0, 24), Vector3.new(20, 0, 24), Vector3.new(48, 0, 12), Vector3.new(62, 0, -4) }
	for i = 1, #walk - 1 do
		Architecture.walkway(st, walk[i], walk[i + 1], 5, 4.5, { pileDepth = 10 })
	end
	-- piers into the cove
	Architecture.pier(st, Vector3.new(-30, 0, 20), Vector3.new(-30, 0, -40), 5, 4.5, { lamp = styleName ~= "Burned" })
	Architecture.pier(st, Vector3.new(34, 0, 22), Vector3.new(34, 0, -36), 5, 4.5, { lamp = false })
	-- houses on the shore facing the cove
	local houses = {
		{ Vector3.new(-62, H, 22), "Paint1" },
		{ Vector3.new(-22, H, 46), "Paint2" },
		{ Vector3.new(24, H, 46), "Paint3" },
		{ Vector3.new(62, H, 22), "Paint4" },
	}
	for i, h in houses do
		local cf = facing(h[1], center)
		local role = if styleName == "Weathered" then h[2] else nil
		Architecture.fishingHouse(st:at(cf), { role = role, floorY = 1.5, porch = 4, loot = 3, enemies = 2, chimney = i % 2 == 1, net = i ~= 3 })
	end
	-- smokehouse and drying racks behind
	Architecture.shack(st:at(facing(Vector3.new(0, H, 58), center)), { w = 9, d = 8, h = 7, loot = 1, enemies = 0, name = "Smokehouse" })
	for _, x in { -40, 42 } do
		Props.net(st, CFrame.new(x, H, 40) * CFrame.Angles(0, math.rad(x / 4), 0))
	end
	Props.barrelStack(st, CFrame.new(-26, 4.5, 2) * CFrame.Angles(0, math.rad(90), 0), 2, { pyramid = false })
	Props.crateStack(st, CFrame.new(30, 4.5, 6), 2)
	Props.netPile(st, CFrame.new(-31, 4.5, -20))
	st:marker("Fuel", CFrame.new(-26, 5, 2), { Kind = "Barrel" })
	st:marker("Fuel", CFrame.new(30, 5, 6), { Kind = "Crate" })
	st:marker("Interaction", CFrame.new(-30, 4.5, -38), { Kind = "FishingSpot" })
	st:marker("Interaction", CFrame.new(34, 4.5, -34), { Kind = "FishingSpot" })
	st:marker("Enemy", CFrame.new(0, 4.5, 24), { Group = "Street", Max = 3 })
	if styleName == "Weathered" then
		Props.lifeboat(st, CFrame.new(-23.5, 0.2, -16))
		Props.lifeboat(st, CFrame.new(40.5, 0.2, -12) * CFrame.Angles(0, math.rad(8), 0))
		for _, p in { Vector3.new(-80, 0, 30), Vector3.new(80, 0, 28), Vector3.new(0, 0, 70) } do
			Props.tree(st:at(CFrame.new(0, H, 0)), CFrame.new(p), 16)
		end
		Props.lampPost(st, CFrame.new(0, 4.5, 26), 7, { range = 18 })
	elseif styleName == "Burned" then
		-- smouldering: smoke from two houses, a toppled chimney, embers, scorched trees
		smoke(st, Vector3.new(-62, H + 12, 22), true)
		smoke(st, Vector3.new(24, H + 10, 46), true)
		Props.rubble(st, CFrame.new(-50, H, 32), 6, "Brick")
		for _, p in { Vector3.new(-80, 0, 30), Vector3.new(80, 0, 28), Vector3.new(0, 0, 70), Vector3.new(-40, 0, 58) } do
			Props.deadTree(st:at(CFrame.new(0, H, 0)), CFrame.new(p), 14, { color = Color3.fromRGB(30, 26, 24) })
		end
		local glow = st:box(Vector3.new(3, 0.3, 3), CFrame.new(-58, H + 0.2, 6), "Ember", { detail = true, name = "Embers" })
		st:light(glow, Color3.fromRGB(255, 120, 50), 18, 1.2)
	elseif styleName == "Infected" then
		-- quarantine: signs, plank barricades across the boardwalk, crimson growth, a burn pile
		for _, p in { Vector3.new(-34, 4.5, -36), Vector3.new(30, 4.5, -32), Vector3.new(0, 4.5, 22) } do
			Props.signPost(st, CFrame.new(p) * CFrame.Angles(0, math.rad(180), 0), "QUARANTINE — KEEP AWAY", { textColor = Color3.fromRGB(220, 60, 50) })
		end
		for _, seg in { { walk[2], walk[3] }, { walk[4], walk[5] } } do
			local mid = (seg[1] + seg[2]) / 2
			st:box(Vector3.new(6, 3.6, 0.6), CFrame.lookAt(mid + Vector3.new(0, 6.3, 0), seg[2] + Vector3.new(0, 6.3, 0)) * CFrame.Angles(0, math.rad(90), 0), "Plank", { name = "Barricade" })
		end
		for _ = 1, 14 do
			local p = Vector3.new(kit:rand(-70, 70), H, kit:rand(20, 60))
			st:ball(kit:rand(1.5, 3.5), p, "Growth", { detail = true })
		end
		Props.campfire(st, CFrame.new(0, H, 66), { lit = true })
		Props.bones(st, CFrame.new(3, H, 64), {})
		for _, p in { Vector3.new(-80, 0, 30), Vector3.new(80, 0, 28) } do
			Props.deadTree(st:at(CFrame.new(0, H, 0)), CFrame.new(p), 14, { color = Color3.fromRGB(70, 40, 38) })
		end
	elseif styleName == "Spectral" then
		mist(st, Vector3.new(0, 6, 10), Vector3.new(120, 1, 50))
		mist(st, Vector3.new(0, H + 2, 46), Vector3.new(120, 1, 30))
		for _, p in { Vector3.new(-30, 4.5, -38), Vector3.new(0, 4.5, 24), Vector3.new(34, 4.5, -34) } do
			st:lantern(CFrame.new(p + Vector3.new(0, 3.2, 0)), { color = Color3.fromRGB(150, 255, 236), range = 22, brightness = 1.2 })
			st:box(Vector3.new(0.4, 3, 0.4), CFrame.new(p + Vector3.new(0, 1.5, 0)), "Trim", { detail = true })
		end
		for _, p in { Vector3.new(-80, 0, 30), Vector3.new(80, 0, 28), Vector3.new(0, 0, 70) } do
			Props.deadTree(st:at(CFrame.new(0, H, 0)), CFrame.new(p), 15, { color = Color3.fromRGB(170, 176, 180) })
		end
		st:marker("Encounter", CFrame.new(0, 4.5, 20), { Kind = "Apparitions" })
	end
end

-- Large abandoned maritime town: ten buildings on two streets behind a stone quay.
function Settlements.maritimeTown(kit)
	local H = Landforms.island(kit, { lobes = { { -60, 20, 52 }, { 0, 25, 58 }, { 60, 20, 52 }, { 0, 85, 42 }, { -50, 70, 30 }, { 50, 70, 30 } }, height = 4, beach = 7 })
	local st = kit:styled("Abandoned")
	-- streets: a cobbled main street along the quay and a cross street up the hill (terrain paths)
	Landforms.path(kit, Vector3.new(-95, 0, -14), Vector3.new(95, 0, -14), 12, "Cobblestone", H)
	Landforms.path(kit, Vector3.new(0, 0, -14), Vector3.new(0, 0, 92), 10, "Cobblestone", H)
	Landforms.path(kit, Vector3.new(-30, 0, 30), Vector3.new(30, 0, 30), 16, "Cobblestone", H)
	-- stone quay along the front with a long pier for the ship
	st:box(Vector3.new(190, H + 10, 16), CFrame.new(0, (H - 10) / 2, -32), "Stone", { name = "Quay" })
	st:box(Vector3.new(190, 1, 16.4), CFrame.new(0, H - 0.4, -32), "Foundation", { detail = true })
	for x = -90, 90, 15 do
		Props.bollard(st, CFrame.new(x, H, -38.5))
	end
	for _, x in { -60, 60 } do
		st:ladder(Vector3.new(x, -5, -40.6), H + 5, Vector3.new(0, 0, 1), { role = "Iron" })
	end
	Architecture.pier(st, Vector3.new(0, 0, -40), Vector3.new(0, 0, -110), 8, H + 0.4, { lamp = true })
	-- front row facing the quay
	local front = {
		{ x = -74, fn = function(k) Architecture.warehouse(k, { w = 24, d = 30, h = 14 }) end },
		{ x = -38, fn = function(k) Architecture.merchant(k:styled("Abandoned"), { w = 22, d = 18, sign = "HARBOUR OFFICE", shop = "None" }) end },
		{ x = 34, fn = function(k) Architecture.tavern(k, { sign = "THE DROWNED RAT", role = "Paint3" }) end },
		{ x = 72, fn = function(k) Architecture.warehouse(k, { w = 24, d = 28, h = 13, role = "Wall" }) end },
	}
	for _, b in front do
		b.fn(st:at(CFrame.new(b.x, H, 6)))
	end
	-- the cross street
	Architecture.maritimeHouse(st:at(CFrame.new(-24, H, 48) * CFrame.Angles(0, math.rad(-90), 0)), {})
	Architecture.fishingHouse(st:at(CFrame.new(-22, H, 76) * CFrame.Angles(0, math.rad(-90), 0)), { role = "Paint2" })
	Architecture.maritimeHouse(st:at(CFrame.new(25, H, 48) * CFrame.Angles(0, math.rad(90), 0)), { role = "Paint1" })
	Architecture.shack(st:at(CFrame.new(22, H, 74) * CFrame.Angles(0, math.rad(90), 0)), { w = 12, d = 11 })
	-- the chapel closes the street at the top
	Architecture.chapel(st:at(CFrame.new(0, H, 104)), { floorY = 1 })
	-- square: well, market stall frames, a broken cart, lamps
	local sq = st:at(CFrame.new(0, H, 30))
	sq:cyl(2, 5, CFrame.new(0, 1, 0) * CFrame.Angles(0, 0, math.rad(90)), "Stone", { name = "Well" })
	for _, x in { -2, 2 } do
		sq:box(Vector3.new(0.4, 5, 0.4), CFrame.new(x, 2.5, 0), "Trim", { detail = true })
	end
	sq:box(Vector3.new(5, 0.4, 2.6), CFrame.new(0, 5.1, 0) * CFrame.Angles(0, 0, 0), "Roof", { detail = true })
	for _, x in { -18, 18 } do
		local s = sq:at(CFrame.new(x, 0, 2))
		for _, dx in { -3, 3 } do
			for _, dz in { -1.6, 1.6 } do
				s:box(Vector3.new(0.4, 6, 0.4), CFrame.new(dx, 3, dz), "Trim", { detail = true })
			end
		end
		s:box(Vector3.new(7, 2.6, 3.4), CFrame.new(0, 1.3, 0), "Plank", { name = "Stall" })
		s:box(Vector3.new(7.6, 0.25, 4.2), CFrame.new(0, 6.1, 0), "Canvas", { detail = true })
		s:marker("Loot", CFrame.new(0, 3, 0), { Tier = 1, Kind = "Stall" })
	end
	Props.brokenPlanks(sq, CFrame.new(8, 0, -8), 5)
	Props.barrelStack(st, CFrame.new(-46, H, -22), 3)
	Props.crateStack(st, CFrame.new(54, H, -22), 3)
	Props.sacks(st, CFrame.new(-10, H, -24), 4)
	for _, p in { Vector3.new(-50, H, -20), Vector3.new(50, H, -20), Vector3.new(-6, H, 60) } do
		Props.lampPost(st, CFrame.new(p), 7, { range = 18, brightness = 0.9 })
	end
	for _, p in { Vector3.new(-80, 0, 50), Vector3.new(76, 0, 52), Vector3.new(-40, 0, 92), Vector3.new(44, 0, 94) } do
		Props.tree(st:at(CFrame.new(0, H, 0)), CFrame.new(p), 18)
	end
	st:marker("Enemy", CFrame.new(0, H + 0.5, 30), { Group = "Square", Max = 4 })
	st:marker("Enemy", CFrame.new(0, H + 0.5, -14), { Group = "Quay", Max = 3 })
	st:marker("Encounter", CFrame.new(0, H, 30), { Kind = "TownAmbush", Radius = 40 })
end

-- Pirate encampment: tents behind a log palisade on a beach.
function Settlements.pirateCamp(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 22, 42 }, { -34, 30, 24 }, { 34, 32, 22 } }, height = 3, beach = 12 })
	local st = kit:styled("Pirate")
	local top = st:at(CFrame.new(0, H, 0))
	local palisade = { Vector3.new(-12, 0, 4), Vector3.new(-40, 0, 4), Vector3.new(-42, 0, 32), Vector3.new(-22, 0, 52), Vector3.new(22, 0, 52), Vector3.new(42, 0, 32), Vector3.new(40, 0, 4), Vector3.new(12, 0, 4) }
	for i = 1, #palisade - 1 do
		Architecture.palisade(top, palisade[i], palisade[i + 1], 9, { baseY = -1 })
	end
	-- gate posts with skulls
	for _, x in { -12, 12 } do
		top:post(Vector3.new(x, -1, 4), 13, 2.6, "Pile", { name = "GatePost" })
		Props.skull(top, CFrame.new(x, 12, 4))
	end
	-- tents and the captain's tent
	for i, p in { Vector3.new(-26, 0, 18), Vector3.new(-28, 0, 36), Vector3.new(26, 0, 18), Vector3.new(28, 0, 36) } do
		Architecture.tent(top:at(facing(p, Vector3.new(0, 0, 24))), { role = if i % 2 == 0 then "CanvasDark" else "Canvas" })
	end
	local cap = top:at(CFrame.new(0, 0, 40))
	Architecture.tent(cap, { w = 12, d = 14, h = 8, role = "Canvas" })
	cap:box(Vector3.new(3.6, 2.4, 2.4), CFrame.new(0, 1.2, 4), "DarkWood", { name = "Strongbox" })
	cap:marker("Valuable", CFrame.new(0, 2.8, 4), { Tier = 3, Kind = "Strongbox" })
	if top:hasMesh("pir_crates") then
		top:mesh("pir_crates", CFrame.new(-6, 0, 46), { scale = 0.8 })
	end
	-- fire pit, stockpile, rum barrels, flag
	Props.campfire(top, CFrame.new(0, 0, 22))
	for i = 1, 4 do
		top:box(Vector3.new(5, 0.9, 1.2), CFrame.new(math.cos(i * 1.57) * 5.5, 0.45, 22 + math.sin(i * 1.57) * 5.5) * CFrame.Angles(0, i * 1.57, 0), "DarkWood", { name = "LogSeat" })
	end
	Props.barrelStack(top, CFrame.new(-34, 0, 8), 3)
	Props.crateStack(top, CFrame.new(32, 0, 8), 3)
	Props.sacks(top, CFrame.new(18, 0, 44), 5)
	top:marker("Fuel", CFrame.new(-34, 1, 8), { Kind = "Barrel", Count = 3 })
	top:marker("Fuel", CFrame.new(32, 1, 8), { Kind = "Crate", Count = 3 })
	top:post(Vector3.new(-6, 0, 30), 18, 0.6, "DarkWood", { name = "FlagPole" })
	top:box(Vector3.new(6, 3.6, 0.15), CFrame.new(-3, 16, 30), "CanvasDark", { detail = true, name = "Flag" })
	Props.skull(top, CFrame.new(-3, 15.4, 30.1))
	-- the lookout tower (Boat Rivals pirate watchtower mesh when available, else the timber module)
	local wt = top:at(CFrame.new(34, 0, 44))
	if wt:hasMesh("pir_watchtower") then
		wt:mesh("pir_watchtower", CFrame.Angles(0, math.rad(200), 0), { collide = "Box" })
		wt:ladder(Vector3.new(0, 0, -4.2), 27, Vector3.new(0, 0, 1))
		wt:marker("Enemy", CFrame.new(0, 27, 0), { Group = "Lookout", Ranged = true })
	else
		Architecture.watchtower(wt, { height = 18 })
	end
	-- beached skiffs and a rowing boat
	Props.lifeboat(kit, CFrame.new(-18, 0.8, -26) * CFrame.Angles(math.rad(-6), math.rad(160), math.rad(10)))
	Props.lifeboat(kit, CFrame.new(16, 0.8, -24) * CFrame.Angles(math.rad(-4), math.rad(200), math.rad(-8)))
	for _, p in { Vector3.new(-40, 0, 52), Vector3.new(44, 0, 58), Vector3.new(0, 0, 66) } do
		Props.palm(top, CFrame.new(p))
	end
	top:marker("Enemy", CFrame.new(0, 0.5, 22), { Group = "Camp", Max = 6, Kind = "Pirate" })
	top:marker("Enemy", CFrame.new(0, 0.5, -6), { Group = "Gate", Max = 2, Kind = "Pirate" })
	top:marker("Loot", CFrame.new(-26, 0.5, 18), { Tier = 1 })
	top:marker("Loot", CFrame.new(26, 0.5, 36), { Tier = 2 })
	top:marker("Encounter", CFrame.new(0, 0.5, 0), { Kind = "PirateAlarm", Radius = 50 })
end

-- Pirate fortress: a walled stone fort on a rock with towers, outer court, keep and treasure vault.
function Settlements.pirateFortress(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 20, 62, cliff = true }, { -56, 12, 30, cliff = true }, { 56, 12, 30, cliff = true }, { -50, -24, 22, cliff = true }, { 50, -24, 22, cliff = true }, { -50, 62, 22, cliff = true }, { 50, 62, 22, cliff = true }, { 0, 72, 30 } }, height = 8, beach = 4, top = "Ground", cliffMat = "Rock" })
	local st = kit:styled("Pirate")
	local top = st:at(CFrame.new(0, H, 0))
	-- landing at the waterline and a stone stair up the cliff to the gate
	st:box(Vector3.new(16, 2, 10), CFrame.new(0, 0.5, -60), "Stone", { name = "Landing" })
	st:post(Vector3.new(-7, -12, -64.5), 14.5, 1.4, "Pile", { detail = true })
	st:post(Vector3.new(7, -12, -64.5), 14.5, 1.4, "Pile", { detail = true })
	st:stairs(Vector3.new(0, 1.5, -55), Vector3.new(0, 0, 1), H - 1.5, 6, "Stone", { tread = 1.5 })
	st:box(Vector3.new(6, H - 2, 12), CFrame.new(0, (H - 2) / 2 - 1, -48), "Stone", { name = "StairCore" })
	st:ladder(Vector3.new(9, -5, -64.6), 7, Vector3.new(0, 0, 1), { role = "Iron" })
	-- curtain walls (outer face outward), a gatehouse gap at the front
	local W, D0, D1, wallH = 52, -26, 64, 14
	Architecture.fortWall(top, Vector3.new(-W, 0, D0), Vector3.new(-8, 0, D0), wallH, { thick = 5, outward = 1, baseY = -14 })
	Architecture.fortWall(top, Vector3.new(8, 0, D0), Vector3.new(W, 0, D0), wallH, { thick = 5, outward = 1, baseY = -14 })
	Architecture.fortWall(top, Vector3.new(W, 0, D0), Vector3.new(W, 0, D1), wallH, { thick = 5, outward = 1, baseY = -14 })
	Architecture.fortWall(top, Vector3.new(W, 0, D1), Vector3.new(-W, 0, D1), wallH, { thick = 5, outward = 1, baseY = -14 })
	Architecture.fortWall(top, Vector3.new(-W, 0, D1), Vector3.new(-W, 0, D0), wallH, { thick = 5, outward = 1, baseY = -14 })
	for _, x in { -W, W } do
		for _, z in { D0, D1 } do
			Architecture.stoneTower(top:at(CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(if z == D0 then 180 else 0), 0)), { size = 14, height = 22, role = "Stone", door = true, doorSide = "front" })
		end
	end
	-- gatehouse: two small towers and a lintel over the gate
	for _, x in { -11, 11 } do
		Architecture.stoneTower(top:at(CFrame.new(x, 0, D0)), { size = 8, height = 18, role = "Stone", door = false })
	end
	top:box(Vector3.new(16, 4, 6), CFrame.new(0, 16, D0), "Stone", { name = "GateLintel" })
	top:box(Vector3.new(5.6, 12, 0.6), CFrame.new(-4.6, 6, D0 - 3) * CFrame.Angles(0, math.rad(-60), 0), "Door", { detail = true, name = "GateLeaf" })
	-- stairs up to the wall walks
	for _, x in { -W + 5, W - 5 } do
		top:stairs(Vector3.new(x, 0, 30), Vector3.new(0, 0, -1), wallH, 4, "Stone", { tread = 1.3, stringers = false })
	end
	-- gun platforms on the front corners
	for _, x in { -W, W } do
		local g = top:at(CFrame.new(x, 22, D0) * CFrame.Angles(0, math.rad(180), 0))
		if g:hasMesh("pirate_fort_gun") then
			g:mesh("pirate_fort_gun", CFrame.new(0, 0, 0), { collide = "Box" })
		else
			g:cyl(7, 1.4, CFrame.new(0, 1.6, -2.5) * CFrame.Angles(0, math.rad(90), 0), "Iron", { name = "Cannon" })
			g:box(Vector3.new(3, 1.4, 4), CFrame.new(0, 0.7, 0), "DarkWood", { name = "Carriage" })
		end
		g:marker("Interaction", CFrame.new(0, 1, 0), { Kind = "MountedWeapon", Weapon = "Cannon" })
	end
	-- keep: a stone hall with a flat roof, a ladder to the roof
	local keep = top:at(CFrame.new(0, 0, 36))
	Architecture.house(keep:styled("Ancient"), {
		w = 30, d = 22, h = 14, floorY = 0.6, roof = "Flat", role = "Stone",
		doors = { { side = "front", x = 0, w = 6, h = 9 }, { side = "back", x = 8, w = 4.5, h = 8, kind = "door" } },
		windows = { { side = "front", x = -9, w = 2, h = 4, sill = 6 }, { side = "front", x = 9, w = 2, h = 4, sill = 6 }, { side = "left", x = 0, w = 2, h = 4, sill = 6 }, { side = "right", x = 0, w = 2, h = 4, sill = 6 } },
		loot = 4, lootTier = 2, enemies = 5, fuel = 2, name = "Keep",
	})
	keep:ladder(Vector3.new(-12.5, 0.6, 9.6), 14.6, Vector3.new(0, 0, 1))
	keep:box(Vector3.new(10, 3.4, 2), CFrame.new(0, 2.3, 6), "DarkWood", { name = "CaptainsTable" })
	-- treasure vault behind the keep: a small stone room with an iron door
	local vault = top:at(CFrame.new(0, 0, 56))
	Architecture.house(vault:styled("Ancient"), {
		w = 14, d = 9, h = 8, floorY = 0.6, roof = "Flat", role = "StoneDark",
		doors = { { side = "front", x = 0, w = 4, h = 6.5, kind = "door", leaf = false } },
		windows = {}, loot = 0, fuel = 0, enemies = 1, name = "Vault",
	})
	vault:box(Vector3.new(0.4, 6.2, 4.2), CFrame.new(-2.3, 3.7, -2.6) * CFrame.Angles(0, math.rad(70), 0), "Iron", { detail = true, name = "VaultDoor" })
	for i = -1, 1 do
		vault:marker("Valuable", CFrame.new(i * 3.5, 1.2, 1.5), { Tier = 3, Kind = "Hoard" })
	end
	Props.goldPile(vault, CFrame.new(0, 0.6, 2.5), 2)
	-- barracks along the left wall, stores along the right
	Architecture.longHouse(top:at(CFrame.new(-32, 0, 22) * CFrame.Angles(0, math.rad(90), 0)), { w = 26, d = 11, loot = 3, enemies = 4, name = "Barracks" })
	Props.barrelStack(top, CFrame.new(38, 0, 0), 3)
	Props.crateStack(top, CFrame.new(38, 0, 12), 3)
	Props.crateStack(top, CFrame.new(32, 0, 30), 2)
	top:marker("Fuel", CFrame.new(38, 1, 6), { Kind = "Barrel", Count = 4 })
	Props.campfire(top, CFrame.new(10, 0, 8))
	top:post(Vector3.new(0, 14, 47), 16, 0.6, "DarkWood", { name = "FlagPole" })
	top:box(Vector3.new(7, 4, 0.15), CFrame.new(3.5, 27.5, 47), "CanvasDark", { detail = true, name = "Flag" })
	top:marker("Enemy", CFrame.new(0, 0.5, 6), { Group = "Court", Max = 6, Kind = "Pirate" })
	top:marker("Enemy", CFrame.new(-W, wallH + 0.5, 20), { Group = "Walls", Ranged = true })
	top:marker("Enemy", CFrame.new(W, wallH + 0.5, 20), { Group = "Walls", Ranged = true })
	top:marker("Boss", CFrame.new(0, 1, 44), { Kind = "PirateCaptain" })
	top:marker("Encounter", CFrame.new(0, 0, D0 - 10), { Kind = "FortAlarm", Radius = 60 })
end

-- Offshore oil rig: an early drilling platform on iron legs in open water.
function Settlements.oilRig(kit)
	local st = kit:styled("Industrial")
	-- four main legs from the seabed, the lower deck (y 14), the upper deck (y 28)
	for _, x in { -18, 18 } do
		for _, z in { -18, 18 } do
			st:post(Vector3.new(x, -34, z), 62, 3.6, "Pile", { name = "Leg" })
			st:cyl(1.2, 5, CFrame.new(x, 0.3, z) * CFrame.Angles(0, 0, math.rad(90)), "Rust", { detail = true })
		end
	end
	for _, y in { -10, 5 } do
		for i = 0, 3 do
			local k = st:at(CFrame.Angles(0, math.rad(90 * i), 0))
			k:beam(Vector3.new(-18, y, -18), Vector3.new(18, y + 8, -18), 0.9, 0.9, "Pile", { detail = true })
			k:beam(Vector3.new(18, y, -18), Vector3.new(-18, y + 8, -18), 0.9, 0.9, "Pile", { detail = true })
		end
	end
	Architecture.platform(st, 48, 48, 14, { legs = false, gaps = { front = { x = 12, w = 3 } } })
	local up = st:at(CFrame.new(4, 0, 6))
	Architecture.platform(up, 34, 30, 28, { legs = false, gaps = { left = { x = -8, w = 4 } } })
	for _, x in { -13, 13 } do
		for _, z in { -11, 11 } do
			up:post(Vector3.new(x, 14, z), 13, 1.6, "Pile", { detail = z > 0 })
		end
	end
	-- boat landing at the waterline and the ladder up to the lower deck
	st:box(Vector3.new(14, 1, 8), CFrame.new(12, 1.5, -30), "Floor", { name = "BoatLanding" })
	st:post(Vector3.new(6, -12, -33), 13, 1, "Pile", { detail = true })
	st:post(Vector3.new(18, -12, -33), 13, 1, "Pile", { detail = true })
	st:beam(Vector3.new(12, 1.5, -26), Vector3.new(12, 1.5, -24.6), 4, 0.6, "Floor", { name = "LandingLink" })
	st:ladder(Vector3.new(12, 2, -24.7), 12.6, Vector3.new(0, 0, 1), { role = "Iron" })
	st:ladder(Vector3.new(-24.7, -6, 0), 20.6, Vector3.new(1, 0, 0), { role = "Iron" })
	-- stair from the lower to the upper deck
	st:stairs(Vector3.new(-17, 14, -16), Vector3.new(0, 0, 1), 14, 4, "Floor", { tread = 1.4 })
	-- derrick: a tapering lattice tower over the drill floor
	local d = up:at(CFrame.new(0, 28, 0))
	local base, topW, Hd = 10, 2.4, 46
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			d:beam(Vector3.new(sx * base / 2, 0, sz * base / 2), Vector3.new(sx * topW / 2, Hd, sz * topW / 2), 0.7, 0.7, "Rust", { name = "DerrickLeg" })
		end
	end
	for lvl = 1, 6 do
		local y = lvl * Hd / 7
		local s = base + (topW - base) * (y / Hd)
		for i = 0, 3 do
			local k = d:at(CFrame.Angles(0, math.rad(90 * i), 0))
			k:beam(Vector3.new(-s / 2, y, -s / 2), Vector3.new(s / 2, y, -s / 2), 0.3, 0.3, "Rust", { detail = true })
			local s0 = base + (topW - base) * ((y - Hd / 7) / Hd)
			k:beam(Vector3.new(-s0 / 2, y - Hd / 7, -s0 / 2), Vector3.new(s / 2, y, -s / 2), 0.25, 0.25, "Rust", { detail = true })
		end
	end
	d:box(Vector3.new(4, 1.4, 4), CFrame.new(0, Hd + 0.7, 0), "Iron", { detail = true, name = "CrownBlock" })
	d:rod(Vector3.new(0, Hd, 0), Vector3.new(0, 3, 0), 0.25, "Iron", { detail = true })
	d:cyl(1.4, 2.2, CFrame.new(0, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)), "Iron", { name = "DrillPipe" })
	-- drill house, pumps, tanks, fuel drums
	Architecture.house(up:at(CFrame.new(-10, 28, 7)), { w = 11, d = 10, h = 8, floorY = 0.4, plinth = false, roof = "Shed", role = "Wall", doors = { { side = "front", x = 0, w = 4.5, h = 7.6 } }, windows = { { side = "left", x = 0 }, { side = "right", x = 0 } }, loot = 2, lootTier = 2, enemies = 1, fuel = 1, name = "DrillHouse" })
	for i, p in { Vector3.new(-12, 14, 10), Vector3.new(-12, 14, -8), Vector3.new(14, 14, 16) } do
		Props.fuelTank(st, CFrame.new(p) * CFrame.Angles(0, math.rad(i * 70), 0), 8, 9, { role = if i == 2 then "WallAlt" else "Rust" })
	end
	Props.machinery(st, CFrame.new(10, 14, -12))
	Props.boiler(st, CFrame.new(-2, 14, -14) * CFrame.Angles(0, math.rad(90), 0))
	for i = 0, 3 do
		Props.barrelStack(st, CFrame.new(18 - (i % 2) * 7, 14, -2 + (i // 2) * 6) * CFrame.Angles(0, math.rad(90), 0), 2, { pyramid = false, role = { Color = Color3.fromRGB(110, 52, 38), Material = Enum.Material.CorrodedMetal } })
	end
	st:marker("Fuel", CFrame.new(16, 15, 0), { Kind = "OilDrum", Count = 6, Tier = 2 })
	st:marker("Fuel", CFrame.new(-12, 15, 1), { Kind = "OilDrum", Count = 3 })
	st:marker("Fuel", CFrame.new(4, 29, -4), { Kind = "OilCan", Count = 2 })
	-- flare stack and a pipe run to the edge
	Props.pipe(st, Vector3.new(-22, 15, -20), Vector3.new(-22, 40, -20), 1.4)
	local flare = st:box(Vector3.new(1.6, 1.6, 1.6), CFrame.new(-22, 40.8, -20), "Ember", { detail = true, name = "Flare" })
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 10
	fire.Parent = flare
	st:light(flare, Color3.fromRGB(255, 150, 70), 40, 1.2)
	Props.pipe(st, Vector3.new(-20, 15, 18), Vector3.new(20, 15, 18), 1.2)
	Props.pipe(st, Vector3.new(-2, 15.2, 18), Vector3.new(-2, 28, 10), 1)
	-- a small jib crane on the lower deck over the landing
	st:post(Vector3.new(14, 14, -20), 12, 1.2, "Rust", { name = "CraneMast" })
	st:beam(Vector3.new(14, 25, -20), Vector3.new(14, 22, -32), 0.8, 0.8, "Rust", { detail = true })
	st:rod(Vector3.new(14, 22, -32), Vector3.new(14, 8, -32), 0.15, "Rope", { detail = true })
	st:marker("Enemy", CFrame.new(0, 15, 0), { Group = "Deck", Max = 4 })
	st:marker("Enemy", CFrame.new(4, 29, 6), { Group = "DrillFloor", Max = 2 })
	st:marker("Dock", CFrame.new(12, 0, -36), { Kind = "Landing" })
	st:marker("Sound", CFrame.new(0, 20, 0), { Kind = "Machinery" })
end

-- Abandoned naval base: a walled coaling station and navy yard.
function Settlements.navalBase(kit)
	local H = Landforms.island(kit, { lobes = { { 0, 40, 80 }, { -80, 30, 50 }, { 80, 30, 50 } }, height = 4, beach = 6, top = "Ground" })
	local st = kit:styled("Military")
	local top = st:at(CFrame.new(0, H, 0))
	-- concrete quay with bollards and a crane
	st:box(Vector3.new(200, H + 12, 18), CFrame.new(0, (H - 12) / 2, -32), "Concrete", { name = "Quay" })
	for x = -95, 95, 15 do
		Props.bollard(st, CFrame.new(x, H, -39.5))
	end
	for _, x in { -70, 0, 70 } do
		st:ladder(Vector3.new(x + 5, -6, -41.6), H + 6, Vector3.new(0, 0, 1), { role = "Iron" })
	end
	local crane = top:at(CFrame.new(-40, 0, -34))
	if crane:hasMesh("env_jib_crane") then
		crane:mesh("env_jib_crane", CFrame.Angles(0, math.rad(180), 0), { collide = "Box", pieceColors = { Hazard = Color3.fromRGB(150, 120, 60), Steel = Color3.fromRGB(96, 90, 84) } })
	else
		crane:post(Vector3.new(0, 0, 0), 22, 2, "Rust", { name = "Crane" })
		crane:beam(Vector3.new(0, 20, 0), Vector3.new(0, 24, -18), 1, 1, "Rust", {})
	end
	-- perimeter wall with a gate at the back and the battery promontory to the east
	local W, D1, wallH = 96, 96, 10
	Architecture.fortWall(top, Vector3.new(-W, 0, -22), Vector3.new(-W, 0, D1), wallH, { thick = 4, outward = 1, baseY = -5, role = "Concrete" })
	Architecture.fortWall(top, Vector3.new(W, 0, D1), Vector3.new(W, 0, -22), wallH, { thick = 4, outward = 1, baseY = -5, role = "Concrete" })
	Architecture.fortWall(top, Vector3.new(-W, 0, D1), Vector3.new(-8, 0, D1), wallH, { thick = 4, outward = -1, baseY = -5, role = "Concrete" })
	Architecture.fortWall(top, Vector3.new(8, 0, D1), Vector3.new(W, 0, D1), wallH, { thick = 4, outward = -1, baseY = -5, role = "Concrete" })
	-- buildings
	Architecture.warehouse(top:at(CFrame.new(-58, 0, 8)), { w = 26, d = 32, h = 14, name = "Warehouse" })
	Architecture.warehouse(top:at(CFrame.new(-24, 0, 8)), { w = 22, d = 32, h = 13, name = "Warehouse", role = "Wall" })
	Architecture.longHouse(top:at(CFrame.new(-50, 0, 66)), { w = 34, d = 13, name = "Barracks", enemies = 5 })
	Architecture.merchant(top:at(CFrame.new(18, 0, 64)), { w = 22, d = 16, sign = "NAVAL OFFICE", shop = "None" })
	-- armoury: a squat brick store with a flat roof
	local arm = top:at(CFrame.new(54, 0, 50))
	Architecture.house(arm:styled(Styles.make("Brick", { Wall = Styles.Base.Brick })), {
		w = 18, d = 14, h = 10, floorY = 0.6, roof = "Flat", role = "Wall",
		doors = { { side = "front", x = 0, w = 4.5, h = 7.6 } }, windows = { { side = "left", x = 0, w = 1.6, h = 2, sill = 6.5 } },
		loot = 0, fuel = 0, enemies = 2, name = "Armoury",
	})
	for i = -1, 1 do
		arm:box(Vector3.new(4, 4.5, 1.4), CFrame.new(i * 5, 2.9, 5.6), "Trim", { name = "WeaponRack" })
		arm:marker("Loot", CFrame.new(i * 5, 1.2, 4), { Tier = 2, Tags = "Weapon" })
		arm:marker("Loot", CFrame.new(i * 5, 1.2, 0), { Tier = 2, Tags = "Ammo" })
	end
	-- coal bunkers (a coaling station: fuel)
	for i = 0, 2 do
		local b = top:at(CFrame.new(10 + i * 14, 0, 4))
		b:box(Vector3.new(12, 3, 0.8), CFrame.new(0, 1.5, 5), "Concrete", { name = "Bunker" })
		for _, x in { -6, 6 } do
			b:box(Vector3.new(0.8, 3, 10), CFrame.new(x, 1.5, 0), "Concrete", { name = "Bunker" })
		end
		Props.coalHeap(b, CFrame.new(0, 0, 0), 6)
		b:marker("Fuel", CFrame.new(0, 1.5, 0), { Kind = "Coal", Count = 5, Tier = 2 })
	end
	-- coastal battery on the east promontory: a curved parapet and a big gun on a turntable
	local bat = top:at(CFrame.new(70, 0, 0))
	for i = -3, 3 do
		local a = math.rad(i * 22)
		bat:box(Vector3.new(7, 3, 2.6), CFrame.new(math.sin(a) * 12, 1.5, -math.cos(a) * 12) * CFrame.Angles(0, -a, 0), "Concrete", { name = "Parapet" })
	end
	bat:cyl(1, 12, CFrame.new(0, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), "Concrete", { name = "Turntable" })
	bat:box(Vector3.new(5, 4, 6), CFrame.new(0, 3, 0), "Metal", { name = "GunMount" })
	bat:box(Vector3.new(5.4, 4.2, 0.4), CFrame.new(0, 3.6, -3), "Metal", { detail = true, name = "GunShield" })
	bat:cyl(12, 1.3, CFrame.new(0, 4, -8) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(4)), "Iron", { name = "GunBarrel" })
	bat:marker("Interaction", CFrame.new(0, 2, 2), { Kind = "MountedWeapon", Weapon = "CoastalGun" })
	bat:marker("Loot", CFrame.new(6, 0.5, 4), { Tier = 2, Tags = "Ammo", Kind = "ShellRack" })
	-- radio mast (Boat Rivals mast mesh when available)
	local mast = top:at(CFrame.new(76, 0, 80))
	if mast:hasMesh("env_radio_mast") then
		mast:mesh("env_radio_mast", CFrame.new(), { collide = "Box" })
	else
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				mast:beam(Vector3.new(sx * 3, 0, sz * 3), Vector3.new(sx * 0.5, 40, sz * 0.5), 0.5, 0.5, "Metal", { name = "MastLeg" })
			end
		end
	end
	Props.crateStack(top, CFrame.new(-6, 0, -14), 3)
	Props.barrelStack(top, CFrame.new(-80, 0, -14), 3)
	Props.sacks(top, CFrame.new(40, 0, 30), 5)
	for _, p in { Vector3.new(-30, 0, 40), Vector3.new(30, 0, 30) } do
		Props.lampPost(top, CFrame.new(p), 8, { range = 20, brightness = 0.8 })
	end
	top:marker("Enemy", CFrame.new(0, 0.5, 30), { Group = "Yard", Max = 6 })
	top:marker("Enemy", CFrame.new(70, 0.5, 0), { Group = "Battery", Max = 2, Ranged = true })
	top:marker("Encounter", CFrame.new(0, 0, 0), { Kind = "BaseAlarm", Radius = 70 })
end

return Settlements
