# Dead Sailors — Environment prefabs (Phase 2A)

The approved location library, how it is built, and how to review it. Source of truth for ids and metadata:
`src/shared/World/PrefabRegistry.luau`. Builders: `src/server/World/Prefabs/Locations/*`.

## 1. Approved prefabs

All 49 locations below are built, placed in the showcase, and listed in the admin menu. "Builder" is
`Module.function` in `server/World/Prefabs/Locations`.

### Guaranteed locations

| Id | Name | Builder | Notes |
|---|---|---|---|
| `FortifiedHarbor` | Fortified harbour (start **and** checkpoint) | `Harbor.fortified` | One prefab. `Variant.Role = "Start"` closes the rear gate with a boom and leaves; `"Checkpoint"` opens it so ships sail straight through. The start harbour is placed at the voyage origin (`Config.StartHarbor`) and the steamship spawns in its canal. |
| `DagonIsland` | Dagon's Island | `Landmarks.dagon` | Black ooze flats, dead sea life, basalt columns and arches, a causeway to a ridge, the carved monolith, a flooded chasm behind it (Boss marker `Dagon`). |
| `Rlyeh` | R'lyeh | `Landmarks.rlyeh` | Outer ring of leaning titan blocks and pillars, a 100-stud flooded processional avenue, impossible towers and arches, a six-terrace acropolis with a monumental stair, a plaza (Encounter `FinalArena`) and the great sealed door (Boss marker `Cthulhu`). |

### Ordinary islands (Open Sea)

| Id | Name | Content |
|---|---|---|
| `SmallIslandTrees` | Small island: trees & rocks | Palms, scrub, rocks, driftwood. |
| `SmallIslandShack` | Small island: abandoned shack | One shack, a jetty with a lamp, barrels, crates. |
| `SmallIslandResources` | Small island: wreckage & resources | Stove-in boat, lean-to with coal sacks, timber, driftwood (fuel-heavy). |
| `SmallIslandHidden` | Small island: hidden cache | Cairn, an X of stones (the misdirection), the cache between the boulders behind (`Valuable Hidden Dig`). |
| `FishermansIsland` | Fisherman's island | Stilt shack with porch, long dock with a moored boat, smokehouse, nets, crab pots, two `FishingSpot` markers. |
| `CaveIsland` | Cave island | Rock dome, timbered sea-cave mouth, one tunnel, a chamber and a side pocket. |
| `LighthouseIsland` | Lighthouse island | 44-stud striped tower, four floors joined by ladders, lamp gallery with railing, keeper's cottage, landing stage. |
| `GraveyardIsland` | Graveyard island | Broken churchyard wall, rows of graves (some open, with skeleton spawns), dead trees, ruined chapel. |

### Settlements and hostile locations

| Id | Name | Content |
|---|---|---|
| `FishingVillage` | Small fishing village | Four houses round a cove, a stilted boardwalk, two piers, a smokehouse. Variants by `Variant.Style`. |
| `MaritimeTown` | Large abandoned maritime town | Ten buildings: two warehouses, harbour office, tavern, houses, chapel; a stone quay with a long pier, cobbled streets, a market square. |
| `PirateEncampment` | Pirate encampment | Log palisade, four tents and the captain's tent (strongbox), fire pit, stockpiles, the Boat Rivals watchtower, beached skiffs. |
| `PirateFortress` | Pirate fortress | Fort on a cliff rock: water landing and stair, curtain walls with walk stairs, four corner towers, gatehouse, gun platforms, barracks, keep, treasure vault (Boss marker `PirateCaptain`). |
| `OilRig` | Offshore oil rig | Four legs, lower deck (tanks, boiler, pumps, oil drums), upper drill deck with a lattice derrick and drill house, flare stack, boat landing with ladders, a jib crane. |
| `NavalBase` | Abandoned naval base | Concrete quay with crane, perimeter walls, two warehouses, barracks, naval office, brick armoury (weapon / ammo markers), coal bunkers, coastal gun battery, radio mast. |

