--!nonstrict
-- Modular architecture: the reusable building blocks every location is assembled from. Each module builds in the
-- kit's local frame: origin = ground level at the footprint centre, front (door) toward -Z. Modules return an info
-- table (floor height, door positions, interior rectangle) so locations can place markers and paths.
--
-- Scale (Roblox R15 character ~5 studs tall, Dead Rails proportions): storey 11-13 studs, doors 5 x 8, windows 3 x 3
-- with a 3.5 sill, walls 0.8 thick. Interiors are EMPTY on purpose (Dead Rails buildings are mostly empty rooms that
-- hold loot, fuel and enemies): each module only adds loot / fuel / enemy markers on its floor, and the few fixtures a
-- function needs (a counter, a workbench) are separate calls.
--
-- Style flags (Styles.luau) add their extra geometry here: SnowCover (roof snow + icicles), Charred (scorched, roof holes,
-- embers), Damage (missing roof boards, empty windows), Overgrowth (weed / growth patches), Boarded (planks over
-- windows), LitWindows (glowing panes).
local Architecture = {}

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

-- Walls --------------------------------------------------------------------------------------------------------------

-- A straight wall from a to b (ground points, local frame) with openings { at = distance from a, w, h, sill, kind }.
-- kind = "door" | "window" | "arch" | "gap". Returns nothing; trims and glass are added per opening.
function Architecture.wall(kit, a: Vector3, b: Vector3, height: number, thick: number, openings: { any }?, role: any?, opt: any?)
	opt = opt or {}
	role = role or "Wall"
	local len = (b - a).Magnitude
	local frame = CFrame.lookAt(a, b)
	local list = table.clone(openings or {})
	table.sort(list, function(x, y)
		return x.at < y.at
	end)
	local function seg(s0: number, s1: number, y0: number, y1: number)
		if s1 - s0 < 0.05 or y1 - y0 < 0.05 then
			return
		end
		kit:box(Vector3.new(thick, y1 - y0, s1 - s0), frame * CFrame.new(0, (y0 + y1) / 2, -(s0 + s1) / 2), role, { name = "Wall" })
	end
	local cursor = 0
	for _, o in list do
		local s0, s1 = o.at - o.w / 2, o.at + o.w / 2
		seg(cursor, s0, 0, height)
		local sill = o.sill or 0
		local top = sill + o.h
		seg(s0, s1, top, height)
		seg(s0, s1, 0, sill)
		cursor = s1
		if opt.trim ~= false and o.kind ~= "gap" then
			local trim = opt.trimRole or "Trim"
			local t = thick + 0.3
			kit:box(Vector3.new(t, o.h + 0.5, 0.4), frame * CFrame.new(0, sill + o.h / 2, -s0 + 0.2), trim, { detail = true })
			kit:box(Vector3.new(t, o.h + 0.5, 0.4), frame * CFrame.new(0, sill + o.h / 2, -s1 - 0.2), trim, { detail = true })
			kit:box(Vector3.new(t, 0.45, o.w + 0.8), frame * CFrame.new(0, top + 0.22, -o.at), trim, { detail = true })
			if o.kind == "window" then
				kit:box(Vector3.new(t + 0.3, 0.3, o.w + 0.6), frame * CFrame.new(0, sill - 0.15, -o.at), trim, { detail = true })
			end
		end
		if o.kind == "window" then
			local damaged = kit:chance(kit:flag("Damage") or 0)
			if kit:flag("Boarded") then
				for _, ang in { 35, -35 } do
					kit:box(Vector3.new(0.2, 0.55, o.w * 1.25), frame * CFrame.new(-thick / 2 - 0.15, sill + o.h / 2, -o.at) * CFrame.Angles(math.rad(ang), 0, 0), "Plank", { detail = true })
				end
			elseif kit:flag("LitWindows") and kit:chance(0.6) then
				kit:box(Vector3.new(0.15, o.h, o.w), frame * CFrame.new(0, sill + o.h / 2, -o.at), "WindowLit", { detail = true, name = "WindowLit" })
			elseif not damaged then
				kit:box(Vector3.new(0.15, o.h, o.w), frame * CFrame.new(0, sill + o.h / 2, -o.at), "Glass", { name = "Glass" })
			end
		end
	end
	seg(cursor, len, 0, height)
end

-- Rectangular room walls (w along X, d along Z) on a floor at y = 0 of the kit frame. doors/windows per side:
-- sides = { front = {...}, back = {...}, left = {...}, right = {...} } with openings measured from each side's centre.
local function room(kit, w: number, d: number, h: number, thick: number, sides: any, role: any)
	local hw, hd = w / 2, d / 2
	local function conv(list, len)
		local out = {}
		for _, o in list or {} do
			local c = table.clone(o)
			c.at = len / 2 + (o.x or 0)
			table.insert(out, c)
		end
		return out
	end
	-- front (-Z) runs left -> right, back (+Z) right -> left; corners overlap by the wall thickness
	Architecture.wall(kit, Vector3.new(-hw, 0, -hd + thick / 2), Vector3.new(hw, 0, -hd + thick / 2), h, thick, conv(sides.front, w), role)
	Architecture.wall(kit, Vector3.new(hw, 0, hd - thick / 2), Vector3.new(-hw, 0, hd - thick / 2), h, thick, conv(sides.back, w), role)
	Architecture.wall(kit, Vector3.new(-hw + thick / 2, 0, hd - thick), Vector3.new(-hw + thick / 2, 0, -hd + thick), h, thick, conv(sides.left, d - 2 * thick), role)
	Architecture.wall(kit, Vector3.new(hw - thick / 2, 0, -hd + thick), Vector3.new(hw - thick / 2, 0, hd - thick), h, thick, conv(sides.right, d - 2 * thick), role)
	-- corner posts
	for _, x in { -hw, hw } do
		for _, z in { -hd, hd } do
			kit:box(Vector3.new(thick + 0.5, h + 0.3, thick + 0.5), CFrame.new(x, h / 2, z), "Trim", { detail = true })
		end
	end
end
Architecture.room = room

-- Roofs ----------------------------------------------------------------------------------------------------------------

-- Right-triangle infill: vertical edge `height` tall at `high`, sloping to zero at `low` (both on the same y = y0 line).
local function tri(kit, high: Vector3, low: Vector3, height: number, thick: number, role: any, opt: any?)
	local run = (low - high).Magnitude
	local mid = (high + low) / 2 + Vector3.new(0, height / 2, 0)
	-- a WedgePart is full height at +Z and zero at -Z: point -Z (the look vector) at the low end
	local cf = CFrame.lookAt(mid, mid + (low - high).Unit)
	return kit:wedge(Vector3.new(thick, height, run), cf, role, opt)
end
Architecture.tri = tri

local function damaged(kit): boolean
	local d = kit:flag("Damage") or 0
	if kit:flag("Charred") then
		d = math.max(d, 0.35)
	end
	return kit:chance(d)
end

