--!nonstrict
-- Showcase galleries: the modular architecture, its biome styles, every prop category and every physical item laid
-- out on simple timber stages for review. Not generated in a voyage (Generation.Enabled = false).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)

local Galleries = {}

-- A low timber stage on piles from x0 to x1 (depth d), deck at y.
local function stage(kit, x0: number, x1: number, d: number, y: number)
	kit:box(Vector3.new(x1 - x0, 1, d), CFrame.new((x0 + x1) / 2, y - 0.5, 0), "Floor", { name = "Stage" })
	for x = x0 + 4, x1 - 4, 16 do
		for _, z in { -d / 2 + 2, d / 2 - 2 } do
			kit:post(Vector3.new(x, -16, z), 16 + y - 1, 1.6, "Pile", { detail = true })
		end
	end
end

local function caption(kit, text: string, cf: CFrame)
	kit:sign(text, cf, Vector2.new(9, 1.6), { maxDistance = 160 })
end

function Galleries.buildings(kit)
	local y = 3
	stage(kit, -150, 150, 70, y)
	local k = kit:at(CFrame.new(0, y, 0))
	local list = {
		{ "Shack", 11, function(c) Architecture.shack(c) end },
		{ "Fishing house", 17, function(c) Architecture.fishingHouse(c) end },
		{ "Maritime house", 21, function(c) Architecture.maritimeHouse(c) end },
		{ "Merchant", 25, function(c) Architecture.merchant(c, { sign = "General Store" }) end },
		{ "Warehouse", 29, function(c) Architecture.warehouse(c, { d = 30 }) end },
		{ "Tavern", 25, function(c) Architecture.tavern(c, { sign = "The Drowned Rat" }) end },
		{ "Chapel", 15, function(c) Architecture.chapel(c) end },
		{ "Long house", 31, function(c) Architecture.longHouse(c, { w = 28 }) end },
	}
	local x = -146
	for _, item in list do
		local w = item[2]
		item[3](k:at(CFrame.new(x + w / 2, 0, 4)))
		caption(k, item[1], CFrame.new(x + w / 2, 1.2, -30))
		x += w + 6
	end
end

function Galleries.structures(kit)
	local y = 3
	stage(kit, -150, 150, 80, y)
	local k = kit:at(CFrame.new(0, y, 0))
	Architecture.watchtower(k:at(CFrame.new(-136, 0, 10)), { height = 16 })
	caption(k, "Watchtower", CFrame.new(-136, 1.2, -32))
	Architecture.stoneTower(k:at(CFrame.new(-112, 0, 10)), { size = 12, height = 20 })
	caption(k, "Stone tower", CFrame.new(-112, 1.2, -32))
	local lh = k:at(CFrame.new(-86, 0, 10))
	Architecture.roundTower(lh, { levels = 2, levelH = 11, r0 = 7.5, r1 = 6.5 })
	caption(k, "Lighthouse tower", CFrame.new(-86, 1.2, -32))
	Architecture.fortWall(k, Vector3.new(-70, 0, 20), Vector3.new(-40, 0, 20), 12, { thick = 5, baseY = -4 })
	caption(k, "Fort wall", CFrame.new(-55, 1.2, -32))
	Architecture.palisade(k, Vector3.new(-34, 0, 20), Vector3.new(-12, 0, 20), 9, { baseY = 0 })
	caption(k, "Palisade", CFrame.new(-23, 1.2, -32))
	Architecture.pier(kit, Vector3.new(0, 0, 38), Vector3.new(0, 0, -36), 8, y, { lamp = true })
	caption(k, "Pier / walkway", CFrame.new(-8, 1.2, -32))
	Architecture.tent(k:styled("Pirate"):at(CFrame.new(18, 0, 10)), {})
	caption(k, "Tent", CFrame.new(18, 1.2, -32))
	Architecture.platform(k:styled("Industrial"):at(CFrame.new(46, 0, 10)), 22, 22, 8, { legBottom = 0, gaps = { front = { w = 3 } } })
	k:styled("Industrial"):stairs(Vector3.new(46, 0, -10.5), Vector3.new(0, 0, 1), 8, 3, "Floor")
	caption(k, "Industrial platform", CFrame.new(46, 1.2, -32))
	local a = k:styled("Ancient")
	for i, x in { 76, 86, 96 } do
		Architecture.column(a, Vector3.new(x, 0, 8), 18, 3, { broken = i == 2 })
	end
	Architecture.carving(a, CFrame.new(86, 6, 22), 18, 8, { glyph = "Glow" })
	Architecture.steppedBase(a:at(CFrame.new(86, 0, -8)), 18, 10, 3, 1, 1.5)
	caption(k, "Ancient stone", CFrame.new(86, 1.2, -32))
	Props.ruinedWall(k:styled("Weathered"), CFrame.new(126, 0, 10), 22, 10, "Stone")
	caption(k, "Ruined wall", CFrame.new(126, 1.2, -32))
