--!nonstrict
-- Shipwrecks and abandoned vessels. Visual hulls are open-top Blender shells (hull_cargo / hull_gunboat / hull_sail,
-- tools/blender/build_propkit.py) built from Boat Rivals' parametric hull; decks, holds, superstructure and every
-- collider are parts placed from the same hull lines (Hulls.luau). Without the meshes the colliders are drawn instead
-- (a boxy but complete fallback). The beached wreck reuses Boat Rivals' pirate wreck (pir_wreck) directly.
-- Vessel state (Destroyed / Derelict, Capturable) lives in the registry and on the model's attributes.
local Architecture = require(script.Parent.Parent.Architecture)
local Props = require(script.Parent.Parent.Props)
local Landforms = require(script.Parent.Parent.Landforms)
local Styles = require(script.Parent.Parent.Styles)
local Hulls = require(script.Parent.Parent.Hulls)

local Vessels = {}

local rgb = Color3.fromRGB
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function mast(kit, base: Vector3, height: number, d: number, role: any, yards: { any }?)
	kit:post(base, height, d, role, { name = "Mast" })
	for _, y in yards or {} do
		kit:box(Vector3.new(y[2], 0.5, 0.5), CFrame.new(base.X, base.Y + y[1], base.Z), role, { detail = true, name = "Yard" })
	end
end

local function hatchHold(kit, spec, z0: number, z1: number, halfW: number, floorY: number, role: any)
	local zm = (z0 + z1) / 2
	local deck = Hulls.deckY(spec, zm)
	-- the hull narrows toward the bilge: keep the box inside it
	local inner = math.min(Hulls.half(spec, Hulls.u(spec, z0)), Hulls.half(spec, Hulls.u(spec, z1))) - 2.8
	kit:box(Vector3.new(inner * 2, 1, z1 - z0), CFrame.new(0, floorY - 0.5, zm), "Plank", { name = "HoldFloor" })
	for _, z in { z0, z1 } do
		kit:box(Vector3.new(inner * 2, deck - floorY, 0.6), CFrame.new(0, (deck + floorY) / 2, z), role, { name = "Bulkhead" })
	end
	for _, s in { -1, 1 } do
		kit:box(Vector3.new(0.5, deck - floorY, z1 - z0), CFrame.new(s * inner, (deck + floorY) / 2, zm), role, { name = "HoldSide" })
		-- hatch coaming round the opening
		kit:box(Vector3.new(0.6, 1.2, z1 - z0 + 1.2), CFrame.new(s * (halfW + 0.3), deck + 0.6, zm), "Rust", { name = "Coaming" })
	end
	for _, z in { z0 - 0.3, z1 + 0.3 } do
		kit:box(Vector3.new(halfW * 2 + 1.2, 1.2, 0.6), CFrame.new(0, deck + 0.6, z), "Rust", { name = "Coaming" })
	end
	-- ladder down the forward bulkhead, at the hatch edge
	kit:ladder(Vector3.new(halfW - 1.5, floorY, z0 + 0.7), deck - floorY + 1.6, Vector3.new(0, 0, -1), { role = "Iron" })
	return deck, inner
end