### Shipwrecks and abandoned vessels

| Id | Name | Vessel state | Content |
|---|---|---|---|
| `CargoShip` | Abandoned cargo ship | Derelict (future capture candidate) | 110-stud tramp steamer (Blender hull), three open holds with ladders, bridge house and wheelhouse, funnel, masts and derricks, davits, a rope ladder over the side. |
| `WreckedGunboat` | Wrecked gunboat | Destroyed | 60-stud steel gunboat sunk by the stern and listing, slewed bow gun, smashed pilothouse, toppled funnel, broken mast, half-flooded ammunition cabin, shell holes, oil slick. |
| `BeachedWreck` | Beached shipwreck | Destroyed | Boat Rivals' pirate wreck heeled over on a sandbar, debris trail, broken mast, skiff. |
| `SurvivorRaft` | Abandoned survivor raft | Destroyed | Barrel raft with a sail shelter, a few supplies, a skeleton, a short rope ladder for swimmers. |

### Rare and supernatural

| Id | Name | Content |
|---|---|---|
| `GhostShip` | Ghost ship | Translucent three-master (Blender hull), tattered glowing sails, poop cabin, cyan lanterns, clinging mist (Boss marker `GhostCaptain`). Ghost Sea pool. |
| `TempleIsland` | Ancient temple island | Stepped pyramid with glyph bands, processional stair, columned sanctum with idol and altar, avenue of carved pillars, side shrines, jungle. |
| `LeviathanGraveyard` | Leviathan graveyard | Exposed seabed with a 200-stud spine, a walkable ribcage ~36 studs tall, a 56-stud skull (Blender), a second skeleton, teeth, dead fish. |
| `ResearchFacility` | Abandoned research facility | Station on piles: laboratory with specimen tanks and a lore board, wireless hut and mast, sounding winch, dive platform with a diving suit. |
| `SunkenVillage` | Sunken village | Stone houses drowned to their upper floors, sunken roof ridges, a leaning bell tower, beam walkways between the upper floors. |
| `CrystalIsland` | Crystal island | Violet / cyan crystal spires and clusters, a crystal grotto. Enchanted pool. |
| `TreasureIsland` | Treasure island | Boat Rivals skull rock and palm clusters, a torch-lit trail, the hoard behind a rockfall, a wrecked longboat. |
| `ColossusIsland` | Island of the Colossus | A ~150-stud hooded colossus (Blender) with a raised arm and tentacled hood, its broken hand on the beach, a stair to the plinth. |

### Biome-exclusive prefabs

| Biome | Ids |
|---|---|
| Volcanic | `VolcanicIsland`, `BurnedVillage` (FishingVillage, Burned), `CharredWreck` (BeachedWreck, Burned), `ObsidianRocks` |
| Frozen | `Icebergs`, `SnowIsland`, `FrozenWreck` (BeachedWreck, Frozen), `PolarCamp` |
| Blood | `DeadForestIsland`, `CrimsonIsland`, `InfectedVillage` (FishingVillage, Infected), `QuarantineShip` (CargoShip, Quarantine) |
| Ghost | `HauntedIsland`, `GhostShip` (shared), `SpectralVillage` (FishingVillage, Spectral), `HauntedLighthouse` (LighthouseIsland, Spectral + Haunted) |
| Enchanted | `BioluminescentIsland`, `CrystalIsland` (shared), `GoldenTreasureIsland` (TreasureIsland, Golden), `GlowingCoral` |
| Sunken / Abyss | `ExposedSeabed`, `TempleIsland` (shared), `SunkenVillage` (shared), `LeviathanGraveyard` (shared), `UnnaturalRocks` |

Variants reuse a base builder and change real geometry, not just colour: burned houses lose roof boards and smoke,
infected ones are boarded and quarantined with growth, spectral ones are translucent with cold-lit windows and mist,
the frozen wreck sits in pack ice under snow, the golden island gilds the skull and palms.

