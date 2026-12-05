--!strict
-- Material palettes for prefab geometry. A style maps a ROLE ("Wall", "Roof", "Trim"...) to a Roblox material and
-- colour, so one architectural module (Architecture.luau) can be built weathered, painted, burned, frozen, infected,
-- spectral or drowned just by passing a different style. Flags on a style (Snow, Char, Damage, Overgrowth, Glow) tell
-- the modules to add the matching extra geometry: snow caps, charred holes, missing planks, weed, lit windows.
--
-- Look (Dead Rails, docs/DEAD_RAILS_ANALYSIS.md §0): textured boxes. The material texture carries the detail; colours
-- are muted and slightly warm so the biome grade (LightingPresets) can tint everything consistently.
local Styles = {}

export type Swatch = { Color: Color3, Material: Enum.Material, Transparency: number?, Reflectance: number? }
export type Style = { [string]: any }

local M = Enum.Material
local rgb = Color3.fromRGB

local function s(color: Color3, material: Enum.Material, transparency: number?): Swatch
	return { Color = color, Material = material, Transparency = transparency }
end

-- Every role every module may ask for. Other styles override a subset.
Styles.Base = {
	Name = "Base",
	Wall = s(rgb(118, 92, 68), M.WoodPlanks),
	WallAlt = s(rgb(98, 76, 58), M.WoodPlanks),
	Trim = s(rgb(66, 50, 38), M.Wood),
	Floor = s(rgb(112, 86, 62), M.WoodPlanks),
	Roof = s(rgb(70, 60, 56), M.WoodPlanks),
	RoofTrim = s(rgb(52, 44, 40), M.Wood),
	Foundation = s(rgb(104, 100, 94), M.Cobblestone),
	Pile = s(rgb(70, 56, 44), M.Wood),
	Plank = s(rgb(126, 98, 70), M.WoodPlanks),
	Stone = s(rgb(124, 118, 108), M.Slate),
	StoneDark = s(rgb(82, 80, 78), M.Slate),
	Brick = s(rgb(122, 74, 58), M.Brick),
	Door = s(rgb(74, 52, 36), M.Wood),
	Glass = s(rgb(36, 44, 52), M.Glass, 0.35),
	WindowLit = s(rgb(255, 206, 140), M.Neon),
	Metal = s(rgb(64, 66, 70), M.Metal),
	Rust = s(rgb(118, 66, 44), M.CorrodedMetal),
	Iron = s(rgb(46, 46, 50), M.Metal),
	Brass = s(rgb(186, 146, 74), M.Metal),
	Rope = s(rgb(176, 150, 106), M.Fabric),
	Canvas = s(rgb(196, 184, 156), M.Fabric),
	CanvasDark = s(rgb(120, 104, 84), M.Fabric),
	Sign = s(rgb(62, 46, 34), M.Wood),
	Paint1 = s(rgb(188, 176, 150), M.WoodPlanks), -- cream
	Paint2 = s(rgb(92, 112, 110), M.WoodPlanks), -- teal-grey
	Paint3 = s(rgb(128, 62, 48), M.WoodPlanks), -- barn red
	Paint4 = s(rgb(150, 122, 78), M.WoodPlanks), -- ochre
	Paint5 = s(rgb(76, 84, 98), M.WoodPlanks), -- slate blue
	Snow = s(rgb(236, 240, 246), M.Snow),
	Ice = s(rgb(176, 214, 232), M.Glacier, 0.15),
	Char = s(rgb(30, 26, 24), M.Wood),
	Ember = s(rgb(255, 112, 40), M.Neon),
	Bone = s(rgb(214, 204, 178), M.Limestone),
	Weed = s(rgb(52, 74, 56), M.LeafyGrass),
	Growth = s(rgb(110, 26, 30), M.Slate),
	Glow = s(rgb(150, 240, 255), M.Neon),
	Gold = s(rgb(226, 176, 64), M.Metal),
	Concrete = s(rgb(146, 142, 134), M.Concrete),
	DarkWood = s(rgb(58, 44, 34), M.Wood),
	Leaf = s(rgb(70, 92, 54), M.LeafyGrass),
	Sand = s(rgb(196, 176, 134), M.Sand),
	Coal = s(rgb(34, 32, 32), M.Slate),
}

