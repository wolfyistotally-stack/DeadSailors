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
- **No mounting points.** Equipment is a lashable item with an `Equipment` field. Placement goes through `PlacementRules` on both client and server.
- **HUD:** keep it Dead Rails-simple. Nothing persistent beyond health, the hotbar and the one-line voyage readout aboard. Everything else is contextual.
- **Commits:** commit and push only when asked, or at the end of a phase. Never commit the gameplay recordings (`*.mp4`).
- **Boat Rivals** (github.com/wolfyistotally-stack/BoatRivals, see the `feature/on-foot` branch) is a read-only reference. Reuse its systems, but never modify it.

## Testing helpers (Studio)

- **Test drive** (server, Studio only): set the ship attributes `DebugTelegraph` (1–6), `DebugSteer` (−1..1) and `DebugUntil` (`workspace:GetServerTimeNow()` + seconds).
- **Phone layout:** set the player attribute `ForceTouchUI = true`.
- **Network:** `settings().Network` simulates latency. Reset it to 0 afterwards.
