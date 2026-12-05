# Dead Sailors — Game Design (living document)

**Pitch.** A cooperative Roblox survival voyage: our own take on Dead Rails at sea.
- A crew of up to six lives aboard a steam-powered ship that is their moving base.
- They cross 80 km of increasingly cursed ocean from a fortified floating harbour city to R'lyeh.
- They stop at harbours and procedurally generated islands to loot physical objects, feed the furnace, and defend the deck.
- Threats: sharks, skeletons, pirates, the infected, and finally the things below.

The structural reference is `docs/DEAD_RAILS_ANALYSIS.md`. Dead Sailors keeps the loop (move → stop → loot → carry home → burn and sell → survive the night) and changes its body: a steerable ship instead of a train on rails, an ocean instead of a track, and Lovecraftian escalation instead of a western.

## Pillars

1. **The ship is home.** Everything physical. You walk, fight and build on a moving deck. Cargo is real objects you carry and lash down.
2. **Freeform deck building.** No mounting points. Turrets, barricades and cargo go where the crew decides, every voyage.
3. **Cooperation under pressure.** One captain, stokers, scavengers, defenders. The ship only stops gradually, so leaving the helm costs time.
4. **Escalating dread.** Harbours become rarer, the sea stranger: Dagon's island, the Kraken boundary, R'lyeh.

## The default steamship (Phase 1)

- **Silhouette:** the "Harbor Steamer", a stout early-industrial tug, 70 × 26 studs, following the owner's reference:
  - deep black hull, red antifouling, strong sheer to a tall flared bow
  - white deckhouse, planked wheelhouse
  - fat black funnel with a striped red band
- **Long open cargo deck** forward of the furnace, about 30 × 20 studs, rising gently toward the bow.
- **Firebox** with an open mouth facing the cargo deck, so stokers feed it from the pile.
- **Side walkways** of 5–6 studs and an **aft deck** of about 10 × 18 studs with mooring bitts.
- **Railed roof deck** around the wheelhouse, with two lanes beside the funnel. It's the natural turret deck.
- **Access:** a wide aft stair, a starboard side ladder, and four hull ladders for swimmers.
- **Helm:** one captain stands at the wheel. An engine telegraph (FULL ASTERN … FULL AHEAD) sets power with mechanical lag. The rudder is analog and self-centring. Leaving the helm stops the engine, and the hull coasts to a halt over about 20 s.

## Interaction model

- **Drag** (Dead Rails style):
  - Desktop: hold or click LMB, R to rotate, T to change axis, mouse wheel for distance.
  - Touch: tap to grab, then on-screen buttons.
  - Gamepad: R2, Y, L1 and the D-pad.
- **Lash** (Z / button) works anywhere the preview turns green. Unlash puts the item straight back in your hands.
- **Helm, ladders, doors:** proximity prompts drawn in the HUD style.
- **Swimming:**
  - Free swimming with a visible swim timer, which sharks will key off in Phase 2+.
  - Ladders: swim into one or press E to climb aboard.

## Crew presentation

Standardized crew: everyone wears the same navy coat and dark trousers, keeping only their own avatar's head and face.

## HUD philosophy

Same as Dead Rails: almost nothing until it matters.
- **Persistent:** thin health bar and hotbar.
- **Aboard:** one serif voyage line (distance to R'lyeh, coal).
- **Context:** the control stack, toasts and tips. Captain only: the telegraph panel, with the gauges on the wheelhouse dashboard.

## Locations and biomes (Phase 2A)

- **Pacing:** ordinary stops are small (90–140 studs, one shack at most) so a crew can see it from the deck, stop,
  clear a few enemies, grab loot and fuel and sail on within a minute or two. Settlements, hostile bases and rare
  landmarks are the big stops.
- **Harbours:** the start harbour and every checkpoint harbour are the same fortified floating city, a canal between
  two quays of shops (owner's layout), so the crew always knows where everything is.
- **Interiors** are empty rooms that hold loot, fuel and enemies, as in Dead Rails.
- **Biomes:** Open Sea, Volcanic, Frozen, Blood, Ghost, Enchanted (rare and beautiful), Sunken, Abyss. Each changes the
  whole look (light, haze, sky, water, particles, sound) and its prefab pool.
- **Landmarks:** Dagon's Island (the monolith above the chasm) and R'lyeh (the drowned city, the final arena).

The full catalogue is `docs/PREFABS.md`.

## Future phases (summary; see ROADMAP.md)

- Harbour city
- Procedural route and islands
- Fuel economy
- Shops
- Fishing and debris
- Enemies: sharks, skeletons, pirates, infected
- Functional equipment: Boat Rivals miniguns, harpoons, cannons
- Ship capture
- Shipyard progression
- Dagon, the Kraken boundary, R'lyeh and Cthulhu
