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
