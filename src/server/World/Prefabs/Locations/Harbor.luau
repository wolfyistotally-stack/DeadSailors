--!nonstrict
-- The fortified floating harbour: the start harbour AND every checkpoint harbour (one prefab, Variant.Role).
-- Layout follows the owner's references ("Layout of safe harbor.png", "fortified floating city reference 2.png"):
--
--        sea gate (-Z, open ocean)         towers + bridge high above the funnel
--   ┌──────────┐  ~~~~ canal ~~~~  ┌──────────┐
--   │ General  │                   │Shipwright│
--   │ Gunsmith │      (64 wide)    │ Medical  │
--   │ Trading  │   [ steamship ]   │Equipment │
--   │  quay    │=pier        pier= │  quay    │
--   └──────────┘   rear gate (+Z)  └──────────┘
--
-- Scale is Dead Rails' walled town (§1.2 "13:02"): every shop is within ~60 studs of the berth, the walk from the
-- ship to the farthest door is under 15 s. Quays are timber decks on piles and pontoons at y = 6 (the steamship's deck
-- is 6.5), so stepping between ship, pier and quay is level. The ship lies in the canal with its aft hull ladders
-- (z +17 in hull space) against two finger piers, so players climb the ship's ladder from the pier or hop the rail.
--
-- Prefab space: canal centre at the waterline; the berth (ship root) is at Berth below, bow toward the gate.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)

local Harbor = {}

local CANAL = 32 -- canal half-width
local QY = 6 -- quay deck height
local WALL_X = 82 -- side wall centre line
local FRONT_Z = -128
local REAR_Z = 128
local BERTH = CFrame.new(0, 0, 40) -- ship root: bow -Z toward the gate
Harbor.Berth = BERTH

local SHOPS = {
	-- side = -1: west quay (fronts face +X), side = 1: east quay (fronts face -X)
	{ side = -1, z = -82, name = "General Store", shop = "General", role = "Paint1", awning = "CanvasDark" },
	{ side = -1, z = -46, name = "Gunsmith", shop = "Gunsmith", role = "Paint5", awning = "CanvasDark" },
	{ side = -1, z = -10, name = "Trading Post", shop = "TradingPost", role = "Paint4", awning = "Canvas" },
	{ side = 1, z = -82, name = "Shipwright", shop = "Shipwright", role = "Paint2", awning = "Canvas", workshop = true },
	{ side = 1, z = -46, name = "Medical Shop", shop = "Medical", role = "Paint1", awning = "Canvas", medical = true },
	{ side = 1, z = -10, name = "Equipment & Defences", shop = "Equipment", role = "Paint3", awning = "CanvasDark" },
}

local function quay(kit, side: number)
	-- deck: one collider per quay plus a plank skin, the canal edge timber and fenders
	local x0, x1 = side * CANAL, side * (WALL_X + 3)
	local cx, w = (x0 + x1) / 2, math.abs(x1 - x0)
	local len = REAR_Z - FRONT_Z - 6
	local cz = (FRONT_Z + REAR_Z) / 2 + 3
	kit:box(Vector3.new(w, 3, len), CFrame.new(cx, QY - 1.5, cz), "Floor", { name = "QuayDeck" })
	-- promenade boards along the canal (a lighter run, reads as a walkway)
	kit:box(Vector3.new(12, 0.2, len), CFrame.new(side * (CANAL + 6), QY + 0.05, cz), "Plank", { detail = true, name = "Promenade" })
	-- canal edge: capping beam, fender timbers, pontoons and piles below
	kit:box(Vector3.new(1.2, 1.4, len), CFrame.new(side * (CANAL + 0.6), QY - 0.2, cz), "Trim", { name = "QuayEdge" })
	for z = FRONT_Z + 8, REAR_Z - 4, 8 do
		kit:box(Vector3.new(0.8, 5, 0.8), CFrame.new(side * (CANAL - 0.2), QY - 3, z), "Pile", { detail = true })
		kit:post(Vector3.new(side * (CANAL + 1.5), -16, z), 16 + QY - 3, 1.6, "Pile", { detail = true })
	end
	kit:cyl(len, 4.5, CFrame.new(side * (CANAL + 4), 0.6, cz) * CFrame.Angles(0, math.rad(90), 0), "DarkWood", { detail = true, name = "Pontoon" })
	kit:cyl(len, 4.5, CFrame.new(side * (WALL_X - 8), 0.6, cz) * CFrame.Angles(0, math.rad(90), 0), "DarkWood", { detail = true, name = "Pontoon" })
	-- bollards along the edge and ladders down to the water for swimmers
	for z = FRONT_Z + 18, REAR_Z - 10, 18 do
		Props.bollard(kit, CFrame.new(side * (CANAL + 2), QY, z))
	end
	for _, z in { -64, -28, 20, 96 } do
		kit:ladder(Vector3.new(side * (CANAL - 0.6), -5, z), QY + 5, Vector3.new(side, 0, 0), { role = "Iron" })
	end
	-- rear harbour square: cargo waiting to be loaded, a lamp, the harbour office sign
	Props.crateStack(kit, CFrame.new(side * 60, QY, 70) * CFrame.Angles(0, 0.3 * side, 0), 3)
	Props.barrelStack(kit, CFrame.new(side * 66, QY, 92), 3)
	Props.sacks(kit, CFrame.new(side * 48, QY, 104), 5)
	Props.netPile(kit, CFrame.new(side * 44, QY, 84))
	kit:marker("Loot", CFrame.new(side * 56, QY + 0.5, 84), { Tier = 1, Tutorial = true })
