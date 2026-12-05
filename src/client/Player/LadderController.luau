--!strict
-- Physical ladder climbing: hull ladders, the deckhouse ladder and dock ladders. No teleports.
--
-- A ladder is a non-colliding volume tagged "Ladder" lying on the ladder's rung line. Its attribute ClimbInward is the
-- direction, in the volume's own space, from a climber toward the ladder. Walking or swimming INTO a ladder grabs it,
-- and the character then moves along the rung line in the ladder's own (possibly moving) frame:
--   push toward the ladder (W)  climb up       pull away (S)  climb down       Jump  let go (push off)
-- At the top the climber pulls themself over the rail onto the deck along a short arc. Walking off the top of a ladder
-- from the deck side climbs down onto it the same way.
--
-- While climbing, the Humanoid is in the Physics state and this controller owns the root's CFrame and velocity (the
-- ladder's point velocity plus the climb, so other clients see smooth motion). The client owns its character, so
-- the pose replicates like normal movement.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local LadderController = {}

type HUDApi = {
	setHints: (string, { any }?) -> (),
	isTouch: () -> boolean,
}

local player = Players.LocalPlayer

local STANDOFF = 1.2 -- root distance from the rung line while climbing
local CLIMB_UP = 9 -- studs/s
local CLIMB_DOWN = 11
local LANDING_IN = 3.0 -- the landing spot lies this far past the rung line, on the far side of the rail
local MANTLE_UP_TIME = 0.55
local MANTLE_DOWN_TIME = 0.6
local GRAB_OUT = { 0.15, 2.9 } -- how far outside the rung line a character can grab the ladder
local STEP_OFF_HOLD = 0.2 -- seconds of walking off the top before climbing down onto the ladder

-- A vault over the rail: a cubic curve straight up, across at a height that clears the rail, and down.
type Mantle = { t: number, duration: number, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, r0: CFrame, r1: CFrame, toClimb: boolean }

local mode: "none" | "climb" | "mantle" = "none"
local ladder: BasePart? = nil
local climbY = 0
local mantle: Mantle? = nil
local attachFrom: CFrame? = nil -- pose (ladder space) the character grabbed the ladder from, blended out
local attachT = 1
local ATTACH_TIME = 0.18
local cooldownUntil = 0
local stepOffTime = 0
local jumpQueued = false
local track: AnimationTrack? = nil
local hud: HUDApi? = nil

local function characterParts(): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return character, humanoid, root
end

local function inwardOf(volume: BasePart): Vector3
	local v = volume:GetAttribute("ClimbInward")
	if typeof(v) == "Vector3" and v.Magnitude > 0.1 then
		return Vector3.new(v.X, 0, v.Z).Unit
	end
	return Vector3.new(-1, 0, 0)
end

-- Climbing pose in the volume's space: on the rung line's outer side, facing the ladder.
local function climbPose(inward: Vector3, y: number): CFrame
	local p = -inward * STANDOFF + Vector3.new(0, y, 0)
	return CFrame.lookAt(p, p + inward)
end

local function bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: number): Vector3
	local u = 1 - t
	return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t)
end

-- Height (volume space) the vault travels at: high enough that the feet clear the rail at the ladder head.
local function vaultHeight(half: number, a: number, b: number): number
	return math.max(half + 4.1, a + 1.2, b + 1.2)
end

