--!strict
-- Captain's controls, active only while the local player sits at a ship's helm (ship attribute Captain = our UserId).
--
--   Engine telegraph   W / S (or stick up/down): one order per press, repeating while held
--                      FULL ASTERN · HALF ASTERN · STOP · SLOW · HALF · FULL AHEAD
--   Rudder             A / D (or stick left/right), analog; the wheel centres itself when released
--   All stop           X        Whistle   H        Leave the helm   Space (jump) or walk off
-- The captain stands at the wheel with walking locked by the server; the wheel keeps them in the deck's frame.
-- Every device reads the same PlayerModule move vector, so keyboard, gamepad and the touch thumbstick all steer; the
-- control stack adds touch buttons for the telegraph, all stop, whistle and leaving.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)

local HelmController = {}

type HUDApi = {
	setHints: (string, { any }?) -> (),
	setHelm: (any) -> (),
	headingOf: (CFrame) -> number,
	isTouch: () -> boolean,
}

local player = Players.LocalPlayer
local hud: HUDApi
local helmInput: UnreliableRemoteEvent
local helmCommand: RemoteEvent

local ship: Model? = nil
local predicted = ShipDefinitions.TelegraphStopIndex
local predictedAt = 0
local throttleHeld = 0
local nextRepeat = 0
local lastSteer = 0
local lastSendAt = 0

-- The player's movement input as a camera-relative stick (X right, Z back), for every device at once. Humanoid
-- MoveDirection still carries input while seated; it is camera-relative, so projecting it back onto the camera's flat
-- axes recovers the raw stick/keys. (The PlayerModule is not copied into PlayerScripts in current Roblox builds.)
local function moveVector(): Vector3
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if not humanoid or not camera then
		return Vector3.zero
	end
	local dir = humanoid.MoveDirection
	if dir.Magnitude < 0.01 then
		return Vector3.zero
	end
	local look = camera.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 1e-3 then
		forward = Vector3.new(camera.CFrame.UpVector.X, 0, camera.CFrame.UpVector.Z)
	end
	forward = forward.Unit
	local right = forward:Cross(Vector3.yAxis)
	return Vector3.new(dir:Dot(right), 0, -dir:Dot(forward))
end

local function findCaptainShip(): Model?
	for _, s in CollectionService:GetTagged("Ship") do
		if s:GetAttribute("Captain") == player.UserId then
			return s :: Model
		end
	end
	return nil
end

local function currentTelegraph(): number
	if ship and os.clock() - predictedAt > 0.6 then
		predicted = (ship:GetAttribute("Telegraph") :: number?) or predicted
	end
	return predicted
end

local function setTelegraph(index: number)
	index = math.clamp(index, 1, #ShipDefinitions.Telegraph)
	if index == currentTelegraph() then
		return
	end
	predicted = index
	predictedAt = os.clock()
	helmCommand:FireServer("Telegraph", index)
end

local function step(delta: number)
	setTelegraph(currentTelegraph() + delta)
end

local function command(name: string)
	helmCommand:FireServer(name)
	if name == "AllStop" then
		predicted = ShipDefinitions.TelegraphStopIndex
		predictedAt = os.clock()
	end
end

local function leave()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Jump = true
	end
	command("Leave")
end

local function setHints()
	local touch = hud.isTouch()
	hud.setHints("Helm", {
		{ key = "W", label = "Ahead", action = function()
			step(1)
		end },
		{ key = "S", label = "Astern", action = function()
			step(-1)
		end },
		{ key = "A D", label = if touch then "Steer with the stick" else "Rudder" },
		{ key = "X", label = "All stop", action = function()
			command("AllStop")
		end },
		{ key = "H", label = "Whistle", action = function()
			command("Horn")
		end },
		{ key = if touch then "" else "Space", label = "Leave helm", action = leave },
	})
end

-- Helm camera: orbit the whole ship from a captain's distance (the wheelhouse would otherwise fill the view).
local savedZoom: { min: number, max: number }? = nil
local function setHelmCamera(target: Model?)
	local camera = workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if target and target.PrimaryPart then
		if not savedZoom then
			savedZoom = { min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance }
		end
		player.CameraMaxZoomDistance = 140
		player.CameraMinZoomDistance = 70
		camera.CameraSubject = target.PrimaryPart
		task.delay(0.4, function()
			if ship == target then
				player.CameraMinZoomDistance = 35
			end
		end)
	else
		if savedZoom then
			player.CameraMinZoomDistance = savedZoom.min
			player.CameraMaxZoomDistance = savedZoom.max
			savedZoom = nil
		end
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

local function update()
	local captainOf = findCaptainShip()
	if captainOf ~= ship then
		ship = captainOf
		setHelmCamera(ship)
		if ship then
			predicted = (ship:GetAttribute("Telegraph") :: number?) or ShipDefinitions.TelegraphStopIndex
			setHints()
		else
			hud.setHints("Helm", nil)
			hud.setHelm(nil)
			helmInput:FireServer(0)
		end
	end
	if not ship or not ship.PrimaryPart then
		return
	end
	local now = os.clock()
	local mv = moveVector()
	-- Telegraph: stick/keys up = ahead (MoveVector.Z is negative forward).
	local axis = if mv.Z < -0.5 then 1 elseif mv.Z > 0.5 then -1 else 0
	if axis ~= 0 and (axis ~= throttleHeld or now >= nextRepeat) then
		step(axis)
		nextRepeat = now + (if axis ~= throttleHeld then 0.5 else 0.35)
	end
	throttleHeld = axis
	-- Rudder: analog, sent ~15 Hz while it changes, and as a keep-alive.
	local steer = math.clamp(mv.X, -1, 1)
	if math.abs(steer) < 0.15 then
		steer = 0
	end
	if (math.abs(steer - lastSteer) > 0.05 and now - lastSendAt > 1 / 15) or now - lastSendAt > 0.25 then
		lastSteer = steer
		lastSendAt = now
		helmInput:FireServer(steer)
	end
	hud.setHelm({
		telegraph = currentTelegraph(),
		speed = (ship:GetAttribute("Speed") :: number?) or 0,
		rudder = (ship:GetAttribute("Rudder") :: number?) or 0,
		heading = hud.headingOf(ship.PrimaryPart.CFrame),
	})
end

function HelmController.start(hudApi: HUDApi)
	hud = hudApi
	helmInput = Remotes.get("HelmInput")
	helmCommand = Remotes.get("HelmCommand")
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not ship then
			return
		end
		if input.KeyCode == Enum.KeyCode.X then
			command("AllStop")
		elseif input.KeyCode == Enum.KeyCode.H or input.KeyCode == Enum.KeyCode.ButtonY then
			command("Horn")
		end
	end)
	-- Jumping (Space / jump button) steps away from the wheel.
	UserInputService.JumpRequest:Connect(function()
		if ship then
			command("Leave")
		end
	end)
	RunService.Heartbeat:Connect(update)
end

function HelmController.isCaptain(): boolean
	return ship ~= nil
end

return HelmController
