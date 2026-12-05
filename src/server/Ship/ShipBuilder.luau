--!strict
-- Assembles a ship Model from its generated Layout (tools/blender/build_<ship>.py). The result is ONE unanchored
-- physics assembly: every collider is welded to Root, which carries the control constraints (ShipService).
--
--   Ship (Model)                attributes ShipId, ShipName; tag "Ship"; PrimaryPart = Root
--     Root                      assembly root at the hull origin (waterline, amidships); anchors are Attachments here
--     Colliders/                simple boxes / wedge / cylinder / trusses / seat (visible only as a fallback)
--     Zones/                    no-placement volumes (CanCollide false, CanQuery true)
--     Attached/                 lashed item models (welded to Root by ItemService)
-- Clients add Visual/ (Blender meshes) locally; the server never builds visuals.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)

local ShipBuilder = {}

local ZONE_LABELS = {
	Helm = "helm",
	WheelhouseDoorPort = "wheelhouse door",
	WheelhouseDoorStarboard = "wheelhouse door",
	FurnaceMouth = "furnace mouth",
	Stair = "stairs",
	StairFoot = "stairs",
	StairHead = "stairs",
}

local function weld(root: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Name = "HullWeld"
	w.Part0 = root
	w.Part1 = part
	w.Parent = part
end

local function prompt(parent: Instance, name: string, action: string, object: string, hold: number, distance: number): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = distance
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.Style = Enum.ProximityPromptStyle.Custom -- drawn by the client HUD in the game's own style
	p.Parent = parent
	return p
end

function ShipBuilder.build(def: ShipDefinitions.ShipDefinition, cframe: CFrame, shipName: string): Model
	local layout = def.Layout
	local model = Instance.new("Model")
	model.Name = shipName
	model:SetAttribute("ShipId", def.Id)
	model:SetAttribute("ShipName", shipName)

	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(8, 4, 24)
	root.CFrame = cframe
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.RootPriority = 127
	root.CustomPhysicalProperties = PhysicalProperties.new(def.RootDensity, 0.3, 0, 1, 1)
	root.Parent = model
	model.PrimaryPart = root

	local colliders = Instance.new("Folder")
	colliders.Name = "Colliders"
	colliders.Parent = model
	for _, c in layout.Colliders do
		local part: BasePart = Instance.new(c.Class) :: any
		part.Name = c.Name
		part.Size = c.Size
		part.CFrame = cframe * c.CFrame
		part.Material = (Enum.Material :: any)[c.Material] or Enum.Material.SmoothPlastic
		part.Color = c.Color
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CollisionGroup = Config.CollisionGroups.Ship
		-- density 1 = neutral in terrain water, so the sea neither lifts nor sinks the hull: ShipService owns height
		part.CustomPhysicalProperties = PhysicalProperties.new(1, 0.6, 0.1, 1, 1)
		part:SetAttribute("Role", c.Role)
		if c.Shape == "Cylinder" and part:IsA("Part") then
			part.Shape = Enum.PartType.Cylinder
		end
		if c.Class == "TrussPart" then
			part.Transparency = 1
		elseif c.Class == "Seat" then
			part.Transparency = 1
			part.CanTouch = false -- only the helm prompt seats a captain; walking past never sits you down
		end
		part.Parent = colliders
		weld(root, part)
	end

	local zones = Instance.new("Folder")
	zones.Name = "Zones"
	zones.Parent = model
	for _, z in layout.NoPlaceZones do
		local part = Instance.new("Part")
		part.Name = z.Name
		part.Size = z.Size
		part.CFrame = cframe * z.CFrame
		part.Transparency = 1
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.Massless = true
		part:SetAttribute("ZoneLabel", ZONE_LABELS[z.Name] or (if string.find(z.Name, "Ladder") then "ladder" else z.Name))
		part.Parent = zones
		weld(root, part)
	end

	local attached = Instance.new("Folder")
	attached.Name = "Attached"
	attached.Parent = model

	for name, cf in layout.Anchors do
		local a = Instance.new("Attachment")
		a.Name = name
		a.CFrame = cf
		a.Parent = root
	end

	-- Prompts (styled by the client). Helm: take the wheel. Ladders: climb-aboard fallback for swimmers.
	local helm = root:FindFirstChild("HelmPrompt") :: Attachment
	prompt(helm, "HelmPrompt", "Take the Helm", def.DisplayName, 0, 7)
	for name in layout.Anchors do
		local ladder = string.match(name, "^(Ladder%a+%d)Base$")
		if ladder then
			local p = prompt(root:FindFirstChild(name) :: Attachment, "ClimbPrompt", "Climb Aboard", "Ladder", 0.25, 9)
			p:SetAttribute("Ladder", ladder)
		end
	end

	return model
end

return ShipBuilder