### Showcase galleries (not generated)

`GalleryBuildings`, `GalleryStructures`, `GalleryStyles` (one house in all 12 styles), `GalleryNature`,
`GalleryMaritime`, `GalleryHorror`, `GalleryItems` (every item definition as a real, draggable item).

## 2. Not approved / not built

No other prefab categories were created. Specifically: no furniture library (only the few fixtures a function needs:
shop counters and display stands, a bar, an altar, a workbench, specimen tanks); no extra shipwreck categories beyond
the four approved; no functional merchants, loot, enemies, hazards, fishing, encounters or ship capture (markers
only).

## 3. Prefab registry and markers

- **Prefab space:** Y = 0 is the waterline, X/Z centred on the footprint, the main approach (gate, dock, beach) faces -Z.
- **Registry fields** (`PrefabRegistry.Entry`): `Id`, `DisplayName`, `Category`, `Description`, `Builder`, `Variant`,
  `Biomes`, `Size`, `Center`, `Inspect`, `Docking`, `Navigation { ClearRadius, Draft, BlocksShips }`,
  `Generation { Enabled, Weight, Rarity, MinKm, MaxKm, Unique, MinSpacing, Placement }`, `Vessel { State, Capturable }`,
  `Variations`, `Atmosphere`, `Status`, `Notes`. `PrefabRegistry.pool(biome)` returns what a biome may generate.
- **Placing one:** `PrefabService.spawn(id, cframe, { Variant, Seed, Parent })` builds the Model, stamps its terrain
  and returns a record (`Model`, terrain ops, stats). `despawn` removes it and returns the area to open sea; `rebuild`
  does both. This is the call the Phase 2B generator will make.
- **Model attributes:** `PrefabId`, `Category`, `DisplayName`, `BoundsCenter`, `BoundsSize`, `BuildOk`, and for vessels
  `VesselState`, `Capturable`; tag `Prefab`.
- **Markers:** invisible Attachments on the prefab's `Markers` part (tag `PrefabMarkers`), attribute `MarkerType`:
  `Loot` (Tier, Tags), `Fuel` (Kind, Count), `Valuable` (Tier, Hidden, Cursed...), `Enemy` (Group, Max, Kind, Ranged,
  Dormant), `Boss` (Kind), `Merchant` (Shop), `Display` (Shop, Slot), `Dock` (Kind), `Encounter` (Kind, Radius),
  `Sound` (Kind), `Interaction` (Kind: Register, SellMat, Revive, FishingSpot, MountedWeapon, GuardPost, Lore).
  Nothing reads them yet; they are drawn by the admin menu only.

## 4. How prefabs are built

- **Parts** (Dead Rails' textured boxes): `Kit.luau` (geometry, ladders, stairs, signs, lanterns, emitters, markers,
  terrain ops), `Architecture.luau` (walls with openings, gable / shed / flat / pyramid roofs, houses and their named
  variants, towers, a hollow lighthouse tower, piers and walkways, fort walls, palisades, tents, industrial platforms,
  columns, carvings, stepped bases), `Props.luau` (nature, harbour, storage, ruins, horror, industrial, treasure),
  `Styles.luau` (12 material palettes with SnowCover / Charred / Damage / Overgrowth / Boarded / LitWindows flags).
- **Terrain** for land (`Landforms.luau`: lobed islands with graded beaches, hills, outcrops, paths, tunnels,
  chambers, mud flats), stamped by `TerrainStamp.luau`. Biome ground uses materials nothing else uses (terrain colours
  are global): Salt = crimson soil, Mud = Dagon's black-green ooze, Limestone = enchanted moss, Pavement = ghost
  ground, Asphalt = volcanic ash.
