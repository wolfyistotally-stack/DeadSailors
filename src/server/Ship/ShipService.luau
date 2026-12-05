--!strict
-- Authoritative ship movement.
--
-- Model (adapted from Boat Rivals' BoatService: speed integrated toward a throttle target with accel limits, yaw from
-- steer x turn rate, input validated / rate limited / timed out) - but the hull is a real PHYSICS ASSEMBLY instead of
-- Boat Rivals' anchored PivotTo boat, because players live on this deck:
--   * the server owns the assembly (SetNetworkOwner(nil)) and WRITES ITS HORIZONTAL VELOCITY every PreSimulation (the
--     integrated speed along the heading); a vertical-line LinearVelocity holds the waterline and an AlignOrientation
--     holds the integrated heading
--     (+ cosmetic heel, pitch and swell). (A LinearVelocity constraint was tried first: in this assembly it often
--     failed to move the hull from rest at all, while a direct velocity write always tracks - docs/DEVELOPMENT_LOG.md);
--   * because the hull genuinely moves with velocity, Roblox's humanoids inherit the deck's motion (linear and
--     angular) for every passenger, loose cargo rides on friction, and clients see the hull through normal, smooth
--     physics interpolation;
--   * collisions are physical: an island stops the ship, and the integrated speed follows the measured speed.
--
-- Helm rules: one captain per ship, taken with the helm prompt. The captain STANDS at the wheel (not seated: a seat weld
-- would make the character part of the hull assembly, and in Studio that measurably stalls the server-owned drive) with
-- walking locked; jumping, walking away, dying or leaving the game releases the helm. Only the captain's input counts.
-- When the captain leaves, the telegraph returns to STOP and the hull coasts down on water drag
-- (Handling.CoastDeceleration) - no freeze, no autopilot.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)
local ShipBuilder = require(script.Parent.ShipBuilder)

local ShipService = {}

local INPUT_TIMEOUT = 0.6 -- seconds of silence before the captain's rudder input is treated as released
local MAX_INPUTS_PER_SECOND = 40
-- Height hold: a LinearVelocity on the vertical line only. It is a constraint, solved together with contacts, so loose
-- cargo keeps its friction (writing the vertical velocity every frame made the deck "buzz" and cargo slid - measured).
local VERTICAL_GAIN = 3 -- studs/s of correction per stud of height error
local ATTRIBUTE_RATE = 1 / 12
local HORN_COOLDOWN = 1.6
local HELM_LEASH = 6 -- studs (hull space) a captain may drift from the helm before losing it

export type ShipState = {
	model: Model,
	root: BasePart,
	def: ShipDefinitions.ShipDefinition,
	helmPrompt: ProximityPrompt,
	heightHold: LinearVelocity,
	align: AlignOrientation,
	captain: Player?,
	captainSpeed: number,
	telegraph: number,
	engine: number,
	rudder: number,
	steerInput: number,
	inputAt: number,
	inputWindow: number,
	inputCount: number,
	speed: number,
	yaw: number,
	roll: number,
	pitch: number,
	prevSpeed: number,
	accel: number,
	blockedFor: number,
	attrAt: number,
	ownerCheckAt: number,
	hornAt: number,
	boundaryWarnAt: number,
	debug: { telegraph: number, steer: number, untilTime: number }?,
	sent: { [string]: any },
}

local ships: { [Model]: ShipState } = {}
local isStudio = RunService:IsStudio()
local shipFolder: Folder? = nil
local notify: RemoteEvent? = nil
local shipFx: RemoteEvent? = nil

local function moveToward(current: number, target: number, maxDelta: number): number
	if math.abs(target - current) <= maxDelta then
		return target
	end
	return current + math.sign(target - current) * maxDelta
end

local function isNumber(v: unknown): boolean
	return typeof(v) == "number" and v == v and math.abs(v :: number) ~= math.huge
end

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function tell(player: Player, text: string, kind: string?)
	if notify then
		notify:FireClient(player, text, kind)
	end