local function style(name: string, overrides: { [string]: any }): Style
	local st = table.clone(Styles.Base)
	for k, v in overrides do
		st[k] = v
	end
	st.Name = name
	return st
end
Styles.make = style

-- Ordinary weathered timber (shacks, fishing houses).
Styles.Weathered = style("Weathered", {})

-- Harbour city: painted clapboard, slate roofs, stone. Modules pick WallPaint per building.
Styles.Harbor = style("Harbor", {
	Roof = s(rgb(62, 64, 70), M.Slate),
	RoofTrim = s(rgb(46, 46, 50), M.Wood),
	Trim = s(rgb(214, 204, 182), M.Wood),
	Foundation = s(rgb(112, 108, 100), M.Cobblestone),
	Floor = s(rgb(120, 92, 66), M.WoodPlanks),
})

-- Abandoned town: darker, greyer timber, some damage.
Styles.Abandoned = style("Abandoned", {
	Wall = s(rgb(104, 90, 76), M.WoodPlanks),
	WallAlt = s(rgb(86, 76, 66), M.WoodPlanks),
	Roof = s(rgb(60, 58, 58), M.WoodPlanks),
	Damage = 0.25,
})

-- Volcanic: burned-out timber, charred holes, glowing embers in the ash.
Styles.Burned = style("Burned", {
	Wall = s(rgb(44, 36, 32), M.WoodPlanks),
	WallAlt = s(rgb(34, 28, 26), M.WoodPlanks),
	Trim = s(rgb(26, 22, 20), M.Wood),
	Floor = s(rgb(52, 42, 36), M.WoodPlanks),
	Roof = s(rgb(30, 28, 28), M.WoodPlanks),
	Foundation = s(rgb(52, 50, 50), M.Basalt),
	Pile = s(rgb(30, 26, 24), M.Wood),
	Plank = s(rgb(40, 34, 30), M.WoodPlanks),
	Canvas = s(rgb(70, 62, 56), M.Fabric),
	Charred = true,
	Damage = 0.45,
})

-- Frozen: frosted timber, snow on every roof and ledge, icicles.
Styles.Frozen = style("Frozen", {
	Wall = s(rgb(120, 112, 108), M.WoodPlanks),
	WallAlt = s(rgb(104, 98, 96), M.WoodPlanks),
	Trim = s(rgb(76, 70, 70), M.Wood),
	Roof = s(rgb(84, 80, 82), M.WoodPlanks),
	Foundation = s(rgb(130, 136, 144), M.Slate),
	Pile = s(rgb(88, 80, 78), M.Wood),
	SnowCover = true,
	Damage = 0.1,
})

-- Blood Sea: infected settlement; dark red-brown timber, boarded windows, crimson growth.
Styles.Infected = style("Infected", {
	Wall = s(rgb(84, 62, 54), M.WoodPlanks),
	WallAlt = s(rgb(70, 52, 46), M.WoodPlanks),
	Trim = s(rgb(48, 34, 30), M.Wood),
	Roof = s(rgb(58, 42, 40), M.WoodPlanks),
	Growth = s(rgb(122, 24, 30), M.Slate),
	Overgrowth = "Growth",
	Boarded = true,
	Damage = 0.2,
})

-- Ghost Sea: bleached, pale grey-blue timber, faintly translucent, windows lit cold cyan.
Styles.Spectral = style("Spectral", {
	Wall = s(rgb(150, 162, 166), M.WoodPlanks, 0.12),
	WallAlt = s(rgb(126, 138, 144), M.WoodPlanks, 0.12),
	Trim = s(rgb(96, 108, 114), M.Wood, 0.1),
	Roof = s(rgb(90, 100, 108), M.WoodPlanks, 0.1),
	Floor = s(rgb(120, 130, 134), M.WoodPlanks),
	Foundation = s(rgb(96, 104, 110), M.Slate),
	Pile = s(rgb(86, 96, 100), M.Wood),
	WindowLit = s(rgb(150, 240, 236), M.Neon),
	Canvas = s(rgb(170, 186, 186), M.Fabric, 0.2),
	Glow = s(rgb(150, 240, 236), M.Neon),
	LitWindows = true,
	Damage = 0.2,
})

