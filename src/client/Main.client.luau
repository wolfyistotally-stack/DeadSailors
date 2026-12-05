--!strict
-- Dead Sailors client entry point (Phase 1).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local Config = require(ReplicatedStorage.Shared.Config)

local Client = script.Parent
local HUD = require(Client.UI.HUD)
local ShipVisuals = require(Client.Ship.ShipVisuals)
local HelmController = require(Client.Ship.HelmController)
local PlatformController = require(Client.Player.PlatformController)
local DragController = require(Client.Interaction.DragController)

local player = Players.LocalPlayer

-- Our own health bar and hotbar replace Roblox's (Dead Rails keeps the screen this clean too).
for _, core in { Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack } do
	pcall(function()
		StarterGui:SetCoreGuiEnabled(core, false)
	end)
end

HUD.start(PlatformController.currentShip)
ShipVisuals.start()
PlatformController.start()
HelmController.start(HUD)
DragController.start(HUD)

-- A splash when going into the sea (the server decides who is in the water).
local SPLASH = "rbxassetid://9119675619" -- Surfacing Splash (ProSoundEffects)
player:GetAttributeChangedSignal("InWater"):Connect(function()
	if player:GetAttribute("InWater") then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local s = Instance.new("Sound")
			s.SoundId = SPLASH
			s.Volume = 0.8
			s.Parent = root
			s:Play()
			s.Ended:Once(function()
				s:Destroy()
			end)
		end
	end
end)

-- Swim-to-climb: a swimming Humanoid never switches to climbing on a truss, so swimming INTO a ladder (any device)
-- triggers that ladder's "Climb Aboard" prompt, exactly as holding E would.
local RunService = game:GetService("RunService")
local climbAcc, lastClimb = 0, 0
RunService.Heartbeat:Connect(function(dt)
	climbAcc += dt
	if climbAcc < 0.15 then
		return
	end
	climbAcc = 0
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid:GetState() ~= Enum.HumanoidStateType.Swimming or os.clock() - lastClimb < 1.5 then
		return
	end
	local move = humanoid.MoveDirection
	if move.Magnitude < 0.5 then
		return
	end
	for _, prompt in game:GetService("CollectionService"):GetTagged("Ship") do
		for _, p in prompt:GetDescendants() do
			if p:IsA("ProximityPrompt") and p.Name == "ClimbPrompt" and p.Parent and p.Parent:IsA("Attachment") then
				local to = (p.Parent :: Attachment).WorldPosition - root.Position
				local flat = Vector3.new(to.X, 0, to.Z)
				if flat.Magnitude < 4.5 and (flat.Magnitude < 1 or move:Dot(flat.Unit) > 0.3) then
					lastClimb = os.clock()
					p:InputHoldBegin()
					task.delay(p.HoldDuration + 0.15, function()
						p:InputHoldEnd()
					end)
					return
				end
			end
		end
	end
end)

print(`[{Config.GameName}] client started`)
