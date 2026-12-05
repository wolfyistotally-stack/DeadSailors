--!strict
-- Applies a prefab's recorded terrain operations (Kit:terrainBall / Block / Cylinder / Wedge) in world space, and
-- clears a prefab's area back to open sea (air above, water to the seabed, sand below). Terrain is not part of the
-- prefab Model, so this is how islands are placed, rebuilt (admin "Reset prefab") and, later, cleaned up behind the
-- ship by the Phase 2B generator.
local TerrainStamp = {}

local terrain = workspace.Terrain
local OPS_PER_YIELD = 24

function TerrainStamp.apply(ops: { any }, origin: CFrame)
	for i, op in ops do
		local cf = origin * op.CFrame
		if op.Kind == "Ball" then
			terrain:FillBall(cf.Position, op.Radius, op.Material)
		elseif op.Kind == "Block" then
			terrain:FillBlock(cf, op.Size, op.Material)
		elseif op.Kind == "Cylinder" then
			terrain:FillCylinder(cf, op.Height, op.Radius, op.Material)
		elseif op.Kind == "Wedge" then
			terrain:FillWedge(cf, op.Size, op.Material)
		end
		if i % OPS_PER_YIELD == 0 then
			task.wait()
		end
	end
end

-- Open sea over a box (prefab-space centre and size, rotated with `origin`): air above the waterline, water down to
-- the seabed, a sand floor below it.
function TerrainStamp.clear(origin: CFrame, center: Vector3, size: Vector3, oceanDepth: number)
	local top = math.max(center.Y + size.Y / 2, 4) + 8
	local bottom = -oceanDepth - 8
	local cf = origin * CFrame.new(center.X, (top + bottom) / 2, center.Z)
	terrain:FillBlock(cf, Vector3.new(size.X, top - bottom, size.Z), Enum.Material.Air)
	task.wait()
	TerrainStamp.ocean(origin * CFrame.new(center.X, 0, center.Z), Vector2.new(size.X, size.Z), oceanDepth)
end

-- A water slab from the seabed to the surface with sand under it.
function TerrainStamp.ocean(cf: CFrame, size: Vector2, depth: number)
	terrain:FillBlock(cf * CFrame.new(0, -depth / 2, 0), Vector3.new(size.X, depth, size.Y), Enum.Material.Water)
	terrain:FillBlock(cf * CFrame.new(0, -depth - 4, 0), Vector3.new(size.X, 8, size.Y), Enum.Material.Sand)
end

-- Global terrain material colours. Biomes get their own ground by using materials nothing else uses (terrain colours
-- are global), e.g. Salt = crimson soil in the Blood Sea, Mud = Dagon's black ooze, Limestone = enchanted moss.
TerrainStamp.MaterialColors = {
	Grass = Color3.fromRGB(96, 116, 64),
	LeafyGrass = Color3.fromRGB(84, 104, 58),
	Sand = Color3.fromRGB(196, 178, 136),
	Rock = Color3.fromRGB(110, 106, 100),
	Ground = Color3.fromRGB(110, 92, 70),
	Basalt = Color3.fromRGB(46, 44, 46),
	CrackedLava = Color3.fromRGB(214, 92, 40),
	Asphalt = Color3.fromRGB(70, 66, 64), -- volcanic ash
	Snow = Color3.fromRGB(236, 240, 246),
	Glacier = Color3.fromRGB(170, 206, 226),
	Ice = Color3.fromRGB(190, 220, 236),
	Salt = Color3.fromRGB(116, 40, 38), -- Blood Sea crimson soil
	Sandstone = Color3.fromRGB(126, 62, 52), -- Blood Sea red rock
	Pavement = Color3.fromRGB(150, 158, 160), -- Ghost Sea bleached ground
	Limestone = Color3.fromRGB(96, 150, 140), -- Enchanted moss
	Mud = Color3.fromRGB(50, 54, 46), -- Dagon / Abyss black-green ooze (readable in shadow)
	Slate = Color3.fromRGB(70, 76, 74), -- drowned stone
	Cobblestone = Color3.fromRGB(104, 100, 94),
}

function TerrainStamp.applyMaterialColors()
	for name, color in TerrainStamp.MaterialColors do
		pcall(function()
			terrain:SetMaterialColor((Enum.Material :: any)[name], color)
		end)
	end
end

return TerrainStamp
