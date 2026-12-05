# Roadmap

## Phase 1: Technical foundation ✅

Done:
- Steamship built in Blender and imported textured.
- Physics ship with helm and telegraph.
- Moving-platform passengers.
- Physical items with freeform lashing.
- Swimming and boarding.
- HUD.
- Steamship audiovisual feedback.
- Dev test sea.

See DEVELOPMENT_LOG.md.

## Phase 2A: Prefabs, atmosphere, showcase ✅

The approved environment library (49 locations + 7 galleries), the start / checkpoint harbour, the Blender prop kit,
Boat Rivals reuse, 8 biome atmospheres x day / sunset / night, the development showcase and the admin menu. See
`docs/PREFABS.md` and DEVELOPMENT_LOG.md.

## Phase 2B: Procedural generation (next, after the owner's prefab review)

Requirements are listed in `docs/PREFABS.md` section 8: biome bands and title cards, weighted prefab placement from
`PrefabRegistry.pool`, harbours every 10 km, Dagon and R'lyeh anchors, chunk streaming and terrain cleanup, marker
consumers (loot, fuel, enemies, merchants), server-side markers.

## Phase 2: Harbour and the working ship

- **Phase 2 kickoff checks:**
  - a manual multi-client test (Studio "Clients and Servers")
  - reconnect Rojo
  - re-add the rope puddings
  - a keel skirt collider
  - a captain's wheel-holding animation
- **Fortified floating harbour city:** start hub, shops, shipyard UI shell.
- **Furnace:**
  - items burn from `FuelValue`
  - the boiler pressure gauge
  - fuel consumption only while moving (Dead Rails rule)
  - throttle tied to pressure
- **Economy:** registers or sell mats, cash, prices from `ItemDefinitions.Value`.
- **First functional equipment:** port the Boat Rivals minigun turret as an `Equipment.Kind = "Turret"` item. It's driven when lashed and manned.

## Phase 3: The route

- An origin-centred 80 km route (±40k studs) with chunked, deterministic island and structure generation.
- Harbours every ~10 km.
- Distance readout from route projection.
- Day/night cycle, fog and regions.

## Phase 4: Threats

- Sharks: read `WaterService.getContinuousTime`.
- Skeletons and pirates that board from the water or from ships.
- The infected.
- A spawn director with budgets by distance, time and noise.
- Ship damage and repair.

## Phase 5: Ships and progression

- Capturable and discoverable ships: new `ShipDefinitions` entries plus a Blender build each.
- Shipyard progression and persistence.

## Phase 6: The deep

- Dagon's island.
- The Kraken boundary at the edges of the playable band.
- R'lyeh and Cthulhu finale.
