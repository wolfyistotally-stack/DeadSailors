--!strict
-- Puts every character aboard the ship (spawn and respawn), assigns collision groups, and handles the ladder
-- "Climb Aboard" fallback for swimmers (the trusses also allow ordinary climbing).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)

local CrewService = {}

local getShip: () -> Model? = function()
	return nil
end
local spawnCursor = 0
local climbAt: { [Player]: number } = {}

local function spawnAnchors(ship: Model): { CFrame }
	local def = ShipDefinitions.get(ship:GetAttribute("ShipId") :: string?)
	local list = {}
	for i = 1, 12 do
		local cf = def.Layout.Anchors["Spawn" .. i]
		if not cf then
			break
		end
		table.insert(list, cf)
	end
	return list
end

-- Places a character on the ship at a spawn anchor, moving with the deck.
local function placeAboard(character: Model)
	local ship = getShip()
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if not ship or not root or not ship.PrimaryPart then
		return
	end
	local anchors = spawnAnchors(ship)
	spawnCursor = spawnCursor % #anchors + 1
	local sroot = ship.PrimaryPart :: BasePart
	local target = sroot.CFrame * anchors[spawnCursor]
	local jitter = Vector3.new((math.random() - 0.5) * 1.5, 0, (math.random() - 0.5) * 1.5)
	local facing = sroot.CFrame.LookVector
	character:PivotTo(CFrame.lookAt(target.Position + jitter, target.Position + jitter + Vector3.new(facing.X, 0, facing.Z)))
	root.AssemblyLinearVelocity = sroot:GetVelocityAtPosition(target.Position)
end

local function onCharacter(player: Player, character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = Config.CollisionGroups.Characters
		end
	end
	character.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			d.CollisionGroup = Config.CollisionGroups.Characters
		end
	end)
	task.defer(placeAboard, character)
end

local function onClimbPrompt(prompt: ProximityPrompt, player: Player)
	local ladder = prompt:GetAttribute("Ladder") :: string?
	local ship = prompt:FindFirstAncestorWhichIsA("Model")
	if not ladder or not ship or not CollectionService:HasTag(ship, "Ship") then
		return
	end
	local now = os.clock()
	if now - (climbAt[player] or 0) < 1 then
		return
	end
	climbAt[player] = now
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local sroot = ship.PrimaryPart
	if not root or not humanoid or humanoid.Health <= 0 or not sroot then
		return
	end
	local def = ShipDefinitions.get(ship:GetAttribute("ShipId") :: string?)
	local base = sroot.CFrame * def.Layout.Anchors[ladder .. "Base"]
	local top = sroot.CFrame * def.Layout.Anchors[ladder .. "Top"]
	if (root.Position - base.Position).Magnitude > 16 + Config.Interaction.ServerReachSlack then
		return
	end
	local inward = (top.Position - base.Position) * Vector3.new(1, 0, 1)
	character:PivotTo(CFrame.lookAt(top.Position, top.Position + inward))
	root.AssemblyLinearVelocity = sroot:GetVelocityAtPosition(top.Position)
end

function CrewService.start(shipProvider: () -> Model?)
	getShip = shipProvider
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			onCharacter(player, player.Character)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		climbAt[player] = nil
	end)
	local function bind(ship: Instance)
		for _, d in ship:GetDescendants() do
			if d:IsA("ProximityPrompt") and d.Name == "ClimbPrompt" then
				d.Triggered:Connect(function(player)
					onClimbPrompt(d, player)
				end)
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("Ship"):Connect(bind)
	for _, ship in CollectionService:GetTagged("Ship") do
		bind(ship)
	end
end

return CrewService
