--!strict
-- Lighting presets: the whole look of a sea region in one table (Lighting, Atmosphere, Sky, Clouds, colour grade,
-- bloom, sun rays and the water). Dead Rails' polish comes from exactly this layer, not its models
-- (docs/DEAD_RAILS_ANALYSIS.md §0):
--   * soft, warm, hazy light: a high ambient fill, a modest sun, no blown-out glare
--   * dense atmosphere: the horizon dissolves into haze 300-600 studs out (mood, and it hides how empty the world is)
--   * a unified colour grade per region: one tint over everything, so crossing a border feels like an event
--   * matte surfaces: low environment specular, so textures read as wood/iron/paint instead of plastic
--   * strong focal lights (the furnace, lanterns, glowing crystals) that the grade lets glow
--
-- Phase 2A: one preset per biome and time of day (LightingPresets.get(biome, time)). Day presets are written by hand;
-- Sunset and Night are derived from the day look (warm low sun / moonlit blue) with per-biome overrides, so a biome's
-- identity survives the night instead of every night looking the same. LightingPresets.lerp blends two presets, which
-- is how the client's AtmosphereController fades between regions (client/World/AtmosphereController).
--
-- Readability floor (Dead Rails' nights are too dark, §0.3): every preset keeps OutdoorAmbient bright enough to see the
-- deck and an enemy silhouette; darkness comes from the grade and the haze colour, not from crushing the ambient.
-- Lighting.Technology (Future) is set in default.project.json: scripts cannot write it.
local Lighting = game:GetService("Lighting")

local LightingPresets = {}

export type Preset = {
	ClockTime: number,
	GeographicLatitude: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	ColorShiftTop: Color3?,
	ColorShiftBottom: Color3?,
	EnvironmentDiffuseScale: number,
	EnvironmentSpecularScale: number,
	ShadowSoftness: number,
	ExposureCompensation: number,
	Atmosphere: { Density: number, Offset: number, Color: Color3, Decay: Color3, Glare: number, Haze: number },
	Sky: { SunAngularSize: number, MoonAngularSize: number, StarCount: number },
	Clouds: { Cover: number, Density: number, Color: Color3 },
	Grade: { Brightness: number, Contrast: number, Saturation: number, TintColor: Color3 },
	Bloom: { Intensity: number, Size: number, Threshold: number },
	SunRays: { Intensity: number, Spread: number },
	Water: { Color: Color3, Reflectance: number, Transparency: number, WaveSize: number, WaveSpeed: number },
}

LightingPresets.Times = { "Day", "Sunset", "Night" }

local rgb = Color3.fromRGB

-- Deep copy with overrides (nested tables merged one level down).
local function derive(base: any, overrides: any): any
	local out = {}
	for k, v in base do
		if type(v) == "table" then
			local t = table.clone(v)
			if overrides[k] then
				for kk, vv in overrides[k] do
					t[kk] = vv
				end
			end
			out[k] = t
		else
			out[k] = v
		end
	end
	for k, v in overrides do
		if type(v) ~= "table" then
			out[k] = v
		elseif out[k] == nil then
			out[k] = table.clone(v)
		end
	end
	return out
end

local function mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, t)
end

