--!nonstrict
-- Static environmental props (decoration and cover that never moves). Movable things players can carry, burn or sell
-- (crates, barrels, chests, valuables, fuel) are ITEMS (shared/Items/ItemDefinitions, spawned by ItemService) and are
-- placed by the future loot system at Loot / Fuel / Valuable markers; a prefab never bakes them in.
--
-- Each prop takes (kit, cf, opt) in the kit's frame, with cf at the prop's ground contact point. Nature props use the
-- Blender prop kit meshes (MeshLibrary) when uploaded and fall back to part-built versions, so every prefab builds
-- either way.
local Props = {}

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))
local rgb = Color3.fromRGB

local function rot(kit)
	return CFrame.Angles(0, kit:rand(0, math.pi * 2), 0)
end

-- Nature ---------------------------------------------------------------------------------------------------------------

-- Rocks: a mesh rock (Hull collision) or a cluster of tilted blocks. size ~ diameter in studs.
function Props.rock(kit, cf: CFrame, size: number, opt: any?)
	opt = opt or {}
	local mats = opt.material or Enum.Material.Rock
	local color = opt.color or rgb(108, 104, 98)
	local asset = opt.asset or kit:pick({ "rock_a", "rock_b", "rock_c" })
	if kit:hasMesh(asset) then
		return kit:mesh(asset, cf * rot(kit) * CFrame.Angles(kit:rand(-0.2, 0.2), 0, kit:rand(-0.2, 0.2)), { scale = size / 10, color = color, material = mats, collide = opt.collide ~= false and "Hull" or nil })
	end
	for i = 1, 3 do
		local s = size * kit:rand(0.45, 0.75)
		kit:box(Vector3.new(s, s * kit:rand(0.5, 0.9), s * kit:rand(0.7, 1.1)), cf * CFrame.new(kit:rand(-size / 4, size / 4), s * 0.25, kit:rand(-size / 4, size / 4)) * rot(kit) * CFrame.Angles(kit:rand(-0.4, 0.4), 0, kit:rand(-0.4, 0.4)), { Color = color, Material = mats }, { name = "Rock", collide = opt.collide ~= false })
		if i == 1 and size < 4 then
			break
		end
	end
end

function Props.palm(kit, cf: CFrame, height: number?, opt: any?)
	opt = opt or {}
	height = height or kit:rand(14, 22)
	if kit:hasMesh("palm") then
		return kit:mesh("palm", cf * rot(kit), { scale = height / 18, pieceColors = opt.pieceColors, collide = "Box" })
	end
	local lean = CFrame.Angles(math.rad(kit:rand(-12, 12)), 0, math.rad(kit:rand(-12, 12)))
	local segs = 5
	local p = cf
	for i = 1, segs do
		local seg = height / segs
		p = p * CFrame.Angles(math.rad(kit:rand(-3, 3)), 0, math.rad(kit:rand(-3, 3)))
		kit:cyl(seg + 0.3, 1.2 - i * 0.08, (if i == 1 then p * lean else p) * CFrame.new(0, seg / 2, 0) * UPRIGHT, { Color = rgb(112, 90, 64), Material = Enum.Material.Wood }, { detail = i > 1, name = "Trunk" })
		p = (if i == 1 then p * lean else p) * CFrame.new(0, seg, 0)
	end
	for i = 1, 7 do
		local a = (i / 7) * math.pi * 2
		kit:box(Vector3.new(1.6, 0.2, 8), p * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-28), 0, 0) * CFrame.new(0, 0, -3.8), { Color = rgb(74, 110, 58), Material = Enum.Material.LeafyGrass }, { detail = true, name = "Frond" })
	end
end

