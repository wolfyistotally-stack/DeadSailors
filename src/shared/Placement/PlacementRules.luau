--!strict
-- Freeform lashing rules, shared by the client preview and the server's authoritative check.
-- There are NO mounting points: any pose is valid if the object
--   1. is within the ship's bounds,
--   2. does not intrude into a no-placement zone (helm, stairs, ladders, furnace mouth, doors),
--   3. does not sink into the hull or into other lashed cargo (touching is fine),
--   4. touches the ship or other lashed cargo (nothing floats in the air), and
--   5. does not trap a player.
-- Poses are judged in WORLD space from the ship's current CFrame; callers convert from hull space, so the client
-- (with its replicated ship) and the server (with the authoritative ship) judge the same hull-space pose.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)

local PlacementRules = {}

local probe: Part? = nil

local function getProbe(): Part
	if not probe then
		local p = Instance.new("Part")
		p.Name = "PlacementProbe"
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.Transparency = 1
		probe = p
	end
	return probe :: Part
end

local function query(cframe: CFrame, size: Vector3, include: { Instance }, exclude: { Instance }?): { BasePart }
	local p = getProbe()
	p.Size = Vector3.new(math.max(size.X, 0.05), math.max(size.Y, 0.05), math.max(size.Z, 0.05))
	p.CFrame = cframe
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = include
	params.RespectCanCollide = false
	local hits = workspace:GetPartsInPart(p, params)
	if exclude and #exclude > 0 then
		local out = {}
		for _, h in hits do
			local skip = false
			for _, e in exclude do
				if h == e or h:IsDescendantOf(e) then
					skip = true
					break
				end
			end
			if not skip then
				table.insert(out, h)
			end
		end
		return out
	end
	return hits
end

-- Half the extent of a box (rotation `rot`, size `size`) along the unit direction `n`.
function PlacementRules.halfExtentAlong(rot: CFrame, size: Vector3, n: Vector3): number
	return (math.abs(rot.RightVector:Dot(n)) * size.X + math.abs(rot.UpVector:Dot(n)) * size.Y + math.abs(rot.LookVector:Dot(n)) * size.Z) / 2
end

export type ShipParts = { root: BasePart, colliders: Instance, attached: Instance, zones: Instance, layout: any }

function PlacementRules.shipParts(ship: Model): ShipParts?
	local root = ship.PrimaryPart
	local colliders = ship:FindFirstChild("Colliders")
	local attached = ship:FindFirstChild("Attached")
	local zones = ship:FindFirstChild("Zones")
	if not (root and colliders and attached and zones) then
		return nil
	end
	local ok, def = pcall(ShipDefinitions.get, ship:GetAttribute("ShipId") :: string?)
	if not ok then
		return nil
	end
	return { root = root, colliders = colliders, attached = attached, zones = zones, layout = def.Layout }
end

-- True when a box of `size` at hull-space pose `localCF` sinks into the hull or lashed cargo (beyond the allowance).
function PlacementRules.penetrates(ship: Model, size: Vector3, localCF: CFrame, ignore: { Instance }): boolean
	local sp = PlacementRules.shipParts(ship)
	if not sp then
		return false
	end
	local pen = Config.Interaction.AttachPenetration * 2
	local inner = Vector3.new(math.max(size.X - pen, 0.1), math.max(size.Y - pen, 0.1), math.max(size.Z - pen, 0.1))
	return #query(sp.root.CFrame * localCF, inner, { sp.colliders, sp.attached }, ignore) > 0
end

-- Validates `size` at hull-space pose `localCF` on `ship`. `ignore` = the item being placed (and anything else).
function PlacementRules.validate(ship: Model, size: Vector3, localCF: CFrame, ignore: { Instance }): (boolean, string?)
	local sp = PlacementRules.shipParts(ship)
	if not sp then
		return false, "No ship here"
	end
	-- 1. bounds (hull space)
	local half = sp.layout.BoundsSize / 2
	local rel = localCF.Position - sp.layout.BoundsCenter
	if math.abs(rel.X) > half.X or math.abs(rel.Y) > half.Y or math.abs(rel.Z) > half.Z then
		return false, "Too far from the ship"
	end
	local world = sp.root.CFrame * localCF
	-- 2. no-placement zones
	local zoneHits = query(world, size - Vector3.new(0.1, 0.1, 0.1), { sp.zones })
	if #zoneHits > 0 then
		local name = zoneHits[1]:GetAttribute("ZoneLabel") or zoneHits[1].Name
		return false, `Keep the {name} clear`
	end
	-- 3. penetration
	local pen = Config.Interaction.AttachPenetration * 2
	local inner = Vector3.new(math.max(size.X - pen, 0.1), math.max(size.Y - pen, 0.1), math.max(size.Z - pen, 0.1))
	local blocked = query(world, inner, { sp.colliders, sp.attached }, ignore)
	if #blocked > 0 then
		return false, "Something is in the way"
	end
	-- 4. support
	local gap = Config.Interaction.AttachSupportGap * 2
	local touching = query(world, size + Vector3.new(gap, gap, gap), { sp.colliders, sp.attached }, ignore)
	if #touching == 0 then
		return false, "It must rest against the ship"
	end
	-- 5. players
	local characters = {}
	for _, plr in Players:GetPlayers() do
		if plr.Character then
			table.insert(characters, plr.Character)
		end
	end
	if #characters > 0 then
		local trapped = query(world, size - Vector3.new(0.4, 0.4, 0.4), characters)
		if #trapped > 0 then
			return false, "Someone is standing there"
		end
	end
	return true, nil
end

return PlacementRules
