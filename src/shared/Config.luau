--!strict
-- Game-wide constants. Ship handling lives in Ships/ShipDefinitions, items in Items/ItemDefinitions.
local Config = {}

Config.GameName = "Dead Sailors"
Config.Version = "0.1.0-phase1"

-- 1 stud = 1 metre for distances shown to players.
Config.SeaLevel = 0

-- Phase 1 development sea (TestWorld). Later phases replace this with the generated route.
Config.World = {
	OceanHalfSize = 1536, -- terrain water square (studs from the origin)
	OceanDepth = 32,
	SoftBoundary = 1400, -- ships are slowed and turned back past this radius
}

-- Voyage readout. The real route arrives in Phase 3; for now "distance" is progress along RouteDirection.
Config.Voyage = {
	DestinationName = "R'lyeh",
	RouteOrigin = Vector3.new(0, 0, 0),
	RouteDirection = Vector3.new(0, 0, -1),
	TotalDistanceKm = 80,
	StudsPerKm = 1000,
}

-- PLACEHOLDER (Phase 1): fuel is displayed but never burned. The furnace economy is Phase 2+.
Config.Fuel = {
	Placeholder = true,
	Capacity = 100,
	Start = 100,
}

Config.Water = {
	TrackInterval = 0.2, -- seconds between server water checks
	SurfaceTolerance = 1.2, -- a root this far above sea level still counts as in the water while swimming
}

Config.Interaction = {
	Reach = 14, -- studs from the character to an item it may grab, lash or unlash
	ServerReachSlack = 10, -- extra server tolerance (latency, moving decks)
	HoldDistanceDefault = 7,
	HoldDistanceMin = 4,
	HoldDistanceMax = 11,
	MaxHoldSeparation = 20, -- a held item farther than this from its holder is dropped (anti-exploit / stuck)
	RotateStep = 45, -- degrees per R press
	AttachSupportGap = 0.35, -- an object counts as supported when within this gap of the ship
	AttachPenetration = 0.22, -- allowed overlap with the ship before a placement is rejected
}

Config.CollisionGroups = {
	Ship = "Ship",
	Characters = "Characters",
	Items = "Items",
	HeldItems = "HeldItems",
}

Config.Debug = {
	ShowColliders = false, -- true: draw ship collision boxes over the visual mesh (client)
}

return Config
