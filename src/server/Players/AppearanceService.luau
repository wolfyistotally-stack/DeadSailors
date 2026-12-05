--!strict
-- Standardized crew: every character gets the same sailor body; only the player's own HEAD (and face) is kept from
-- their avatar. Accessories, clothing, body parts and body scales are replaced, so every crew member reads the same at
-- sea (and hitboxes stay identical for later combat).
local Players = game:GetService("Players")

local AppearanceService = {}

AppearanceService.Uniform = {
	Coat = Color3.fromRGB(38, 52, 74), -- navy pea coat (torso and arms)
	Trousers = Color3.fromRGB(46, 44, 42), -- dark canvas trousers
}

local function waitForAppearance(player: Player, timeout: number)
	local t0 = os.clock()
	while not player:HasAppearanceLoaded() and os.clock() - t0 < timeout do
		task.wait(0.1)
	end
end

function AppearanceService.standardize(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	waitForAppearance(player, 8)
	if player.Character ~= character or humanoid.Health <= 0 then
		return
	end
	local ok, current = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	local desc = Instance.new("HumanoidDescription")
	if ok and current then
		desc.Head = current.Head
		desc.Face = current.Face
		desc.HeadColor = current.HeadColor
		desc.MoodAnimation = current.MoodAnimation
	end
	-- Standard body: default R15 parts, neutral proportions, the crew uniform. No accessories or clothing assets.
	desc.Torso, desc.LeftArm, desc.RightArm, desc.LeftLeg, desc.RightLeg = 0, 0, 0, 0, 0
	desc.Shirt, desc.Pants, desc.GraphicTShirt = 0, 0, 0
	desc.HeightScale, desc.WidthScale, desc.DepthScale, desc.HeadScale = 1, 1, 1, 1
	desc.BodyTypeScale, desc.ProportionScale = 0, 0
	local u = AppearanceService.Uniform
	desc.TorsoColor = u.Coat
	desc.LeftArmColor = u.Coat
	desc.RightArmColor = u.Coat
	desc.LeftLegColor = u.Trousers
	desc.RightLegColor = u.Trousers
	local applied, err = pcall(function()
		humanoid:ApplyDescription(desc)
	end)
	if not applied then
		warn("[AppearanceService] could not standardize", player.Name, err)
	end
end

function AppearanceService.start()
	local function bind(player: Player)
		player.CharacterAdded:Connect(function(character)
			task.spawn(AppearanceService.standardize, player, character)
		end)
		if player.Character then
			task.spawn(AppearanceService.standardize, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(bind)
	for _, player in Players:GetPlayers() do
		bind(player)
	end
end

return AppearanceService