end

local function setAttr(state: ShipState, name: string, value: any)
	if state.sent[name] ~= value then
		state.sent[name] = value
		state.model:SetAttribute(name, value)
	end
end

local function humanoidOf(player: Player?): (Humanoid?, BasePart?)
	local character = player and player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and humanoid.Health > 0 and root then
		return humanoid, root
	end
	return nil, nil
end

local function setCaptain(state: ShipState, captain: Player?)
	if state.captain == captain then
		return
	end
	local previous = state.captain
	state.captain = captain
	state.steerInput = 0
	if previous then
		local humanoid = humanoidOf(previous)
		if humanoid then
			humanoid.WalkSpeed = state.captainSpeed
		end
	end
	if captain == nil then
		-- Leaving the helm stops the engine; the hull coasts to a halt on its own.
		state.telegraph = ShipDefinitions.TelegraphStopIndex
		if previous then
			tell(previous, "You left the helm. The engine is stopping.", "Info")
		end
	else
		local humanoid, croot = humanoidOf(captain)
		if humanoid and croot then
			state.captainSpeed = if humanoid.WalkSpeed > 0 then humanoid.WalkSpeed else 16
			humanoid.WalkSpeed = 0
			-- Stand them at the wheel, facing the bow, moving with the deck.
			local stand = state.root.CFrame * state.def.Layout.Anchors.HelmStand
			local look = state.root.CFrame.LookVector
			captain.Character:PivotTo(CFrame.lookAt(stand.Position, stand.Position + Vector3.new(look.X, 0, look.Z)))
			croot.AssemblyLinearVelocity = state.root:GetVelocityAtPosition(stand.Position)
		end
		tell(captain, "You have the helm.", "Info")
	end
	state.helmPrompt.Enabled = captain == nil
	setAttr(state, "Captain", if captain then captain.UserId else 0)
	setAttr(state, "Telegraph", state.telegraph)
end

local function onHelmPrompt(state: ShipState, player: Player)
	local humanoid, root = humanoidOf(player)
	if not humanoid or not root then
		return
	end
	if state.captain then
		tell(player, "Someone already has the helm.", "Warn")
		return
	end
	for _, other in ships do
		if other.captain == player then
			return
		end
	end
	local helmLocal = state.def.Layout.Anchors.HelmPrompt.Position
	if (state.root.CFrame:PointToObjectSpace(root.Position) - helmLocal).Magnitude > 10 + Config.Interaction.ServerReachSlack then
		return
	end
	setCaptain(state, player)
end

-- The captain keeps the helm while alive, in the game and at the wheel (hull-space leash).
local function checkCaptain(state: ShipState)
	local captain = state.captain
	if not captain then
		return
	end
	local _, root = humanoidOf(captain)
	if captain.Parent ~= Players or not root then
		setCaptain(state, nil)
		return
	end
	local standLocal = state.def.Layout.Anchors.HelmStand.Position
	local offset = state.root.CFrame:PointToObjectSpace(root.Position) - standLocal
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > HELM_LEASH or math.abs(offset.Y) > HELM_LEASH then
		setCaptain(state, nil)
	end
end

