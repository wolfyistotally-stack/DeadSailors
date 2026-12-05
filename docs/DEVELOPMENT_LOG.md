# Dead Sailors — Development Log

## Phase 1: technical foundation (2026-12-05)

### Built

**Steamship:**
- Built in Blender from code: `tools/blender/build_steamship.py`, using the Boat Rivals ship kit.
- v1 was a long, low tug. After owner review (not detailed enough, not the reference's shape or texture) it was rebuilt as v2 to follow `Steamboat reference.png`:
  - a deep hull with a strong sheer up to a tall flared bow, and a wide raised transom
  - rusty, plated black topsides over red antifouling
  - a rounded white deckhouse with portholes, life rings, doors and a side ladder
  - a railed roof deck carrying a planked wooden wheelhouse with searchlight, radio box, mast and stays
  - a fat black funnel with a striped red band, emblem, whistle and steam pipe
  - bitts, fairleads, tyre fenders, bulwark stays, anchors, a stern flag and a jackstaff
  - procedural weathered PBR textures (rust bleed, grime runs, chipped paint, plank grain)
- Size: 70 × 26 studs, 28.6k triangles across 29 material pieces.
- Uploaded through Open Cloud as asset **138124260492181**, which superseded the first upload, 127605261797375. Stored as textured MeshParts in `ReplicatedStorage.ShipMeshes.Steamship`.
- About 120 generated simple colliders, plus anchors and no-place zones.
- Fixes found by walk-testing: the wheelhouse doors moved to the back wall either side of the funnel, the deckhouse was lengthened for a stair-head landing, and the chart table that blocked the port door was removed.

**Ship physics and helm:** a physics-assembly ship, server-owned, with direct horizontal velocity, a vertical-line `LinearVelocity` height hold and an `AlignOrientation`, with engine-telegraph and rudder handling, coast-down when the helm is left, a standing captain, a helm camera, a soft world boundary, and collision speed adoption.

**Moving-platform support:** `PlatformController` covers jumping, falling and climbing, as described in `ARCHITECTURE.md`.

**Items:** generalized definitions with future economy fields, 8 placeholder items (crate, barrel, treasure chest, plank, chair, table, barricade, placeholder deck gun), server-validated grab/carry/rotate/drop, freeform lashing and unlashing with a snap preview, and anti-exploit checks.

**Swimming and boarding:** the water tracker, 4 hull ladders and 1 deckhouse ladder (trusses), a Climb Aboard prompt and a swim-into-ladder assist, and a graded island beach.

**UI:** health, a voyage line (distance, placeholder fuel), a swim timer, a contextual control stack (rows become touch buttons), hotbar infrastructure, toasts, item hover labels, custom prompts, a captain-only helm panel, a wheelhouse dashboard, and painted name boards.

**Presentation:** funnel smoke scaled by RPM, a whistle puff, stern foam, bow spray and wake ribbons, a spinning propeller and helm wheel, a firebox glow, the mast lamp, a three-layer engine sound (bow wash, low thrum, chuffs), the steam whistle, the telegraph bell and a splash.

**Test world:** a terrain ocean of ±1536 studs, a soft boundary at 1400, an island with trees and a dock (piles, ladders, lamp), marker buoys, and maritime lighting (Future lighting, atmosphere, grade, bloom, sun rays, clouds).

**Crew:** every player gets a standardized body (navy coat, dark trousers) with only their own avatar's head and face.

### Tests performed (Roblox Studio, MCP-driven; 1 server + 1 client)

| # | Scenario | Result |
|---|---|---|
| 1 | Spawn aboard | ✅ Characters spawn on the foredeck and aft-deck anchors |
| 2 | Take the helm and accelerate | ✅ Walked the route (deck → walkway → stair → lane beside the funnel → door), real E keypress, real W presses. 0 → 27 studs/s in 12 s (about 2.2 studs/s²) |
| 3 | Turn while moving | ✅ Held D: 13°/s at 30 studs/s; the captain held to 0.01 studs |
| 4 | Reverse | ✅ Five S presses to FULL ASTERN: brakes, then holds -10 studs/s |
| 5 | Leave the helm → gradual stop | ✅ Space at 28 studs/s: linear coast at 1.5 studs/s², stopped in about 19 s; telegraph back to STOP |
| 6 | Another player takes control | ⚠️ Not testable with one client. Code path: the prompt re-enables when the helm is free, and only the captain's remotes are accepted |
| 7 | Passengers walk while moving | ✅ Walk route completed while under way; standing drift ≤ 0.07 studs |
| 8 | Jump while moving | ✅ After the fix: 0.19–0.27 studs per jump at 30 studs/s in a turn (final drive), 0.25–0.34 at a 212 ms ping (11.5 studs before) |
| 9 | Sharp turns | ✅ Full rudder both ways at full speed, then full astern (final drive): passenger 0.023 studs, loose cargo ≤ 0.09 studs, lashed cargo 0.000 |
| 10 | Carry objects onto the ship | ✅ Grab → carry → drop on deck via the client→server path; the drop pose is re-applied on the server ship |
| 11 | Freeform lashing, varied poses | ✅ Barrel at 45° by the port bulwark, barricade on its side against the bulwark, crate, crate stacked on crate. Rejections were correct: floating, furnace zone, inside the deckhouse, ladder head, stair head, bitt overlap, person standing there |
| 12 | Lashed objects stable in motion | ✅ 0.000 studs and 0.00° through full ahead, hard turns both ways, and full astern |
| 13 | Unlash and reposition | ✅ Unlash → straight back into the carrier's hands → re-lashed at a new spot and angle |
| 14 | Several players, different objects | ⚠️ Not testable with one client. The server tracks one held item per player and per-item `HeldBy` locks |
| 15 | Jump into the water | ✅ Server `InWater` within 0.2 s; continuous time kept across moves; HUD swim timer; running off the deck into the sea works |
| 16 | Climb back aboard | ✅ E on the ladder prompt, and the swim-into-ladder assist, both put the player on deck |
| 17 | Ship ↔ dock ↔ island | ✅ Swam to the island and waded up the graded beach (after a fix). The dock was built and checked visually; a walk-off-the-ship-onto-the-dock was not separately scripted |
| 18 | Desktop controls | ✅ E, W/S/A/D, Space at the helm, all through real keyboard input. Drag hotkeys are code-reviewed; the drag *mouse* path couldn't be driven (see 19) |
| 19 | Mobile | ◐ HUD, helm panel and prompts fit a phone viewport (750×382 emulator, touch stick and jump visible). Synthetic taps don't reach `TouchTapInWorld`, so touch drag wasn't exercised. The touch layout is forced with `ForceTouchUI` |
| 20 | Consistent views across clients | ◐ Second client unavailable. With a simulated 212 ms ping, the server placed a passenger within 0.25 studs of the client's own view at 30 studs/s, so observers relayed through the server will agree. Lashed cargo is welded and server-owned |

### Bugs found and fixed during testing

1. `Lighting.Technology` can't be written by scripts, so it moved to the project file.
2. Studio test hooks run in their own module copy, so the test drive uses ship attributes.
3. A client may hold only 8 live EditableMeshes. The fallback merges pieces by material.
4. The funnel blocked the stair head and the wheelhouse door, so the doors, deckhouse and funnel were rearranged.
5. A seated captain stalled the ship (the seat weld transferred ownership), so the captain now stands.
6. Lashing transferred ship ownership to the carrier and stalled the drive, so ownership is reset before welding and re-asserted every second.
7. Jump drift of 11.5 studs, fixed by `PlatformController` (the frame trace above).
8. The PlayerModule is missing in current builds, so helm input reads `MoveDirection`.
9. A wide shallow shelf grounded ships far from the visible island, so the shelf was deepened.
10. A sheer beach wall trapped swimmers, so the beach is graded.
11. Swimming humanoids don't climb trusses, so swimming into a ladder now triggers the climb.
12. The rate limit blocked unlash-then-grab, so it's now a burst bucket.
13. Drop could leave cargo inside the hull, so penetrating drop poses are refused.
14. Studio script sources over 200k characters can't be written, so the mesh data is split per piece.
15. A full-vector `LinearVelocity` sometimes couldn't move the hull from rest at all, even with the player off the ship or 300 studs away. It worked at 100× force, and an impulse didn't help. Writing the velocity directly always tracked.
16. Writing the vertical velocity every frame made the deck buzz, and loose cargo slid up to 7 studs. The final drive writes horizontal velocity directly and holds height with a vertical-line `LinearVelocity`: loose cargo ≤ 0.09 studs over a hard-manoeuvre cycle.
17. The test island's underwater shelf grounded ships about 24 studs off the visible beach, so it was deepened to 8+ studs.

### Reused from Boat Rivals

- **Movement model structure** (BoatService): speed toward a throttle target with acceleration limits, yaw from steer × turn rate, input validation, rate limits and stale-input timeout.
- **Blender ship kit** (`shipkit.py`): lofted hulls, waterline paint, primitives, renders.
- **Studio import learnings:**
  - glTF imports turn 180° (`ImportYaw`)
  - Rojo can't carry MeshIds
  - MeshParts with uploaded IDs live in the place
- **EditableMesh preview approach** for the fallback.
- **Wake recipe** (BoatVisuals): bow spray, stern foam, trail ribbons.
- **Engine audio mix** (EngineAudio): rumble plus drive layer, with an RPM spring.
- **Licensed sound IDs:** bow wash, heavy engine hum, ship's bell.
- **Performance lessons:** the AssemblyMover replication costs, and attribute thresholds.

Kept in Boat Rivals for later phases (not imported): minigun and turret systems, projectiles and damage, missiles, the shark model, the dock and harbour kits, the infantry and footstep audio. Boat Rivals itself was cloned read-only into a scratch folder and never modified.

### Not tested / environment limits

- No second client, so true multi-client observation and simultaneous interaction are untested.
- Mouse-driven drag in the phone emulator, and touch drag, are untested.
- The place had EditableMesh disabled in Security settings. This only affects the fallback; the uploaded meshes are in use.

## Phase 1 polish pass 1 (2026-12-05)

Owner feedback after playing Phase 1, and what changed:

| Feedback | Cause | Fix |
|---|---|---|
| "WAYFARER letters are running off the boat" | The bow name was a flat board on a curved, flared bow; the ends cut into the hull and floated off it | The Blender build exports a hull-surface line (`NameLine01..`, position + normal every 0.5 studs). The client lays one letter per slot along it, mirrored for port, reading correctly on both sides. The forward fender moved from z −21 to −15 to clear the lettering |
| "A string near the top is attached to a floating stick" | The forestay ended on a thin jackstaff perched on the stem tip (plus a stray brass stem band) | Jackstaff and stem band removed. The forestay runs to a stout iron post standing on the foredeck (with a collider) |
| "The red flag isn't connected to the boat" | The stern was open above the deck (only an invisible wall), and the flagstaff hung in the air behind it | A real transom bulwark (plating, lining, cap rail, stays) closes the stern. The flagstaff stands on the deck, clamped to it |
| "Climbing aboard should not teleport me; ladders should function" | Swimming humanoids can't climb trusses, so climbing was a prompt that teleported | `LadderController`: real climbing on all seven ladders, with a vault over the rail at the top and step-off at the head. Prompts, teleport and swim-assist removed |
| "Picking stuff up isn't buttery smooth… click and drag… I can't lift anything, it just slides" | While carried, the item snapped flush to whatever ship surface the cursor touched, which is nearly always the deck, so it slid. The hold point also came from the camera's look vector, not the cursor | Rebuilt on Dead Rails' model (see `ARCHITECTURE.md`, Items) |
| "Why does our game look awful compared to Dead Rails?" | Harsh, blown-out sun with a big glare and bloom, a cartoon-cyan sky, a see-through sea showing the sandy bed, glossy specular. The camera also clipped through the ship: its meshes were invisible to the camera's occlusion raycasts, and the colliders are transparent | A `LightingPresets.OpenSea` preset, plus ship meshes made camera occluders (`CameraOccluder` collision group) |

### Tests performed (Studio, real mouse and keyboard input through MCP; 1 server + 1 client)

| Scenario | Result |
|---|---|
| Hold LMB on a barrel and sweep the mouse up | ✅ Grabbed; lifted from deck height to +4.1 studs, sitting under the cursor |
| Sweep sideways while held | ✅ Followed the cursor across 4 studs and settled with 0.0 studs/s residual motion (no jitter) |
| Tap R / hold R | ✅ Exactly +45°; then a smooth turn (+50° in 0.5 s) |
| Lower onto the deck, then Z | ✅ Green outline and "Press Z to lash it here"; lashed on the server at the resting pose |
| Z on lashed cargo | ✅ Unlashed straight into the hands |
| Hold 1 stud above the deck, then Z | ✅ Green ghost box on the deck; lashed at the settled pose (deck height) |
| Lift 4 studs, then click to drop | ✅ Fell to the deck and tipped onto its side (physical) |
| Carry at full speed (30 studs/s) | ✅ The held barrel stayed within 0.07 studs in hull space over 2 s |
| Carry in a full-rudder turn | ✅ Stays under the cursor; it drifts across the deck because the camera keeps its world heading (see Known issues) |
| Swim into a hull ladder, hold W | ✅ Grabbed, climbed at about 10 studs/s, vaulted the rail (peak just above the cap), landed on deck. About 2 s from water to deck |
| Walk off the deck at a ladder head | ✅ Vaulted out onto the ladder, climbed down, let go at the waterline and swam |
| Deckhouse ladder from the deck | ✅ Eased onto it (0.18 s blend), climbed, vaulted onto the roof deck |
| Dock ladder from the water | ✅ Climbed onto the dock |
| Bow name, both sides | ✅ Reads WAYFARER left to right on both sides, flush with the curved bow, clear of fenders |
| Stern | ✅ Closed by the bulwark; the flag stands on the deck |
| Lighting | ✅ Before/after captures compared with Dead Rails frames: warm haze, horizon dissolves, matte surfaces, deep teal sea |
| Camera occlusion | ◐ Verified by reading the shipped Popper source (it needs opaque + queryable parts; the meshes were non-queryable). Orbiting with the arrow keys kept the camera outside the deckhouse. A synthetic camera teleport isn't a valid test (Popper lets the camera stay behind walls it didn't pass through) |
| Full-speed drive after the changes | ✅ Debug drive reached 30 studs/s |