-- Abandoned cargo ship (tramp steamer). Variant.Style: "Rust" (Open Sea) | "Quarantine" (Blood Sea hospital ship).
function Vessels.cargoShip(kit, variant)
	local quarantine = variant.Style == "Quarantine"
	local spec = Hulls.Specs.cargo
	local style = if quarantine then Styles.Infected else Styles.Industrial
	local k = kit:at(CFrame.Angles(0, 0, math.rad(2.5))):styled(style)
	local holds = { { -36, -20 }, { -14, 2 }, { 28, 40 } }
	local gaps = {}
	for _, h in holds do
		table.insert(gaps, { h[1], h[2], 4.5 })
	end
	local hasMesh = k:hasMesh("hull_cargo")
	Hulls.build(k, spec, { holes = holds, deckGaps = gaps, holdFloor = 3.5, visible = not hasMesh, hullRole = if quarantine then "Paint1" else "Iron", deckRole = "Plank" })
	if hasMesh then
		k:mesh("hull_cargo", CFrame.new(), { pieceColors = if quarantine then { Topsides = rgb(196, 190, 176), Bulwark = rgb(186, 180, 166), Boot = rgb(44, 110, 70) } else nil })
	end
	for i, h in holds do
		local deck = hatchHold(k, spec, h[1], h[2], 4.5, 3.5, "WallAlt")
		local zm = (h[1] + h[2]) / 2
		Props.crateStack(k, CFrame.new(-3.5, 3.5, zm + 2), 3)
		Props.barrelStack(k, CFrame.new(3.5, 3.5, zm - 2) * CFrame.Angles(0, math.rad(90), 0), 2, { pyramid = false })
		k:marker("Loot", CFrame.new(0, 4, zm), { Tier = 2, Hold = i })
		k:marker("Loot", CFrame.new(-4, 4, zm - 4), { Tier = 1, Hold = i })
		k:marker("Fuel", CFrame.new(4, 4, zm + 4), { Kind = if i == 3 then "Coal" else "Crate", Count = 3 })
		k:marker("Enemy", CFrame.new(0, 4, zm), { Group = "Hold" .. i, Max = 2 })
		if quarantine and i == 3 then
			-- the sealed hold: planks nailed over the hatch, a warning
			for x = -4, 4, 1.6 do
				k:box(Vector3.new(1.2, 0.3, h[2] - h[1] + 1.4), CFrame.new(x, deck + 1.3, zm), "Plank", { name = "HatchBoard" })
			end
			k:sign("SEALED — CONTAGION", CFrame.new(0, deck + 1.6, h[1] - 1.2) * CFrame.Angles(math.rad(-80), 0, 0), Vector2.new(7, 1.6), { textColor = rgb(200, 40, 36) })
			k:marker("Valuable", CFrame.new(0, 4, zm), { Tier = 3, Sealed = true })
		end
	end
	-- midships: bridge house, wheelhouse on top, funnel behind
	local bz = 13
	local by = Hulls.deckY(spec, bz)
	local house = k:at(CFrame.new(0, by, bz)):styled(if quarantine then Styles.Infected else Styles.make("ShipWhite", { Wall = Styles.Base.Paint1, WallAlt = Styles.Base.Paint1, Trim = Styles.Base.Rust, Damage = 0.3 }))
	Architecture.house(house, { w = 16, d = 14, h = 7, floorY = 0.1, plinth = false, roof = "Flat", role = "Wall", doors = { { side = "front", x = -4, w = 3.6, h = 6.6 }, { side = "back", x = 4, w = 3.6, h = 6.6, kind = "door" } }, windows = { { side = "left", x = -3, w = 1.6, h = 1.6, sill = 3.6 }, { side = "left", x = 3, w = 1.6, h = 1.6, sill = 3.6 }, { side = "right", x = -3, w = 1.6, h = 1.6, sill = 3.6 }, { side = "right", x = 3, w = 1.6, h = 1.6, sill = 3.6 } }, loot = 3, lootTier = 2, enemies = 2, fuel = 1, name = "BridgeHouse" })
	Architecture.house(house:at(CFrame.new(0, 7.9, -1)), { w = 11, d = 7, h = 5.5, floorY = 0.1, plinth = false, roof = "Flat", role = "Wall", doors = { { side = "back", x = 3, w = 3, h = 5.2, kind = "door" } }, windows = { { side = "front", x = -3, w = 2.4, h = 2, sill = 2.4 }, { side = "front", x = 0, w = 2.4, h = 2, sill = 2.4 }, { side = "front", x = 3, w = 2.4, h = 2, sill = 2.4 } }, loot = 1, enemies = 0, fuel = 0, name = "Wheelhouse" })
	house:cyl(0.4, 2.4, CFrame.new(0, 9.4, -3.2) * CFrame.Angles(0, math.rad(90), 0), "Brass", { detail = true, name = "Wheel" })
	house:ladder(Vector3.new(-8.6, 0, 4), 8.4, Vector3.new(1, 0, 0), { role = "Iron" })
	house:marker("Valuable", CFrame.new(0, 8.4, -1), { Tier = 2, Kind = "CaptainsSafe" })
	local fz = 23
	local fy = Hulls.deckY(spec, fz)
	k:cyl(15, 5, CFrame.new(0, fy + 7.5, fz) * UPRIGHT, "Iron", { name = "Funnel" })
	k:cyl(2.2, 5.2, CFrame.new(0, fy + 11.5, fz) * UPRIGHT, if quarantine then { Color = rgb(200, 170, 50), Material = Enum.Material.Metal } else "Rust", { detail = true })
	-- masts and derricks over the holds
	mast(k, Vector3.new(0, Hulls.deckY(spec, -17), -17), 30, 1.3, "Rust", { { 20, 9 } })
	mast(k, Vector3.new(0, Hulls.deckY(spec, 25.5), 25.5), 26, 1.2, "Rust", { { 17, 8 } })
	k:beam(Vector3.new(0, Hulls.deckY(spec, -17) + 2, -17.6), Vector3.new(0, Hulls.deckY(spec, -17) + 12, -28), 0.6, 0.6, "Rust", { detail = true, name = "Derrick" })
	k:beam(Vector3.new(0, Hulls.deckY(spec, 25.5) + 2, 26.2), Vector3.new(2, Hulls.deckY(spec, 25.5) + 10, 34), 0.6, 0.6, "Rust", { detail = true, name = "Derrick" })
	k:rod(Vector3.new(0, Hulls.deckY(spec, -17) + 30, -17), Vector3.new(0, Hulls.deckY(spec, -52) + 1.4, -52), 0.2, "Rope", { detail = true })
	k:rod(Vector3.new(0, Hulls.deckY(spec, -17) + 30, -17), Vector3.new(0, fy + 15, fz), 0.2, "Rope", { detail = true })
	-- lifeboat davits: one boat still hanging, one empty pair of davits
	for i, z in { 18, 8 } do
		local s = -1
		local half = Hulls.half(spec, Hulls.u(spec, z))
		for _, dz in { -3, 3 } do
			k:beam(Vector3.new(s * (half - 1), Hulls.deckY(spec, z), z + dz), Vector3.new(s * (half + 1.2), Hulls.deckY(spec, z) + 6, z + dz), 0.4, 0.4, "Iron", { detail = true })
		end
		if i == 1 then
			Props.lifeboat(k, CFrame.new(s * (half + 1.4), Hulls.deckY(spec, z) + 2, z), { parts = true })
		end
	end
	-- boarding: a rope ladder over the port side, amidships
	local lz = 4
	local lh = Hulls.half(spec, Hulls.u(spec, lz))
	k:ladder(Vector3.new(-lh - 0.5, -2.5, lz), Hulls.deckY(spec, lz) + spec.bw + 2.6, Vector3.new(1, 0, 0), { role = "Rope" })
	k:marker("Dock", CFrame.new(-lh - 4, 0, lz), { Kind = "Ladder" })
	if quarantine then
		-- quarantine flag, sick-bay tents on deck, red crosses, growth
		k:box(Vector3.new(0.1, 3, 4.5), CFrame.new(0.2, Hulls.deckY(spec, 25.5) + 22, 23.3), { Color = rgb(226, 196, 50), Material = Enum.Material.Fabric }, { detail = true, name = "QuarantineFlag" })
		Architecture.tent(k:at(CFrame.new(0, Hulls.deckY(spec, -6), -6)), { w = 8, d = 6, h = 4.6, role = "Canvas" })
		for _, s in { -1, 1 } do
			k:box(Vector3.new(0.2, 3, 1), CFrame.new(s * 8.1, by + 3.6, bz), { Color = rgb(180, 30, 30), Material = Enum.Material.SmoothPlastic }, { detail = true })
			k:box(Vector3.new(0.2, 1, 3), CFrame.new(s * 8.1, by + 3.6, bz), { Color = rgb(180, 30, 30), Material = Enum.Material.SmoothPlastic }, { detail = true })
		end
		for _ = 1, 10 do
			local z = k:rand(-48, 46)
			local x = k:rand(-6, 6)
			k:ball(k:rand(0.8, 2), Hulls.deckPoint(spec, x, z), "Growth", { detail = true })
		end
		k:marker("Encounter", CFrame.new(0, by, bz), { Kind = "Infected" })
	else
		k:marker("Encounter", CFrame.new(0, by, bz), { Kind = "Derelict" })
	end