-- One physics step -------------------------------------------------------------------------------------------------
local function stepShip(state: ShipState, dt: number, now: number)
	local h = state.def.Handling
	local root = state.root
	checkCaptain(state)

	-- Inputs: the captain's rudder (timed out if silent), or a Studio test drive.
	local steer = 0
	if state.captain and now - state.inputAt < INPUT_TIMEOUT then
		steer = state.steerInput
	end
	-- Studio test drive: attributes DebugTelegraph / DebugSteer / DebugUntil (server time) on the ship model. Attributes,
	-- not a module call, because test code run through Studio tools gets its own copy of this module.
	if isStudio then
		local untilTime = state.model:GetAttribute("DebugUntil") :: number?
		if untilTime and workspace:GetServerTimeNow() < untilTime then
			state.telegraph = math.clamp(math.floor((state.model:GetAttribute("DebugTelegraph") :: number?) or state.telegraph), 1, #ShipDefinitions.Telegraph)
			steer = math.clamp((state.model:GetAttribute("DebugSteer") :: number?) or 0, -1, 1)
			state.debug = { telegraph = state.telegraph, steer = steer, untilTime = untilTime }
		elseif state.debug then
			state.debug = nil
			if not state.captain then
				state.telegraph = ShipDefinitions.TelegraphStopIndex
			end
		end
	end

	-- Engine follows the telegraph with mechanical lag; speed follows the engine with the hull's inertia.
	local order = ShipDefinitions.Telegraph[state.telegraph].Value
	state.engine = moveToward(state.engine, order, h.EngineResponse * dt)
	local target = if state.engine >= 0 then state.engine * h.MaxForwardSpeed else state.engine * h.MaxReverseSpeed
	local speed = state.speed
	if target > speed then
		local rate = if speed < 0 then (if state.engine > 0 then h.BrakeDeceleration else h.CoastDeceleration) else h.Acceleration
		speed = math.min(speed + rate * dt, target)
	elseif target < speed then
		local rate = if speed > 0 then (if state.engine < 0 then h.BrakeDeceleration else h.CoastDeceleration) else h.Acceleration
		speed = math.max(speed - rate * dt, target)
	end

	-- Soft world boundary (Phase 1 test sea): no further progress outward.
	local flatPos = Vector3.new(root.Position.X, 0, root.Position.Z)
	local heading = CFrame.Angles(0, state.yaw, 0).LookVector
	if flatPos.Magnitude > Config.World.SoftBoundary and flatPos:Dot(heading * speed) > 0 then
		speed = moveToward(speed, 0, h.BrakeDeceleration * 2 * dt)
		if state.captain and now - state.boundaryWarnAt > 6 then
			state.boundaryWarnAt = now
			tell(state.captain, "The fog is too thick beyond here. Turn back.", "Warn")
		end
	end

	-- Collisions: if the hull is held back (an island, a dock), adopt the measured speed instead of pushing forever.
	local measured = root.AssemblyLinearVelocity:Dot(heading)
	if math.abs(measured - speed) > 3 then
		state.blockedFor += dt
		if state.blockedFor > 0.25 then
			speed = moveToward(speed, measured, 12 * dt)
		end
	else
		state.blockedFor = 0
	end
	state.speed = speed

	-- Rudder and turning. Turning needs water flow: a little authority when stopped, full at TurnFullSpeed.
	if steer ~= 0 then
		state.rudder = moveToward(state.rudder, steer, h.RudderRate * dt)
	else
		state.rudder = moveToward(state.rudder, 0, h.RudderReturnRate * dt)
	end
	local authority = h.MinTurnFactor + (1 - h.MinTurnFactor) * math.clamp(math.abs(speed) / h.TurnFullSpeed, 0, 1)
	local direction = if speed < -0.5 then -1 else 1
	local yawRate = math.rad(h.MaxTurnRate) * state.rudder * authority * direction
	state.yaw -= yawRate * dt

	-- Cosmetic attitude: heel outward in turns, bow lifts under acceleration, a slow idle swell.
	local rawAccel = (speed - state.prevSpeed) / math.max(dt, 1e-3)
	state.prevSpeed = speed
	state.accel += (rawAccel - state.accel) * math.min(1, dt * 2)
	local speedFrac = math.clamp(math.abs(speed) / h.MaxForwardSpeed, 0, 1)
	local rollTarget = math.rad(h.HeelAngle) * state.rudder * speedFrac * direction
	local pitchTarget = math.rad(h.AccelPitch) * math.clamp(state.accel / h.Acceleration, -1, 1)
	state.roll += (rollTarget - state.roll) * math.min(1, dt * 1.5)
	state.pitch += (pitchTarget - state.pitch) * math.min(1, dt * 1.5)
	local t = now
	local swellRoll = math.rad(h.SeaRoll) * math.sin(t * 2 * math.pi / 7.3)
	local swellPitch = math.rad(h.SeaPitch) * math.sin(t * 2 * math.pi / 9.1 + 1.3)
	local heave = h.SeaHeave * math.sin(t * 2 * math.pi / 5.7 + 0.4)

	state.align.CFrame = CFrame.Angles(0, state.yaw, 0) * CFrame.Angles(state.pitch + swellPitch, 0, 0) * CFrame.Angles(0, 0, state.roll + swellRoll)
	-- Horizontal motion is written directly (always tracks); vertical is left to physics + the lift force.
	local v = root.AssemblyLinearVelocity
	local target = heading * speed
	root.AssemblyLinearVelocity = Vector3.new(target.X, v.Y, target.Z)
	state.heightHold.LineVelocity = (Config.SeaLevel + heave - root.Position.Y) * VERTICAL_GAIN

	-- The hull must stay server-owned: anything welded to it (lashed cargo, a future seat) can otherwise hand the whole
	-- assembly to a client. Re-assert once a second.
	if now - state.ownerCheckAt >= 1 then
		state.ownerCheckAt = now
		if root:GetNetworkOwnershipAuto() or root:GetNetworkOwner() ~= nil then
			root:SetNetworkOwner(nil)
		end
	end

	if now - state.attrAt >= ATTRIBUTE_RATE then
		state.attrAt = now
		setAttr(state, "Speed", math.round(speed * 10) / 10)
		setAttr(state, "Engine", math.round(state.engine * 50) / 50)
		setAttr(state, "Rudder", math.round(state.rudder * 50) / 50)
		setAttr(state, "Telegraph", state.telegraph)
	end
end

-- Remotes ----------------------------------------------------------------------------------------------------------
local function shipOfCaptain(player: Player): ShipState?
	for _, state in ships do
		if state.captain == player then
			return state
		end
	end
	return nil
end

local function onHelmInput(player: Player, steer: unknown)
	local state = shipOfCaptain(player)
	if not state or not isNumber(steer) then
		return
	end
	local now = os.clock()
	if now - state.inputWindow >= 1 then
		state.inputWindow = now
		state.inputCount = 0
	end
	state.inputCount += 1
	if state.inputCount > MAX_INPUTS_PER_SECOND then
		return
	end
	state.steerInput = math.clamp(steer :: number, -1, 1)
	state.inputAt = now
end

local function onHelmCommand(player: Player, command: unknown, arg: unknown)
	local state = shipOfCaptain(player)
	if not state then
		return
	end
	if command == "Telegraph" and isNumber(arg) then
		local index = math.floor(arg :: number)
		if index >= 1 and index <= #ShipDefinitions.Telegraph and index ~= state.telegraph then
			state.telegraph = index
			setAttr(state, "Telegraph", index)
			if shipFx then
				shipFx:FireAllClients(state.model, "Telegraph", index)
			end
		end
	elseif command == "AllStop" then
		state.telegraph = ShipDefinitions.TelegraphStopIndex
		setAttr(state, "Telegraph", state.telegraph)
		if shipFx then
			shipFx:FireAllClients(state.model, "Telegraph", state.telegraph)
		end
	elseif command == "Horn" then
		local now = os.clock()
		if now - state.hornAt >= HORN_COOLDOWN and shipFx then
			state.hornAt = now
			shipFx:FireAllClients(state.model, "Horn")
		end
	elseif command == "Leave" then
		setCaptain(state, nil)
	end
end

-- Public API -------------------------------------------------------------------------------------------------------
function ShipService.spawn(shipId: string, cframe: CFrame, shipName: string): Model
	local def = ShipDefinitions.get(shipId)
	local model = ShipBuilder.build(def, cframe, shipName)
	local root = model.PrimaryPart :: BasePart

	local control = Instance.new("Attachment")
	control.Name = "Control"
	control.Parent = root
	local heightHold = Instance.new("LinearVelocity")
	heightHold.Name = "HeightHold"
	heightHold.Attachment0 = control
	heightHold.RelativeTo = Enum.ActuatorRelativeTo.World
	heightHold.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	heightHold.LineDirection = Vector3.yAxis
	heightHold.LineVelocity = 0
	heightHold.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "Attitude"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = control
	align.Responsiveness = 35
	align.CFrame = cframe.Rotation
	align.Parent = root

	model.Parent = shipFolder
	CollectionService:AddTag(model, "Ship")
	root:SetNetworkOwner(nil)

	-- Forces scale with the assembly's mass, so heavier ships (or cargo) handle the same.
	local function sizeForces()
		local mass = root.AssemblyMass
		heightHold.MaxForce = mass * (workspace.Gravity + 60)
		align.MaxTorque = mass * 4000
		align.MaxAngularVelocity = 2
	end
	sizeForces()

	local helmPrompt = (root:FindFirstChild("HelmPrompt") :: Attachment):FindFirstChild("HelmPrompt") :: ProximityPrompt
	local state: ShipState = {
		model = model,
		root = root,
		def = def,
		helmPrompt = helmPrompt,
		heightHold = heightHold,
		align = align,
		captain = nil,
		captainSpeed = 16,
		telegraph = ShipDefinitions.TelegraphStopIndex,
		engine = 0,
		rudder = 0,
		steerInput = 0,
		inputAt = 0,
		inputWindow = 0,
		inputCount = 0,
		speed = 0,
		yaw = yawOf(cframe),
		roll = 0,
		pitch = 0,
		prevSpeed = 0,
		accel = 0,
		blockedFor = 0,
		attrAt = 0,
		ownerCheckAt = 0,
		hornAt = 0,
		boundaryWarnAt = 0,
		debug = nil,
		sent = {},
	}
	ships[model] = state
	setAttr(state, "Captain", 0)
	setAttr(state, "Telegraph", state.telegraph)
	setAttr(state, "Speed", 0)
	setAttr(state, "Fuel", Config.Fuel.Start) -- PLACEHOLDER: never consumed in Phase 1
	setAttr(state, "FuelPlaceholder", Config.Fuel.Placeholder)
	setAttr(state, "DisplayName", def.DisplayName)

	helmPrompt.Triggered:Connect(function(player)
		onHelmPrompt(state, player)
	end)
	-- Re-size forces when cargo is lashed or removed (Attached folder changes).
	local attached = model:FindFirstChild("Attached") :: Folder
	attached.ChildAdded:Connect(sizeForces)
	attached.ChildRemoved:Connect(sizeForces)
	return model
end

function ShipService.getState(model: Model): ShipState?
	return ships[model]
end

function ShipService.getShips(): { [Model]: ShipState }
	return ships
end

function ShipService.getPrimaryShip(): Model?
	for model in ships do
		return model
	end
	return nil
end

-- Studio test hook: drive a ship without a seated captain. Works from any script context (sets attributes).
function ShipService.debugDrive(model: Model, telegraph: number, steer: number, duration: number)
	if RunService:IsStudio() then
		model:SetAttribute("DebugTelegraph", telegraph)
		model:SetAttribute("DebugSteer", steer)
		model:SetAttribute("DebugUntil", workspace:GetServerTimeNow() + duration)
	end
end

function ShipService.start()
	local folder = workspace:FindFirstChild("Ships")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Ships"
		folder.Parent = workspace
	end
	shipFolder = folder :: Folder
	notify = Remotes.get("Notify")
	shipFx = Remotes.get("ShipFX")
	Remotes.get("HelmInput").OnServerEvent:Connect(onHelmInput)
	Remotes.get("HelmCommand").OnServerEvent:Connect(onHelmCommand)
	RunService.PreSimulation:Connect(function(dt)
		local now = os.clock()
		for _, state in ships do
			if state.model.Parent then
				stepShip(state, dt, now)
			end
		end
	end)
end

return ShipService