end

function Galleries.styles(kit)
	local y = 2
	stage(kit, -150, 150, 40, y)
	local k = kit:at(CFrame.new(0, y, 0))
	local styles = { "Weathered", "Harbor", "Abandoned", "Burned", "Frozen", "Infected", "Spectral", "Sunken", "Pirate", "Military", "Research", "Enchanted" }
	local x = -140
	for _, s in styles do
		Architecture.shack(k:styled(s):at(CFrame.new(x + 7, 0, 4)), { role = if s == "Harbor" then "Paint2" else nil })
		caption(k, s, CFrame.new(x + 7, 1.2, -16))
		x += 23.5
	end
end

function Galleries.nature(kit)
	-- a long sandy island strip so the plants stand on ground
	Landforms.island(kit, { lobes = { { -70, 0, 20 }, { -30, 0, 20 }, { 10, 0, 20 }, { 50, 0, 20 }, { 85, 0, 16 } }, height = 2, beach = 6 })
	local g = kit:at(CFrame.new(0, 2, 0))
	local x = -88
	local items = {
		{ "Palm", function(c) Props.palm(g, c) end },
		{ "Broadleaf", function(c) Props.tree(g, c) end },
		{ "Pine", function(c) Props.pine(g, c) end },
		{ "Dead tree", function(c) Props.deadTree(g, c) end },
		{ "Bush", function(c) Props.bush(g, c) end },
		{ "Rock", function(c) Props.rock(g, c, 8) end },
		{ "Coral", function(c) Props.coral(g, c, 5) end },
		{ "Glowing coral", function(c) Props.coral(g, c, 5, { glow = true }) end },
		{ "Crystal", function(c) Props.crystal(g, c, 8) end },
	}
	for _, it in items do
		it[2](CFrame.new(x, 0, 2))
		caption(g, it[1], CFrame.new(x, 1.2, -12))
		x += 22
	end
end

function Galleries.maritime(kit)
	local y = 2
	stage(kit, -100, 100, 40, y)
	local k = kit:at(CFrame.new(0, y, 0))
	local x = -92
	local items = {
		{ "Lamp post", function(c) Props.lampPost(k, c) end },
		{ "Bollard", function(c) Props.bollard(k, c) end },
		{ "Anchor", function(c) Props.anchor(k, c) end },
		{ "Sign post", function(c) Props.signPost(k, c, "TO THE HARBOUR") end },
		{ "Net", function(c) Props.net(k, c) end },
		{ "Net pile", function(c) Props.netPile(k, c) end },
		{ "Buoy", function(c) Props.buoy(k, c) end },
		{ "Oars", function(c) Props.oars(k, c) end },
		{ "Broken mast", function(c) Props.brokenMast(k, c, 12) end },
		{ "Lifeboat", function(c) Props.lifeboat(k, c) end },
		{ "Barrels", function(c) Props.barrelStack(k, c, 3) end },
		{ "Crates", function(c) Props.crateStack(k, c, 3) end },
		{ "Sacks", function(c) Props.sacks(k, c, 4) end },
		{ "Rubble", function(c) Props.rubble(k, c, 5) end },
		{ "Broken planks", function(c) Props.brokenPlanks(k, c, 5) end },
		{ "Campfire", function(c) Props.campfire(k, c) end },
	}
	for _, it in items do
		it[2](CFrame.new(x, 0, 4))
		caption(k, it[1], CFrame.new(x, 1.2, -16))
		x += 12
	end
