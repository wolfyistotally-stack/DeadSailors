# Known issues and limitations (after Phase 1)

| Issue | Impact | Plan |
|---|---|---|
| Multi-client scenarios untested (no second client from Studio MCP) | Helm hand-over between players, simultaneous carrying, and observer views are verified in code and by latency simulation, but not live | Run Studio **Test → Clients and Servers (2–3 players)** manually at the start of Phase 2 |
| Mouse and touch drag not driven end to end in testing (phone emulator converts the mouse, and synthetic taps don't reach `TouchTapInWorld`) | The client→server drag logic is tested; hover, mouse and touch bindings are only code-reviewed | Manual pass on desktop (hold LMB, R, T, Z, wheel) and on a phone |
| Rojo live-sync disconnected when the place was republished | Code was pushed into the place with an MCP sync helper | Click **Connect** in Studio's Rojo plugin (localhost:34879) |
| EditableMesh disabled for the published experience (Security tab) | Only the fallback is affected: the uploaded meshes in `ReplicatedStorage.ShipMeshes` are used | Enable it if the fallback is wanted. Keep the folder in the saved place |
| `ReplicatedStorage.ShipMeshes` exists only in the saved place, not in Rojo | A fresh place falls back to the untextured or collider ship | IDs are in `assets/ships/steamship/asset-ids.json`. To rebuild, re-insert asset 138124260492181 and run the store step in `docs/ARCHITECTURE.md` |
| Rope puddings (bow and stern fenders) removed from v2 | Visual | Re-add following the hull curve |
| Wheelhouse is compact (9.2 × 7.5 studs) | 2–3 people fit comfortably beside the captain | Fine for Phase 1. Widen if crew size grows |
| Captain has no wheel-holding animation | Visual | Phase 2 animation pass |
| Bulwark collision is segmented boxes | A slight step can be felt at segment joints when sliding along the rail | Acceptable |
| A swimming player can dive under the hull and surface on the other side | Not trapped, but unrealistic | Phase 2: an invisible keel skirt collider |
| Loose cargo slides 0.1–0.25 studs over a full hard-manoeuvre cycle | Expected physics. Lash anything that matters | Phase 2 swell may add more; tune friction then |
| `KnotsPerStudPerSecond = 0.5` is a display scale | 30 studs/s shows as 15 knots | Intended (steamer feel) |
| Fuel is a placeholder (always 100%, labelled "not burning yet") | — | Phase 2 furnace |
| Studio's `Humanoid.Jump` set from test scripts is unreliable | Test-harness only: real Space presses were used | — |