-- Gable roof over a w x d box whose walls are `h` tall. ridge = "Z" (gables front/back) or "X".
function Architecture.gableRoof(kit, w: number, d: number, h: number, opt: any?)
	opt = opt or {}
	local pitch = math.rad(opt.pitch or 32)
	local ov = opt.overhang or 1.2
	local thick = 0.6
	local k = if opt.ridge == "X" then kit:at(CFrame.Angles(0, math.rad(90), 0)) else kit
	local span, len = if opt.ridge == "X" then d else w, if opt.ridge == "X" then w else d
	local half = span / 2
	local rise = half * math.tan(pitch)
	local slab = (half + ov) / math.cos(pitch)
	local strips = opt.strips or math.max(1, math.floor((len + 2 * ov) / 6))
	local stripLen = (len + 2 * ov) / strips
	for _, side in { -1, 1 } do
		local cx = side * (half + ov) / 2
		local cy = h + rise - (half + ov) / 2 * math.tan(pitch)
		for i = 1, strips do
			local z = -(len / 2 + ov) + (i - 0.5) * stripLen
			if damaged(k) then
				-- a hole: two loose boards instead of the strip
				for j = -1, 1, 2 do
					if k:chance(0.6) then
						k:box(Vector3.new(slab * 0.9, 0.35, 0.9), CFrame.new(cx, cy + 0.1, z + j * stripLen * 0.3) * CFrame.Angles(0, 0, -side * pitch), "Plank", { detail = true })
					end
				end
				continue
			end
			local cf = CFrame.new(cx, cy, z) * CFrame.Angles(0, 0, -side * pitch) * CFrame.new(0, thick / 2, 0)
			k:box(Vector3.new(slab, thick, stripLen + 0.02), cf, opt.role or "Roof", { name = "Roof" })
			if k:flag("SnowCover") then
				k:box(Vector3.new(slab * 0.92, 0.5, stripLen - 0.1), cf * CFrame.new(0, 0.5, 0), "Snow", { detail = true })
			end
		end
		-- fascia board along the eave
		k:box(Vector3.new(0.4, 0.8, len + 2 * ov), CFrame.new(side * (half + ov), h - ov * math.tan(pitch) + 0.2, 0), opt.trimRole or "RoofTrim", { detail = true })
		if k:flag("SnowCover") then
			for z = -len / 2, len / 2, 2.6 do
				if k:chance(0.55) then
					local l = k:rand(0.8, 2.2)
					k:wedge(Vector3.new(0.25, l, 0.4), CFrame.new(side * (half + ov), h - ov * math.tan(pitch) - l / 2, z) * CFrame.Angles(math.rad(180), 0, 0), "Ice", { detail = true })
				end
			end
		end
	end
	-- ridge cap
	k:box(Vector3.new(0.9, 0.7, len + 2 * ov), CFrame.new(0, h + rise + 0.45, 0), opt.trimRole or "RoofTrim", { detail = true })
	-- gable infill triangles (front and back)
	if opt.gables ~= false then
		for _, z in { -len / 2 + 0.4, len / 2 - 0.4 } do
			for _, side in { -1, 1 } do
				tri(k, Vector3.new(0, h, z), Vector3.new(side * half, h, z), rise, 0.8, opt.gableRole or "Wall", { name = "Gable" })
			end
		end
	end
	return rise
end

-- Single-pitch roof rising from the front (-Z) to the back.
function Architecture.shedRoof(kit, w: number, d: number, hFront: number, hBack: number, opt: any?)
	opt = opt or {}
	local ov = opt.overhang or 1
	local rise = hBack - hFront
	local run = d + 2 * ov
	local ang = math.atan2(rise, d)
	local slab = run / math.cos(ang)
	local strips = math.max(1, math.floor((w + 2 * ov) / 6))
	local sw = (w + 2 * ov) / strips
	for i = 1, strips do
		local x = -(w / 2 + ov) + (i - 0.5) * sw
		if damaged(kit) then
			continue
		end
		local cf = CFrame.new(x, (hFront + hBack) / 2, 0) * CFrame.Angles(-ang, 0, 0) * CFrame.new(0, 0.3, 0)
		kit:box(Vector3.new(sw + 0.02, 0.6, slab), cf, opt.role or "Roof", { name = "Roof" })
		if kit:flag("SnowCover") then
			kit:box(Vector3.new(sw - 0.1, 0.5, slab * 0.92), cf * CFrame.new(0, 0.5, 0), "Snow", { detail = true })
		end
	end
	-- side infill above the shorter wall height (left and right)
	for _, side in { -1, 1 } do
		tri(kit, Vector3.new(side * (w / 2 - 0.4), hFront, d / 2), Vector3.new(side * (w / 2 - 0.4), hFront, -d / 2), rise, 0.8, opt.gableRole or "Wall", { name = "Gable" })
	end
end

-- Flat roof with a low parapet (stone / industrial buildings).
function Architecture.flatRoof(kit, w: number, d: number, h: number, opt: any?)
	opt = opt or {}
	kit:box(Vector3.new(w + 0.6, 0.8, d + 0.6), CFrame.new(0, h + 0.4, 0), opt.role or "Roof", { name = "Roof" })
	local p = opt.parapet or 1.2
	if p > 0 then
		for _, z in { -1, 1 } do
			kit:box(Vector3.new(w + 0.6, p, 0.6), CFrame.new(0, h + 0.8 + p / 2, z * (d / 2)), opt.trimRole or "Trim", { detail = true })
		end
		for _, x in { -1, 1 } do
			kit:box(Vector3.new(0.6, p, d + 0.6), CFrame.new(x * (w / 2), h + 0.8 + p / 2, 0), opt.trimRole or "Trim", { detail = true })
		end
	end
	if kit:flag("SnowCover") then
		kit:box(Vector3.new(w - 0.4, 0.5, d - 0.4), CFrame.new(0, h + 1.05, 0), "Snow", { detail = true })
	end
end

-- Four-sided pyramid roof over a square of side s (towers). Built from CornerWedgeParts.
function Architecture.pyramidRoof(kit, s: number, h: number, rise: number, opt: any?)
	opt = opt or {}
	local half = s / 2 + (opt.overhang or 0.8)
	for i = 0, 3 do
		local rot = CFrame.Angles(0, math.rad(90 * i), 0)
		-- a CornerWedge's peak sits over its +X,-Z corner: put that corner at the roof centre
		kit:cornerWedge(Vector3.new(half, rise, half), rot * CFrame.new(-half / 2, h + rise / 2, half / 2), opt.role or "Roof", { name = "Roof" })
	end
	kit:box(Vector3.new(0.5, 1.2, 0.5), CFrame.new(0, h + rise + 0.3, 0), opt.trimRole or "RoofTrim", { detail = true })
end

-- Floors, foundations, stilts -----------------------------------------------------------------------------------------

function Architecture.floor(kit, w: number, d: number, y: number, role: any?)
	return kit:box(Vector3.new(w, 1, d), CFrame.new(0, y - 0.5, 0), role or "Floor", { name = "Floor" })
end

-- Piles from y = top down to y = bottom on a grid under a w x d footprint.
function Architecture.stilts(kit, w: number, d: number, top: number, bottom: number, spacing: number?, role: any?)
	spacing = spacing or 8
	local nx = math.max(1, math.floor(w / spacing))
	local nz = math.max(1, math.floor(d / spacing))
	for i = 0, nx do
		for j = 0, nz do
			local x = -w / 2 + w * i / nx
			local z = -d / 2 + d * j / nz
			kit:post(Vector3.new(x, bottom, z), top - bottom, 1.3, role or "Pile", { name = "Pile" })
		end
	end