end

-- Wrecked gunboat: sunk by the stern, listing, shell-holed.
function Vessels.gunboat(kit)
	local spec = Hulls.Specs.gunboat
	local k = kit:at(CFrame.new(0, -1.8, 0) * CFrame.Angles(math.rad(6), 0, math.rad(9))):styled("Military")
	local hasMesh = k:hasMesh("hull_gunboat")
	Hulls.build(k, spec, { visible = not hasMesh, hullRole = "Metal", deckRole = { Color = rgb(84, 86, 86), Material = Enum.Material.DiamondPlate } })
	if hasMesh then
		k:mesh("hull_gunboat", CFrame.new(), {})
	end
	-- bow gun on its turntable, jammed and slewed
	local gz = -18
	local gy = Hulls.deckY(spec, gz)
	local gun = k:at(CFrame.new(0, gy, gz) * CFrame.Angles(0, math.rad(35), 0))
	gun:cyl(0.8, 5, CFrame.new(0, 0.4, 0) * UPRIGHT, "Metal", { name = "Turntable" })
	gun:box(Vector3.new(2.6, 2.2, 3), CFrame.new(0, 1.9, 0.4), "Metal", { name = "Breech" })
	gun:box(Vector3.new(4.4, 3.4, 0.3), CFrame.new(0, 2.4, -1.2) * CFrame.Angles(math.rad(-10), 0, 0), "Metal", { name = "Shield" })
	gun:cyl(6.5, 0.8, CFrame.new(0, 2.6, -4.2) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-8)), "Iron", { name = "Barrel" })
	gun:marker("Interaction", CFrame.new(0, 1, 1.5), { Kind = "MountedWeapon", Weapon = "DeckGun", Functional = false })
	-- pilothouse with smashed windows
	local pz = -3
	Architecture.house(k:at(CFrame.new(0, Hulls.deckY(spec, pz), pz)):styled(Styles.make("Wreck", { Wall = Styles.Military.Wall, Damage = 0.8 })), {
		w = 8, d = 7, h = 5.5, floorY = 0.1, plinth = false, roof = "Flat", role = "Wall",
		doors = { { side = "back", x = 0, w = 3, h = 5.2, kind = "door" } }, windows = { { side = "front", x = -2, w = 2, h = 1.8, sill = 2.6 }, { side = "front", x = 2, w = 2, h = 1.8, sill = 2.6 }, { side = "left", x = 0, w = 1.6, h = 1.6, sill = 2.6 }, { side = "right", x = 0, w = 1.6, h = 1.6, sill = 2.6 } },
		loot = 1, enemies = 1, fuel = 0, name = "Pilothouse",
	})
	-- funnel toppled across the deck, broken mast stump, the mast in the water
	local fz = 6
	k:cyl(10, 3.6, CFrame.new(2.5, Hulls.deckY(spec, fz) + 1.8, fz + 1) * CFrame.Angles(0, math.rad(70), 0), "Iron", { name = "FallenFunnel" })
	k:cyl(1.6, 3.8, CFrame.new(0, Hulls.deckY(spec, fz) + 0.8, fz) * UPRIGHT, "Iron", { detail = true, name = "FunnelStump" })
	k:post(Vector3.new(0, Hulls.deckY(spec, -9), -9), 6, 0.9, "Metal", { name = "MastStump" })
	Props.brokenMast(kit, CFrame.new(-14, -1, -8), 18)
	-- aft cabin, half flooded: the ammunition locker
	local az = 17
	Architecture.house(k:at(CFrame.new(0, Hulls.deckY(spec, az), az)):styled(Styles.make("WreckAft", { Wall = Styles.Military.WallAlt, Damage = 0.6 })), {
		w = 9, d = 8, h = 4.5, floorY = 0.1, plinth = false, roof = "Flat", role = "Wall",
		doors = { { side = "front", x = 0, w = 3, h = 4.2, kind = "door" } }, windows = {}, loot = 0, enemies = 1, fuel = 0, name = "AftCabin",
	})
	for i = -1, 1, 2 do
		k:box(Vector3.new(2.2, 1.6, 1.4), CFrame.new(i * 2.4, Hulls.deckY(spec, az) + 0.9, az + 2), { Color = rgb(70, 78, 56), Material = Enum.Material.Wood }, { name = "AmmoBox" })
		k:marker("Loot", CFrame.new(i * 2.4, Hulls.deckY(spec, az) + 1.2, az + 2), { Tier = 2, Tags = "Ammo" })
	end
	k:marker("Loot", CFrame.new(0, Hulls.deckY(spec, -10) + 0.5, -10), { Tier = 2, Tags = "Weapon" })
	k:marker("Enemy", CFrame.new(0, Hulls.deckY(spec, 0) + 0.5, 0), { Group = "Crew", Max = 3, Kind = "DrownedSailor" })
	-- shell holes, scorch, a smoke wisp, an oil slick
	for _, h in { { 1, -12, 2.4 }, { -1, 6, 1.6 }, { 1, 14, 2 }, { -1, -20, 1.4 } } do
		local z = h[2]
		local x = h[1] * (Hulls.half(spec, Hulls.u(spec, z)) + 0.05)
		k:box(Vector3.new(0.1, h[3], h[3] * 1.2), CFrame.new(x, Hulls.deckY(spec, z) - 2.2, z), { Color = rgb(14, 12, 12), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "ShellHole" })
	end
	for _ = 1, 4 do
		local z = k:rand(-22, 20)
		k:box(Vector3.new(k:rand(2, 4), 0.1, k:rand(2, 4)), CFrame.new(k:rand(-3, 3), Hulls.deckY(spec, z) + 0.05, z), { Color = rgb(24, 22, 20), Material = Enum.Material.Slate }, { detail = true, name = "Scorch" })
	end
	require(script.Parent.Settlements).smoke(k, Vector3.new(2, Hulls.deckY(spec, 6) + 2, 6), true)
	kit:box(Vector3.new(40, 0.1, 26), CFrame.new(6, 0.15, 14) * CFrame.Angles(0, 0.4, 0), { Color = rgb(10, 10, 12), Material = Enum.Material.Glass, Transparency = 0.45 }, { detail = true, name = "OilSlick", shadow = false })
	kit:marker("Dock", CFrame.new(-14, 0, 18), { Kind = "Deck" })
