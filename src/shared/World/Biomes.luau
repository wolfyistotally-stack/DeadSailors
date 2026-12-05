--!strict
-- Biome definitions. A biome decides the look (LightingPresets + the particle and sound layer below), which prefabs can
-- appear (PrefabRegistry.pool(biome), from each entry's Biomes list), and, from Phase 2B on, hazards, enemies, loot,
-- fishing and wildlife. Phase 2A implements the look and the prefab pools; the gameplay fields are declared so later
-- systems read them from here, and nothing reads them yet.
local Biomes = {}

export type Particles = {
	Kind: string, -- what it is (for the reader): Ash, Snow, Spores, Motes, Pollen, MarineSnow, Embers, Dust
	Color: ColorSequence,
	Rate: number, -- per second, around the camera
	Size: NumberSequence,
	Speed: NumberRange,
	Lifetime: NumberRange,
	Acceleration: Vector3,
	LightEmission: number,
	Transparency: NumberSequence,
	Spread: Vector3, -- emitter box size around the camera
}

export type Biome = {
	Id: string,
	DisplayName: string,
	Title: string, -- region title card (Phase 2B shows it on entry)
	Weight: number, -- relative frequency for the Phase 2B weighted biome roll
	MinKm: number, -- earliest route distance the biome may start
	Particles: Particles?,
	Ambient: { SoundId: string, Volume: number }?,
	Ground: { string }, -- terrain materials its islands use (colours: server/World/TerrainStamp.MaterialColors)
	Hazards: { string }, -- FUTURE
	Enemies: { string }, -- FUTURE
	Wildlife: { string }, -- FUTURE
}

local cs = ColorSequence.new
local ns = NumberSequence.new
local rgb = Color3.fromRGB

local function fade(a: number, b: number): NumberSequence
	return ns({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, a), NumberSequenceKeypoint.new(0.8, b), NumberSequenceKeypoint.new(1, 1) })
end