end

function Architecture.plinth(kit, w: number, d: number, top: number, depth: number?)
	depth = depth or 4
	kit:box(Vector3.new(w + 1, top + depth, d + 1), CFrame.new(0, (top - depth) / 2, 0), "Foundation", { name = "Foundation" })
end

-- Railings and stairs --------------------------------------------------------------------------------------------------

function Architecture.railing(kit, a: Vector3, b: Vector3, height: number?, role: any?, opt: any?)
	opt = opt or {}
	height = height or 3.2
	role = role or "Trim"
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local n = math.max(1, math.floor(len / (opt.postEvery or 4)))
	for i = 0, n do
		local p = a + dir * (len * i / n)
		kit:box(Vector3.new(0.35, height, 0.35), CFrame.new(p + Vector3.new(0, height / 2, 0)), role, { detail = true })
	end
	-- the top rail collides (keeps people on walkways); the mid rail is decoration
	kit:beam(a + Vector3.new(0, height, 0), b + Vector3.new(0, height, 0), 0.35, 0.3, role, { name = "Rail" })
	kit:beam(a + Vector3.new(0, height * 0.5, 0), b + Vector3.new(0, height * 0.5, 0), 0.22, 0.22, role, { detail = true })
	if opt.wall then
		-- an invisible full-height barrier (balconies above water)
		kit:beam(a + Vector3.new(0, height / 2, 0), b + Vector3.new(0, height / 2, 0), 0.4, height, role, { invisible = true, name = "RailBarrier" })
	end
end

-- Houses ---------------------------------------------------------------------------------------------------------------