Ship mesh re-uploaded twice in this pass. Current model asset is **106020291681880** (`asset-ids.json`). Place saved (version 21).

Test-harness notes (Studio MCP, not game bugs):
- `user_mouse_input` coordinates exclude the 58 px top-bar inset that `GetMouseLocation`/`WorldToViewportPoint` include.
- Test scripts that set `CameraType = Scriptable` leave it that way. Set `Custom` again before testing with the player camera.
- Sync only works in edit mode.

## Polish pass 2: first person, lash anywhere (2026-12-05)

The owner asked for a camera locked to first person with a centre dot, even at the helm, and for anything to be lashable anywhere, even across a ladder.

- **Camera:** locked first person (project setting + `CameraController`), a centre dot that becomes a brass ring over usable things, and the view turns with the hull.
- **Lash anywhere:** the no-place zones were removed from the build, the Layout, `ShipBuilder` and `PlacementRules`. The rules left are bounds, no sinking in, must rest on something, and don't trap a player.
- **Helm, refitted for first person:**
  - The old wheel filled the view: rim 1.3 → 1.0, spokes 1.8 → 1.35, hub lowered 0.5.
  - The captain stands 0.5 studs farther back, with the eye raised 0.6 studs.
  - The prompt moved to the wheel hub, because first-person prompts only show when on screen. At waist height in front of the stand it never appeared.
  - The wheelhouse glass is clearer (transparency 0.72).
  - The old third-person helm camera (zoom 70) was removed.
