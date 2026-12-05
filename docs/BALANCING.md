# Balancing values (Phase 1)

All values live in code. Change them there; this table records the current numbers and why they were chosen.

## Steamship handling (`src/shared/Ships/ShipDefinitions.luau`)

| Parameter | Value | Notes |
|---|---|---|
| MaxForwardSpeed | 30 studs/s | Shown as 15 kn (`KnotsPerStudPerSecond = 0.5`). 80 km takes about 45 min of pure steaming |
| MaxReverseSpeed | 10 studs/s | |
| Acceleration | 2.2 studs/s² | 0 → 30 in about 14 s: heavy |
| CoastDeceleration | 1.5 studs/s² | Engine stopped or captain gone: 30 → 0 in about 20 s (measured 19 s) |
| BrakeDeceleration | 3.2 studs/s² | Engine reversed against the motion |
| EngineResponse | 0.55 /s | Telegraph → power lag: full ahead to full astern takes about 3.6 s |
| RudderRate / RudderReturnRate | 1.1 / 1.4 per s | The wheel self-centres |
| MaxTurnRate | 13 °/s | At or above TurnFullSpeed (12 studs/s). A full circle at speed is about 28 s |
| MinTurnFactor | 0.3 | Turning on the spot is possible but slow (about 4 °/s) |
| HeelAngle / AccelPitch | 2.2° / 0.7° | Cosmetic attitude |
| SeaRoll / SeaPitch / SeaHeave | 0.45° / 0.25° / 0.12 studs | Idle swell, kept low so loose cargo stays put |

**Drive** (ShipService): horizontal velocity is written directly. Height hold: a vertical-line `LinearVelocity`, MaxForce = mass × (g + 60), gain 3 studs/s per stud. `AlignOrientation` MaxTorque = mass × 4000, responsiveness 35.

## Interaction (`src/shared/Config.luau`)

| Parameter | Value |
|---|---|
| Reach (client) / server slack | 14 / +10 studs |
| Hold distance | 4–11 studs (default 7) |
| Watchdog: drop if held item is this far from holder | 20 studs |
| Rotate step | 45° |
| Lash support gap / allowed penetration | 0.35 / 0.22 studs |
| Carry slowdown | WalkSpeed × clamp(1 − mass/300, 0.6, 1) |
| Item action rate | Burst of 8, refilling 8 per second |

## Items (`src/shared/Items/ItemDefinitions.luau`)

| Item | Mass | Size | FuelValue | Value | Rarity |
|---|---|---|---|---|---|
| Crate | 30 | 3³ | 25 | 10 | Common |
| Barrel | 45 | 2.6 × 3.4 × 2.6 | 30 | 12 | Common |
| Treasure Chest | 60 | 3.6 × 2.6 × 2.4 | — | 150 | Rare |
| Plank | 6 | 1.2 × 0.35 × 7 | 10 | 2 | Common |
| Chair | 14 | 2.2 × 4 × 2.2 | 18 | 5 | Common |
| Table | 35 | 5 × 2.8 × 3.2 | 35 | 8 | Common |
| Barricade | 40 | 6 × 4 × 0.8 | 30 | 6 | Common |
| Deck Gun (placeholder) | 120 | 3.4 × 3.6 × 3.4 | — | 300 | Uncommon |

FuelValue and Value are placeholders for Phase 2. They're unused in Phase 1.

## Water and world

| Parameter | Value |
|---|---|
| Water check interval | 0.2 s |
| Surface tolerance | 1.2 studs |
| Test ocean | ±1536 studs, 32 deep |
| Soft boundary | 1400 studs |

## Carrying (`src/client/Interaction/DragController.luau`, `src/server/Items/ItemService.luau`)

| Parameter | Value | Notes |
|---|---|---|
| Servo gain | 15 − mass × 0.04, clamped to 8–14 per s | Crate about 13.8, deck gun about 10.2: heavy things swing behind the cursor |
| Max relative speed | 42 studs/s | On top of the ship's own velocity |
| Hold range | up to 11 studs from the head, at least 2.6 | The distance you grabbed it from is kept along the cursor ray |
| Rotate | tap 45°, hold 160°/s | Spin / Tip / Roll (T) |
| Snag release | more than 9 studs off target for 0.6 s | Slips out of your hands |
| Settle-to-lash depth | 1.6 studs | Z sets a hovering item down onto the surface below (short, so carrying at chest height shows no lash preview) |
| Drop toss cap | 26 studs/s | Hull-relative |
| `LinearVelocity` MaxForce / `AlignOrientation` torque | mass × (g + 420) / mass × 4000 | Orientation responsiveness 48 − mass × 0.2, clamped to 18–42 |

## Ladders (`src/client/Player/LadderController.luau`)

| Parameter | Value |
|---|---|
| Climb up / down | 9 / 11 studs/s |
| Grab distance from the rung line | 0.15–2.9 studs, moving toward the ladder |
| Ease onto the rungs | 0.18 s |
| Vault over the top / down onto the ladder | 0.55 s / 0.6 s |
| Step-off hold at a ladder head | 0.2 s |

## Camera

| Parameter | Value |
|---|---|
| Mode | Locked first person (zoom 0.5) |
| Captain eye offset at the helm | +0.6 studs |
| Helm wheel | Rim radius 1.0, spokes 1.35, hub at floor + 3.35 (sized so the captain sees over it) |

