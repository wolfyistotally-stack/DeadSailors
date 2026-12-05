# Known issues and limitations

## Phase 2A (prefabs, atmosphere, showcase, admin)

| Issue | Impact | Plan |
|---|---|---|
| Rojo plugin stopped syncing during the phase (server still running on 34879) | Code reached Studio through the sync bundle (ARCHITECTURE.md, "Studio sync"). The saved place (version 32) has all Phase 2A code except the last registry tweak (cargo ship inspection point moved onto the foredeck) | Press **Connect** in Studio's Rojo plugin; it brings the place up to date |
| Markers replicate to clients (invisible Attachments in the prefab models) | Harmless in development; a curious exploiter could read loot / enemy positions | Phase 2B: keep markers server-side, send them to admins on request |
| Admin tools tested with one client only | Non-admin refusal is enforced in code on every call but not exercised from a second real account | Run Studio **Clients and Servers** with `AllowEveryoneInStudio = false` |
| Showcase builds the whole library at server start (~13–30 s in the background) | The menu shows "Loading showcase…" until done; teleporting to an unbuilt prefab builds it first | Fine for development; Phase 2B generates on demand |
| First mesh fetch can fail transiently ("could not fetch") | That piece is missing until the prefab is reset (failed meshes retry after 30 s) | Retry logic in place; watch the console |
| Biome sunset / night presets other than Open Sea not all captured side by side | Derived from each biome's day look with overrides; reviewed by switching in the menu | Owner review pass |
| Part-built vessels' decks are flat slabs following the hull lines | Walkable and readable; no camber or deck planking detail | Fine for Dead Rails' level of detail |
| Beached wreck collision uses Boat Rivals mesh decomposition (`Default` fidelity) | Walkable in tests' spot checks but edges can feel bumpy | Add part colliders if it plays badly |
| Fog / mist emitters are tuned low | Atmosphere comes mostly from the presets; ghostly places could take a bit more mist | Owner review |
| The Studio-only `rbxassetid://203785492` content warning (pre-existing since Phase 1) | Console noise only | Find and replace the id |

## Phase 1 (polish pass 1)

| Issue | Impact | Plan |
|---|---|---|
| Multi-client scenarios untested (no second client from Studio MCP) | Helm hand-over between players, simultaneous carrying, and observer views are verified in code and by latency simulation, but not live | Run Studio **Test → Clients and Servers (2–3 players)** manually at the start of Phase 2 |
| Touch drag not driven end to end (synthetic taps don't reach the world in Studio) | Desktop mouse drag, R, Z and drop are tested with real input; the touch path (press an item, drag with the finger) is code-reviewed only | Manual pass on a phone |
| Climbing uses the stock climb animation | Readable but generic | Phase 2 animation pass (hand-over-hand, vault) |
| Rojo live-sync disconnected when the place was republished | Code was pushed into the place with an MCP sync helper | Click **Connect** in Studio's Rojo plugin (localhost:34879) |
| EditableMesh disabled for the published experience (Security tab) | Only the fallback is affected: the uploaded meshes in `ReplicatedStorage.ShipMeshes` are used | Enable it if the fallback is wanted. Keep the folder in the saved place |
| `ReplicatedStorage.ShipMeshes` exists only in the saved place, not in Rojo | A fresh place falls back to the untextured or collider ship | IDs are in `assets/ships/steamship/asset-ids.json`. To rebuild, re-insert the ship model asset (see that file) and run the store step in `docs/ARCHITECTURE.md` |
| Rope puddings (bow and stern fenders) removed from v2 | Visual | Re-add following the hull curve |
| Wheelhouse is compact (9.2 × 7.5 studs) | 2–3 people fit comfortably beside the captain | Fine for Phase 1. Widen if crew size grows |
| Captain has no wheel-holding animation | Visual | Phase 2 animation pass |
| Bulwark collision is segmented boxes | A slight step can be felt at segment joints when sliding along the rail | Acceptable |
| A swimming player can dive under the hull and surface on the other side | Not trapped, but unrealistic | Phase 2: an invisible keel skirt collider |
| Loose cargo slides 0.1–0.25 studs over a full hard-manoeuvre cycle | Expected physics. Lash anything that matters | Phase 2 swell may add more; tune friction then |
| `KnotsPerStudPerSecond = 0.5` is a display scale | 30 studs/s shows as 15 knots | Intended (steamer feel) |
| Fuel is a placeholder (always 100%, labelled "not burning yet") | — | Phase 2 furnace |
| Studio's `Humanoid.Jump` set from test scripts is unreliable | Test-harness only: real Space presses were used | — |
| Players can lash cargo across ladders, stairs, doors or the helm | A careless crew can block a ladder or the wheel (by design: the owner asked for "anywhere") | Unlash it (Z). Revisit if griefing becomes a problem in public servers |
| First-person body | Your own arms and body aren't shown (stock first person) | Phase 2: viewmodel arms for holding, climbing and the wheel |
