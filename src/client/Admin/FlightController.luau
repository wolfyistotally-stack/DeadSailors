--!strict
-- Admin flight and noclip (development tools, shown only to admins by AdminPanel).
--
-- Flight: the Humanoid is put in PlatformStand and the root is driven by a LinearVelocity toward a camera-relative
-- target velocity (W/A/S/D or the thumbstick through Humanoid.MoveDirection, Space up, Left Ctrl down; Shift doubles
-- the speed), eased so starts and stops are smooth. An AlignOrientation keeps the body upright facing the camera yaw.
-- The camera is unrestricted (first person, or third person from the admin menu). Turning flight off removes both
-- constraints and returns the Humanoid to normal walking/falling.
-- Noclip: every character part stops colliding each physics step; off restores the original values. Independent of
-- flight (noclip on foot means falling through floors, which is sometimes what you want for inspecting).
-- While flying the player attribute AdminFlying is set (locally) so PlatformController / LadderController stand down.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FlightController = {}

local player = Players.LocalPlayer
local flying = false
local noclip = false
local speed = 60
local velocity = Vector3.zero
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil
local att: Attachment? = nil
local saved: { [BasePart]: boolean } = {}
local listeners: { () -> () } = {}

FlightController.MinSpeed = 10
FlightController.MaxSpeed = 400

local function notify()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

local function parts(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

local function cleanup()
	if lv then
		lv:Destroy()
		lv = nil
	end
	if ao then
		ao:Destroy()
		ao = nil
	end
	if att then
		att:Destroy()
		att = nil
	end
end

function FlightController.setFlying(on: boolean)
	local _, humanoid, root = parts()
	if on and (not humanoid or not root) then
		return
	end
	flying = on
	player:SetAttribute("AdminFlying", on)
	cleanup()
	if on and humanoid and root then
		local a = Instance.new("Attachment")
		a.Name = "AdminFlightAttachment"
		a.Parent = root
		local l = Instance.new("LinearVelocity")
		l.Attachment0 = a
		l.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
		l.RelativeTo = Enum.ActuatorRelativeTo.World
		l.MaxForce = math.huge
		l.VectorVelocity = Vector3.zero
		l.Parent = root
		local o = Instance.new("AlignOrientation")
		o.Mode = Enum.OrientationAlignmentMode.OneAttachment
		o.Attachment0 = a
		o.MaxTorque = math.huge
		o.Responsiveness = 60
		o.CFrame = root.CFrame.Rotation
		o.Parent = root
		att, lv, ao = a, l, o
		velocity = Vector3.zero
		humanoid.PlatformStand = true
	elseif humanoid then
		humanoid.PlatformStand = false
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	notify()
end

function FlightController.setNoclip(on: boolean)
	noclip = on
	if not on then
		for p, v in saved do
			if p.Parent then
				p.CanCollide = v
			end
		end
		table.clear(saved)
	end
	notify()
end

function FlightController.setSpeed(s: number)
	speed = math.clamp(math.floor(s + 0.5), FlightController.MinSpeed, FlightController.MaxSpeed)
	notify()
end

function FlightController.state(): (boolean, boolean, number)
	return flying, noclip, speed
end

function FlightController.onChanged(fn: () -> ())
	table.insert(listeners, fn)
end

local function step(dt: number)
	if not flying then
		return
	end
	local _, humanoid, root = parts()
	if not humanoid or not root or not lv or not ao or humanoid.Health <= 0 then
		FlightController.setFlying(false)
		return
	end
	humanoid.PlatformStand = true
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		flat = Vector3.new(0, 0, -1)
	end
	flat = flat.Unit
	-- horizontal: Humanoid.MoveDirection is already camera-relative (keyboard, gamepad, touch)
	local move = humanoid.MoveDirection
	local typing = UserInputService:GetFocusedTextBox() ~= nil
	local vertical = 0
	if not typing then
		if UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonA) then
			vertical += 1
		end
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.ButtonB) then
			vertical -= 1
		end
	end
	local boost = if not typing and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then 2 else 1
	local goal = (Vector3.new(move.X, 0, move.Z) + Vector3.new(0, vertical, 0)) * speed * boost
	if goal.Magnitude > speed * boost then
		goal = goal.Unit * speed * boost
	end
	-- ease toward the goal: quick to start (~0.15 s), quick to stop
	velocity = velocity:Lerp(goal, math.min(1, dt * 9))
	if goal.Magnitude < 0.01 and velocity.Magnitude < 0.5 then
		velocity = Vector3.zero
	end
	lv.VectorVelocity = velocity
	ao.CFrame = CFrame.lookAt(Vector3.zero, flat)
end

local function noclipStep()
	if not noclip then
		return
	end
	local character = player.Character
	if not character then
		return
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			if saved[d] == nil then
				saved[d] = d.CanCollide
			end
			d.CanCollide = false
		end
	end
end

function FlightController.start()
	RunService.RenderStepped:Connect(step)
	RunService.Stepped:Connect(noclipStep)
	player.CharacterAdded:Connect(function()
		flying = false
		player:SetAttribute("AdminFlying", false)
		cleanup()
		table.clear(saved)
		notify()
	end)
end

return FlightController
