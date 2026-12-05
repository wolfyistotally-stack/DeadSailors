--!nonstrict
-- Uploaded mesh assets for prefabs: the Dead Sailors Blender prop kit (tools/blender/build_propkit.py) and reused
-- Boat Rivals kits. Nothing lives in the place file: shared/World/MeshManifest (generated) lists each asset's pieces
-- (MeshId, centre, size, colour, material), and the server fetches every mesh once with AssetService:CreateMeshPartAsync,
-- keeps it as a template and clones it per placement. This is the loader Boat Rivals proved in live servers
-- (client/Campaign/CampaignMeshes + shared/MeshFetch there), including the retry.
--
-- Studio's GLB importer bakes a half turn about Y into each uploaded mesh (X and Z negated); placing a piece at
-- CFrame.new(Center) * ImportTurn restores asset space.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Manifest = require(ReplicatedStorage.Shared.World.MeshManifest)

local MeshLibrary = {}

local IMPORT_TURN = CFrame.Angles(0, Manifest.ImportYaw or math.pi, 0)
local ATTEMPTS = 4
local templates: { [string]: MeshPart | false } = {}
local waiting: { [string]: { thread } } = {}

local MATERIALS: { [string]: Enum.Material } = {}
for _, item in Enum.Material:GetEnumItems() do
	MATERIALS[item.Name] = item
end

local FIDELITY = {
	Box = Enum.CollisionFidelity.Box,
	Hull = Enum.CollisionFidelity.Hull,
	Default = Enum.CollisionFidelity.Default,
	Precise = Enum.CollisionFidelity.PreciseConvexDecomposition,
}

local failedAt: { [string]: number } = {}
local RETRY_AFTER = 30 -- seconds before a failed mesh is fetched again (a later build or reset retries it)

local function fetch(meshId: string, fidelity: string): MeshPart?
	local key = meshId .. "|" .. fidelity
	local t = templates[key]
	if t == false and failedAt[key] and os.clock() - failedAt[key] > RETRY_AFTER then
		templates[key] = nil
		t = nil
	end
	if t ~= nil then
		return t or nil
	end
	if waiting[key] then
		table.insert(waiting[key], coroutine.running())
		coroutine.yield()
		return templates[key] or nil
	end
	waiting[key] = {}
	local result: MeshPart? = nil
	for attempt = 1, ATTEMPTS do
		local ok, part = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(meshId), {
				CollisionFidelity = FIDELITY[fidelity] or Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		if ok and part then
			result = part
			break
		end
		if attempt < ATTEMPTS then
			task.wait(1.5 * attempt + math.random() * 1.5)
		else
			warn(`[MeshLibrary] could not fetch {meshId}: {part}`)
		end
	end
	templates[key] = result or false
	if not result then
		failedAt[key] = os.clock()
	end
	local list = waiting[key]
	waiting[key] = nil
	for _, th in list do
		task.spawn(th)
	end
	return result
end

function MeshLibrary.has(asset: string): boolean
	return Manifest.Assets[asset] ~= nil
end

function MeshLibrary.pieces(asset: string): { any }?
	local a = Manifest.Assets[asset]
	return a and a.Pieces
end

-- Asset-space bounding box of an asset: centre, size (scale 1).
function MeshLibrary.bounds(asset: string): (Vector3, Vector3)
	local a = Manifest.Assets[asset]
	if not a then
		return Vector3.zero, Vector3.one
	end
	local lo = Vector3.new(math.huge, math.huge, math.huge)
	local hi = -lo
	for _, p in a.Pieces do
		local c = Vector3.new(p.Center[1], p.Center[2], p.Center[3])
		local s = Vector3.new(p.Size[1], p.Size[2], p.Size[3]) / 2
		lo = lo:Min(c - s)
		hi = hi:Max(c + s)
	end
	return (lo + hi) / 2, hi - lo
end

-- Starts fetching every piece of these assets in the background.
function MeshLibrary.preload(assets: { string }, fidelity: string?)
	for _, name in assets do
		local a = Manifest.Assets[name]
		if a then
			for _, p in a.Pieces do
				task.spawn(fetch, p.MeshId, fidelity or "Box")
			end
		end
	end
end

-- Places an asset as a Model under `parent` at `cf` (asset pivot). Yields while meshes download.
-- opts: scale (number), color (Color3, all pieces), material (Enum.Material), pieceColors { [name]: Color3 },
-- collide ("Box" | "Hull" | "Default" | "Precise" | nil = visual only), transparency, shadow (bool), skip { [name]: true }.
function MeshLibrary.place(asset: string, parent: Instance, cf: CFrame, opts: any?): Model?
	opts = opts or {}
	local a = Manifest.Assets[asset]
	if not a then
		return nil
	end
	local scale = opts.scale or 1
	local scaleV = if typeof(scale) == "Vector3" then scale else Vector3.new(scale, scale, scale)
	local fidelity = opts.collide or "Box"
	local model = Instance.new("Model")
	model.Name = asset
	model:SetAttribute("MeshAsset", asset)
	local pending = #a.Pieces
	local done = Instance.new("BindableEvent")
	for _, p in a.Pieces do
		if opts.skip and opts.skip[p.Name] then
			pending -= 1
			continue
		end
		task.spawn(function()
			local template = fetch(p.MeshId, fidelity)
			if template then
				local part = template:Clone()
				part.Name = p.Name
				part.Anchored = true
				-- the importer's half turn swaps the sign of X and Z, not their magnitude, so sizes stay in asset axes
				part.Size = Vector3.new(p.Size[1], p.Size[2], p.Size[3]) * scaleV
				local center = Vector3.new(p.Center[1], p.Center[2], p.Center[3]) * scaleV
				part.CFrame = cf * CFrame.new(center) * IMPORT_TURN
				local color = (opts.pieceColors and opts.pieceColors[p.Name]) or opts.color
				part.Color = color or Color3.fromRGB(p.Color[1], p.Color[2], p.Color[3])
				part.Material = (opts.pieceMaterials and opts.pieceMaterials[p.Name]) or opts.material or MATERIALS[p.Material] or Enum.Material.SmoothPlastic
				if p.Material == "Neon" and not opts.material then
					part.Material = Enum.Material.Neon
				end
				part.Reflectance = p.Reflectance or 0
				part.Transparency = opts.transparency or p.Transparency or 0
				part.CanCollide = opts.collide ~= nil
				part.CanQuery = opts.collide ~= nil or opts.query == true
				part.CanTouch = false
				part.CastShadow = opts.shadow ~= false and part.Size.Magnitude > 6 and part.Material ~= Enum.Material.Neon
				part.Parent = model
			end
			pending -= 1
			if pending <= 0 then
				done:Fire()
			end
		end)
	end
	if pending > 0 then
		done.Event:Wait()
	end
	done:Destroy()
	model.Parent = parent
	return model
end

return MeshLibrary