- **Touch:** in first person a finger drag turns the camera, so tapping an item picks it up and it follows the dot until Drop.
- Lash preview settle range 3.5 → 1.6 studs (chest-height carrying showed a ghost box all the time).
- Ship model re-uploaded: **114329509961923**. Place saved.

| Test (real input) | Result |
|---|---|
| Mode on spawn | ✅ `LockFirstPerson`, camera 0.5–0.7 studs from the head, mouse locked to the centre, dot drawn |
| Aim the dot at a barrel | ✅ The dot becomes a brass ring, outline, "Hold to drag" |
| Hold LMB and look up 30° | ✅ The barrel lifted from 8.74 to 11.48 and sits on the dot |
| Lash at a ladder head, the stair foot, the furnace front, the helm (server `PlacementRules`) | ✅ All valid; only genuine overlaps are refused |
| Full-rudder turn (12.9°/s), camera heading relative to the hull | ✅ Constant (−134.7°) over 3 s |
| Walk up to the wheel, E | ✅ Captain; the bow, buoys and island are visible over the wheel through the window |
| W ×2 at the helm, then Space | ✅ HALF AHEAD, under way; leaving restored the telegraph to STOP and the eye height |


## Phase 2A: prefab production, art direction, admin showcase (2026-12-05)

Built the approved environment library, the biome atmosphere layer and the development tools to review it.
Catalogue, registry, pipelines and Phase 2B requirements: `docs/PREFABS.md`. Architecture: `docs/ARCHITECTURE.md`
(Phase 2A section).

