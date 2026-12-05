--!strict
-- The prefab registry: every approved location (and the showcase galleries) in one table. The Phase 2B generator, the
-- development showcase and the admin menu all read THIS list; adding, removing or replacing a prefab is an edit here
-- plus its builder (server/World/Prefabs/Locations/*). Nothing else hard-codes prefab ids.
--
-- Prefab space: Y = 0 is the waterline, X/Z centred on the footprint, the main approach (dock, gate, beach) faces -Z.
--
-- Fields:
--   Id, DisplayName, Category, Description
--   Builder         "Module.function" in server/World/Prefabs/Locations (Variant is passed to it)
--   Variant         builder options (style, seed, layout switches); biome variants reuse a base builder with a Variant
--   Biomes          biome pools this prefab may appear in (shared/World/Biomes)
--   Size, Center    bounding box in prefab space (studs): spacing, streaming, generation footprint
--   Inspect         a safe standing spot (prefab space, looking at the location): admin teleport, showcase arrival
--   Docking         where a ship can stop or players can board ({ Kind, CFrame }); Dock markers inside the model add
--                   exact berths
--   Navigation      ClearRadius (keep the route this far away), Draft (water depth needed near the berth),
--                   BlocksShips (solid to hulls)
--   Generation      Enabled, Weight, Rarity, MinKm / MaxKm (route distance window), Unique (once per voyage),
--                   MinSpacing (studs to the next prefab), Placement ("RouteSide" | "OnRoute" | "Anchor" | "Fixed")
--   Vessel          for ship prefabs: State ("Destroyed" | "Derelict"), Capturable (future ship capture)
--   Variations      configurable variation notes for Phase 2B
--   Atmosphere      the biome preset the admin menu offers when teleporting here
--   Status          "Complete" | "Partial" (built but missing something, see Notes)
local PrefabRegistry = {}

export type Entry = {
	Id: string,
	DisplayName: string,
	Category: string,
	Description: string,
	Builder: string,
	Variant: { [string]: any }?,
	Biomes: { string },
	Size: Vector3,
	Center: Vector3?,
	Inspect: CFrame,
	Docking: { { Kind: string, CFrame: CFrame } }?,
	Navigation: { ClearRadius: number, Draft: number?, BlocksShips: boolean? }?,
	Generation: { Enabled: boolean, Weight: number?, Rarity: string?, MinKm: number?, MaxKm: number?, Unique: boolean?, MinSpacing: number?, Placement: string? }?,
	Vessel: { State: string, Capturable: boolean }?,
	Variations: { string }?,
	Atmosphere: string?,
	Status: string?,
	Notes: string?,
}

PrefabRegistry.Categories = {
	"Guaranteed",
	"Ordinary",
	"Settlement",
	"Vessel",
	"Rare",
	"Biome",
	"Modules",
	"Props",
	"Items",
}

PrefabRegistry.CategoryNames = {
	Guaranteed = "Guaranteed locations",
	Ordinary = "Ordinary islands",
	Settlement = "Settlements & hostile",
	Vessel = "Shipwrecks & vessels",
	Rare = "Rare & supernatural",
	Biome = "Biome variants",
	Modules = "Architectural modules",
	Props = "Environmental props",
	Items = "Physical items",
}

local function look(from: Vector3, at: Vector3): CFrame
	return CFrame.lookAt(from, at)
end

local OPEN = { "OpenSea" }

local entries: { Entry } = {
	-- Guaranteed ------------------------------------------------------------------------------------------------------
	{
		Id = "FortifiedHarbor",
		DisplayName = "Fortified Harbour (start & checkpoint)",
		Category = "Guaranteed",
		Description = "The floating walled city: a navigable canal between two quays of shops (general store, gunsmith, trading post, shipwright, medical shop, equipment & defences), sea gate, watchtowers. The start harbour and every checkpoint harbour are this one prefab.",
		Builder = "Harbor.fortified",
		Variant = { Role = "Checkpoint" },
		Biomes = { "OpenSea", "Volcanic", "Frozen", "Blood", "Ghost", "Enchanted", "Sunken" },
		Size = Vector3.new(250, 60, 300),
		Center = Vector3.new(0, 20, 0),
		Inspect = look(Vector3.new(-48, 7, 70), Vector3.new(-48, 8, 0)),
		Docking = { { Kind = "Berth", CFrame = CFrame.new(0, 0, 55) }, { Kind = "Gate", CFrame = CFrame.new(0, 0, -150) } },
		Navigation = { ClearRadius = 200, Draft = 30, BlocksShips = true },
		Generation = { Enabled = true, Rarity = "Guaranteed", Placement = "OnRoute", MinSpacing = 10000 },
		Variations = { "Role = Start: rear boom closed, the voyage begins in the canal", "Role = Checkpoint: rear gate open, ships sail straight through", "Shop inventory, lighting and banners are data, not geometry" },
		Atmosphere = "OpenSea",
		Status = "Complete",
	},
	{
		Id = "DagonIsland",
		DisplayName = "Dagon's Island",
		Category = "Guaranteed",
		Description = "A barren upheaval of black ooze from the sea floor: dead fish, bones, warped rock, a causeway to a vast carved monolith on a ridge above a deep pool, space for the creature.",
		Builder = "Landmarks.dagon",
		Biomes = { "Sunken", "Abyss" },
		Size = Vector3.new(560, 140, 560),
		Center = Vector3.new(0, 40, 0),
		Inspect = look(Vector3.new(0, 8, -230), Vector3.new(0, 40, 60)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -250) } },
		Navigation = { ClearRadius = 320, Draft = 6, BlocksShips = true },
		Generation = { Enabled = true, Rarity = "Guaranteed", Placement = "Anchor", Unique = true, MinKm = 55, MaxKm = 65 },
		Atmosphere = "Sunken",
		Status = "Complete",
	},
	{
		Id = "Rlyeh",
		DisplayName = "R'lyeh",
		Category = "Guaranteed",
		Description = "The drowned city at the end of the voyage: titanic leaning blocks and pillars at impossible angles, flooded avenues the ship can sail, a central stair to the great sealed door and the arena in front of it.",
		Builder = "Landmarks.rlyeh",
		Biomes = { "Abyss" },
		Size = Vector3.new(1100, 420, 1100),
		Center = Vector3.new(0, 150, 0),
		Inspect = look(Vector3.new(0, 6, 24), Vector3.new(0, 60, 200)), -- on the great stair, facing the door
		Docking = { { Kind = "Avenue", CFrame = CFrame.new(0, 0, -520) }, { Kind = "Stair", CFrame = CFrame.new(0, 0, 60) } },
		Navigation = { ClearRadius = 700, Draft = 30, BlocksShips = true },
		Generation = { Enabled = true, Rarity = "Guaranteed", Placement = "Anchor", Unique = true, MinKm = 80, MaxKm = 80 },
		Atmosphere = "Abyss",
		Status = "Complete",
	},

	-- Ordinary islands -------------------------------------------------------------------------------------------------
	{
		Id = "SmallIslandTrees",
		DisplayName = "Small Island: trees & rocks",
		Category = "Ordinary",
		Description = "A sandbar with palms, scrub and rocks. Driftwood and a few loose finds; a 30-second stop.",
		Builder = "Islands.smallTrees",
		Biomes = OPEN,
		Size = Vector3.new(110, 30, 100),
		Inspect = look(Vector3.new(0, 5, -44), Vector3.new(0, 4, 0)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -50) } },
		Navigation = { ClearRadius = 70, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 30, Rarity = "Common", Placement = "RouteSide", MinSpacing = 400 },
		Variations = { "seed: palm / rock layout", "Biome palette swaps the trees (pine, dead)" },
		Status = "Complete",
	},
	{
		Id = "SmallIslandShack",
		DisplayName = "Small Island: abandoned shack",
		Category = "Ordinary",
		Description = "One weathered shack on a low island with a jetty. A few enemies inside, fuel and a valuable or two.",
		Builder = "Islands.smallShack",
		Biomes = OPEN,
		Size = Vector3.new(110, 30, 110),
		Inspect = look(Vector3.new(-6, 5, -60), Vector3.new(0, 6, 0)),
		Docking = { { Kind = "Jetty", CFrame = CFrame.new(0, 0, -62) } },
		Navigation = { ClearRadius = 75, Draft = 6, BlocksShips = true },
		Generation = { Enabled = true, Weight = 30, Rarity = "Common", Placement = "RouteSide", MinSpacing = 400 },
		Status = "Complete",
	},
	{
		Id = "SmallIslandResources",
		DisplayName = "Small Island: wreckage & resources",
		Category = "Ordinary",
		Description = "Flotsam washed onto a spit: a stove-in boat, timber piles, coal sacks and a lean-to. Fuel-heavy.",
		Builder = "Islands.smallResources",
		Biomes = OPEN,
		Size = Vector3.new(120, 26, 90),
		Inspect = look(Vector3.new(0, 5, -40), Vector3.new(0, 4, 0)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -45) } },
		Navigation = { ClearRadius = 70, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 24, Rarity = "Common", Placement = "RouteSide", MinSpacing = 400 },
		Status = "Complete",
	},
	{
		Id = "SmallIslandHidden",
		DisplayName = "Small Island: hidden cache",
		Category = "Ordinary",
		Description = "A rocky islet with a cairn and an X of stones; a buried cache under the boulders on the far side.",
		Builder = "Islands.smallHidden",
		Biomes = OPEN,
		Size = Vector3.new(100, 34, 100),
		Inspect = look(Vector3.new(0, 6, -42), Vector3.new(0, 6, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -46) } },
		Navigation = { ClearRadius = 65, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 12, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 600 },
		Status = "Complete",
	},
	{
		Id = "FishermansIsland",
		DisplayName = "Fisherman's Island",
		Category = "Ordinary",
		Description = "A fisherman's shack on stilts, a long dock with a moored boat, drying nets, barrels and a smokehouse.",
		Builder = "Islands.fisherman",
		Biomes = OPEN,
		Size = Vector3.new(130, 30, 140),
		Inspect = look(Vector3.new(0, 6, -54), Vector3.new(0, 8, 12)),
		Docking = { { Kind = "Pier", CFrame = CFrame.new(10, 0, -70) } },
		Navigation = { ClearRadius = 90, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 18, Rarity = "Common", Placement = "RouteSide", MinSpacing = 500 },
		Status = "Complete",
	},
	{
		Id = "CaveIsland",
		DisplayName = "Cave Island",
		Category = "Ordinary",
		Description = "A rock dome with a dark sea-cave mouth; one short tunnel opens into a chamber with a side pocket.",
		Builder = "Islands.cave",
		Biomes = OPEN,
		Size = Vector3.new(150, 60, 150),
		Inspect = look(Vector3.new(0, 5, -70), Vector3.new(0, 8, -40)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -72) } },
		Navigation = { ClearRadius = 100, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 12, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 600 },
		Status = "Complete",
	},
	{
		Id = "LighthouseIsland",
		DisplayName = "Lighthouse Island",
		Category = "Ordinary",
		Description = "A rocky island under a tall striped lighthouse (enterable, ladders to the lamp gallery) with a keeper's cottage and a landing stage.",
		Builder = "Islands.lighthouse",
		Variant = { Style = "Weathered" },
		Biomes = OPEN,
		Size = Vector3.new(140, 80, 140),
		Inspect = look(Vector3.new(-10, 5, -62), Vector3.new(0, 30, 0)),
		Docking = { { Kind = "Landing", CFrame = CFrame.new(0, 0, -66) } },
		Navigation = { ClearRadius = 100, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 8, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 1500 },
		Status = "Complete",
	},
	{
		Id = "GraveyardIsland",
		DisplayName = "Graveyard Island",
		Category = "Ordinary",
		Description = "A crooked graveyard inside a broken stone wall, dead trees, open graves and a roofless chapel.",
		Builder = "Islands.graveyard",
		Biomes = { "OpenSea", "Ghost", "Blood" },
		Size = Vector3.new(130, 40, 130),
		Inspect = look(Vector3.new(0, 6, -56), Vector3.new(0, 6, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -60) } },
		Navigation = { ClearRadius = 90, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 10, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 800 },
		Atmosphere = "Ghost",
		Status = "Complete",
	},

	-- Settlements and hostile -------------------------------------------------------------------------------------------
	{
		Id = "FishingVillage",
		DisplayName = "Small Fishing Village",
		Category = "Settlement",
		Description = "Four fishing houses on a boardwalk around a cove, two piers, net racks and a smokehouse.",
		Builder = "Settlements.fishingVillage",
		Variant = { Style = "Weathered" },
		Biomes = OPEN,
		Size = Vector3.new(190, 40, 170),
		Inspect = look(Vector3.new(-30, 6, -34), Vector3.new(0, 8, 30)),
		Docking = { { Kind = "Pier", CFrame = CFrame.new(-30, 0, -80) }, { Kind = "Pier", CFrame = CFrame.new(40, 0, -78) } },
		Navigation = { ClearRadius = 120, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 10, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 1500 },
		Variations = { "Style: Weathered / Burned / Infected / Spectral (biome variants)" },
		Status = "Complete",
	},
	{
		Id = "MaritimeTown",
		DisplayName = "Large Abandoned Maritime Town",
		Category = "Settlement",
		Description = "Ten buildings on a harbour island: quay, warehouses, tavern, chapel, houses and a harbour office along two streets.",
		Builder = "Settlements.maritimeTown",
		Biomes = { "OpenSea", "Frozen", "Ghost" },
		Size = Vector3.new(300, 60, 270),
		Inspect = look(Vector3.new(0, 7, -110), Vector3.new(0, 8, 0)),
		Docking = { { Kind = "Quay", CFrame = CFrame.new(0, 0, -125) } },
		Navigation = { ClearRadius = 190, Draft = 10, BlocksShips = true },
		Generation = { Enabled = true, Weight = 4, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 4000 },
		Status = "Complete",
	},
	{
		Id = "PirateEncampment",
		DisplayName = "Pirate Encampment",
		Category = "Settlement",
		Description = "A beach camp behind a log palisade: tents, a watchtower, stockpiled barrels and crates, a fire pit, a beached skiff and the captain's tent with the strongbox.",
		Builder = "Settlements.pirateCamp",
		Biomes = { "OpenSea", "Volcanic" },
		Size = Vector3.new(170, 40, 160),
		Inspect = look(Vector3.new(0, 5, -70), Vector3.new(0, 6, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -76) } },
		Navigation = { ClearRadius = 110, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 8, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 2000 },
		Status = "Complete",
	},
	{
		Id = "PirateFortress",
		DisplayName = "Pirate Fortress",
		Category = "Settlement",
		Description = "A stone fort on a rock: water gate and landing, curtain walls with towers, an outer court and an inner keep, gun platforms, the treasure vault behind the keep.",
		Builder = "Settlements.pirateFortress",
		Biomes = { "OpenSea", "Volcanic", "Blood" },
		Size = Vector3.new(230, 70, 220),
		Inspect = look(Vector3.new(0, 6, -110), Vector3.new(0, 14, 0)),
		Docking = { { Kind = "Landing", CFrame = CFrame.new(0, 0, -108) } },
		Navigation = { ClearRadius = 150, Draft = 10, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000 },
		Status = "Complete",
	},
	{
		Id = "OilRig",
		DisplayName = "Offshore Oil Rig",
		Category = "Settlement",
		Description = "An early drilling platform on iron legs: boat landing and ladders, a lower deck with pumps and tanks, an upper deck with the derrick, the drill house and stacked fuel drums.",
		Builder = "Settlements.oilRig",
		Biomes = { "OpenSea", "Frozen", "Volcanic" },
		Size = Vector3.new(110, 110, 110),
		Inspect = look(Vector3.new(-26, 15, -26), Vector3.new(0, 20, 10)),
		Docking = { { Kind = "Landing", CFrame = CFrame.new(0, 0, -52) } },
		Navigation = { ClearRadius = 80, Draft = 20, BlocksShips = true },
		Generation = { Enabled = true, Weight = 6, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 3000 },
		Status = "Complete",
	},
	{
		Id = "NavalBase",
		DisplayName = "Abandoned Naval Base",
		Category = "Settlement",
		Description = "A walled coaling station and navy yard: concrete quay with a crane, two warehouses, barracks, an armoury, a coastal gun battery and a radio mast.",
		Builder = "Settlements.navalBase",
		Biomes = { "OpenSea", "Frozen" },
		Size = Vector3.new(280, 60, 240),
		Inspect = look(Vector3.new(0, 8, -105), Vector3.new(0, 10, 0)),
		Docking = { { Kind = "Quay", CFrame = CFrame.new(0, 0, -112) } },
		Navigation = { ClearRadius = 180, Draft = 14, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000 },
		Status = "Complete",
	},

	-- Vessels ------------------------------------------------------------------------------------------------------------
	{
		Id = "CargoShip",
		DisplayName = "Abandoned Cargo Ship",
		Category = "Vessel",
		Description = "A rust-streaked tramp steamer adrift: open cargo holds with ladders down, a midships bridge, tall funnel and derrick masts. Boarded from a hanging ladder and a low stern.",
		Builder = "Vessels.cargoShip",
		Variant = { Style = "Rust" },
		Biomes = { "OpenSea", "Frozen", "Ghost" },
		Size = Vector3.new(40, 60, 140),
		Center = Vector3.new(0, 14, 0),
		Inspect = look(Vector3.new(0, 15, -46), Vector3.new(0, 14, 20)),
		Docking = { { Kind = "Ladder", CFrame = CFrame.new(-18, 0, 10) } },
		Navigation = { ClearRadius = 90, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 6, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 3000 },
		Vessel = { State = "Derelict", Capturable = false },
		Notes = "Derelict but intact: a candidate for future ship capture (set Capturable when that system exists).",
		Status = "Complete",
	},
	{
		Id = "WreckedGunboat",
		DisplayName = "Wrecked Gunboat",
		Category = "Vessel",
		Description = "A shell-holed steel gunboat sunk by the stern and listing: broken mast, toppled funnel, a jammed bow gun, ammunition locker in the flooded aft cabin.",
		Builder = "Vessels.gunboat",
		Biomes = { "OpenSea", "Volcanic", "Frozen" },
		Size = Vector3.new(30, 34, 80),
		Center = Vector3.new(0, 8, 0),
		Inspect = look(Vector3.new(-14, 8, -26), Vector3.new(0, 6, 0)),
		Docking = { { Kind = "Deck", CFrame = CFrame.new(-10, 0, 18) } },
		Navigation = { ClearRadius = 60, Draft = 6, BlocksShips = true },
		Generation = { Enabled = true, Weight = 6, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 2500 },
		Vessel = { State = "Destroyed", Capturable = false },
		Status = "Complete",
	},
	{
		Id = "BeachedWreck",
		DisplayName = "Beached Shipwreck",
		Category = "Vessel",
		Description = "A wooden ship driven up a sandbar, heeled over with her back broken; climb in through the hull breach, walk the canted deck.",
		Builder = "Vessels.beachedWreck",
		Variant = { Style = "Weathered" },
		Biomes = OPEN,
		Size = Vector3.new(140, 40, 130),
		Inspect = look(Vector3.new(-30, 6, -40), Vector3.new(0, 8, 0)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -60) } },
		Navigation = { ClearRadius = 90, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 10, Rarity = "Common", Placement = "RouteSide", MinSpacing = 1500 },
		Vessel = { State = "Destroyed", Capturable = false },
		Variations = { "Style Charred (Volcanic) / Frozen (Frozen Sea)" },
		Status = "Complete",
	},
	{
		Id = "SurvivorRaft",
		DisplayName = "Abandoned Survivor Raft",
		Category = "Vessel",
		Description = "A lashed-together raft of barrels and planks with a scrap shelter and a few supplies. Low enough to swim to and climb aboard.",
		Builder = "Vessels.raft",
		Biomes = { "OpenSea", "Frozen", "Blood", "Ghost" },
		Size = Vector3.new(20, 12, 20),
		Inspect = look(Vector3.new(0, 4, -14), Vector3.new(0, 1, 0)),
		Docking = { { Kind = "Raft", CFrame = CFrame.new(0, 0, -8) } },
		Navigation = { ClearRadius = 20, BlocksShips = false },
		Generation = { Enabled = true, Weight = 16, Rarity = "Common", Placement = "OnRoute", MinSpacing = 600 },
		Vessel = { State = "Destroyed", Capturable = false },
		Status = "Complete",
	},

	-- Rare and supernatural ----------------------------------------------------------------------------------------------
	{
		Id = "GhostShip",
		DisplayName = "Ghost Ship",
		Category = "Rare",
		Description = "A three-masted ship that should have sunk a century ago: translucent rotting hull, tattered glowing sails, spectral lanterns and a fog that clings to her.",
		Builder = "Vessels.ghostShip",
		Biomes = { "Ghost" },
		Size = Vector3.new(36, 80, 110),
		Center = Vector3.new(0, 26, 0),
		Inspect = look(Vector3.new(-30, 14, -36), Vector3.new(0, 16, 0)),
		Docking = { { Kind = "Ladder", CFrame = CFrame.new(-15, 0, 6) } },
		Navigation = { ClearRadius = 80, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 4, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000, Unique = true },
		Vessel = { State = "Derelict", Capturable = false },
		Atmosphere = "Ghost",
		Status = "Complete",
	},
	{
		Id = "TempleIsland",
		DisplayName = "Ancient Temple Island",
		Category = "Rare",
		Description = "A jungle-grown stepped temple of green-black stone: a processional stair between carved pillars, an inner sanctum with the idol and altar, side shrines.",
		Builder = "Supernatural.temple",
		Biomes = { "OpenSea", "Sunken", "Abyss", "Enchanted" },
		Size = Vector3.new(200, 70, 200),
		Inspect = look(Vector3.new(0, 6, -88), Vector3.new(0, 20, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -95) } },
		Navigation = { ClearRadius = 130, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000 },
		Atmosphere = "Sunken",
		Status = "Complete",
	},
	{
		Id = "LeviathanGraveyard",
		DisplayName = "Leviathan Graveyard",
		Category = "Rare",
		Description = "Exposed seabed strewn with the skeletons of things far bigger than the ship: a ribcage you can sail beside and walk inside, a skull the size of a house, a spine running into the sea.",
		Builder = "Supernatural.leviathanGraveyard",
		Biomes = { "Sunken", "Abyss" },
		Size = Vector3.new(380, 120, 380),
		Center = Vector3.new(0, 40, 0),
		Inspect = look(Vector3.new(-60, 10, -150), Vector3.new(0, 40, 20)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -170) } },
		Navigation = { ClearRadius = 220, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000 },
		Atmosphere = "Sunken",
		Status = "Complete",
	},
	{
		Id = "ResearchFacility",
		DisplayName = "Abandoned Research Facility",
		Category = "Rare",
		Description = "An oceanographic station on piles: a laboratory hall with specimen tanks and a sounding winch, a wireless hut with a mast, a dive platform; something was being measured here.",
		Builder = "Supernatural.research",
		Biomes = { "OpenSea", "Frozen", "Sunken", "Abyss" },
		Size = Vector3.new(170, 50, 150),
		Inspect = look(Vector3.new(0, 8, -66), Vector3.new(0, 10, 10)),
		Docking = { { Kind = "Pier", CFrame = CFrame.new(-20, 0, -72) } },
		Navigation = { ClearRadius = 110, Draft = 8, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000, Unique = true },
		Status = "Complete",
	},
	{
		Id = "SunkenVillage",
		DisplayName = "Sunken Village",
		Category = "Rare",
		Description = "A drowned stone village: roofs and upper floors rising from the water, a leaning bell tower, walkways of fallen beams between the dry rooftops.",
		Builder = "Supernatural.sunkenVillage",
		Variant = { Style = "Sunken" },
		Biomes = { "Sunken", "Abyss", "Ghost" },
		Size = Vector3.new(190, 50, 190),
		Inspect = look(Vector3.new(0, 10, -70), Vector3.new(0, 8, 10)),
		Docking = { { Kind = "Rooftops", CFrame = CFrame.new(0, 0, -60) } },
		Navigation = { ClearRadius = 120, Draft = 6, BlocksShips = true },
		Generation = { Enabled = true, Weight = 5, Rarity = "Uncommon", Placement = "RouteSide", MinSpacing = 3000 },
		Atmosphere = "Sunken",
		Status = "Complete",
	},
	{
		Id = "CrystalIsland",
		DisplayName = "Crystal Island",
		Category = "Rare",
		Description = "Violet and cyan crystal spires burst through the rock, glowing at dusk; a crystal grotto holds the richest growths.",
		Builder = "Supernatural.crystal",
		Biomes = { "Enchanted" },
		Size = Vector3.new(150, 60, 150),
		Inspect = look(Vector3.new(0, 6, -64), Vector3.new(0, 10, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -70) } },
		Navigation = { ClearRadius = 100, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 6, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 3000 },
		Atmosphere = "Enchanted",
		Status = "Complete",
	},
	{
		Id = "TreasureIsland",
		DisplayName = "Treasure Island",
		Category = "Rare",
		Description = "A skull-shaped rock above a palm cove, a marked trail, a wrecked longboat and the hoard in the skull's mouth behind a rockfall.",
		Builder = "Supernatural.treasure",
		Variant = { Golden = false },
		Biomes = { "OpenSea" },
		Size = Vector3.new(170, 60, 170),
		Inspect = look(Vector3.new(0, 5, -72), Vector3.new(0, 14, 20)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -78) } },
		Navigation = { ClearRadius = 110, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 3, Rarity = "Rare", Placement = "RouteSide", MinSpacing = 6000 },
		Status = "Complete",
	},
	{
		Id = "ColossusIsland",
		DisplayName = "Island of the Colossus",
		Category = "Rare",
		Description = "A hooded colossus taller than any mast, half-buried in a steep island, one arm raised toward the deep; its broken hand lies on the beach. Visible from far away.",
		Builder = "Supernatural.colossus",
		Biomes = { "OpenSea", "Sunken", "Ghost", "Abyss" },
		Size = Vector3.new(220, 200, 220),
		Center = Vector3.new(0, 80, 0),
		Inspect = look(Vector3.new(0, 6, -96), Vector3.new(0, 70, 10)),
		Docking = { { Kind = "Beach", CFrame = CFrame.new(0, 0, -100) } },
		Navigation = { ClearRadius = 140, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 2, Rarity = "Legendary", Placement = "RouteSide", MinSpacing = 10000, Unique = true },
		Atmosphere = "Sunken",
		Status = "Complete",
	},
}

-- Biome variants (registered in their biome's pool; built from shared modules with biome styles and props).
local function biome(id: string, name: string, biomeId: string, builder: string, variant: any, desc: string, size: Vector3, inspect: CFrame, extra: any?): Entry
	local e: any = {
		Id = id,
		DisplayName = name,
		Category = "Biome",
		Description = desc,
		Builder = builder,
		Variant = variant,
		Biomes = { biomeId },
		Size = size,
		Inspect = inspect,
		Navigation = { ClearRadius = math.max(size.X, size.Z) * 0.65, Draft = 4, BlocksShips = true },
		Generation = { Enabled = true, Weight = 10, Rarity = "Common", Placement = "RouteSide", MinSpacing = 800 },
		Atmosphere = biomeId,
		Status = "Complete",
	}
	for k, v in extra or {} do
		e[k] = v
	end
	return e
end

local BIOME_ENTRIES = {
	-- Volcanic Sea
	biome("VolcanicIsland", "Volcanic Island", "Volcanic", "Biome.volcanicIsland", {}, "A smoking cinder cone with lava seams, black sand, an obsidian beach and a lava-lit fissure cave.", Vector3.new(220, 110, 220), look(Vector3.new(0, 6, -100), Vector3.new(0, 30, 0))),
	biome("BurnedVillage", "Burned Fishing Village", "Volcanic", "Settlements.fishingVillage", { Style = "Burned" }, "The fishing village after the ash fall: charred houses, collapsed roofs, embers and a fallen chimney.", Vector3.new(190, 40, 170), look(Vector3.new(-30, 6, -34), Vector3.new(0, 8, 30))),
	biome("CharredWreck", "Charred Shipwreck", "Volcanic", "Vessels.beachedWreck", { Style = "Burned" }, "A burned-out wreck on a black-sand bar, still smouldering.", Vector3.new(140, 40, 130), look(Vector3.new(-30, 6, -40), Vector3.new(0, 8, 0)), { Vessel = { State = "Destroyed", Capturable = false } }),
	biome("ObsidianRocks", "Obsidian Formations", "Volcanic", "Biome.obsidian", {}, "Glassy black obsidian columns and shards around a steaming vent; obsidian is a future valuable.", Vector3.new(130, 50, 130), look(Vector3.new(0, 5, -56), Vector3.new(0, 10, 0))),
	-- Frozen Sea
	biome("Icebergs", "Iceberg Field", "Frozen", "Biome.icebergs", {}, "A cluster of icebergs and growlers with a climbable flat-topped berg and an ice cave.", Vector3.new(220, 70, 220), look(Vector3.new(0, 8, -96), Vector3.new(0, 14, 0))),
	biome("SnowIsland", "Snow-Covered Island", "Frozen", "Biome.snowIsland", {}, "A snowbound island with frosted pines, a trapper's cabin and a frozen pond.", Vector3.new(160, 50, 150), look(Vector3.new(0, 6, -68), Vector3.new(0, 8, 0))),
	biome("FrozenWreck", "Frozen Shipwreck", "Frozen", "Vessels.beachedWreck", { Style = "Frozen" }, "A wreck locked in pack ice, snow drifted over the deck and icicles off the rails.", Vector3.new(140, 40, 130), look(Vector3.new(-30, 6, -40), Vector3.new(0, 8, 0)), { Vessel = { State = "Destroyed", Capturable = false } }),
	biome("PolarCamp", "Abandoned Polar Expedition Camp", "Frozen", "Biome.polarCamp", {}, "Snowed-in tents, a supply hut, sledges, a flag and a frozen-in expedition steamer's longboat.", Vector3.new(150, 40, 150), look(Vector3.new(0, 6, -66), Vector3.new(0, 6, 0))),
	-- Blood Sea
	biome("DeadForestIsland", "Dead Forest Island", "Blood", "Biome.deadForest", {}, "A forest of grey dead trees on crimson soil, a hanging-tree clearing and a hunter's lean-to.", Vector3.new(160, 50, 160), look(Vector3.new(0, 6, -70), Vector3.new(0, 10, 0))),
	biome("CrimsonIsland", "Crimson Island", "Blood", "Biome.crimsonIsland", {}, "Red rock stacks and blood-red pools, pulsing growths, an altar of bones.", Vector3.new(150, 50, 150), look(Vector3.new(0, 6, -66), Vector3.new(0, 10, 0))),
	biome("InfectedVillage", "Infected Fishing Village", "Blood", "Settlements.fishingVillage", { Style = "Infected" }, "The fishing village under quarantine: boarded windows, warning signs, crimson growth on every wall.", Vector3.new(190, 40, 170), look(Vector3.new(-30, 6, -34), Vector3.new(0, 8, 30))),
	biome("QuarantineShip", "Abandoned Quarantine Ship", "Blood", "Vessels.cargoShip", { Style = "Quarantine" }, "A hospital ship at anchor flying the yellow quarantine flag: sealed holds, sick-bay tents on deck, growth in the scuppers.", Vector3.new(40, 60, 140), look(Vector3.new(0, 15, -46), Vector3.new(0, 14, 20)), { Center = Vector3.new(0, 14, 0), Vessel = { State = "Derelict", Capturable = false } }),
	-- Ghost Sea
	biome("HauntedIsland", "Haunted Island", "Ghost", "Biome.hauntedIsland", {}, "Bleached trees, cold blue will-o'-wisps over a ruined manor and a mist-filled hollow.", Vector3.new(160, 50, 160), look(Vector3.new(0, 6, -70), Vector3.new(0, 10, 0))),
	biome("SpectralVillage", "Spectral Abandoned Village", "Ghost", "Settlements.fishingVillage", { Style = "Spectral" }, "The fishing village as a ghost: pale translucent houses, cold-lit windows, mist on the boardwalk.", Vector3.new(190, 40, 170), look(Vector3.new(-30, 6, -34), Vector3.new(0, 8, 30))),
	biome("HauntedLighthouse", "Haunted Lighthouse", "Ghost", "Islands.lighthouse", { Style = "Spectral", Haunted = true }, "The lighthouse burning a cold green lamp, its keeper's cottage fallen in.", Vector3.new(140, 80, 140), look(Vector3.new(-10, 5, -62), Vector3.new(0, 30, 0))),
	-- Enchanted Sea
	biome("BioluminescentIsland", "Bioluminescent Island", "Enchanted", "Biome.bioluminescent", {}, "Glowing mushrooms, luminous ferns and a lagoon lit from below; beautiful at night.", Vector3.new(160, 50, 160), look(Vector3.new(0, 6, -70), Vector3.new(0, 8, 0))),
	biome("GoldenTreasureIsland", "Golden Treasure Island", "Enchanted", "Supernatural.treasure", { Golden = true }, "Treasure Island in the Enchanted Sea: gilded rock, golden palms, the hoard spilling out of the skull.", Vector3.new(170, 60, 170), look(Vector3.new(0, 5, -72), Vector3.new(0, 14, 20))),
	biome("GlowingCoral", "Glowing Coral Reef", "Enchanted", "Biome.glowingCoral", {}, "A shallow reef of glowing coral heads breaking the surface around a sandbar.", Vector3.new(150, 30, 150), look(Vector3.new(0, 4, -62), Vector3.new(0, 2, 0))),
	-- Sunken Sea and Abyss
	biome("ExposedSeabed", "Exposed Seabed", "Sunken", "Biome.exposedSeabed", {}, "A stretch of sea floor lifted into the air: mud flats, stranded fish, a drowned anchor chain and a half-buried wreck rib.", Vector3.new(200, 30, 200), look(Vector3.new(0, 5, -86), Vector3.new(0, 4, 0)), { Biomes = { "Sunken", "Abyss" } }),
	biome("UnnaturalRocks", "Unnatural Rock Formations", "Abyss", "Biome.unnaturalRocks", {}, "Rock spires that lean and twist the wrong way, arches that don't line up, and a ring of standing stones.", Vector3.new(160, 80, 160), look(Vector3.new(0, 5, -70), Vector3.new(0, 20, 0)), { Biomes = { "Sunken", "Abyss" } }),
}
for _, e in BIOME_ENTRIES do
	table.insert(entries, e)
end

-- Showcase galleries (not generated): the building modules, prop categories and physical items laid out for review.
local galleries: { Entry } = {
	{ Id = "GalleryBuildings", DisplayName = "Modules: buildings", Category = "Modules", Description = "Every building module in its base style: shack, fishing house, maritime house, merchant, warehouse, tavern, chapel, long house.", Builder = "Galleries.buildings", Biomes = {}, Size = Vector3.new(300, 40, 70), Inspect = look(Vector3.new(-140, 4, -40), Vector3.new(-100, 6, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryStructures", DisplayName = "Modules: towers, walls & docks", Category = "Modules", Description = "Watchtower, stone tower, lighthouse tower, fort wall with gate, palisade, pier, walkway, tent, industrial platform, ancient columns and carvings.", Builder = "Galleries.structures", Biomes = {}, Size = Vector3.new(300, 60, 80), Inspect = look(Vector3.new(-140, 4, -46), Vector3.new(-100, 8, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryStyles", DisplayName = "Modules: biome styles", Category = "Modules", Description = "The same fishing house in every style: Weathered, Harbor, Abandoned, Burned, Frozen, Infected, Spectral, Sunken, Pirate, Military, Research.", Builder = "Galleries.styles", Biomes = {}, Size = Vector3.new(300, 30, 40), Inspect = look(Vector3.new(-140, 4, -30), Vector3.new(-100, 5, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryNature", DisplayName = "Props: nature", Category = "Props", Description = "Palms, broadleaf, pine and dead trees, bushes, rocks, coral and crystals.", Builder = "Galleries.nature", Biomes = {}, Size = Vector3.new(200, 30, 40), Inspect = look(Vector3.new(-90, 4, -26), Vector3.new(-60, 6, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryMaritime", DisplayName = "Props: harbour, storage & ruins", Category = "Props", Description = "Lanterns, bollards, anchors, signs, nets, buoys, oars, broken masts, lifeboats; barrels, crates, sacks; rubble, broken planks, ruined walls.", Builder = "Galleries.maritime", Biomes = {}, Size = Vector3.new(200, 20, 40), Inspect = look(Vector3.new(-90, 4, -26), Vector3.new(-60, 3, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryHorror", DisplayName = "Props: horror, industrial & treasure", Category = "Props", Description = "Gravestones, bones, skulls, idols, carvings, giant ribs; pipes, boiler, machinery, fuel tank, workbench, coal; gold piles.", Builder = "Galleries.horror", Biomes = {}, Size = Vector3.new(200, 30, 40), Inspect = look(Vector3.new(-90, 4, -26), Vector3.new(-60, 4, 0)), Generation = { Enabled = false }, Status = "Complete" },
	{ Id = "GalleryItems", DisplayName = "Physical items", Category = "Items", Description = "Every physical item definition spawned as a real, draggable item on display tables: cargo, fuel, valuables, furniture, defences.", Builder = "Galleries.items", Biomes = {}, Size = Vector3.new(120, 20, 40), Inspect = look(Vector3.new(-40, 4, -18), Vector3.new(-30, 3, 0)), Generation = { Enabled = false }, Status = "Complete" },
}
for _, e in galleries do
	table.insert(entries, e)
end

local byId: { [string]: Entry } = {}
for _, e in entries do
	assert(not byId[e.Id], "duplicate prefab id " .. e.Id)
	byId[e.Id] = e
end

PrefabRegistry.Entries = entries

function PrefabRegistry.get(id: string): Entry?
	return byId[id]
end

function PrefabRegistry.list(category: string?): { Entry }
	if not category then
		return entries
	end
	local out = {}
	for _, e in entries do
		if e.Category == category then
			table.insert(out, e)
		end
	end
	return out
end

-- Prefabs the generator may place in a biome (Generation.Enabled and the biome listed).
function PrefabRegistry.pool(biomeId: string): { Entry }
	local out = {}
	for _, e in entries do
		if e.Generation and e.Generation.Enabled and table.find(e.Biomes, biomeId) then
			table.insert(out, e)
		end
	end
	return out
end

return PrefabRegistry