function Props.tree(kit, cf: CFrame, height: number?, opt: any?)
	opt = opt or {}
	height = height or kit:rand(16, 24)
	if kit:hasMesh("tree_broad") then
		return kit:mesh("tree_broad", cf * rot(kit), { scale = height / 20, pieceColors = opt.pieceColors, collide = "Box" })
	end
	kit:cyl(height * 0.6, 1.6, cf * CFrame.new(0, height * 0.3, 0) * UPRIGHT, { Color = rgb(78, 60, 46), Material = Enum.Material.Wood }, { name = "Trunk" })
	for _ = 1, 3 do
		local s = kit:rand(7, 11) * height / 20
		kit:ball(s, (cf * CFrame.new(kit:rand(-2.5, 2.5), height * 0.65 + kit:rand(-1, 2), kit:rand(-2.5, 2.5))).Position, opt.leaf or { Color = rgb(64, 84, 52), Material = Enum.Material.LeafyGrass }, { detail = true, shadow = true, name = "Canopy" })
	end
end

function Props.pine(kit, cf: CFrame, height: number?, opt: any?)
	opt = opt or {}
	height = height or kit:rand(16, 26)
	if kit:hasMesh("tree_pine") then
		return kit:mesh("tree_pine", cf * rot(kit), { scale = height / 22, pieceColors = opt.pieceColors, collide = "Box" })
	end
	kit:cyl(height, 1.3, cf * CFrame.new(0, height / 2, 0) * UPRIGHT, { Color = rgb(74, 56, 44), Material = Enum.Material.Wood }, { name = "Trunk" })
	for i = 0, 3 do
		local s = (height * 0.45) * (1 - i * 0.2)
		kit:cornerWedge(Vector3.new(s / 2, height * 0.25, s / 2), cf * CFrame.new(0, height * (0.35 + i * 0.16), 0), opt.leaf or { Color = rgb(50, 70, 52), Material = Enum.Material.LeafyGrass }, { detail = true, shadow = true })
		kit:box(Vector3.new(s, 0.8, s), cf * CFrame.new(0, height * (0.3 + i * 0.16), 0) * CFrame.Angles(0, math.rad(45), 0), opt.leaf or { Color = rgb(50, 70, 52), Material = Enum.Material.LeafyGrass }, { detail = true })
	end
end

function Props.deadTree(kit, cf: CFrame, height: number?, opt: any?)
	opt = opt or {}
	height = height or kit:rand(12, 20)
	local color = opt.color or rgb(62, 54, 48)
	if kit:hasMesh("tree_dead") then
		return kit:mesh("tree_dead", cf * rot(kit), { scale = height / 16, color = color, material = Enum.Material.Wood, collide = "Box" })
	end
	local trunk = cf * CFrame.Angles(math.rad(kit:rand(-8, 8)), 0, math.rad(kit:rand(-8, 8)))
	kit:cyl(height, 1.3, trunk * CFrame.new(0, height / 2, 0) * UPRIGHT, { Color = color, Material = Enum.Material.Wood }, { name = "Trunk" })
	for _ = 1, 4 do
		local y = kit:rand(height * 0.45, height * 0.92)
		local len = kit:rand(3, 7)
		local b = trunk * CFrame.new(0, y, 0) * CFrame.Angles(0, kit:rand(0, 6.28), 0) * CFrame.Angles(math.rad(kit:rand(30, 60)), 0, 0)
		kit:cyl(len, 0.45, b * CFrame.new(0, 0, -len / 2) * CFrame.Angles(0, math.rad(90), 0), { Color = color, Material = Enum.Material.Wood }, { detail = true })
	end
end

function Props.bush(kit, cf: CFrame, size: number?, opt: any?)
	opt = opt or {}
	size = size or kit:rand(3, 5)
	local leaf = opt.leaf or { Color = rgb(70, 88, 54), Material = Enum.Material.LeafyGrass }
	if kit:hasMesh("bush") and not opt.parts then
		return kit:mesh("bush", cf * rot(kit), { scale = size / 4, color = leaf.Color, material = leaf.Material })
	end
	for _ = 1, 3 do
		kit:ball(size * kit:rand(0.6, 1), (cf * CFrame.new(kit:rand(-size / 3, size / 3), size * 0.3, kit:rand(-size / 3, size / 3))).Position, leaf, { detail = true })
	end
end

