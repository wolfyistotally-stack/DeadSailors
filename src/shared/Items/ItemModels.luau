--!strict
-- Builds the physical model for an item from parts. Every model is:
--   Model (attributes ItemId, ItemUid)  PrimaryPart = Root
--     Root   invisible box exactly def.Size: the only collider, carries the mass (CustomPhysicalProperties)
--     ...    decorative parts welded to Root: CanCollide false, Massless
-- Placeholder art for Phase 1; a Blender kit can replace a builder later without touching gameplay (it only reads Root).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ItemDefinitions = require(ReplicatedStorage.Shared.Items.ItemDefinitions)

local ItemModels = {}

local WOOD = Color3.fromRGB(150, 108, 66)
local WOOD_DARK = Color3.fromRGB(96, 64, 40)
local WOOD_RED = Color3.fromRGB(110, 46, 34)
local IRON = Color3.fromRGB(54, 54, 58)
local BRASS = Color3.fromRGB(198, 156, 74)
local GUNMETAL = Color3.fromRGB(70, 76, 80)

type Ctx = { model: Model, root: BasePart, size: Vector3 }

local function deco(ctx: Ctx, size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "Deco"
	p.Size = size
	p.Color = color
	p.Material = material
	p.Shape = shape or Enum.PartType.Block
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = ctx.root.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = ctx.root
	weld.Part1 = p
	weld.Parent = p
	p.Parent = ctx.model
	return p
end

-- Cylinder standing on Y (Roblox cylinders run along X).
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local builders: { [string]: (Ctx) -> () } = {}

builders.Crate = function(ctx)
	local s = ctx.size
	deco(ctx, s - Vector3.new(0.3, 0.3, 0.3), CFrame.new(), WOOD, Enum.Material.WoodPlanks)
	local t = 0.32
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			deco(ctx, Vector3.new(t, s.Y, t), CFrame.new(x * (s.X - t) / 2, 0, z * (s.Z - t) / 2), WOOD_DARK, Enum.Material.Wood)
		end
	end
	for _, y in { -1, 1 } do
		for _, x in { -1, 1 } do
			deco(ctx, Vector3.new(t, t, s.Z), CFrame.new(x * (s.X - t) / 2, y * (s.Y - t) / 2, 0), WOOD_DARK, Enum.Material.Wood)
		end
		for _, z in { -1, 1 } do
			deco(ctx, Vector3.new(s.X, t, t), CFrame.new(0, y * (s.Y - t) / 2, z * (s.Z - t) / 2), WOOD_DARK, Enum.Material.Wood)
		end
	end
	-- diagonal braces on two faces
	local diag = math.sqrt(2) * (s.Y - 2 * t)
	deco(ctx, Vector3.new(0.2, diag, 0.25), CFrame.new(0, 0, -s.Z / 2 + 0.05) * CFrame.Angles(0, 0, math.rad(45)), WOOD_DARK, Enum.Material.Wood)
	deco(ctx, Vector3.new(0.2, diag, 0.25), CFrame.new(0, 0, s.Z / 2 - 0.05) * CFrame.Angles(0, 0, math.rad(-45)), WOOD_DARK, Enum.Material.Wood)
end

builders.Barrel = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.Y - 0.1, s.X - 0.15, s.Z - 0.15), UPRIGHT, WOOD, Enum.Material.Wood, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(s.Y * 0.45, s.X, s.Z), UPRIGHT, WOOD, Enum.Material.Wood, Enum.PartType.Cylinder) -- belly
	for _, y in { -0.38, -0.12, 0.12, 0.38 } do
		deco(ctx, Vector3.new(0.18, s.X - 0.04 - math.abs(y) * 0.3, s.Z - 0.04 - math.abs(y) * 0.3), CFrame.new(0, y * s.Y, 0) * UPRIGHT, IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	deco(ctx, Vector3.new(0.06, s.X - 0.5, s.Z - 0.5), CFrame.new(0, s.Y / 2 - 0.05, 0) * UPRIGHT, WOOD_DARK, Enum.Material.Wood, Enum.PartType.Cylinder)
end

builders.TreasureChest = function(ctx)
	local s = ctx.size
	local baseH = s.Y * 0.58
	local lidR = s.Y - baseH
	deco(ctx, Vector3.new(s.X, baseH, s.Z), CFrame.new(0, -s.Y / 2 + baseH / 2, 0), WOOD_RED, Enum.Material.Wood)
	deco(ctx, Vector3.new(s.X - 0.02, s.Z, s.Z), CFrame.new(0, -s.Y / 2 + baseH, 0), WOOD_RED, Enum.Material.Wood, Enum.PartType.Cylinder)
	for _, x in { -0.36, 0, 0.36 } do
		deco(ctx, Vector3.new(0.25, baseH + 0.04, s.Z + 0.06), CFrame.new(x * s.X, -s.Y / 2 + baseH / 2, 0), BRASS, Enum.Material.Metal)
		deco(ctx, Vector3.new(0.25, s.Z + 0.08, s.Z + 0.08), CFrame.new(x * s.X, -s.Y / 2 + baseH, 0), BRASS, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	deco(ctx, Vector3.new(0.6, 0.7, 0.2), CFrame.new(0, -s.Y / 2 + baseH - 0.1, -s.Z / 2 - 0.05), BRASS, Enum.Material.Metal)
	local _ = lidR
end

builders.Plank = function(ctx)
	deco(ctx, ctx.size, CFrame.new(), WOOD, Enum.Material.WoodPlanks)
end

builders.Chair = function(ctx)
	local s = ctx.size
	local seatY = -s.Y / 2 + 1.9
	deco(ctx, Vector3.new(s.X, 0.3, s.Z), CFrame.new(0, seatY, 0), WOOD, Enum.Material.Wood)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			deco(ctx, Vector3.new(0.28, 1.75, 0.28), CFrame.new(x * (s.X / 2 - 0.2), -s.Y / 2 + 0.875, z * (s.Z / 2 - 0.2)), WOOD_DARK, Enum.Material.Wood)
		end
		deco(ctx, Vector3.new(0.28, s.Y - 1.9, 0.28), CFrame.new(x * (s.X / 2 - 0.2), seatY + (s.Y - 1.9) / 2, s.Z / 2 - 0.2), WOOD_DARK, Enum.Material.Wood)
	end
	for _, y in { 0.55, 1.35 } do
		deco(ctx, Vector3.new(s.X - 0.4, 0.3, 0.18), CFrame.new(0, seatY + y, s.Z / 2 - 0.2), WOOD, Enum.Material.Wood)
	end
end

builders.Table = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, 0.35, s.Z), CFrame.new(0, s.Y / 2 - 0.175, 0), WOOD, Enum.Material.WoodPlanks)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			deco(ctx, Vector3.new(0.4, s.Y - 0.35, 0.4), CFrame.new(x * (s.X / 2 - 0.35), -0.175, z * (s.Z / 2 - 0.35)), WOOD_DARK, Enum.Material.Wood)
		end
	end
	deco(ctx, Vector3.new(s.X - 0.8, 0.25, 0.25), CFrame.new(0, -s.Y / 2 + 0.6, 0), WOOD_DARK, Enum.Material.Wood)