-- A gabled timber building. o: w, d, h (wall height), floorY (floor top above ground), stilts (bool), plinth (bool),
-- roof ("Gable" | "Shed" | "Flat"), ridge ("Z" | "X"), pitch, doors { {side, x, w, h} }, windows { {side, x} },
-- role (wall role / paint), porch (depth), chimney (bool), loot (count), enemies (count), fuel (count), name.
function Architecture.house(kit, o: any)
	local w, d, h = o.w or 14, o.d or 12, o.h or 10
	local floorY = o.floorY or 1
	local thick = 0.8
	local role = o.role or "Wall"
	local k = kit
	if o.stilts then
		Architecture.stilts(k, w - 1, d - 1, floorY, o.stiltBottom or -12, o.stiltSpacing)
	elseif o.plinth ~= false then
		Architecture.plinth(k, w, d, floorY)
	end
	Architecture.floor(k, w, d, floorY)
	local r = k:at(CFrame.new(0, floorY, 0))
	local sides = { front = {}, back = {}, left = {}, right = {} }
	for _, dr in o.doors or { { side = "front", x = 0 } } do
		table.insert(sides[dr.side], { x = dr.x or 0, w = dr.w or 5, h = dr.h or 8, sill = 0, kind = dr.kind or "door" })
	end
	for _, wn in o.windows or {} do
		table.insert(sides[wn.side], { x = wn.x or 0, w = wn.w or 3, h = wn.h or 3, sill = wn.sill or 3.6, kind = "window" })
	end
	room(r, w, d, h, thick, sides, role)
	-- an open door leaf swung against the inside wall at each front door
	for _, dr in o.doors or { { side = "front", x = 0 } } do
		if dr.side == "front" and dr.leaf ~= false and (dr.kind or "door") == "door" then
			local dw = dr.w or 5
			r:box(Vector3.new(0.3, (dr.h or 8) - 0.2, dw - 0.3), CFrame.new((dr.x or 0) - dw / 2 + 0.3, ((dr.h or 8) - 0.2) / 2, -d / 2 + thick + dw / 2) , "Door", { detail = true, name = "DoorLeaf" })
		end
	end
	local roof = o.roof or "Gable"
	if roof == "Gable" then
		Architecture.gableRoof(r, w, d, h, { ridge = o.ridge, pitch = o.pitch, gableRole = role, overhang = o.overhang })
	elseif roof == "Shed" then
		Architecture.shedRoof(r, w, d, h, h + (o.shedRise or 3), { gableRole = role })
	elseif roof == "Flat" then
		Architecture.flatRoof(r, w, d, h, {})
	end
	-- a ceiling so the inside reads as a room under the roof (and the camera never sees sky through roof holes...)
	if o.ceiling then
		r:box(Vector3.new(w - 1.6, 0.4, d - 1.6), CFrame.new(0, h - 0.2, 0), "Floor", { detail = true })
	end
	if o.porch then
		local pd = o.porch
		k:box(Vector3.new(w + 2, 0.8, pd), CFrame.new(0, floorY - 0.4, -d / 2 - pd / 2), "Floor", { name = "Porch" })
		if o.stilts then
			Architecture.stilts(k:at(CFrame.new(0, 0, -d / 2 - pd / 2)), w + 1, pd - 1, floorY, o.stiltBottom or -12, 7)
		end
		for _, x in { -w / 2, w / 2 } do
			k:box(Vector3.new(0.6, h - 1, 0.6), CFrame.new(x, floorY + (h - 1) / 2, -d / 2 - pd + 0.4), "Trim", { detail = true })
		end
		k:box(Vector3.new(w + 2.4, 0.5, pd + 0.6), CFrame.new(0, floorY + h - 0.6, -d / 2 - pd / 2) * CFrame.Angles(math.rad(-8), 0, 0), "Roof", { name = "PorchRoof" })
		if (floorY > 1.2) and not o.noPorchSteps then
			k:stairs(Vector3.new(0, 0, -d / 2 - pd - floorY * 1.4 - 0.1), Vector3.new(0, 0, 1), floorY, 5, "Floor", { tread = 1.4 })
		end
	elseif floorY > 1.2 and not o.noSteps then
		-- steps up to the front door
		local fx = (o.doors and o.doors[1] and o.doors[1].side == "front" and o.doors[1].x) or 0
		k:stairs(Vector3.new(fx, 0, -d / 2 - floorY * 1.4 - 0.05), Vector3.new(0, 0, 1), floorY, 5.5, "Floor", { tread = 1.4 })
	end
	if o.chimney then
		local cx = w / 2 - 2.2
		k:box(Vector3.new(2.6, h + 6, 2.6), CFrame.new(cx, floorY + (h + 6) / 2, d / 4), "Brick", { name = "Chimney" })
		if k:flag("SnowCover") then
			k:box(Vector3.new(2.8, 0.5, 2.8), CFrame.new(cx, floorY + h + 6.2, d / 4), "Snow", { detail = true })
		end
	end
	-- style extras
	if k:flag("Overgrowth") then
		local g = k:flag("Overgrowth")
		for _ = 1, math.floor((w + d) / 5) do
			local side = k:pick({ -1, 1 })
			local along = k:rand(-0.5, 0.5)
			local p = if k:chance(0.5) then Vector3.new(side * w / 2, floorY + k:rand(0, 2), along * d) else Vector3.new(along * w, floorY + k:rand(0, 2), side * d / 2)
			k:ball(k:rand(1.4, 3.2), p, g, { detail = true })
		end
	end
	if k:flag("Charred") then
		for _ = 1, 3 do
			local p = Vector3.new(k:rand(-w / 3, w / 3), floorY + 0.15, k:rand(-d / 3, d / 3))
			k:box(Vector3.new(k:rand(1, 2.5), 0.2, k:rand(1, 2.5)), CFrame.new(p) * CFrame.Angles(0, k:rand(0, 3), 0), "Ember", { detail = true, name = "Ember" })
		end
	end
	-- markers: loot on the floor, fuel against walls, enemies inside the door
	local inner = CFrame.new(0, floorY, 0)
	k:markerGrid("Loot", inner, w / 2 - 2, d / 2 - 2, o.loot or math.max(1, math.floor(w * d / 90)), { Tier = o.lootTier or 1 })
	for i = 1, (o.fuel or 1) do
		local side = if i % 2 == 0 then -1 else 1
		k:marker("Fuel", inner * CFrame.new(side * (w / 2 - 2), 0.5, d / 2 - 2.2 - (i // 2) * 3))
	end
	for i = 1, (o.enemies or 1) do
		k:marker("Enemy", inner * CFrame.new(k:rand(-w / 4, w / 4), 0.5, k:rand(-d / 4, d / 4)), { Group = o.name or "House" })
	end
	return {
		floorY = floorY,
		front = Vector3.new(0, floorY, -d / 2),
		interior = { w = w - 2 * thick, d = d - 2 * thick },
	}
end

-- Named variants of the house module (sizes and roofs chosen for the approved locations).
function Architecture.shack(kit, o: any?)
	o = o or {}
	return Architecture.house(kit, {
		w = o.w or 11, d = o.d or 10, h = o.h or 9, floorY = o.floorY or 1, stilts = o.stilts, stiltBottom = o.stiltBottom,
		roof = o.roof or "Shed", shedRise = 2.5, role = o.role,
		doors = { { side = "front", x = o.doorX or -1.5, w = 4.5, h = 7.6 } },
		windows = { { side = "left", x = 0 }, { side = "right", x = 1 } },
		loot = o.loot or 2, fuel = 1, enemies = o.enemies or 2, name = o.name or "Shack",
	})
end

function Architecture.fishingHouse(kit, o: any?)
	o = o or {}
	local info = Architecture.house(kit, {
		w = o.w or 15, d = o.d or 13, h = o.h or 10, floorY = o.floorY or 1.5, stilts = o.stilts, stiltBottom = o.stiltBottom,
		roof = "Gable", ridge = "Z", pitch = 35, role = o.role, porch = o.porch,
		doors = { { side = "front", x = 0, w = 5, h = 8 } },
		windows = { { side = "front", x = -4.6 }, { side = "front", x = 4.6 }, { side = "left", x = 1 }, { side = "right", x = -1 }, { side = "back", x = 0 } },
		chimney = o.chimney ~= false, loot = o.loot or 3, fuel = 2, enemies = o.enemies or 2, name = o.name or "FishingHouse",
	})
	-- drying net on a frame beside the house
	if o.net ~= false then
		local nx = (o.w or 15) / 2 + 2.5
		local fy = o.floorY or 1.5
		kit:box(Vector3.new(0.4, 6, 0.4), CFrame.new(nx, fy + 3, -2), "Trim", { detail = true })
		kit:box(Vector3.new(0.4, 6, 0.4), CFrame.new(nx, fy + 3, 3), "Trim", { detail = true })
		kit:box(Vector3.new(0.12, 4.5, 5), CFrame.new(nx, fy + 3.4, 0.5), { Color = Color3.fromRGB(92, 88, 70), Material = Enum.Material.Fabric, Transparency = 0.35 }, { detail = true, name = "Net" })
	end
	return info
end

function Architecture.maritimeHouse(kit, o: any?)
	o = o or {}
	return Architecture.house(kit, {
		w = o.w or 20, d = o.d or 15, h = o.h or 12, floorY = o.floorY or 1.5, stilts = o.stilts, roof = "Gable", ridge = "X", pitch = 34,
		role = o.role, ceiling = false,
		doors = { { side = "front", x = -4, w = 5, h = 8 } },
		windows = { { side = "front", x = 4 }, { side = "front", x = 7.6 }, { side = "back", x = -4 }, { side = "back", x = 4 }, { side = "left", x = 0 }, { side = "right", x = 0 } },
		chimney = true, loot = o.loot or 4, fuel = 2, enemies = o.enemies or 3, name = o.name or "MaritimeHouse",
	})
end

function Architecture.warehouse(kit, o: any?)
	o = o or {}
	local w, d = o.w or 28, o.d or 36
	local info = Architecture.house(kit, {
		w = w, d = d, h = o.h or 15, floorY = o.floorY or 1, stilts = o.stilts, roof = "Gable", ridge = "Z", pitch = 24,
		role = o.role or "WallAlt", strips = 6,
		doors = { { side = "front", x = 0, w = 12, h = 11 }, { side = "back", x = 0, w = 6, h = 8, kind = "door" } },
		windows = { { side = "left", x = -10, w = 4, sill = 8 }, { side = "left", x = 0, w = 4, sill = 8 }, { side = "left", x = 10, w = 4, sill = 8 }, { side = "right", x = -10, w = 4, sill = 8 }, { side = "right", x = 0, w = 4, sill = 8 }, { side = "right", x = 10, w = 4, sill = 8 } },
		loot = o.loot or 6, lootTier = 2, fuel = 4, enemies = o.enemies or 4, name = o.name or "Warehouse",
	})
	-- big sliding door leaf pushed aside, and a hoist beam over the door
	local fy = o.floorY or 1
	kit:box(Vector3.new(6.5, 10.5, 0.4), CFrame.new(w / 2 - 4, fy + 5.3, -d / 2 - 0.6), "Door", { detail = true })
	kit:box(Vector3.new(0.8, 0.8, 4), CFrame.new(0, fy + (o.h or 15) + 1, -d / 2 - 1.5), "Trim", { detail = true })
	return info
end

function Architecture.merchant(kit, o: any?)
	o = o or {}
	local w, d = o.w or 24, o.d or 18
	local fy = o.floorY or 1.2
	local info = Architecture.house(kit, {
		w = w, d = d, h = o.h or 12, floorY = fy, stilts = o.stilts, stiltBottom = o.stiltBottom, roof = "Gable", ridge = "X", pitch = 30,
		role = o.role, noSteps = true,
		doors = { { side = "front", x = 0, w = 6, h = 8.5 } },
		windows = { { side = "front", x = -7.2, w = 5, h = 4.5, sill = 2.6 }, { side = "front", x = 7.2, w = 5, h = 4.5, sill = 2.6 }, { side = "left", x = 2 }, { side = "right", x = 2 }, { side = "back", x = -6 }, { side = "back", x = 6 } },
		loot = 0, fuel = 0, enemies = 0, name = o.name or "Merchant",
	})
	-- false front with the shop sign (reads from the canal / street)
	local h = o.h or 12
	kit:box(Vector3.new(w + 0.6, 4.5, 0.8), CFrame.new(0, fy + h + 2.2, -d / 2 + 0.4), o.role or "Wall", { name = "FalseFront" })
	kit:box(Vector3.new(w + 1.2, 0.5, 1.2), CFrame.new(0, fy + h + 4.6, -d / 2 + 0.4), "Trim", { detail = true })
	if o.sign then
		kit:sign(o.sign, CFrame.new(0, fy + h + 2.2, -d / 2 - 0.15) * CFrame.Angles(0, math.rad(180), 0), Vector2.new(math.min(w - 4, 18), 3.2), { textColor = o.signColor, back = false, face = Enum.NormalId.Back })
	end
	-- awning over the shop windows
	kit:box(Vector3.new(w - 2, 0.35, 4), CFrame.new(0, fy + 9.3, -d / 2 - 2) * CFrame.Angles(math.rad(-14), 0, 0), o.awning or "Canvas", { detail = true, name = "Awning" })
	-- counter (the shop's one fixture), merchant behind it, display areas, a sell / buy mat
	kit:box(Vector3.new(w * 0.55, 3.4, 2), CFrame.new(0, fy + 1.7, d / 2 - 5.5), "Trim", { name = "Counter" })
	kit:box(Vector3.new(w * 0.55 + 0.6, 0.3, 2.6), CFrame.new(0, fy + 3.55, d / 2 - 5.5), "Floor", { detail = true })
	kit:marker("Merchant", CFrame.new(0, fy + 0.5, d / 2 - 3) * CFrame.Angles(0, math.rad(180), 0), { Shop = o.shop or "General" })
	kit:marker("Interaction", CFrame.new(0, fy + 3.8, d / 2 - 5.5), { Kind = "Register", Shop = o.shop or "General" })
	kit:marker("Interaction", CFrame.new(-w / 4, fy + 0.2, -d / 2 + 4), { Kind = "SellMat", Shop = o.shop or "General" })
	for i, x in { -w / 2 + 3, w / 2 - 3 } do
		kit:marker("Display", CFrame.new(x, fy + 0.5, 0), { Shop = o.shop or "General", Slot = i, Size = Vector3.new(4, 0, d - 8) })
		-- a low display stand along each side wall
		kit:box(Vector3.new(3, 2.4, d - 10), CFrame.new(x + (if x < 0 then -0.3 else 0.3), fy + 1.2, -0.5), "Trim", { name = "DisplayStand" })
	end
	return info
end

function Architecture.tavern(kit, o: any?)
	o = o or {}
	local info = Architecture.house(kit, {
		w = o.w or 24, d = o.d or 18, h = o.h or 12, floorY = o.floorY or 1.4, stilts = o.stilts, roof = "Gable", ridge = "X", pitch = 36,
		role = o.role or "Paint3", porch = 5,
		doors = { { side = "front", x = 0, w = 6, h = 8.5 } },
		windows = { { side = "front", x = -7 }, { side = "front", x = 7 }, { side = "left", x = 0 }, { side = "right", x = 0 }, { side = "back", x = 0 } },
		chimney = true, loot = 5, lootTier = 2, fuel = 3, enemies = o.enemies or 4, name = "Tavern",
	})
	kit:box(Vector3.new(14, 3.4, 2), CFrame.new(0, (o.floorY or 1.4) + 1.7, (o.d or 18) / 2 - 4), "Trim", { name = "Bar" })
	if o.sign then
		kit:sign(o.sign, CFrame.new(0, (o.floorY or 1.4) + (o.h or 12) - 0.5, -(o.d or 18) / 2 - 5.3) * CFrame.Angles(0, math.rad(180), 0), Vector2.new(9, 2.4), { face = Enum.NormalId.Back })
	end
	return info
end

-- A small chapel: steep roof, a bell tower over the door. Ruined when the style has Damage.
function Architecture.chapel(kit, o: any?)
	o = o or {}
	local w, d, h = o.w or 14, o.d or 24, o.h or 13
	local fy = o.floorY or 1.5
	local info = Architecture.house(kit, {
		w = w, d = d, h = h, floorY = fy, roof = "Gable", ridge = "Z", pitch = 50, role = o.role or "Stone",
		doors = { { side = "front", x = 0, w = 5, h = 9, kind = "door" } },
		windows = { { side = "left", x = -6, h = 6, w = 2.2, sill = 4 }, { side = "left", x = 4, h = 6, w = 2.2, sill = 4 }, { side = "right", x = -6, h = 6, w = 2.2, sill = 4 }, { side = "right", x = 4, h = 6, w = 2.2, sill = 4 } },
		loot = 3, lootTier = 2, fuel = 1, enemies = o.enemies or 3, name = "Chapel",
	})
	-- belfry: a square tower on the front gable with a small pyramid roof and a bell
	local tz = -d / 2 + 2.5
	kit:box(Vector3.new(5, 7, 5), CFrame.new(0, fy + h + 8, tz), o.role or "Stone", { name = "Belfry" })
	kit:box(Vector3.new(2.4, 3, 5.2), CFrame.new(0, fy + h + 9, tz), { Color = Color3.new(0.05, 0.05, 0.05), Material = Enum.Material.SmoothPlastic }, { detail = true })
	kit:ball(1.8, Vector3.new(0, fy + h + 8.6, tz), "Brass", { detail = true, name = "Bell" })
	Architecture.pyramidRoof(kit:at(CFrame.new(0, 0, tz)), 5, fy + h + 11.5, 5, {})
	-- altar: the chapel's one fixture
	kit:box(Vector3.new(5, 3, 2.4), CFrame.new(0, fy + 1.5, d / 2 - 3), "Stone", { name = "Altar" })
	kit:marker("Valuable", CFrame.new(0, fy + 3.4, d / 2 - 3), { Tier = 3 })
	return info
end

-- Military barracks / research hut: long low building, shed or flat roof, many windows.
function Architecture.longHouse(kit, o: any?)
	o = o or {}
	local w, d = o.w or 30, o.d or 14
	local windows = {}
	for x = -w / 2 + 5, w / 2 - 5, 6 do
		if math.abs(x) > 3.5 then
			table.insert(windows, { side = "front", x = x })
		end
		table.insert(windows, { side = "back", x = x })
	end
	return Architecture.house(kit, {
		w = w, d = d, h = o.h or 10, floorY = o.floorY or 1.2, roof = o.roof or "Shed", shedRise = 2.5, role = o.role,
		doors = { { side = "front", x = 0, w = 5, h = 8 }, { side = "left", x = 0, w = 4.5, h = 8, kind = "door" } },
		windows = windows, loot = o.loot or 5, lootTier = o.lootTier or 2, fuel = 2, enemies = o.enemies or 4, name = o.name or "LongHouse",
	})
end

-- Towers ---------------------------------------------------------------------------------------------------------------

-- Timber watchtower: four splayed legs, braces, a railed platform with a pyramid roof, a ladder up the front.
function Architecture.watchtower(kit, o: any?)
	o = o or {}
	local H = o.height or 18
	local base = o.base or 9
	local top = o.top or 7
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			kit:beam(Vector3.new(x * base / 2, -2, z * base / 2), Vector3.new(x * top / 2, H, z * top / 2), 0.9, 0.9, "Pile", { name = "Leg" })
		end
	end
	for _, y in { H * 0.33, H * 0.66 } do
		local s = base + (top - base) * (y / H)
		for i = 0, 3 do
			local rot = CFrame.Angles(0, math.rad(90 * i), 0)
			local k = kit:at(rot)
			k:beam(Vector3.new(-s / 2, y, -s / 2), Vector3.new(s / 2, y, -s / 2), 0.45, 0.45, "Trim", { detail = true })
			k:beam(Vector3.new(-s / 2, y - H * 0.33 + 0.4, -s / 2), Vector3.new(s / 2, y, -s / 2), 0.35, 0.35, "Trim", { detail = true })
		end
	end
	local pw = top + 3
	kit:box(Vector3.new(pw, 0.8, pw), CFrame.new(0, H, 0), "Floor", { name = "Platform" })
	for i = 0, 3 do
		local k = kit:at(CFrame.Angles(0, math.rad(90 * i), 0))
		if i ~= 0 then
			Architecture.railing(k, Vector3.new(-pw / 2, H + 0.4, -pw / 2), Vector3.new(pw / 2, H + 0.4, -pw / 2), 3.4)
		else
			-- front rail leaves a gap for the ladder head
			Architecture.railing(k, Vector3.new(-pw / 2, H + 0.4, -pw / 2), Vector3.new(-1.2, H + 0.4, -pw / 2), 3.4)
			Architecture.railing(k, Vector3.new(1.2, H + 0.4, -pw / 2), Vector3.new(pw / 2, H + 0.4, -pw / 2), 3.4)
		end
		kit:box(Vector3.new(0.5, 6.5, 0.5), CFrame.new(math.cos(math.rad(45 + 90 * i)) * pw * 0.68, H + 3.6, math.sin(math.rad(45 + 90 * i)) * pw * 0.68), "Trim", { detail = true })
	end
	Architecture.pyramidRoof(kit, pw, H + 6.8, 4, {})
	kit:ladder(Vector3.new(0, 0, -pw / 2 - 0.6), H + 0.6, Vector3.new(0, 0, 1))
	kit:marker("Enemy", CFrame.new(0, H + 1, 0), { Group = "Lookout", Ranged = true })
	return { platformY = H }
end

-- Square stone defensive tower: hollow, a floor at the top with crenellations, an inner ladder.
function Architecture.stoneTower(kit, o: any?)
	o = o or {}
	local s, H = o.size or 14, o.height or 26
	local thick = 1.6
	local r = kit
	local doors = { front = {}, back = {}, left = {}, right = {} }
	if o.door ~= false then
		doors[o.doorSide or "front"] = { { x = 0, w = 5, h = 8, sill = 0, kind = "door" } }
	end
	room(r:at(CFrame.new(0, o.baseY or 0, 0)), s, s, H, thick, doors, o.role or "Stone")
	local y0 = o.baseY or 0
	r:box(Vector3.new(s, 1, s), CFrame.new(0, y0 + 0.5, 0), "Floor", { name = "Floor" })
	-- top floor with a hatch for the ladder
	local hatch = 3
	r:box(Vector3.new(s - hatch - 1, 1, s), CFrame.new(-(hatch + 1) / 2, y0 + H - 0.5, 0), "Floor", { name = "TopFloor" })
	r:box(Vector3.new(hatch + 1, 1, s - hatch - 1), CFrame.new(s / 2 - (hatch + 1) / 2, y0 + H - 0.5, -(hatch + 1) / 2), "Floor", { name = "TopFloor" })
	r:ladder(Vector3.new(s / 2 - thick - 0.6, y0 + 1, s / 2 - thick - 1.4), H - 0.4, Vector3.new(1, 0, 0))
	-- crenellations
	local m = o.merlon or 2.2
	for i = 0, 3 do
		local k = r:at(CFrame.Angles(0, math.rad(90 * i), 0))
		k:box(Vector3.new(s + 1, 1.4, thick + 0.6), CFrame.new(0, y0 + H + 0.7, -s / 2), o.role or "Stone", { name = "Parapet" })
		for x = -s / 2 + m / 2, s / 2 - m / 2 + 0.01, m * 2 do
			k:box(Vector3.new(m, 2, thick + 0.6), CFrame.new(x, y0 + H + 2.4, -s / 2), o.role or "Stone", { name = "Merlon" })
		end
	end
	if r:flag("SnowCover") then
		r:box(Vector3.new(s - 2, 0.4, s - 2), CFrame.new(0, y0 + H + 0.2, 0), "Snow", { detail = true })
	end
	r:marker("Enemy", CFrame.new(0, y0 + H + 0.5, 0), { Group = "Tower", Ranged = true })
	r:marker("Loot", CFrame.new(-s / 4, y0 + 1.5, s / 4))
	return { topY = y0 + H }
end

-- Hollow round tower (lighthouse): `levels` rings of wall panels tapering from r0 to r1, floors with ladder hatches.
function Architecture.roundTower(kit, o: any)
	local levels, levelH = o.levels or 4, o.levelH or 12
	local r0, r1 = o.r0 or 9, o.r1 or 6.5
	local segs = o.segments or 14
	local thick = 1.2
	local roles = o.bands or { "Paint1", "Paint3" }
	local doorSeg = segs // 2 + 1 -- faces -Z
	for L = 0, levels - 1 do
		local y0 = L * levelH
		local rad = r0 + (r1 - r0) * (L + 0.5) / levels
		local seg = 2 * math.pi * rad / segs + 0.25
		local role = roles[(L % #roles) + 1]
		for i = 1, segs do
			local a = (i - 1) / segs * 2 * math.pi -- segment segs/2 + 1 faces -Z exactly
			local dir = Vector3.new(math.sin(a), 0, math.cos(a))
			local cf = CFrame.lookAt(Vector3.new(0, y0 + levelH / 2, 0) + dir * rad, Vector3.new(0, y0 + levelH / 2, 0) + dir * (rad + 1))
			if L == 0 and i == doorSeg then
				-- doorway: lintel only
				kit:box(Vector3.new(seg, levelH - 8.5, thick), cf * CFrame.new(0, (8.5) / 2, 0), role, { name = "Wall" })
			elseif L > 0 and (i == doorSeg) and L < levels - 1 then
				-- a slit window on every level facing the approach
				kit:box(Vector3.new(seg, levelH - 6, thick), cf * CFrame.new(0, 3, 0), role, { name = "Wall" })
				kit:box(Vector3.new(seg, 2, thick), cf * CFrame.new(0, -levelH / 2 + 1, 0), role, { name = "Wall" })
				kit:box(Vector3.new(seg * 0.8, 4, 0.2), cf * CFrame.new(0, -levelH / 2 + 4, 0), "Glass", { detail = true })
			else
				kit:box(Vector3.new(seg, levelH, thick), cf, role, { name = "Wall" })
			end
		end
		-- floor with a hatch on the +X side for the ladder
		local fr = rad - 0.4
		if L == 0 then
			kit:cyl(1, fr * 2, CFrame.new(0, y0 + 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)), "Floor", { name = "Floor" })
		else
			-- hatch: x from fr - 4.2 to the wall, |z| < 2
			local hatchX = fr - 4.2
			kit:box(Vector3.new(fr + hatchX, 1, fr * 1.9), CFrame.new((hatchX - fr) / 2, y0 + 0.5, 0), "Floor", { name = "Floor" })
			kit:box(Vector3.new(fr - hatchX, 1, fr * 0.95 - 2), CFrame.new((fr + hatchX) / 2, y0 + 0.5, fr * 0.475 + 1), "Floor", { name = "Floor" })
			kit:box(Vector3.new(fr - hatchX, 1, fr * 0.95 - 2), CFrame.new((fr + hatchX) / 2, y0 + 0.5, -fr * 0.475 - 1), "Floor", { name = "Floor" })
		end
		if L < levels then
			local lr = (r0 + (r1 - r0) * (L + 0.5) / levels) - thick / 2 - 0.7
			kit:ladder(Vector3.new(lr - 0.2, y0 + 1, 0), levelH + 0.2, Vector3.new(1, 0, 0), { role = "Iron" })
		end
		kit:marker("Loot", CFrame.new(-rad / 3, y0 + 1.5, rad / 4))
	end
	local topY = levels * levelH
	return { topY = topY, topRadius = r1 }
end

-- Docks and walkways ------------------------------------------------------------------------------------------------

-- A timber pier from a (shore end) to b (sea end) at deck height `y`. Piles every 8 studs; bollards; optional ladder
-- into the water at the sea end (for swimmers). One smooth collider under visual plank runs.
function Architecture.pier(kit, a: Vector3, b: Vector3, width: number, y: number, o: any?)
	o = o or {}
	local len = (b - a).Magnitude
	local frame = CFrame.lookAt(Vector3.new(a.X, y, a.Z), Vector3.new(b.X, y, b.Z))
	local k = kit:at(frame)
	local runs = math.max(1, math.floor(width / 2.2))
	local rw = width / runs
	for i = 1, runs do
		local x = -width / 2 + (i - 0.5) * rw
		local missing = (kit:flag("Damage") or 0) > 0 and kit:chance((kit:flag("Damage") or 0) * 0.4)
		if not missing then
			k:box(Vector3.new(rw - 0.18, 0.5, len), CFrame.new(x, -0.25, -len / 2), o.role or "Plank", { detail = true, query = true, name = "Plank" })
		end
	end
	k:box(Vector3.new(width, 0.4, len), CFrame.new(0, -0.45, -len / 2), o.role or "Plank", { invisible = true, name = "PierFloor" })
	for _, side in { -1, 1 } do
		k:box(Vector3.new(0.6, 0.9, len), CFrame.new(side * (width / 2 - 0.3), -0.95, -len / 2), "Trim", { detail = true })
		for z = 0, len, o.pileEvery or 8 do
			k:post(Vector3.new(side * (width / 2 + 0.2), -(o.pileDepth or 14), -z), (o.pileDepth or 14) + (o.pileTop or 0.6), 1.2, "Pile", { detail = z % 16 ~= 0, name = "Pile" })
		end
		if o.bollards ~= false then
			for z = 6, len - 2, 16 do
				k:post(Vector3.new(side * (width / 2 - 1), 0, -z), 1.2, 1.1, "Iron", { detail = true, name = "Bollard" })
			end
		end
		if o.rails then
			Architecture.railing(k, Vector3.new(side * (width / 2 - 0.3), 0, -1), Vector3.new(side * (width / 2 - 0.3), 0, -len + 1), 3)
		end
	end
	if o.ladder ~= false then
		k:ladder(Vector3.new(width / 2 + 0.9, -6, -len + 3), y + 6 - (y - (o.ladderTop or y)), Vector3.new(-1, 0, 0), { role = "Iron" })
	end
	if o.lamp then
		local lp = Vector3.new(width / 2 - 0.8, 0, -len + 1.5)
		k:box(Vector3.new(0.45, 7, 0.45), CFrame.new(lp + Vector3.new(0, 3.5, 0)), "Trim", { detail = true })
		k:box(Vector3.new(1.4, 0.3, 0.3), CFrame.new(lp + Vector3.new(-0.6, 7, 0)), "Trim", { detail = true })
		k:lantern(CFrame.new(lp + Vector3.new(-1.2, 6, 0)), { range = 20 })
	end
	k:marker("Dock", CFrame.new(width / 2 + 3, 0, -len + 4), { Side = "Right", Length = len })
	k:marker("Dock", CFrame.new(-width / 2 - 3, 0, -len + 4), { Side = "Left", Length = len })
	return k
end

-- Boardwalk between two points (same construction as a pier, no ladder or bollards).
function Architecture.walkway(kit, a: Vector3, b: Vector3, width: number, y: number, o: any?)
	o = o or {}
	o.ladder = false
	o.bollards = false
	return Architecture.pier(kit, a, b, width, y, o)
end

-- Fortifications -------------------------------------------------------------------------------------------------------

-- Stone curtain wall from a to b: solid core, a walkway on top behind crenellations (merlons face `outward`, the side
-- of the wall to the left of a->b when outward = 1).
function Architecture.fortWall(kit, a: Vector3, b: Vector3, height: number, o: any?)
	o = o or {}
	local thick = o.thick or 6
	local role = o.role or "Stone"
	local len = (b - a).Magnitude
	local frame = CFrame.lookAt(a, b)
	local k = kit:at(frame)
	local base = o.baseY or -6
	k:box(Vector3.new(thick, height - base, len), CFrame.new(0, (height + base) / 2, -len / 2), role, { name = "WallCore" })
	-- plinth course and a string course for texture
	k:box(Vector3.new(thick + 0.8, 2, len), CFrame.new(0, base + 1 + math.max(0, -base) , -len / 2), o.trimRole or "StoneDark", { detail = true })
	k:box(Vector3.new(thick + 0.5, 0.8, len + 0.4), CFrame.new(0, height - 0.4, -len / 2), o.trimRole or "StoneDark", { detail = true })
	local out = (o.outward or 1)
	local m = 2.6
	k:box(Vector3.new(1.2, 1.4, len), CFrame.new(-out * (thick / 2 - 0.6), height + 0.7, -len / 2), role, { name = "Parapet" })
	for z = m / 2, len - m / 2, m * 2 do
		k:box(Vector3.new(1.2, 2.2, m), CFrame.new(-out * (thick / 2 - 0.6), height + 2.5, -z), role, { name = "Merlon" })
	end
	if k:flag("SnowCover") then
		k:box(Vector3.new(thick - 1.6, 0.4, len), CFrame.new(out * 0.6, height + 0.2, -len / 2), "Snow", { detail = true })
	end
	return { top = height, thick = thick }
end

-- Log palisade from a to b with sharpened tops.
function Architecture.palisade(kit, a: Vector3, b: Vector3, height: number, o: any?)
	o = o or {}
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local d = o.log or 2.2
	local n = math.floor(len / d)
	for i = 0, n do
		local p = a + dir * (i * d + d / 2)
		local h = height + kit:rand(-1, 1)
		kit:post(Vector3.new(p.X, (o.baseY or -2), p.Z), h, d, o.role or "Pile", { name = "Log", shadow = true })
		kit:wedge(Vector3.new(d * 0.9, 1.4, d * 0.5), CFrame.lookAt(Vector3.new(p.X, (o.baseY or -2) + h + 0.7, p.Z), Vector3.new(p.X, (o.baseY or -2) + h + 0.7, p.Z) + dir) * CFrame.new(0, 0, -d * 0.25), o.role or "Pile", { detail = true })
	end
	-- one smooth collider so nobody squeezes between logs
	kit:beam(Vector3.new(a.X, (o.baseY or -2) + height / 2, a.Z), Vector3.new(b.X, (o.baseY or -2) + height / 2, b.Z), d, height, "Pile", { invisible = true, name = "PalisadeCollider" })
end

-- A canvas A-frame tent (pirate camp, polar camp). Open at the front.
function Architecture.tent(kit, o: any?)
	o = o or {}
	local w, d, h = o.w or 8, o.d or 10, o.h or 6
	local half = w / 2
	local ang = math.atan2(h, half)
	local slope = math.sqrt(half * half + h * h)
	for _, side in { -1, 1 } do
		-- slopes from the ridge (0, h) down to (side * half, 0); a positive Z turn raises the slab's +X end
		local cf = CFrame.new(side * half / 2, h / 2, 0) * CFrame.Angles(0, 0, -side * ang)
		kit:box(Vector3.new(slope, 0.2, d), cf, o.role or "Canvas", { name = "Canvas", shadow = true })
		if kit:flag("SnowCover") then
			kit:box(Vector3.new(slope * 0.8, 0.3, d * 0.9), cf * CFrame.new(0, 0.25, 0), "Snow", { detail = true })
		end
	end
	kit:post(Vector3.new(0, 0, -d / 2), h + 0.6, 0.4, "Trim", { detail = true })
	kit:post(Vector3.new(0, 0, d / 2), h + 0.6, 0.4, "Trim", { detail = true })
	kit:rod(Vector3.new(0, h, -d / 2 - 0.4), Vector3.new(0, h, d / 2 + 0.4), 0.3, "Trim", { detail = true })
	-- back flap
	Architecture.tri(kit, Vector3.new(0, 0, d / 2 - 0.1), Vector3.new(half - 0.2, 0, d / 2 - 0.1), h - 0.3, 0.2, o.role or "Canvas", { detail = true })
	Architecture.tri(kit, Vector3.new(0, 0, d / 2 - 0.1), Vector3.new(-half + 0.2, 0, d / 2 - 0.1), h - 0.3, 0.2, o.role or "Canvas", { detail = true })
	kit:marker("Loot", CFrame.new(0, 0.5, 1))
	return {}
end

-- Industrial platform: grating deck on lattice legs with railings (oil rig decks, research piers).
function Architecture.platform(kit, w: number, d: number, y: number, o: any?)
	o = o or {}
	kit:box(Vector3.new(w, 1, d), CFrame.new(0, y - 0.5, 0), o.floorRole or "Floor", { name = "Deck" })
	local legBottom = o.legBottom or -30
	if o.legs ~= false then
		for _, x in { -w / 2 + 1.5, w / 2 - 1.5 } do
			for _, z in { -d / 2 + 1.5, d / 2 - 1.5 } do
				kit:post(Vector3.new(x, legBottom, z), y - legBottom - 1, o.legD or 3, o.legRole or "Pile", { name = "Leg" })
			end
		end
		-- cross bracing
		for _, z in { -d / 2 + 1.5, d / 2 - 1.5 } do
			kit:beam(Vector3.new(-w / 2 + 1.5, legBottom + 4, z), Vector3.new(w / 2 - 1.5, y - 3, z), 0.8, 0.8, o.legRole or "Pile", { detail = true })
			kit:beam(Vector3.new(w / 2 - 1.5, legBottom + 4, z), Vector3.new(-w / 2 + 1.5, y - 3, z), 0.8, 0.8, o.legRole or "Pile", { detail = true })
		end
	end
	if o.rails ~= false then
		local gaps = o.gaps or {}
		local edges = {
			{ Vector3.new(-w / 2 + 0.3, y, -d / 2 + 0.3), Vector3.new(w / 2 - 0.3, y, -d / 2 + 0.3), "front" },
			{ Vector3.new(w / 2 - 0.3, y, -d / 2 + 0.3), Vector3.new(w / 2 - 0.3, y, d / 2 - 0.3), "right" },
			{ Vector3.new(w / 2 - 0.3, y, d / 2 - 0.3), Vector3.new(-w / 2 + 0.3, y, d / 2 - 0.3), "back" },
			{ Vector3.new(-w / 2 + 0.3, y, d / 2 - 0.3), Vector3.new(-w / 2 + 0.3, y, -d / 2 + 0.3), "left" },
		}
		for _, e in edges do
			local gap = gaps[e[3]]
			if gap then
				local dir = (e[2] - e[1]).Unit
				local mid = (e[1] + e[2]) / 2 + dir * (gap.x or 0)
				Architecture.railing(kit, e[1], mid - dir * (gap.w or 3) / 2, 3.2, "Metal")
				Architecture.railing(kit, mid + dir * (gap.w or 3) / 2, e[2], 3.2, "Metal")
			else
				Architecture.railing(kit, e[1], e[2], 3.2, "Metal")
			end
		end
	end
end

-- Ancient stone -------------------------------------------------------------------------------------------------------

-- A column: base, shaft (with a weathered tilt option), capital.
function Architecture.column(kit, base: Vector3, height: number, d: number, o: any?)
	o = o or {}
	local tilt = o.tilt or CFrame.identity
	local k = kit:at(CFrame.new(base) * tilt)
	k:box(Vector3.new(d + 1.4, 1.2, d + 1.4), CFrame.new(0, 0.6, 0), o.role or "Stone", { name = "ColumnBase" })
	k:cyl(height - 2.4, d, CFrame.new(0, height / 2, 0) * UPRIGHT, o.role or "Stone", { name = "Column" })
	if o.broken then
		return
	end
	k:box(Vector3.new(d + 1.6, 1.2, d + 1.6), CFrame.new(0, height - 0.6, 0), o.role or "Stone", { name = "Capital" })
end

-- Carved panel: a slab with recessed glyph grooves (thin dark / glowing inlays) on its -Z face.
function Architecture.carving(kit, cf: CFrame, w: number, h: number, o: any?)
	o = o or {}
	kit:box(Vector3.new(w, h, 1), cf, o.role or "Stone", { name = "Carving" })
	local glyph = o.glyph or "StoneDark"
	local rows = math.max(2, math.floor(h / 2.2))
	for r = 1, rows do
		local y = -h / 2 + r * h / (rows + 1)
		local x = -w / 2 + 0.8
		while x < w / 2 - 1 do
			local gw = kit:rand(0.5, 1.6)
			local shape = kit:int(1, 3)
			if shape == 1 then
				kit:box(Vector3.new(gw, 0.25, 0.1), cf * CFrame.new(x + gw / 2, y, -0.52), glyph, { detail = true })
			elseif shape == 2 then
				kit:box(Vector3.new(0.25, gw, 0.1), cf * CFrame.new(x + 0.12, y, -0.52), glyph, { detail = true })
			else
				kit:box(Vector3.new(gw * 0.7, 0.25, 0.1), cf * CFrame.new(x + gw / 2, y, -0.52) * CFrame.Angles(0, 0, math.rad(kit:rand(-50, 50))), glyph, { detail = true })
			end
			x += gw + kit:rand(0.3, 0.9)
		end
	end
end

-- Stepped stone platform (temple base, monolith plinth).
function Architecture.steppedBase(kit, w: number, d: number, steps: number, stepH: number, inset: number, role: any?)
	for i = 0, steps - 1 do
		local sw, sd = w - i * inset * 2, d - i * inset * 2
		kit:box(Vector3.new(sw, stepH, sd), CFrame.new(0, (i + 0.5) * stepH, 0), role or "Stone", { name = "Step" })
	end
	return steps * stepH
end

return Architecture