end

-- Beached shipwreck: Boat Rivals' pirate wreck (pir_wreck) driven onto a sandbar. Variant.Style: Weathered | Burned | Frozen.
function Vessels.beachedWreck(kit, variant)
	local styleName = variant.Style or "Weathered"
	local ground = ({ Weathered = { "Sand", "Sand" }, Burned = { "Basalt", "Asphalt" }, Frozen = { "Snow", "Glacier" } })[styleName] or { "Sand", "Sand" }
	local H = Landforms.island(kit, { lobes = { { 0, 10, 40 }, { -32, -4, 24 }, { 32, 22, 24 } }, height = 2.5, beach = 16, top = ground[1], beachMat = ground[2] })
	if styleName == "Frozen" then
		-- pack ice round the bar
		for _, p in { { -40, -30, 26 }, { 36, -26, 22 }, { 0, -44, 18 } } do
			kit:terrainCylinder(p[1], p[2], -2, 1, p[3], "Glacier")
		end
	end
	local st = kit:styled(styleName)
	local wreckCf = CFrame.new(4, 1.2, 8) * CFrame.Angles(math.rad(-3), math.rad(28), math.rad(-16))
	local colors = nil
	if styleName == "Burned" then
		colors = {}
		for _, n in { "Wood", "WoodDark", "WoodRed", "Plank", "Driftwood", "Canvas", "Rope", "Copper", "PirateRed", "PirateBlack" } do
			colors[n] = rgb(34, 28, 26)
		end
	elseif styleName == "Frozen" then
		colors = { Wood = rgb(120, 116, 116), WoodDark = rgb(86, 84, 88), WoodRed = rgb(110, 96, 96), Plank = rgb(136, 132, 132), Canvas = rgb(226, 232, 236), Seaweed = rgb(196, 214, 226) }
	end
	if st:hasMesh("pir_wreck") then
		st:mesh("pir_wreck", wreckCf, { collide = "Default", pieceColors = colors, skip = if styleName == "Burned" then { Canvas = true, Glow__LampWarm = true, WindowLit = true } else nil })
	else
		local spec = Hulls.Specs.sail
		Hulls.build(st:at(wreckCf * CFrame.new(0, -3, 0)), spec, { visible = true, hullRole = "DarkWood" })
	end
	local w = st:at(wreckCf)
	w:marker("Loot", CFrame.new(0, 6, 0), { Tier = 2 })
	w:marker("Loot", CFrame.new(1, 6, 12), { Tier = 2 })
	w:marker("Valuable", CFrame.new(0, 8, 24), { Tier = 3, Kind = "CaptainsChest" })
	w:marker("Enemy", CFrame.new(0, 6, 6), { Group = "Wreck", Max = 3 })
	-- debris trail: planks, barrels, a broken mast, rope, a dead crewman
	local top = st:at(CFrame.new(0, H, 0))
	Props.brokenMast(kit, CFrame.new(-26, 0.5, 18), 22)
	Props.brokenPlanks(top, CFrame.new(-14, 0, -4), 6)
	Props.brokenPlanks(top, CFrame.new(18, 0, -10), 5)
	Props.barrelStack(top, CFrame.new(-22, 0, 2) * CFrame.Angles(0, 0.7, 0), 2, { pyramid = false })
	Props.crateStack(top, CFrame.new(24, 0, 4), 2)
	Props.bones(top, CFrame.new(-6, 0, -12), {})
	Props.lifeboat(kit, CFrame.new(30, 0.5, -20) * CFrame.Angles(math.rad(-8), math.rad(-40), math.rad(30)))
	top:marker("Fuel", CFrame.new(-22, 1, 2), { Kind = "Barrel", Count = 2 })
	top:marker("Fuel", CFrame.new(-14, 1, -4), { Kind = "Planks", Count = 4 })
	if styleName == "Burned" then
		require(script.Parent.Settlements).smoke(st, Vector3.new(4, 10, 8), true)
		local glow = st:box(Vector3.new(4, 0.3, 3), CFrame.new(2, 3.2, 10), "Ember", { detail = true, name = "Embers" })
		st:light(glow, rgb(255, 120, 50), 18, 1.4)
		Props.rock(kit, CFrame.new(-34, 0, 26), 8, { color = rgb(36, 34, 36), material = Enum.Material.Basalt })
	elseif styleName == "Frozen" then
		for _ = 1, 10 do
			st:box(Vector3.new(st:rand(3, 7), 0.6, st:rand(3, 7)), wreckCf * CFrame.new(st:rand(-6, 6), st:rand(5, 9), st:rand(-24, 24)), "Snow", { detail = true, name = "SnowDrift" })
		end
		Props.rock(kit, CFrame.new(-34, 0, 26), 8, { color = rgb(196, 220, 234), material = Enum.Material.Glacier })
	else
		Props.palm(top, CFrame.new(-28, 0, 26))
		Props.palm(top, CFrame.new(30, 0, 30))
		Props.rock(kit, CFrame.new(-34, 0, 26), 8)
	end
