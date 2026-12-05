--!strict
-- Grabbing, carrying, rotating, dropping, lashing and unlashing physical items, modelled on Dead Rails' drag.
--
--   Desktop   hold LMB on an item and drag it: it hangs from the point you clicked and follows the cursor through the
--             air (lift it, carry it, swing it over the rail); release LMB to drop it, keeping a little momentum.
--             R rotate (tap = 45° step, hold = turn smoothly) · T change axis · wheel closer/farther ·
--             Z lash it where it rests (or just above a surface: it settles down onto it) / unlash the cargo you aim at
--   Touch     tap an item to pick it up; it follows the centre dot (first person) until you tap Drop. Rotate / Axis /
--             Lash buttons appear in the control stack while carrying; aim the dot at lashed cargo and tap Unlash
--   Gamepad   R2 grab/drop (screen centre) · X lash/unlash · Y rotate · L1 axis · D-pad up/down distance
--
-- Feel: the server lends this client ownership of the item; every frame we write a velocity servo
-- (ship velocity + error × gain, capped) and an orientation target. Gains fall with mass, so a crate snaps after the
-- cursor and a deck gun swings behind it. The hold target is the point on the cursor ray at the distance you grabbed
-- it from, kept within reach of the character; on a ship the hold is in the hull's frame, so carried cargo keeps pace
-- with the deck and turns with the ship.
--
-- Lashing is freeform (no mounting points): the item's actual resting pose, or that pose settled straight down onto
-- the surface below, is judged by the shared PlacementRules. Green outline = Z lashes it there; red = why not.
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
local PlatformController = require(script.Parent.Parent.Player.PlatformController)

local DragController = {}

type HUDApi = {
	setHints: (string, { any }?) -> (),
	tip: (string?) -> (),
	toast: (string, string?) -> (),
	isTouch: () -> boolean,
	setCrosshair: (boolean) -> (),
}

type Lash = { ship: Model, localCF: CFrame, valid: boolean, reason: string?, settled: boolean }

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local itemAction: RemoteFunction
local hud: HUDApi

-- Tuning ----------------------------------------------------------------------------------------------------------------
local MAX_REL_SPEED = 42 -- studs/s the held item may move relative to its frame (ship or world)
local MIN_FROM_HEAD = 2.6 -- the item never comes closer to your head than this
local ROTATE_RATE = math.rad(160) -- held R
local TAP_TIME = 0.18 -- an R press shorter than this is a 45° step
local SNAG_DISTANCE = 9 -- caught on something this far from where you're pulling it ...
local SNAG_TIME = 0.6 -- ... for this long: it slips out of your hands
local SETTLE_DEPTH = 1.6 -- Z settles an item down onto a surface up to this far below it
local LASH_CHECK = 0.1 -- seconds between lash validations

local function gainFor(mass: number): number
	return math.clamp(15 - mass * 0.04, 8, 14)
end