end

builders.Barricade = function(ctx)
	local s = ctx.size
	for i, y in { -0.33, 0, 0.33 } do
		deco(ctx, Vector3.new(s.X - (i == 2 and 0.3 or 0), s.Y * 0.3, s.Z * 0.5), CFrame.new(0, y * s.Y, -s.Z * 0.2), WOOD, Enum.Material.WoodPlanks)
	end
	for _, x in { -0.38, 0.38 } do
		deco(ctx, Vector3.new(0.45, s.Y, s.Z * 0.45), CFrame.new(x * s.X, 0, s.Z * 0.25), WOOD_DARK, Enum.Material.Wood)
	end
	local diag = math.sqrt((s.X * 0.76) ^ 2 + (s.Y * 0.8) ^ 2)
	deco(ctx, Vector3.new(diag, 0.4, s.Z * 0.4), CFrame.new(0, 0, s.Z * 0.28) * CFrame.Angles(0, 0, math.atan2(s.Y * 0.8, s.X * 0.76)), WOOD_DARK, Enum.Material.Wood)
end

builders.DeckGun = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(0.6, s.X, s.Z), CFrame.new(0, -s.Y / 2 + 0.3, 0) * UPRIGHT, GUNMETAL, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(1.3, 1.4, 1.4), CFrame.new(0, -s.Y / 2 + 1.2, 0) * UPRIGHT, GUNMETAL, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(2.2, 1.3, 2.3), CFrame.new(0, -s.Y / 2 + 2.4, 0.2), GUNMETAL, Enum.Material.Metal)
	for _, x in { -0.42, 0.42 } do
		deco(ctx, Vector3.new(3.2, 0.42, 0.42), CFrame.new(x, -s.Y / 2 + 2.45, -1.6) * CFrame.Angles(0, math.rad(90), 0), IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	deco(ctx, Vector3.new(2.8, 1.5, 0.15), CFrame.new(0, -s.Y / 2 + 2.9, -0.95) * CFrame.Angles(math.rad(-12), 0, 0), GUNMETAL, Enum.Material.DiamondPlate)
	deco(ctx, Vector3.new(0.9, 0.5, 0.5), CFrame.new(0.9, -s.Y / 2 + 3.25, 0.6), BRASS, Enum.Material.Metal)
end

-- Phase 2A loot (valuables, fuel, sacks). Part-built like the rest; a Blender kit can replace any builder later.
local GOLD = Color3.fromRGB(226, 178, 64)
local SILVER = Color3.fromRGB(196, 198, 204)
local BURLAP = Color3.fromRGB(170, 146, 104)
local COAL = Color3.fromRGB(34, 32, 32)

builders.Sack = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, s.Y * 0.8, s.Z), CFrame.new(0, -s.Y * 0.1, 0), BURLAP, Enum.Material.Fabric)
	deco(ctx, Vector3.new(s.X * 0.6, s.Y * 0.25, s.Z * 0.6), CFrame.new(0, s.Y * 0.38, 0), BURLAP, Enum.Material.Fabric)
	deco(ctx, Vector3.new(s.X * 0.4, 0.15, s.Z * 0.4), CFrame.new(0, s.Y * 0.3, 0), Color3.fromRGB(120, 96, 60), Enum.Material.Fabric)
