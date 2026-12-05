# Dead Rails Gameplay Analysis → Dead Sailors Reference

**Source:** `2026-12-04 23-45-17.mp4` (local only, not committed), 28 min 54 s, 1080p60, Dead Rails client `v0.55.0`.
**Run:** Solo, Classic mode, Normal difficulty, Cowboy class, Default Train. Died at **15,853 m**.
**Method:** Three passes, at 15 s, 5 s and 2 s intervals. The 2 s pass added about 650 new frames from 01:52 to the end. Full-resolution stills were pulled for shop registers, item labels, newspapers, the dashboard, the downed screen, and a browser search the player made mid-run, plus 1-second stills where a register was animating. Timestamps are accurate to about ±2 s. There is no audio analysis.

**Evidence labels used throughout:**
- **[OBS]**: Seen directly in the recording.
- **[PUB]**: Public or community information about Dead Rails that this recording doesn't confirm. It may be outdated for v0.55.
- **[INF]**: My inference about design intent or implementation. This is not fact and not anyone's actual source code.

This document is analysis only. No game systems have been implemented from it.

---

## 0. Graphics and visual presentation

### 0.1 Overall verdict

Dead Rails looks good because of its **lighting and color grading, not its models.** Geometry is simple. Buildings are textured boxes, the terrain is almost flat, and characters are blocky R6 rigs. What makes it read as moody and polished is:

1. **Per-biome color grading and atmosphere.** [OBS] Each region has its own full-screen color identity:
   - **Starting town / Normal Desert:** warm beige-gold haze with a hot white sun and bloom.
   - **Unicorn Desert (~1.3–5 km):** lavender-pink sky, purple-tinted fog, green grass, pink mushroom houses.
   - **Red region (~11.2–14.5 km, includes Stillwater Prison):** everything is saturated blood-red. Sky, sand and buildings are all graded red. It has no title card.
   - **Night:** deep blue-black with heavy cloud and a visible moon. Firelight and glowing zombie eyes are the main points of light.

   Just crossing a biome line makes the game feel like it changed, with almost no new art.
2. **Dense distance fog / Atmosphere.** [OBS] The horizon dissolves into haze 300–600 studs out. This does three jobs at once: it sets mood, hides generation pop-in, and hides how empty and flat the world is.
3. **Strong focal light sources.** [OBS] The locomotive furnace (point light, fire particles, orange glow on the cab) is the most attractive object in the game. Burning buildings at night, lanterns, the locomotive headlamp and muzzle flashes do the same job. Light marks where the action is.
4. **Sun and shadow quality.** [OBS] Crisp directional shadows (the railing shadow pattern on the flatcar is a good example), a visible sun disk with bloom and sun rays. Daytime frames have depth because of these shadows.
5. **Textures over geometry.** [OBS] Wood-grain textures on planks, sand terrain with ripple normals, a woven burlap sack, and stone-texture walls. Surfaces look detailed even though the shapes are cubes.

### 0.2 Strengths worth copying

| Technique | What it does | Dead Sailors use |
|---|---|---|
| Per-region `Atmosphere` + `ColorCorrection` + `Sky` presets, blended over a few seconds at region boundaries | Huge mood change for free | Each sea region gets a preset: clear blue → grey storm → sickly green → black-violet near R'lyeh |
| Fog as a world-size and pop-in mask | Hides streaming/generation | Ocean haze and sea mist are even more natural than desert haze |
| Diegetic dashboard (physical TIME, FUEL "Empty–Full" dial, DISTANCE, SPEED on the cab) | Immersion and a reason to stand at the controls | Ship's bridge: brass compass, boiler pressure gauge, distance log, clock, engine telegraph |
| The furnace as the hero light | Draws players back to the base | Boiler room glow visible from deck hatches at night |
| Big serif "Western" 3D labels over hovered items ("**Glass Bottle** / *Kerosene: 40%* / *Welded* / *Sellable*") | Readable, on theme, and doubles as a tutorial on item tags. The Welded tag is drawn in orange. | Nautical serif labels with tag lines: *Fuel · Sellable · Cursed · Lashed* |
| Region title card ("– Entering Unicorn Desert –"), fading in and out over about 5 s | Marks progress, makes a moment of it | "– Entering the Drowned Reach –" |
| Big center-screen rewards ("+1 MASTERY POINT") during the run | Meta-progression felt mid-run | "+1 Renown" |
| Glowing eyes on enemies at night | Readable silhouettes in the dark | Infected sailors with sickly-green eye glow; drowned skeletons with pale blue |
| Physical mechanical registers (flip-digit counters) showing prices at shop counters | The price lives in the world, not a menu | Brass ship's-chandler till with a bell |

### 0.3 Weaknesses to beat

| Weakness [OBS] | Why it matters | Dead Sailors fix |
|---|---|---|
| Terrain is almost perfectly flat with sparse props (cactus, pine, rock) | Long stretches look identical | The ocean is flat by nature, so add swell, islands with real silhouettes, sea stacks, fog banks and wrecks as skyline features |
| Mixed asset fidelity (glossy realistic turkey and crossbow vs blocky R6 zombies and box buildings) | Looks assembled rather than designed | Pick one style (recommend stylized low-poly with PBR textures) and keep it |
| The held sack viewmodel covers about 25% of the screen | Blocks vision during the core looting action | Smaller first-person viewmodel or a hip-carry pose; show sack count on the HUD instead |
| Night is very dark; the dashboard is unreadable at night (09:05–09:25); on the red biome, enemies blend into the red ground | Readability and fairness problems | Keep moonlight ambient above a floor value; give gauges their own lamp; check enemy color contrast against each region's grade |
| Generic plank-box buildings repeat often | Repetition fatigue by ~10 km | Prefab variant kits (walls/roofs/props swapped per seed) plus region-specific prefabs |
| The red region grades *everything* red for about 5 real minutes | Visually tiring | Use grade strength as an intensity dial; ease off between encounters |
| The fuel dial is a small, unlabeled-scale needle | The player alt-tabbed to Google how fuel works (22:10) | Big, labeled gauge plus a warning sound and HUD pip below 25% |

### 0.4 Rendering setup (inferred) [INF]

- `Lighting.Technology` = Future or ShadowMap (soft, accurate sun shadows and local point-light shadows from the furnace).
- One `Atmosphere` object with tweened Density/Haze/Color per region, a `ColorCorrectionEffect` for tint/saturation, `BloomEffect`, and `SunRaysEffect`.
- `ClockTime` driven by the server, with a day of about 9 real minutes (see §1.3).
- Terrain sand/grass materials over a flat plane; buildings are mostly Parts with textures plus some MeshParts.
- Performance is probably good on low-end and mobile because the geometry is light.

---

## 1. Gameplay timeline

### 1.1 Lobby (00:05–01:50) [OBS]

The lobby is a small walled frontier hub you walk around in third person. Buildings and boards:

- **Train Station ("Trains")**: pick or unlock trains. The overhead tag reads "Default Train · Cowboy".
- **Mastery building**: per-class Mastery Tree.
- **Starting Gear shop ("Buy Gear")**, priced in Bonds: Chestplate 10, Helmet 7, Rifle 5, Revolver 3, Shotgun 3, Molotov 3.
  - Bonds dropped 132 → 125 between 00:50 and 00:55, so the player spent 7 Bonds. [INF] Probably the Helmet.
