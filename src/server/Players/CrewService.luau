--!strict
-- Puts every character aboard the ship (spawn and respawn) and assigns collision groups. Ladders are climbed
-- physically on the client (LadderController); there is no teleport.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local ShipDefinitions = require(ReplicatedStorage.Shared.Ships.ShipDefinitions)

local CrewService = {}

local getShip: () -> Model? = function()
	return nil
end
local spawnCursor = 0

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
end

return CrewService
