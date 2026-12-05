--!strict
-- Grabbing, carrying, rotating, dropping, lashing and unlashing physical items (Dead Rails' drag model, extended with
-- freeform lashing).
--
--   Desktop   hold LMB on an item to drag it (a quick click toggles: click again to drop) · R rotate · T change axis ·
--             wheel closer/farther · Z lash where it shows green / unlash the cargo you aim at
--   Touch     tap an item to grab it; the control stack shows Drop / Rotate / Axis / Lash buttons; aim the camera
--             centre at lashed cargo and tap Unlash
--   Gamepad   R2 grab/drop · X lash/unlash · Y rotate · L1 axis · D-pad up/down distance
--
-- Carrying: the server lends this client ownership of the item and its AlignPosition/AlignOrientation; we steer the
-- targets every frame. Aimed at the ship (deck, walls, roofs, other cargo) the item SNAPS flush to that surface and the
-- shared PlacementRules judge the pose: green outline = can lash here, red = not (the reason is shown). There are no
-- mounting points - any valid surface pose works, at any of the rotations R/T allow.
local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local ItemDefinitions = require(ReplicatedStorage.Shared.Items.ItemDefinitions)
local PlacementRules = require(ReplicatedStorage.Shared.Placement.PlacementRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Theme = require(script.Parent.Parent.UI.Theme)

local DragController = {}

type HUDApi = {
	setHints: (string, { any }?) -> (),
	tip: (string?) -> (),
	toast: (string, string?) -> (),
	isTouch: () -> boolean,
}

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local itemAction: RemoteFunction
local hud: HUDApi

local hover: Model? = nil
local holding: Model? = nil
local pending = false
local holdDist = Config.Interaction.HoldDistanceDefault
local holdRot = CFrame.new()
local axisIndex = 1
local AXES = { { Vector3.yAxis, "Spin" }, { Vector3.xAxis, "Tip" }, { Vector3.zAxis, "Roll" } }
local snap: { ship: Model, localCF: CFrame, valid: boolean, reason: string? }? = nil
local validateAt = 0
local mouseDownAt: number? = nil
local toggleMode = false

local highlight: Highlight
local label: BillboardGui
local labelTitle: TextLabel
local labelTags: TextLabel

local function characterParts(): (Model?, BasePart?, Humanoid?)
	local character = player.Character
	if not character then
		return nil, nil, nil
	end
	return character, character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChildOfClass("Humanoid")
end

local function itemFrom(instance: Instance?): Model?
	local node = instance
	while node and node ~= workspace do
		if node:IsA("Model") and node:GetAttribute("ItemId") then
			return node
		end
		node = node.Parent
	end
	return nil
end

local function defOf(item: Model): ItemDefinitions.ItemDefinition?
	return ItemDefinitions.get(item:GetAttribute("ItemId") :: string)
end

local function isAttached(item: Model): boolean
	return item:GetAttribute("Attached") == true
end

local function shipOf(instance: Instance): Model?
	for _, ship in CollectionService:GetTagged("Ship") do
		if instance:IsDescendantOf(ship) then
			return ship :: Model
		end
	end
	return nil
end

-- Screen point for aiming: the mouse on desktop (unless the mouse is locked), the screen centre otherwise.
local function aimRay(): Ray
	local vp = camera.ViewportSize
	local useCentre = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
		or hud.isTouch()
		or UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1
	local pos = if useCentre then Vector2.new(vp.X / 2, vp.Y / 2) else UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(pos.X, pos.Y)
end

local function excludeList(): { Instance }
	local list: { Instance } = {}
	local character = player.Character
	if character then
		table.insert(list, character)
	end
	if holding then
		table.insert(list, holding)
	end
	for _, ship in CollectionService:GetTagged("Ship") do
		local zones = ship:FindFirstChild("Zones")
		if zones then
			table.insert(list, zones)
		end
		local visual = ship:FindFirstChild("Visual")
		if visual then
			table.insert(list, visual)
		end
	end
	return list
end

local function cast(ray: Ray, distance: number): RaycastResult?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excludeList()
	params.IgnoreWater = true
	return workspace:Raycast(ray.Origin, ray.Direction * distance, params)
end

local function withinReach(position: Vector3): boolean
	local _, root = characterParts()
	return root ~= nil and (root.Position - position).Magnitude <= Config.Interaction.Reach
end

-- Highlight + hover label ---------------------------------------------------------------------------------------------
local function buildIndicators()
	highlight = Instance.new("Highlight")
	highlight.Name = "DragHighlight"
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = player:WaitForChild("PlayerGui")

	label = Instance.new("BillboardGui")
	label.Name = "ItemLabel"
	label.AlwaysOnTop = true
	label.Size = UDim2.new(0, 260, 0, 54)
	label.LightInfluence = 0
	label.Enabled = false
	label.Parent = player:WaitForChild("PlayerGui")
	labelTitle = Instance.new("TextLabel")
	labelTitle.BackgroundTransparency = 1
	labelTitle.Size = UDim2.new(1, 0, 0.58, 0)
	labelTitle.Font = Theme.Serif
	labelTitle.TextScaled = true
	labelTitle.TextColor3 = Theme.Text
	labelTitle.TextStrokeTransparency = 0.4
	labelTitle.Parent = label
	labelTags = Instance.new("TextLabel")
	labelTags.BackgroundTransparency = 1
	labelTags.Position = UDim2.new(0, 0, 0.6, 0)
	labelTags.Size = UDim2.new(1, 0, 0.4, 0)
	labelTags.Font = Theme.Sans
	labelTags.TextScaled = true
	labelTags.RichText = true
	labelTags.TextColor3 = Theme.TextDim
	labelTags.TextStrokeTransparency = 0.5
	labelTags.Parent = label
end

local function showLabel(item: Model?)
	if not item or not item.PrimaryPart then
		label.Enabled = false
		return
	end
	local def = defOf(item)
	if not def then
		label.Enabled = false
		return
	end
	label.Adornee = item.PrimaryPart
	label.StudsOffset = Vector3.new(0, def.Size.Y / 2 + 1.4, 0)
	labelTitle.Text = def.DisplayName
	local tags = ItemDefinitions.describe(def)
	if isAttached(item) then
		tags = '<font color="#EC9038">Lashed</font>  ·  ' .. tags
	end
	labelTags.Text = tags
	label.Enabled = true
end

-- Server requests ------------------------------------------------------------------------------------------------------
local function request(action: string, item: Model, ...: any): (boolean, string?)
	local ok, result, reason = pcall(itemAction.InvokeServer, itemAction, action, item, ...)
	if not ok then
		return false, nil
	end
	return result == true, reason
end

local function shipPoseOf(item: Model): (Model?, CFrame?)
	local root = item.PrimaryPart
	if not root then
		return nil, nil
	end
	local ship: Model? = if snap then snap.ship else nil
	if not ship then
		local hit = workspace:Raycast(root.Position, Vector3.new(0, -30, 0))
		ship = if hit then shipOf(hit.Instance) else nil
	end
	if ship and ship.PrimaryPart then
		return ship, ship.PrimaryPart.CFrame:ToObjectSpace(root.CFrame)
	end
	return nil, nil
end

local function stopHolding()
	holding = nil
	snap = nil
	toggleMode = false
	mouseDownAt = nil
	hud.setHints("Carry", nil)
	hud.tip(nil)
	ContextActionService:UnbindAction("DS_HoldDistance")
end

local function drop()
	local item = holding
	if not item then
		return
	end
	local ship, localCF = shipPoseOf(item)
	stopHolding()
	task.spawn(request, "Drop", item, ship, localCF)
end

local function bindDistance()
	ContextActionService:BindActionAtPriority("DS_HoldDistance", function(_, state, input)
		if state == Enum.UserInputState.Change and input.UserInputType == Enum.UserInputType.MouseWheel then
			holdDist = math.clamp(holdDist + input.Position.Z * 0.75, Config.Interaction.HoldDistanceMin, Config.Interaction.HoldDistanceMax)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
end

local function grab(item: Model)
	if pending or holding then
		return
	end
	local _, root, humanoid = characterParts()
	if not root or not humanoid or humanoid.Sit or humanoid.Health <= 0 then
		return
	end
	for _, ship in CollectionService:GetTagged("Ship") do
		if ship:GetAttribute("Captain") == player.UserId then
			hud.toast("Leave the helm first", "Warn")
			return
		end
	end
	if isAttached(item) then
		hud.toast("It's lashed down. Press Z to unlash it", "Warn")
		return
	end
	pending = true
	local ok, reason = request("Grab", item)
	pending = false
	if not ok then
		if reason then
			hud.toast(reason, "Bad")
		end
		return
	end
	holding = item
	hover = nil
	snap = nil
	local iroot = item.PrimaryPart :: BasePart
	local head = root.Position + Vector3.new(0, 1.5, 0)
	holdDist = math.clamp((iroot.Position - head).Magnitude, Config.Interaction.HoldDistanceMin, Config.Interaction.HoldDistanceMax)
	local _, camYaw, _ = camera.CFrame:ToOrientation()
	holdRot = CFrame.Angles(0, -camYaw, 0) * iroot.CFrame.Rotation
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		toggleMode = true -- the button was released before the server answered: the next click drops
	end
	bindDistance()
end

local function attachHeld()
	local item = holding
	if not item then
		return
	end
	if not snap then
		hud.toast("Aim at the ship's deck or walls to lash it there", "Warn")
		return
	end
	if not snap.valid then
		hud.toast(snap.reason or "Can't lash it there", "Bad")
		return
	end
	local ship, localCF = snap.ship, snap.localCF
	pending = true
	local ok, reason = request("Attach", item, ship, localCF)
	pending = false
	if ok then
		stopHolding()
		hud.toast("Lashed down", "Good")
	else
		hud.toast(reason or "Can't lash it there", "Bad")
	end
end

local function detachAimed()
	local item = hover
	if not item or not isAttached(item) then
		return
	end
	pending = true
	local ok, reason = request("Detach", item)
	pending = false
	if ok then
		hud.toast("Unlashed", "Info")
		grab(item) -- reposition flow: unlash straight into your hands
	elseif reason then
		hud.toast(reason, "Bad")
	end
end

local function rotate(sign: number)
	local axis = AXES[axisIndex][1]
	holdRot = CFrame.fromAxisAngle(axis, math.rad(Config.Interaction.RotateStep) * sign) * holdRot
end

local function cycleAxis()
	axisIndex = axisIndex % #AXES + 1
	hud.toast(`Rotate axis: {AXES[axisIndex][2]}`, "Info")
end

-- Per frame ---------------------------------------------------------------------------------------------------------------
local function updateHover()
	if holding then
		hover = nil
		return
	end
	local result = cast(aimRay(), 60)
	local item = if result then itemFrom(result.Instance) else nil
	if item and (not item.PrimaryPart or not withinReach(result.Position)) then
		item = nil
	end
	if item and item:GetAttribute("HeldBy") and item:GetAttribute("HeldBy") ~= player.UserId then
		item = nil
	end
	hover = item
end

local function snapTarget(item: Model, def: ItemDefinitions.ItemDefinition): (CFrame?, Model?)
	local result = cast(aimRay(), 40)
	if not result or not withinReach(result.Position) then
		return nil, nil
	end
	local ship = shipOf(result.Instance)
	if not ship or not ship.PrimaryPart then
		return nil, nil
	end
	local n = result.Normal
	local shipRot = ship.PrimaryPart.CFrame.Rotation
	local _, camYaw, _ = camera.CFrame:ToOrientation()
	local _, shipYaw, _ = shipRot:ToOrientation()
	local rel = math.round((camYaw - shipYaw) / math.rad(45)) * math.rad(45)
	local rot = shipRot * CFrame.Angles(0, rel, 0) * holdRot
	local offset = PlacementRules.halfExtentAlong(rot, def.Size, n) + 0.03
	local pos = result.Position + n * offset
	return CFrame.new(pos) * rot, ship
end

local function updateHolding(dt: number)
	local item = holding
	if not item then
		return
	end
	local iroot = item.PrimaryPart
	local _, root, humanoid = characterParts()
	local holdFolder = iroot and iroot:FindFirstChild("HoldConstraints")
	if not iroot or not root or not humanoid or humanoid.Health <= 0 or item:GetAttribute("HeldBy") ~= player.UserId or not holdFolder then
		stopHolding()
		return
	end
	local def = defOf(item) :: ItemDefinitions.ItemDefinition
	local ap = holdFolder:FindFirstChildOfClass("AlignPosition")
	local ao = holdFolder:FindFirstChildOfClass("AlignOrientation")
	if not ap or not ao then
		return
	end
	local target, ship = snapTarget(item, def)
	if target and ship then
		local localCF = (ship.PrimaryPart :: BasePart).CFrame:ToObjectSpace(target)
		local now = os.clock()
		if not snap or snap.ship ~= ship or now - validateAt > 0.08 or (snap.localCF.Position - localCF.Position).Magnitude > 0.05 then
			validateAt = now
			local valid, reason = PlacementRules.validate(ship, def.Size, localCF, { item })
			snap = { ship = ship, localCF = localCF, valid = valid, reason = reason }
		else
			snap.localCF = localCF
		end
		ap.Position = target.Position
		ao.CFrame = target.Rotation
	else
		snap = nil
		local head = root.Position + Vector3.new(0, 1.5, 0)
		local look = camera.CFrame.LookVector
		local pos = head + look * holdDist
		local _, camYaw, _ = camera.CFrame:ToOrientation()
		ap.Position = pos
		ao.CFrame = CFrame.Angles(0, camYaw, 0) * holdRot
	end
	-- Indicators
	highlight.Adornee = item
	highlight.Enabled = true
	if snap then
		highlight.OutlineColor = if snap.valid then Theme.Valid else Theme.Invalid
		if snap.valid then
			hud.tip(if hud.isTouch() then "Tap <b>Lash</b> to fix it here" else "Press <b>Z</b> to lash it here")
		else
			hud.tip(`<font color="#E45C50">{snap.reason or "Can't lash here"}</font>`)
		end
	else
		highlight.OutlineColor = Color3.new(1, 1, 1)
		hud.tip(nil)
	end
	showLabel(item)
	local touch = hud.isTouch()
	hud.setHints("Carry", {
		{ key = if touch then "" else "LMB", label = "Drop", action = drop },
		{ key = "R", label = "Rotate", action = function()
			rotate(1)
		end },
		{ key = "T", label = `Axis: {AXES[axisIndex][2]}`, action = cycleAxis },
		{ key = "Z", label = "Lash", action = attachHeld, highlight = snap ~= nil and snap.valid },
	})
	local _ = dt
end

local function updateIndicators()
	if holding then
		return
	end
	local item = hover
	if item then
		highlight.Adornee = item
		highlight.Enabled = true
		highlight.OutlineColor = if isAttached(item) then Theme.Lashed else Color3.new(1, 1, 1)
		showLabel(item)
		local touch = hud.isTouch()
		if isAttached(item) then
			hud.setHints("Aim", { { key = "Z", label = "Unlash", action = detachAimed } })
		else
			hud.setHints("Aim", { { key = if touch then "" else "LMB", label = "Drag", action = function()
				local target = hover
				if target then
					task.spawn(grab, target)
				end
			end } })
		end
	else
		highlight.Enabled = false
		label.Enabled = false
		hud.setHints("Aim", nil)
	end
end

-- Input ------------------------------------------------------------------------------------------------------------------
local function onInputBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	local t = input.UserInputType
	local k = input.KeyCode
	if t == Enum.UserInputType.MouseButton1 then
		if holding then
			if toggleMode then
				drop()
			end
		elseif hover then
			mouseDownAt = os.clock()
			task.spawn(grab, hover)
		end
	elseif k == Enum.KeyCode.R and holding then
		rotate(if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then -1 else 1)
	elseif k == Enum.KeyCode.T and holding then
		cycleAxis()
	elseif k == Enum.KeyCode.Z or k == Enum.KeyCode.ButtonX then
		if holding then
			task.spawn(attachHeld)
		elseif hover and isAttached(hover) then
			task.spawn(detachAimed)
		end
	elseif k == Enum.KeyCode.ButtonR2 then
		if holding then
			drop()
		elseif hover then
			task.spawn(grab, hover)
		end
	elseif k == Enum.KeyCode.ButtonY and holding then
		rotate(1)
	elseif k == Enum.KeyCode.ButtonL1 and holding then
		cycleAxis()
	elseif k == Enum.KeyCode.DPadUp and holding then
		holdDist = math.clamp(holdDist + 1, Config.Interaction.HoldDistanceMin, Config.Interaction.HoldDistanceMax)
	elseif k == Enum.KeyCode.DPadDown and holding then
		holdDist = math.clamp(holdDist - 1, Config.Interaction.HoldDistanceMin, Config.Interaction.HoldDistanceMax)
	end
end

local function onInputEnded(input: InputObject)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local downAt = mouseDownAt
		mouseDownAt = nil
		if downAt and os.clock() - downAt < 0.25 then
			toggleMode = true -- quick click: keep carrying until the next click
			return
		end
		if holding and not toggleMode then
			drop()
		end
	end
end

local function onTouchTap(positions: { Vector2 }, processed: boolean)
	if processed or holding or #positions == 0 then
		return
	end
	local p = positions[1]
	local ray = camera:ViewportPointToRay(p.X, p.Y)
	local result = cast(ray, 60)
	local item = if result then itemFrom(result.Instance) else nil
	if item and result and withinReach(result.Position) then
		if isAttached(item) then
			hover = item
			hud.toast("Lashed cargo: tap Unlash to free it", "Info")
		else
			task.spawn(grab, item)
		end
	end
end

function DragController.isHolding(): boolean
	return holding ~= nil
end

function DragController.start(hudApi: HUDApi)
	hud = hudApi
	itemAction = Remotes.get("ItemAction")
	buildIndicators()
	UserInputService.InputBegan:Connect(onInputBegan)
	UserInputService.InputEnded:Connect(onInputEnded)
	UserInputService.TouchTapInWorld:Connect(function(position, processed)
		onTouchTap({ position }, processed)
	end)
	player.CharacterAdded:Connect(function()
		if holding then
			stopHolding()
		end
	end)
	RunService.RenderStepped:Connect(function(dt)
		updateHover()
		updateHolding(dt)
		updateIndicators()
	end)
end

return DragController