- **Tailor** (cosmetics), **More Storage** board (+5 sack space, 0/15 shown, price ~79), weapon boards (Tommy Gun, Mauser C96).
- **Cemetery**, **Daily News** board, **Join Pro Server** and **VC Only Server** signs.
- **Currencies:** the banknote icon is **Bonds** (132 → 125). The gold star coin is **mastery points** (3).
- **Left menu:** Join, Perks, Shop, Craft, Sack.

**Mastery Tree (Cowboy):** 0/9 unlocked, 63/200 XP, 1 point per 200 XP. "Boost XP: 2× XP for your next 3 runs" costs 75 of a premium currency. Nodes seen:
- *Spare Rounds:* spawn with 3 light ammo instead of 2 (cost 1).
- *Faithful Companion:* your whistled horse always follows you (requires Quick Whistle).
- *Hair Trigger:* locking onto targets is now instant (requires Dead Eye).

There's also a daily class quest: *Deadeye*, 5 headshot kills in one run, +150 XP, with a reset timer.

**Classes** (prices in Bonds, read from 1080p frames):

| Class | Price | Notes seen |
|---|---|---|
| Packmaster | ~25 | |
| Survivalist | ~15–35 | |
| Miner | 15 | |
| Doctor | 15 | Spawns with healing items and heals 25% more from them. Can revive teammates without bandages 3× per run, costing 50%, then 75%, then 90% of own health. Starts with Shovel, Bandage ×2, Snake Oil ×2. |
| Musician | 15 | |
| Necromancer | 35 | |
| Munitions Expert | 35 | |
| Corrosioneer | 35 | |
| Conductor | 50 | |
| High Roller | 50 | Collects moneybags for 1.5× more, but 10× more likely to be struck by lightning. Starts with a Shovel. |
| Zombie, Elf, Hunter, Demolitionist, King, Milkman | 75 | Hunter: crossbow, arrows, 2× bear trap; "all wild wolves will be werewolves" |
| Ironclad, Frankenstein | 100 | |

Every class shows Health 100 / Speed 16 / Stamina 100 in the panels seen. The differences are in starting items and perks. Each class has its own 0/9 mastery tree.

**Party and matchmaking:**
- Create Party: mode carousel (Classic, "Escape to Mexico!"; an "**Endless Mode!**" board is also visible), Players 1–4, Difficulty, Private Party, and **Allow Invaders** ("a stranger may hunt you one night, pays more"). The party closes in 20 s.
- Play / Invade tabs. Solo / Duo / Squad, with "+N players · ~N s wait" hints.

### 1.2 Run timeline