-- Coral: branching (mesh) or a cluster of balls / spikes. glow = Neon for the Enchanted sea.
function Props.coral(kit, cf: CFrame, size: number?, opt: any?)
	opt = opt or {}
	size = size or kit:rand(3, 6)
	local color = opt.color or kit:pick({ rgb(196, 92, 84), rgb(214, 150, 104), rgb(150, 92, 150), rgb(206, 186, 120) })
	local material = if opt.glow then Enum.Material.Neon else Enum.Material.Slate
	local asset = kit:pick({ "coral_branch", "coral_fan", "coral_brain" })
	if kit:hasMesh(asset) then
		return kit:mesh(asset, cf * rot(kit), { scale = size / 5, color = color, material = material, collide = "Box" })
	end
	for _ = 1, 5 do
		local h = size * kit:rand(0.4, 1)
		kit:box(Vector3.new(0.6, h, 0.6), cf * CFrame.new(kit:rand(-size / 3, size / 3), h / 2, kit:rand(-size / 3, size / 3)) * CFrame.Angles(kit:rand(-0.5, 0.5), 0, kit:rand(-0.5, 0.5)), { Color = color, Material = material }, { detail = true })
	end
	kit:ball(size * 0.5, (cf * CFrame.new(0, size * 0.15, 0)).Position, { Color = color, Material = material }, { detail = true })
end

function Props.crystal(kit, cf: CFrame, size: number?, opt: any?)
	opt = opt or {}
	size = size or kit:rand(4, 9)
	local color = opt.color or rgb(170, 120, 255)
	local asset = opt.asset or kit:pick({ "crystal_cluster", "crystal_spire" })
	if kit:hasMesh(asset) then
		return kit:mesh(asset, cf * rot(kit), { scale = size / 8, color = color, material = Enum.Material.Glass, collide = "Hull", transparency = 0.1 })
	end
	for i = 1, 5 do
		local h = size * kit:rand(0.4, 1) * (if i == 1 then 1.3 else 1)
		local w = h * 0.25
		local c = cf * CFrame.new(kit:rand(-size / 4, size / 4), 0, kit:rand(-size / 4, size / 4)) * CFrame.Angles(kit:rand(-0.45, 0.45), kit:rand(0, 6), kit:rand(-0.45, 0.45))
		kit:box(Vector3.new(w, h * 0.75, w), c * CFrame.new(0, h * 0.375, 0), { Color = color, Material = Enum.Material.Glass, Transparency = 0.1 }, { name = "Crystal" })
		kit:wedge(Vector3.new(w, h * 0.25, w), c * CFrame.new(0, h * 0.875, 0), { Color = color, Material = Enum.Material.Glass, Transparency = 0.1 }, { detail = true })
	end
end

-- Harbour and maritime ----------------------------------------------------------------------------------------------------

function Props.bollard(kit, cf: CFrame)
	kit:cyl(1.3, 1.2, cf * CFrame.new(0, 0.65, 0) * UPRIGHT, "Iron", { name = "Bollard" })
	kit:cyl(0.3, 1.6, cf * CFrame.new(0, 1.35, 0) * UPRIGHT, "Iron", { detail = true })
end

function Props.lampPost(kit, cf: CFrame, height: number?, opt: any?)
	height = height or 8
	kit:box(Vector3.new(0.5, height, 0.5), cf * CFrame.new(0, height / 2, 0), "Iron", { name = "LampPost" })
	kit:box(Vector3.new(0.3, 0.3, 1.6), cf * CFrame.new(0, height - 0.2, -0.6), "Iron", { detail = true })
	return kit:lantern(cf * CFrame.new(0, height - 1.2, -1.3), opt)
end

function Props.barrelStack(kit, cf: CFrame, n: number?, opt: any?)
	opt = opt or {}
	n = n or 3
	local role = opt.role or { Color = rgb(112, 80, 52), Material = Enum.Material.Wood }
	for i = 1, n do
		local p = cf * CFrame.new((i - (n + 1) / 2) * 2.7, 1.7, kit:rand(-0.3, 0.3))
		kit:cyl(3.4, 2.6, p * UPRIGHT, role, { name = "Barrel" })
		for _, y in { -1.1, 1.1 } do
			kit:cyl(0.2, 2.7, p * CFrame.new(0, y, 0) * UPRIGHT, "Iron", { detail = true })
		end
	end
	if n >= 3 and opt.pyramid ~= false then
		kit:cyl(2.6, 3.4, cf * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, math.rad(90), 0), role, { name = "Barrel" })
	end