end

builders.CoalSack = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, s.Y * 0.85, s.Z), CFrame.new(0, -s.Y * 0.07, 0), Color3.fromRGB(96, 84, 66), Enum.Material.Fabric)
	for i = 1, 4 do
		deco(ctx, Vector3.new(0.6, 0.5, 0.6), CFrame.new((i - 2.5) * 0.35, s.Y * 0.42, (i % 2 - 0.5) * 0.4) * CFrame.Angles(i, i * 0.7, 0), COAL, Enum.Material.Slate)
	end
end

builders.Driftwood = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, s.Y, s.Z), CFrame.new(), Color3.fromRGB(150, 138, 118), Enum.Material.Wood, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(1.4, 0.35, 0.35), CFrame.new(1, 0.4, 0) * CFrame.Angles(0, 0, math.rad(35)), Color3.fromRGB(140, 128, 108), Enum.Material.Wood, Enum.PartType.Cylinder)
end

builders.Firewood = function(ctx)
	local s = ctx.size
	for i = 0, 5 do
		local row = i // 3
		deco(ctx, Vector3.new(s.X, 0.5, 0.5), CFrame.new(0, -s.Y / 2 + 0.3 + row * 0.5, (i % 3 - 1) * 0.5 + row * 0.25), WOOD_DARK:Lerp(WOOD, (i % 2) * 0.5), Enum.Material.Wood, Enum.PartType.Cylinder)
	end
	deco(ctx, Vector3.new(0.15, s.Y, s.Z + 0.05), CFrame.new(0.6, 0, 0), Color3.fromRGB(170, 140, 90), Enum.Material.Fabric)
end

builders.OilCan = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, s.Y * 0.85, s.Z * 0.8), CFrame.new(0, -s.Y * 0.07, 0), Color3.fromRGB(150, 40, 34), Enum.Material.Metal)
	deco(ctx, Vector3.new(0.3, 0.4, 0.3), CFrame.new(0.3, s.Y * 0.42, 0), IRON, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(0.12, 0.12, s.Z * 0.6), CFrame.new(-0.2, s.Y * 0.45, 0), IRON, Enum.Material.Metal)
end

builders.GoldBar = function(ctx)
	local s = ctx.size
	deco(ctx, s - Vector3.new(0, 0.2, 0), CFrame.new(0, -0.1, 0), GOLD, Enum.Material.Metal)
	deco(ctx, Vector3.new(s.X - 0.3, 0.2, s.Z - 0.3), CFrame.new(0, s.Y / 2 - 0.1, 0), GOLD, Enum.Material.Metal)
end

builders.Silverware = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, 0.2, s.Z), CFrame.new(0, -s.Y / 2 + 0.1, 0), Color3.fromRGB(150, 40, 46), Enum.Material.Fabric)
	for i = -2, 2 do
		deco(ctx, Vector3.new(s.X * 0.85, 0.08, 0.14), CFrame.new(0, -s.Y / 2 + 0.25, i * 0.22) * CFrame.Angles(0, math.rad(i * 4), 0), SILVER, Enum.Material.Metal)
	end
	deco(ctx, Vector3.new(0.3, 0.12, 0.3), CFrame.new(s.X * 0.4, -s.Y / 2 + 0.3, 0), SILVER, Enum.Material.Metal, Enum.PartType.Ball)
end