| Time | Dist | Phase | What happens [OBS] |
|---|---|---|---|
| 01:55 | 0 m | **Spawn, start town** | $20. Hint: *"Go to the trading post to sell a gold bar."* Objective panel: *Store 5 Unique Items 0/5*. Revolver 6/0 (no reserve ammo). |
| 02:02–02:16 | 0 | Tutorial: drag and sell | The hint chain, one line at a time: "Pick up" → *"You can drag objects by moving your view around."* → *"Try rotating the object."* → *"Pick up the gold bar and sell it."* → *"Drag the gold bar into the sell zone."* → "Release the drag key to drop it". A $50 money bag appears → "Collect [E]" → **$70**. |
| 02:18–02:36 | 0 | Tutorial: buy | *"Go to the general store to buy coal."* → "Pick up" → *"Drop the coal here."* (purchase mat) → **[E] Buy Coal** at the Register (**$20**) → *"Equip your sack."* → **$50** |
| 02:42–02:50 | 0 | Tutorial: fuel | *"Pick up the coal and bring it to the train."* → *"Bring the coal to the train."* (sack 1/10). At the furnace: *"Press [F] to unstore the coal from your sack."* Dashboard clock: **8:00 AM**. |
| 03:02–03:08 | 49 → 390 m | **Departure** | Leaves through the town gate. Reaches ~60 m/s within about 4 s, so acceleration is nearly instant. |
| 03:10–03:44 | ~400 m | First roadside stop (34 s) | Burning blue house just outside town, zombies inside. Loot and corpses go onto the flatcar. |
| 03:25 | | Objective done | Toast *"Completed: Store 5 Unique Items"*. Cash $50 → **$70** (an objective reward of ~$20 [INF from cash delta]). Sack 5/10. |
| 03:35–03:40 | | Loot labels | *Glass Bottle (Kerosene: 40% · Sellable)*; a *Zombie Runner (Fuel)* corpse already on the flatcar |
| 03:50 | 548 m | Travel | |
| 04:00–04:05 | 1.2–1.5 km | **Region** | *"– Entering Unicorn Desert –"* (lavender grade) |
| 04:20 | 2.4 km | Travel | Health bar appears top-right after first contact |
| 04:24–04:48 | ~2.5 km | **Furniture store fight** | Hint *"Gunshots are loud and wake nearby zombies"* appears while approaching. During the fight: *"Melee is quiet, but damage still wakes zombies."* and **"YOU HAVE ALERTED THE HORDE!"** A large **explosion** at the store (04:34) drops health to yellow. The revolver is emptied to **0/0** by 04:48: six shots total, no reserve. |
| 04:48–06:20 | | **No ammo** | About 1.5 min with only the shovel until the merchant |
| 04:55–05:10 | ~3 km | Boarding | Back on board, sack 3/10. A zombie climbs onto the moving train and is fought with the shovel ("Swing") on the flatcar. |
| 05:25–05:50 | 3.0 → 4.4 km | Travel | Dashboard clock about 3:00 PM |
| 06:05–06:20 | ~4.5 km | **Wandering Merchant** | Horse wagon. Budget display $550. Two tables: a goods table (Light/Medium Ammo, Shotgun Shells) and a **"Place Items here"** mat with a hand-written "Buy 15" sign. Trying to sell ammo: *"Can't sell this item: Light Ammo."* Bought one Light Ammo box for $15 → **$55**. Revolver 0/0 → 3/21, so **one box ≈ 24 rounds**. The town price is $12, so merchants appear to charge ~25% more [INF]. |
| 06:25–06:35 | | Merchant fight | A zombie attacks at the merchant |
| 06:40–07:20 | ~4.5–5 km | **On-foot exploration** | Train parked. A decorative cactus/rock oasis prefab (no loot). Then ~22 s of walking across empty grass to a lone house. |
| 07:24–07:26 | | **Sleeping zombie** | A red-triangle **marker with an arrow** points at a zombie lying dormant against a house wall. Hint: *"Getting too close or hurting it will wake it."* |
| 07:28–07:55 | | House fight | Several zombies inside. Revolver 6/15 → 6/4. Bandages, lantern and vase inside. Corpse *"Zombie Walker / Fuel"*. Sack fills to 10/10. |
| 08:05–08:10 | | Back to the train | Ammo 6/4. The train is visible far down the track. |
| 08:20–08:35 | 4.8 km | Base building | Flatcar holds bottles, bandages and coal. A glass bottle is welded (orange **Welded** tag). Clock **9:00 PM**. |
| 08:40 | | Hauling | A corpse dragged into the cab to burn |
| 08:50 | ~5.0 km | **Region + night** | *"– Entering Normal Desert –"*. Full night. |
| 08:55–09:25 | 5.6 → 7.2 km | Night travel | Dashboard nearly unreadable. Moon visible. |
| 09:35 | 8.1 km | Night town (pass-by) | Burning buildings, zombie crowd |
| 09:50–09:55 | | Night fight | Revolver 6/4. A zombie with glowing eyes, fought with the shovel. |
| 10:05–10:20 | | Fueling | Bandages placed by the furnace. Clock ~1:00 AM. |
| 10:22–10:26 | | **"+1 MASTERY POINT"** | Center-screen for ~6 s. Mastery XP accrues *during* the run. |
| 10:32–10:38 | ~9.2 km | House fight | A burning house. Revolver 6/2 → 1/2. Dawn arrives at 10:38, so **night #1 lasted ~1 min 55 s**. |
| 10:46 | | Status | *"You are covered in Zombie Blood (6%)"* (green text) after melee kills |
| 10:50–10:56 | | **Lore** | A newspaper: *"LINCOLN'S TRAIN GONE!" San Antonio, USA, April 27th. "The slain President's funeral train … disappeared … to reach … Texas and is somewhere in …"*. It's a physical item tagged **Fuel**. The player later props it up in the cab (12:18). Also a *Vase (Sellable)*. |
| 11:14 | | Damage feedback | Whole-screen red flash when hit |
| 11:00–11:10 | ~9 km | **Dawn** | A vase dragged with the rotate gizmo. Revolver 2/0 (out of reserve). |
| 11:15–11:25 | | Fueling | Zombie corpses deposited in the furnace ("Deposit"). A book ("The Book of …") on the floor. |
| 11:35–12:20 | 9.4 → 9.6 km | Base building | Burning house next to the tracks. Lantern (Heat Source). Furniture welded to the flatcar. |
| 12:25–12:35 | 9.4 → 9.9 km | Arrival | The town is visible ahead |
| 12:40–12:55 | | Item labels | *Snake Oil (Welded · Medical · Sellable)*, *Bandage (Welded · Medical · Sellable)*, *Glass Bottle (Kerosene: 40% · Sellable)* |
| 12:54 | | Item | *Canteen (Sellable)* |
| 13:02 | **10 km** | **Guaranteed town #2** | Walled town. **Guards with rifles stand on the walls.** Sack 10/10. The **Cemetery** has a sign: **"Revive Dead Players Here!"** |
| 13:12–13:36 | | **Selling** | Each item on the Trading Post "Place items here to sell" mat turns into a floating green value ($5, $10, $15) and then a **Money Bag** (e.g. $30) that you collect: $55 → $90 → $105 → **$135**. About 1 min of small sales. |
| 13:38–14:12 | | Town walk | Sheriff, Doctor, General Store, Gunsmith. Zombie corpses and dropped outlaw hats by the tracks. Inside the Sheriff's office, a floor mat reads **"Place outlaws here to claim bounty"**. *"New objectives are available!"* (14:05). |
| 14:16–14:36 | | General store | Coal, Register **020** → $115. A **second coal** → $95. |
| 14:26–14:32 | | Gunsmith goods | Barbed wire coils, bear trap, saddle, a shovel/pitchfork rack, and a crate with a floating "12" (unexplained) |
| 14:42–14:58 | | Gunsmith purchases | Arrows (tag *Ammo*), Register **010** → $85. Crossbow, Register **025** → $60. |
| 15:05–15:20 | | New weapon | Crossbow 1/20 |
| 15:22–15:28 | | Town life | A friendly cowboy NPC in the street. **Wild turkeys wander inside the town.** |
| 15:32–16:08 | | **Cooking** | Raw turkey dragged to the furnace. By 16:04, several *Cooked Turkey (Sellable)* sit beside it. Placing raw meat at the furnace cooks it in about 20–30 s [INF]. Clock **6:00 PM**. |
| 16:10–17:00 | | Idle | About 50 s standing at the Trading Post with sack 8/10 (player away or deciding) |
| 17:12–17:18 | | Second sale | Each item becomes a "Money Bag" labeled $15. $60 → $125 → **$160**. |
| 17:35–17:52 | | Gunsmith / ammo | Gun display: revolvers, rifles, shotguns. Guns are sellable too (*Shotgun · Sellable*). Ammo shelf (Light, Medium, Shotgun Shells). Light Ammo boxes, Register **036** for three, so **$12 each**. $160 → **$100** (5 boxes). Revolver reserve rises to 92. Night #2 begins ~17:52. |
| 18:05–18:40 | | **Night siege in town** | Zombies inside the walls. *"New objectives are available!"* repeats. |
| 18:40–18:45 | | Rifle | Rifle, Register **075** → **$25** |
| 18:48–18:56 | | Ammo | Two Medium Ammo boxes, Register **030**, which the player can't afford. One box, Register **015** → **$10**. A **black-clad masked humanoid** enters the gunsmith and is shot dead (18:52–18:56). [INF] Probably an outlaw (see the bounty mat), possibly an invader. |
| 19:05–19:25 | | Night combat | Rifle 6/24, revolver ~4/85. *"You are covered in Zombie Blood"* goes **5% → 1%**: it decays over time. Corpses dragged. |
| 19:36 | | Dawn | Clock 5:00 AM. **Night #2 lasted ~1 min 45 s.** |
| 19:35–19:55 | 10.0 km | Departure prep | Sack 10/10; the train is loaded |
| 20:05–20:10 | 10.3 → 10.6 km | Depart | Day again |
| 20:18–20:40 | ~11.2 → 12.6 km | **Red region** | The grade fades in over ~4 s, with no title card. Prison silhouette in the haze. |
| 20:55–21:24 | ~13 km | Stone house | Zombie Walker and Zombie Runner (Fuel) inside. Zombie Blood 6%. |
| 21:26–21:40 | | **Rare item for sale** | A round red-felt display table holds a **Holy Hand Grenade**. Carried to an unattended counter, the **Register animates upward**: 000 → 060 → 154 → 250 → 346 → 440 → **500** over ~5 s. The price is **$500**; the player has $10 and leaves it. |
| 21:50–22:05 | ~13 km | Fuel check | Close-up of the FUEL dial (**Empty ↔ Full**), needle about 60–70% toward Full. Clock 11:00. |
| 22:10–22:20 | | (player alt-tabs) | Googles *"does train fuel go down at idle dead rails"*. See §4.1 for what the result said. |
| 22:25 | | | Sack 5/10. Clock 12:00. |
| 22:32–23:10 | ~13 km | **Stillwater Prison** | Large walled fortress with round towers, inner cell blocks, scaffolding, and a "STILLWATER PRISON" gate arch. The player enters the courtyard and takes ranged damage (health → yellow, 23:02). |
| 23:12–24:04 | | Prisoner fight | **Striped-uniform, masked prisoners** walk out across open sand in pairs. Crossbow 1/16 → 0/11, then rifle 4/24 → 6/18. Zombie Blood shown in red text. |
| 24:06–24:28 | 13.3 → 13.8 km | Travel | Walk back to the parked train (~10 s). Clock ~4:00 PM. |
| 24:38 | ~13.8 km | **Lore #2** | A yellow newspaper, **"FOUND!"**, San Antonio, USA: *"Government officials … Mexican scientists have [found] a treatment for the Zombie [plague] … urging all survivors to [go to the] capital, where the cure will be …"* The newspapers explain the *why* of the run. |
| 25:02–25:20 | ~13.9 km | **Merchant #2** | Goods table with **Coal**, Shotgun Shells and Light Ammo. Nothing bought ($10). |
| 25:12–25:56 | 14.1 km | Wildlife | **Several wild turkeys** roam by the tracks; shot and dragged aboard. Clock **7:00 PM**. A fence/railing piece dragged (fuel). |
| 26:10–26:14 | | Food | *Cooked Turkey (Sellable)* next to the furnace (cooking confirmed a second time) |
| 26:22–26:26 | 14.4–14.5 km | Leaving red | **"+1 MASTERY POINT"** again; the red grade fades to dusk |
| 26:32–26:44 | 14.9–15.7 km | **Region + night** | Night falls; *"– Entering Normal Desert –"* at 15.7 km |
| 26:46–26:52 | ~15.8 km | **Night town** | The train rolls into a burning town with glowing-eyed zombies on the tracks. The player hops off with the revolver. |
| 26:54–26:58 | | **Health collapse** | Green → yellow (fiery hit) → nearly empty in **~4 s** once surrounded |
| 26:58–28:02 | | **Last stand at critical health (~65 s)** | The player never heals, even though about six bandages lie on the flatcar (none in the sack or hotbar). The crossbow is fired bolt by bolt, 0/8 → **0/0** (arrows gone at 27:44). Then the rifle, 5/18 → 2/9. Horde of 10–15. |
| 28:03–28:16 | | **Downed** | Skull icon, *"Revive with Bandage"* (teammates). **"Self Revive (13)"** counts down 1 per second to (1): a ~14 s window. Clicking it opens a Roblox purchase prompt, **Self Revive · 35 Robux**, which was declined. Zombies keep attacking the downed body. |
| 28:18–28:48 | 15,853 m | **Results** | *You Died*. Money Spent 260, Money Earned 230, Kills 47, Deaths 1. "Returning in 24 s" counts to 0. **Play again with same team (0/1)**. The **Revive everyone (Robux)** button disappears when the timer hits 0. |