end

function Props.crateStack(kit, cf: CFrame, n: number?, opt: any?)
	n = n or 3
	for i = 1, n do
		local s = kit:rand(2.6, 3.6)
		local y = if i <= 2 then s / 2 else 3.2 + s / 2
		local x = if i == 1 then -1.7 elseif i == 2 then 1.7 else kit:rand(-1, 1)
		local c = cf * CFrame.new(x, y, kit:rand(-0.4, 0.4)) * CFrame.Angles(0, kit:rand(-0.3, 0.3), 0)
		kit:box(Vector3.new(s, s, s), c, (opt and opt.role) or "Plank", { name = "Crate" })
		kit:box(Vector3.new(s + 0.08, 0.3, 0.3), c * CFrame.new(0, s / 2 - 0.15, -s / 2), "Trim", { detail = true })
		kit:box(Vector3.new(s + 0.08, 0.3, 0.3), c * CFrame.new(0, -s / 2 + 0.15, -s / 2), "Trim", { detail = true })
	end
end

function Props.sacks(kit, cf: CFrame, n: number?)
	n = n or 4
	for i = 1, n do
		local c = cf * CFrame.new((i - n / 2) * 1.6, 0.7 + (if i > 3 then 1.1 else 0), kit:rand(-0.5, 0.5)) * CFrame.Angles(0, kit:rand(0, 3), math.rad(90))
		kit:box(Vector3.new(1.4, 2.4, 1.6), c, "Canvas", { detail = true, name = "Sack" })
	end
end

function Props.net(kit, cf: CFrame, w: number?, h: number?)
	w, h = w or 6, h or 4
	kit:box(Vector3.new(w, h, 0.1), cf * CFrame.new(0, h / 2, 0), { Color = rgb(96, 92, 72), Material = Enum.Material.Fabric, Transparency = 0.4 }, { detail = true, name = "Net" })
	kit:box(Vector3.new(w, 0.2, 0.2), cf * CFrame.new(0, h, 0), "Rope", { detail = true })
end

function Props.netPile(kit, cf: CFrame)
	for i = 1, 3 do
		kit:box(Vector3.new(kit:rand(2, 3.5), 0.5, kit:rand(2, 3.5)), cf * CFrame.new(kit:rand(-0.6, 0.6), 0.25 + i * 0.3, kit:rand(-0.6, 0.6)) * CFrame.Angles(0, kit:rand(0, 3), 0), { Color = rgb(92, 90, 70), Material = Enum.Material.Fabric }, { detail = true, name = "Net" })
	end
	for _ = 1, 3 do
		kit:ball(0.6, (cf * CFrame.new(kit:rand(-1.5, 1.5), 1.2, kit:rand(-1.5, 1.5))).Position, { Color = rgb(200, 160, 70), Material = Enum.Material.SmoothPlastic }, { detail = true, name = "Float" })
	end
end

function Props.buoy(kit, cf: CFrame, color: Color3?)
	color = color or rgb(168, 52, 40)
	kit:cyl(3.4, 3, cf * CFrame.new(0, 0.4, 0) * UPRIGHT, { Color = color, Material = Enum.Material.SmoothPlastic }, { name = "Buoy" })
	kit:box(Vector3.new(0.5, 5, 0.5), cf * CFrame.new(0, 4.4, 0), "Iron", { detail = true })
	kit:box(Vector3.new(1.6, 1.6, 0.3), cf * CFrame.new(0, 6.8, 0), { Color = color, Material = Enum.Material.SmoothPlastic }, { detail = true })
end

