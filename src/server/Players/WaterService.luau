--!strict
-- Tracks who is in the sea, and for how long without a break. Sharks (Phase 2+) read getContinuousTime().
-- Detection is server-side and independent of the client's Humanoid state: a character counts as in the water when
-- its root is at/below the surface AND terrain water occupies the voxels around it (so standing on a low dock or the
-- deck never counts, and inland ponds later will).
--
-- Player attributes (read by the client HUD): InWater (bool), WaterSince (server time when the current swim began).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local WaterService = {}

local since: { [Player]: number } = {}
local listeners: { (Player, boolean) -> () } = {}

local function inWater(root: BasePart): boolean
	local p = root.Position
	if p.Y > Config.SeaLevel + Config.Water.SurfaceTolerance then
		return false
	end
	if p.Y < Config.SeaLevel - Config.World.OceanDepth - 8 then
		return false
	end
	-- 4x8x4 studs of voxels around the root (terrain resolution is 4).
	local min = Vector3.new(math.floor(p.X / 4) * 4, math.floor((p.Y - 4) / 4) * 4, math.floor(p.Z / 4) * 4)
	local region = Region3.new(min, min + Vector3.new(4, 8, 4))
	local ok, materials, occupancies = pcall(function()
		return workspace.Terrain:ReadVoxels(region, 4)
	end)
	if not ok then
		return false
	end
	local size = materials.Size
	for x = 1, size.X do
		for y = 1, size.Y do
			for z = 1, size.Z do
				if materials[x][y][z] == Enum.Material.Water and occupancies[x][y][z] > 0.3 then
					return true
				end
			end
		end
	end
	return false
end

local function update(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local wet = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and inWater(root)
	local was = since[player] ~= nil
	if wet and not was then
		since[player] = workspace:GetServerTimeNow()
		player:SetAttribute("WaterSince", since[player])
		player:SetAttribute("InWater", true)
	elseif not wet and was then
		since[player] = nil
		player:SetAttribute("WaterSince", nil)
		player:SetAttribute("InWater", false)
	end
	if wet ~= was then
		for _, fn in listeners do
			task.spawn(fn, player, wet)
		end
	end
end

-- Seconds the player has been in the water without leaving it (0 when dry).
function WaterService.getContinuousTime(player: Player): number
	local t = since[player]
	return if t then workspace:GetServerTimeNow() - t else 0
end

function WaterService.isInWater(player: Player): boolean
	return since[player] ~= nil
end

function WaterService.onChanged(fn: (Player, boolean) -> ())
	table.insert(listeners, fn)
end

function WaterService.start()
	Players.PlayerRemoving:Connect(function(player)
		since[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Config.Water.TrackInterval then
			return
		end
		acc = 0
		for _, player in Players:GetPlayers() do
			update(player)
		end
	end)
end

return WaterService
