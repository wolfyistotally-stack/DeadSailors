--!strict
-- Dead Sailors server entry point (Phase 1: technical foundation).
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local Server = script.Parent
local TestWorld = require(Server.World.TestWorld)
local ShipService = require(Server.Ship.ShipService)
local ItemService = require(Server.Items.ItemService)
local WaterService = require(Server.Players.WaterService)
local CrewService = require(Server.Players.CrewService)
local AppearanceService = require(Server.Players.AppearanceService)
local TerrainStamp = require(Server.World.TerrainStamp)
local PrefabService = require(Server.World.PrefabService)
local Harbor = require(Server.World.Prefabs.Locations.Harbor)
local Showcase = require(Server.World.Showcase)
local AdminService = require(Server.Admin.AdminService)

local function setupCollisionGroups()
	local g = Config.CollisionGroups
	local all = { g.Ship, g.Characters, g.Items, g.HeldItems, g.CameraOccluder }
	for _, name in all do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	-- A carried item never shoves the people around it (or its carrier); everything else collides normally.
	PhysicsService:CollisionGroupSetCollidable(g.HeldItems, g.Characters, false)
	-- Camera occluders (client ship meshes) touch nothing at all.
	for _, name in all do
		PhysicsService:CollisionGroupSetCollidable(g.CameraOccluder, name, false)
	end
	PhysicsService:CollisionGroupSetCollidable(g.CameraOccluder, "Default", false)
end

-- Test cargo: some aboard (hull space), some on the dock and the island to fetch.
local function spawnTestItems(ship: Model)
	local sroot = ship.PrimaryPart :: BasePart
	local deck = require(ReplicatedStorage.Shared.Ships.ShipDefinitions).get("Steamship").Layout.DeckHeight
	local aboard = {
		{ "Crate", Vector3.new(-6, deck + 1.5, -18), 0 },
		{ "Crate", Vector3.new(-6, deck + 4.5, -18), 15 },
		{ "Barrel", Vector3.new(6, deck + 1.7, -20), 0 },
		{ "Barrel", Vector3.new(8.5, deck + 1.7, -16), 0 },
		{ "Plank", Vector3.new(0, deck + 0.2, -15), 90 },
		{ "Plank", Vector3.new(0, deck + 0.6, -15), 80 },
		{ "Plank", Vector3.new(0, deck + 1.0, -15), 100 },
		{ "TreasureChest", Vector3.new(-7, deck + 1.3, 26), 30 },
		{ "Chair", Vector3.new(6, deck + 2, 25), -20 },
		{ "Table", Vector3.new(4, deck + 1.4, 30), 0 },
		{ "DeckGun", Vector3.new(0, deck + 2.2, -27), 0 },
		{ "Barricade", Vector3.new(-9.5, deck + 2, 15), 90 },
	}
	for _, entry in aboard do
		local cf = sroot.CFrame * CFrame.new(entry[2]) * CFrame.Angles(0, math.rad(entry[3]), 0)
		ItemService.spawn(entry[1], cf)
	end
	local dock = {
		{ "Crate", 20, -3 },
		{ "Crate", 22, 2 },
		{ "Barrel", 34, 3 },
		{ "Barrel", 36, -2 },
		{ "TreasureChest", 52, 0 },
		{ "Barricade", 60, -3 },
	}
	for _, entry in dock do
		ItemService.spawn(entry[1], TestWorld.dockSpot(entry[2], entry[3]))
	end
	local c = TestWorld.IslandCenter
	local island = { { "Chair", Vector3.new(-40, 0, 10) }, { "Table", Vector3.new(-48, 0, 18) }, { "DeckGun", Vector3.new(-30, 0, -20) }, { "Crate", Vector3.new(-20, 0, 25) } }
	local params = RaycastParams.new()
	params.IgnoreWater = true
	for _, entry in island do
		local p = c + entry[2]
		local hit = workspace:Raycast(p + Vector3.new(0, 100, 0), Vector3.new(0, -200, 0), params)
		local y = if hit then hit.Position.Y else 6
		ItemService.spawn(entry[1], CFrame.new(p.X, y + 3, p.Z))
	end
end

setupCollisionGroups()
Remotes.init()
TestWorld.build()
TerrainStamp.applyMaterialColors()
ShipService.start()
ItemService.start()
WaterService.start()

-- Phase 2A: the start harbour (the fortified floating city prefab, Role = "Start") at the voyage origin. The ship is
-- spawned in its canal at the berth, bow toward the sea gate; with the harbour disabled it starts in open water.
local start = CFrame.lookAt(Vector3.new(0, Config.SeaLevel, 0), Config.Voyage.RouteDirection)
if Config.StartHarbor.Enabled then
	local origin = Config.StartHarbor.Origin
	local record = PrefabService.spawn("FortifiedHarbor", origin, { Variant = { Role = "Start" }, Name = "StartHarbor" })
	if record then
		start = origin * Harbor.Berth
		Showcase.registerFixed("FortifiedHarbor", record, "Start harbour (voyage origin)")
	end
end
local ship = ShipService.spawn("Steamship", start, "Wayfarer")
spawnTestItems(ship)

AppearanceService.start()
CrewService.start(function()
	return ShipService.getPrimaryShip()
end)

-- Development tools (Phase 2A): the admin menu's server side and the prefab showcase (built in the background).
AdminService.start(Showcase)
if Config.Showcase.Enabled then
	task.spawn(Showcase.build)
end

Players.CharacterAutoLoads = true
print(`[{Config.GameName}] server started ({Config.Version})`)