-- Open Sea day: the Phase 1 look (warm late-afternoon sun through high cloud, dense warm haze, deep teal sea).
LightingPresets.OpenSea = {
	-- Phase 2A, tuned side by side with Dead Rails' normal-desert frames: a pale warm haze that swallows the horizon
	-- and tints the sky, light high cloud, a strong warm sun with crisp shadows (outdoor ambient kept lower so the
	-- shadows read), gentle contrast.
	ClockTime = 14.2,
	GeographicLatitude = 28,
	Brightness = 3,
	Ambient = rgb(78, 72, 68),
	OutdoorAmbient = rgb(120, 112, 104),
	EnvironmentDiffuseScale = 0.9,
	EnvironmentSpecularScale = 0.25,
	ShadowSoftness = 0.15,
	ExposureCompensation = -0.1,
	Atmosphere = { Density = 0.4, Offset = 0.08, Color = rgb(232, 214, 196), Decay = rgb(188, 150, 118), Glare = 0.15, Haze = 3 },
	Sky = { SunAngularSize = 9, MoonAngularSize = 9, StarCount = 1500 },
	Clouds = { Cover = 0.42, Density = 0.45, Color = rgb(250, 240, 230) },
	Grade = { Brightness = 0, Contrast = 0.16, Saturation = -0.04, TintColor = rgb(255, 238, 218) },
	Bloom = { Intensity = 0.35, Size = 22, Threshold = 2 },
	SunRays = { Intensity = 0.05, Spread = 0.45 },
	Water = { Color = rgb(28, 70, 74), Reflectance = 0.32, Transparency = 0.12, WaveSize = 0.14, WaveSpeed = 7 },
} :: Preset

local Day: { [string]: Preset } = {}
Day.OpenSea = LightingPresets.OpenSea

-- Volcanic Sea: a smoke-darkened orange sky, ash haze, warm low contrast light and a murky dark sea.
Day.Volcanic = derive(Day.OpenSea, {
	ClockTime = 15.2,
	Brightness = 1.9,
	Ambient = rgb(104, 70, 54),
	OutdoorAmbient = rgb(150, 104, 82),
	ExposureCompensation = 0,
	Atmosphere = { Density = 0.46, Offset = 0.05, Color = rgb(170, 112, 84), Decay = rgb(104, 50, 34), Glare = 0.4, Haze = 2.6 },
	Clouds = { Cover = 0.86, Density = 0.75, Color = rgb(104, 84, 78) },
	Grade = { Brightness = 0, Contrast = 0.18, Saturation = -0.06, TintColor = rgb(255, 212, 180) },
	Bloom = { Intensity = 0.45, Size = 24, Threshold = 1.8 },
	SunRays = { Intensity = 0.06, Spread = 0.6 },
	Water = { Color = rgb(44, 38, 34), Reflectance = 0.25, Transparency = 0.04, WaveSize = 0.16, WaveSpeed = 8 },
}) :: Preset

-- Frozen Sea: a low white sun, cold blue-grey haze, desaturated, high ambient (snow bounces light), steel-blue water.
Day.Frozen = derive(Day.OpenSea, {
	ClockTime = 12.8,
	GeographicLatitude = 68,
	Brightness = 2.2,
	Ambient = rgb(112, 124, 142),
	OutdoorAmbient = rgb(170, 184, 202),
	EnvironmentSpecularScale = 0.35,
	ExposureCompensation = -0.15,
	Atmosphere = { Density = 0.5, Offset = 0.08, Color = rgb(214, 226, 238), Decay = rgb(150, 172, 198), Glare = 0.2, Haze = 2.5 },
	Clouds = { Cover = 0.8, Density = 0.55, Color = rgb(232, 238, 246) },
	Grade = { Brightness = 0.02, Contrast = 0.08, Saturation = -0.32, TintColor = rgb(226, 238, 255) },
	Bloom = { Intensity = 0.35, Size = 22, Threshold = 1.9 },
	SunRays = { Intensity = 0.05, Spread = 0.5 },
	Water = { Color = rgb(34, 62, 78), Reflectance = 0.4, Transparency = 0.08, WaveSize = 0.1, WaveSpeed = 5 },
}) :: Preset

