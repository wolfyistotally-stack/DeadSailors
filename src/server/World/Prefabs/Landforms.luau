--!nonstrict
-- Terrain landforms for prefabs (recorded through the kit, stamped by TerrainStamp).
--
-- island(kit, spec) builds a natural island from overlapping LOBES (circles), each with:
--   an underwater sand shelf (keeps the seabed from looking like a pillar), a graded beach (about one stud of rise per
--   two to three of run, so swimmers wade ashore; the Phase 1 test island's rule), and a flat top at `height` so
--   buildings sit on known ground. Hills are buried balls on top. A cliff lobe trades the beach for a steep rock face.
-- Ships draw ~4 studs: the shelf stays 8+ deep until the beach so hulls ground only at the shore.
local Landforms = {}

-- spec: lobes { {x, z, r} }, height (flat top above the sea, default 3), beach (sand ring width, default 7),
-- top / beachMat / shelf / cliffMat materials, cliff (bool: steep rock sides), hills { {x, z, r, h, mat} }
function Landforms.island(kit, spec: any)
	local H = spec.height or 3
	local beach = spec.beach or 7
	local top = spec.top or "Grass"
	local sand = spec.beachMat or "Sand"
	local shelf = spec.shelf or sand
	local deep = -(spec.shelfDepth or 18)
	for _, l in spec.lobes do
		local x, z, r = l[1], l[2], l[3]
		kit:terrainCylinder(x, z, deep - 6, -8, r + 16, shelf)
		if spec.cliff or l.cliff then
			-- steep rock face from the shelf to the top, a thin sand apron at the waterline
			kit:terrainCylinder(x, z, -10, 1, r + 3, sand)
			kit:terrainCylinder(x, z, -10, H, r, spec.cliffMat or "Rock")
		else
			local steps = math.max(4, math.floor(H + 8))
			for k = 0, steps do
				local y = -8 + (H + 8) * k / steps
				local rad = (r + 13) - (13 + beach * 0.35) * (k / steps)
				kit:terrainCylinder(x, z, -10, y, rad, sand)
			end
		end
		kit:terrainCylinder(x, z, H - 3, H, math.max(2, r - beach), l.top or top)
	end
	for _, h in spec.hills or {} do
		local hx, hz, hr, hh = h[1], h[2], h[3], h[4]
		kit:terrainBall(Vector3.new(hx, H + hh - hr, hz), hr, h[5] or top)
	end
	return H
end

-- A sand / mud strip (path) across the top of an island from a to b (y = top height).
function Landforms.path(kit, a: Vector3, b: Vector3, width: number, material: any, top: number)
	local mid = (a + b) / 2
	local len = (b - a).Magnitude
	kit:terrainBlock(CFrame.lookAt(Vector3.new(mid.X, top - 0.6, mid.Z), Vector3.new(b.X, top - 0.6, b.Z)), Vector3.new(width, 1.6, len + width), material or "Ground")
end

-- A rocky hill / outcrop (balls of rock) at p (x, z on the island top), radius r, peak height above `base`.
function Landforms.outcrop(kit, p: Vector3, r: number, peak: number, base: number, material: any)
	kit:terrainBall(Vector3.new(p.X, base + peak - r, p.Z), r, material or "Rock")
	kit:terrainBall(Vector3.new(p.X + r * 0.4, base + peak * 0.6 - r * 0.7, p.Z - r * 0.3), r * 0.7, material or "Rock")
end

-- Carves a walkable tunnel (air) along a polyline of points at floor height (each point: Vector3 floor position),
-- radius r; the floor is levelled with a thin ground layer.
function Landforms.tunnel(kit, points: { Vector3 }, r: number, floorMat: any)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local n = math.max(1, math.ceil((b - a).Magnitude / (r * 0.6)))
		for s = 0, n do
			local p = a:Lerp(b, s / n)
			kit:terrainBall(p + Vector3.new(0, r * 0.8, 0), r, "Air")
		end
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local mid = (a + b) / 2
		kit:terrainBlock(CFrame.lookAt(mid - Vector3.new(0, 1, 0), b - Vector3.new(0, 1, 0)), Vector3.new(r * 1.3, 2, (b - a).Magnitude + r), floorMat or "Ground")
	end
end

-- A round chamber (air) with a flat floor.
function Landforms.chamber(kit, center: Vector3, r: number, floorMat: any)
	kit:terrainBall(center + Vector3.new(0, r * 0.55, 0), r, "Air")
	kit:terrainCylinder(center.X, center.Z, center.Y - 2, center.Y, r * 0.9, floorMat or "Ground")
end

-- Mud flats / exposed seabed: a low wide plate just above the water with puddles.
function Landforms.flats(kit, lobes: { any }, height: number, material: any, edge: any)
	for _, l in lobes do
		kit:terrainCylinder(l[1], l[2], -22, -8, l[3] + 14, edge or material)
		for k = 0, 6 do
			local y = -8 + (height + 8) * k / 6
			kit:terrainCylinder(l[1], l[2], -10, y, l[3] + 10 - k * 1.6, edge or material)
		end
		kit:terrainCylinder(l[1], l[2], height - 2, height, l[3], material)
	end
end

return Landforms
