--!strict
-- Ship classes. Nothing in the game hard-codes the steamship: services read a definition by id.
-- Add a ship = run its Blender build (Layout + Mesh modules) and add an entry here.
--
-- Units: studs, studs/s, studs/s^2, degrees, degrees/s. Speeds are along the bow (-Z of the ship root).
local Ships = script.Parent

export type Handling = {
	MaxForwardSpeed: number,
	MaxReverseSpeed: number,
	Acceleration: number, -- engine pushing toward the telegraph's speed
	CoastDeceleration: number, -- engine stopped: water drag slows the hull (captain left the helm)
	BrakeDeceleration: number, -- engine reversed against the current motion
	EngineResponse: number, -- telegraph -> engine power, per second (mechanical lag)
	RudderRate: number, -- rudder travel per second while steering (-1..1 range)
	RudderReturnRate: number, -- rudder centring per second with no input
	MaxTurnRate: number, -- deg/s at full rudder and speed
	TurnFullSpeed: number, -- speed at which the full turn rate is available
	MinTurnFactor: number, -- fraction of the turn rate available when stopped (turning on the spot)
	HeelAngle: number, -- outward lean in a hard turn at speed (cosmetic, applied to the hull)
	AccelPitch: number, -- bow rise while accelerating
	SeaRoll: number, -- gentle idle roll amplitude
	SeaPitch: number,
	SeaHeave: number,
}

export type ShipDefinition = {
	Id: string,
	DisplayName: string,
	Layout: any,
	MeshModule: ModuleScript, -- required lazily by clients (large)
	Handling: Handling,
	RootDensity: number,
}

local ShipDefinitions = {}

-- Engine telegraph orders, shared by the helm UI, the dashboard and the server.
ShipDefinitions.Telegraph = {
	{ Name = "FULL ASTERN", Value = -1 },
	{ Name = "HALF ASTERN", Value = -0.5 },
	{ Name = "STOP", Value = 0 },
	{ Name = "SLOW AHEAD", Value = 1 / 3 },
	{ Name = "HALF AHEAD", Value = 2 / 3 },
	{ Name = "FULL AHEAD", Value = 1 },
}
ShipDefinitions.TelegraphStopIndex = 3

-- Display only: studs/s -> knots shown on the HUD and dashboard (a steamer's 15 knots at 30 studs/s).
ShipDefinitions.KnotsPerStudPerSecond = 0.5

local defs: { [string]: ShipDefinition } = {
	Steamship = {
		Id = "Steamship",
		DisplayName = "Harbor Steamer",
		Layout = require(Ships.Steamship.Layout),
		MeshModule = Ships.Steamship.Mesh,
		RootDensity = 1,
		Handling = {
			MaxForwardSpeed = 30,
			MaxReverseSpeed = 10,
			Acceleration = 2.2,
			CoastDeceleration = 1.5,
			BrakeDeceleration = 3.2,
			EngineResponse = 0.55,
			RudderRate = 1.1,
			RudderReturnRate = 1.4,
			MaxTurnRate = 13,
			TurnFullSpeed = 12,
			MinTurnFactor = 0.3,
			HeelAngle = 2.2,
			AccelPitch = 0.7,
			SeaRoll = 0.45,
			SeaPitch = 0.25,
			SeaHeave = 0.12,
		},
	},
}

ShipDefinitions.DefaultShipId = "Steamship"

function ShipDefinitions.get(id: string?): ShipDefinition
	local def = defs[id or ShipDefinitions.DefaultShipId]
	assert(def, `Unknown ship {id}`)
	return def
end

function ShipDefinitions.all(): { [string]: ShipDefinition }
	return defs
end

-- Telegraph helpers ------------------------------------------------------------------------------------------------
function ShipDefinitions.telegraphIndexFor(value: number): number
	local best, bestDist = ShipDefinitions.TelegraphStopIndex, math.huge
	for i, order in ShipDefinitions.Telegraph do
		local d = math.abs(order.Value - value)
		if d < bestDist then
			best, bestDist = i, d
		end
	end
	return best
end

return ShipDefinitions