function Props.anchor(kit, cf: CFrame, size: number?)
	size = size or 6
	if kit:hasMesh("anchor") then
		return kit:mesh("anchor", cf, { scale = size / 6, color = rgb(52, 50, 50), material = Enum.Material.CorrodedMetal, collide = "Box" })
	end
	local s = size / 6
	kit:box(Vector3.new(0.7 * s, 5 * s, 0.7 * s), cf * CFrame.new(0, 2.5 * s, 0), "Rust", { name = "Anchor" })
	kit:box(Vector3.new(4 * s, 0.6 * s, 0.6 * s), cf * CFrame.new(0, 4.4 * s, 0), "Rust", { detail = true })
	for _, side in { -1, 1 } do
		kit:box(Vector3.new(2.4 * s, 0.7 * s, 0.7 * s), cf * CFrame.new(side * 1.1 * s, 0.7 * s, 0) * CFrame.Angles(0, 0, side * math.rad(35)), "Rust", { detail = true })
	end
	kit:cyl(0.4 * s, 1.6 * s, cf * CFrame.new(0, 5.4 * s, 0) * CFrame.Angles(0, math.rad(90), 0), "Rust", { detail = true })
end

function Props.oars(kit, cf: CFrame)
	for i = -1, 1, 2 do
		kit:box(Vector3.new(0.3, 0.3, 7), cf * CFrame.new(i * 0.5, 0.2, 0) * CFrame.Angles(0, math.rad(i * 8), 0), "Plank", { detail = true })
		kit:box(Vector3.new(0.9, 0.15, 1.8), cf * CFrame.new(i * 0.5 + i * 0.5, 0.2, 3.2) * CFrame.Angles(0, math.rad(i * 8), 0), "Plank", { detail = true })
	end
end

function Props.brokenMast(kit, cf: CFrame, length: number?)
	length = length or 18
	local c = cf * CFrame.Angles(math.rad(kit:rand(60, 80)), kit:rand(0, 6), 0)
	kit:cyl(length, 1.4, c * CFrame.new(0, length / 2, 0) * UPRIGHT, "DarkWood", { name = "Mast" })
	kit:box(Vector3.new(9, 0.6, 0.6), c * CFrame.new(0, length * 0.7, 0), "DarkWood", { detail = true })
	kit:box(Vector3.new(7, length * 0.4, 0.15), c * CFrame.new(1, length * 0.55, 0.5), "Canvas", { detail = true, transparency = 0.15 })
end

-- Small rowing boat. The Boat Rivals pirate skiff when available, else a part hull.
function Props.lifeboat(kit, cf: CFrame, opt: any?)
	opt = opt or {}
	if kit:hasMesh("pirate_skiff") and not opt.parts then
		return kit:mesh("pirate_skiff", cf, { pieceColors = opt.pieceColors or { PirateRed = rgb(112, 64, 46), PirateBlack = rgb(48, 40, 34), PirateCharcoal = rgb(70, 60, 52), FlagBlack = rgb(40, 36, 32) }, collide = "Box" })
	end
	kit:box(Vector3.new(4, 1.2, 12), cf * CFrame.new(0, 0.6, 0), "Plank", { name = "Lifeboat" })
	for _, side in { -1, 1 } do
		kit:box(Vector3.new(0.4, 1.4, 12), cf * CFrame.new(side * 2, 1.3, 0), "Trim", { detail = true })
	end
	kit:wedge(Vector3.new(4, 1.8, 2.5), cf * CFrame.new(0, 0.9, -7.2), "Plank", { detail = true })
end

function Props.signPost(kit, cf: CFrame, text: string, opt: any?)
	kit:box(Vector3.new(0.5, 7, 0.5), cf * CFrame.new(0, 3.5, 0), "Trim", { name = "SignPost" })
	return kit:sign(text, cf * CFrame.new(0, 5.8, -0.3), Vector2.new(5, 1.6), opt)
end