-- Sunken: drowned timber and stone, weed and barnacles.
Styles.Sunken = style("Sunken", {
	Wall = s(rgb(70, 82, 74), M.WoodPlanks),
	WallAlt = s(rgb(58, 70, 64), M.WoodPlanks),
	Trim = s(rgb(44, 52, 48), M.Wood),
	Roof = s(rgb(54, 62, 60), M.Slate),
	Stone = s(rgb(88, 100, 92), M.Slate),
	StoneDark = s(rgb(60, 70, 66), M.Slate),
	Foundation = s(rgb(76, 88, 82), M.Cobblestone),
	Weed = s(rgb(44, 70, 52), M.LeafyGrass),
	Overgrowth = "Weed",
	Damage = 0.35,
})

-- Pirates: patched dark timber, red and black canvas.
Styles.Pirate = style("Pirate", {
	Wall = s(rgb(96, 72, 54), M.WoodPlanks),
	Canvas = s(rgb(150, 44, 40), M.Fabric),
	CanvasDark = s(rgb(44, 40, 40), M.Fabric),
	Roof = s(rgb(64, 50, 42), M.WoodPlanks),
})

-- Navy / military: grey-painted plank, stone and iron.
Styles.Military = style("Military", {
	Wall = s(rgb(106, 110, 106), M.WoodPlanks),
	WallAlt = s(rgb(90, 96, 94), M.WoodPlanks),
	Trim = s(rgb(60, 64, 64), M.Wood),
	Roof = s(rgb(70, 76, 78), M.CorrodedMetal),
	Stone = s(rgb(118, 116, 110), M.Concrete),
	Foundation = s(rgb(110, 108, 102), M.Concrete),
	Brick = s(rgb(110, 68, 56), M.Brick),
	Damage = 0.15,
})

-- Industrial (oil rig, research facility): rusted iron, riveted plate, grating.
Styles.Industrial = style("Industrial", {
	Wall = s(rgb(98, 92, 84), M.CorrodedMetal),
	WallAlt = s(rgb(126, 74, 52), M.CorrodedMetal),
	Trim = s(rgb(52, 52, 54), M.Metal),
	Floor = s(rgb(80, 80, 82), M.DiamondPlate),
	Roof = s(rgb(76, 72, 68), M.CorrodedMetal),
	Foundation = s(rgb(92, 90, 86), M.Concrete),
	Pile = s(rgb(70, 62, 56), M.CorrodedMetal),
})

-- Research facility: whitewashed boards and brass, a little cleaner.
Styles.Research = style("Research", {
	Wall = s(rgb(182, 178, 166), M.WoodPlanks),
	WallAlt = s(rgb(150, 146, 136), M.WoodPlanks),
	Trim = s(rgb(70, 74, 78), M.Wood),
	Roof = s(rgb(64, 70, 76), M.CorrodedMetal),
	Foundation = s(rgb(100, 102, 104), M.Concrete),
	Damage = 0.1,
})

-- Ancient stone (temples, R'lyeh, Dagon carvings): green-black basalt and weathered slate.
Styles.Ancient = style("Ancient", {
	Stone = s(rgb(76, 84, 78), M.Slate),
	StoneDark = s(rgb(58, 64, 62), M.Basalt),
	Foundation = s(rgb(64, 70, 66), M.Slate),
	Trim = s(rgb(98, 104, 92), M.Slate),
	Glow = s(rgb(120, 255, 190), M.Neon),
	Weed = s(rgb(40, 64, 48), M.LeafyGrass),
})

-- Enchanted: warm timber, crystal accents.
Styles.Enchanted = style("Enchanted", {
	Glow = s(rgb(176, 120, 255), M.Neon),
	LitWindows = true,
	WindowLit = s(rgb(255, 214, 160), M.Neon),
})

-- Ghost ship / haunted things.
Styles.Ghost = style("Ghost", {
	Wall = s(rgb(118, 128, 130), M.WoodPlanks, 0.1),
	Plank = s(rgb(122, 132, 134), M.WoodPlanks, 0.1),
	Trim = s(rgb(80, 90, 94), M.Wood, 0.1),
	Canvas = s(rgb(184, 200, 198), M.Fabric, 0.35),
	Glow = s(rgb(140, 255, 230), M.Neon),
	WindowLit = s(rgb(140, 255, 230), M.Neon),
	LitWindows = true,
	Damage = 0.3,
})

function Styles.get(name: string?): Style
	return (name and (Styles :: any)[name]) or Styles.Weathered
end

return Styles