end

local function shop(kit, s: any)
	local rot = CFrame.Angles(0, math.rad(if s.side < 0 then -90 else 90), 0)
	local front = s.side * (CANAL + 12) -- shop fronts 12 studs back from the canal edge
	local d = 20
	local k = kit:at(CFrame.new(front + s.side * d / 2, QY, s.z) * rot):styled("Harbor")
	local info = Architecture.merchant(k, {
		w = 26,
		d = d,
		h = 12,
		floorY = 0.6,
		plinth = false,
		role = s.role,
		sign = s.name,
		shop = s.shop,
		awning = s.awning,
		signColor = Color3.fromRGB(236, 220, 176),
	})
	-- one warm light inside each shop (the window glow reads from the canal at dusk)
	local lamp = k:box(Vector3.new(0.8, 0.8, 0.8), CFrame.new(0, 11, 0), "WindowLit", { detail = true, name = "ShopLamp" })
	k:light(lamp, Color3.fromRGB(255, 200, 140), 26, 0.9)
	if s.medical then
		-- red cross on the false front and a cot inside
		k:box(Vector3.new(1, 3.4, 0.2), CFrame.new(-9.5, 14.8, -d / 2 - 0.1), { Color = Color3.fromRGB(176, 40, 36), Material = Enum.Material.SmoothPlastic }, { detail = true })
		k:box(Vector3.new(3.4, 1, 0.2), CFrame.new(-9.5, 14.8, -d / 2 - 0.1), { Color = Color3.fromRGB(176, 40, 36), Material = Enum.Material.SmoothPlastic }, { detail = true })
		k:box(Vector3.new(3, 1.6, 7), CFrame.new(8, 1.4, 3), "Canvas", { name = "Cot" })
		k:marker("Interaction", CFrame.new(8, 2.4, 3), { Kind = "Revive" })
	end
	if s.workshop then
		-- the shipwright works outside: timber stacks and the ribs of a boat on trestles beside the shop
		local w = kit:at(CFrame.new(s.side * (CANAL + 16), QY, s.z + 26) * rot)
		for i = -3, 3 do
			w:box(Vector3.new(0.6, 4 - math.abs(i) * 0.35, 0.6), CFrame.new(i * 1.6, 2.2, 0) * CFrame.Angles(0, 0, 0), "Plank", { detail = true })
			w:beam(Vector3.new(i * 1.6, 0.6, -2.6 + math.abs(i) * 0.25), Vector3.new(i * 1.6, 4 - math.abs(i) * 0.3, 0), 0.4, 0.4, "Plank", { detail = true })
			w:beam(Vector3.new(i * 1.6, 0.6, 2.6 - math.abs(i) * 0.25), Vector3.new(i * 1.6, 4 - math.abs(i) * 0.3, 0), 0.4, 0.4, "Plank", { detail = true })
		end
		w:box(Vector3.new(11, 0.6, 0.8), CFrame.new(0, 0.5, 0), "Trim", { name = "Keel" })
		for _, x in { -5, 5 } do
			w:box(Vector3.new(1, 1, 5), CFrame.new(x, 0.5, 0), "Trim", { name = "Trestle" })
		end
		Props.crateStack(w, CFrame.new(9, 0, 4), 2)
		w:box(Vector3.new(8, 1.2, 1.2), CFrame.new(-8, 0.6, 4), "Plank", { name = "Timber" })
		w:box(Vector3.new(8, 1.2, 1.2), CFrame.new(-8, 1.8, 4.3), "Plank", { detail = true })
		w:marker("Display", CFrame.new(0, 0.5, 0), { Shop = "Shipwright", Kind = "ShipUpgrades" })
	end
	return info
