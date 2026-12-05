--!strict
-- Draws prefab development markers and bounds for admins (client-only adornments; nothing changes for other players).
-- Markers are invisible Attachments on each prefab's "Markers" part (tag PrefabMarkers); bounds come from the
-- prefab Model's BoundsCenter / BoundsSize attributes (tag Prefab). Groups:
--   Loot   = Loot, Fuel, Valuable          (yellow / orange / gold)
--   Enemy  = Enemy, Boss                   (red)
--   Other  = Merchant, Display, Dock, Board, Encounter, Sound, Interaction, Inspect (blue / green / violet)
local CollectionService = game:GetService("CollectionService")

local MarkerView = {}

local GROUP = {
	Loot = "Loot",
	Fuel = "Loot",
	Valuable = "Loot",
	Enemy = "Enemy",
	Boss = "Enemy",
}
local COLOR = {
	Loot = Color3.fromRGB(255, 220, 80),
	Fuel = Color3.fromRGB(255, 140, 50),
	Valuable = Color3.fromRGB(255, 240, 160),
	Enemy = Color3.fromRGB(240, 60, 60),
	Boss = Color3.fromRGB(200, 0, 120),
	Merchant = Color3.fromRGB(80, 220, 120),
	Display = Color3.fromRGB(120, 220, 160),
	Dock = Color3.fromRGB(80, 170, 255),
	Board = Color3.fromRGB(80, 170, 255),
	Encounter = Color3.fromRGB(190, 110, 255),
	Sound = Color3.fromRGB(160, 160, 255),
	Interaction = Color3.fromRGB(80, 255, 230),
}

local enabled = { Loot = false, Enemy = false, Other = false, Bounds = false }
local folder: Folder? = nil
local drawn: { [Instance]: { Instance } } = {}
local dirty = true

local function groupOf(kind: string): string
	return GROUP[kind] or "Other"
end

local function clear(key: Instance)
	for _, inst in drawn[key] or {} do
		inst:Destroy()
	end
	drawn[key] = nil
end

local function drawMarker(att: Attachment, holder: BasePart)
	local kind = (att:GetAttribute("MarkerType") :: string?) or att.Name
	if not enabled[groupOf(kind)] then
		return
	end
	local color = COLOR[kind] or Color3.new(1, 1, 1)
	local sphere = Instance.new("SphereHandleAdornment")
	sphere.Adornee = holder
	sphere.CFrame = att.CFrame
	sphere.Radius = if groupOf(kind) == "Enemy" then 1.1 else 0.8
	sphere.Color3 = color
	sphere.AlwaysOnTop = true
	sphere.ZIndex = 2
	sphere.Transparency = 0.15
	sphere.Parent = folder
	local bb = Instance.new("BillboardGui")
	bb.Adornee = att
	bb.Size = UDim2.fromOffset(120, 22)
	bb.StudsOffset = Vector3.new(0, 1.8, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 140
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.GothamBold
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.2
	local extra = att:GetAttribute("Kind") or att:GetAttribute("Group") or att:GetAttribute("Shop")
	t.Text = if extra then `{kind} · {extra}` else kind
	t.Parent = bb
	bb.Parent = folder
	return { sphere, bb }
end

local function drawPrefab(model: Model)
	local list = {}
	local holder = model:FindFirstChild("Markers") :: BasePart?
	if holder then
		for _, a in holder:GetChildren() do
			if a:IsA("Attachment") then
				local made = drawMarker(a, holder)
				if made then
					for _, m in made do
						table.insert(list, m)
					end
				end
			end
		end
		if enabled.Bounds then
			local center = model:GetAttribute("BoundsCenter") :: Vector3?
			local size = model:GetAttribute("BoundsSize") :: Vector3?
			if center and size then
				local box = Instance.new("Part")
				box.Name = "BoundsBox"
				box.Anchored = true
				box.CanCollide = false
				box.CanQuery = false
				box.CanTouch = false
				box.Transparency = 1
				box.Size = size
				box.CFrame = holder.CFrame * CFrame.new(center)
				box.Parent = folder
				local sel = Instance.new("SelectionBox")
				sel.Adornee = box
				sel.Color3 = Color3.fromRGB(255, 255, 255)
				sel.LineThickness = 0.35
				sel.SurfaceTransparency = 0.97
				sel.SurfaceColor3 = Color3.fromRGB(120, 200, 255)
				sel.Parent = box
				table.insert(list, box)
			end
		end
	end
	drawn[model] = list
end

local function redraw()
	for key in drawn do
		clear(key)
	end
	local any = enabled.Loot or enabled.Enemy or enabled.Other or enabled.Bounds
	if not any then
		return
	end
	for _, m in CollectionService:GetTagged("Prefab") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			drawPrefab(m)
		end
	end
end

function MarkerView.set(group: string, on: boolean)
	enabled[group] = on
	dirty = true
end

function MarkerView.get(group: string): boolean
	return enabled[group] == true
end

-- Counts of markers per group over the prefabs currently in Workspace (shown in the admin menu).
function MarkerView.counts(): { [string]: number }
	local c = { Loot = 0, Enemy = 0, Other = 0 }
	for _, m in CollectionService:GetTagged("Prefab") do
		if m:IsA("Model") and m:IsDescendantOf(workspace) then
			local holder = m:FindFirstChild("Markers")
			if holder then
				for _, a in holder:GetChildren() do
					if a:IsA("Attachment") then
						local g = groupOf((a:GetAttribute("MarkerType") :: string?) or a.Name)
						c[g] += 1
					end
				end
			end
		end
	end
	return c
end

function MarkerView.start()
	local f = Instance.new("Folder")
	f.Name = "AdminMarkers"
	f.Parent = workspace.CurrentCamera
	folder = f
	-- prefabs stream in and out of Workspace: redraw when that happens (and when toggles change)
	CollectionService:GetInstanceAddedSignal("Prefab"):Connect(function()
		dirty = true
	end)
	CollectionService:GetInstanceRemovedSignal("Prefab"):Connect(function()
		dirty = true
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if dirty then
				dirty = false
				redraw()
			end
		end
	end)
end

return MarkerView