-- Blood Sea: a red grade at moderate strength (Dead Rails' full-red region is tiring, §0.3), dark crimson water.
Day.Blood = derive(Day.OpenSea, {
	ClockTime = 16.8,
	Brightness = 1.8,
	Ambient = rgb(112, 58, 54),
	OutdoorAmbient = rgb(160, 92, 84),
	ExposureCompensation = 0,
	Atmosphere = { Density = 0.44, Offset = 0.06, Color = rgb(196, 98, 86), Decay = rgb(118, 34, 32), Glare = 0.3, Haze = 2.2 },
	Clouds = { Cover = 0.8, Density = 0.7, Color = rgb(176, 104, 96) },
	Grade = { Brightness = 0, Contrast = 0.2, Saturation = -0.08, TintColor = rgb(255, 196, 186) },
	Bloom = { Intensity = 0.35, Size = 22, Threshold = 1.9 },
	SunRays = { Intensity = 0.05, Spread = 0.5 },
	Water = { Color = rgb(74, 18, 18), Reflectance = 0.3, Transparency = 0.03, WaveSize = 0.12, WaveSpeed = 6 },
}) :: Preset

-- Ghost Sea: perpetual overcast dusk, thick pale-cyan fog, strongly desaturated, black-green water.
Day.Ghost = derive(Day.OpenSea, {
	ClockTime = 17.4,
	Brightness = 1.2,
	Ambient = rgb(84, 100, 108),
	OutdoorAmbient = rgb(124, 144, 152),
	ExposureCompensation = 0.1,
	Atmosphere = { Density = 0.48, Offset = 0.2, Color = rgb(170, 196, 200), Decay = rgb(90, 120, 128), Glare = 0, Haze = 2.4 },
	Clouds = { Cover = 0.95, Density = 0.8, Color = rgb(170, 184, 188) },
	Grade = { Brightness = 0, Contrast = 0.12, Saturation = -0.45, TintColor = rgb(214, 242, 238) },
	Bloom = { Intensity = 0.5, Size = 26, Threshold = 1.6 },
	SunRays = { Intensity = 0, Spread = 0.4 },
	Water = { Color = rgb(22, 42, 46), Reflectance = 0.35, Transparency = 0.05, WaveSize = 0.08, WaveSpeed = 4 },
}) :: Preset

-- Enchanted Sea: golden-violet light, light haze, slightly saturated, generous bloom so crystals and glowing plants
-- sing; clear turquoise water. Beautiful rather than threatening.
Day.Enchanted = derive(Day.OpenSea, {
	ClockTime = 17,
	Brightness = 2.2,
	Ambient = rgb(104, 84, 124),
	OutdoorAmbient = rgb(164, 136, 192),
	ExposureCompensation = 0,
	Atmosphere = { Density = 0.34, Offset = 0.12, Color = rgb(214, 176, 232), Decay = rgb(124, 94, 184), Glare = 0.6, Haze = 1.6 },
	Clouds = { Cover = 0.6, Density = 0.5, Color = rgb(246, 214, 236) },
	Grade = { Brightness = 0.01, Contrast = 0.08, Saturation = 0.14, TintColor = rgb(248, 230, 255) },
	Bloom = { Intensity = 0.65, Size = 28, Threshold = 1.35 },
	SunRays = { Intensity = 0.08, Spread = 0.6 },
	Water = { Color = rgb(30, 96, 116), Reflectance = 0.42, Transparency = 0.22, WaveSize = 0.1, WaveSpeed = 5 },
}) :: Preset

-- Sunken Sea: drowned green-grey light under heavy cloud, the colours of the sea floor, oppressive but readable.
Day.Sunken = derive(Day.OpenSea, {
	ClockTime = 16,
	Brightness = 1.4,
	Ambient = rgb(64, 82, 80),
	OutdoorAmbient = rgb(100, 122, 118),
	ExposureCompensation = 0.1,
	Atmosphere = { Density = 0.46, Offset = 0.16, Color = rgb(116, 146, 140), Decay = rgb(52, 74, 72), Glare = 0, Haze = 2.2 },
	Clouds = { Cover = 0.92, Density = 0.85, Color = rgb(120, 132, 128) },
	Grade = { Brightness = 0, Contrast = 0.16, Saturation = -0.3, TintColor = rgb(204, 232, 222) },
	Bloom = { Intensity = 0.4, Size = 24, Threshold = 1.8 },
	SunRays = { Intensity = 0, Spread = 0.4 },
	Water = { Color = rgb(16, 42, 40), Reflectance = 0.3, Transparency = 0.03, WaveSize = 0.1, WaveSpeed = 5 },
}) :: Preset

-- Abyss: the approach to R'lyeh. A sun that never rises far, violet-black haze, ink-black water. Dark by grade and
-- colour; ambient kept above the readability floor.
Day.Abyss = derive(Day.OpenSea, {
	ClockTime = 17.2,
	Brightness = 1.3,
	Ambient = rgb(64, 58, 88),
	OutdoorAmbient = rgb(104, 94, 136),
	ExposureCompensation = 0.2,
	Atmosphere = { Density = 0.4, Offset = 0.12, Color = rgb(92, 80, 118), Decay = rgb(40, 30, 62), Glare = 0, Haze = 1.6 },
	Sky = { SunAngularSize = 14, MoonAngularSize = 18, StarCount = 3000 },
	Clouds = { Cover = 0.85, Density = 0.75, Color = rgb(86, 76, 108) },
	Grade = { Brightness = 0.02, Contrast = 0.2, Saturation = -0.28, TintColor = rgb(210, 204, 232) },
	Bloom = { Intensity = 0.55, Size = 26, Threshold = 1.5 },
	SunRays = { Intensity = 0.03, Spread = 0.3 },
	Water = { Color = rgb(10, 14, 26), Reflectance = 0.38, Transparency = 0.02, WaveSize = 0.12, WaveSpeed = 4 },
}) :: Preset

-- Sunset: a low warm sun and pink-orange haze, keeping a share of the biome's own colours.
local function toSunset(day: Preset, warmth: number, extra: any?): Preset
	local warm = rgb(246, 168, 118)
	local p = derive(day, {
		ClockTime = 17.85,
		Brightness = day.Brightness * 0.72,
		Ambient = mix(day.Ambient, rgb(96, 70, 64), 0.4 * warmth),
		OutdoorAmbient = mix(day.OutdoorAmbient, rgb(154, 112, 96), 0.45 * warmth),
		ExposureCompensation = day.ExposureCompensation + 0.05,
		Atmosphere = {
			Color = mix(day.Atmosphere.Color, warm, 0.55 * warmth),
			Decay = mix(day.Atmosphere.Decay, rgb(170, 84, 66), 0.55 * warmth),
			Glare = math.max(day.Atmosphere.Glare, 0.5 * warmth),
			Haze = day.Atmosphere.Haze + 0.4,
		},
		Clouds = { Color = mix(day.Clouds.Color, rgb(255, 190, 156), 0.6 * warmth) },
		Grade = { TintColor = mix(day.Grade.TintColor, rgb(255, 222, 194), 0.6 * warmth), Saturation = day.Grade.Saturation + 0.06 },
		SunRays = { Intensity = day.SunRays.Intensity + 0.04 * warmth },
		Water = { Color = mix(day.Water.Color, rgb(46, 52, 62), 0.3) },
	})
	return if extra then derive(p, extra) else p
end

-- Night: moonlit, blue-shifted, hazy. The biome's tint survives at `keep` (0..1).
local function toNight(day: Preset, keep: number, extra: any?): Preset
	local moon = rgb(70, 86, 124)
	local p = derive(day, {
		ClockTime = 0.4,
		Brightness = 0.9,
		Ambient = mix(rgb(40, 46, 66), day.Ambient, keep * 0.5),
		OutdoorAmbient = mix(moon, day.OutdoorAmbient, keep * 0.45),
		ExposureCompensation = 0.35,
		Atmosphere = {
			Color = mix(rgb(56, 66, 92), day.Atmosphere.Color, keep * 0.4),
			Decay = mix(rgb(24, 30, 48), day.Atmosphere.Decay, keep * 0.4),
			Glare = 0,
			Density = day.Atmosphere.Density + 0.04,
		},
		Sky = { StarCount = 3000, MoonAngularSize = 13 },
		Clouds = { Color = mix(rgb(54, 60, 78), day.Clouds.Color, keep * 0.3) },
		Grade = {
			TintColor = mix(rgb(200, 214, 255), day.Grade.TintColor, keep * 0.6),
			Saturation = day.Grade.Saturation - 0.15,
			Brightness = 0.02,
		},
		Bloom = { Intensity = day.Bloom.Intensity + 0.15, Threshold = math.max(1.2, day.Bloom.Threshold - 0.4) },
		SunRays = { Intensity = 0 },
		Water = { Color = mix(day.Water.Color, rgb(8, 18, 28), 0.55), Reflectance = day.Water.Reflectance + 0.05 },
	})
	return if extra then derive(p, extra) else p
end

local All: { [string]: { [string]: Preset } } = {}
All.OpenSea = { Day = Day.OpenSea, Sunset = toSunset(Day.OpenSea, 1), Night = toNight(Day.OpenSea, 0.2) }
All.Volcanic = {
	Day = Day.Volcanic,
	Sunset = toSunset(Day.Volcanic, 0.8, { Atmosphere = { Color = rgb(200, 96, 64) } }),
	-- volcanic nights glow from below: an ember-red ambient instead of moonlight
	Night = toNight(Day.Volcanic, 0.7, {
		OutdoorAmbient = rgb(124, 70, 58),
		Ambient = rgb(78, 40, 34),
		Atmosphere = { Color = rgb(108, 50, 36), Decay = rgb(62, 22, 16) },
		Grade = { TintColor = rgb(255, 198, 170) },
	}),
}
All.Frozen = {
	Day = Day.Frozen,
	Sunset = toSunset(Day.Frozen, 0.7, { Atmosphere = { Color = rgb(236, 198, 196) } }),
	Night = toNight(Day.Frozen, 0.5, { OutdoorAmbient = rgb(96, 116, 150), Atmosphere = { Color = rgb(76, 94, 126) } }),
}
All.Blood = {
	Day = Day.Blood,
	Sunset = toSunset(Day.Blood, 0.5),
	-- the blood moon: the red grade deepens at night
	Night = toNight(Day.Blood, 0.85, {
		OutdoorAmbient = rgb(118, 58, 60),
		Atmosphere = { Color = rgb(112, 34, 34), Decay = rgb(56, 10, 12) },
		Grade = { TintColor = rgb(255, 176, 170) },
	}),
}
All.Ghost = {
	Day = Day.Ghost,
	Sunset = toSunset(Day.Ghost, 0.3),
	Night = toNight(Day.Ghost, 0.8, { OutdoorAmbient = rgb(84, 112, 120), Atmosphere = { Color = rgb(72, 100, 106) } }),
}
All.Enchanted = {
	Day = Day.Enchanted,
	Sunset = toSunset(Day.Enchanted, 0.8, { Atmosphere = { Color = rgb(240, 164, 200) } }),
	-- violet night where the bioluminescence carries the scene
	Night = toNight(Day.Enchanted, 0.8, {
		OutdoorAmbient = rgb(96, 84, 150),
		Atmosphere = { Color = rgb(78, 58, 124), Decay = rgb(40, 24, 82) },
		Grade = { TintColor = rgb(232, 214, 255), Saturation = 0.1 },
		Bloom = { Intensity = 0.95, Threshold = 1.1 },
	}),
}
All.Sunken = {
	Day = Day.Sunken,
	Sunset = toSunset(Day.Sunken, 0.35),
	Night = toNight(Day.Sunken, 0.7, { OutdoorAmbient = rgb(72, 96, 98) }),
}
All.Abyss = {
	Day = Day.Abyss,
	Sunset = toSunset(Day.Abyss, 0.25, { ClockTime = 18.6 }),
	Night = toNight(Day.Abyss, 0.85, { OutdoorAmbient = rgb(70, 62, 100), Atmosphere = { Color = rgb(48, 38, 70) } }),
}

LightingPresets.All = All
LightingPresets.Biomes = { "OpenSea", "Volcanic", "Frozen", "Blood", "Ghost", "Enchanted", "Sunken", "Abyss" }
LightingPresets.Default = { Biome = "OpenSea", Time = "Day" }

function LightingPresets.get(biome: string?, time: string?): Preset
	local set = All[biome or "OpenSea"] or All.OpenSea
	return set[time or "Day"] or set.Day
end

-- Blend two presets (t = 0 -> a, 1 -> b). ClockTime takes the short way round the clock.
function LightingPresets.lerp(a: Preset, b: Preset, t: number): Preset
	local function blend(x: any, y: any): any
		if typeof(x) == "Color3" then
			return (x :: Color3):Lerp(y, t)
		elseif type(x) == "number" then
			return x + (y - x) * t
		end
		return if t < 0.5 then x else y
	end
	local out: any = {}
	for k, v in a :: any do
		local w = (b :: any)[k]
		if w == nil then
			out[k] = v
		elseif type(v) == "table" then
			local sub = {}
			for kk, vv in v do
				sub[kk] = if w[kk] ~= nil then blend(vv, w[kk]) else vv
			end
			out[k] = sub
		elseif k == "ClockTime" then
			local d = ((w - v + 12) % 24) - 12
			out[k] = (v + d * t) % 24
		else
			out[k] = blend(v, w)
		end
	end
	return out
end

local function child(className: string, name: string): any
	local existing = Lighting:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local inst = Instance.new(className)
	inst.Name = name
	inst.Parent = Lighting
	return inst
end

-- Applies a preset. On the server it replicates (the default look); on a client it changes only that client's view
-- (AtmosphereController uses this every frame of a transition). Removes stray post effects so the grade is exactly this.
function LightingPresets.apply(preset: Preset)
	for _, c in Lighting:GetChildren() do
		local keep = c.Name == "Atmosphere" or c.Name == "Sky" or c.Name == "Grade" or c.Name == "Bloom" or c.Name == "SunRays"
		if not keep and (c:IsA("PostEffect") or c:IsA("Atmosphere") or c:IsA("Sky")) then
			c:Destroy()
		end
	end
	Lighting.ClockTime = preset.ClockTime
	Lighting.GeographicLatitude = preset.GeographicLatitude
	Lighting.Brightness = preset.Brightness
	Lighting.Ambient = preset.Ambient
	Lighting.OutdoorAmbient = preset.OutdoorAmbient
	Lighting.ColorShift_Top = preset.ColorShiftTop or Color3.new(0, 0, 0)
	Lighting.ColorShift_Bottom = preset.ColorShiftBottom or Color3.new(0, 0, 0)
	Lighting.EnvironmentDiffuseScale = preset.EnvironmentDiffuseScale
	Lighting.EnvironmentSpecularScale = preset.EnvironmentSpecularScale
	Lighting.GlobalShadows = true
	Lighting.ShadowSoftness = preset.ShadowSoftness
	Lighting.ExposureCompensation = preset.ExposureCompensation

	local a = child("Atmosphere", "Atmosphere") :: Atmosphere
	for k, v in preset.Atmosphere do
		(a :: any)[k] = v
	end
	local sky = child("Sky", "Sky") :: Sky
	for k, v in preset.Sky do
		(sky :: any)[k] = v
	end
	local grade = child("ColorCorrectionEffect", "Grade") :: ColorCorrectionEffect
	for k, v in preset.Grade do
		(grade :: any)[k] = v
	end
	local bloom = child("BloomEffect", "Bloom") :: BloomEffect
	for k, v in preset.Bloom do
		(bloom :: any)[k] = v
	end
	local rays = child("SunRaysEffect", "SunRays") :: SunRaysEffect
	for k, v in preset.SunRays do
		(rays :: any)[k] = v
	end

	local terrain = workspace.Terrain
	terrain.WaterColor = preset.Water.Color
	terrain.WaterReflectance = preset.Water.Reflectance
	terrain.WaterTransparency = preset.Water.Transparency
	terrain.WaterWaveSize = preset.Water.WaveSize
	terrain.WaterWaveSpeed = preset.Water.WaveSpeed
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = preset.Clouds.Cover
	clouds.Density = preset.Clouds.Density
	clouds.Color = preset.Clouds.Color
	clouds.Parent = terrain
end

return LightingPresets
