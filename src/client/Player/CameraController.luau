--!strict
-- First-person camera, as in Dead Rails: locked to first person everywhere (deck, helm, ladders, water). The HUD draws
-- the centre dot that dragging, prompts and the helm aim with.
--
-- On a ship the view turns with the hull. Roblox's camera keeps a world heading, so in a 13°/s turn the sea would
-- stay put while the deck (and anything you carry) swung under you. Before the camera module runs each frame, the
-- camera is turned by the ship's yaw since the last frame. The module reads the camera's current look direction, so
-- the turn carries over, and AutoRotate turns the character with it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local PlatformController = require(script.Parent.PlatformController)

local CameraController = {}

local player = Players.LocalPlayer
local lastShip: Model? = nil
local lastYaw = 0

local function yawOf(cf: CFrame): number
	local look = cf.LookVector
	return math.atan2(-look.X, -look.Z)
end

local function lockFirstPerson()
	-- Admin inspection (Phase 2A): the admin menu's "3rd person" sets AdminFreeCamera for a free orbit camera.
	if player:GetAttribute("AdminFreeCamera") == true then
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = 120
		player.CameraMinZoomDistance = 0.5
		return
	end
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	player.CameraMinZoomDistance = 0.5
	player.CameraMaxZoomDistance = 0.5
end

function CameraController.start()
	lockFirstPerson()
	player.CharacterAdded:Connect(lockFirstPerson)
	player:GetAttributeChangedSignal("AdminFreeCamera"):Connect(function()
		lockFirstPerson()
		if player:GetAttribute("AdminFreeCamera") == true then
			player.CameraMaxZoomDistance = 120
			player.CameraMinZoomDistance = 12 -- push the camera out, then let the wheel zoom
			task.wait()
			player.CameraMinZoomDistance = 0.5
		end
	end)
	RunService:BindToRenderStep("DS_ShipYaw", Enum.RenderPriority.Camera.Value - 1, function()
		local ship = PlatformController.currentShip()
		local root = ship and ship.PrimaryPart
		if not ship or not root then
			lastShip = nil
			return
		end
		local yaw = yawOf(root.CFrame)
		if ship == lastShip then
			local d = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
			if math.abs(d) > 1e-6 and math.abs(d) < 0.2 then
				local camera = workspace.CurrentCamera
				local cf = camera.CFrame
				camera.CFrame = CFrame.new(cf.Position) * CFrame.Angles(0, d, 0) * cf.Rotation
			end
		end
		lastShip, lastYaw = ship, yaw
	end)
end

return CameraController
