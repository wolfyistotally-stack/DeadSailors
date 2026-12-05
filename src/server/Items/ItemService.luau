--!strict
-- Physical items: spawning, carrying (drag), dropping, lashing (attach) and unlashing (detach).
--
-- Authority (Dead Rails-style dragging, hardened):
--   * Loose items are owned by the SERVER (not auto-ownership), so cargo riding a moving deck is simulated in the
--     same frame of reference as the server-owned ship and never jitters between owners.
--   * Grab: the server checks reach and that nobody else holds it, then lends ownership to the carrier, whose client
--     drives a LinearVelocity servo + AlignOrientation toward its cursor (responsive, no round trips).
--   * Drop: ownership returns to the server. The client sends the item's pose in HULL space, and the server re-applies
--     it on the authoritative ship, cancelling the passenger's view lag (see docs/ARCHITECTURE.md).
--   * Attach: only a held item can be lashed. The pose is hull-space, re-validated by the shared PlacementRules on the
--     server's ship, then the item is welded to the hull (it becomes part of the ship assembly, server-owned).
--   * Detach: reach-checked; the item becomes a loose, server-owned body again.
--   * A watchdog drops held items that drift far from their holder (stuck, flung or teleported by an exploit).
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ItemDefinitions = require(ReplicatedStorage.Shared.Items.ItemDefinitions)
local ItemModels = require(ReplicatedStorage.Shared.Items.ItemModels)
local PlacementRules = require(ReplicatedStorage.Shared.Placement.PlacementRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ItemService = {}

local ITEM_TAG = "Item"
local HELD_CONSTRAINTS = "HoldConstraints"
local GROUPS = Config.CollisionGroups
local BASE_WALKSPEED = 16

local itemFolder: Folder? = nil
local held: { [Player]: Model } = {}
local lastAction: { [Player]: { tokens: number, at: number } } = {}

local function rootOf(model: Model): BasePart?
	return model.PrimaryPart
end

local function characterRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setGroup(model: Model, group: string)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

local function setMassless(model: Model, massless: boolean)
	local root = rootOf(model)
	if root then
		root.Massless = massless
	end
end

local function isItem(value: unknown): boolean
	return typeof(value) == "Instance" and (value :: Instance):IsA("Model") and CollectionService:HasTag(value :: Model, ITEM_TAG)
end

local function shipOf(item: Model): Model?
	local attached = item.Parent
	if attached and attached.Name == "Attached" and attached.Parent and CollectionService:HasTag(attached.Parent, "Ship") then
		return attached.Parent :: Model
	end
	return nil
end

-- Server distance check with latency slack. Measured in the ship's frame when both are aboard the same ship, because a
-- passenger's replicated position trails a moving deck by (speed x latency).
local function withinReach(player: Player, position: Vector3, extra: number): boolean
	local root = characterRoot(player)
	if not root then
		return false
	end
	return (root.Position - position).Magnitude <= Config.Interaction.Reach + Config.Interaction.ServerReachSlack + extra
end

local function updateCarrySpeed(player: Player, mass: number?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if mass then BASE_WALKSPEED * math.clamp(1 - mass / 300, 0.6, 1) else BASE_WALKSPEED
	end
end

local function clearHold(item: Model)
	local root = rootOf(item)
	if root then
		local c = root:FindFirstChild(HELD_CONSTRAINTS)
		if c then
			c:Destroy()
		end
	end
	item:SetAttribute("HeldBy", nil)
end

local function release(player: Player, item: Model)
	if held[player] == item then
		held[player] = nil
	end
	clearHold(item)
	updateCarrySpeed(player, nil)
	if item.Parent and not shipOf(item) then
		setGroup(item, GROUPS.Items)
		local root = rootOf(item)
		if root and not root.Anchored then
			root:SetNetworkOwner(nil)
		end
	end
end

-- Spawning ---------------------------------------------------------------------------------------------------------
function ItemService.spawn(itemId: string, cframe: CFrame, parent: Instance?): Model
	local model = ItemModels.build(itemId, cframe)
	model:SetAttribute("ItemUid", HttpService:GenerateGUID(false))
	setGroup(model, GROUPS.Items)
	CollectionService:AddTag(model, ITEM_TAG)
	model.Parent = parent or itemFolder
	local root = rootOf(model) :: BasePart
	root:SetNetworkOwner(nil)
	return model
end

-- Actions ----------------------------------------------------------------------------------------------------------
local function grab(player: Player, item: Model): (boolean, string?)
	if held[player] then
		release(player, held[player])
	end
	if item:GetAttribute("HeldBy") then
		return false, "Someone else is carrying that"
	end
	if shipOf(item) then
		return false, "It's lashed down. Press Z to unlash it"
	end
	local root = rootOf(item)
	local def = ItemDefinitions.get(item:GetAttribute("ItemId") :: string)
	if not root or not def or root.Anchored then
		return false, nil
	end
	if not withinReach(player, root.Position, math.max(def.Size.X, def.Size.Y, def.Size.Z) / 2) then
		return false, "Too far away"
	end
	held[player] = item
	item:SetAttribute("HeldBy", player.UserId)
	setGroup(item, GROUPS.HeldItems)
	-- Constraints the carrier's client steers (it owns the physics while carrying). Position is a velocity servo (the
	-- client writes "ship velocity + error x gain" every frame), so a carried item keeps pace with a moving deck with no
	-- spring lag; orientation is an AlignOrientation. Both start out holding the item where it is.
	local folder = Instance.new("Folder")
	folder.Name = HELD_CONSTRAINTS
	local att = Instance.new("Attachment")
	att.Name = "HoldAttachment"
	att.Parent = root
	local mass = root.AssemblyMass
	local lv = Instance.new("LinearVelocity")
	lv.Name = "HoldVelocity"
	lv.Attachment0 = att
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	lv.ForceLimitMode = Enum.ForceLimitMode.Magnitude
	lv.MaxForce = mass * (workspace.Gravity + 420)
	lv.VectorVelocity = root.AssemblyLinearVelocity
	lv.Parent = folder
	local ao = Instance.new("AlignOrientation")
	ao.Name = "HoldOrientation"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = att
	ao.CFrame = root.CFrame.Rotation
	ao.MaxTorque = mass * 4000
	ao.MaxAngularVelocity = 18
	ao.Responsiveness = math.clamp(48 - mass * 0.2, 18, 42)
	ao.Parent = folder
	folder.Parent = root
	folder.Destroying:Connect(function()
		att:Destroy()
	end)
	root:SetNetworkOwner(player)
	updateCarrySpeed(player, def.Mass)
	return true, nil
end

-- shipModel + localCF (optional): the item's pose in hull space as the carrier saw it; toss (optional): its velocity
-- relative to the hull at release (a gentle throw), capped.
local MAX_TOSS = 26

local function drop(player: Player, item: Model, shipModel: unknown, localCF: unknown, toss: unknown): (boolean, string?)
	if held[player] ~= item then
		return false, nil
	end
	local root = rootOf(item) :: BasePart
	local def = ItemDefinitions.get(item:GetAttribute("ItemId") :: string)
	if typeof(shipModel) == "Instance" and CollectionService:HasTag(shipModel :: Instance, "Ship") and typeof(localCF) == "CFrame" and def then
		local ship = shipModel :: Model
		local sroot = ship.PrimaryPart
		if sroot then
			local corrected = sroot.CFrame * (localCF :: CFrame)
			-- Only a small correction (the view lag); anything bigger is ignored.
			if (corrected.Position - root.Position).Magnitude < 12 then
				root.CFrame = corrected
				local rel = Vector3.zero
				if typeof(toss) == "Vector3" and (toss :: Vector3).Magnitude == (toss :: Vector3).Magnitude then
					rel = sroot.CFrame:VectorToWorldSpace(toss :: Vector3)
					if rel.Magnitude > MAX_TOSS then
						rel = rel.Unit * MAX_TOSS
					end
				end
				root.AssemblyLinearVelocity = sroot:GetVelocityAtPosition(corrected.Position) + rel
			end
			-- Never leave cargo sunk inside the hull: if the pose penetrates the ship, set it down by the carrier.
			if PlacementRules.penetrates(ship, def.Size, sroot.CFrame:ToObjectSpace(root.CFrame), { item }) then
				local proot = characterRoot(player)
				if proot then
					local spot = proot.CFrame * CFrame.new(0, def.Size.Y / 2, -2.5 - def.Size.Z / 2)
					root.CFrame = CFrame.new(spot.Position) * sroot.CFrame.Rotation
					root.AssemblyLinearVelocity = sroot:GetVelocityAtPosition(spot.Position)
				end
			end
		end
	end
	release(player, item)
	return true, nil
end

local function attach(player: Player, item: Model, shipModel: unknown, localCF: unknown): (boolean, string?)
	if held[player] ~= item then
		return false, "Pick it up first"
	end
	if typeof(shipModel) ~= "Instance" or not CollectionService:HasTag(shipModel :: Instance, "Ship") or typeof(localCF) ~= "CFrame" then
		return false, nil
	end
	local ship = shipModel :: Model
	local sroot = ship.PrimaryPart
	local root = rootOf(item)
	local def = ItemDefinitions.get(item:GetAttribute("ItemId") :: string)
	if not sroot or not root or not def or not def.Attachable then
		return false, "That can't be lashed"
	end
	local pose = localCF :: CFrame
	local world = sroot.CFrame * pose
	-- The carrier must be near the spot (hull-space distance, so a moving deck doesn't matter).
	local proot = characterRoot(player)
	if not proot then
		return false, nil
	end
	local playerLocal = sroot.CFrame:PointToObjectSpace(proot.Position)
	if (playerLocal - pose.Position).Magnitude > Config.Interaction.Reach + Config.Interaction.ServerReachSlack then
		return false, "Too far away"
	end
	-- And the item must already be near that spot (no teleporting cargo across the ship).
	if (sroot.CFrame:PointToObjectSpace(root.Position) - pose.Position).Magnitude > 8 then
		return false, "Bring it closer to the spot"
	end
	local ok, reason = PlacementRules.validate(ship, def.Size, pose, { item })
	if not ok then
		return false, reason
	end
	-- Lash: snap to the exact pose and weld into the ship assembly.
	held[player] = nil
	clearHold(item)
	updateCarrySpeed(player, nil)
	-- Ownership first: the carrier was lent this item; welding a player-owned part into the hull would hand the WHOLE
	-- ship assembly to that client (measured: the drive then stalls against the client's simulation).
	root:SetNetworkOwner(nil)
	root.CFrame = world
	root.AssemblyLinearVelocity = sroot:GetVelocityAtPosition(world.Position)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "Lashing"
	weld.Part0 = sroot
	weld.Part1 = root
	weld.Parent = root
	setMassless(item, true)
	setGroup(item, GROUPS.Items)
	item:SetAttribute("Attached", true)
	item:SetAttribute("LashedBy", player.UserId)
	item.Parent = ship:FindFirstChild("Attached")
	sroot:SetNetworkOwner(nil)
	return true, nil
end

local function detach(player: Player, item: Model): (boolean, string?)
	local ship = shipOf(item)
	local root = rootOf(item)
	if not ship or not root then
		return false, "It isn't lashed"
	end
	local sroot = ship.PrimaryPart :: BasePart
	local proot = characterRoot(player)
	if not proot then
		return false, nil
	end
	local playerLocal = sroot.CFrame:PointToObjectSpace(proot.Position)
	local itemLocal = sroot.CFrame:PointToObjectSpace(root.Position)
	if (playerLocal - itemLocal).Magnitude > Config.Interaction.Reach + Config.Interaction.ServerReachSlack then
		return false, "Too far away"
	end
	local weld = root:FindFirstChild("Lashing")
	if weld then
		weld:Destroy()
	end
	setMassless(item, false)
	item:SetAttribute("Attached", nil)
	item:SetAttribute("LashedBy", nil)
	item.Parent = itemFolder
	root:SetNetworkOwner(nil)
	return true, nil
end

local function onItemAction(player: Player, action: unknown, item: unknown, a: unknown, b: unknown, c: unknown): (boolean, string?)
	-- Rate limit: a small burst bucket (8 actions/s) - unlash-then-grab is two calls back to back.
	local now = os.clock()
	local bucket = lastAction[player] or { tokens = 8, at = now }
	bucket.tokens = math.min(8, bucket.tokens + (now - bucket.at) * 8)
	bucket.at = now
	if bucket.tokens < 1 then
		return false, nil
	end
	bucket.tokens -= 1
	lastAction[player] = bucket
	if not isItem(item) then
		return false, nil
	end
	local model = item :: Model
	if action == "Grab" then
		return grab(player, model)
	elseif action == "Drop" then
		return drop(player, model, a, b, c)
	elseif action == "Attach" then
		return attach(player, model, a, b)
	elseif action == "Detach" then
		return detach(player, model)
	end
	return false, nil
end

-- Watchdog ---------------------------------------------------------------------------------------------------------
local function watchdog()
	for player, item in held do
		local root = rootOf(item)
		local proot = characterRoot(player)
		if not item.Parent or not root then
			held[player] = nil
			updateCarrySpeed(player, nil)
		elseif not proot or (root.Position - proot.Position).Magnitude > Config.Interaction.MaxHoldSeparation then
			release(player, item)
		end
	end
end

function ItemService.getHeld(player: Player): Model?
	return held[player]
end

function ItemService.start()
	local folder = workspace:FindFirstChild("Items")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Items"
		folder.Parent = workspace
	end
	itemFolder = folder :: Folder
	local remote = Remotes.get("ItemAction") :: RemoteFunction
	remote.OnServerInvoke = onItemAction
	Players.PlayerRemoving:Connect(function(player)
		local item = held[player]
		if item then
			release(player, item)
		end
		lastAction[player] = nil
	end)
	Players.PlayerAdded:Connect(function(player)
		player.CharacterRemoving:Connect(function()
			local item = held[player]
			if item then
				release(player, item)
			end
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterRemoving:Connect(function()
			local item = held[player]
			if item then
				release(player, item)
			end
		end)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc >= 0.25 then
			acc = 0
			watchdog()
		end
	end)
end

return ItemService