function Props.fence(kit, a: Vector3, b: Vector3, height: number?)
	height = height or 3
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	for d = 0, len, 3 do
		local p = a + dir * d
		kit:box(Vector3.new(0.4, height, 0.4), CFrame.new(p + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(kit:rand(-6, 6))), "Trim", { detail = true })
	end
	kit:beam(a + Vector3.new(0, height * 0.8, 0), b + Vector3.new(0, height * 0.8, 0), 0.25, 0.35, "Plank", { detail = true })
	kit:beam(a + Vector3.new(0, height * 0.4, 0), b + Vector3.new(0, height * 0.4, 0), 0.25, 0.35, "Plank", { detail = true })
end

function Props.campfire(kit, cf: CFrame, opt: any?)
	opt = opt or {}
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		kit:box(Vector3.new(0.9, 0.7, 0.9), cf * CFrame.new(math.cos(a) * 1.8, 0.35, math.sin(a) * 1.8), "StoneDark", { detail = true })
	end
	for i = 1, 4 do
		kit:cyl(2.6, 0.5, cf * CFrame.new(0, 0.5, 0) * CFrame.Angles(0, i * math.pi / 4, math.rad(18)), "DarkWood", { detail = true })
	end
	if opt.lit ~= false then
		local glow = kit:box(Vector3.new(1, 0.6, 1), cf * CFrame.new(0, 0.5, 0), "Ember", { detail = true, name = "Fire" })
		kit:light(glow, rgb(255, 150, 80), 24, 1.6)
		local e = Instance.new("Fire")
		e.Size = 4
		e.Heat = 6
		e.Color = rgb(255, 140, 60)
		e.SecondaryColor = rgb(255, 60, 20)
		e.Parent = glow
	end
end

-- Destruction and ruins ------------------------------------------------------------------------------------------------

function Props.rubble(kit, cf: CFrame, size: number?, role: any?)
	size = size or 5
	for _ = 1, math.floor(size) do
		local s = kit:rand(0.6, 1.8)
		kit:box(Vector3.new(s, s * 0.7, s * kit:rand(0.8, 1.3)), cf * CFrame.new(kit:rand(-size / 2, size / 2), s * 0.3, kit:rand(-size / 2, size / 2)) * CFrame.Angles(kit:rand(-0.5, 0.5), kit:rand(0, 3), kit:rand(-0.5, 0.5)), role or "Stone", { detail = true, name = "Rubble" })
	end
end

function Props.brokenPlanks(kit, cf: CFrame, n: number?)
	for _ = 1, n or 5 do
		kit:box(Vector3.new(kit:rand(0.8, 1.2), 0.3, kit:rand(3, 7)), cf * CFrame.new(kit:rand(-3, 3), 0.2 + kit:rand(0, 0.6), kit:rand(-3, 3)) * CFrame.Angles(kit:rand(-0.3, 0.3), kit:rand(0, 3.1), kit:rand(-0.2, 0.2)), "Plank", { detail = true, name = "BrokenPlank" })
	end
end

-- A free-standing ruined wall section with a jagged top.
function Props.ruinedWall(kit, cf: CFrame, len: number, height: number, role: any?)
	local n = math.max(2, math.floor(len / 3))
	for i = 1, n do
		local h = height * kit:rand(0.35, 1)
		kit:box(Vector3.new(len / n + 0.05, h, 1.4), cf * CFrame.new(-len / 2 + (i - 0.5) * len / n, h / 2, 0), role or "Stone", { name = "Ruin" })
	end
	Props.rubble(kit, cf * CFrame.new(0, 0, -2), len / 3, role)
end

-- Horror and supernatural -------------------------------------------------------------------------------------------