-- Ambient loops: licensed Pro Sound Effects library audio from the Creator Store (looked up with the Studio asset
-- search, Phase 2A). Swap ids here only.
local SOUND = {
	OceanWind = "rbxassetid://9113286969", -- Barstow Wind, light, blustery, low howl
	Harbor = "rbxassetid://9112829367", -- Marina Ambience: rigging, boat creaks, gulls (the harbour prefab's own sound)
	Volcano = "rbxassetid://9112823197", -- Lava Rumble 1: thick rumbling, bubble, gurgle
	ArcticWind = "rbxassetid://9125742262", -- constant airy whooshing wind
	Drone = "rbxassetid://9112795463", -- Hollow Rumble 1: deep steady drone
	Ghost = "rbxassetid://9119643864", -- Storm Drain Presence, slowed, wind-like
	Magic = "rbxassetid://9118752796", -- Rushing Stream: water, birds, soft wind (idyllic)
	Deep = "rbxassetid://9112795583", -- Hollow Rumble 3: dark, foreboding drone
}
Biomes.Sounds = SOUND

local defs: { [string]: Biome } = {
	OpenSea = {
		Id = "OpenSea",
		DisplayName = "Open Sea",
		Title = "– The Open Sea –",
		Weight = 40,
		MinKm = 0,
		Particles = nil,
		Ambient = { SoundId = SOUND.OceanWind, Volume = 0.35 },
		Ground = { "Sand", "Grass", "LeafyGrass", "Rock", "Ground" },
		Hazards = {},
		Enemies = { "Skeleton", "Pirate", "Shark" },
		Wildlife = { "Gull", "Fish" },
	},
	Volcanic = {
		Id = "Volcanic",
		DisplayName = "Volcanic Sea",
		Title = "– The Burning Sea –",
		Weight = 12,
		MinKm = 8,
		Particles = {
			Kind = "Ash",
			Color = cs(rgb(120, 112, 108), rgb(70, 64, 62)),
			Rate = 60,
			Size = ns(0.18),
			Speed = NumberRange.new(1, 3),
			Lifetime = NumberRange.new(5, 8),
			Acceleration = Vector3.new(0.6, -1.2, 0.3),
			LightEmission = 0,
			Transparency = fade(0.2, 0.4),
			Spread = Vector3.new(90, 40, 90),
		},
		Ambient = { SoundId = SOUND.Volcano, Volume = 0.4 },
		Ground = { "Basalt", "Asphalt", "CrackedLava" },
		Hazards = { "Fireballs", "ToxicSmoke" },
		Enemies = { "Pirate", "BurningSkeleton" },
		Wildlife = {},
	},
	Frozen = {
		Id = "Frozen",
		DisplayName = "Frozen Sea",
		Title = "– The Frozen Reach –",
		Weight = 12,
		MinKm = 8,
		Particles = {
			Kind = "Snow",
			Color = cs(rgb(255, 255, 255)),
			Rate = 110,
			Size = ns(0.25),
			Speed = NumberRange.new(2, 4),
			Lifetime = NumberRange.new(5, 8),
			Acceleration = Vector3.new(1.2, -2.5, 0.4),
			LightEmission = 0.15,
			Transparency = fade(0.1, 0.3),
			Spread = Vector3.new(90, 40, 90),
		},
		Ambient = { SoundId = SOUND.ArcticWind, Volume = 0.45 },
		Ground = { "Snow", "Glacier", "Ice", "Slate" },
		Hazards = { "Cold", "Icebergs" },
		Enemies = { "FrozenSkeleton", "Shark" },
		Wildlife = { "Seal" },
	},
	Blood = {
		Id = "Blood",
		DisplayName = "Blood Sea",
		Title = "– The Crimson Waters –",
		Weight = 10,
		MinKm = 20,
		Particles = {
			Kind = "Spores",
			Color = cs(rgb(200, 60, 56), rgb(120, 20, 24)),
			Rate = 22,
			Size = ns(0.2),
			Speed = NumberRange.new(0.3, 1),
			Lifetime = NumberRange.new(6, 10),
			Acceleration = Vector3.new(0, 0.3, 0),
			LightEmission = 0.3,
			Transparency = fade(0.2, 0.5),
			Spread = Vector3.new(80, 30, 80),
		},
		Ambient = { SoundId = SOUND.Drone, Volume = 0.35 },
		Ground = { "Salt", "Sandstone", "Mud" },
		Hazards = { "Infection" },
		Enemies = { "Infected", "Pirate" },
		Wildlife = {},
	},
	Ghost = {
		Id = "Ghost",
		DisplayName = "Ghost Sea",
		Title = "– The Sea of Lost Souls –",
		Weight = 10,
		MinKm = 25,
		Particles = {
			Kind = "Motes",
			Color = cs(rgb(170, 255, 240)),
			Rate = 14,
			Size = ns({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 0.1) }),
			Speed = NumberRange.new(0.2, 0.8),
			Lifetime = NumberRange.new(5, 9),
			Acceleration = Vector3.new(0, 0.2, 0),
			LightEmission = 1,
			Transparency = fade(0.3, 0.6),
			Spread = Vector3.new(70, 24, 70),
		},
		Ambient = { SoundId = SOUND.Ghost, Volume = 0.35 },
		Ground = { "Pavement", "Slate", "Sand" },
		Hazards = { "Fog" },
		Enemies = { "Ghost", "Skeleton" },
		Wildlife = {},
	},
	Enchanted = {
		Id = "Enchanted",
		DisplayName = "Enchanted Sea",
		Title = "– The Enchanted Sea –",
		Weight = 4,
		MinKm = 15,
		Particles = {
			Kind = "Pollen",
			Color = cs(rgb(255, 214, 140), rgb(200, 150, 255)),
			Rate = 26,
			Size = ns({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.5, 0.25), NumberSequenceKeypoint.new(1, 0.05) }),
			Speed = NumberRange.new(0.2, 0.7),
			Lifetime = NumberRange.new(6, 10),
			Acceleration = Vector3.new(0, 0.15, 0),
			LightEmission = 1,
			Transparency = fade(0.1, 0.4),
			Spread = Vector3.new(80, 26, 80),
		},
		Ambient = { SoundId = SOUND.Magic, Volume = 0.3 },
		Ground = { "Limestone", "Sand", "Grass" },
		Hazards = {},
		Enemies = {},
		Wildlife = { "GlowFish" },
	},
	Sunken = {
		Id = "Sunken",
		DisplayName = "Sunken Sea",
		Title = "– The Drowned Lands –",
		Weight = 8,
		MinKm = 40,
		Particles = {
			Kind = "Dust",
			Color = cs(rgb(150, 170, 160)),
			Rate = 18,
			Size = ns(0.15),
			Speed = NumberRange.new(0.2, 0.6),
			Lifetime = NumberRange.new(6, 9),
			Acceleration = Vector3.new(0, -0.2, 0),
			LightEmission = 0,
			Transparency = fade(0.4, 0.6),
			Spread = Vector3.new(80, 30, 80),
		},
		Ambient = { SoundId = SOUND.Deep, Volume = 0.35 },
		Ground = { "Mud", "Slate", "Sand" },
		Hazards = {},
		Enemies = { "DeepOne", "Skeleton" },
		Wildlife = {},
	},
	Abyss = {
		Id = "Abyss",
		DisplayName = "The Abyss",
		Title = "– The Abyss –",
		Weight = 6,
		MinKm = 60,
		Particles = {
			Kind = "MarineSnow",
			Color = cs(rgb(190, 180, 220)),
			Rate = 40,
			Size = ns(0.12),
			Speed = NumberRange.new(0.3, 1),
			Lifetime = NumberRange.new(6, 10),
			Acceleration = Vector3.new(0, -0.5, 0),
			LightEmission = 0.4,
			Transparency = fade(0.3, 0.5),
			Spread = Vector3.new(80, 30, 80),
		},
		Ambient = { SoundId = SOUND.Deep, Volume = 0.5 },
		Ground = { "Mud", "Basalt", "Slate" },
		Hazards = { "Madness" },
		Enemies = { "DeepOne", "Cultist" },
		Wildlife = {},
	},
}

Biomes.Order = { "OpenSea", "Volcanic", "Frozen", "Blood", "Ghost", "Enchanted", "Sunken", "Abyss" }

function Biomes.get(id: string): Biome?
	return defs[id]
end

function Biomes.all(): { [string]: Biome }
	return defs
end

return Biomes