local function smoothstep(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function pointVelocity(volume: BasePart, position: Vector3): Vector3
	if volume.Anchored then
		return Vector3.zero
	end
	return volume:GetVelocityAtPosition(position)
end

-- Ray params that see floors (ships, docks, terrain, cargo) but not people, zones, ladders or visual meshes.
local function floorParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { character }
	for _, ship in CollectionService:GetTagged("Ship") do
		for _, name in { "Zones", "Visual" } do
			local f = ship:FindFirstChild(name)
			if f then
				table.insert(exclude, f)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character and other ~= player then
			table.insert(exclude, other.Character)
		end
	end
	params.FilterDescendantsInstances = exclude
	params.IgnoreWater = true
	return params
end

-- Root height above the floor when standing (R15: HipHeight + half the root).
local function standHeight(humanoid: Humanoid, root: BasePart): number
	return humanoid.HipHeight + root.Size.Y / 2
end

-- The spot on top where a climber lands (volume space), or nil if there's no floor there.
local function landingSpot(volume: BasePart, character: Model, humanoid: Humanoid, root: BasePart): Vector3?
	local inward = inwardOf(volume)
	local top = volume.Size.Y / 2
	local from = volume.CFrame:PointToWorldSpace(inward * LANDING_IN + Vector3.new(0, top + 6, 0))
	local down = -volume.CFrame.UpVector * 16
	local hit = workspace:Raycast(from, down, floorParams(character))
	if not hit or hit.Normal:Dot(volume.CFrame.UpVector) < 0.7 then
		return nil
	end
	return volume.CFrame:PointToObjectSpace(hit.Position) + Vector3.new(0, standHeight(humanoid, root), 0)
end

local function climbAnimation(character: Model, humanoid: Humanoid): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local id: string? = nil
	local animate = character:FindFirstChild("Animate")
	local climb = animate and animate:FindFirstChild("climb")
	local anim = climb and climb:FindFirstChildOfClass("Animation")
	if anim then
		id = anim.AnimationId
	end
	if not id or id == "" then
		id = if humanoid.RigType == Enum.HumanoidRigType.R15 then "rbxassetid://507765644" else "rbxassetid://180436334"
	end
	local a = Instance.new("Animation")
	a.AnimationId = id :: string
	local ok, t = pcall(animator.LoadAnimation, animator, a)
	if not ok then
		return nil
	end
	t.Priority = Enum.AnimationPriority.Action
	t.Looped = true
	return t
end

local function setHints()
	if not hud then
		return
	end
	if mode == "climb" then
		local touch = hud.isTouch()
		hud.setHints("Ladder", {
			{ key = if touch then "" else "W", label = if touch then "Stick up: climb" else "Climb up" },
			{ key = if touch then "" else "S", label = if touch then "Stick down: climb down" else "Climb down" },
			{ key = if touch then "" else "Space", label = "Let go", action = function()
				jumpQueued = true
			end },
		})
	else
		hud.setHints("Ladder", nil)
	end
end

local function begin(volume: BasePart, character: Model, humanoid: Humanoid)
	ladder = volume
	humanoid.AutoRotate = false
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator then
		for _, t in animator:GetPlayingAnimationTracks() do
			if t ~= track then
				t:Stop(0.15)
			end
		end
	end
	if not track or not track.Parent then
		track = climbAnimation(character, humanoid)
	end
	if track and not track.IsPlaying then
		track:Play(0.15)
	end
	jumpQueued = false
end

local function finish(humanoid: Humanoid, state: Enum.HumanoidStateType, cooldown: number)
	mode = "none"
	ladder = nil
	mantle = nil
	cooldownUntil = os.clock() + cooldown
	humanoid.AutoRotate = true
	if track then
		track:Stop(0.2)
	end
	humanoid:ChangeState(state)
	setHints()
end

local function startClimb(volume: BasePart, character: Model, humanoid: Humanoid, root: BasePart)
	local half = volume.Size.Y / 2
	local l = volume.CFrame:PointToObjectSpace(root.Position)
	climbY = math.clamp(l.Y, -half + 0.6, half - 0.7)
	attachFrom = volume.CFrame:ToObjectSpace(root.CFrame)
	attachT = 0
	begin(volume, character, humanoid)
	mode = "climb"
	setHints()
end

local function startMantleUp(volume: BasePart, landing: Vector3, root: BasePart)
	local inward = inwardOf(volume)
	local half = volume.Size.Y / 2
	local p0 = volume.CFrame:PointToObjectSpace(root.Position)
	local h = vaultHeight(half, p0.Y, landing.Y)
	mantle = {
		t = 0,
		duration = MANTLE_UP_TIME,
		p0 = p0,
		p1 = Vector3.new(p0.X, h, p0.Z),
		p2 = Vector3.new(landing.X, h, landing.Z),
		p3 = landing,
		r0 = climbPose(inward, 0).Rotation,
		r1 = climbPose(inward, 0).Rotation,
		toClimb = false,
	}
	mode = "mantle"
	if track then
		track:AdjustSpeed(1.6)
	end
	setHints()
end

local function startMantleDown(volume: BasePart, character: Model, humanoid: Humanoid, root: BasePart)
	local inward = inwardOf(volume)
	local half = volume.Size.Y / 2
	local p0 = volume.CFrame:PointToObjectSpace(root.Position)
	local target = climbPose(inward, half - 1.0)
	begin(volume, character, humanoid)
	local h = vaultHeight(half, p0.Y, target.Position.Y)
	mantle = {
		t = 0,
		duration = MANTLE_DOWN_TIME,
		p0 = p0,
		p1 = Vector3.new(p0.X, h, p0.Z),
		p2 = Vector3.new(target.Position.X, h, target.Position.Z),
		p3 = target.Position,
		r0 = (volume.CFrame:Inverse() * root.CFrame).Rotation,
		r1 = target.Rotation,
		toClimb = true,
	}
	climbY = half - 1.0
	mode = "mantle"
	if track then
		track:AdjustSpeed(-1.2)
	end
end

-- Looks for a ladder to grab (from outside) or to step down onto (from the top).
local function detect(character: Model, humanoid: Humanoid, root: BasePart, dt: number)
	local state = humanoid:GetState()
	if state == Enum.HumanoidStateType.Dead or state == Enum.HumanoidStateType.Seated or humanoid.Sit then
		return
	end
	if os.clock() < cooldownUntil then
		return
	end
	local move = humanoid.MoveDirection
	if move.Magnitude < 0.3 then
		stepOffTime = 0
		return
	end
	local steppingOff = false
	for _, inst in CollectionService:GetTagged("Ladder") do
		if not inst:IsA("BasePart") or not inst:IsDescendantOf(workspace) then
			continue
		end
		local volume = inst :: BasePart
		local inward = inwardOf(volume)
		local l = volume.CFrame:PointToObjectSpace(root.Position)
		local along = l:Dot(inward)
		local out = -along
		local lateralAxis = inward:Cross(Vector3.yAxis)
		local lateral = math.abs(l:Dot(lateralAxis))
		local halfWidth = math.abs((volume.Size * lateralAxis).Magnitude) / 2
		local half = volume.Size.Y / 2
		local wInward = volume.CFrame:VectorToWorldSpace(inward)
		local flatInward = Vector3.new(wInward.X, 0, wInward.Z)
		if flatInward.Magnitude < 0.1 then
			continue
		end
		local push = move:Dot(flatInward.Unit)
		if lateral > halfWidth + 0.9 then
			continue
		end
		-- Grab from outside: walking or swimming into the ladder anywhere along its height.
		if out >= GRAB_OUT[1] and out <= GRAB_OUT[2] and l.Y >= -half - 3.5 and l.Y <= half - 0.4 and push > 0.5 then
			startClimb(volume, character, humanoid, root)
			return
		end
		-- Step off the top from the deck side: walking out over the rail at the ladder head climbs down onto it.
		if along > 0.3 and along < 4.5 and l.Y > half - 1.2 and l.Y < half + 5 and push < -0.6
			and humanoid.FloorMaterial ~= Enum.Material.Air then
			steppingOff = true
			stepOffTime += dt
			if stepOffTime >= STEP_OFF_HOLD then
				stepOffTime = 0
				startMantleDown(volume, character, humanoid, root)
				setHints()
				return
			end
		end
	end
	if not steppingOff then
		stepOffTime = 0
	end
end

local function stepClimb(character: Model, humanoid: Humanoid, root: BasePart, dt: number)
	local volume = ladder
	if not volume or not volume.Parent then
		finish(humanoid, Enum.HumanoidStateType.Freefall, 0.3)
		return
	end
	local inward = inwardOf(volume)
	local half = volume.Size.Y / 2
	local wInward = volume.CFrame:VectorToWorldSpace(inward)
	local flatInward = Vector3.new(wInward.X, 0, wInward.Z)
	local push = if flatInward.Magnitude > 0.1 then humanoid.MoveDirection:Dot(flatInward.Unit) else 0
	local input = 0
	if math.abs(push) > 0.25 then
		input = math.sign(push) * math.clamp((math.abs(push) - 0.25) / 0.5, 0, 1)
	end

	if jumpQueued then
		-- Let go: push off the ladder, keeping the ladder's own motion.
		jumpQueued = false
		local pos = root.Position
		finish(humanoid, Enum.HumanoidStateType.Freefall, 0.7)
		root.AssemblyLinearVelocity = pointVelocity(volume, pos) - flatInward.Unit * 12 + volume.CFrame.UpVector * 16
		return
	end

	local speed = if input > 0 then CLIMB_UP else CLIMB_DOWN
	climbY += input * speed * dt
	local top = half - 0.7
	if climbY >= top then
		climbY = top
		if input > 0 then
			local landing = landingSpot(volume, character, humanoid, root)
			if landing then
				startMantleUp(volume, landing, root)
				return
			end
		end
	end
	if input < 0 then
		-- Climbing down onto a floor (deck or ground): step off. Into water: let go and swim.
		local hit = workspace:Raycast(root.Position, -volume.CFrame.UpVector * (standHeight(humanoid, root) + 0.3), floorParams(character))
		if hit then
			finish(humanoid, Enum.HumanoidStateType.Landed, 0.6)
			return
		end
		-- Reaching the sea (or the ladder's foot): let go at the surface and swim.
		if climbY <= -half + 0.6 or root.Position.Y <= Config.SeaLevel + 0.2 then
			finish(humanoid, Enum.HumanoidStateType.Freefall, 0.9)
			return
		end
	end
	climbY = math.max(climbY, -half + 0.6)

	local pose = climbPose(inward, climbY)
	if attachFrom and attachT < 1 then
		-- Ease onto the rungs from wherever the ladder was grabbed (no one-frame snap).
		attachT = math.min(1, attachT + dt / ATTACH_TIME)
		pose = attachFrom:Lerp(pose, smoothstep(attachT))
	end
	local cf = volume.CFrame * pose
	root.CFrame = cf
	root.AssemblyLinearVelocity = pointVelocity(volume, cf.Position) + volume.CFrame.UpVector * (input * speed)
	root.AssemblyAngularVelocity = if volume.Anchored then Vector3.zero else volume.AssemblyAngularVelocity
	if track then
		track:AdjustSpeed(input * 1.1)
	end
end

local function stepMantle(humanoid: Humanoid, root: BasePart, dt: number)
	local volume = ladder
	local m = mantle
	if not volume or not volume.Parent or not m then
		finish(humanoid, Enum.HumanoidStateType.Freefall, 0.3)
		return
	end
	m.t += dt / m.duration
	local t = smoothstep(m.t)
	local p = bezier(m.p0, m.p1, m.p2, m.p3, t)
	local rot = m.r0:Lerp(m.r1, t)
	local cf = volume.CFrame * (CFrame.new(p) * rot)
	root.CFrame = cf
	root.AssemblyLinearVelocity = pointVelocity(volume, cf.Position)
	if m.t >= 1 then
		if m.toClimb then
			mantle = nil
			mode = "climb"
			if track then
				track:AdjustSpeed(0)
			end
			setHints()
		else
			-- Over the rail: stand on the deck, facing inboard.
			finish(humanoid, Enum.HumanoidStateType.Landed, 0.5)
			root.AssemblyLinearVelocity = pointVelocity(volume, cf.Position)
		end
	end
end

local function step(dt: number)
	local character, humanoid, root = characterParts()
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		if mode ~= "none" then
			mode, ladder, mantle = "none", nil, nil
			setHints()
		end
		return
	end
	if mode == "none" then
		if player:GetAttribute("AdminFlying") == true then
			return -- no ladder grabs while an admin flies past
		end
		detect(character, humanoid, root, dt)
	elseif mode == "climb" then
		stepClimb(character, humanoid, root, dt)
	elseif mode == "mantle" then
		stepMantle(humanoid, root, dt)
	end
end

function LadderController.isClimbing(): boolean
	return mode ~= "none"
end

function LadderController.start(hudApi: HUDApi?)
	hud = hudApi
	RunService.PreSimulation:Connect(step)
	UserInputService.JumpRequest:Connect(function()
		if mode == "climb" then
			jumpQueued = true
		end
	end)
	player.CharacterAdded:Connect(function()
		mode, ladder, mantle = "none", nil, nil
		track = nil
		cooldownUntil = 0
		setHints()
	end)
end

return LadderController
