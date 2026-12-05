--!strict
-- Turns a generated ship Mesh module (tools/blender/ds_export.py) into MeshParts.
--
-- 1. Preferred: real uploaded MeshParts in ReplicatedStorage.ShipMeshes.<ShipId> (one per Blender material), after the
--    one-time import of assets/ships/<ship>/<ship>.glb. No limits, full per-material Roblox materials.
-- 2. Fallback: EditableMesh built at runtime from the quantized geometry, so the Blender model is in the game without
--    any upload. Measured in Studio (docs/KNOWN_ISSUES.md): a client may hold only EIGHT live EditableMeshes, and a
--    MeshPart loses its geometry when its EditableMesh is destroyed. So the 29 Blender pieces are MERGED into a few
--    meshes by Roblox material (planks, wood, paint, glass, glow), each piece keeping its colour as vertex colours,
--    plus the propeller and helm wheel as their own meshes (they animate) when the budget allows.
-- Returns a list of { Name, Part, Center } (Center in hull space), or nil when neither path works (the caller then
-- shows the collider fallback).
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local ShipMeshBuilder = {}

export type Piece = {
	Name: string,
	Center: Vector3,
	Size: Vector3,
	Color: Color3,
	Material: string,
	Reflectance: number,
	Transparency: number,
	VertexCount: number,
	TriangleCount: number,
}

type Geometry = { Positions: string, UVs: string, Indices: string }

export type Built = { Name: string, Part: MeshPart, Center: Vector3, Rotation: CFrame }

ShipMeshBuilder.MAX_EDITABLE_MESHES = 8 -- engine limit per client, measured
local liveMeshes = 0
local dataFolder: Instance? = nil -- the ship's MeshData folder (geometry modules), set per build

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local DECODE: { [number]: number } = {}
for i = 1, #ALPHABET do
	DECODE[string.byte(ALPHABET, i)] = i - 1
end

