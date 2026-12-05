--!strict
-- Game-wide constants. Ship handling lives in Ships/ShipDefinitions, items in Items/ItemDefinitions.
local Config = {}

Config.GameName = "Dead Sailors"
Config.Version = "0.2.0-phase2a"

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
	-- Client-side ship meshes: collide with nothing, but being CanCollide + opaque makes the camera treat them as walls
	-- (Roblox's occlusion ignores non-colliding and transparent parts, and our colliders are invisible).
	CameraOccluder = "CameraOccluder",
}

Config.Debug = {
	ShowColliders = false, -- true: draw ship collision boxes over the visual mesh (client)
}

-- Development admin tools (Phase 2A). Every privileged action is checked on the server (server/Admin/AdminService).
Config.Admin = {
	-- Roblox UserIds with admin rights in every server. 105164951 is the owner: the place's creator and the account
	-- signed in to Studio (read from game.CreatorId / StudioService:GetUserId(), not guessed). Add more ids here.
	UserIds = { 105164951 },
	-- Studio test sessions only (RunService:IsStudio(), never true on Roblox servers): every player is an admin, so
	-- Studio's "Clients and Servers" test accounts (Player1, Player2... negative UserIds) can use the tools too.
	AllowEveryoneInStudio = true,
}

-- The start harbour: the fortified floating city prefab, placed at the voyage origin with the steamship spawned in its
-- canal, bow toward the sea gate (-Z). The same prefab is every checkpoint harbour (server/World/Prefabs).
Config.StartHarbor = {
	Enabled = true,
	Origin = CFrame.new(0, 0, 60), -- prefab pivot (centre of the canal at the waterline)
}

-- Development prefab showcase (Phase 2A): every approved prefab laid out in labelled rows east of the test sea.
-- Only prefabs near a player are parented to Workspace, so the showcase's cost stays close to a real voyage's.
Config.Showcase = {
	Enabled = true,
	Origin = Vector3.new(2600, 0, 1400), -- north-west corner of the first row
	RowGap = 260, -- studs between the deepest prefab of one row and the next row
	SlotGap = 220, -- studs between neighbouring prefabs in a row
	StreamRadius = 1100, -- a prefab is in Workspace while a player is this close to its slot (plus its own radius)
	OceanDepth = 32,
}

return Config
