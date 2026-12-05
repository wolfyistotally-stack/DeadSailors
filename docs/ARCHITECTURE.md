# Dead Sailors — Architecture (Phase 1)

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
src/server/
  Main.server.luau                 boot: collision groups, remotes, test world, ship, items, crew, water
  World/TestWorld.luau             Phase 1 sea: terrain ocean, island with graded beach, dock, buoys, lighting
  Ship/ShipBuilder.luau            builds a ship Model from its Layout (one welded physics assembly)
  Ship/ShipService.luau            authoritative movement, helm ownership, telegraph, horn, ownership watchdog
  Items/ItemService.luau           spawn / grab / drop / lash / unlash, ownership lending, watchdog
  Players/CrewService.luau         spawn aboard, character collision group, ladder "Climb Aboard"
  Players/AppearanceService.luau   standardized crew body (player's own head and face only)
  Players/WaterService.luau        who is in the sea and for how long (sharks read this later)
src/client/
  Main.client.luau                 boot, core GUI off, splash, swim-into-ladder assist
  UI/Theme.luau, UI/HUD.luau       HUD (Dead Rails hierarchy, maritime skin), custom prompts, toasts, helm panel
  Ship/ShipMeshBuilder.luau        imported MeshParts -> else merged EditableMesh fallback
  Ship/ShipVisuals.luau            mesh, smoke, wake, spray, propeller/wheel animation, engine audio, dashboard, name boards
  Ship/HelmController.luau         captain input (telegraph steps, analog rudder), helm camera
  Player/PlatformController.luau   keeps airborne/climbing passengers in the deck's frame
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

Collision is never the visual mesh. It's about 120 simple parts per ship: deck slices following the sheer, angled bulwark segments, deckhouse boxes, roof rails, wheelhouse walls with door gaps, a wedge stair, a cylinder funnel, trusses at the ladders, and small bitts. Each part has a `Role` attribute.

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

`PlatformController` (client) handles jumping, falling and climbing.

- **Measured behaviour:**
  - On a moving assembly a humanoid reports a floor-relative velocity: 0 while standing on a 30 studs/s deck.
  - A few frames after take-off the engine injects the floor velocity.
  - Air control then bleeds that momentum away in world space, which produced 11.5 studs of drift per jump.
- **The fix.** While a player is airborne or climbing over a ship, the controller owns horizontal motion:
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
  - **Grab** checks reach and that the item isn't already held, then lends ownership to the carrier. The carrier's client steers server-created `AlignPosition`/`AlignOrientation` targets.
  - **Drop** sends the hull-space pose. The server re-applies it on the authoritative ship (cancelling view lag), refuses poses that sink into the hull, and returns ownership to the server.
  - **Attach** (lash): only a held item can be lashed. The pose is hull-space and re-validated with `PlacementRules` on the server's ship. The item is then welded to `Root`, massless, and server-owned.
  - **Detach** is reach-checked.
  - A watchdog drops any held item that's more than 20 studs from its holder.
  - Actions are rate-limited to a burst of 8 per second.
- **No mounting points.** `PlacementRules.validate` accepts any pose that:
  1. is within the ship's bounds
  2. stays out of the no-place zones (helm, wheelhouse doors, stairs, ladders, furnace mouth)
  3. sinks no more than 0.22 studs into the hull or other lashed cargo
  4. touches the ship or lashed cargo within 0.35 studs, so nothing floats
  5. doesn't trap a player
  The client uses the same function for the green/red preview.
- Item schema fields for future phases: `FuelValue`, `Value`, `Rarity`, `Category`, `Tags`, and `Equipment {Kind, Functional, MountFacing}`. Mounted equipment such as turrets and harpoons will be items with `Equipment` and a system that drives them.

## Water

`WaterService` marks a player as in the water when their root is at or below the surface and terrain water occupies the voxels around it. It sets the player attributes `InWater` and `WaterSince`. `getContinuousTime()` is the shark hook. On the client, swimming into a ladder triggers its Climb Aboard prompt, because swimming humanoids don't climb trusses.

## Remotes

| Remote | Direction | Purpose |
|---|---|---|
| `HelmInput` | Unreliable, C→S | Rudder axis |
| `HelmCommand` | C→S | `Telegraph` index / `AllStop` / `Horn` / `Leave` |
| `ShipFX` | S→C | Horn, telegraph bell |
| `ItemAction` | RemoteFunction | Grab / Drop / Attach / Detach |
| `Notify` | S→C | Toasts |

## Collision groups

`Ship`, `Characters`, `Items` and `HeldItems`. Only `HeldItems` doesn't collide with `Characters`, so a carried object never shoves people.

## Studio testing hooks

- **Test drive:** set the ship model attributes `DebugTelegraph`, `DebugSteer` and `DebugUntil` (server time). This only works in Studio.
- **Touch layout:** set the player attribute `ForceTouchUI` to show the phone HUD with a keyboard attached.