local function decodeBase64(s: string): buffer
	local len = #s
	local pad = 0
	if string.sub(s, -2) == "==" then
		pad = 2
	elseif string.sub(s, -1) == "=" then
		pad = 1
	end
	local outLen = (len // 4) * 3 - pad
	local out = buffer.create(outLen)
	local o = 0
	for i = 1, len, 4 do
		local a = DECODE[string.byte(s, i)] or 0
		local b = DECODE[string.byte(s, i + 1)] or 0
		local c = DECODE[string.byte(s, i + 2)] or 0
		local d = DECODE[string.byte(s, i + 3)] or 0
		local n = a * 262144 + b * 4096 + c * 64 + d
		if o < outLen then
			buffer.writeu8(out, o, n // 65536)
		end
		if o + 1 < outLen then
			buffer.writeu8(out, o + 1, (n // 256) % 256)
		end
		if o + 2 < outLen then
			buffer.writeu8(out, o + 2, n % 256)
		end
		o += 3
	end
	return out
end
ShipMeshBuilder._decodeBase64 = decodeBase64

local function finish(part: MeshPart, name: string, material: Enum.Material, transparency: number, color: Color3)
	part.Name = name
	part.Material = material
	part.Color = color
	part.Transparency = transparency
	-- Opaque pieces block the camera like walls (it ignores non-colliding parts); their collision group touches nothing,
	-- so physics only ever sees the server's simple colliders.
	local occludes = transparency < 0.25
	part.CanCollide = occludes
	part.CanQuery = occludes
	part.CollisionGroup = Config.CollisionGroups.CameraOccluder
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = transparency < 0.3
	part.Anchored = false
end

-- Imported MeshParts ----------------------------------------------------------------------------------------------------
local function buildImported(shipId: string, pieces: { Piece }): { Built }?
	local folder = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local ship = folder and folder:FindFirstChild(shipId)
	if not ship then
		return nil
	end
	local found: { [string]: MeshPart } = {}
	for _, d in ship:GetDescendants() do
		if d:IsA("MeshPart") and d.MeshId ~= "" then
			local name = string.gsub(d.Name, "^" .. shipId .. "__", "")
			found[name] = d
		end
	end
	-- Studio's importer turns glTF geometry 180 degrees about Y (glTF +Z forward -> Roblox -Z), baked into the mesh;
	-- the folder records it (ImportYaw) and each clone is turned back.
	local yaw = (ship:GetAttribute("ImportYaw") :: number?) or 0
	local rotation = CFrame.Angles(0, math.rad(yaw), 0)
	local out: { Built } = {}
	for _, piece in pieces do
		local src = found[piece.Name]
		if not src then
			return nil -- incomplete import: use the fallback rather than a half ship
		end
		local part = src:Clone()
		finish(part, piece.Name, (Enum.Material :: any)[piece.Material] or Enum.Material.SmoothPlastic, piece.Transparency, piece.Color)
		part.Reflectance = piece.Reflectance
		part.Size = piece.Size
		table.insert(out, { Name = piece.Name, Part = part, Center = piece.Center, Rotation = rotation })
	end
	return out
end

-- EditableMesh fallback (merged groups) --------------------------------------------------------------------------------
type Group = { name: string, material: Enum.Material, transparency: number, color: Color3?, pieces: { Piece } }

local function groupOf(piece: Piece): string
	if piece.Name == "Propeller" or piece.Name == "HelmWheel" then
		return piece.Name
	elseif piece.Material == "WoodPlanks" then
		return "Planks"
	elseif piece.Material == "Wood" then
		return "Wood"
	elseif piece.Material == "Glass" then
		return "Glass"
	elseif piece.Material == "Neon" then
		return "Glow"
	end
	return "Paint"
end

local GROUP_STYLE: { [string]: { material: Enum.Material, transparency: number, color: Color3? } } = {
	Planks = { material = Enum.Material.WoodPlanks, transparency = 0 },
	Wood = { material = Enum.Material.Wood, transparency = 0 },
	Paint = { material = Enum.Material.SmoothPlastic, transparency = 0 },
	Glass = { material = Enum.Material.Glass, transparency = 0.45 },
	Glow = { material = Enum.Material.Neon, transparency = 0, color = Color3.fromRGB(255, 132, 44) },
	Propeller = { material = Enum.Material.Metal, transparency = 0 },
	HelmWheel = { material = Enum.Material.Wood, transparency = 0 },
}
local GROUP_ORDER = { "Paint", "Planks", "Wood", "Glass", "Glow", "Propeller", "HelmWheel" }

local function buildGroup(group: Group): (MeshPart?, Vector3)
	-- Combined bounds -> group centre (MeshPart pivot).
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in group.pieces do
		lo = lo:Min(p.Center - p.Size / 2)
		hi = hi:Max(p.Center + p.Size / 2)
	end
	local centre = (lo + hi) / 2
	local ok, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not em then
		warn("[ShipMeshBuilder] CreateEditableMesh failed:", em)
		return nil, centre
	end
	liveMeshes += 1
	for _, piece in group.pieces do
		local geo = require((dataFolder :: Instance):FindFirstChild(piece.Name) :: ModuleScript) :: Geometry
		local pos = decodeBase64(geo.Positions)
		local uvs = decodeBase64(geo.UVs)
		local idx = decodeBase64(geo.Indices)
		local offset = piece.Center - centre
		local colorId = em:AddColor(piece.Color, 1)
		local n = piece.VertexCount
		local vids = table.create(n)
		local uvids = table.create(n)
		for i = 0, n - 1 do
			local v = Vector3.new(buffer.readi16(pos, i * 6), buffer.readi16(pos, i * 6 + 2), buffer.readi16(pos, i * 6 + 4)) / 100
			vids[i + 1] = em:AddVertex(v + offset)
			uvids[i + 1] = em:AddUV(Vector2.new(buffer.readi16(uvs, i * 4) / 1000, buffer.readi16(uvs, i * 4 + 2) / 1000))
		end
		local colors = { colorId, colorId, colorId }
		for t = 0, piece.TriangleCount - 1 do
			local a = buffer.readu16(idx, t * 6) + 1
			local b = buffer.readu16(idx, t * 6 + 2) + 1
			local c = buffer.readu16(idx, t * 6 + 4) + 1
			local face = em:AddTriangle(vids[a], vids[b], vids[c])
			em:SetFaceUVs(face, { uvids[a], uvids[b], uvids[c] })
			em:SetFaceColors(face, colors)
		end
		task.wait()
	end
	local made, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(em), { CollisionFidelity = Enum.CollisionFidelity.Box })
	end)
	if not made then
		warn("[ShipMeshBuilder] CreateMeshPartAsync failed:", part)
		em:Destroy()
		liveMeshes -= 1
		return nil, centre
	end
	local meshPart = part :: MeshPart
	meshPart.Destroying:Connect(function()
		em:Destroy()
		liveMeshes -= 1
	end)
	return meshPart, centre
end

local function buildEditable(pieces: { Piece }): { Built }?
	local groups: { [string]: Group } = {}
	for _, piece in pieces do
		local key = groupOf(piece)
		local style = GROUP_STYLE[key]
		local g = groups[key]
		if not g then
			g = { name = key, material = style.material, transparency = style.transparency, color = style.color, pieces = {} }
			groups[key] = g
		end
		table.insert(g.pieces, piece)
	end
	-- Fold the animated pieces into the static groups if the budget is short.
	local needed = 0
	for _ in groups do
		needed += 1
	end
	local free = ShipMeshBuilder.MAX_EDITABLE_MESHES - liveMeshes
	if needed > free then
		for _, moving in { "HelmWheel", "Propeller" } do
			local g = groups[moving]
			if g and needed > free then
				local into = if moving == "HelmWheel" then "Wood" else "Paint"
				groups[into] = groups[into] or { name = into, material = GROUP_STYLE[into].material, transparency = 0, color = nil, pieces = {} }
				for _, p in g.pieces do
					table.insert(groups[into].pieces, p)
				end
				groups[moving] = nil
				needed -= 1
			end
		end
	end
	if needed > free then
		warn(`[ShipMeshBuilder] needs {needed} EditableMeshes, {free} free`)
		return nil
	end
	local out: { Built } = {}
	for _, key in GROUP_ORDER do
		local g = groups[key]
		if g then
			local part, centre = buildGroup(g)
			if not part then
				for _, b in out do
					b.Part:Destroy()
				end
				return nil
			end
			finish(part, key, g.material, g.transparency, g.color or Color3.new(1, 1, 1))
			table.insert(out, { Name = key, Part = part, Center = centre, Rotation = CFrame.new() })
		end
	end
	return out
end

-- meshData: the ship's MeshData folder (geometry modules, one per piece), needed only for the fallback.
function ShipMeshBuilder.build(shipId: string, pieces: { Piece }, meshData: Instance?): { Built }?
	local imported = buildImported(shipId, pieces)
	if imported then
		return imported
	end
	if not meshData then
		return nil
	end
	dataFolder = meshData
	local ok, result = pcall(buildEditable, pieces)
	if not ok then
		warn("[ShipMeshBuilder] EditableMesh fallback unavailable:", result)
		return nil
	end
	return result
end

return ShipMeshBuilder
