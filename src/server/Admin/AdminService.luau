--!nonstrict
-- Development admin tools, server side. Every privileged request arrives through the AdminAction RemoteFunction and
-- is checked HERE against Config.Admin (UserIds, or any player in a Studio test session); the client's menu is only a
-- view. A non-admin calling the remote gets "not allowed" and nothing happens.
--
-- Actions:
--   Catalog                 -> showcase slots (menu order) and build status
--   Teleport (slotId)       -> builds the slot if needed, moves the caller to its inspection point (safe spot)
--   Hub / Ship              -> showcase spawn platform / back aboard the steamship
--   Reset (slotId)          -> rebuilds the prefab (model + terrain)
--   Atmosphere (biome, time)-> every client fades to that preset (workspace attributes, AtmosphereController)
--   Stats                   -> showcase load (prefabs in Workspace, parts, lights)
-- Flight and noclip are client-side movement of the admin's own character (client/Admin/FlightController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local LightingPresets = require(ReplicatedStorage.Shared.World.LightingPresets)

local AdminService = {}

local Showcase: any = nil
local buckets: { [Player]: { tokens: number, at: number } } = {}

function AdminService.isAdmin(player: Player): boolean
	if table.find(Config.Admin.UserIds, player.UserId) then
		return true
	end
	if Config.Admin.AllowEveryoneInStudio and RunService:IsStudio() then
		return true
	end
	return false
end

local function allow(player: Player): boolean
	local now = os.clock()
	local b = buckets[player] or { tokens = 6, at = now }
	b.tokens = math.min(6, b.tokens + (now - b.at) * 4)
	b.at = now
	buckets[player] = b
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

-- A standing spot near `cf`: ground under it (raycast), raised until the character's box is clear of geometry. If the
-- point is over open water, walk toward `toward` (the prefab's centre) until there is something to stand on.
local function safeSpot(cf: CFrame, character: Model, toward: Vector3?): CFrame
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	local pos = cf.Position
	local function probe(p: Vector3): RaycastResult?
		return workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	end
	local hit = probe(pos)
	if hit and hit.Material == Enum.Material.Water and toward then
		local flat = Vector3.new(toward.X - pos.X, 0, toward.Z - pos.Z)
		local dist = flat.Magnitude
		if dist > 1 then
			for d = 4, math.min(dist, 160), 4 do
				local p = pos + flat.Unit * d
				local h = probe(p)
				if h and h.Material ~= Enum.Material.Water then
					pos, hit = p, h
					break
				end
			end
		end
	end
	if hit then
		pos = hit.Position + Vector3.new(0, 3.2, 0)
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { character }
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	for _ = 1, 20 do
		local blocking = workspace:GetPartBoundsInBox(CFrame.new(pos), Vector3.new(2.5, 5, 2.5), overlap)
		local solid = false
		for _, p in blocking do
			if p.CanCollide then
				solid = true
				break
			end
		end
		if not solid then
			break
		end
		pos += Vector3.new(0, 2, 0)
	end
	local look = cf.LookVector
	return CFrame.lookAt(pos, pos + Vector3.new(look.X, 0, look.Z))
end

local function moveCharacter(player: Player, cf: CFrame, exact: boolean?, toward: Vector3?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root then
		return false
	end
	local target = if exact then cf else safeSpot(cf, character, toward)
	character:PivotTo(target)
	;(root :: BasePart).AssemblyLinearVelocity = Vector3.zero
	return true
end

local handlers: { [string]: (Player, ...any) -> any } = {}

handlers.Catalog = function()
	return { Slots = Showcase.catalog(), Stats = Showcase.stats() }
end

handlers.Stats = function()
	return Showcase.stats()
end

handlers.Teleport = function(player: Player, slotId: string, flying: boolean?)
	if type(slotId) ~= "string" then
		return false, "bad slot"
	end
	local slot = Showcase.slot(slotId)
	if not slot then
		return false, "unknown prefab"
	end
	Showcase.ensure(slotId)
	local cf = Showcase.inspect(slotId)
	if not cf then
		return false, "no inspection point"
	end
	moveCharacter(player, cf, flying == true, slot.CFrame.Position)
	-- what to look at: the inspection view's target (the prefab), so the client can turn the camera to it
	local lookAt = cf.Position + cf.LookVector * 60
	return true, slot.Entry.Atmosphere, lookAt
end

handlers.Hub = function(player: Player)
	return moveCharacter(player, Showcase.hubCFrame() * CFrame.new(0, 3, 0))
end

handlers.Ship = function(player: Player)
	local ShipService = require(script.Parent.Parent.Ship.ShipService) :: any
	local ship = ShipService.getPrimaryShip()
	if not ship or not ship.PrimaryPart then
		return false
	end
	local def = require(ReplicatedStorage.Shared.Ships.ShipDefinitions).get(ship:GetAttribute("ShipId"))
	return moveCharacter(player, ship.PrimaryPart.CFrame * def.Layout.Anchors.Spawn1 * CFrame.new(0, 2, 0), true)
end

handlers.Reset = function(_player: Player, slotId: string)
	if type(slotId) ~= "string" then
		return false
	end
	return Showcase.reset(slotId)
end

handlers.Atmosphere = function(_player: Player, biome: string?, time: string?)
	if biome ~= nil and not LightingPresets.All[biome] then
		return false
	end
	if time ~= nil and not table.find(LightingPresets.Times, time) then
		return false
	end
	if biome then
		workspace:SetAttribute("AtmosphereBiome", biome)
	end
	if time then
		workspace:SetAttribute("AtmosphereTime", time)
	end
	return true
end

function AdminService.start(showcase: any)
	Showcase = showcase
	workspace:SetAttribute("AtmosphereBiome", LightingPresets.Default.Biome)
	workspace:SetAttribute("AtmosphereTime", LightingPresets.Default.Time)
	local remote = Remotes.get("AdminAction") :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, action: string, ...)
		if not AdminService.isAdmin(player) then
			return false, "not allowed"
		end
		if not allow(player) then
			return false, "slow down"
		end
		local handler = handlers[action]
		if not handler then
			return false, "unknown action"
		end
		local ok, a, b, c = pcall(handler, player, ...)
		if not ok then
			warn(`[AdminService] {action} failed: {a}`)
			return false, "error"
		end
		return a, b, c
	end
	local function mark(player: Player)
		player:SetAttribute("IsAdmin", AdminService.isAdmin(player))
	end
	Players.PlayerAdded:Connect(mark)
	for _, p in Players:GetPlayers() do
		mark(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
	end)
end

return AdminService
