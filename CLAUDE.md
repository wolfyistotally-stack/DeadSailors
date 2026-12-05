# Dead Sailors — instructions for Claude

A Roblox co-op maritime survival game: Dead Rails' structure at sea, with Lovecraftian escalation. Read these before changing anything:

- `docs/GAME_DESIGN.md`: what the game is
- `docs/ARCHITECTURE.md`: how it's built; this is the source of truth for systems
- `docs/DEVELOPMENT_LOG.md`, `docs/KNOWN_ISSUES.md`, `docs/ROADMAP.md`, `docs/BALANCING.md`
- `docs/DEAD_RAILS_ANALYSIS.md`: reference research

## Working rules

- **No subagents.** The owner wants the work done directly.
- **Development happens in large phases.** Implement, integrate, test at runtime and fix before reporting. Don't claim a system works without a runtime test, and say plainly which tests couldn't be run.
- **Rojo:** `src/shared` → ReplicatedStorage.Shared, `src/server` → ServerScriptService.Server, `src/client` → StarterPlayerScripts.Client. Studio scripts are written by Rojo. If Rojo isn't connected, sync the sources explicitly.
- **Never hand-edit generated files:**
  - `src/shared/Ships/<Ship>/Layout.luau`
  - `src/shared/Ships/<Ship>/Mesh.luau`
  - `src/shared/Ships/<Ship>/MeshData/*`
  Change `tools/blender/build_<ship>.py` and re-run Blender instead. The script is the single source of a ship's visuals, colliders, anchors and no-place zones.
- **Ship mesh changes** need a GLB re-upload (Open Cloud, MCP scopes `asset:read` and `asset:write`, upload folder `assets/`). Then re-store the MeshParts in `ReplicatedStorage.ShipMeshes.<ShipId>` with `ImportYaw = 180`, update `assets/ships/<ship>/asset-ids.json`, and save the place.
- **Physics invariants:**
  - The ship hull is ONE server-owned physics assembly.
  - Never weld a client-owned part to it (re-own to the server first).
  - Never seat players with a weld on a ship.
  - Loose items are server-owned except while carried.
- **No mounting points and no reserved areas.** Equipment is a lashable item with an `Equipment` field. Cargo may be lashed anywhere it physically fits, ladders and helm included (owner's call). Placement goes through `PlacementRules` on both client and server.
- **Camera:** locked first person with a centre dot, everywhere including the helm. Anything a player must notice (prompts, visual cues) has to be in the first-person view.
- **Ladders are climb volumes**, not `TrussPart`s: non-colliding parts tagged `Ladder` with a `ClimbInward` attribute, climbed by `LadderController`. Never teleport players aboard.
- **Client ship meshes are camera occluders** (`CanQuery` + `CanCollide` in the `CameraOccluder` group, which collides with nothing). Keep opaque visuals queryable, or the camera clips through the ship.
- **Look and feel:** lighting lives in `src/shared/World/LightingPresets.luau`. Match the reference (Dead Rails frames, the steamboat image) by comparing screenshots side by side before showing work.
- **HUD:** keep it Dead Rails-simple. Nothing persistent beyond health, the hotbar and the one-line voyage readout aboard. Everything else is contextual.
- **Commits:** commit and push only when asked, or at the end of a phase. Never commit the gameplay recordings (`*.mp4`).
- **Boat Rivals** (github.com/wolfyistotally-stack/BoatRivals, see the `feature/on-foot` branch) is a read-only reference. Reuse its systems, but never modify it.

## Prefabs (Phase 2A)

- `src/shared/World/PrefabRegistry.luau` is the list of approved prefabs; builders live in
  `src/server/World/Prefabs/Locations/`. Build everything through the Kit (`Kit.luau`): parts, markers, terrain ops,
  meshes. No scripts inside prefabs; interiors stay empty apart from markers and needed fixtures.
- **Never hand-edit** `src/shared/World/MeshManifest.luau`: run `tools/blender/build_propkit.py`, upload the GLB,
  record ids in `assets/prefabs/propkit-ids.json`, then `node tools/meshes/gen_mesh_manifest.js <BoatRivals>`.
  Hull lines in `tools/blender/build_propkit.py` (HULLS) and `src/server/World/Prefabs/Hulls.luau` must match.
- Lighting looks are presets in `LightingPresets.luau` (biome x Day / Sunset / Night); change looks there, compare with
  the Dead Rails frames before showing work.
- Admin ids: `Config.Admin.UserIds`. Every admin action is checked in `server/Admin/AdminService.luau`.
- If the Rojo plugin isn't syncing, use the sync bundle (ARCHITECTURE.md, "Studio sync").

## Testing helpers (Studio)

- **Test drive** (server, Studio only): set the ship attributes `DebugTelegraph` (1–6), `DebugSteer` (−1..1) and `DebugUntil` (`workspace:GetServerTimeNow()` + seconds).
- **Phone layout:** set the player attribute `ForceTouchUI = true`.
- **Network:** `settings().Network` simulates latency. Reset it to 0 afterwards.
- **Real input via MCP:** `user_mouse_input` coordinates exclude the 58 px top-bar inset (viewport Y − 58). Hold LMB on an item and move to test dragging.
- **Camera in tests:** a script that sets `CameraType = Scriptable` leaves it that way. Restore `Custom` before testing with the player camera.
- **Admin remote in tests:** `ReplicatedStorage.Remotes.AdminAction:InvokeServer("Teleport", "<PrefabId>")` (also
  `Atmosphere`, `Reset`, `Catalog`, `Hub`, `Ship`); admin buttons are named `B_<Label>` for `user_mouse_input`
  (scroll the panel's ScrollingFrame first: off-screen buttons can't be clicked).
- **Showcase streaming:** prefabs far from every player are parked in ServerStorage; move the character near a slot
  before capturing it.
