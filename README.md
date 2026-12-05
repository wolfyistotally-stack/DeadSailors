# Dead Sailors

Co-op maritime survival on Roblox: Dead Rails' structure at sea. Start with `docs/GAME_DESIGN.md` and `docs/ARCHITECTURE.md`.

## Setup

1. `aftman install` (installs Rojo 7.7.1).
2. `rojo serve` (this repo runs on port 34879), then press **Connect** in Studio's Rojo plugin.
3. Press Play. You spawn aboard the steamship in the start harbour's canal (the fortified floating city).

## Development showcase and admin menu (Phase 2A)

The ADMIN button (top right, admins only; F2) opens the development menu: fly (F3; WASD, Space up, Left Ctrl down,
Shift faster), noclip (F4), third-person camera, flight speed, the prefab browser (category filter, search,
Previous / Teleport / Next, reset, showcase spawn, back to ship), atmosphere preview (Daytime / Sunset / Nighttime x
eight biomes) and marker / bounds views. Admins are listed in `Config.Admin` (`src/shared/Config.luau`); everyone is
an admin in Studio test sessions. Every prefab is laid out in the showcase east of the test sea. See
`docs/PREFABS.md`.

## Controls (Phase 1)

The camera is locked first person with a centre dot; you aim with the dot.

| Action | Desktop | Touch / gamepad |
|---|---|---|
| Take the helm | E at the prompt | Tap the prompt |
| Climb a ladder | Walk or swim into it, then W up / S down, Space to let go. Walking off the deck at a ladder head climbs down | Stick toward / away from the ladder, jump to let go |
| Engine telegraph | W / S (one order per press) | Stick up / down, Ahead / Astern buttons |
| Rudder | A / D | Stick |
| All stop / whistle / leave helm | X / H / Space | Buttons |
| Drag an object | Aim the dot at it, hold LMB and look around (it lifts and follows your aim). Release to drop | Tap it (it follows the dot), tap Drop / R2 |
| Rotate / change axis / distance | R (tap = 45°, hold = smooth, Shift reverses) / T / mouse wheel | Rotate (hold) and Axis buttons / Y, L1, D-pad |
| Lash where it rests, anywhere it fits, ladders and stairs included (green outline; a ghost box shows where it will settle) / unlash | Z | Lash and Unlash buttons / X |

## Rebuilding the ship

```
py -I tools/textures/make_ship_textures.py
"C:/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/blender/build_steamship.py -- --render <dir>
```

Then re-upload `assets/ships/steamship/steamship.glb`. See `docs/ARCHITECTURE.md`, section "Ship pipeline".

## Rebuilding the prefab meshes

```
"C:/Program Files/Blender Foundation/Blender 4.3/blender.exe" -b --factory-startup --python tools/blender/build_propkit.py
node tools/meshes/gen_mesh_manifest.js <read-only Boat Rivals checkout>
```

Upload `assets/prefabs/propkit.glb` and record the MeshIds first: `docs/PREFABS.md`, "Mesh pipeline".
