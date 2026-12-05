--!nonstrict
-- Hull lines for the derelict vessels, shared with the Blender prop kit (tools/blender/build_propkit.py, HULLS there:
-- keep the numbers identical). The Blender kit lofts each hull as an OPEN-TOP shell (topsides + bulwark, no deck) with
-- Boat Rivals' parametric Hull (campaign build_vessels.ship_hull); here the same formulas place the part decks, holds
-- and colliders, so the mesh and the walkable geometry can't drift apart.
--
-- Hull space: X starboard, Y up (waterline 0), bow toward -Z; u = 0 at the stern, 1 at the stem.
local Hulls = {}

local function clamp(x, a, b)
	return math.max(a, math.min(b, x))
end
local function smooth(t)
	t = clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function lerp(a, b, t)
	return a + (b - a) * t
end

-- name -> spec. zs = stern z, length, half (max half-beam), sheerAft / sheerBow / sheerWaist (deck edge heights),
-- draft, bw (bulwark height), bowStart, sternFill, entry, sheerPow.
Hulls.Specs = {
	cargo = { zs = 55, length = 110, half = 12, sheerAft = 9, sheerBow = 11.5, draft = 5, bw = 1.4, bowStart = 0.62, sternFill = 0.82, entry = 1.6, sheerPow = 2 },
	gunboat = { zs = 30, length = 60, half = 8.5, sheerAft = 5.2, sheerBow = 7, draft = 3.5, bw = 1.1, bowStart = 0.55, sternFill = 0.86, entry = 1.8, sheerPow = 2 },
	sail = { zs = 42, length = 84, half = 10.5, sheerAft = 11, sheerBow = 9.5, sheerWaist = 6.5, draft = 5, bw = 2.4, bowStart = 0.58, sternFill = 0.78, entry = 1.5, sheerPow = 2 },
}

function Hulls.u(spec, z: number): number
	return clamp((spec.zs - z) / spec.length, 0, 1)
end

function Hulls.z(spec, u: number): number
	return spec.zs - spec.length * u
end

function Hulls.half(spec, u: number): number
	if u < 0.12 then
		return spec.half * lerp(spec.sternFill, 1, smooth(u / 0.12))
	end
	if u < spec.bowStart then
		return spec.half
	end
	local s = (u - spec.bowStart) / (1 - spec.bowStart)
	return spec.half * math.max(1 - s ^ spec.entry, 0) ^ 0.85
end

function Hulls.sheer(spec, u: number): number
	if spec.sheerWaist then
		-- a sailing ship's sheer: high poop and forecastle, a low waist
		return spec.sheerWaist + (spec.sheerAft - spec.sheerWaist) * (1 - u) ^ 3 + (spec.sheerBow - spec.sheerWaist) * u ^ 3
	end
	return spec.sheerAft + (spec.sheerBow - spec.sheerAft) * u ^ spec.sheerPow
end

-- Deck height (top surface) at z.
function Hulls.deckY(spec, z: number): number
	return Hulls.sheer(spec, Hulls.u(spec, z))
end

-- Colliders and (optionally visible) fallback hull: per station pair, a deck slab, side walls up to the bulwark top,
-- and a solid lower hull box under the deck except where `holes` (z ranges) leave room for holds.
-- opts: visible (draw the boxes in the hull colour when no mesh exists), hullRole, deckRole, holes { {z0, z1} },
-- deckGaps { {z0, z1, halfWidth} } (hatches), lowerSolid (default true)
function Hulls.build(kit, spec, opts)
	opts = opts or {}
	local visible = opts.visible == true
	local n = opts.stations or 22
	local hullRole = opts.hullRole or "DarkWood"
	local deckRole = opts.deckRole or "Plank"
	for i = 0, n - 1 do
		local u0, u1 = i / n, (i + 1) / n
		local z0, z1 = Hulls.z(spec, u0), Hulls.z(spec, u1)
		local zm = (z0 + z1) / 2
		local um = (u0 + u1) / 2
		local half = math.max(Hulls.half(spec, um), 0.6)
		local deck = Hulls.sheer(spec, um)
		local len = math.abs(z1 - z0) + 0.05
		-- deck slab (with hatch gaps)
		local gap = nil
		for _, g in opts.deckGaps or {} do
			if zm > g[1] and zm < g[2] then
				gap = g
			end
		end
		local inner = math.max(half - 0.6, 0.3)
		if gap then
			local side = (inner - gap[3]) / 2
			if side > 0.2 then
				for _, s in { -1, 1 } do
					kit:box(Vector3.new(side, 0.8, len), CFrame.new(s * (gap[3] + side / 2), deck - 0.4, zm), deckRole, { name = "Deck" })
				end
			end
		else
			kit:box(Vector3.new(inner * 2, 0.8, len), CFrame.new(0, deck - 0.4, zm), deckRole, { name = "Deck" })
		end
		-- hull sides up to the bulwark top (invisible unless there is no mesh)
		local top = deck + spec.bw
		local bottom = -spec.draft
		for _, s in { -1, 1 } do
			kit:box(Vector3.new(0.6, top - bottom, len), CFrame.new(s * (half - 0.3), (top + bottom) / 2, zm), hullRole, { invisible = not visible, name = "HullSide" })
		end
		-- lower hull: solid below the hold floors (or below the deck where there is no hold)
		local hold = false
		for _, h in opts.holes or {} do
			if zm > h[1] and zm < h[2] then
				hold = true
			end
		end
		if opts.lowerSolid ~= false then
			local lowTop = if hold then (opts.holdFloor or 1.5) else deck - 0.8
			if lowTop > bottom + 0.2 then
				kit:box(Vector3.new(math.max(half * 2 - 1.2, 0.4), lowTop - bottom, len), CFrame.new(0, (lowTop + bottom) / 2, zm), hullRole, { invisible = not visible, name = "LowerHull" })
			end
		end
	end
	-- transom (stern) wall
	local h0 = Hulls.half(spec, 0)
	local d0 = Hulls.sheer(spec, 0)
	kit:box(Vector3.new(h0 * 2, d0 + spec.bw + spec.draft, 0.6), CFrame.new(0, (d0 + spec.bw - spec.draft) / 2, spec.zs - 0.3), hullRole, { invisible = not visible, name = "Transom" })
end

-- A point on the deck at (x, z).
function Hulls.deckPoint(spec, x: number, z: number): Vector3
	return Vector3.new(x, Hulls.deckY(spec, z), z)
end

return Hulls
