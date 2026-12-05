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
local LadderController = require(Client.Player.LadderController)
local CameraController = require(Client.Player.CameraController)
local DragController = require(Client.Interaction.DragController)
local AtmosphereController = require(Client.World.AtmosphereController)
local AdminPanel = require(Client.Admin.AdminPanel)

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
LadderController.start(HUD)
CameraController.start()
HelmController.start(HUD)
DragController.start(HUD)
AtmosphereController.start()
AdminPanel.start(HUD) -- development menu; only appears for players the server marks IsAdmin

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

print(`[{Config.GameName}] client started`)