- **Meshes** where Blender is a real advantage: `tools/blender/build_propkit.py` (rocks, palms, trees, bushes, coral,
  crystals, icebergs, obsidian, bones, the leviathan skull, skull, idol, anchor, Dagon's monolith, the Colossus and
  its hand, R'lyeh's pillar / block / arch / tentacle, and three open-top hull shells built with Boat Rivals'
  parametric hull). Every mesh asset has a part-built fallback, so a prefab builds even without the upload.

### Mesh pipeline (prop kit)

1. `blender -b --factory-startup --python tools/blender/build_propkit.py -- [--render DIR --only a,b]` writes
   `assets/prefabs/propkit.blend`, `propkit.glb`, `propkit.json` (33 assets, 56 pieces, ~26k triangles).
2. Upload `propkit.glb` with Open Cloud (`POST /assets/v1/assets`, assetType Model; MCP scopes asset:read/write).
3. Insert the model in Studio, read every MeshPart's `MeshId` by name, save them in `assets/prefabs/propkit-ids.json`.
4. `node tools/meshes/gen_mesh_manifest.js <BoatRivals checkout>` writes `src/shared/World/MeshManifest.luau`
   (generated, do not edit). The server fetches meshes at runtime with `AssetService:CreateMeshPartAsync` (retrying),
   caches templates and clones them (`MeshLibrary.luau`); nothing is stored in the place. Studio's importer bakes a half
   turn into each mesh, undone by `ImportYaw = pi`.

Current upload: model asset **110377555301491** (`propkit-ids.json`).

## 5. Boat Rivals reuse

Boat Rivals (read-only clone of `feature/on-foot`, commit bc717e2) was not modified.

| Reused | Where |
|---|---|
| `pir_wreck` mesh kit | Beached wreck, charred and frozen wrecks (recoloured per style) |
| `pir_skull_rock`, `pir_palms` | Treasure island and the golden treasure island |
| `pir_crates` | Treasure dressing: pirate camp, treasure islands, large gold piles |
| `pir_watchtower` | Pirate encampment lookout (with a climb ladder added) |
| `pirate_skiff` | Rowing boats / lifeboats on beaches, piers and wrecks (recoloured weathered wood) |
| `pirate_fort_gun` | Pirate fortress gun platforms |
| `env_jib_crane`, `env_radio_mast` | Naval base crane; naval base and research station masts |
| `Hull` class and `ship_hull()` (`tools/blender/br_hull.py`) | Lines of the cargo ship, gunboat and sailing (ghost) hull shells |
| `MeshFetch` / `CampaignMeshes` loader design | `MeshLibrary.luau` (runtime fetch by id, retry, ImportYaw) |
| `shipkit.py` (Phase 1) | All Blender geometry helpers |

Reviewed and **not** used: the campaign `cargo_vessel` / `merchant_ship` (modern container ships), `ironclad_gunboat`,
destroyers and cruisers (modern warships), `env_*` town houses (bright modern colours), `env_fuel_tanks`, gantry crane
and tetrapods (modern concrete / hazard paint), `pir_shack_*`, `pir_hall`, `pir_fort` (solid cartoon shells with no
interiors; our locations need enterable buildings). Candidates for later: `pir_dock`, `pir_crane`, `env_tree_cluster_*`.

## 6. Biomes and atmosphere

`src/shared/World/Biomes.luau` (pools, particles, ambient sound, ground materials, future hazards / enemies / wildlife)
and `src/shared/World/LightingPresets.luau` (one preset per biome and time of day).