end

-- Abandoned survivor raft: barrels lashed under a plank deck, a scrap shelter, a tattered sail.
function Vessels.raft(kit)
	local k = kit:at(CFrame.Angles(math.rad(2), math.rad(15), math.rad(-3)))
	for x = -1, 1 do
		for z = -1, 1, 2 do
			k:cyl(3.6, 2.6, CFrame.new(x * 3.4, 0.2, z * 3) * CFrame.Angles(0, math.rad(90), 0), { Color = rgb(112, 80, 52), Material = Enum.Material.Wood }, { name = "Float" })
		end
	end
	for i = -4, 4 do
		k:box(Vector3.new(1.2, 0.4, 10), CFrame.new(i * 1.25, 1.7, 0) * CFrame.Angles(0, math.rad(k:rand(-3, 3)), 0), "Plank", { name = "DeckPlank" })
	end
	k:box(Vector3.new(11, 0.4, 10), CFrame.new(0, 1.6, 0), "Plank", { invisible = true, name = "RaftFloor" })
	for _, z in { -4.6, 4.6 } do
		k:box(Vector3.new(11.4, 0.5, 0.6), CFrame.new(0, 2, z), "Rope", { detail = true })
	end
	-- lean-to shelter of a sail over an oar
	k:box(Vector3.new(0.4, 4, 0.4), CFrame.new(-3.6, 3.8, 2.8), "Trim", { detail = true })
	k:box(Vector3.new(0.4, 4, 0.4), CFrame.new(3.6, 3.8, 2.8), "Trim", { detail = true })
	k:box(Vector3.new(8, 0.15, 5), CFrame.new(0, 4, 1) * CFrame.Angles(math.rad(-38), 0, 0), "Canvas", { detail = true, name = "Shelter" })
	-- mast with a rag of a sail
	k:post(Vector3.new(-4, 1.8, -3.5), 8, 0.5, "Trim", { name = "Mast" })
	k:box(Vector3.new(3, 4, 0.1), CFrame.new(-2.4, 6.6, -3.5) * CFrame.Angles(0, 0, math.rad(6)), "Canvas", { detail = true, transparency = 0.15 })
	Props.sacks(k, CFrame.new(1.5, 1.9, 2), 2)
	k:box(Vector3.new(2.2, 1.8, 2.2), CFrame.new(-2, 2.8, 1.8), "Plank", { name = "SupplyCrate" })
	k:marker("Loot", CFrame.new(-2, 2.5, 1.8), { Tier = 1 })
	k:marker("Loot", CFrame.new(2, 2.5, 2), { Tier = 1 })
	k:marker("Fuel", CFrame.new(0, 2.5, -2), { Kind = "Planks" })
	Props.bones(k, CFrame.new(3, 1.9, -2), { skull = true, count = 3 })
	-- a short rope ladder on the near side so swimmers can climb aboard
	k:ladder(Vector3.new(0, -2.5, -5.6), 4.6, Vector3.new(0, 0, 1), { role = "Rope" })
