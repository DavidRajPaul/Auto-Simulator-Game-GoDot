# 🛺 Namma Auto: Chennai Rickshaw Simulator 3D

[![Android Build](https://github.com/DavidRajPaul/Auto-Simulator-Game-GoDot/actions/workflows/android-build.yml/badge.svg)](https://github.com/DavidRajPaul/Auto-Simulator-Game-GoDot/actions/workflows/android-build.yml)

A culturally authentic auto-rickshaw driving and economy simulator set in real-size Chennai, built in **Godot 4.5.1** for budget Android phones. Most of the code is written by AI coding agents (Claude Code, Codex, Cursor) working under the rules in [`AGENTS.md`](AGENTS.md).

> **Pitch:** Drive a yellow-and-black Bajaj RE through Mylapore, Marina Beach and Anna Salai on the real OpenStreetMap street grid. Haggle fares in Tanglish ("Meter Podu vs. Bargain"), squeeze through gaps between TNSTC buses, survive the Northeast Monsoon, and build your Auto Stand reputation. Free Roam and Savari (passenger) mode are open from minute one, with no parking-gate grind.

| Main menu | Mylapore at 1 : 1 (real OSM buildings, osm2streets lanes) | Monsoon night |
|---|---|---|
| ![Main menu](docs/images/ingame_main_menu.png) | ![Mylapore, real size](docs/images/ingame_mylapore_real_size.png) | ![Monsoon night](docs/images/ingame_monsoon_night.png) |

| Driving HUD | Chennai people on the kerbs |
|---|---|
| ![Driving HUD on a Chennai street](docs/images/city_street.jpg) | ![Pedestrians in sarees, veshti and churidar](docs/images/city_people.jpg) |

---

## 🚨 Launch command centre — January 2027 target

> **Updated 31 October 2026 after external playtest:** A player praised the game but said the roads looked empty and did not feel like Chennai. **Street bustle and authentic roadside occupancy are now a launch-critical quality pillar**, ahead of additional landmarks or map expansion. Target release: **January 2027**, exact day not committed.

**Status: NOT STORE READY.** Code merged ≠ device acceptance. No new map expansions or story missions until the priorities below pass.

### Current integration state

- [x] PR #49 — processed individual two-wheelers and corrected police SUV — merged; Android appearance still needs visual QA.
- [x] PR #50 — recolouring original player auto without replacing body — merged; paint/save Android QA remains.
- [x] PR #51 — seated driver, auto/traffic ground alignment, pedestrian surface height — merged; verify on real phone.
- [ ] Main branch CI, full first-ride usability and 20–30-minute real-device performance acceptance still require documented evidence.

### Revised launch priorities (strict order)

| Rank | Priority | Deliverable | Acceptance gate |
|---|---|---|---|
| **1** | **P0 — Stability** | Fix new regressions after #49–#51: tutorial darkness, seated hero driver (no exit/re-entry in release 1), grounded traffic and pedestrians, original-auto paint, Android CI. | Clean main CI; screenshots of cockpit/chase/top-down; no obvious clipping/floating or chassis swapping. |
| **2** | **P0 — Core playable journey** | Tutorial → first savari pickup → bargaining → GPS → drop-off → fare → save/relaunch; garage entry/repairs/upgrades/paint and money persistence. | One uninterrupted 10–15-minute phone run without softlock, broken taps, lost progress or inconsistent vehicle identity. |
| **3** | **P0 — Chennai Street Life / density** | Fill believable kerbs and commercial frontages: parked scooters/bikes/cars/autos, MTC buses, tea kadai customers, shop vendors, bus-stop queues, visible street commerce, pedestrian clusters and appropriate moving traffic. | Mylapore benchmark route looks occupied during day/evening without trapping the player or blocking intersections and driveways. |
| **4** | **P0 — District authenticity** | Different density/style presets for Mylapore, Triplicane, T. Nagar, Marina, commercial corridors and residential roads. Use OSM roads/building footprints, land-use/POIs and deterministic seeded placement; keep landmarks at correct sites. | Five blind local playtesters can distinguish test neighbourhoods from in-game views; collect feedback and fix major misses. |
| **5** | **P0 — Performance scalability** | MultiMesh for repeated parked props, LOD/culling for pedestrians/shops, pooled moving traffic, chunk streaming, density scaling by device tier, collision/route clearance. | Maintain ≤150 draw calls target and ≤18 active pooled AI vehicles unless measured hardware evidence supports revised limits; 20–30-minute budget Android run with acceptable FPS/heat/RAM and no severe stutter. |
| **6** | **P0 — Production readiness** | Signed AAB, release version/package, install/upgrade QA, asset license & credits audit, Play policies/privacy/data safety, listing and tester enrollment. | Store-compliant artifact, green release pipeline, Play Console eligibility and testing evidence. |
| **7** | **P1 — Polish** | Street signs and contextual navigation labels, garage orientation/parking bay, Chennai ambience and varied animations. | No conspicuous repeated props or confusing route indications in key benchmark route. |
| **8** | **P2 — Postlaunch** | New map regions, more iconic landmarks, missions, new vehicles, cinematic garages, monetization expansion, LiveOps. | Deferred; never displace P0 quality and release gates. |

### P0.2 roadside parking — implementation branch

The kerbside parking pass uses reproducible OSM road-edge sampling instead of unconstrained random positions. The generated `data/world/dress/c_*.json` `parking` entries contain scooters, cars and autos, with district/road-class densities, junction setbacks and building-footprint clearance. The chunk streamer draws actual traffic GLB meshes through MultiMesh and combines stationary collision into one hull per chunk; parked scenery does not count toward the moving 18-vehicle AI budget.

**Build the map data:** run `python3 tools/osm/build_street_dressing.py` then `python3 tools/osm/build_roadside_parking.py` then `python3 tools/osm/append_street_shops.py`, or use the OSM Import workflow on this branch. The parking generator must run **after** street dressing, which replaces its output files. Generated `data/world/dress/` JSON changes must be committed before shipped Android builds show parking. **Acceptance still pending:** device screenshots and playtest on Kapaleeshwarar tank → Luz Corner → R.K. Mutt Road; confirm vehicles align and are grounded, intersections and sidewalks remain navigable, and frame/draw-call budgets pass. Procedural density is a visual tuning hypothesis, not measured parking inventory.

### Chennai Street Life implementation order

1. **Measure before spawning:** screenshot/video comparison at matching Mylapore viewpoints; identify dead frontages, unrealistic open parcels and gaps. Do not erase legitimate open grounds, water or public spaces.
2. **Static occupancy first:** properly scaled parked two-wheelers/cars/autos on legal/credible kerb segments, tea stalls, shopfront props, bus-stop furniture and customers. Respect sidewalk passability, road clearance, turns, fire access and collision.
3. **Dynamic density second:** zone/time-weighted MTC buses, auto/2-wheeler traffic, delivery riders, pedestrians and clusters around POIs. Maintain traversable lanes and avoid artificial gridlock.
4. **District presets third:** Mylapore temple/market, Triplicane old residential, T. Nagar shopping, Marina waterfront and quieter residential areas; use seeded and data-driven placement instead of global randomness.
5. **Optimize and validate:** mobile LOD, MultiMesh/culling, deterministic regression maps, no roads overlapped by buildings or parked vehicles; capture FPS, draw calls, RAM, collisions and player route completion.

**Proposed test densities are tuning hypotheses, not real Chennai measured counts.** Start with one Mylapore benchmark zone, profile on a 3–4 GB Android phone, then scale to other neighbourhoods. Prioritise visual richness without harming playability.

### Test devices and benchmark route (owner, 31 Oct)

- **Devices:** OnePlus Pad (primary), Moto G40 (budget check).
- **Benchmark route:** Kapaleeshwarar temple tank → Luz Corner → R.K. Mutt Road. Before/after screenshots and density tuning for street life (ranks 3–5) are taken on this route first.
- **Budget rule:** the ≤ 18 limit counts **moving pooled AI vehicles** only; parked vehicles and static street props are batched (MultiMesh) and budgeted by draw calls instead.

### Deferred to release 2 (decided, not in the first release)

- **On-foot hero mode** — getting out of the auto, walking/running/jumping around the city, parked-auto marker on the maps, re-entering. Removed from release 1 on 31 Oct (owner decision): the hero stays seated at the handlebar. The previous implementation (`scripts/hero/HeroFreeRoam.gd`, `SignalBus.on_foot_changed` / `parked_auto_position_changed`, map "Parked Auto" pins) is in git history before the removal commit and can be restored as a starting point. The animated `assets/models/hero/namma_auto_hero.glb` (walk / run / jump / fall / wave clips) is kept for it; it needs collapsing from 33 mesh parts (= 33 draw calls) before it can walk the streets.

### Future releases (owner list, 24 Dec 2026)

Not in 1.0. Graphics ideas come from a tester who is a 3D designer, checked against the code.

**Graphics**

- [ ] Normal and roughness maps on roads and buildings (today only the player's auto has them)
- [ ] Ambient occlusion baked into the textures (real-time AO needs Forward+, the game uses the Mobile renderer)
- [ ] Better water: sky reflection with Fresnel, more realistic waves
- [ ] Fresnel rim light on the auto
- [ ] Softer skin (subsurface look) on people; today only leaves let light through
- [ ] Shadow quality pass: more softness choices, and soft shadows on Low if budget phones can afford them
- [ ] Richer procedural noise on walls and ground
- [ ] Volumetric fog look: Forward+ only, so a cheap fake (light shafts at dawn and in the monsoon)
- [ ] Planar reflections and water caustics: only if they fit the frame budget on the Moto G40

Already in the game: ACES tone mapping, glow on lights and soft sun shadows (Medium and High), procedural noise on roads, sky and water.

**Gameplay**

- [ ] Police chase after a passenger's SOS: jeeps with their own siren, road block, "caught" screen (planned for 1.1)
- [ ] One painted portrait per passenger character
- [ ] Voices for the passengers' comfort and warning lines

### Revised release sequence

| Window | Delivery | Exit gate |
|---|---|---|
| **Early November 2026** | Regression-free merged build, first-ride/garage smoke tests, benchmark viewpoints and placement rules | Stable core, baseline screenshots |
| **Mid–late November 2026** | Mylapore static kerb occupancy, active street commerce, buses/pedestrians, density and performance tests | Mylapore looks alive and drives well |
| **December 2026** | District presets and authenticity playtest, low-end Android tuning, sound/wayfinding polish, licensing and store preparation | Feature freeze and signed release candidate |
| **January 2027** | Closed-test feedback, Play submission/production access where eligible, controlled release | Release only when Play and quality gates pass |

**Store dependency:** production access can require at least 12 opted-in closed testers for 14 continuous days on eligible new personal developer accounts. Begin setup in parallel; January is a target, not a guaranteed Play publication date. [Google Play testing requirements](https://support.google.com/googleplay/android-developer/answer/14151465).

## 📌 At a glance

| | |
|---|---|
| **Genre** | Open-city driving + economy sim (hybrid-casual / mid-core) |
| **Platform** | **Android only** (Google Play), arm64-v8a + armeabi-v7a |
| **Engine** | Godot 4.5.1 (pinned in CI), Mobile renderer + GLES3 fallback, Jolt Physics 3D |
| **Language** | Fully statically typed GDScript 2.0 (untyped declarations are errors) |
| **Target device** | Helio G85 / Snapdragon 680, 3–4 GB RAM, 60 FPS |
| **Budgets** | ≤ 150 draw calls · ≤ 18 pooled AI vehicles · < 85 MB `.aab` |
| **Map** | Real size (1 : 1), 7.0 × 5.9 km; latest density rebuild reports **28,355 total buildings (16,871 OSM + 11,484 infill)** |
| **Languages** | English and தமிழ் (UI), Tanglish rider dialogue |
| **Monetization** | Hybrid: rewarded + capped interstitial ads (placeholder provider today), Play Billing IAP later |
| **Version** | `0.5.0-mvp` development build · 11 headless suites; latest merged-main CI must be checked before release |
| **Status** | **Pre-release, NOT store-ready.** Core game implemented; world visuals, manual Android QA, missions, platform integrations and release compliance remain open |

### Design pillars
1. **Madras Soul** – real Chennai streets, Tamil/English boards, TN buses and lorries, sarees and veshtis on the kerbs, Tanglish riders.
2. **Immediate freedom** – the whole city, Free Roam and Savari are open at install. Levels only unlock cosmetics and the EV.
3. **Meter vs. Bargain** – 5-second fare haggling, LPG/EV management, auto condition, Auto Stand respect.
4. **AI-agent modularity** – `SignalBus` decoupling, tunables in `.tres` resources, generated data, headless CLI tests.

---

## 🎮 What's in the game today

**Driving**
- 3-wheel raycast delta-trike (1 steerable front wheel, 2 rear drive wheels) with anti-roll, two-wheel "Gethu" tilt, torque curve and aero drag (0–35 km/h in 2.8 s, 58 km/h top).
- Real reverse gear (D/R), indicators with lamps and relay tick that self-cancel after the turn, brake/reverse lamps, handbrake, three horn tiers that decide which traffic gives way.
- Chase, cockpit (stabilised "neck") and top-down cameras; drag to orbit the chase camera freely; physics interpolation for smooth motion.
- Monsoon flood spots stall the engine; kick-start back to life in a steady rhythm (mashing floods it).
- Thunderstorms (most rainy days): lightning lights the street, the air and the clouds from the strike's side with a real flicker of return strokes, bolts with branches, and real thunder recordings that arrive distance / 343 s later — a close strike cracks loud and bright, a far one rumbles low and quiet, panned to its side (`docs/CHENNAI_THUNDERSTORMS.md`).
- Collisions: sliding chamfered hull, crunch/scrape sounds, sparks, dust, camera jolt, haptics; crashes wear the auto's condition.
- Comfort pack: auto-recover when flipped, "Reset auto" when stuck, compact guidance distance in the top HUD, gentle steering curve, speed-based FOV.

**Chennai**
- Real roads from OpenStreetMap through A/B Street's osm2streets (lanes, sidewalks, junctions, markings; left-hand driving), streamed in 250 m chunks on worker threads. Lane counts follow the real city across the whole map (`tools/osm/audit_road_widths.py`: three lanes each way on Anna Salai, Kamarajar Salai and Radhakrishnan Salai, at least two on every one-way arterial, four on two-way main roads).
- Chennai's real roundabouts as raised traffic islands with black-and-yellow kerbs: Temple Tower in Nandanam, the College Road circle in Nungambakkam, and Gemini Circle under the Anna Flyover with its two bronze horse-tamer statues and fountains (`tools/osm/build_roundabouts.py`).
- Chennai LED signal poles: a cantilever pole whose LED strips, lamps and countdown all glow red, amber or green, so the light reads from far down the road ([day](docs/images/signal_led_day.jpg), [night](docs/images/signal_led_night.jpg)).
- Forgiving traffic signals: a ₹100 red-light fine, no offences at all during a side quest, the first red of the day is a constable's warning, a light that just turned red is never fined, the full challan waits until you've parked, and Settings can make fines warnings-only or off.
- Night lights: about 10,700 street lights (double-arm LED poles down the medians, kerb poles on main roads, LED brackets on the EB poles of every street), each throwing a pool of light on the road and glowing through the humid air, with wet-road reflections in rain.
- Greater Chennai Police assistance booths on the kerb at big junctions, each with the real station code and area in English and Tamil (R-1 Mambalam, E-1 Mylapore, D-5 Marina …), a constable beside it waving the green road on.
- OSM building footprints plus procedural infill (28,355 total in the latest density build) with a Chennai facade atlas (grilled windows, sunshades, balconies, AC units, Tamil/English shop boards, temple stripes), parapets, stair head-rooms with black Sintex tanks, awnings; lit windows at night.
- **Chennai building types** ([docs/CHENNAI_BUILDINGS.md](docs/CHENNAI_BUILDINGS.md)): every one of the 50,337 buildings is classified (shop row, showroom, flats on stilt parking, house, old tiled house, hamlet dwelling, tenement, school, hospital, bank, temple, church, mosque) from road class, bazaar street names, zone, footprint, real height and OSM places. Street fronts are built bay by bay: a shop per bay with Tamil-first boards, balconies with washing, staircase jaali, showroom name boards, rooftop hoardings, Mangalore-tile roofs. Still one mesh and one material per chunk, with fewer triangles than before.
- **Chennai streets** ([docs/CHENNAI_STREETS.md](docs/CHENNAI_STREETS.md)): sun-bleached asphalt with repair patches and trench scars, chipped road paint, interlocking-paver footpaths, shops paved to the road, cement forecourts, 182 km of street-side compound walls with 12,592 gates (painted in their building's colour, kaavi stripes round temples), textured open ground. Street ambience: crows by day, birds at dawn, insects at night, temple and church bells near temples and churches, street dogs, a cycle bell.
- **Chennai vehicles and street life** ([docs/CHENNAI_STREET_LIFE.md](docs/CHENNAI_STREET_LIFE.md)): parked and moving step-through mopeds, 100 cc commuter bikes, classic cruisers and roadster bicycles beside the scooters; small hatchbacks, tall-boys, micro vans and water-can mini trucks among the cars, all repainted per vehicle in Chennai street colours at the same draw budget. Kolams outside house gates, street dogs napping by the kerb stalls, festival flags on the wires near temples and churches, crows, pigeons and kites over the roofs. Moving traffic has real collision physics (a hit scooter topples and slides, a car is shoved and spun); roads are clean, dusty or potholed by stretch; every open shop and stall has a shopkeeper and customers; women draw kolams at their doorsteps at dawn; when it rains people run for the shop fronts or open umbrellas. One city wind (land breeze, afternoon sea breeze, monsoon gusts) sways every tree; fewer, shallower potholes jolt the auto without shaking the screen; rain splashes and rings on the road, tyres throw spray; shoppers carry yellow manja pai and carry bags; people stop to chat in pairs; traffic steers into lane changes ([docs/CHENNAI_WIND_RAIN.md](docs/CHENNAI_WIND_RAIN.md)).
- EB poles with sagging wires and **TNEB double-pole transformer structures** (245 city-wide: the owner's transformer tank on a steel platform ~3.2 m up, AB switch, DO fuses, lightning arresters, jumpers, LT box, danger board, anti-climb collars, earth pipes), 33k street and park trees from the owner's models (neem, two Ashoka variants, pungai, coconut palms by the beach) plus 10 CC BY trees (six broadleaf trees from "Realistic Trees Collection", a fruiting mango, three slim trees split from the "Tree Animate" kit) that take over about half the broadleaf trees block by block, with no extra trees; full model up close, impostor cards far away, at most 7 draw calls in all, Greater Chennai Corporation street-name boards with real OSM names (Tamil + English), name boards on real named buildings.
- Landmarks: procedural Marina lighthouse and gopuram, TWAD water towers, canal-side settlements, NAMMA GAS stations; traffic police at big junctions.
- Roadside shops on real kerbs across the map: 50 tea stalls, 48 fruit push-carts and 18 biryani stalls, four hand-painted liveries each with clean Tamil signboards (`docs/STREET_SHOPS_AND_TRANSFORMERS.md`).
- Temple tanks and lakes use faceted low-poly water with solid concrete edge barriers; auto stands have parked autos, cars and two-wheelers.
- Day/night on the shift clock (noon glare → golden Marina evening → night) and the Northeast Monsoon (rain, windscreen drops + working wiper, wet roads, 5 real flood-prone spots).
- Chennai sky: humid milky haze on the horizon, drifting fair-weather cumulus with sunlit tops, peach clouds at golden hour, stars at night; rain closes it into a grey monsoon overcast. Soft (filtered) shadow edges on Medium/High graphics, plus 2x MSAA on High.
- Colour variety without extra models or draw calls: two-wheelers in Chennai street colours, NPC autos in yellow, electric blue/teal (about 30 %) and women-driven pink; pedestrians' sarees, shirts and churidars in many colours; people standing and sitting at bus stops.
- Real MTC bus stops (191 on the map, from Chennai One via Reclaim Chennai): GCC-style shelters with the stop name and its real routes; MTC buses pull in and dwell. Buses wear the real Chennai liveries (ordinary sky blue, pink free bus, cyan/purple electric, red electric AC, deluxe AC blue, Premium gold, yellow-red small bus) plus yellow college buses at rush hours, with real route boards (see `docs/BUSES.md`).
- Mixed traffic (scooters with riders, cars, share autos, TNSTC/SETC buses, lorries, service vehicles) whose density follows the TomTom 2025 Chennai hourly profile; 14 animated pedestrians that walk the kerbs and jump out of the way.

**Savari (the money loop)**
- Riders wave you down at 3 auto stands and on kerbs; 5 archetypes (IT commuter, T. Nagar silk shopper, Marina tourist, monsoon rider, college student).
- Bargain card: rider offers, hidden top price, clues and counters, against the Chennai meter (₹50 for 1.8 km + ₹25/km), your star rating, greed streak and demand.
- Sat-nav ribbon in your lane with flowing chevrons, turn-by-turn banner with real street names, heading-up mini-map, full-screen OSM map (pan, pinch, POIs).
- Mini-map service pins identify LPG bunks, EV kiosks and garages; fuel stations show parked vehicles and pump islands.
- Tea-cup comfort meter, Gap-la Gethu near-miss bonus, ride timer, fare breakdown with tips, Respect XP and rolling star rating.

**Career and progression**
- Wallet, LPG (₹62/L at 4 bunks) or EV charge (₹12/kWh at 3 kiosks), condition and repair, ₹150 tow when you run dry.
- Garage service points at Mylapore, Marina and T. Nagar (physical workshop GLB currently at Mylapore): repair, engine/suspension/tyre upgrades, horns, paints (Alangaram), 3 autos (Singara Classic, Madras King Deluxe ₹1,000, Namma Green EV ₹3,000).
- Shift clock 6 AM → 10 PM in 18 real minutes, end-of-day summary, 3 shift goals per day.
- Driver Level 1–20 with stand titles (Puthu Driver → Madras Legend), ₹50 × level bonuses, cosmetic unlocks.
- Rewards engine: idempotent ledger, daily caps, 7-day login calendar, 38 achievements in 7 categories (Play Games ids ready), rewarded 2× fare / half tank / free tow.
- **First-ride tutorial** with Murugan Anna of the Mylapore stand: kick-start → pull out → stop line → indicate → honk → pick up → haggle → GPS → drop off (+₹100) → free roam. Skip, replay and resume per step. "Coach mode" UI: a compact strip in the top HUD row (short task, progress dots, SKIP), a speech bubble over the left kerb that folds away after 6 s, and a ring + bouncing arrow + TAP/HOLD chip on the control. No screen dimming; taught from 7:00 AM daylight.

**Shell**
- Live splash → main menu (Continue, auto picker, driver profile, Daily bonus, Achievements, Settings with New career, Credits) → threaded loading screen with tips.
- Settings: controls (steer buttons / handlebar drag / tilt), graphics Low/Medium/High (auto-picked from RAM), English / தமிழ், volumes, brake-to-reverse, replay tutorial.
- Encrypted, device-bound save with checksum; autosave after rides, purchases, every 60 s and on app pause. Android back button pauses/resumes.
- Ad policy service with a mock on-screen placeholder: no ads in the first minutes, never while driving or during the tutorial, capped and spaced interstitials, opt-in rewarded ads.

### Controls
| Action | Touch | Keyboard (editor testing) |
|---|---|---|
| Accelerate / Brake | right pedals | W/↑ · S/↓ |
| Gear D ↔ R (stop first) | D/R button | R |
| Indicators left / right | arrow buttons at the top | Q · E |
| Steer | steer buttons bottom-left (or handlebar drag / tilt in Settings) | A/← · D/→ |
| Handbrake | P lever | Space |
| Horn ("Pom-Pom") | horn button | H |
| Kick-start (shown only when the engine is off or flooded) | KICK | K |
| Camera (Chase → Cockpit → Top-down) | camera button | C |
| Wiper (shown in rain) | WIPER | V |
| Full map | tap the mini-map | M |

With **Brake to reverse** on (default), holding BRAKE at a stop engages R; then BRAKE drives backwards and ACCEL stops you and returns to D.

---

## 🏗️ Architecture

Every system is a node in one game scene that talks to the others **only through the `SignalBus` autoload** (no cross-scene `get_node` paths). `GameState` is the single source of truth for the profile and the save. Touch, keyboard and tests all press the same InputMap actions, so the headless test bots drive the real game.

```mermaid
flowchart TB
  SHELL["Shell scenes<br/>splash.tscn → main_menu.tscn → LoadingScreen"]

  subgraph Game["main_chennai.tscn — the game (every node talks only to SignalBus)"]
    direction LR
    subgraph Vehicle["Player auto"]
      direction TB
      ARC["AutoRickshawController<br/>3-ray delta-trike"]
      VX["CameraRig · VehicleAudio<br/>CollisionFX · ComfortAssist"]
    end
    subgraph World["World"]
      direction TB
      WCS["WorldChunkStreamer<br/>250 m chunks, worker threads"]
      RG["RoadGraph<br/>lanes · A* GPS"]
      WX["Atmosphere · MonsoonFX · AmbienceAudio<br/>Pedestrians · TrafficPolice · ServicePoints<br/>StreetSigns · BuildingBoards"]
    end
    subgraph Traffic["Traffic"]
      direction TB
      CTM["ChennaiTrafficManager<br/>18-vehicle pool"]
      TX["TrafficVehicleAI · TrafficDensity"]
    end
    subgraph Savari["Savari + tutorial"]
      direction TB
      SM["SavariManager<br/>hail → haggle → ride → pay"]
      SX["FareCalculator · GpsRoute · RouteLine<br/>TutorialDirector"]
    end
    subgraph UI["UI (UIKit theme)"]
      direction TB
      HUD["TouchHUD<br/>presses InputMap actions"]
      UX["PassengerHUD · MiniMap · NavBanner<br/>FullMap · GarageUI · TutorialOverlay"]
    end
  end

  subgraph Autoloads["Autoloads (always loaded)"]
    direction LR
    SB(("SignalBus<br/>typed event bus"))
    GS["GameState<br/>wallet · loadout · fuel · condition · shift clock<br/>settings · encrypted save · DriverProgress · RewardsEngine"]
    AD["AdMonetizationManager<br/>policy → AdProvider (Mock today)"]
  end

  subgraph Data["res://data"]
    direction LR
    TRES[".tres: 3 autos · 5 riders<br/>tutorial script · ad config"]
    WORLD["data/world/*.json (generated)<br/>chunks · road graph · signs · names · props"]
  end

  SHELL --> Game
  Game <== "signals" ==> SB
  SB <--> GS
  SB <--> AD
  Data --> Game
```

**Scene flow:** `splash.tscn` (engine boot splash, then a live progress bar) → `main_menu.tscn` → `LoadingScreen` (threaded load, survives the scene change) → `main_chennai.tscn`. `main_phase1_greybox.tscn` is the physics test strip (speed breaker at 180 m, flood puddle at 320 m).

**Key rules** (full list in [`AGENTS.md`](AGENTS.md)): communicate through `SignalBus`; type everything; tunables live in `.tres`; never fake 4-wheel physics; never `instantiate()`/`queue_free()` while driving (traffic, riders and people are pooled); ≤ 150 draw calls (one mesh per chunk for roads, one for buildings + dressing); `data/world` is generated, never hand-edited.

### Build pipelines

```mermaid
flowchart LR
  subgraph Map["Map (GitHub Actions or local Python)"]
    OSM["OpenStreetMap<br/>Overpass API"] -->|"fetch_osm.py<br/>OSM Import"| RAW["data/osm/*.gz"]
    RAW -->|"osm2streets (Rust)<br/>run_osm2streets.py<br/>OSM Streets"| LANES["data/osm/streets/*.geojson.gz"]
    RAW & LANES -->|"build_world.py<br/>streets.py · earcut"| WD["data/world/<br/>chunks · road_graph · manifest"]
    WD -->|"build_street_dressing.py<br/>place_city_props.py<br/>build_street_signs.py<br/>build_signal_posts.py · build_barricades.py<br/>build_beach_carts.py · build_beach_fence.py<br/>add_lodges_eateries.py<br/>build_medians.py · build_road_works.py<br/>build_roundabouts.py<br/>fetch_pois.py → build_building_names.py"| WD2["dress/ · city_props · street_signs<br/>building_names"]
  end
  subgraph Art["Assets"]
    DL["Downloads, recordings,<br/>Stitch art"] --> INC["assets_src/incoming/<br/>(not exported)"]
    INC -->|"tools/assets/process_*.py<br/>tools/art/import_game_art.py"| ASSETS["assets/<br/>OGG · GLB · PNG · TTF"]
    CC0["CC0 sites"] -->|"Fetch Assets · Fetch FX"| ASSETS
    GEN["tools/art/make_*.py"] --> ASSETS
  end
  subgraph CI["Android Build (every push / PR)"]
    T["import → boot →<br/>11 test suites"] --> P["perf probe<br/>≤ 150 draws"] --> E["export APK + AAB<br/>(signed with secrets)"]
  end
  WD2 --> CI
  ASSETS --> CI
```

---

## 🧱 Tech stack

| Layer | Choice |
|---|---|
| Engine / physics | Godot 4.5.1 + Jolt; custom 3-point raycast delta-trike (based on `DAShoe1/Godot-Easy-Vehicle-Physics`) |
| Roads & lanes | [`a-b-street/osm2streets`](https://github.com/a-b-street/osm2streets) (Apache-2.0), built in CI; lane counts and widths drive the AI traffic |
| Map pipeline | OpenStreetMap (Overpass) → osm2streets + `tools/osm/build_world.py` → pre-triangulated JSON chunks (250 m, 3×3 streaming), 1 : 1 scale |
| UI | Code-built screens on one cached `UIKit` theme ("Namma Auto Arcade" design from Google Stitch), painted atlases |
| Ads | `AdMonetizationManager` policy + `AdProvider` interface; `MockAdProvider` today, `AdMobProvider` bridge for Poing Studios `godot-admob` ready to switch on |
| IAP (planned) | Google Play Billing (`godot-google-play-billing`), UPI via Play checkout |
| Save / social | Encrypted local save; Play Games Services v2 (achievement ids reserved) later |
| Assets | CC0 / CC BY / Pixabay only: Kenney, Quaternius, Sketchfab CC BY authors, Freesound, BigSoundBank, Pixabay, Google Fonts — see [`assets/README.md`](assets/README.md) |
| Agent tooling | `satelliteoflove/godot-mcp`, `Coding-Solo/godot-mcp` (optional live playtests) |

---

## 📂 Repository layout

```text
.
├── AGENTS.md                 # Agent constitution: rules, lessons, verification loop — read before every task
├── project.godot             # Config, InputMap, autoloads, Jolt (20 km world boundary), 60 Hz physics
├── export_presets.cfg        # Android: APK + Gradle App Bundle (arm64 + armv7); data/world/* in include_filter
├── .github/workflows/        # android-build (tests → perf → APK/AAB), osm-import, osm-streets, osm-pois,
│                             #   fetch-assets, fetch-fx
├── autoloads/                # SignalBus, GameState, AdMonetizationManager
├── data/
│   ├── vehicles/             # VehicleStats.gd + 3 autos (.tres)
│   ├── passengers/           # PassengerArchetype.gd + 5 riders (.tres)
│   ├── tutorial/             # TutorialStep/TutorialScript + first_ride.tres
│   ├── monetization/         # AdConfig.gd + ad_config.tres (every ad-frequency number)
│   ├── osm/                  # raw Overpass extract + osm2streets output (input only, not exported)
│   └── world/                # GENERATED map: manifest, road_graph, areas, chunks/, dress/, signs, names, props
├── scenes/                   # splash, main_menu, main_chennai (game), main_phase1_greybox, vehicles/, traffic/, ui/
├── scripts/
│   ├── vehicle/              # AutoRickshawController, CameraRig, VehicleAudio, CollisionFX, ComfortAssist,
│   │                         #   AutoRickshawModel, WheelModel, MeshKit
│   ├── world/                # WorldChunkStreamer, RoadGraph, Atmosphere, MonsoonFX, WaterlogZone, ServicePoints,
│   │                         #   AmbienceAudio, PedestrianManager, PersonMesh, WaveModifier, TrafficPolice,
│   │                         #   StreetSigns, BuildingBoards, LandmarkKit, ViewCheck, GreyboxDressing
│   ├── traffic/              # ChennaiTrafficManager, TrafficVehicleAI, TrafficDensity, TrafficModelFit
│   ├── passengers/           # SavariManager, FareCalculator, GpsRoute, RouteLine
│   ├── progression/          # DriverProgress (levels, shift goals), RewardsEngine (ledger, daily, achievements)
│   ├── tutorial/             # TutorialDirector
│   ├── monetization/         # AdProvider, MockAdProvider, AdMobProvider
│   └── ui/                   # UIKit, MainMenu, SplashScreen, LoadingScreen, ChennaiBackdrop, TouchHUD,
│                             #   PassengerHUD, MiniMap, FullMap, NavBanner, GarageUI, TutorialOverlay, UISfx, DebugOverlay
├── shaders/                  # building_facade (atlas + night glow), rain_overlay (rain, drops, wiper)
├── translations/ui.csv       # English / Tamil UI strings (tr keys)
├── assets/                   # ALL game art and sound — catalog + how to add/replace: assets/README.md
├── assets_src/incoming/      # raw downloads waiting to be processed (not exported, mostly git-ignored)
├── tools/
│   ├── osm/                  # map pipeline (fetch, osm2streets, build_world, dressing, signs, names, heights, preview)
│   ├── assets/               # audio/model/people/city processors, CC0 fetchers (Python + gltf-transform)
│   └── art/                  # facade atlas, UI icons, Stitch art importer, station branding
├── tests/                    # run_phase1…11_tests, run_perf_probe, probes and screenshot helpers (shot_*.tscn)
└── docs/                     # ASSETS.md (download list), MISSIONS_PLAN.md, PLAYTEST_OCT26.md, images/
```

---

## 🎨 Assets

All shipped art and sound is in [`assets/`](assets/), one folder per kind. The full catalog (every file, what uses it, source, licence, and the tool that rebuilds it) and the **step-by-step guide to add or improve an asset** are in **[`assets/README.md`](assets/README.md)**. Where to download more: [`docs/ASSETS.md`](docs/ASSETS.md).

| Folder | What | Main sources | Licences |
|---|---|---|---|
| `assets/audio/` (1.9 MB) | Engine (LPG, diesel), kick-start, horns, indicator, crashes, city/sea/market/rain ambience, UI sounds | kalhan (Freesound), Pixabay, BigSoundBank, Kenney | CC BY 4.0, Pixabay, CC0 |
| `assets/models/vehicles/` | Player auto (stock yellow) | rSquare (Sketchfab) | CC BY 4.0 |
| `assets/models/traffic/` | Scooter, cars and Mahindra Boleros in Chennai paints, Bolero police jeep, share auto, TNSTC/SETC buses, lorry, cows, 6 service vehicles | Shiveloper, Waseem Kadri, rSquare, Nobel Tech, Oren garage, Quaternius, Fadly.W, Comrade1280 | CC BY 4.0, CC0 |
| `assets/models/people/` | 9 walking Chennai characters (veshti, sarees, churidar, pavadai…), 2 police | Sketchfab CC BY authors | CC BY 4.0 |
| `assets/models/city/` | Mylapore garage workshop, water tower, canal settlement, gas station | Sketchfab CC BY authors | CC BY 4.0 |
| `assets/models/city/trees/` | Neem, coconut palm, Ashoka (2 variants), pungai + far impostor atlas | owner-generated (Tripo), baked by `tools/assets/bake_trees.py` from `assets_src/models/trees/` | ours |
| `assets/models/city/trees/jj_*`, `mango`, `poplar_*` | 6 collection trees, mango, 3 slim trees (+ impostor rows 5–14) | Jungle Jim, stealth86, RandyGF (Sketchfab), baked by `tools/assets/bake_cc_trees.py` | CC BY 4.0 |
| `assets/models/city/shops/`, `eb_transformer.glb` | Tea stalls, fruit carts, biryani stalls (4 liveries each), TNEB transformer tank | owner-generated (Tripo) + owner's biryani stall, baked by `tools/assets/bake_street_shops.py` | ours |
| `assets/fx/` | Sparks, smoke, dust, puffs | Kenney particle packs | CC0 |
| `assets/textures/` | Chennai facade atlas + night glow | generated (`tools/art`) | ours |
| `assets/ui/`, `assets/icon/` | Controls, HUD dials, rewards, portraits, logo, loading art, app icon, splash | Google Stitch art for this project | ours |
| `assets/fonts/` | Bricolage Grotesque, Rubik, Noto Sans Tamil, Baloo Thambi 2 | Google Fonts | SIL OFL 1.1 |

Also procedural (no files): the legacy alternate auto body (not suitable as a paint replacement), roads and buildings from OSM, lighthouse and gopuram, scooter riders, menu skyline, rain shader, synth fallback sounds.

---

## 🚀 Getting started

```bash
git clone https://github.com/DavidRajPaul/Auto-Simulator-Game-GoDot.git
cd Auto-Simulator-Game-GoDot

godot --headless --path . --import                                            # import assets
godot --headless --path . --fixed-fps 60 res://tests/run_phase1_tests.tscn    # one suite (exit 0 = pass)
xvfb-run -a godot --path . --rendering-method gl_compatibility --fixed-fps 60 res://tests/run_perf_probe.tscn
```

Open the folder in **Godot 4.5.1** and press Play (keyboard controls above). The game starts on the splash, then the menu.

**See the city in the editor:** the city is built while the game runs, so the editor's 3D view starts empty. Use the **Chennai map** menu in the 3D toolbar (editor-only plugin, never shipped) to draw it, and put your own buildings in `scenes/world/hand_placed_buildings.tscn`; the game streams them in with collision. Steps: [`docs/EDITOR_MAP.md`](docs/EDITOR_MAP.md).

### Test suites

Suite numbers follow the order they were written, not the roadmap phases.

| Suite | Covers | Checks |
|---|---|---|
| `run_phase1_tests` | Vehicle physics, traffic pool, horn, HUD, flood + kick-start | 50 |
| `run_phase2_tests` | World data, chunk streaming, traffic on real roads | 32 |
| `run_phase3_tests` | Fares, haggling odds, GPS routing, full rides | 45 |
| `run_phase4_tests` | Garage economy, fuel, condition, save/load, shift, settings, "2nd auto in ~30 min" | 51 |
| `run_phase5_tests` | 1 : 1 world, comfort pack, day/night, monsoon, menu, back button | 34 |
| `run_phase6_tests` | Gears, indicators, give-way, driver levels, goals, facades, sounds | 66 |
| `run_buildings_tests` | Chennai building types: classified data, facade atlas, styles, typed geometry, vertex budget | 36 |
| `run_streets_tests` | Street shader and ground texture, paved plots, compound walls and gates, ambience layers and one-shots, thunderstorms, roundabout islands (solid kerb, walk mask, drawn) | 81 |
| `run_street_life_tests` | Chennai vehicles (size, one draw call, paint), parking mix per chunk, traffic variants, kolams / dogs / festival flags, bird flock, road condition, knocked traffic physics, fallen bodies, shop people, kolam drawing, rain shelter and umbrellas, wind, potholes, rain splashes, shopping bags, steering lane changes, shop people fleeing a fire, chatting pairs | 75 |
| `run_phase7_tests` | UI kit and screens: home, haggle, ride complete, level-up, menus hide HUD | 22 |
| `run_phase8_tests` | Play-test pass: camera, shadows, splash, riders, bargaining, time-of-day traffic, rewards, ads | 55 |
| `run_phase9_tests` | Chennai people, building detail, street dressing, transformers, street shops, buses, lorry, landmarks | 98 |
| `run_phase10_tests` | Play-test round 2: street boards on the footpath, GCC look, tree mix, impact FX, icons | 28 |
| `run_phase11_tests` | First-ride tutorial: bot plays all 10 steps, skip, replay, resume, scripted world, coach-mode overlay never covers the road | 54 |
| `run_hand_placed_tests` | Hand-placed buildings layer (rules, draw budget, chunk streaming, collision, walk mask) and the editor map preview (built by the game's chunk code, nothing saved) | 40 |
| `run_perf_probe` | Draw calls and traffic pool while driving the city and the greybox (needs a display) | 98 / 150 max (Oct 27) |

## 📦 Android builds (GitHub Actions)

Every push and PR to `main` runs **[Android Build](.github/workflows/android-build.yml)**:

1. **Tests + perf budget:** import, boot the main scene, run all 11 suites, then drive the city and the greybox under a virtual display and fail above 150 draw calls. Results go in the run summary.
2. **Export:** Godot 4.5.1 + export templates (cached) + JDK 17 → `NammaAuto-debug.apk` (arm64-v8a + armeabi-v7a) and a Gradle-built `NammaAuto-debug.aab`. The CI checks the APK contains the map data and reports the size against the 85 MB budget. Version code = run number.
3. **Download:** Actions → latest run → *Artifacts* → `NammaAuto-android-<run>`; `adb install -r NammaAuto-debug.apk`.
4. **Release builds:** with repo secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASSWORD`, CI also signs `NammaAuto-release.apk` / `.aab` (the one for Play).
5. **Tags:** pushing `v*` attaches the APK and AAB to a GitHub Release.

Other workflows (manual): **OSM Import** (re-fetch OSM, rebuild `data/world`), **OSM Streets** (build osm2streets, new lane geometry), **OSM Named Places** (building names), **Fetch Assets** (CC0 sounds), **Fetch FX Textures** (Kenney particles).

---

## 🚦 Historical implementation ledger — 29 October 2026 (superseded by launch command centre)

**Historical snapshot only — see the launch command centre above for current priorities.** **Legend:** [x] merged into `main` / implemented in code; [ ] still requires work or acceptance. A checked box **does not** mean a successful manual Android playtest. **All PRs #13–#30 are merged** as of this audit; the latest merged-`main` Android workflow was still running when this README was updated. [Android CI](https://github.com/DavidRajPaul/Auto-Simulator-Game-GoDot/actions/workflows/android-build.yml).

### Implemented in the repository

- [x] Core three-wheel physics, driving controls, camera, HUD, collisions, reverse, indicators, horn, vehicle audio, garage, LPG/EV, save/load.
- [x] Real-size OSM roads, lane geometry, chunk streaming, buildings, facade details, pedestrians, city traffic, Chennai landmarks and auto stands.
- [x] Savari passenger loop, fares and haggling, GPS, navigation, driver progression, rewards and first-ride tutorial.
- [x] Procedural clouds (PR #17), organic Chennai trees and palms (PRs #18, #23), monsoon puddles, drag, flood stalls, overlapping flood depth and rescue (PRs #19–#22), three-wheel splash FX (PR #24).
- [x] Lead-vehicle speed-aware following and braking (PR #25), intersection yielding (PR #26), flood-aware NPC slowdown (PR #27).
- [x] Denser frontage and second-row infill plus separate vertex-coloured roadside-tree rendering (PR #28). **Generated data and CI passed on the PR; visual realism on Android remains unaccepted.**
- [x] Marina animated ocean surface and return-to-land guard (PR #29). **Shoreline-breaking waves and natural physical water interaction are not implemented.**
- [x] GCC street-sign glyph fitting, post/plate collision, first-hit bending, second-hit fall and 35-second reappearance (PR #30). **Animation, text containment and collision still require Android verification.**
- [x] CI test suites and Android APK/AAB pipeline, including PR-specific successful checks for #28–#30.

### Required acceptance / bug-fix backlog — prioritize before new missions

- [ ] **P0** Download a fresh APK from the **merged `main` SHA**, run the [full manual regression checklist](docs/MANUAL_ANDROID_REGRESSION.md) and record build SHA, device and video evidence. PR-specific green checks do not replace a merged-main device test.
- [ ] **P0** Verify denser Chennai streets from the auto camera in Mylapore, T. Nagar, Anna Salai and Triplicane; fix remaining empty lots, road/building overlaps and unnatural repeating facades.
- [ ] **P0** Verify roadside trees actually render in the APK. *Nov 2:* the procedural foliage is gone — the owner's neem, coconut palm, two Ashoka and pungai models now fill the kerbs and parks (33k trees, ~3× before) with near models + far impostor cards (`StreetTrees`, `tools/assets/bake_trees.py`). Still open: device FPS on the Mylapore route, impostor/near colour match in sun, dusk and rain, and rain-tree / copper-pod models if wanted.
- [ ] **P0** Verify Marina animated water, beach access and ocean safety from multiple directions; eliminate unintended teleporting, shoreline gaps and ability to drive over sea. Improve coastal breaking-wave/foam visuals.
- [ ] **P0** Verify GCC sign text stays within blue plates in English and Tamil, collision blocks the auto, first impact bends, second impact breaks/falls, and repair restores the correct sign. Fix any jitter or invisible collision.
- [ ] **P0** Verify NPC following, junction yielding and flood speed behavior under dense traffic; fix deadlocks, overlapping vehicles and collisions with the player.
- [ ] **P0** Verify flood stalls, wheel splashes, kick-start restrictions, towing, fuel, saves, tutorial and passenger payout on Android.
- [ ] **P0** Profile 20–30 min on 3–4 GB Android phones (traffic + monsoon + dense city); achieve target FPS without severe thermal throttling, excessive draw calls or memory crashes.
- [ ] **P1** Create recognizable, optimized models of Chennai Central, Ripon Building, LIC Building, Valluvar Kottam, Kapaleeshwarar Temple, Marina Lighthouse and Napier Bridge, using licensed references and real scale. Some landmarks are already represented procedurally or as imported models; **visual authenticity is not accepted yet**.
- [ ] **P1** Complete visible auto damage and repair visuals (Phase 6), mission engine (Phase 7), eight story missions (Phase 8), localized content and voice polish (Phase 9).
- [ ] **P0 launch** Replace mock ads with production SDK/consent or deliberately remove ads; implement and test Play Billing if paid products ship. Configure Play Games/cloud save only if retained in launch scope.
- [ ] **P0 launch** Finalize keystore, Play App Signing, current target API and AAB, privacy policy, Data Safety, content rating, attribution/licence audit, store listing, screenshots and trailer.
- [ ] **P0 launch** Complete Play internal/closed testing and meet **the actual Play Console requirements for this account** (do not assume the 12-testers/14-days rule applies to every account).
- [ ] **P0 launch** Triage crashes/ANRs, conduct final regression and staged production rollout. No launch date is committed.

### Free AI 3D asset generation — shortlist (not yet imported)

| Tool | Free access / important limits | Best use |
|---|---|---|
| [Tripo Studio](https://www.tripo3d.ai/) | Free 200 credits/month; free 3D export limited to H2.5; free output requires attribution and platform retains IP under current plan terms. [Official pricing](https://www.tripo3d.ai/product-doc/getting-started/pricing-credits) | Browser-based image-to-3D tree/landmark trials |
| [Meshy](https://www.meshy.ai/) | Free 100 credits/month, **10 monthly downloads of untextured Meshy 6 Lite only**; newer/textured model exports are paid. Free output CC BY 4.0 with attribution. [Official limits](https://help.meshy.ai/en/articles/10421033-why-can-t-i-download-my-model) | Fast browser previews and geometry prototypes |
| [AssetFurnace](https://github.com/Bingeljell/image-to-3dlab) | Free self-hosted/open-source UI, **requires a capable local GPU/Mac**, and model weights have their own licences. | Zero-credit repeatable image-to-GLB pipeline when hardware is available |

**Recommended workflow:** take a properly licensed, isolated reference photo or original concept image → image-to-3D → Blender decimation/manual cleanup → low-poly GLB → Godot import → LOD, collision and batching → Android FPS test. Do **not** commit AI output before verifying licence, likeness, scale, texture resolution and triangle count. For trees, start with coconut palms, rain trees and neem; for iconic buildings, start with Ripon Building and Chennai Central, then the temple and lighthouse. AI models are **not automatically game-ready**.

# 🗺️ Roadmap

Legend: ✅ done · 🟡 partly done · ⬜ not started · **(you)** needs the owner or a real phone. **Android only.**

| Part | Phase | Status |
|---|---|---|
| A · MVP | 1 Core physics · 2 Chennai world · 3 Savari loop · 4 Economy & garage · 5 Polish → MVP | [x] code; [ ] Android device acceptance |
| A+ · Post-MVP | Controls & levels · UI art · city & people · rewards & ad placeholders · first-ride tutorial | [x] code; [ ] visual QA |
| B · Story content | **6 Visible damage** · 7 Mission engine · 8 Eight Chennai missions · 9 Content polish & voice | [ ] pending |
| C · Launch | 10 Monetization & platform · 11 Compliance & store · 12 Closed testing · 13 Soft launch · 14 LiveOps | [x] ad policy/mock; [ ] production integrations and release |

The detailed plan for Part B (with build tasks, tests and risks) is in **[docs/MISSIONS_PLAN.md](docs/MISSIONS_PLAN.md)**.

## Part A — MVP ✅ code complete

### Phase 1 · Core greybox & 3-wheel physics ✅ code · device gate **(you)**
- `AGENTS.md`, `project.godot` (InputMap, autoloads, Jolt, 60 Hz, strict typing), `SignalBus`, `GameState`.
- `AutoRickshawController`: 3-ray suspension, anti-roll, two-wheel Gethu, water stall + kick-start, passenger mass/CoM, fuel burn, odometer; feel-tuned (0–35 km/h 2.8 s, 58 km/h top, 2.1 m U-turn radius).
- `CameraRig` (chase / cockpit / top-down), `ChennaiTrafficManager` + `TrafficVehicleAI` (18-vehicle pool, sub-lanes, gap seeking, horn tiers), `TouchHUD`, `DebugOverlay`, greybox test strip.
- CI: tests → perf probe → APK.
- **Exit gate:** throttle 4 s → ≥ 35 km/h; full steer at 30 km/h keeps roll < 22°; horn shifts AI within 18 m ✅ (tests); steady 60 FPS on the budget phone ⬜ **(you)**.

### Phase 2 · Chennai world ✅ code · device gate **(you)**

![Chennai map built from OpenStreetMap](docs/images/chennai_map_preview.png)

- OSM pipeline (`tools/osm`, OSM Import workflow) → `data/world/`; `WorldChunkStreamer` (250 m chunks on worker threads, ~2 draw calls per chunk); `RoadGraph` (left-hand sub-lanes, junction turns, strongly connected for GPS).
- Sea, beach, temple tank, Buckingham Canal / Adyar, parks; landmarks at real positions; 3 auto stands (Mylapore Tank, Marina Lighthouse, Panagal Park).
- Stray cattle (built, switched off after play-test feedback: `stray_cattle_enabled = false`).
- Superseded in Phase 5: the map went from 1 : 2.5 to **real size** with osm2streets lanes and real footprints.
- Open: jaywalkers in market zones ⬜; Gemini Flyover / Napier Bridge as real elevated ramps ⬜; drive all zones at 60 FPS, RAM < 400 MB on device ⬜ **(you)**.

### Phase 3 · Savari & "Meter vs. Bargain" ✅ code

| Haggle card | Ride with GPS |
|---|---|
| ![Haggle card](docs/images/ingame_haggle_card.png) | ![Ride with GPS route](docs/images/ingame_ride_gps.png) |

- 5 archetypes as `.tres` with Tanglish lines; hails at stands and kerbs weighted by zone; 5-second haggle card; `FareCalculator` (Chennai meter, odds, rain and Alangaram modifiers, tips, stars).
- GPS (A* on the road graph, one-ways, auto re-route), mini-map, tea-cup comfort, Gap-la Gethu near misses, ride timer, fare breakdown, Respect XP, star rating, wallet, meter flag.
- **Exit gate:** 30-minute session of continuous rides with no crash ⬜ **(you)**; fare maths covered by tests ✅.

### Phase 4 · Economy, garage & vehicles ✅ code

| Singara Classic | Madras King Deluxe (Black-Gold) | Namma Green EV |
|---|---|---|
| ![Singara Classic](docs/images/auto_model_front.png) | ![King Deluxe](docs/images/auto_king_deluxe_blackgold.png) | ![Green EV](docs/images/auto_namma_green_ev.png) |

| Garage | Settings in Tamil |
|---|---|
| ![Garage](docs/images/ingame_garage.png) | ![Tamil settings](docs/images/ingame_settings_tamil.png) |

- Procedural Bajaj RE body (repaints in the garage), 3 autos, garage (repair, upgrades × 3 levels, horns, paint, buy/switch), LPG bunks / EV kiosks / tow, condition, shift clock + summary, encrypted save, settings incl. tilt and Tamil.
- **Economy note:** the GDD prices the King Deluxe at ₹15,000 but also wants it in ~30 minutes; on the real map rides earn ~₹50–110, so it costs ₹1,000 (EV ₹3,000). The test simulates ~8 rides to afford it.
- **Exit gate:** unlock the 2nd auto in ~30 min ✅ (simulated); save survives app kill ✅ (autosave on pause) — confirm on device **(you)**; tilt axis on a real phone ⬜ **(you)**.

### Phase 5 · Polish → MVP ✅ code · device gate **(you)**

| Mylapore at 1 : 1 (osm2streets lanes, real footprints) | Facades and controls |
|---|---|
| ![Mylapore osm2streets](docs/images/chennai_map_osm2streets_mylapore.png) | ![Facades and controls](docs/images/ingame_facades_controls.png) |

- Real-size map (7.0 × 5.9 km) from osm2streets (13k lanes, 5.5k junctions); denser generated infill added in PR #28; one wall collider per chunk; Jolt world boundary raised to 20 km.
- Comfort pack, day/night, Northeast Monsoon with flood spots, kick-start rhythm, main menu, Android back button, AAB in CI.
- **MVP exit gate:** feature-complete loop ✅; `.aab` < 85 MB (CI reports it); 60 FPS for 20 minutes without dropping below 45 FPS ⬜ **(you)**; zero known crashers.

## Part A+ — Post-MVP updates ✅

| Update | What landed | Suite |
|---|---|---|
| Controls & progression | Reverse gear, indicators with give-way, brake/reverse lamps, facade atlas building skins, Driver Level 1–20 + 3 shift goals, UI/ambience audio | 6 |
| Game UI (Stitch art) | `UIKit` theme, painted controls/HUD/rewards atlases, home, haggle, ride-complete and level-up screens, menus hide the HUD | 7 |
| Play-test pass (26 Oct) | Smooth camera, stepped sun shadows, live splash, scooter riders, people at pickups, stricter bargaining, TomTom traffic, sat-nav ribbon + turn banner, full map, street boards, collision overhaul, `RewardsEngine`, ad policy + mock ads, CPU hot-path fixes — details in [docs/PLAYTEST_OCT26.md](docs/PLAYTEST_OCT26.md) | 8 |
| Chennai city & people | 9 walking characters, building detail layer, EB poles/wires/trees, TNSTC/SETC buses, lorry, Chennai Central, water towers, real audio (kalhan engine, horns, diesel, city ambience) | 9 |
| Play-test round 2 | Street boards on the footpath (GCC blue plates), tree mix, textured impact FX, traffic police, service vehicles, building name boards, no pop-in of traffic/people | 10 |
| First-ride tutorial | Murugan Anna's 10-step guided ride, coach-mode overlay (no dimming), scripted world (no ads, no fuel burn, thin traffic, crash floor), skip/replay/resume, analytics hook | 11 |

**Levels:** there are no "level 1, level 2" stages. Driver XP comes from every ride (20 XP + comfort, on-time, Correct Meter and near-miss bonuses) and signalled turns. Each level pays ₹50 × level and a stand title (Puthu Driver → Stand Member → Meter Maestro → … → Madras Legend). Unlocks are cosmetic plus the EV: Lv 4 musical air-horn, Lv 5 Namma Green EV, Lv 6 Neon Night paint. The King Deluxe is never gated.

## Part B — Story content (next)

Order: damage first (small, and missions use it), then the mission engine, then the launch missions. Recommended: missions run **inside Career**, not as a separate mode.

### Phase 6 · Visible damage on the auto ⬜ next
Every hit leaves a mark you can see and fix.

| Condition | What you see | Effect |
|---|---|---|
| 100–75 | Clean, light scratches | — |
| 75–50 | Thin grey smoke at idle, one dented panel | — |
| 50–25 | Steady grey smoke, rattle, 2–3 dents, cracked headlamp | Top speed −10 % |
| 25–1 | Thick dark smoke, backfire flashes, hanging bumper | Top speed −20 %, may stall on a hard hit |
| 0 | Black smoke, engine dies | Tow, or a rewarded-ad roadside fix |

- `DamageVisuals.gd` on the auto: smoke emitter (≤ 40 particles, 1 draw call, reuses `assets/fx`), impact puffs, 6 dent zones via a vertex-shader dent map, loose bumper/flickering lamp, rattle and backfire audio.
- HUD spanner with condition %; garage repair clears dents and smoke; riders comment on a smoking auto (tip −20 % below 50 %).
- Tests: `run_phase12_tests` (bands, dent zones, repair, save/load, draw calls).
- **Gate:** smoke and dents readable in chase and cockpit views on a budget phone with no FPS drop.

### Phase 7 · Mission engine ⬜
Missions are data: a `.tres` of stages run by one `MissionDirector` on top of the savari loop.

- `MissionDef` (id, EN/TA title, blurb, portrait, unlock level, start stand, **time of day and weather**, stages, rewards, fail rules) and 7 stage types: `GoTo`, `PickUp` / `DropOff`, `Dialogue` (choices set flags), `Constraint` (comfort, hits, speed, no horn), `Follow` / `Chase`, `Event` (rain, road block, traffic surge, floods), `Wait`.
- **Recommended design (confirm before building):** missions are part of Career (one save, one wallet; hails pause during a mission). A mission sets its own time and weather, and the shift clock pauses and is restored afterwards, so any mission starts any time and replays are quick.
- **Missions board on the home screen** (locked / available / 1–3 ★, "new" badge) that drops you at the mission's stand; a stand marker opens the same board in the world.
- Briefing card, objective line under the nav banner with stage timer and constraint meters (tea-cup bar), outcome screen with stars from time/comfort/damage, rewards once per star level via `GameState.grant_reward("mission", …)`, retry from the last checkpoint (one free, one via opt-in rewarded ad), optional "condition ≥ 50" start rule.
- The first-ride tutorial becomes mission #1 to prove the engine; the first cut can also ship **Office Rush** (timer + traffic surge).
- Tests: `run_phase13_tests` (every stage type to success and to each fail rule, rewards pay once, mid-mission save/load).

### Phase 8 · Launch set: 8 Chennai story missions ⬜

| # | Mission | Unlock | Story and challenge |
|---|---|---|---|
| 1 | Muthal Savari | Start | The tutorial ride |
| 2 | Office Rush | Lv 2 | IT commuter late for a 9 AM meeting on Anna Salai; peak traffic, timer |
| 3 | Pregnancy Emergency | Lv 3 | Mylapore to the hospital; tea cup must stay above 70 %, no hits |
| 4 | Lost Tourist | Lv 4 | Kapaleeshwarar, Marina Lighthouse, Santhome; honest fare or overcharge |
| 5 | Kalyanam Party | Lv 5 | Wedding family + 60 kg luggage to a T. Nagar mandapam before the muhurtham |
| 6 | Monsoon Rescue | Lv 6 | Usman Road floods; ferry 3 stranded people around deep water |
| 7 | Follow That Auto! | Lv 7 | Tail a bag thief through Triplicane, 20–60 m behind |
| 8 | Night at the Marina | Lv 8 | Calm late-night ride: no horn, under 40 km/h |

Each mission: `.tres` data, 6–12 voice lines, portrait, 1/2/3-star thresholds, a headless test (`run_phase14_tests`). After launch, a writing template lets a new mission take about a day; target 2 new missions a month.

### Phase 9 · Content polish & release gate ⬜
- Voice: ≈ 20 tutorial + ≈ 70 mission lines in Tamil and English **(you: voice artist or licensed TTS)**.
- Art: mentor + 8 mission portraits, smoke/scratch textures, mission board model.
- Balance from 10 play-test runs per mission (no mission below 60 % first-try success); 30-minute soak on a 4 GB phone; every string in `ui.csv`; analytics for tutorial drop-off and mission starts/fails/retries.
- **Gate:** suites green, AAB built, tutorial median < 5 min with 5 first-time players **(you)**, every mission finished by ≥ 3 play-testers **(you)**.

## Part C — Play Store launch & beyond

### Phase 10 · Monetization & platform services 🟡 started
- ✅ `AdMonetizationManager` policy (first-session grace, spacing, per-10-minute cap, never while driving or in the tutorial), `ad_config.tres`, `MockAdProvider` placeholder, `AdMobProvider` bridge.
- ✅ `RewardsEngine`: idempotent ledger, daily caps, 7-day login calendar, 38 achievements, rewarded 2× fare / half tank / free tow.
- ⬜ Install the AdMob (or AppLovin MAX / CAS.AI) plugin and switch `provider`; UMP consent (GDPR / India DPDP).
- ⬜ Play Billing: `no_ads_forever`, `starter_pack_chennai`, garage bundle, Madras Monsoon Pass.
- 🟨 Crash reporting: **GlitchTip** (open-source, MIT, Sentry SDK compatible) wired in code and CI; waits for the `GLITCHTIP_DSN` secret. See [`docs/CRASH_REPORTING.md`](docs/CRASH_REPORTING.md).
- ⬜ Play Games Services v2 (cloud save, achievements, leaderboards); Firebase Analytics, Remote Config (ad caps, prices).
- **Gate:** test ads fill in sandbox; UPI license-test purchase succeeds; 0 % ANR in internal testing.

### Phase 11 · Compliance & store readiness ⬜
- Current target API level, 64-bit, signed `.aab`, Play App Signing.
- Data Safety form, privacy policy, IARC rating, `app-ads.txt`.
- Store listing in English + Tamil: icon, feature graphic, screenshots, 30-second trailer, "Story missions".
- Licence audit of every asset and plugin, complete Credits screen (open items listed in [`assets/README.md`](assets/README.md#licence-audit-oct-2026)).
- **Gate:** listing and policy declarations approved for testing tracks.

### Phase 12 · Closed testing (Google Play 14-day rule) ⬜
- Internal → Closed track with ≥ 12 opted-in testers for 14 continuous days.
- Device matrix: Redmi, Realme, Samsung M/A, at least one 3 GB device; weekly fix releases.
- **Gate:** crash-free sessions ≥ 99.2 %; production access granted.

### Phase 13 · Soft launch & production release ⬜
- Soft launch in India, UAE, Singapore, Malaysia; track D1 (≥ 32–35 %), D7, D30 (≥ 6 %), ARPDAU (~$0.015), session length.
- A/B test icons and screenshots; tune haggling and ad caps via Remote Config; staged rollout 10 % → 50 % → 100 %.

### Phase 14 · LiveOps & content updates ⬜ (month 3+)
- **1.1** – MGR Central, Kathipara cloverleaf and OMR IT corridor zones; Namma-Yatri-style app dispatch (teased at Lv 3).
- **1.2** – 7-seater Share Auto mode on fixed routes; traffic police challans.
- **1.3** – Madras Sticker & Livery Studio with custom `.png` import; weekly Auto Stand leaderboards.
- 2 new story missions a month; seasonal events (Pongal, Deepavali, Monsoon Pass seasons); ASO for "auto rickshaw game", "Chennai game".
- Music: licensed or commissioned tracks in the Ilaiyaraaja / Deva gaana mood (plan in [docs/PLAYTEST_OCT26.md](docs/PLAYTEST_OCT26.md)).

### Backlog (not scheduled yet)
- Jaywalkers in market zones; Gemini Flyover and Napier Bridge as real elevated ramps (osm2streets already marks their `layer`); lane-arrow decals.
- Real building heights from Google Open Buildings 2.5D (`tools/osm/apply_building_heights.py` is ready; needs one Earth Engine raster export).
- Cockpit interior (handlebar, meter box, mirrors, jasmine garland); Napier Bridge and LIC Building models.
- More audio from the kalhan pack (cabin, gravel, bumps, boarding) and real Chennai recordings.
- Decide whether stray cattle come back (code kept, switched off).

---

## 🎯 What needs you (the owner)

1. Install the latest CI APK on a Helio G85 / SD680 phone and play one full shift; tap the top-left readout for FPS, draw calls and RAM. Report hitches, steering/tilt feel, night/rain visibility, ride length and fares.
2. 20-minute thermal soak; confirm the CI-reported AAB size stays < 85 MB.
3. Tutorial play-test: 5 first-time players, note where they get stuck (median should be < 5 min).
4. Voice lines (tutorial now, missions in Phase 9) and the mentor portrait.
5. Start early: Google Play developer account, upload keystore (→ `ANDROID_KEYSTORE_*` secrets), 12+ closed testers.

---

## ✅ Verification loop (every task)

1. `godot --headless --path . --import`, then `--quit-after 120`: no `SCRIPT ERROR`. Map data changed? Re-run **OSM Import** (or `python3 tools/osm/build_world.py`) and commit `data/world/`.
2. `godot --headless --path . --fixed-fps 60 res://tests/run_phaseN_tests.tscn` for every suite: exit code 0.
3. Perf probe under a display (`xvfb-run`): exit code 0 (≤ 150 draw calls).
4. **Android Build** workflow green on the PR.
5. MCP playtest when Godot MCP is connected (`AGENTS.md` §4).

## 📏 Rules for contributors and agents

See [`AGENTS.md`](AGENTS.md). In short: communicate only through `SignalBus`, type everything, keep tunables in `.tres`, never fake 4-wheel physics, never `instantiate()`/`queue_free()` while driving, respect the 150-draw-call and 18-vehicle budgets, keep art in `assets/` with credits, and don't hand-write `uid://` values.

## 🗺️ Map data

Roads, buildings, coastline, water, parks and place names come from **OpenStreetMap** (© OpenStreetMap contributors, ODbL) via `tools/osm`. Lane-level geometry comes from **osm2streets** (A/B Street, Apache-2.0), built and run by **Actions → OSM Streets**. Zones, landmarks, auto stands, services and flood spots are configured in `tools/osm/config.py`. To rebuild locally: `pip install mapbox-earcut numpy && python3 tools/osm/build_world.py`, then the dressing scripts (`build_street_dressing.py`, `place_city_props.py`, `build_street_signs.py`, `build_signal_posts.py`, `build_barricades.py`, `build_beach_carts.py`, `build_beach_fence.py`, `build_medians.py`, `build_road_works.py`, and last `add_lodges_eateries.py`); preview with `python3 tools/osm/preview_map.py out.png 2.0 x0 z0 x1 z1`.

## 📜 Licence & credits

Code licence: TBD. Third-party assets are listed with their licences in [`assets/README.md`](assets/README.md) and the per-folder `CREDITS_*.md` files, and credited in the in-game Credits screen. Fonts are SIL OFL 1.1. Map data © OpenStreetMap contributors (ODbL).

### Chennai architectural landmarks

The landmark test pass improves Kapaleeshwarar gopuram reliefs in Mylapore, LIC, Vivekananda House and Napier Bridge, and adds architectural roof silhouettes to the existing OSM footprints of Santhome Basilica, Senate House and both Chepauk Palace buildings. See [landmark playtest route and limitations](docs/CHENNAI_ARCHITECTURE_AUDIT.md). These are procedural approximations, with device visual review still required.

### P0 semi-realism test

Collision damage now persists on individual panels and components, affects handling, and can
be repaired in the garage. Tyre forces share a traction limit; nearby traffic has constrained
mass-sensitive recoil. Scheduled ambulances use the existing pool with sirens, beacons and
yielding. Denser roadside businesses and compound colliders reduce empty roadside space and
building-gap shortcuts. See [APK test route, tuning and map limitations](docs/P0_PHYSICS_PLAYTEST.md).
Compound data distinguishes OSM boundaries from inferred short separators; it is not a surveyed
reproduction of every Chennai property. Weather, wind, birds and sunsets remain P1.

### Career side quests — twenty-four playable stories

The mission foundation, save migration and one-time rewards are covered by
[Phase 1](docs/SIDE_QUESTS_PHASE1.md). [Phase 2](docs/SIDE_QUESTS_PHASE2.md)
adds discovery markers, a journal, roadside hints and first-ride guidance.
[Phase 3](docs/SIDE_QUESTS_PHASE3.md) authors six optional Career stories in six
different sectors: Wedding Gold, Last Light, Match-Day Mix-Up, Room for an Ambulance,
Interview Folder and Garland Deadline. Branch choices, photo framing and signalled
pull-ins share the mission engine; scripted ambulance traffic reuses the service slot.
Placement validation and `run_six_quest_tests` protect the original stories after map
rebuilds. [Phase 4](docs/SIDE_QUESTS_PHASE4.md) adds six more: spill-sensitive coffee,
Mylapore clues, a frightened puppy, mixed parcels, a midnight mechanic and reverse
parking. The shared quality meter, inspection, calming stop and parking stages support
later content. `run_twelve_quest_tests` covers both routes and their failure rules.
[Phase 5](docs/SIDE_QUESTS_PHASE5.md) adds twelve more, with stopped cargo transfers,
seat/load capacity, rain-sensitive supplies, signed diversions and heritage clues.
The twenty-four-story CI suite checks both branch routes and failure recovery.
Physical Android playtests and narrative balancing remain; six final stories are planned
for the next content phase.

**Story quests** ([docs/STORY_QUESTS.md](docs/STORY_QUESTS.md)): side quests that play in the
world instead of by buttons. "The Little Red Kite" is the first: voiced Tamil/English cutscenes
with locked controls and their own camera (starting inside the auto as a kite swoops across the
windscreen), people you stop beside to ask, a search circle where you must spot the kite on a
Santhome wire and the boy in a beach crowd and tap them (look-alikes don't count), a choice held
in the letterbox, a park-under-the-wire rescue and a gentle ride home. `run_story_quest_tests`
plays it end to end.

### Ambient activity foundation (1.1)

See [Ambient Activity Engine](docs/AMBIENT_ACTIVITY_ENGINE.md) for the opt-in pooled activity scheduler, budgets, tests and integration contract. PR #186 merged the unwired foundation; the tea kadai integration uses one pooled tea master while preserving static furnishing and its existing activation rules. Real-device acceptance remains pending.

### Parotta kadai PBR showcase (art prototype)

See [Parotta Showcase](docs/PAROTTA_SHOWCASE.md) for the original procedural PBR atlas and three static furnished footprint variants. Candidate shared crew, procedural spatial Foley and 15 clearance-checked city placements added. Actual city screenshot CI measured up to 111 draw calls (150 budget). Refinement adds staggered vessel layouts, frontage water cans/bins, six baked costume casting permutations and one pooled night-only crew fill. Final city draw calls, visual and device acceptance remain pending.