### 1.3 Time budget (from 5 s sampling)

Run time from spawn (01:55) to downed (28:05) is about **26 min** for **15.85 km**.

| Activity | ≈ Time | Share |
|---|---|---|
| Train moving with player at controls / riding | ~6 min | 23% |
| Off-train roadside looting + fighting (houses, outposts, prison, merchants) | ~9.5 min | 36% |
| In guaranteed towns (start ~1 min, 10 km town ~7 min including ~1 min idle) | ~8 min | 31% |
| Hauling, fueling, welding, cooking, inventory | ~2.5 min | 10% |

- [OBS] Cruising speed: about **60 m/s displayed** (1.2 → 2.4 km in ~20 s; 11.6 → 12.6 km in ~15 s). Speed gauge reads ~64–65.
- [INF] At that speed, 80 km of *pure* travel would be about 22 min. The real run length comes from **stopping**. The train is fast on purpose, so travel never feels like the bottleneck. The world is what holds you.
- [OBS] Meaningful decisions came about **every 30–60 s**. The longest stretches without one were the ~1 min empty-grass walk at 06:40 and the ~50 s idle in town.

### 1.4 Day/night cycle [OBS → INF]

Dashboard clock readings:

| Real time | Game clock |
|---|---|
| 02:50 | 8:00 AM |
| ~05:30 | ~3:00 PM |
| 08:35 | 9:00 PM |
| 12:30 | 8:00 AM |
| 16:05 | 6:00 PM |
| 22:05 | 11:00 |
| 22:25 | 12:00 |
| 25:35 | 7:00 PM |

- That is about **2.6–2.8 game-hours per real minute**, so a **full day is about 9 real minutes**.
- Nights observed (2 s pass): **08:42–10:37 (1 min 55 s)**, **17:52–19:36 (1 min 45 s)**, and 26:35 onward. That is about **20% of the cycle**. Transitions take only a few seconds.
- Night means denser and roaming zombies, burning towns, sieges inside "safe" towns, and very low visibility. The death came in the third night.

### 1.5 How mechanics are introduced

1. Lobby: class, mastery and starting-gear choices (meta-progression shown before play).
2. Start town: a **scripted tutorial chain**, each step one hint:
   - sell a gold bar (teaches drag and drop on a sell mat, then collecting the money bag),
   - buy coal (teaches the purchase mat and register),
   - equip your sack and carry the coal to the train,
   - press F to unstore it into the furnace.
   - Meanwhile the "Store 5 Unique Items" objective teaches the sack and pays ~$20.
3. First kilometer: an easy burning house next to the tracks.
4. ~2.5 km: the first zombie group, with two hints (*"Gunshots are loud…"*, *"Melee is quiet, but damage still wakes zombies."*) and then a consequence (*"You have alerted the horde!"*). Noise is taught exactly when it first matters.
5. ~4.5 km: the merchant teaches that ammo is bought, and that not everything sells.
6. ~5 km: the first **sleeping zombie**, with an off-screen marker and *"Getting too close or hurting it will wake it."* Stealth becomes a choice.
6. First night (~5 km): the threat escalates and the furnace becomes the anchor.
7. Corpses labeled *Fuel*, which teaches the kill-to-fuel loop.
8. ~9 km: lore newspaper ("Lincoln's train" story hook).
9. 10 km town: full shops, "new objectives", and a night siege inside a "safe" place.
10. After 10 km: an unannounced red region and a special location (prison) with ranged human enemies.

---

## 2. World generation

### 2.1 What's observed vs inferred

| Element | Status | Notes |
|---|---|---|
| Single straight-ish track, 1D progression | [OBS] | The train never branches. All content is placed relative to track distance. |
| Starting town at 0 km | [OBS] | Walled, with gate, fixed shop set and tutorial props (gold bar, coal) |
| Town at **10.0 km** | [OBS] | Walled, rifle guards on the walls. Same building types in a different layout. |
| Town every 10 km to 80 km | [PUB] | Commonly reported. Only the 10 km town is confirmed here. |
| Special location (Stillwater Prison) at ~12.6–13.5 km | [OBS] | [PUB] Other specials reportedly include a fort, a castle/vampire area, a Tesla lab, and a final bridge at 80 km. Placement is semi-random. |
| Region bands | [OBS] | Normal 0–1.3 → Unicorn ~1.3–5.0 → Normal ~5–11.2 → red ~11.2–14.5 → Normal from ~15 (the title card at 15.4 km lags the grade change) |
| Roadside buildings (single houses, Furniture store, Doctor, stone houses, burning houses) | [OBS] | Every ~0.5–1.5 km, within ~50–400 studs of the track. Some are pre-set on fire. |
| Unwalled towns / outposts between guaranteed towns | [OBS] | Burning night town at ~8.1 km; night town at ~15.8 km. Separate from the walled towns. |
| Wandering merchants | [OBS] | ~4.5 km and ~13.9 km (about 9.4 km apart). Each has a budget, a goods table and a sell mat. The second one stocked coal. |
| Wildlife | [OBS] | Wild turkeys (huntable, cookable), merchant horses. [PUB] Wolves exist (Hunter class text references them). |
| Lore props | [OBS] | Physical newspapers in houses, read in sequence: "Lincoln's Train Gone!" (~9 km), then "FOUND!", a cure in Mexico (~13.8 km). They are burnable (*Fuel*). |
| Unattended roadside shop | [OBS] | A stone house at ~13 km with a display table and register selling a **Holy Hand Grenade for $500** |
| Dormant enemies | [OBS] | Sleeping zombies lying outside houses, marked by a red off-screen indicator |
| Decorative set pieces | [OBS] | Cactus/rock "oasis" patches with no loot, as visual filler |

### 2.2 Inferred generation architecture [INF]

