# Dead Sailors — Architecture (Phase 1 + Phase 2A)

Phase 2A (environment prefabs, atmosphere, development showcase and admin tools) is summarised in
"Phase 2A: prefabs, atmosphere, showcase, admin" at the end of this file; the full prefab catalogue, registry fields,
mesh pipeline, Boat Rivals reuse and Phase 2B requirements are in `docs/PREFABS.md`.

Rojo project (`default.project.json`):

| Source | Studio location |
|---|---|
| `src/shared` | `ReplicatedStorage.Shared` |
| `src/server` | `ServerScriptService.Server` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` |
| *(place only)* | `ReplicatedStorage.ShipMeshes.<ShipId>`: imported, textured MeshParts (Rojo cannot carry MeshIds) |

Lighting `Technology = Future` is set in the project file, because scripts can't write it.

## Module map

```
src/shared/
  Config.luau                      game-wide constants (sea level, test-world bounds, voyage readout, interaction reach, collision groups)
  Remotes.luau                     every remote, created by the server, awaited by clients
  Ships/ShipDefinitions.luau       ship classes: handling, telegraph orders, display conversion
  Ships/Steamship/Layout.luau      GENERATED - colliders, anchors, no-placement zones (hull space)
  Ships/Steamship/Mesh.luau        GENERATED - visual piece metadata
  Ships/Steamship/MeshData/*.luau  GENERATED - per-piece quantized geometry (EditableMesh fallback only)
  Items/ItemDefinitions.luau       item schema (physical + future economy fields)
  Items/ItemModels.luau            part-built placeholder item models (Root collider + welded decor)
  Placement/PlacementRules.luau    freeform lashing rules, shared by the client preview and the server check
  World/LightingPresets.luau       the look of a sea region (lighting, atmosphere, clouds, grade, water) + apply()
src/server/
  Main.server.luau                 boot: collision groups, remotes, test world, ship, items, crew, water
  World/TestWorld.luau             Phase 1 sea: terrain ocean, island with graded beach, dock (+ ladders), buoys
  Ship/ShipBuilder.luau            builds a ship Model from its Layout (one welded physics assembly)
  Ship/ShipService.luau            authoritative movement, helm ownership, telegraph, horn, ownership watchdog
  Items/ItemService.luau           spawn / grab / drop / lash / unlash, ownership lending, watchdog
  Players/CrewService.luau         spawn aboard, character collision group
  Players/AppearanceService.luau   standardized crew body (player's own head and face only)
  Players/WaterService.luau        who is in the sea and for how long (sharks read this later)
src/client/
  Main.client.luau                 boot, core GUI off, splash
  UI/Theme.luau, UI/HUD.luau       HUD (Dead Rails hierarchy, maritime skin), custom prompts, toasts, helm panel
  Ship/ShipMeshBuilder.luau        imported MeshParts -> else merged EditableMesh fallback
  Ship/ShipVisuals.luau            mesh, smoke, wake, spray, propeller/wheel animation, engine audio, dashboard, bow name
                                   letters (one per slot along the exported NameLine curve) and the stern name board
  Ship/HelmController.luau         captain input (telegraph steps, analog rudder), helm camera
  Player/PlatformController.luau   keeps airborne passengers in the deck's frame
  Player/LadderController.luau     physical ladder climbing (grab, climb, vault over the rail, step-off, let go)
  Player/CameraController.luau     locked first person everywhere; the view turns with the ship's hull
  Interaction/DragController.luau  hover, grab, carry, rotate, snap preview, lash/unlash, all devices
tools/
  blender/shipkit.py               Boat Rivals ship kit (lofted hulls, primitives, rendering)
  blender/ds_export.py             UVs, GLB export, generated Luau (Layout, Mesh, MeshData)
  blender/build_steamship.py       THE source of the steamship's shape, collision, anchors and zones
  textures/make_ship_textures.py   procedural tileable PBR textures (colour + normal)
assets/ships/steamship/            .blend, .glb, manifest.json, asset-ids.json
assets/ships/textures/             generated texture PNGs
```

## Ship pipeline

1. `py -I tools/textures/make_ship_textures.py` writes tileable textures.
2. `blender -b --factory-startup --python tools/blender/build_steamship.py -- --render <dir>` produces:
   - `steamship.blend` (textured materials) and a textured `steamship.glb`
   - `Layout.luau`, `Mesh.luau` and `MeshData/*`
   - preview renders
   One design function drives the hull, the colliders and the anchors, so they can't drift apart.
3. Upload `steamship.glb` through Open Cloud. This needs the MCP `asset:read` and `asset:write` scopes and the `assets/` folder approved. Then insert the result, move its MeshParts into `ReplicatedStorage.ShipMeshes.Steamship`, set `ImportYaw = 180`, and save the place. Record the IDs in `asset-ids.json`.
4. At runtime, clients clone those MeshParts (with their SurfaceAppearance textures) onto the server's collider skeleton. Studio's importer turns glTF geometry 180° about Y, and `ImportYaw` undoes that.
5. **Fallback.** If the uploaded meshes are missing, the client builds EditableMeshes from `MeshData` instead, untextured with vertex colours. A client can hold only **8 live EditableMeshes**, and a MeshPart loses its geometry if its EditableMesh is destroyed. So the 29 pieces are merged by material into 5–7 meshes. Published experiences must also enable EditableMesh in Game Settings → Security, and the place had this off when tested. If both paths fail, the colliders themselves are visible as a crude ship.

Collision is never the visual mesh. It's about 120 simple parts per ship: deck slices following the sheer, angled bulwark segments (including the transom), deckhouse boxes, roof rails, wheelhouse walls with door gaps, a wedge stair, a cylinder funnel, the forestay post, and small bitts. Each part has a `Role` attribute. `Role = "Ladder"` parts are not collision: they're thin, non-colliding, non-queryable climb volumes on each ladder's rung line, tagged `Ladder` with a `ClimbInward` attribute (see Ladders below).

**Camera occlusion.** Roblox's camera occlusion (Popper) only stops at parts that are opaque *and* raycast-visible. The colliders are invisible, so the client makes its opaque ship MeshParts `CanQuery`/`CanCollide` in the `CameraOccluder` collision group, which collides with nothing. The camera then stays out of the deckhouse and wheelhouse, while physics only ever sees the server's colliders.

## Ship physics (the moving platform)

- **One unanchored assembly.** All colliders are welded to `Root`, with `RootPriority 127` and density 1 so the sea neither lifts nor sinks the hull. The **server owns it**, re-asserted every second (see below).
- **ShipService** integrates the movement model in `PreSimulation`. The structure is Boat Rivals' BoatService: speed integrated toward a throttle target under acceleration limits, and yaw from steer × turn rate.
  - telegraph → engine power (mechanical lag) → speed (acceleration, coast and brake rates)
  - rudder → yaw rate, scaled by water flow (a little authority even when stopped)
- **How the hull is driven** (measured, three designs tried):
  - **Horizontal:** the server writes the horizontal velocity directly every step. A full-vector `LinearVelocity` often failed to move the hull from rest at all.
  - **Vertical:** a `LinearVelocity` restricted to the vertical line holds the waterline. It's a constraint solved together with contacts. Writing the vertical velocity every frame made the deck "buzz", and loose cargo slid up to 7 studs.
  - **Attitude:** an `AlignOrientation` holds the heading, plus cosmetic heel, bow-lift and a slow swell.
- Result: loose cargo moved at most 0.09 studs through a full-speed hard-turn and reverse cycle.
- When the hull is physically held back (land, a dock, a buoy), the integrated speed adopts the measured speed instead of pushing forever.
- Because the hull genuinely moves with velocity:
  - standing and walking humanoids ride it exactly, including in turns
  - loose cargo rides on friction
  - every client sees it through normal physics interpolation
  - Roblox replicates passengers coherently: a 200 ms round trip still put a passenger within 0.25 studs on the server
- **Ownership rule.** Never weld a client-owned part into the hull. A lashed item lent to a carrier, or a seated character, hands the whole ship assembly to that client, and the drive then stalls (measured). `ItemService.attach` returns the item to the server before welding, and `ShipService` checks ownership every second.

### Passengers off the deck

`PlatformController` (client) handles jumping and falling. Ladders have their own controller (see Ladders).

- **Measured behaviour:**
  - On a moving assembly a humanoid reports a floor-relative velocity: 0 while standing on a 30 studs/s deck.
  - A few frames after take-off the engine injects the floor velocity.
  - Air control then bleeds that momentum away in world space, which produced 11.5 studs of drift per jump.
- **The fix.** While a player is airborne over a ship, the controller owns horizontal motion:
  - the hull's frame-to-frame transform carries the character (translation and yaw)
  - the physics velocity is held to a deck-relative air velocity, steered toward `MoveDirection × WalkSpeed`
  - leaving the ship's footprint hands back real world momentum
- **Result:** 0.23–0.34 studs of drift per jump at 30 studs/s in a turn, both locally and at a 200 ms round trip.

### Helm

- One captain per ship, taken with the helm prompt.
- **The captain stands at the wheel.** There's no seat: a seat weld puts the character into the hull's assembly (see the ownership rule). Walking is locked server-side.
- Jumping, walking more than 6 studs off, dying or leaving releases the helm, and the telegraph returns to STOP. The hull then coasts down on `CoastDeceleration`, with no freeze and no autopilot.
- Only the captain's inputs are accepted:
  - rudder as an analog axis (`HelmInput`, unreliable, about 15 Hz, rate-limited, 0.6 s timeout)
  - telegraph as discrete orders (`HelmCommand`)
- Input comes from Humanoid `MoveDirection`, projected back onto the camera, so keyboard, gamepad and the touch thumbstick all work. Current builds no longer copy the PlayerModule into PlayerScripts.

## Items and freeform lashing

- **Authority:**
  - Loose items are **server-owned**.
  - **Grab** checks reach and that the item isn't already held, then lends ownership to the carrier. The server creates a `LinearVelocity` (world-space velocity servo) and an `AlignOrientation`; the carrier's client drives them every frame.
  - **Drop** sends the hull-space pose and the hull-relative velocity. The server re-applies the pose on the authoritative ship (cancelling view lag), gives back a capped toss velocity (26 studs/s), refuses poses that sink into the hull, and returns ownership to the server.
  - **Attach** (lash): only a held item can be lashed. The pose is hull-space and re-validated with `PlacementRules` on the server's ship. The item must already be within 8 studs of the spot. It's then welded to `Root`, massless, and server-owned.
  - **Detach** is reach-checked.
  - A watchdog drops any held item that's more than 20 studs from its holder.
  - Actions are rate-limited to a burst of 8 per second.
- **How carrying feels (DragController, modelled on Dead Rails):**
  - The camera is locked first person with a centre dot (see Camera), so the aim is the screen centre. Hold LMB on an item: it hangs from the exact point you clicked and follows the aim ray at the distance you grabbed it from, clamped to within 11 studs of your head and kept 2.6 studs out of your face. It lifts, swings over rails and collides with the world on the way. Release to drop it.
  - The servo is `frame velocity + error × gain`, capped at 42 studs/s relative. On a ship the frame is the hull you're standing on, so held cargo keeps pace with a 30 studs/s deck with no lag (measured: under 0.07 studs of wobble). Gain falls with mass (crate 13.8/s, deck gun about 10/s), so heavy things swing behind the cursor.
  - R: a tap rotates 45°, holding turns smoothly at 160°/s about Spin (ship up), Tip (camera right) or Roll (camera forward); T cycles the axis. The wheel changes the distance.
  - Pulled more than 9 studs off its target for 0.6 s (snagged on a wall), it slips out of your hands.
- **No mounting points.** `PlacementRules.validate` accepts any pose that:
  1. is within the ship's bounds
  2. sinks no more than 0.22 studs into the hull or other lashed cargo
  3. touches the ship or lashed cargo within 0.35 studs, so nothing floats
  4. doesn't trap a player
  There are no reserved areas: cargo may be lashed across a ladder, the stairs, a door or the helm. Blocking them is the crew's choice.
- **Lashing is where it rests.** The client judges the item's actual pose every 0.1 s. If it's hovering up to 1.6 studs above a surface, a block cast settles it straight down and a ghost box shows where Z will lash it. Green outline = Z lashes it; red = the reason is shown.
- Item schema fields for future phases: `FuelValue`, `Value`, `Rarity`, `Category`, `Tags`, and `Equipment {Kind, Functional, MountFacing}`. Mounted equipment such as turrets and harpoons will be items with `Equipment` and a system that drives them.

## Ladders

Every ladder (four on the hull, one up the deckhouse, two on the dock) is a climb volume tagged `Ladder`. `LadderController` (client) handles them all:

- **Grab:** walk or swim into a ladder (moving toward it within 2.9 studs of the rung line). The character eases onto the rungs over 0.18 s.
- **Climb:** push toward the ladder to go up (9 studs/s), away to go down (11 studs/s). The Humanoid is in the `Physics` state, and the controller sets the root's CFrame in the ladder's own frame plus the ladder's point velocity, so it works on a moving ship and replicates smoothly.
- **Top:** a 0.55 s vault along a curve that clears the rail, landing on the floor found by a raycast 3 studs past the rung line.
- **Step-off:** walking out over the rail at a ladder head for 0.2 s vaults down onto the ladder.
- **Let go:** Space pushes off. Climbing down into the sea lets go at the waterline, and climbing down onto a floor steps off.
- There are no teleports and no prompts. Swimming humanoids can't climb trusses, which is why ladders are volumes rather than `TrussPart`s.

## Camera

- **Locked first person everywhere** (deck, helm, ladders, water), with a centre dot drawn by the HUD that turns into a brass ring over anything usable, as in Dead Rails. `StarterPlayer.CameraMode = LockFirstPerson` is set in the project file, and `CameraController` re-applies it on the client.
- **The view turns with the ship.** Before the camera module runs each frame, the camera is turned by the hull's yaw since the last frame. The module reads its current look direction, so in a 13°/s turn your view and anything you carry stay fixed relative to the deck (measured: constant to 0.1°).
- **At the helm** the captain's eye is raised 0.6 studs (`Humanoid.CameraOffset`), so the bow shows over the wheel through the window. The helm prompt sits on the wheel hub, because first-person prompts only appear when they're on screen.

## Lighting

`LightingPresets.OpenSea` (applied by `TestWorld`) follows the Dead Rails recipe in `DEAD_RAILS_ANALYSIS.md` §0: warm late-afternoon sun through high cloud, a high ambient fill, a dense warm haze that dissolves the horizon, a light desaturating grade, low environment specular (matte surfaces), restrained bloom, and a deep, nearly opaque teal sea. A preset is one table, so later regions can blend between presets.

## Water

`WaterService` marks a player as in the water when their root is at or below the surface and terrain water occupies the voxels around it. It sets the player attributes `InWater` and `WaterSince`. `getContinuousTime()` is the shark hook. Swimmers get back aboard by climbing a ladder (see Ladders).

## Remotes

| Remote | Direction | Purpose |
|---|---|---|
| `HelmInput` | Unreliable, C→S | Rudder axis |
| `HelmCommand` | C→S | `Telegraph` index / `AllStop` / `Horn` / `Leave` |
| `ShipFX` | S→C | Horn, telegraph bell |
| `ItemAction` | RemoteFunction | Grab / Drop (pose + toss) / Attach / Detach |
| `Notify` | S→C | Toasts |

## Collision groups

`Ship`, `Characters`, `Items`, `HeldItems` and `CameraOccluder`. `HeldItems` doesn't collide with `Characters`, so a carried object never shoves people (or lifts its carrier). `CameraOccluder` collides with nothing.

## Studio testing hooks

- **Test drive:** set the ship model attributes `DebugTelegraph`, `DebugSteer` and `DebugUntil` (server time). This only works in Studio.
- **Touch layout:** set the player attribute `ForceTouchUI` to show the phone HUD with a keyboard attached.

## Phase 2A: prefabs, atmosphere, showcase, admin

### Module map (new)

```
src/shared/
  World/PrefabRegistry.luau        every approved prefab + showcase gallery, with generation / navigation / docking metadata
  World/Biomes.luau                the eight biomes: prefab pools, particles, ambient loops, ground materials, future fields
  World/LightingPresets.luau       Day / Sunset / Night preset per biome, lerp() for transitions, apply()
  World/MeshManifest.luau          GENERATED (tools/meshes/gen_mesh_manifest.js) - uploaded mesh assets prefabs can place
  Items/ItemDefinitions.luau       + loot items: Sack, CoalSack, Driftwood, Firewood, OilCan, GoldBar, Silverware, Jewelry,
                                   Goblet, Painting, Idol (same physical item system; selling / burning not yet)
src/server/
  World/PrefabService.luau         spawn(id, cframe, opts) / despawn / rebuild: builder + terrain + attributes
  World/TerrainStamp.luau          applies / clears prefab terrain ops; global terrain material colours (biome ground)
  World/Showcase.luau              dev showcase layout, background build, proximity streaming (park in ServerStorage)
  World/Prefabs/Kit.luau           construction kit (parts, ladders, stairs, signs, lights, emitters, markers, terrain, meshes)
  World/Prefabs/Styles.luau        12 material palettes + style flags
  World/Prefabs/Architecture.luau  modular buildings, towers, docks, walls, platforms, ancient stone
  World/Prefabs/Props.luau         static props (nature, harbour, storage, ruins, horror, industrial, treasure)
  World/Prefabs/Landforms.luau     terrain islands, hills, paths, tunnels, chambers, flats
  World/Prefabs/Hulls.luau         derelict hull lines (shared numbers with the Blender kit) + part decks / colliders
  World/Prefabs/MeshLibrary.luau   runtime mesh fetch (CreateMeshPartAsync, retry), template cache, placement
  World/Prefabs/Locations/*.luau   Harbor, Islands, Settlements, Vessels, Supernatural, Landmarks, Biome, Galleries
  Admin/AdminService.luau          server-side admin permissions and actions (AdminAction RemoteFunction)
src/client/
  World/AtmosphereController.luau  blends presets from workspace attributes; biome particles and ambient loop
  Admin/AdminPanel.luau            top-right ADMIN menu
  Admin/FlightController.luau      admin flight and noclip
  Admin/MarkerView.luau            marker / bounds adornments
tools/
  blender/build_propkit.py         THE source of the prop kit meshes (and hull shells); br_hull.py = Boat Rivals Hull
  meshes/gen_mesh_manifest.js      propkit.json + propkit-ids.json + reused Boat Rivals ids -> MeshManifest.luau
  sync/sync.project.json           Rojo project for the Studio sync bundle (see below)
assets/prefabs/                    propkit.blend / .glb / .json, propkit-ids.json
```

### Start harbour and ship spawn

`Main.server` spawns `FortifiedHarbor` (Role Start) at `Config.StartHarbor.Origin` and the steamship at the
harbour's berth (`Harbor.Berth`, canal centre, bow toward the sea gate). The berth's finger piers end 3.4 studs from
the hull at the ship's aft and fore hull ladders, so players climb the ship's ladders from the pier or hop the rail.
Measured: full ahead from the berth, the ship clears the sea gate at ~26 studs/s with no contact (drift <= 0.2 studs).

### Prefab construction rules

- A builder writes in prefab space through a Kit; solid parts collide, `detail` parts don't (no collision, no
  queries, small ones cast no shadow). Players walk on simple boxes; meshes are visual except rocks, sculptures and
  bones (Hull fidelity) and the Boat Rivals wreck / skull rock (Default fidelity).
- Interiors are empty rooms with markers (Dead Rails' philosophy). Fixtures only where a function needs one.
- Ladders are the Phase 1 climb volumes (tag `Ladder`, `ClimbInward` = +X of the volume).
- Lights: one per shop, a few lanterns per location, none on most islands. Particles: low-rate smoke / mist / plumes.
- No scripts inside prefabs.

### Studio sync when the Rojo plugin is disconnected

The Rojo server can be running while the Studio plugin has stopped pulling (it happened this phase after a temp
module was added and removed). Without HTTP access from Studio to localhost, the fallback is:
`rojo build tools/sync/sync.project.json -o assets/_sync/sync.rbxm`, upload it as a new revision of the private model
asset 99875745325484 (`PATCH /assets/v1/assets/99875745325484`), insert it in Studio, and move its `Shared` /
`Server` / `Client` children into `ReplicatedStorage.Shared`, `ServerScriptService.Server` and
`StarterPlayerScripts.Client`. Reconnecting the Rojo plugin (localhost:34879) makes this unnecessary.