end

-- Ghost ship: a three-master that should have sunk a century ago.
function Vessels.ghostShip(kit)
	local spec = Hulls.Specs.sail
	local k = kit:at(CFrame.Angles(0, 0, math.rad(-3))):styled("Ghost")
	local hasMesh = k:hasMesh("hull_sail")
	Hulls.build(k, spec, { visible = not hasMesh, hullRole = "Wall", deckRole = "Plank", holes = {} })
	if hasMesh then
		k:mesh("hull_sail", CFrame.new(), { color = rgb(112, 128, 130), transparency = 0.18, material = Enum.Material.WoodPlanks })
	end
	-- poop deck cabin (aft) and forecastle
	local aftZ = 32
	local ay = Hulls.deckY(spec, 30)
	Architecture.house(k:at(CFrame.new(0, ay, aftZ)), { w = 15, d = 13, h = 6, floorY = 0.1, plinth = false, roof = "Flat", role = "Wall", doors = { { side = "front", x = 0, w = 3.6, h = 5.6, kind = "door" } }, windows = { { side = "left", x = 0, w = 2, h = 2, sill = 2.6 }, { side = "right", x = 0, w = 2, h = 2, sill = 2.6 }, { side = "back", x = -3, w = 2, h = 2, sill = 2.6 }, { side = "back", x = 3, w = 2, h = 2, sill = 2.6 } }, loot = 2, lootTier = 3, enemies = 1, fuel = 0, name = "CaptainsCabin" })
	k:stairs(Vector3.new(-5.5, Hulls.deckY(spec, 22), 22.6), Vector3.new(0, 0, 1), 6, 3, "Plank", { tread = 1 })
	local wheel = k:at(CFrame.new(0, ay + 6.6, aftZ + 3))
	wheel:cyl(0.35, 3, CFrame.new(0, 1.8, 0) * CFrame.Angles(0, math.rad(90), 0), "DarkWood", { detail = true, name = "Wheel" })
	wheel:box(Vector3.new(0.5, 1.8, 0.5), CFrame.new(0, 0.9, 0.4), "DarkWood", { detail = true })
	wheel:marker("Boss", CFrame.new(0, 0.5, 1.5), { Kind = "GhostCaptain" })
	k:marker("Valuable", CFrame.new(0, ay + 1, aftZ + 2), { Tier = 3, Kind = "CaptainsChest" })
	-- three masts with yards and tattered glowing sails
	local masts = { { -24, 44, { 14, 24, 33 } }, { 2, 50, { 16, 27, 38 } }, { 22, 38, { 14, 24 } } }
	for _, m in masts do
		local z, h = m[1], m[2]
		local base = Hulls.deckPoint(spec, 0, z)
		mast(k, base, h, 1.3, "DarkWood", {})
		for i, y in m[3] do
			local span = 20 - i * 3
			k:box(Vector3.new(span, 0.5, 0.5), CFrame.new(0, base.Y + y, z), "DarkWood", { detail = true, name = "Yard" })
			local sailH = (if i < #m[3] then m[3][i + 1] - y else 8) - 1
			-- tattered: two or three panels with gaps
			local panels = k:int(2, 3)
			for p = 1, panels do
				local pw = span / panels - k:rand(0.4, 1.6)
				local px = -span / 2 + (p - 0.5) * span / panels
				k:box(Vector3.new(pw, sailH * k:rand(0.55, 0.95), 0.12), CFrame.new(px, base.Y + y + 0.4 + sailH / 2 * 0.9, z + 0.4) * CFrame.Angles(math.rad(k:rand(-6, 6)), 0, math.rad(k:rand(-4, 4))), { Color = rgb(186, 226, 220), Material = Enum.Material.Fabric, Transparency = 0.45 }, { detail = true, name = "Sail", shadow = false })
			end
		end
		-- shrouds to the bulwarks
		local half = Hulls.half(spec, Hulls.u(spec, z))
		for _, s in { -1, 1 } do
			k:rod(Vector3.new(0, base.Y + h * 0.8, z), Vector3.new(s * (half - 0.2), base.Y + spec.bw, z + 3), 0.15, "Rope", { detail = true })
			k:rod(Vector3.new(0, base.Y + h * 0.8, z), Vector3.new(s * (half - 0.2), base.Y + spec.bw, z - 3), 0.15, "Rope", { detail = true })
		end
	end
	-- bowsprit
	local bow = Hulls.deckPoint(spec, 0, spec.zs - spec.length + 4)
	k:beam(bow + Vector3.new(0, 1, 0), bow + Vector3.new(0, 6, -16), 0.8, 0.8, "DarkWood", { detail = true, name = "Bowsprit" })
	-- spectral lanterns and the fog that clings to her
	for i, z in { -30, -6, 18, 36 } do
		local lp = Hulls.deckPoint(spec, if i % 2 == 0 then 4 else -4, z) + Vector3.new(0, 3.2, 0)
		k:lantern(CFrame.new(lp), { color = rgb(140, 255, 220), range = 22, brightness = 1.4, light = i % 2 == 1 })
		k:box(Vector3.new(0.3, 3.2, 0.3), CFrame.new(lp - Vector3.new(0, 1.6, 0)), "DarkWood", { detail = true })
	end
	require(script.Parent.Settlements).mist(kit, Vector3.new(0, 1.5, 0), Vector3.new(40, 1, 100), rgb(170, 230, 220))
	-- boarding ladder (port) and markers
	local lz = 4
	k:ladder(Vector3.new(-Hulls.half(spec, Hulls.u(spec, lz)) - 0.5, -2.5, lz), Hulls.deckY(spec, lz) + spec.bw + 2.6, Vector3.new(1, 0, 0), { role = "Rope" })
	k:marker("Enemy", Hulls.deckPoint(spec, 0, -10) + Vector3.new(0, 0.5, 0), { Group = "Ghosts", Max = 4, Kind = "Ghost" })
	k:marker("Enemy", Hulls.deckPoint(spec, 0, 14) + Vector3.new(0, 0.5, 0), { Group = "Ghosts", Max = 3, Kind = "Ghost" })
	k:marker("Loot", Hulls.deckPoint(spec, -3, -20) + Vector3.new(0, 0.5, 0), { Tier = 2 })
	k:marker("Loot", Hulls.deckPoint(spec, 3, 8) + Vector3.new(0, 0.5, 0), { Tier = 2 })
	k:marker("Encounter", CFrame.new(0, 0, 0), { Kind = "GhostShip", Radius = 80 })
	k:marker("Sound", CFrame.new(0, 10, 0), { Kind = "GhostShipCreak" })
	kit.shared.root:SetAttribute("Supernatural", true)
end

return Vessels