- **Chunked along track distance.** The route is split into segments of a few hundred studs. Each segment rolls from a **region-specific weighted table**: empty, decoration only, single building, building cluster, merchant, or special.
- **Guaranteed anchors** override the roll at fixed distances (every 10 km = walled town; 80 km = finale). Specials are probably placed once each in a distance window (e.g. "prison somewhere in 12–20 km").
- **Region bands are probably variable-length.** Unicorn was ~3.7 km and red was ~3.3 km, so a band is rolled per run.
- **Prefab + content split.** Buildings are prefabs with fixed geometry and **randomized contents**: loot spawn points on tables, shelves and floors, filled from tag-weighted loot tables, plus enemy spawn points (indoor groups, roadside wanderers).
- **State flags on prefabs**, such as burning or not, with zombies on fire near burning ones.
- **Lookahead generation and cleanup.** The fog hides a generation horizon probably around 1–2 km ahead.
- **Night overlay.** Night raises enemy density and spawns roaming hordes near towns, including inside walled towns.
- **No-empty-space rule.** Visual filler is always present, and something interactable is usually within 30–60 s of travel.

### 2.3 Predictability vs randomness

- Predictable: towns every 10 km (a rhythm to plan around: "make it to the next town"), the region sequence, and the finale.
- Random: what's between towns, loot contents, merchant positions, region lengths, and which special appears where.
- This gives a **medium-term goal** (next town) with **short-term surprises** (the next roadside stop).

---

## 3. Core gameplay loops

- **Moment-to-moment (~30–60 s):** spot something → stop the train → loot/fight → haul back → keep going.
- **Segment loop (between towns, ~8–12 min):** keep the furnace fed, keep ammo up, fill the sack and flatcar with sellables, survive the night.
- **Town loop:** sell → buy weapons/ammo/coal → (survive a town night siege) → leave nearly broke. The player arrived with $55, peaked at $160 and left with $10.
- **Run loop (60+ min):** push distance toward the finale. Death ends the run with stats.
- **Meta loop:** mastery points *during* runs (2 earned in this run), XP → class perks, Bonds → classes and starting gear, daily class quests, storage upgrades, trains.

**Why stop:** visible buildings (loot), merchants, corpses (fuel), turkeys (food), and needing ammo/fuel.
**Why keep going:** night is coming, the next town is a safe-ish shop, enemies are waking (noise), and the distance counter is the score.

**Scarcity tension [OBS]:**
- The revolver started with **zero reserve ammo**. It was completely empty (0/0) after the first fight at 04:48 and stayed that way for ~1.5 min until the merchant. It was at 2/0 again by 11:10. Every shot matters early.
- Money hit $10 twice. Prices are set so you can never buy everything.
- Fuel is both a timer and a reason to kill (corpses burn).
- The sack holds 10 and was full by 07:55.
- **The death came from running out of ammo plus no healing at hand**, not fuel. Health went from full to critical in ~4 s. The player then survived ~65 s at critical health without healing, even though about six bandages sat on the flatcar. Crossbow bolts ran out (0/0), and the rifle was down to 2/9 when they went down. Ammo, and having medical items *in the sack*, are the real gates on night survival.

**How mechanics reinforce each other:**
- Killing → corpses → fuel.
- Looting → sellables *or* fuel (a chair is both).
- Noise → more enemies → more corpses → more fuel but less ammo.
- Hunting → raw meat → cook at the furnace → sellable/healing food.
- Night → danger → need light (lantern) and ammo → reason to sell more in town.

**Why return:** mastery XP even on a loss, daily quests, class unlocks, "play again with same team" one click from the death screen, and a distance personal best.

---

## 4. Mobile base (the train)

| Aspect | Observed [OBS] | Inference [INF] |
|---|---|---|
| Controls | Cab with throttle/speed gauge; the player stands in the cab to drive | Throttle-only (the track steers); one driver at a time |
| Fuel | Furnace in the cab; FUEL dial (Empty ↔ Full); "Deposit" on hover with a burnable item; F to unstore an item from the sack straight into the furnace | See §4.1 |
| Cooking | Raw turkey near the furnace becomes Cooked Turkey (Sellable) | The furnace doubles as a cooking station |
| Item physics | Items are physical: drag (LMB, release to drop), Rotate (R), Change Axis (T), Weld (Z) / Unweld | Dragged parts use client network ownership and weld constraints to the train |
| Carrying | Sack (10 slots; "Store"/"Unstore" with F, "Pick Up" with E); large items (corpses, furniture, fence pieces) must be dragged | Size or tag decides sackable vs drag-only |
| Storage | Flatcar holds loose and welded loot (bottles, bandages, snake oil, lantern, dynamite, chairs, vases) | Welding stops items sliding off at speed |
| Riding | The player walks freely on the moving train. Zombies board the moving train. | A physics-based train lets humanoids ride |
| Left behind | The train keeps its position when the player leaves; the player had to run back to it | — |
| Mounted weapons | None seen | [PUB] Mountable turrets/cannons exist |
| Defenses | Barbed wire and bear traps sold at the gunsmith | Placeable on the train or the ground |

### 4.1 Fuel numbers

The player alt-tabbed and Googled how fuel works. A Google AI Overview citing the Dead Rails Wiki was visible on screen [PUB via on-screen search, unverified]:

- Fuel is consumed **only while moving**: 1 unit (out of a **2,400-unit tank**) every **0.267 s**, regardless of speed.
- **Coasting** after releasing the controls keeps burning until the train fully stops.
- A **stuck** train (blocked by an entity) burns at the normal rate while covering much less distance.
- The overview also mentions trains named Standard, Armored and Old Faithful.

[INF] Math: 2,400 × 0.267 s ≈ **641 s ≈ 10.7 min of motion per full tank**. At ~60 m/s that is about **38 km per tank**.

The FUEL dial was still ~60–70% full at 13 km. Fuel was not the binding constraint in this run; ammo was. Coal costs $20 at the general store and also appeared at merchant #2.

### 4.2 Adapting this to a freely steerable steamship