function Props.gravestone(kit, cf: CFrame, opt: any?)
	opt = opt or {}
	local kind = opt.kind or kit:int(1, 3)
	local tilt = CFrame.Angles(math.rad(kit:rand(-12, 12)), kit:rand(-0.3, 0.3), math.rad(kit:rand(-8, 8)))
	local c = cf * tilt
	if kind == 1 then
		kit:box(Vector3.new(2.4, 3.2, 0.6), c * CFrame.new(0, 1.3, 0), "Stone", { name = "Gravestone" })
		kit:cyl(0.6, 2.4, c * CFrame.new(0, 2.9, 0) * CFrame.Angles(0, math.rad(90), 0), "Stone", { detail = true })
	elseif kind == 2 then
		kit:box(Vector3.new(0.6, 4, 0.6), c * CFrame.new(0, 1.7, 0), "DarkWood", { name = "Cross" })
		kit:box(Vector3.new(2.4, 0.5, 0.5), c * CFrame.new(0, 2.8, 0), "DarkWood", { detail = true })
	else
		kit:box(Vector3.new(2, 2.4, 0.8), c * CFrame.new(0, 1, 0), "StoneDark", { name = "Gravestone" })
	end
	if opt.mound ~= false then
		kit:box(Vector3.new(2.6, 0.6, 5), cf * CFrame.new(0, 0.1, 2.8), { Color = rgb(70, 60, 50), Material = Enum.Material.Ground }, { detail = true, name = "Grave" })
	end
end

function Props.bones(kit, cf: CFrame, opt: any?)
	opt = opt or {}
	if kit:hasMesh("bone_pile") then
		return kit:mesh("bone_pile", cf * rot(kit), { scale = opt.scale or 1, color = opt.color })
	end
	for _ = 1, opt.count or 5 do
		kit:cyl(kit:rand(1.4, 2.6), 0.35, cf * CFrame.new(kit:rand(-1.5, 1.5), 0.2, kit:rand(-1.5, 1.5)) * CFrame.Angles(0, kit:rand(0, 3), 0), "Bone", { detail = true, name = "Bone" })
	end
	if opt.skull ~= false then
		Props.skull(kit, cf * CFrame.new(kit:rand(-1, 1), 0, kit:rand(-1, 1)))
	end
end

function Props.skull(kit, cf: CFrame)
	if kit:hasMesh("skull") then
		return kit:mesh("skull", cf * rot(kit), {})
	end
	kit:ball(1.2, (cf * CFrame.new(0, 0.55, 0)).Position, "Bone", { detail = true, name = "Skull" })
	kit:box(Vector3.new(0.8, 0.5, 0.6), cf * CFrame.new(0, 0.3, -0.35), "Bone", { detail = true })
end

-- A rib / tusk arch (leviathan scale when size is large). Mesh when available.
function Props.rib(kit, cf: CFrame, size: number, opt: any?)
	opt = opt or {}
	if kit:hasMesh("bone_rib") then
		return kit:mesh("bone_rib", cf, { scale = size / 30, color = opt.color, material = Enum.Material.Limestone, collide = "Hull" })
	end
	local n = 7
	local prev = cf * CFrame.new(0, 0, 0)
	for i = 1, n do
		local t = i / n
		local a = t * math.rad(100)
		local p = cf * CFrame.new(math.sin(a) * size * 0.45, math.sin(t * math.pi * 0.9) * size * 0.8, 0)
		kit:beam(prev.Position, p.Position, size * 0.07 * (1.2 - t * 0.6), size * 0.07 * (1.2 - t * 0.6), "Bone", { name = "Rib" })
		prev = p
	end
end

function Props.idol(kit, cf: CFrame, size: number?)
	size = size or 3
	if kit:hasMesh("idol") then
		return kit:mesh("idol", cf, { scale = size / 3 })
	end
	kit:box(Vector3.new(size * 0.6, size, size * 0.5), cf * CFrame.new(0, size / 2, 0), "StoneDark", { name = "Idol" })
	kit:ball(size * 0.55, (cf * CFrame.new(0, size * 1.15, 0)).Position, "StoneDark", { detail = true })
	for i = -1, 1 do
		kit:box(Vector3.new(0.2, size * 0.45, 0.2), cf * CFrame.new(i * size * 0.15, size * 0.8, -size * 0.3) * CFrame.Angles(math.rad(-20), 0, 0), "StoneDark", { detail = true })
	end
end

-- Industrial -----------------------------------------------------------------------------------------------------------

function Props.pipe(kit, a: Vector3, b: Vector3, d: number?, role: any?)
	return kit:rod(a, b, d or 1.2, role or "Rust", { detail = true, name = "Pipe" })