-- State -------------------------------------------------------------------------------------------------------------------
local hover: Model? = nil
local hoverPoint: Vector3? = nil
local holding: Model? = nil
local pending = false
local releaseWhenGranted = false
local grabLocal = Vector3.zero -- grabbed point, in the item root's space
local camDist = 8 -- distance from the camera to the hold point along the aim ray
local holdRot = CFrame.identity -- item rotation relative to the reference frame
local refShip: Model? = nil -- reference frame for the hold (the ship you're on), or nil = world
local axisIndex = 1
local AXES = { "Spin", "Tip", "Roll" }
local rDownAt: number? = nil
local rSign = 1
local touchHoldRotate = false
local dragTouch: InputObject? = nil
local snagTime = 0
local lash: Lash? = nil
local lashCheckAt = 0

local highlight: Highlight
local label: BillboardGui
local labelTitle: TextLabel
local labelTags: TextLabel
local ghost: Part
local ghostBox: SelectionBox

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

local function shipContaining(position: Vector3): Model?
	for _, ship in CollectionService:GetTagged("Ship") do
		local sp = PlacementRules.shipParts(ship :: Model)
		if sp then
			local half = sp.layout.BoundsSize / 2 + Vector3.new(2, 2, 2)
			local l = sp.root.CFrame:PointToObjectSpace(position) - sp.layout.BoundsCenter
			if math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z then
				return ship :: Model
			end
		end
	end
	return nil
end

local function shipRoot(ship: Model?): BasePart?
	return if ship then ship.PrimaryPart else nil
end

-- Screen point for aiming: the dragging finger, else the mouse (unless locked), else the screen centre.
local function aimRay(): Ray
	local vp = camera.ViewportSize
	if dragTouch then
		local p = dragTouch.Position
		return camera:ViewportPointToRay(p.X, p.Y)
	end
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
		for _, name in { "Zones", "Visual" } do
			local f = ship:FindFirstChild(name)
			if f then
				table.insert(list, f)
			end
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

local function refRotation(): CFrame
	local r = shipRoot(refShip)
	return if r then r.CFrame.Rotation else CFrame.identity
end

-- Indicators ----------------------------------------------------------------------------------------------------------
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

	-- Where Z will lash a held item that first settles down onto the surface below it.
	ghost = Instance.new("Part")
	ghost.Name = "LashGhost"
	ghost.Anchored = true
	ghost.CanCollide = false
	ghost.CanQuery = false
	ghost.CanTouch = false
	ghost.CastShadow = false
	ghost.Transparency = 1
	ghost.Parent = camera
	ghostBox = Instance.new("SelectionBox")
	ghostBox.Adornee = ghost
	ghostBox.LineThickness = 0.05
	ghostBox.SurfaceTransparency = 0.82
	ghostBox.Visible = false
	ghostBox.Parent = ghost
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

local function stopHolding()
	holding = nil
	lash = nil
	refShip = nil
	rDownAt = nil
	touchHoldRotate = false
	dragTouch = nil
	snagTime = 0
	releaseWhenGranted = false
	ghostBox.Visible = false
	hud.setHints("Carry", nil)
	hud.tip(nil)
	ContextActionService:UnbindAction("DS_HoldDistance")
end

local function drop()
	local item = holding
	if not item then
		return
	end
	local iroot = item.PrimaryPart
	local ship = if iroot then (shipContaining(iroot.Position) or refShip) else nil
	local sroot = shipRoot(ship)
	stopHolding()
	if iroot and ship and sroot then
		local localCF = sroot.CFrame:ToObjectSpace(iroot.CFrame)
		local rel = sroot.CFrame:VectorToObjectSpace(iroot.AssemblyLinearVelocity - sroot:GetVelocityAtPosition(iroot.Position))
		task.spawn(request, "Drop", item, ship, localCF, rel)
	else
		task.spawn(request, "Drop", item)
	end
end

local function bindDistance()
	ContextActionService:BindActionAtPriority("DS_HoldDistance", function(_, state, input)
		if state == Enum.UserInputState.Change and input.UserInputType == Enum.UserInputType.MouseWheel then
			camDist = math.clamp(camDist + input.Position.Z * 1.2, 2, 60)
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
end

local function grab(item: Model, point: Vector3?, touch: InputObject?)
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
		hud.toast(if hud.isTouch() then "It's lashed down. Tap Unlash to free it" else "It's lashed down. Press Z to unlash it", "Warn")
		return
	end
	local iroot = item.PrimaryPart
	if not iroot then
		return
	end
	pending = true
	releaseWhenGranted = false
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
	lash = nil
	dragTouch = touch
	snagTime = 0
	-- Hang the item from the point that was clicked (clamped inside its box), at the distance it was clicked from.
	local def = defOf(item)
	local half = if def then def.Size / 2 else iroot.Size / 2
	local p = point or iroot.Position
	local l = iroot.CFrame:PointToObjectSpace(p)
	grabLocal = Vector3.new(math.clamp(l.X, -half.X, half.X), math.clamp(l.Y, -half.Y, half.Y), math.clamp(l.Z, -half.Z, half.Z))
	camDist = math.clamp((iroot.CFrame:PointToWorldSpace(grabLocal) - camera.CFrame.Position).Magnitude, 2, 60)
	refShip = PlatformController.currentShip() or shipContaining(iroot.Position)
	holdRot = refRotation():Inverse() * iroot.CFrame.Rotation
	bindDistance()
	if releaseWhenGranted or (touch and touch.UserInputState == Enum.UserInputState.End) then
		-- The button came up while the server was answering: a click is a pick-up-and-drop, nothing more.
		drop()
	end
end

local function settleDown(ship: Model, size: Vector3, localCF: CFrame, item: Model): CFrame?
	local sp = PlacementRules.shipParts(ship)
	if not sp then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { sp.colliders, sp.attached }
	local world = sp.root.CFrame * localCF
	local shrink = Vector3.new(0.06, 0.06, 0.06)
	local hit = workspace:Blockcast(world, size - shrink, -sp.root.CFrame.UpVector * SETTLE_DEPTH, params)
	if not hit or hit.Instance:IsDescendantOf(item) then
		return nil
	end
	return CFrame.new(0, -(hit.Distance - 0.03), 0) * localCF
end

local function updateLash(item: Model, def: ItemDefinitions.ItemDefinition)
	local now = os.clock()
	if now - lashCheckAt < LASH_CHECK then
		return
	end
	lashCheckAt = now
	local iroot = item.PrimaryPart :: BasePart
	local ship = shipContaining(iroot.Position)
	local sroot = shipRoot(ship)
	if not ship or not sroot or not def.Attachable then
		lash = nil
		return
	end
	local here = sroot.CFrame:ToObjectSpace(iroot.CFrame)
	local ok, reason = PlacementRules.validate(ship, def.Size, here, { item })
	if ok then
		lash = { ship = ship, localCF = here, valid = true, reason = nil, settled = false }
		return
	end
	if reason == "It must rest against the ship" then
		local settled = settleDown(ship, def.Size, here, item)
		if not settled then
			lash = nil -- up in the air: nothing to say
			return
		end
		local ok2, reason2 = PlacementRules.validate(ship, def.Size, settled, { item })
		lash = { ship = ship, localCF = settled, valid = ok2, reason = reason2, settled = true }
		return
	end
	lash = { ship = ship, localCF = here, valid = false, reason = reason, settled = false }
end

local function attachHeld()
	local item = holding
	if not item then
		return
	end
	local def = defOf(item)
	if def then
		lashCheckAt = 0
		updateLash(item, def)
	end
	local l = lash
	if not l then
		hud.toast("Set it on the deck, against a wall or on other cargo to lash it", "Warn")
		return
	end
	if not l.valid then
		hud.toast(l.reason or "Can't lash it there", "Bad")
		return
	end
	pending = true
	local ok, reason = request("Attach", item, l.ship, l.localCF)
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
	local point = hoverPoint
	pending = true
	local ok, reason = request("Detach", item)
	pending = false
	if ok then
		hud.toast("Unlashed", "Info")
		grab(item, point) -- reposition flow: unlash straight into your hands (click or Drop to let go)
	elseif reason then
		hud.toast(reason, "Bad")
	end
end

-- Rotation about Spin (the frame's up), Tip (camera right) or Roll (camera forward), in the reference frame.
local function rotate(angle: number)
	local axisWorld: Vector3
	local name = AXES[axisIndex]
	local up = refRotation().UpVector
	if name == "Spin" then
		axisWorld = up
	elseif name == "Tip" then
		axisWorld = camera.CFrame.RightVector
	else
		local look = camera.CFrame.LookVector
		axisWorld = (look - up * look:Dot(up))
		axisWorld = if axisWorld.Magnitude > 0.05 then axisWorld.Unit else camera.CFrame.UpVector
	end
	local axisLocal = refRotation():VectorToObjectSpace(axisWorld)
	holdRot = CFrame.fromAxisAngle(axisLocal, angle) * holdRot
end

local function cycleAxis()
	axisIndex = axisIndex % #AXES + 1
end

-- Per frame -------------------------------------------------------------------------------------------------------------
local function updateHover()
	if holding then
		hover = nil
		return
	end
	local result = cast(aimRay(), 60)
	local item = if result then itemFrom(result.Instance) else nil
	if item and result and (not item.PrimaryPart or not withinReach(result.Position)) then
		item = nil
	end
	if item and item:GetAttribute("HeldBy") and item:GetAttribute("HeldBy") ~= player.UserId then
		item = nil
	end
	hover = item
	hoverPoint = if item and result then result.Position else nil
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
	local lv = holdFolder:FindFirstChildOfClass("LinearVelocity")
	local ao = holdFolder:FindFirstChildOfClass("AlignOrientation")
	if not lv or not ao then
		return
	end

	-- Reference frame: the ship you're on. Switching frames (stepping onto the dock) keeps the item's world rotation.
	local current = PlatformController.currentShip()
	if current ~= refShip then
		local before = refRotation()
		refShip = current
		holdRot = refRotation():Inverse() * before * holdRot
	end

	-- Rotation input: held R turns smoothly (a tap is handled on release).
	if rDownAt and os.clock() - rDownAt > TAP_TIME then
		rotate(rSign * ROTATE_RATE * dt)
	elseif touchHoldRotate then
		rotate(ROTATE_RATE * dt)
	end

	-- Hold point: on the aim ray at the grab distance, kept within reach of your head and out of your face.
	local ray = aimRay()
	local point = ray.Origin + ray.Direction * camDist
	local head = root.Position + Vector3.new(0, 1.5, 0)
	local off = point - head
	local maxR = Config.Interaction.HoldDistanceMax
	if off.Magnitude > maxR then
		point = head + off.Unit * maxR
	elseif off.Magnitude < MIN_FROM_HEAD then
		point = head + (if off.Magnitude > 0.01 then off.Unit else camera.CFrame.LookVector) * MIN_FROM_HEAD
	end
	local rot = refRotation() * holdRot
	local center = (CFrame.new(point) * rot * CFrame.new(-grabLocal)).Position

	-- Velocity servo: frame velocity + error × gain (capped). No lag behind a moving deck, critically smooth.
	local sroot = shipRoot(refShip)
	local base = if sroot then sroot:GetVelocityAtPosition(iroot.Position) else Vector3.zero
	local err = center - iroot.Position
	local v = err * gainFor(iroot.AssemblyMass)
	if v.Magnitude > MAX_REL_SPEED then
		v = v.Unit * MAX_REL_SPEED
	end
	lv.VectorVelocity = base + v
	ao.CFrame = rot

	-- Snagged on something (pulled through a wall): it slips out of your hands.
	if err.Magnitude > SNAG_DISTANCE then
		snagTime += dt
		if snagTime > SNAG_TIME then
			drop()
			hud.toast("It slipped out of your hands", "Warn")
			return
		end
	else
		snagTime = 0
	end

	-- Lash preview
	updateLash(item, def)
	highlight.Adornee = item
	highlight.Enabled = true
	local l = lash
	if l then
		highlight.OutlineColor = if l.valid then Theme.Valid else Theme.Invalid
		local sp = shipRoot(l.ship)
		if l.settled and sp then
			ghost.Size = def.Size
			ghost.CFrame = sp.CFrame * l.localCF
			ghostBox.Color3 = if l.valid then Theme.Valid else Theme.Invalid
			ghostBox.SurfaceColor3 = ghostBox.Color3
			ghostBox.Visible = true
		else
			ghostBox.Visible = false
		end
		if l.valid then
			hud.tip(if hud.isTouch() then "Tap <b>Lash</b> to lash it here" else "Press <b>Z</b> to lash it here")
		else
			hud.tip(`<font color="#E45C50">{l.reason or "Can't lash here"}</font>`)
		end
	else
		highlight.OutlineColor = Color3.new(1, 1, 1)
		ghostBox.Visible = false
		hud.tip(nil)
	end
	showLabel(item)
	local touch = hud.isTouch()
	hud.setHints("Carry", {
		{ key = if touch then "" else "LMB", label = "Drop", action = drop },
		{ key = "R", label = "Rotate", holdAction = function(down: boolean)
			touchHoldRotate = down
		end },
		{ key = "T", label = `Axis: {AXES[axisIndex]}`, action = cycleAxis },
		{ key = if touch then "" else "Wheel", label = "Closer / farther" },
		{ key = "Z", label = "Lash", action = function()
			task.spawn(attachHeld)
		end, highlight = l ~= nil and l.valid },
	})
end

local function updateIndicators()
	hud.setCrosshair(holding ~= nil or hover ~= nil)
	if holding then
		hud.setHints("Aim", nil)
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
			hud.setHints("Aim", { { key = "Z", label = "Unlash", action = function()
				task.spawn(detachAimed)
			end } })
		else
			hud.setHints("Aim", { { key = if touch then "" else "LMB", label = if touch then "Drag" else "Hold to drag", action = function()
				local target = hover
				if target then
					task.spawn(grab, target, hoverPoint)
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
		if not holding and hover then
			task.spawn(grab, hover, hoverPoint)
		end
	elseif t == Enum.UserInputType.Touch then
		if not holding and not pending then
			local p = input.Position
			local result = cast(camera:ViewportPointToRay(p.X, p.Y), 60)
			local item = if result then itemFrom(result.Instance) else nil
			if item and result and withinReach(result.Position) and not isAttached(item) then
				-- First person: the camera turns with the finger, so the item follows the centre dot, not the finger.
				task.spawn(grab, item, result.Position, nil)
			end
		end
	elseif k == Enum.KeyCode.R and holding then
		rDownAt = os.clock()
		rSign = if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then -1 else 1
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
			task.spawn(grab, hover, hoverPoint)
		end
	elseif k == Enum.KeyCode.ButtonY and holding then
		rotate(math.rad(Config.Interaction.RotateStep))
	elseif k == Enum.KeyCode.ButtonL1 and holding then
		cycleAxis()
	elseif k == Enum.KeyCode.DPadUp and holding then
		camDist = math.clamp(camDist + 1, 2, 60)
	elseif k == Enum.KeyCode.DPadDown and holding then
		camDist = math.clamp(camDist - 1, 2, 60)
	end
end

local function onInputEnded(input: InputObject)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 then
		if pending then
			releaseWhenGranted = true
		elseif holding and not dragTouch then
			drop()
		end
	elseif t == Enum.UserInputType.Touch then
		if dragTouch == input then
			if holding then
				drop()
			end
			dragTouch = nil
		end
	elseif input.KeyCode == Enum.KeyCode.R and rDownAt then
		if os.clock() - rDownAt <= TAP_TIME then
			rotate(rSign * math.rad(Config.Interaction.RotateStep))
		end
		rDownAt = nil
	end
end

-- Touch: aim the screen centre at lashed cargo and tap it to show Unlash.
local function onTouchTap(positions: { Vector2 }, processed: boolean)
	if processed or holding or #positions == 0 then
		return
	end
	local p = positions[1]
	local result = cast(camera:ViewportPointToRay(p.X, p.Y), 60)
	local item = if result then itemFrom(result.Instance) else nil
	if item and result and withinReach(result.Position) and isAttached(item) then
		hover = item
		hoverPoint = result.Position
		hud.toast("Lashed cargo: tap Unlash to free it", "Info")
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
	-- After the camera has moved this frame, so the hold point follows the cursor exactly.
	RunService:BindToRenderStep("DS_Drag", Enum.RenderPriority.Camera.Value + 1, function(dt)
		updateHover()
		updateHolding(dt)
		updateIndicators()
	end)
end

return DragController
