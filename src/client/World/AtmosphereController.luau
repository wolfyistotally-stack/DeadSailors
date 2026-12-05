--!strict
-- Applies the current atmosphere on this client and fades between presets. The server only sets two workspace
-- attributes (AtmosphereBiome, AtmosphereTime; optional AtmosphereTransition seconds), so one string crosses the
-- network and every client blends locally at frame rate. Phase 2A drives them from the admin menu; Phase 2B's region
-- service will set the same attributes when the ship crosses a biome border.
--
-- Layers: LightingPresets (lighting, atmosphere, sky, clouds, grade, bloom, sun rays, water), the biome's particles in
-- a box around the camera (one emitter: ash, snow, spores, motes...), and the biome's ambient loop, cross-faded.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local LightingPresets = require(ReplicatedStorage.Shared.World.LightingPresets)
local Biomes = require(ReplicatedStorage.Shared.World.Biomes)

local AtmosphereController = {}

local current: LightingPresets.Preset = LightingPresets.get("OpenSea", "Day")
local from: LightingPresets.Preset = current
local target: LightingPresets.Preset = current
local t0 = 0
local duration = 0
local emitterPart: Part? = nil
local emitter: ParticleEmitter? = nil
local sounds: { [string]: Sound } = {}
local activeSound: Sound? = nil

local function setParticles(biomeId: string)
	local def = Biomes.get(biomeId)
	local p = def and def.Particles
	if not emitter or not emitterPart then
		return
	end
	if not p then
		emitter.Rate = 0
		return
	end
	emitter.Color = p.Color
	emitter.Size = p.Size
	emitter.Speed = p.Speed
	emitter.Lifetime = p.Lifetime
	emitter.Acceleration = p.Acceleration
	emitter.LightEmission = p.LightEmission
	emitter.Transparency = p.Transparency
	emitter.Rate = p.Rate
	emitterPart.Size = p.Spread
end

local function setSound(biomeId: string)
	local def = Biomes.get(biomeId)
	local amb = def and def.Ambient
	local nextSound: Sound? = nil
	if amb then
		nextSound = sounds[amb.SoundId]
		if not nextSound then
			local s = Instance.new("Sound")
			s.Name = "Ambience"
			s.SoundId = amb.SoundId
			s.Looped = true
			s.Volume = 0
			s.Parent = SoundService
			sounds[amb.SoundId] = s
			nextSound = s
		end
		nextSound:SetAttribute("TargetVolume", amb.Volume)
		if not nextSound.IsPlaying then
			nextSound:Play()
		end
	end
	activeSound = nextSound
end

local function retarget()
	local biome = workspace:GetAttribute("AtmosphereBiome") or "OpenSea"
	local time = workspace:GetAttribute("AtmosphereTime") or "Day"
	from = current
	target = LightingPresets.get(biome :: string, time :: string)
	t0 = os.clock()
	duration = (workspace:GetAttribute("AtmosphereTransition") :: number?) or 3
	setParticles(biome :: string)
	setSound(biome :: string)
end

function AtmosphereController.start()
	local part = Instance.new("Part")
	part.Name = "AtmosphereParticles"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(80, 30, 80)
	part.Parent = workspace.CurrentCamera
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds" -- soft round flecks (the default is a sparkle star)
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Bottom
	e.SpreadAngle = Vector2.new(30, 30)
	e.LockedToPart = false
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = part
	emitterPart, emitter = part, e

	-- apply the current state at once (no fade on join)
	retarget()
	current = target
	duration = 0
	LightingPresets.apply(current)
	for _, attr in { "AtmosphereBiome", "AtmosphereTime" } do
		workspace:GetAttributeChangedSignal(attr):Connect(retarget)
	end

	RunService.RenderStepped:Connect(function(dt)
		local cam = workspace.CurrentCamera
		if emitterPart and cam then
			emitterPart.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 12, 0))
		end
		if duration > 0 then
			local a = math.clamp((os.clock() - t0) / duration, 0, 1)
			local s = a * a * (3 - 2 * a)
			current = LightingPresets.lerp(from, target, s)
			LightingPresets.apply(current)
			if a >= 1 then
				duration = 0
				current = target
			end
		end
		-- ambience cross-fade (about 2 s)
		for _, snd in sounds do
			local goal = if snd == activeSound then (snd:GetAttribute("TargetVolume") :: number? or 0.3) else 0
			snd.Volume += (goal - snd.Volume) * math.min(1, dt * 1.5)
			if goal == 0 and snd.Volume < 0.01 and snd.IsPlaying then
				snd:Stop()
			end
		end
	end)
end

return AtmosphereController
