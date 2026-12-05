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