end

-- Gate: two stone towers flanking the canal, a stone bridge between them high enough for the funnel and masts,
-- timber gate leaves (open, or shut across the canal), and a chain boom.
local function gate(kit, z: number, open: boolean, facing: number)
	for _, side in { -1, 1 } do
		local t = kit:at(CFrame.new(side * (CANAL + 8), 0, z)):styled("Harbor")
		t:box(Vector3.new(17, 10, 17), CFrame.new(0, -1, 0), "Foundation", { name = "TowerBase" })
		-- door faces into the harbour (+Z for the sea gate, -Z for the rear gate); the top (y QY + 40) is level with
		-- the bridge deck so the wall walk continues across the canal
		Architecture.stoneTower(t:at(CFrame.Angles(0, if facing < 0 then math.pi else 0, 0)), { size = 16, height = 42, baseY = QY - 2, role = "Stone", doorSide = "front" })
		-- banner
		t:box(Vector3.new(0.2, 10, 5), CFrame.new(-side * 8.2, QY + 30, 0), { Color = Color3.fromRGB(120, 36, 32), Material = Enum.Material.Fabric }, { detail = true, name = "Banner" })
		if open then
			-- gate leaf swung back against the tower face
			t:box(Vector3.new(1.2, 26, 20), CFrame.new(-side * 8.8, 12, facing * 18), "Door", { detail = true, name = "GateLeaf" })
		end
	end
	-- the bridge: a stone span at y 42..46 (the steamship tops out ~32 above the water)
	local b = kit:at(CFrame.new(0, 0, z)):styled("Harbor")
	b:box(Vector3.new(2 * CANAL + 2, 4, 12), CFrame.new(0, QY + 38, 0), "Stone", { name = "GateBridge" })
	b:box(Vector3.new(2 * CANAL + 2, 2, 12.6), CFrame.new(0, QY + 35.6, 0), "StoneDark", { detail = true })
	for _, zz in { -5.6, 5.6 } do
		b:box(Vector3.new(2 * CANAL, 1.6, 1), CFrame.new(0, QY + 40.8, zz), "Stone", { name = "Parapet" })
		for x = -CANAL + 1.5, CANAL - 1.5, 5 do
			b:box(Vector3.new(2.4, 2.2, 1), CFrame.new(x, QY + 42.7, zz), "Stone", { name = "Merlon" })
		end
	end
	b:sign("DEAD SAILORS HARBOUR", CFrame.new(0, QY + 35.6, facing * 6.6) * CFrame.Angles(0, if facing < 0 then 0 else math.pi, 0), Vector2.new(34, 3.4), { maxDistance = 600, face = Enum.NormalId.Front, textColor = Color3.fromRGB(226, 206, 160) })
	if not open then
		-- closed: timber leaves across the canal (a ship can't pass) and the boom chain
		for _, side in { -1, 1 } do
			b:box(Vector3.new(CANAL, 24, 1.6), CFrame.new(side * CANAL / 2, 9, 0), "Door", { name = "GateLeafClosed" })
			for x = 4, CANAL - 4, 7 do
				b:box(Vector3.new(0.6, 24.2, 1.8), CFrame.new(side * x, 9, 0), "Iron", { detail = true })
			end
		end
	end
	b:rod(Vector3.new(-CANAL, 1.2, facing * 3), Vector3.new(CANAL, 1.2, facing * 3), 0.9, "Iron", { detail = true, name = "BoomChain" })
	b:marker("Encounter", CFrame.new(0, 0, facing * 20), { Kind = "Gate", Open = open })
end

-- Curtain walls round the outside with a walkway, corner towers and stairs up from each quay.
local function walls(kit)
	local k = kit:styled("Harbor")
	for _, side in { -1, 1 } do
		-- side wall along the outer edge
		Architecture.fortWall(k, Vector3.new(side * WALL_X, QY, FRONT_Z + 4), Vector3.new(side * WALL_X, QY, REAR_Z - 4), 16, { thick = 6, outward = -side * -1, baseY = -QY - 8 })
		-- front and rear walls from the gate towers to the corners
		for _, z in { FRONT_Z, REAR_Z } do
			Architecture.fortWall(k, Vector3.new(side * (CANAL + 16), QY, z), Vector3.new(side * (WALL_X + 3), QY, z), 16, { thick = 6, outward = if z < 0 then side else -side, baseY = -QY - 8 })
		end
		-- corner towers
		for _, z in { FRONT_Z, REAR_Z } do
			local t = k:at(CFrame.new(side * WALL_X, 0, z))
			t:box(Vector3.new(15, 14, 15), CFrame.new(0, -1, 0), "Foundation", { name = "TowerBase" })
			Architecture.stoneTower(t:at(CFrame.Angles(0, math.rad(if side < 0 then 90 else -90), 0)), { size = 14, height = 26, baseY = QY, role = "Stone", door = false })
		end
		-- stairs up to the wall walk (inside face), mid-quay
		k:stairs(Vector3.new(side * (WALL_X - 4.6), QY, 46), Vector3.new(0, 0, -1), 16, 3.6, "Stone", { tread = 1.4, stringers = false })
		-- a lantern on every corner tower top
		k:lantern(CFrame.new(side * WALL_X, QY + 29, FRONT_Z), { range = 28 })
	end
end

function Harbor.fortified(kit, variant: any)
	local role = variant.Role or "Checkpoint"
	local k = kit:styled("Harbor")
	quay(k, -1)
	quay(k, 1)
	-- shops
	for _, s in SHOPS do
		shop(k, s)
	end
	-- promenade lamp posts (three per side: gate, middle, berth)
	for _, side in { -1, 1 } do
		for _, z in { -64, -28, 30 } do
			-- the lamp arm (-Z of the post) reaches out over the canal edge
			Props.lampPost(k, CFrame.new(side * (CANAL + 3), QY, z) * CFrame.Angles(0, math.rad(if side < 0 then -90 else 90), 0), 8, { range = 26, brightness = 1.2 })
		end
	end
	-- the berth: finger piers reaching to the ship's aft hull ladders (hull x = ±13.75, z = +17)
	for _, side in { -1, 1 } do
		local z = BERTH.Position.Z + 17
		Architecture.pier(k, Vector3.new(side * CANAL, 0, z), Vector3.new(side * 16.4, 0, z), 7, QY, { ladder = false, bollards = false })
		Props.bollard(k, CFrame.new(side * 19, QY, z - 2.4))
		-- a second, short gangway step at the bow ladder (hull z = -8)
		Architecture.pier(k, Vector3.new(side * CANAL, 0, BERTH.Position.Z - 8), Vector3.new(side * 16.4, 0, BERTH.Position.Z - 8), 5, QY, { ladder = false, bollards = false })
		k:marker("Dock", CFrame.new(side * 16.4, QY, z), { Kind = "Berth", Ladder = "Aft" })
		k:marker("Dock", CFrame.new(side * 16.4, QY, BERTH.Position.Z - 8), { Kind = "Berth", Ladder = "Fore" })
	end
	-- mooring rope from the piers to nowhere (the real ship ties up later; ropes read as "berth")
	k:marker("Dock", BERTH, { Kind = "ShipSpawn", Ship = "Steamship" })
	-- gates: sea gate always open; rear gate open for a checkpoint, shut (boom + leaves) for the start harbour
	gate(k, FRONT_Z, true, -1)
	gate(k, REAR_Z, role ~= "Start", 1)
	walls(k)
	-- guards' posts on the walls (future friendly NPC guards, as Dead Rails' rifle guards)
	for _, side in { -1, 1 } do
		for _, z in { -90, -20, 50 } do
			k:marker("Interaction", CFrame.new(side * WALL_X, QY + 16.5, z), { Kind = "GuardPost" })
		end
	end
	-- night-raid spawn points outside the walls (Phase 4) and the harbour's own ambience
	for _, p in { Vector3.new(-120, 0, 0), Vector3.new(120, 0, 0), Vector3.new(0, 0, -170), Vector3.new(0, 0, 170) } do
		k:marker("Enemy", CFrame.new(p), { Group = "NightRaid", Water = true })
	end
	local amb = k:box(Vector3.new(1, 1, 1), CFrame.new(0, 10, 0), "Iron", { invisible = true, collide = false, query = false, name = "Ambience" })
	local sound = Instance.new("Sound")
	sound.Name = "HarborAmbience"
	sound.SoundId = "rbxassetid://9112829367"
	sound.Looped = true
	sound.Volume = 0.4
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = 60
	sound.RollOffMaxDistance = 260
	sound.Playing = true
	sound.Parent = amb
	k:marker("Sound", CFrame.new(0, 10, 0), { Kind = "HarborAmbience" })
	kit.shared.root:SetAttribute("HarborRole", role)
	kit.shared.root:SetAttribute("BerthZ", BERTH.Position.Z)
end

return Harbor