end

function Galleries.horror(kit)
	local y = 2
	stage(kit, -100, 100, 40, y)
	local k = kit:at(CFrame.new(0, y, 0))
	local x = -92
	local items = {
		{ "Gravestones", function(c) for i = 1, 3 do Props.gravestone(k, c * CFrame.new((i - 2) * 3, 0, 0), { kind = i, mound = false }) end end },
		{ "Bones", function(c) Props.bones(k, c) end },
		{ "Skull", function(c) Props.skull(k, c) end },
		{ "Idol", function(c) Props.idol(k, c, 3) end },
		{ "Carving", function(c) require(script.Parent.Parent.Architecture).carving(k:styled("Ancient"), c * CFrame.new(0, 3, 0), 8, 6, { glyph = "Glow" }) end },
		{ "Giant rib", function(c) Props.rib(k, c, 14) end },
		{ "Pipes", function(c) Props.pipe(k, (c * CFrame.new(-3, 1, 0)).Position, (c * CFrame.new(3, 4, 0)).Position, 1.2) Props.pipe(k, (c * CFrame.new(-3, 0.6, 1.5)).Position, (c * CFrame.new(3, 0.6, 1.5)).Position, 1.6) end },
		{ "Boiler", function(c) Props.boiler(k, c) end },
		{ "Machinery", function(c) Props.machinery(k, c) end },
		{ "Fuel tank", function(c) Props.fuelTank(k, c, 7, 7) end },
		{ "Workbench", function(c) Props.workbench(k, c) end },
		{ "Coal heap", function(c) Props.coalHeap(k, c) end },
		{ "Gold pile", function(c) Props.goldPile(k, c, 3) end },
	}
	for _, it in items do
		it[2](CFrame.new(x, 0, 4))
		caption(k, it[1], CFrame.new(x, 1.2, -16))
		x += 14
	end
end

-- Physical items: a terrain floor (so draggable items never fall when this gallery's model is streamed out) and every
-- item definition spawned as a real item through ItemService, on first build only.
function Galleries.items(kit)
	-- the floor is aligned to the 4-stud voxel grid (top exactly at y 4): a partly filled voxel lets thin items sink
	local y = 4
	kit:terrainBlock(CFrame.new(0, 0, 0), Vector3.new(120, 8, 40), "WoodPlanks")
	for x = -56, 56, 16 do
		for _, z in { -18, 18 } do
			kit:post(Vector3.new(x, -16, z), 12, 1.6, "Pile", { detail = true })
		end
	end
	local defs = require(ReplicatedStorage.Shared.Items.ItemDefinitions).all()
	local ids = {}
	for id in defs do
		table.insert(ids, id)
	end
	table.sort(ids, function(a, b)
		local da, db = defs[a], defs[b]
		if da.Category ~= db.Category then
			return da.Category < db.Category
		end
		return a < b
	end)
	local origin = kit.shared.origin
	local spots = {}
	for i, id in ids do
		local col = (i - 1) % 10
		local rowi = (i - 1) // 10
		local p = CFrame.new(-50 + col * 11, y, -8 + rowi * 10)
		kit:sign(defs[id].DisplayName, p * CFrame.new(0, 0.9, -3.4), Vector2.new(8, 1.4), { maxDistance = 120 })
		table.insert(spots, { id = id, cf = p * CFrame.new(0, defs[id].Size.Y / 2 + 0.15, 0) })
	end
	-- spawn once, after the terrain is stamped (PrefabService stamps after the builder returns)
	task.delay(1, function()
		local ItemService = require(game:GetService("ServerScriptService").Server.Items.ItemService) :: any
		for _, s in spots do
			pcall(ItemService.spawn, s.id, origin * s.cf)
		end
	end)
end

return Galleries