### What was built

- **49 location prefabs** (3 guaranteed, 8 ordinary islands, 6 settlements / hostile, 4 vessels, 8 rare /
  supernatural, 20 biome prefabs of which 10 reuse a base builder with a biome style) and **7 showcase galleries**
  (building modules, structures, all 12 styles, nature, maritime / storage / ruins, horror / industrial / treasure,
  physical items). Every entry builds without errors (`BuildOk`), in about 30 s for the whole library.
- **The fortified harbour** follows the owner's layout references: a 64-stud canal with the sea gate at the ocean end,
  General Store / Gunsmith / Trading Post on the west quay and Shipwright / Medical Shop / Equipment & Defences on the
  east, finger piers at the ship's hull ladders, walls with walkways, corner and gate towers, a gate bridge above the
  funnel. One prefab serves as start harbour (rear boom closed) and checkpoint harbour (rear gate open). The game now
  starts with the steamship in this harbour's canal.
- **Modular kit**: construction kit, 12 material styles with snow / char / damage / overgrowth / boarded / lit-window
  flags, architecture modules, props, landforms, hull lines.
- **Blender prop kit** (`tools/blender/build_propkit.py`): 33 assets / 56 pieces / ~26k triangles (rocks, palms,
  trees, coral, crystals, icebergs, obsidian, bones, leviathan skull, skull, idol, anchor, Dagon's monolith, the
  Colossus and its hand, R'lyeh pillar / block / arch / tentacle, cargo / gunboat / sailing hull shells). Uploaded as
  model 110377555301491; meshes are fetched at runtime by id, nothing is stored in the place.
- **Boat Rivals reuse**: nine mesh kits (pirate wreck, skull rock, palms, crates, watchtower, skiff, fort gun, jib
  crane, radio mast), its parametric Hull class for the hull shells, and its runtime mesh-loader design. Boat Rivals was
  not modified.
- **11 new physical items** on the existing item system: Sack, CoalSack, Driftwood, Firewood, OilCan, GoldBar,
  Silverware, Jewelry, Goblet, Painting, Idol.
- **Atmosphere**: 8 biomes x Day / Sunset / Night presets, client-side blending, biome particles and ambient loops
  (licensed Pro Sound Effects library audio).
- **Admin**: server-checked `AdminAction` remote; top-right ADMIN menu with flight, noclip, third-person camera,
  speed, prefab browser (category filter, search, previous / teleport / next, reset, showcase spawn, back to ship),
  atmosphere preview, marker and bounds views, live showcase stats.

### Art direction decisions

- Buildings are textured parts (Dead Rails' "textured boxes" with strong light, §0.1 of the analysis), terrain for
  land, Blender only where it's a real advantage (organic shapes, sculptures, hulls).
- Interiors are empty rooms with markers; fixtures only where a function needs one (counters, display stands, a bar,
  an altar, a workbench, specimen tanks). No furniture library.
- Ordinary islands are 90–140 studs across; settlements 170–300; R'lyeh 1,100 (the steamship is 70).
- Open Sea daylight retuned side by side with Dead Rails frames (normal desert / town): brighter sun at 14:12, lower
  outdoor ambient so shadows read, more and warmer haze that swallows the horizon, lighter cloud.

### Tests performed (Studio, 1 server + 1 client, real mouse / keyboard through MCP where noted)

| Test | Result |
|---|---|
| Build every registry entry (server) | ✅ 56 / 56, `BuildOk` true, 865 mesh parts placed, ~30 s |
| Mesh fetch at runtime | ✅ all prop kit and Boat Rivals ids load in Studio play; one transient "could not fetch" on first run (retry added: failed meshes are fetched again after 30 s) |
| Admin permission | ✅ owner 105164951 marked `IsAdmin`; every action checked server-side |
| ADMIN button opens the menu (real click) | ✅ panel with all sections; list populated from the registry (57 entries incl. the start harbour) |
| Fly (real click) + Space 2 s | ✅ rose 123.8 studs at speed 60, then hovered at 0.00 velocity |
| W 1 s / Left Ctrl 1 s | ✅ 59.9 studs along the camera's look (dot 1.00) / descended 59.9 |
| Noclip on / off (real click) | ✅ 0 colliding character parts / 15 restored |
| Fly off | ✅ constraints removed, PlatformStand off, Humanoid back to normal states |
| Next ▶ (real click) x2 | ✅ checkpoint harbour (landed on the quay), then Dagon's Island with the Sunken atmosphere applied automatically |
| Marker / bounds toggles (real clicks) | ✅ 301 markers (139 loot / fuel, 62 enemy, 100 other) and 11 bounds boxes drawn for the loaded prefabs; stats line live |
| Reset prefab | ✅ new model + terrain in 1.1 s |
| Teleport to a point over water | ✅ walks toward the prefab to solid ground (island landed at y 6.3); inspection points over open coves moved onto piers |
| Atmosphere switching | ✅ attributes replicate; the client fades over 3 s (Open Sea day / sunset / night, Volcanic, Sunken, Abyss captured) |
| Showcase streaming | ✅ only prefabs within ~1,100 studs are in Workspace (11–19 of 56 in the tests) |
| **Phase 1 regression:** steamship from the harbour berth, full ahead | ✅ cleared the sea gate at ~26 studs/s with no contact (x drift ≤ 0.2), 29.4 studs/s outside |
| Player spawn | ✅ aboard the ship in the harbour (23 studs from the hull root) |
| New items with the item system | ✅ GoldBar grabbed (`HeldBy` set) and dropped through `ItemAction`; all 19 item types spawn in the items gallery |

### Fixed during testing

- Style flags shared names with material roles (`Snow`, `Char`), so every style counted as snowy; renamed `SnowCover`,
  `Charred`.
- Cargo hold walls poked through the rounded hull; holds raised and inset.
- Pirate fortress corner towers overhung the rock; corner lobes and deeper wall footings added.
- Fishing village had no real cove; lobes spread so the boardwalk spans water.
- Fog / mist emitters washed out the camera; lower rate, higher transparency, no light emission, soft smoke texture
  (the default sparkle texture made plumes spiky).
- Abyss and Dagon too dark to read; Abyss day lifted, Dagon's mud colour raised.
- Items gallery floor not voxel-aligned (a thin plank sank); floor aligned to the 4-stud grid.
- Teleport kept the old camera heading; the server now returns a look-at point.

### Not tested / limits

- No second client (Studio MCP), so admin tools with two players and non-admin refusal from a real second account are
  verified in code only (the server check runs on every call).
- Touch / gamepad flight: the code reads Humanoid.MoveDirection (thumbstick) and ButtonA / ButtonB; not driven.
- Sunset / night captured for Open Sea; the other biomes' sunset / night presets were reviewed in code and by
  switching, not all captured side by side.
- The Rojo plugin stopped syncing early in the phase; code reached Studio through the sync bundle (ARCHITECTURE.md).