- Throttle becomes an **engine telegraph** (Full Astern … Full Ahead) plus a **helm wheel**. Autopilot holds a bearing toward the next harbor waypoint.
- The furnace becomes the **boiler**. Stokers feed it below deck, with a big pressure gauge on the bridge. The boiler also cooks fish, so fishing feeds both food and fuel.
- The flatcar becomes the **cargo deck / hold**. Welding becomes **lashing** (ropes). Unlashed cargo slides with roll and can go overboard. Keep the roll gentle.
- Boarding: pirates board with grapples from their own boats; infected climb up from the water at night.
- Mounts: harpoon gun, cannons and minigun turrets on fixed **hardpoints** (rail sockets) to limit exploits.
- Leaving the ship: anchor drop (so the ship doesn't drift away) plus a rowboat. Coming back is part of the risk.

---

## 5. Economy

### 5.1 Full money ledger for this run [OBS]

Every money change in the run, reconciled against the results screen:

| Time | Event | Δ | Balance |
|---|---|---|---|
| 01:55 | Starting cash | — | **$20** |
| 02:15 | Sold tutorial Gold Bar | +50 | $70 |
| 02:35 | Bought Coal (start town) | −20 | $50 |
| 03:25 | "Store 5 Unique Items" objective | +20 [INF] | $70 |
| 06:20 | Merchant Light Ammo, 1 box | −15 | $55 |
| 13:20–13:30 | Sold loot at Trading Post | +80 | $135 |
| 14:25 | Coal | −20 | $115 |
| 14:36 | Second coal | −20 | $95 |
| 14:50 | Arrows | −10 | $85 |
| 14:55 | Crossbow (register 025) | −25 | $60 |
| 17:15 | Sold loot | +100 | $160 |
| 17:45–17:50 | Light Ammo ×5 at $12 (revolver reserve → 92) | −60 | $100 |
| 18:45 | Rifle (register 075) | −75 | $25 |
| 18:55 | Medium Ammo ×1 (register 015) | −15 | $10 |

- **Sales total $230**, which matches "Money Earned 230" on the results screen. So the objective reward isn't counted as "earned".
- **Purchases total $260**, which matches "Money Spent 260".
- $20 + 230 + 20 − 260 = **$10** ✓.

### 5.2 Prices seen

| Item | Price | Source |
|---|---|---|
| Coal | $20 | Register "020", three times |
| Light Ammo box (~24 rounds) | $12 in town, $15 from a merchant | Register "036" for 3; merchant "Buy 15" |
| Medium Ammo box | $15 | Register "015"; "030" for 2 |
| Arrows | $10 | Register "010" |
| Crossbow | $25 | Register "025" |
| Rifle | $75 | Register "075" |
| Holy Hand Grenade (rare) | $500 | Animated register in a roadside shop |
| Tutorial gold bar (sell) | $50 | Money bag label |
| Loot (sell) | $5, $10, $15, $30 per item seen | Floating labels / money bags |
| Merchant budget | $550 | Sign |
| Starting gear (lobby, Bonds) | Chestplate 10, Helmet 7, Rifle 5, Revolver 3, Shotgun 3, Molotov 3 | Buy Gear panel |
| Classes (Bonds) | 15–100 | Classes panel |
| Self Revive (Robux) | 35 | Roblox purchase prompt |
| Boost XP | 75 premium | Mastery panel |

### 5.3 Item catalog seen [OBS]

| Item | Tags on label | Notes |
|---|---|---|
| Gold Bar | Sellable | Tutorial item, $50 |
| Money Bag | — | Loot ($50 at spawn) and the result of selling; "Collect [E]" |
| Coal | Fuel | $20 at general stores and merchants |
| Glass Bottle | *Kerosene: 40%* · Sellable | Has a fill level. [INF] Liquid fuel content. |
| Bandage | Medical · Sellable | Common; revive item for teammates |
| Snake Oil | Medical · Sellable | Doctor class starts with 2 |
| Lantern | Heat Source | Light at night |
| Chair | Sellable · Fuel | Classic burn-or-sell choice |
| Vase | Sellable | |
| Canteen | Sellable | |
| Newspaper | Fuel | Lore text; readable |
| Book | — | Seen on the floor (11:24) |
| Dynamite | — | Bundles carried on the flatcar |
| Turkey → Cooked Turkey | → Sellable | Cooked at the furnace |
| Saddle, barbed wire, bear trap | — | Gunsmith goods |
| Shotgun (and other guns) | Sellable | Gunsmith rack |
| Holy Hand Grenade | — | Rare, $500 |
| Light / Medium Ammo, Shotgun Shells, Arrows | Ammo | Can't be sold to merchants |
| Zombie Walker / Runner corpses | Fuel | Dragged, not sacked |
| Welded (any item) | *Welded* shown in orange | State tag added by welding |

### 5.4 Structure

- **Temporary run currency ($):** comes from selling physical loot at towns or merchants. Goes to fuel, weapons, ammo, medical and defenses. Lost on death.
- **Permanent currency (Bonds):** buys classes, starting gear and storage upgrades.
- **Mastery points:** earned mid-run (+1 at 10:25 and 26:25). Spent on per-class trees.
- **Robux:** Self Revive (35, offered with a ~15 s countdown while downed), Revive everyone (results screen), Boost XP.

### 5.5 How the economy drives exploration [INF]

Money is earned only by *physically hauling stuff back*. Every building is a potential paycheck, every town converts it, and prices leave you nearly broke after each town. That forces you to stop again.

Other things that keep money flowing:
- The burn-or-sell choice adds tension.
- Merchants that won't buy ammo stop players from cycling ammo for cash.
- The merchant markup ($15 vs $12) rewards waiting for a town.
- A **$500 rare item** in a roadside shop is an aspirational price anchor, and a reason to haul more.
- The Sheriff's **outlaw bounty** gives a second, combat-based income source.
- Selling feels good because each item visibly turns into its own money bag.

---

## 6. Combat and encounters

| Enemy | Observed behavior [OBS] |
|---|---|
| Zombie Walker | Slow, in groups inside and around buildings. Woken by gunshots ("You have alerted the horde!"). |
| Zombie Runner | Faster. Chases along the tracks and climbs onto the moving train. |
| Burning zombie | On fire near burning buildings |
| Night hordes | 10–15+ around night towns, including inside the walled 10 km town. They surround a stationary player. |
| **Sleeping zombies** | Lie dormant outside or inside houses. A red off-screen marker points to them. *"Getting too close or hurting it will wake it."* |
| Stillwater prisoners | Striped uniforms, masked. Walk out from the prison across open sand in pairs and deal ranged damage. |
| Outlaw (probable) | A black-clad masked humanoid entered the gunsmith at night and was shot. A Sheriff mat reads "Place outlaws here to claim bounty". |
| Town guards (friendly NPCs) | Rifle-armed figures on the 10 km town walls, plus a cowboy NPC walking the street |
| Hazards | A large explosion at the Furniture store (04:34) did heavy damage. Burning buildings. |
| Wildlife | Wild turkeys (passive, huntable, cookable), including inside towns and in the red desert |

- **Weapons:**
  - Shovel (melee, "Swing").
  - Revolver: 6-round cylinder, light ammo.
  - Crossbow: 1 bolt, arrows.
  - Rifle: lever-action style, 6 in the magazine.
  - Ammo types: Light, Medium, Shotgun Shells, Arrows. A Molotov exists in the lobby gear shop.
- **Feedback:** per-enemy overhead health bars, red damage flash, health bar color (green → yellow → red), and a red-triangle off-screen danger marker with an arrow.
- **Pacing [INF]:** daytime = small groups you choose to engage. Night = the game chooses for you. Special locations = dense, high-reward fights. Noise is the player-controlled difficulty knob: melee is quiet, guns are loud.
- **Downed state:**
  - "Revive with Bandage" (teammate).
  - A ~14 s "Self Revive" countdown that is a 35 Robux purchase.
  - Then the results screen.
  - Dead players can be revived at a town **Cemetery** ("Revive Dead Players Here!").
  - Solo players have no free revive.
- **Lethality:** once surrounded at night, health went from full to critical in ~4 s.
- **Zombie Blood %** [OBS text; effect unknown]: shown in green text (1% → 9%) or red text (13%). It rises with melee kills and **decays over time** (5% → 1% within ~10 s). [INF] It may affect zombie aggro, or be cosmetic or infection-related.

---

## 7. User experience

- **HUD [OBS]:**
  - Cash (left, big green serif) and ammo `mag/reserve` (left).
  - Health bar (top-right) and stamina ring (center, lightning icon, red when exhausted).
  - Hotbar (bottom-center, numbered; slots added as weapons are bought).
  - Contextual **control-hint stack** (bottom-right) that changes with what you hold or aim at.
  - Objectives panel (top-right, collapsible) and sack count (large serif, top-right while the sack is held).
  - Difficulty and party ID pills (top-left), plus a "Deposit" button (left) when holding a burnable item near the furnace.
- **Feedback:** hover outlines (yellow = interactable, white = enemy/corpse), 3D item labels with tags, floating value labels on money bags, enemy health bars, toasts ("Completed: …", "New objectives are available!"), and big center rewards ("+1 MASTERY POINT").
- **Onboarding:** lightbulb tutorial hints, a mouse-icon action hint ("Release the drag key…"), a key-icon hint ("Press [F]…"), a red-triangle warning hint, and an info "i" + arrow marker pointing to objectives and shops.
- **Readability issues:**
  - The dashboard is unreadable at night.
  - The fuel rules were unclear enough that the player searched the web.
  - The sack viewmodel covers the screen.
  - Enemies are low-contrast in the red region.
  - The Self Revive Robux prompt pops up over the downed screen.
  - **There's no quick-heal.** The player sat at critical health for ~65 s with bandages on the flatcar but none in the sack. Healing items need to be reachable in a fight (a dedicated med slot or a key).
  - The "New objectives are available!" toast fired at least 7 times in the town, and the player never opened the panel. The repeated toast becomes noise.
- **Mobile [not observable; PC recording]:** every hint shows a keyboard binding (Z/R/T/F/E). Dead Sailors needs contextual touch buttons for Drag / Rotate / Lash / Stow / Fire.

---

## 8. Dead Rails → Dead Sailors adaptation table

| Dead Rails mechanic | Decision | Dead Sailors version |
|---|---|---|
| Train on rails (1D) | **Replace** | Steerable steamship (reuse Boat Rivals movement). Optional autopilot to the next harbor waypoint. |
| Throttle + speed gauge | Adapt | Engine telegraph + helm; bridge instruments (compass, boiler pressure, log distance, clock) |
| Furnace + coal + corpses as fuel | Adapt | Boiler; coal, driftwood, furniture, and *corpses* (pirate bodies; infected burn green). Keep burn-vs-sell. |
| Furnace cooks food | Keep | Boiler galley: cook fish and meat for healing or sale |
| Fuel readout | **Improve** | Big boiler pressure gauge plus a HUD pip near the helm or boiler; state the "idle doesn't burn" rule in-game |
| Tutorial chain in the start town | Keep | Home harbor tutorial: sell a pearl → buy coal → stow → stoke boiler → cast off |
| — | **Add** | Fishing: emergency fuel (fish oil / driftwood) plus random loot |
| Sack (10) + dragging | Keep | Sea bag; drag large cargo |
| Weld | Adapt | **Lash** with ropes; unlashed cargo slides on heavy swell |
| Flatcar storage | Adapt | Cargo deck + hold (hold = safe from waves, slower access) |
| Guaranteed towns every 10 km, with wall guards | Keep | Fortified harbors every 10 km with cannon batteries; home harbor city with shop canal |
| Night sieges inside towns | Keep | Harbor raids at night: the harbor isn't fully safe |
| Roadside buildings | Replace | Islands, fishing villages, wrecks, pirate coves, debris fields, ruins, lighthouses |
| Wandering merchant (sells coal, won't buy ammo) | Adapt | Trader junk/barge you meet at sea, with the same restrictions |
| Region bands + title cards | Keep and push | Seas of escalating weirdness, ending in near-black water with violet sky near R'lyeh. Always show a title card (Dead Rails skipped one for the red region). |
| Lore newspapers (sequenced, burnable) | Adapt | Ship's logs and bottled messages telling the Dagon/R'lyeh story in order. Keep them burnable, so lore competes with fuel. |
| Sleeping zombies + off-screen marker | Keep | Dormant drowned sailors on wrecks and beaches; a "do I sneak past?" choice |
| Sheriff outlaw bounty | Adapt | Harbormaster pays bounties for pirate captains' bodies |
| Cemetery revive in towns | Adapt | Harbor chapel or shrine where dead crewmates are revived |
| Unattended roadside shop with a $500 rare item | Keep | Derelict chandlery on an island selling one cursed relic at a huge price |
| Cooking at the furnace | Keep | Galley cooks fish and meat |
| No quick-heal | **Improve** | A dedicated medical slot or key; a warning when health is critical with meds in the hold |
| Special locations (prison, fort…) | Replace | Pirate fortress, sunken cathedral, Dagon's black island + monolith |
| Night hordes | Adapt | Night boarding parties; infected climbing from the water; fog banks |
| Zombies | Replace | Skeletons (early) → pirates → infected sailors → deep ones |
| Ranged human enemies (prison) | Adapt | Pirate musketeers and cannon crews |
| Noise mechanic ("alerted the horde") | Keep | Cannon fire draws ships and creatures |
| Leaving the train | Adapt | Rowboat/skiff or swimming ashore; **sharks** punish long swims; drop anchor first |
| Barbed wire / bear traps | Adapt | Boarding nets, spiked rails, tar slicks |
| Mounted guns | Keep | Harpoon, cannons, minigun turrets (reuse Boat Rivals turrets/projectiles) |
| Classes + mastery + starting gear (Bonds) | Adapt | Roles such as Captain, Stoker, Harpooner, Surgeon, Cartographer, Cultist; starting gear bought with permanent currency |
| Mastery points earned mid-run | Keep | "+1 Renown" mid-voyage |
| Trains (unlockable) | Adapt | Shipyard hulls; plus **capturable ships** found mid-run (a new mechanic) |
| Bonds | Adapt | Permanent currency (e.g. *Doubloons* or *Salvage Writs*) |
| Map edge | Replace | **Kraken boundary**: fog wall → tentacle warning → hull damage → death |
| Final battle | Replace | R'lyeh rises; Cthulhu encounter |
| Allow Invaders / Invade tab | Defer | Consider for post-launch (rival crew at night) |
| 35-Robux Self Revive pop-up on downed screen | Reconsider | Keep monetization fair; cosmetic-first recommended; never interrupt the death screen |
| Wildlife (turkey) | Adapt | Whales (ambient), gulls, fish schools (fishing hotspots), seabirds you can shoot for food |

---

## 9. Proposed technical architecture (Dead Sailors)

This is a plan, not an implementation.

```
ServerScriptService/Server
  Expedition/        RunController (state machine: Lobby → Harbor → AtSea → Finale → Results)
  WorldGen/          Seed, RoutePlanner, RegionBands, ChunkGenerator, POIPlacer, LootSpawner, Cleanup
  Ship/              ShipService (reuse Boat Rivals), BoilerService, AutopilotService, Hardpoints, Anchor
  Items/             ItemRegistry (tags: Fuel/Sellable/Medical/Heat/Food/Cursed), DragAuthority, LashService, Cooking
  Economy/           RunWallet, Shops (harbor + trader), Registers, Objectives, PersistentCurrency
  Enemies/           SpawnDirector (distance+time+noise budget), AI (skeleton/pirate/infected/shark)
  Environment/       DayNight, RegionService (lighting presets + title cards), KrakenBoundary, Weather
  Encounters/        Dagon, Rlyeh finale
  Tutorial/          Harbor tutorial hint chain
  Data/              PlayerData (ProfileStore-style session locking)
ReplicatedStorage/Shared
  Config/            Balance tables (one file per system), Regions, LootTables, Prices
  Net/               Remotes (typed wrappers)
StarterPlayerScripts/Client
  Controllers/       Input (KB/gamepad/touch), Drag, Helm, Fishing, Camera, HUD, RegionFX, Hints
```

**Key decisions:**
- **Coordinates:** an 80 km route at 1 stud = 1 m is 80,000 studs. Center the route on the origin (start at x = −40,000, finale at +40,000) so no position exceeds 40k studs, which keeps float32 jitter low. Keep the lateral playable band around ±2–4 km, with the Kraken boundary enforcing it. The displayed distance is the ship's projection onto the route spline.
- **Generation:** deterministic per-run seed. Chunks of about 500 studs along the route spline. Region band lengths rolled per run. Generate 2–3 km ahead and clean up about 1 km behind. Use `StreamingEnabled` with persistent models only for the ship.
- **Ship physics:** server-owned assembly moved by constraints (`LinearVelocity`/`AngularVelocity`/buoyancy), *not* CFrame tweens, so players and items ride correctly. Reuse Boat Rivals' controller once it's audited.
- **Ocean:** Roblox terrain water across 80 km is expensive. Options are (a) a mesh ocean plane that follows the ship with wave displacement on the client and simple buoyancy on the server, or (b) terrain water filled per chunk and cleared behind. Decide after reviewing Boat Rivals.
- **Server authority:** all money, loot rolls, fuel, damage and shop transactions run on the server. Dragging gives temporary client network ownership with server distance/speed checks. Registers read server-side prices.
- **Enemy director:** a spawn budget that depends on distance, time of day, region, noise events and party size.

---

## 10. Technical risks

1. **Players and items on a moving, rolling ship:** jitter, falling through decks, items sliding. Mitigate with a physics-driven hull, low roll, lashing, and deck colliders.
2. **Float precision over 80 km:** handled with origin-centered routing and a lateral bound.
3. **Ocean rendering and performance on mobile.**
4. **Physics item count:** dozens of loose loot parts per ship (the flatcar held 15+ by 12:00). Mitigate with a sleep/anchor policy, a per-ship cap, and cleanup behind the ship.
5. **Network ownership exploits** while dragging (teleporting loot). Mitigate with server validation.
6. **Free steering breaks pacing.** Players can skip content or wander. Mitigate with a route corridor, POIs that pull players near the route, harbors on the route, and autopilot.
7. **Boat Rivals reuse:** that project wasn't found in `RobloxProjects/`. Its code needs an audit for compatibility (Rojo layout, networking model, mobile controls).
8. **Enemy pathfinding on a moving ship** (boarders). Use custom steering on deck rather than PathfindingService.
9. **DataStore integrity** for permanent currency and ship unlocks (session locking).
10. **IP distance:** keep names, UI art, fonts and specific mechanics distinct enough that Dead Sailors reads as its own game.

---

## 11. Recommended starting balance (tune in playtests)

| Parameter | Start value | Rationale |
|---|---|---|
| Expedition length | 80 km | Per concept |
| Harbors | 0 (home), 10, 20 … 70 km; finale at 80 | Same rhythm as Dead Rails, which works |
| Cruise speed | 35–45 displayed m/s | Slower than the train (60) reads as "ship", and pure travel stays ~30–38 min |
| Target full-run length | 60–80 min | Stops add about 1.5× travel time |
| Day length | 9 real min, 25% night | Matches observed |
| Boiler capacity | 100 units (display) | |
| Burn rate | Only while the screw turns; a full boiler ≈ 15 km at cruise | Dead Rails' tank lasts ~38 km, and fuel never bit in this run. Tighter fuel makes fishing and coal matter, while still letting a full boiler clear one harbor-to-harbor leg. |
| Fuel values | Coal 25, crate 12, furniture 10, corpse 8, driftwood 5, fish 3 | |
| Coal price | $20 | Matches observed; feels right relative to $15 ammo |
| Starting cash | $20 plus a tutorial sellable worth $50 | Matches observed; the tutorial teaches selling |
| First objective reward | $20 | Matches observed |
| Sea bag | 10 slots (+5 with upgrade) | Observed |
| Starting weapon | Revolver with 6 loaded + 6 reserve | Dead Rails' zero reserve felt punishing; ammo was the cause of death |
| Ammo | $12 per light box (~24 rounds) in harbors, $15 from traders; at least one ammo source everywhere | Matches observed. Ammo was the true run-ender. |
| Rare relic for sale | One per 10–20 km at ~$500 | Matches the Holy Hand Grenade anchor |
| Night length | ~1 min 45 s–2 min | Matches observed |
| Fishing | 20–40 s bite; 55% fish/junk, 35% sellable, 9% rare, 1% cursed | Emergency fuel plus gambling |
| Shark | Warning at 8 s in water; first bite at 12 s; bites every 3 s | |
| Kraken boundary | Warning at 2.5 km lateral; damage at 3 km; death at 3.3 km | |
| POI spacing | Something interactable within 45 s of travel | Observed ~30–60 s |
| Traders | About one per 9–10 km, offset from harbors | Observed ~9.4 km apart |
| Harbor shop exit target | Players leave with ~10–20% of their entry cash | Observed behavior |

---

## 12. Unanswered by the recording

1. Exact fuel units per item (coal, corpse, furniture). The tank and burn figures come from an on-screen web search, not the game.
2. What **Zombie Blood %** does, and why its text color changes. It's known to rise with melee kills and decay over time.
3. Whether **Bonds** drop during runs, and how much XP or Bonds a run awards on death.
4. Most shop prices beyond those in §5.2 (doctor, defenses, shotgun, other guns).
5. How enemy count scales with party size, difficulty and distance.
6. Whether night spawns are timed, distance-based or noise-based.
7. What lies past 16 km, including the finale in v0.55.
8. Whether the train can be damaged or destroyed.
9. Mounted weapons, train upgrades, and alternate trains (not seen in game).
10. What *Invade* mode, *Endless Mode* and *Allow Invaders* look like in practice.
11. Multiplayer dynamics such as role splitting and item sharing (the run was solo).
12. Mobile controls (the recording is on PC).
13. The meaning of the floating "12" at the gunsmith. (The "154" register is solved: it was mid-animation, counting up to a $500 price.)
14. What the "new objectives" in the 10 km town actually were (the panel was collapsed).
15. What caused the explosion at the Furniture store (04:34). Possibly an explosive barrel or the burning building.
16. Whether the black-clad masked figure in the gunsmith (18:52) was an outlaw NPC or an invading player.
17. What the Holy Hand Grenade does, and whether roadside shops are random or fixed.

---

## 13. Why Dead Rails is compelling, and how Dead Sailors differs

**Why it works:** a fast vehicle in a world that keeps giving you reasons to stop. Every stop is a small risk-for-reward gamble whose payoff you physically carry home. The furnace turns violence into progress. Towns every 10 km give a clear "make it to the next one" goal. Night and region changes keep the mood moving. Cheap geometry is carried by strong lighting. The run you watched ended because ammo ran out during a night horde, with the bandages still sitting on the flatcar. That kind of resource-driven death, where you can see what you'd do differently, is what makes people hit "play again".

**How Dead Sailors can be its own thing:**
- **Steering is the big difference.** Where you go is now your choice, and the ocean's fog, swell and weather are the threats.
- **Water as a hazard:** going ashore costs time and risks sharks; fishing is a quiet alternative to fighting.
- **Ships as loot:** capturing a derelict and sailing two hulls is something trains can't do.
- **Cosmic-horror escalation** instead of a western road trip. Region grading descends from clear sea into Lovecraftian dread, ending at R'lyeh.