end

function Props.boiler(kit, cf: CFrame, opt: any?)
	opt = opt or {}
	kit:cyl(9, 5, cf * CFrame.new(0, 3, 0), opt.role or "Iron", { name = "Boiler" })
	kit:box(Vector3.new(9.4, 1, 4.4), cf * CFrame.new(0, 0.5, 0), "Metal", { name = "BoilerBase" })
	kit:cyl(8, 1.2, cf * CFrame.new(3, 9, 0) * UPRIGHT, "Rust", { detail = true })
	for _, x in { -3, 0, 3 } do
		kit:cyl(0.3, 5.2, cf * CFrame.new(x, 3, 0), "Brass", { detail = true })
	end
end

function Props.fuelTank(kit, cf: CFrame, d: number?, h: number?, opt: any?)
	opt = opt or {}
	d, h = d or 12, h or 10
	kit:cyl(h, d, cf * CFrame.new(0, h / 2, 0) * UPRIGHT, opt.role or "Rust", { name = "FuelTank" })
	kit:cyl(0.8, d - 1, cf * CFrame.new(0, h + 0.4, 0) * UPRIGHT, "Metal", { detail = true })
	kit:ladder(cf.Position + (cf.LookVector * -(d / 2 + 0.7)) * -1 + Vector3.new(0, 0, 0), h, -cf.LookVector, { role = "Iron" })
end

function Props.machinery(kit, cf: CFrame)
	kit:box(Vector3.new(4, 3, 3), cf * CFrame.new(0, 1.5, 0), "Iron", { name = "Machine" })
	kit:cyl(0.6, 3.2, cf * CFrame.new(2.4, 2.2, 0) * CFrame.Angles(0, math.rad(90), 0), "Rust", { detail = true })
	kit:cyl(3.4, 0.5, cf * CFrame.new(0, 3.6, 0), "Brass", { detail = true })
	kit:box(Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(-1, 3.6, 0.6), "Metal", { detail = true })
end

function Props.workbench(kit, cf: CFrame)
	kit:box(Vector3.new(7, 0.5, 2.6), cf * CFrame.new(0, 3, 0), "Plank", { name = "Workbench" })
	for _, x in { -3, 3 } do
		kit:box(Vector3.new(0.5, 3, 2.2), cf * CFrame.new(x, 1.5, 0), "Trim", { detail = true })
	end
	kit:box(Vector3.new(1, 0.3, 0.4), cf * CFrame.new(-1.5, 3.4, 0), "Iron", { detail = true })
	kit:box(Vector3.new(0.3, 0.3, 1.6), cf * CFrame.new(1.2, 3.4, -0.2), "Iron", { detail = true })
end

function Props.coalHeap(kit, cf: CFrame, size: number?)
	size = size or 4
	for _ = 1, 6 do
		kit:ball(size * kit:rand(0.35, 0.6), (cf * CFrame.new(kit:rand(-size / 3, size / 3), size * 0.12, kit:rand(-size / 3, size / 3))).Position, "Coal", { detail = true })
	end
end

-- Treasure dressing (static: the real treasure is spawned at Valuable markers) -------------------------------------

function Props.goldPile(kit, cf: CFrame, size: number?)
	size = size or 3
	if kit:hasMesh("pir_crates") and size > 4 then
		return kit:mesh("pir_crates", cf * rot(kit), { scale = size / 8 })
	end
	for _ = 1, math.floor(size * 2) do
		kit:cyl(0.12, 0.6, cf * CFrame.new(kit:rand(-size / 2, size / 2), kit:rand(0.05, size * 0.25), kit:rand(-size / 2, size / 2)) * CFrame.Angles(kit:rand(-0.5, 0.5), kit:rand(0, 3), kit:rand(-0.5, 0.5)) * UPRIGHT, "Gold", { detail = true })
	end
	kit:ball(size * 0.7, (cf * CFrame.new(0, -size * 0.1, 0)).Position, "Gold", { detail = true })
end

return Props