builders.Jewelry = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(s.X, s.Y * 0.6, s.Z), CFrame.new(0, -s.Y * 0.2, 0), WOOD_RED, Enum.Material.Wood)
	deco(ctx, Vector3.new(s.X, s.Y * 0.3, s.Z), CFrame.new(0, s.Y * 0.28, -s.Z * 0.1) * CFrame.Angles(math.rad(-25), 0, 0), WOOD_RED, Enum.Material.Wood)
	deco(ctx, Vector3.new(s.X * 0.8, 0.2, s.Z * 0.6), CFrame.new(0, s.Y * 0.08, 0.05), GOLD, Enum.Material.Metal)
	deco(ctx, Vector3.new(0.25, 0.25, 0.25), CFrame.new(0.3, s.Y * 0.18, 0.1), Color3.fromRGB(60, 200, 140), Enum.Material.Glass, Enum.PartType.Ball)
end

builders.Goblet = function(ctx)
	local s = ctx.size
	deco(ctx, Vector3.new(0.12, s.X * 0.8, s.Z * 0.8), CFrame.new(0, -s.Y / 2 + 0.06, 0) * UPRIGHT, SILVER, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(s.Y * 0.4, 0.2, 0.2), CFrame.new(0, -s.Y * 0.15, 0) * UPRIGHT, SILVER, Enum.Material.Metal, Enum.PartType.Cylinder)
	deco(ctx, Vector3.new(s.Y * 0.45, s.X, s.Z), CFrame.new(0, s.Y * 0.27, 0) * UPRIGHT, SILVER, Enum.Material.Metal, Enum.PartType.Cylinder)
end

builders.Painting = function(ctx)
	local s = ctx.size
	deco(ctx, s, CFrame.new(), Color3.fromRGB(150, 116, 60), Enum.Material.Wood)
	deco(ctx, Vector3.new(s.X - 0.5, s.Y - 0.5, 0.05), CFrame.new(0, 0, -s.Z / 2), Color3.fromRGB(44, 62, 70), Enum.Material.SmoothPlastic)
	deco(ctx, Vector3.new(s.X * 0.4, s.Y * 0.25, 0.06), CFrame.new(-0.3, -0.4, -s.Z / 2 - 0.01), Color3.fromRGB(150, 120, 80), Enum.Material.SmoothPlastic)
	deco(ctx, Vector3.new(s.X * 0.15, s.Y * 0.5, 0.06), CFrame.new(0.4, 0.2, -s.Z / 2 - 0.01), Color3.fromRGB(90, 70, 50), Enum.Material.SmoothPlastic)
end

builders.Idol = function(ctx)
	local s = ctx.size
	local stone = Color3.fromRGB(52, 66, 58)
	deco(ctx, Vector3.new(s.X, 0.4, s.Z), CFrame.new(0, -s.Y / 2 + 0.2, 0), stone, Enum.Material.Slate)
	deco(ctx, Vector3.new(s.X * 0.8, s.Y * 0.45, s.Z * 0.7), CFrame.new(0, -s.Y * 0.1, 0), stone, Enum.Material.Slate, Enum.PartType.Ball)
	deco(ctx, Vector3.new(s.X * 0.6, s.X * 0.6, s.X * 0.6), CFrame.new(0, s.Y * 0.28, -0.05), stone, Enum.Material.Slate, Enum.PartType.Ball)
	for i = -1, 1 do
		deco(ctx, Vector3.new(0.1, 0.6, 0.1), CFrame.new(i * 0.15, s.Y * 0.1, -s.Z * 0.35) * CFrame.Angles(math.rad(-20), 0, 0), stone, Enum.Material.Slate)
	end
	for _, x in { -0.14, 0.14 } do
		deco(ctx, Vector3.new(0.1, 0.1, 0.06), CFrame.new(x, s.Y * 0.32, -s.X * 0.3), Color3.fromRGB(120, 255, 200), Enum.Material.Neon)
	end
end

-- Builds an item model at `cframe`. The caller parents it.
function ItemModels.build(itemId: string, cframe: CFrame): Model
	local def = ItemDefinitions.get(itemId)
	assert(def, `Unknown item {itemId}`)
	local model = Instance.new("Model")
	model.Name = def.Id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = def.Size
	root.CFrame = cframe
	root.Transparency = 1
	root.CanCollide = true
	root.CanTouch = true
	root.CanQuery = true
	local volume = def.Size.X * def.Size.Y * def.Size.Z
	root.CustomPhysicalProperties = PhysicalProperties.new(math.clamp(def.Mass / volume, 0.05, 50), 0.8, 0.05, 1, 1)
	root.Parent = model
	model.PrimaryPart = root
	local build = builders[def.Model]
	if build then
		build({ model = model, root = root, size = def.Size })
	else
		root.Transparency = 0
	end
	model:SetAttribute("ItemId", def.Id)
	return model
end

return ItemModels