| Biome | Look (day) | Particles | Ambient |
|---|---|---|---|
| Open Sea | Warm pale haze swallowing the horizon, strong sun, light cloud (tuned against Dead Rails frames) | — | light blustery wind |
| Volcanic | Smoke-orange sky, ash haze, murky dark water; ember-red ambient at night | ash | lava rumble |
| Frozen | Low white sun, cold blue-grey haze, desaturated, steel-blue water | snow | airy wind |
| Blood | Moderate red grade (not Dead Rails' tiring full red), crimson water; the blood moon deepens it at night | red spores | deep drone |
| Ghost | Perpetual overcast dusk, pale cyan fog, heavily desaturated | glowing motes | slowed hollow wind |
| Enchanted | Golden-violet light, light haze, generous bloom for glowing things; violet night | glowing pollen | stream and birds |
| Sunken | Drowned green-grey light under heavy cloud | drifting dust | dark drone |
| Abyss | A sun that never rises far, violet-black haze, ink water; ambient kept above a readability floor | marine snow | dark drone |

Each biome has Day, Sunset and Night. Sunset and night are derived from the day look (warm low sun / moonlit blue)
with per-biome overrides, so a biome keeps its identity at night. Transitions: the server sets the workspace
attributes `AtmosphereBiome` / `AtmosphereTime` (optional `AtmosphereTransition` seconds) and every client blends the
presets (`client/World/AtmosphereController.luau`: lighting, sky, clouds, grade, water, the biome particle box round
the camera, a cross-faded ambient loop). Phase 2B's region service sets the same attributes.

## 7. Showcase and admin menu

- **Where:** east of the test sea (`Config.Showcase.Origin` 2600, 0, 1400), one row (or more) per category with a
  title, a name label over every prefab, and a timber hub platform (the "showcase spawn"). The start harbour stays at
  the voyage origin and is listed first.
- **Cost control:** every prefab is built once (in the background, about 30 s for all 56); only those within ~1,100
  studs of a player are in Workspace, the rest are parked in ServerStorage. The menu shows the live count (parts,
  lights, prefabs loaded near you). Islands' terrain stays.
- **Admin permissions** (`src/shared/Config.luau`, `Config.Admin`): `UserIds = { 105164951 }`, the place owner (read
  from `game.CreatorId` and the Studio login, not guessed). `AllowEveryoneInStudio = true` makes every player an admin
  in Studio test sessions only (`RunService:IsStudio()` is never true on Roblox servers). Every privileged action goes
  through the `AdminAction` RemoteFunction and is checked server-side (`server/Admin/AdminService.luau`), rate-limited.
- **Menu** (ADMIN button, top right; F2 toggles it): Fly (F3), Noclip (F4), 3rd-person camera, flight speed 10–400
  (−, slider, +; Shift doubles); WASD / thumbstick to move, Space up, Left Ctrl down. Prefab list from the registry
  with category chips and search, Previous / Teleport / Next (teleport lands on solid ground at the prefab's
  inspection point, facing it, and applies the prefab's atmosphere if "Auto on teleport" is on), Reset prefab,
  Showcase spawn, Back to ship. Atmosphere: Daytime / Sunset / Nighttime × the eight biomes, Default lighting.
  Inspect: loot / fuel markers, enemy markers, other markers, prefab bounds, live stats. Closing the menu keeps
  flight on. While the menu is open the mouse is free and the first-person camera stops turning.

## 8. Requirements for Phase 2B (procedural generation)

- Choose biome bands along the route (weights and `MinKm` in `Biomes.luau`), set `AtmosphereBiome` on entry, show
  the biome `Title` card.
- Place prefabs from `PrefabRegistry.pool(biome)` with `Generation` weights, rarity, `MinKm`/`MaxKm`, `Unique`,
  `MinSpacing`, `Placement` (RouteSide / OnRoute / Anchor), `Navigation.ClearRadius` off the route, approach (-Z) facing
  the route. Harbours (`FortifiedHarbor`, Role Checkpoint) every 10 km on the route; Dagon (55–65 km), R'lyeh (80 km).
- Stream prefabs by chunk (the showcase's park / unpark loop is the sketch) and clear terrain behind the ship
  (`PrefabService.despawn`). Terrain water over 80 km needs the planned chunked ocean.
- Feed the markers: loot tables per `Tier` / `Tags`, fuel by `Kind`, enemy groups, merchant inventories by `Shop`.
- Strip markers from client-replicated models in production (keep them server-side); the admin view can request them.
- Ship-capture: `Vessel.Capturable` and the `VesselState` attribute are ready.
