--!strict
-- Keeps the local character with the ship while it is OFF the deck: jumping, falling between decks, or climbing a ladder.
--
-- Measured in Studio (docs/DEVELOPMENT_LOG.md): standing and walking on the deck are already exact - the ship is a real
-- physics assembly, so the Humanoid matches the floor's linear and angular velocity. Jumping is not: once airborne the
-- Humanoid steers toward a WORLD-frame velocity, and a 25 studs/s deck slid 11.5 studs under a single jump.
--
-- Measured detail (frame trace in docs/DEVELOPMENT_LOG.md): a Humanoid standing on a moving assembly reports its velocity
-- RELATIVE to the floor (0 while standing on a 30 studs/s deck); a few frames after take-off the engine injects the
-- floor's velocity, and air control then bleeds it off toward a world-frame target - that is the drift.
--
-- Fix (local, the client owns its character): while airborne/climbing over a ship this controller owns the horizontal
-- motion. The character is carried kinematically by the hull's frame-to-frame transform (translation and yaw), and its
-- physics velocity is held to a deck-relative velocity: the take-off velocity, steered by a simple air-control model
-- toward MoveDirection x WalkSpeed. Engine-injected momentum is overwritten every frame. Landing needs nothing (the
-- engine's floor handling is relative already). Leaving the ship's footprint hands back real world momentum.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ShipDefinitions = require(game:GetService("ReplicatedStorage").Shared.Ships.ShipDefinitions)

local PlatformController = {}

local player = Players.LocalPlayer
local AIRBORNE = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.Climbing] = true,
}
local GROUND_MEMORY = 2.5 -- seconds a ship stays "my platform" after leaving its deck
local BOUNDS_MARGIN = 4

local AIR_CONTROL = 7 -- 1/s: how quickly the deck-relative air velocity follows the stick

local carrying: Model? = nil -- ship currently carrying the character kinematically
local relVelocity = Vector3.zero -- deck-relative horizontal velocity while carried
local lastShip: Model? = nil
local lastGroundedAt = 0
local lastPose: { [Model]: CFrame } = {} -- each ship's pose on the previous frame
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = true

local function insideBounds(ship: Model, position: Vector3, margin: number): boolean
	local root = ship.PrimaryPart
	if not root then
		return false
	end
	local ok, def = pcall(ShipDefinitions.get, ship:GetAttribute("ShipId") :: string?)
	if not ok then
		return false
	end
	local l = (root.CFrame * CFrame.new(def.Layout.BoundsCenter)):PointToObjectSpace(position)
	local half = def.Layout.BoundsSize / 2 + Vector3.new(margin, margin, margin)
	return math.abs(l.X) <= half.X and math.abs(l.Y) <= half.Y and math.abs(l.Z) <= half.Z
end

-- The ship directly below the character (decks, roofs, lashed cargo), if any.
local function shipBelow(position: Vector3): Model?
	local ships = CollectionService:GetTagged("Ship")
	if #ships == 0 then
		return nil
	end
	rayParams.FilterDescendantsInstances = ships
	local hit = workspace:Raycast(position, Vector3.new(0, -40, 0), rayParams)
	if hit then
		for _, ship in ships do
			if hit.Instance:IsDescendantOf(ship) then
				return ship :: Model
			end
		end
	end
	return nil
end

local function shipOfSeat(seat: BasePart): Model?
	for _, ship in CollectionService:GetTagged("Ship") do
		if seat:IsDescendantOf(ship) then
			return ship :: Model
		end
	end
	return nil
end

local function step()
	-- Previous-frame poses for the carry; record this frame's for next time.
	local previous = lastPose
	lastPose = {}
	for _, ship in CollectionService:GetTagged("Ship") do
		local sroot = (ship :: Model).PrimaryPart
		if sroot then
			lastPose[ship :: Model] = sroot.CFrame
		end
	end

	if player:GetAttribute("AdminFlying") == true then
		return -- admin flight owns the character's motion
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		carrying = nil
		return
	end
	local state = humanoid:GetState()
	local now = os.clock()
	local below = shipBelow(root.Position)

	if not AIRBORNE[state] then
		-- Grounded, swimming or seated: the engine handles it. Remember the ship we stand on.
		local seat = humanoid.SeatPart
		local standing = if seat then shipOfSeat(seat) elseif below and humanoid.FloorMaterial ~= Enum.Material.Air then below else nil
		if standing then
			lastShip = standing
			lastGroundedAt = now
		end
		carrying = nil
		return
	end

	-- Airborne or climbing: which ship (if any) should carry us?
	local candidate: Model? = nil
	if below and (below == lastShip or now - lastGroundedAt > GROUND_MEMORY) then
		candidate = below
	elseif lastShip and now - lastGroundedAt <= GROUND_MEMORY and insideBounds(lastShip, root.Position, BOUNDS_MARGIN) then
		candidate = lastShip
	elseif state == Enum.HumanoidStateType.Climbing then
		for _, ship in CollectionService:GetTagged("Ship") do
			if insideBounds(ship :: Model, root.Position, BOUNDS_MARGIN) then
				candidate = ship :: Model
				break
			end
		end
	end

	if candidate ~= carrying then
		if carrying and carrying.PrimaryPart and not candidate then
			-- Leaving the ship's frame (jumped overboard): real momentum = the deck's motion + our own.
			local v = root.AssemblyLinearVelocity
			local deck = carrying.PrimaryPart:GetVelocityAtPosition(root.Position)
			root.AssemblyLinearVelocity = Vector3.new(deck.X + relVelocity.X, v.Y, deck.Z + relVelocity.Z)
		end
		if candidate and not carrying then
			-- Take-off: the reported velocity is already deck-relative.
			local v = root.AssemblyLinearVelocity
			relVelocity = Vector3.new(v.X, 0, v.Z)
		end
		if candidate then
			lastShip = candidate
		end
		carrying = candidate
	end

	local ship = carrying
	if not ship or not ship.PrimaryPart then
		return
	end
	-- Deck-relative air control (world-space direction, deck-relative speed).
	local dt = 1 / 60
	local want = humanoid.MoveDirection * humanoid.WalkSpeed
	if state == Enum.HumanoidStateType.Climbing then
		want = Vector3.zero
	end
	relVelocity += (Vector3.new(want.X, 0, want.Z) - relVelocity) * math.min(1, AIR_CONTROL * dt)
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = Vector3.new(relVelocity.X, v.Y, relVelocity.Z)
	-- Carry by the hull's motion since last frame (the take-off frame included).
	local prev = previous[ship]
	if prev then
		local delta = ship.PrimaryPart.CFrame * prev:Inverse()
		-- translation and yaw only (the hull's cosmetic heel must not tip the character)
		local _, yaw, _ = delta:ToOrientation()
		local moved = (delta * root.CFrame).Position
		root.CFrame = CFrame.new(moved) * CFrame.Angles(0, yaw, 0) * root.CFrame.Rotation
		relVelocity = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(relVelocity)
	end
end

function PlatformController.isCarried(): boolean
	return carrying ~= nil
end

function PlatformController.currentShip(): Model?
	if lastShip and os.clock() - lastGroundedAt < GROUND_MEMORY then
		return lastShip
	end
	return carrying
end

function PlatformController.start()
	RunService.PreSimulation:Connect(step)
	player.CharacterAdded:Connect(function()
		carrying, lastShip = nil, nil
	end)
end

return PlatformController
