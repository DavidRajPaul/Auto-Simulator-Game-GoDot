# 🎨 Namma Auto — game assets

Every file the game ships (audio, fonts, models, textures, UI art, icons) lives in this folder.
Nothing outside `assets/` is art: code builds the rest (the procedural auto body, the city from
OpenStreetMap, the landmark lighthouse and gopuram, the synth fallback sounds).

```text
assets/                    ← game-ready files, committed, exported in the APK/AAB
assets_src/incoming/       ← raw downloads (WAV/MP3, Sketchfab glTF, Stitch PNGs), NOT exported, mostly git-ignored
tools/assets/, tools/art/  ← scripts that turn assets_src/incoming into assets/
docs/ASSETS.md             ← shopping list: where to download more, with checked licences
```

**Licence rule:** CC0, CC BY or the Pixabay Content Licence only. No NC (non-commercial),
Sketchfab "Standard"/"Editorial", or likenesses of real people. Every CC BY file must appear in
the in-game Credits text (`CREDITS` in `scripts/ui/MainMenu.gd`).

## How to add or improve an asset

1. **Drop the raw file** in `assets_src/incoming/<category>/` (`audio/`, `models/`, `art/`, `textures/`, …)
   and add a row to `assets_src/incoming/SOURCES.md` (file, link, author, licence).
2. **Run the matching tool** (table below). It writes the optimised file into `assets/…` and
   updates that folder's `CREDITS_*.md`.
3. **Keep the file name** when you *replace* an asset: the code loads fixed paths, so a better
   `horn_bulb.ogg` or `bus_tnstc.glb` drops straight in. A *new* asset needs a line of code
   (or a JSON manifest entry) that loads it.
4. **Credit it**: add CC BY authors to `CREDITS` in `scripts/ui/MainMenu.gd`.
5. **Check it**: `godot --headless --path . --import`, run the test suites and the perf probe
   (≤ 150 draw calls). Models: check the facing with a side render (glTF faces +Z, traffic drives −Z).

| Category | Folder | Rebuild / import tool | Budget |
|---|---|---|---|
| Vehicle sounds, horns, ambience | `audio/vehicle`, `audio/ambience`, `audio/traffic` | `python3 tools/assets/process_incoming.py` (cut, loop crossfade, normalise, mono Vorbis 96 kbps) | whole `audio/` ≤ 5 MB |
| CC0 sounds that can be downloaded by CI | `audio/ambience`, `audio/traffic` | `tools/assets/fetch_assets.py` → **Actions → Fetch Assets** | |
| UI sounds | `audio/ui` | copied from Kenney Interface Sounds | |
| Quest voice lines (Tamil + English) | `audio/voice/<quest>` | Indic Parler-TTS (Apache 2.0) via **Actions → Generate quest voices** (`docs/voice/README.md`) | counts toward `audio/` |
| Traffic and player auto models | `models/traffic`, `models/vehicles` | `python3 tools/assets/process_models.py` (gltf-transform: decimate, 256–1024 px textures) | 1.4k–6.3k tris each |
| People (walk + idle) | `models/people` | `python3 tools/assets/process_people.py` (22-bone rig, retargeted walk/idle, one atlas, `people.json`) | 1 draw call each |
| Landmarks, police, service vehicles | `models/city`, `models/people/police_*`, `models/traffic/svc_*` | `python3 tools/assets/process_city.py` (one-draw-call static GLB) | |
| Impact FX textures | `fx` | `tools/assets/fetch_fx.py` → **Actions → Fetch FX Textures** | |
| Facade atlas (building skins) | `textures` | `python3 tools/art/make_facade_atlas.py` | |
| Driving-control icons (v1) | `ui/controls_atlas.png` | `python3 tools/art/make_ui_icons.py` | |
| Painted UI art, logo, icons, splash | `ui/*_v2.png`, `ui/rewards.png`, `ui/portraits.png`, `ui/logo.png`, `ui/loading_bg.jpg`, `icon/` | `python3 tools/art/import_game_art.py` (cuts Stitch PNGs from `assets_src/incoming/art/`) | one atlas per HUD |
| Fonts | `fonts` | copy the `.ttf` + its `OFL.txt` | |

## Catalog

### 🔊 Audio — `assets/audio/` (1.9 MB)

| File | Used for (loaded by) | Source | Licence |
|---|---|---|---|
| `vehicle/engine_lpg_loop.ogg` | Stock LPG auto engine loop (`VehicleAudio.gd`) | kalhan, Freesound #261059 | CC BY 4.0 |
| `vehicle/engine_diesel_loop.ogg` | Madras King Deluxe diesel engine | recordx_media, Pixabay #199866 | Pixabay |
| `vehicle/kick_start.ogg` | Kick-start (one kick cut from the recording, normalised) | kalhan, Freesound #261063 | CC BY 4.0 |
| `vehicle/horn_bulb.ogg` | Bulb "pom-pom" horn | alex_jauk, Pixabay | Pixabay |
| `vehicle/horn_air.ogg` | Twin / musical air-horn (pitch-shifted) | goose278, Freesound #174819 | CC0 |
| `vehicle/indicator_tick.ogg` | Indicator relay | ProductionNow, Freesound #195994 | CC0 |
| `vehicle/crash_light.ogg`, `crash_hard.ogg`, `scrape_loop.ogg` | Collisions (`CollisionFX.gd`) | synthesised for this project | CC0 |
| `ambience/city_traffic_loop.ogg` | City road bed everywhere (`AmbienceAudio.gd`) | SoundQue field recording, Pixabay #446354 | Pixabay |
| `ambience/sea_waves_loop.ogg` | Marina coast | BigSoundBank #0698 | CC0 |
| `weather/thunder_01…11.ogg` | Thunderstorms, mid and far strikes (`Thunderstorm.gd`, pools in `weather/thunder.json` by `tools/assets/analyse_thunder.py`) | BigSoundBank "Thunder #1–#11" (Joseph Sardin), fetched by `fetch_assets.py` | CC0 |
| `weather/thunder_close_01.ogg` | Thunderstorms, a strike just over a kilometre off | Freesound #844420 by TSP-Talk (public preview) | CC0 |
| `weather/thunder_close_02.ogg`, `thunder_close_03.ogg` | Thunderstorms, close strikes (the crack) | Freesound #360328 by InspectorJ (www.jshaw.co.uk), #639273 by kevp888 (public previews) | CC BY 4.0 |
| `ambience/market_loop.ogg` | Mylapore / T. Nagar / Anna Salai markets (placeholder, French market) | BigSoundBank #2728 | CC0 |
| `ambience/rain_roof_loop.ogg` | Monsoon rain on the canopy | BigSoundBank #1293 | CC0 |
| `ambience/rain_storm_loop.ogg` | Thunderstorm downpour bed, layered under the roof loop (`AmbienceAudio` `storm_rain`) | generated by `tools/assets/make_storm_rain.py` | ours (no licence) |
| `ambience/crows_loop.ogg` | Crows by day, everywhere (placeholder: French crows, not Chennai house crows) | BigSoundBank #0754 | CC0 |
| `ambience/birds_city_loop.ogg` | City birds at dawn (until 8:30 am) | BigSoundBank #3575 | CC0 |
| `ambience/night_insects_loop.ogg` | Insects after dark, away from the bazaars | BigSoundBank #3187 | CC0 |
| `ambience/temple_bell.ogg` | One-shot within 260 m of a temple (hand bell; placeholder for a real temple bell) | BigSoundBank #0897 | CC0 |
| `ambience/church_bell.ogg` | One-shot within 260 m of a church | BigSoundBank #0830 | CC0 |
| `ambience/dogs_far.ogg` | Street dogs, one-shot at night | BigSoundBank #0288 (DenisChardonnet) | CC0 |
| `ambience/cycle_bell.ogg` | Cycle bell, one-shot by day | BigSoundBank #0974 | CC0 |
| `traffic/truck_horn.ogg` | Bus / lorry honk-back | BigSoundBank #2721 | CC0 |
| `ui/click, select, back, coin, goal, level_up, refused.ogg` | Menus, fare paid, goal, level-up, "can't" (`UISfx.gd`) | Kenney Interface Sounds | CC0 |
| `vehicle/fire_loop.ogg`, `fire_ignite.ogg` | Fire roar and ignition while the auto burns (`VehicleAudio.gd`, engine silent) | Freesound, see `CREDITS_sfx.md` | TO CHECK |
| `vehicle/steam_hiss.ogg` | Steam when the fire goes out (`VehicleAudio.gd`) | Freesound, see `CREDITS_sfx.md` | TO CHECK |
| `vehicle/impact_body.ogg` | Body thud on a pedestrian hit (`VehicleAudio.gd`) | Freesound, see `CREDITS_sfx.md` | TO CHECK |
| `people/scream_1..4.ogg` | Pedestrian screams when a car hits or a fire scares people (`PedestrianManager.gd`) | Freesound, see `CREDITS_sfx.md` | TO CHECK |

Credits: `audio/CREDITS_vehicle.md`, `audio/CREDITS_fetched.md`, `audio/CREDITS_sfx.md` (the 8 new sounds; licences must be checked on Freesound before release), `audio/ui/LICENSE_Kenney_Interface_Sounds.txt`.
Missing files are fine: `VehicleAudio.stream_or()` falls back to the synthesised sound, so builds and tests never depend on downloads.

### 🔤 Fonts — `assets/fonts/` (1.2 MB)

| File | Used for | Licence |
|---|---|---|
| `ui/BricolageGrotesque.ttf` | Titles, buttons (`UIKit.gd`) | SIL OFL 1.1 (`ui/OFL_Bricolage.txt`) |
| `ui/Rubik.ttf` | Body text | SIL OFL 1.1 (`ui/OFL_Rubik.txt`) |
| `NotoSansTamil-Regular.ttf` | Tamil fallback for every label | SIL OFL 1.1 (`OFL.txt`) |
| `baloo_thambi_2/BalooThambi2-Variable.ttf` | Tamil + Latin display font | SIL OFL 1.1 |

### 🚗 Models — `assets/models/` (22 MB)

**Player auto** (`vehicles/`): `player_auto.glb` + 3 textures — Auto Rickshaw by rSquare (Sketchfab), CC BY 4.0. Baked by `tools/assets/bake_auto_parts.py` from `assets_src/models/player_auto_src.glb` (the `process_models.py` output, 6.3k tris) with damage part ids in UV2 and subdivided body panels (21.7k tris) for dents, broken mirrors and windshield cracks. Always the body; garage paints recolour it with `shaders/auto_paint.gdshader` and `player_auto_paint_mask.png` (made by `tools/assets/make_auto_paint_mask.py`, derived from the same model — same licence).

**Hero driver** (`hero/`): `namma_auto_driver.glb` + `_0.jpg` — the player's driver: the owner's Tripo character (made 30 Dec), seated at the handlebar by `tools/assets/add_hero_driver.py` (one mesh, one material, 11k tris, 65-joint skeleton with fingers, `open` / `round` mouth morphs for lip sync, 1.70 m standing height). The towel is a separate accessory drawn in code (Garage > Charms). `namma_auto_hero.glb` is the first hero, kept unused for the planned on-foot mode.

**Temple gopuram** (`landmarks/parthasarathy_gopuram.glb`, two placements): the owner's Tripo model (31 Dec, 7.7k tris, 1024 colour), made game-sized by `tools/art/process_gopuram.py`. Its source picture was generated from "Parthasarathy Temple (244653749).jpeg" by Francisco Anzola, Wikimedia Commons, CC BY 3.0 (changed).

**Temple gateway** (`landmarks/gopathi_temple_gateway.glb`, Gopathy Narayana Road): the owner's Tripo model (1 Jan 2027, 7.5k tris, 1024 colour), made game-sized by `tools/art/process_gateway.py`. Its source picture was generated from a text description only; no photo or map imagery.

**Traffic** (`traffic/`, loaded by `TrafficVehicleAI.gd` / `TrafficModelFit.gd` as visuals on the collision boxes):

| File | Archetype | Source | Licence |
|---|---|---|---|
| `two_wheeler.glb` | Scooter (procedural rider on top) | Indian Scooter, Shiveloper (Sketchfab) | CC BY 4.0 |
| `chennai/moped.glb`, `commuter_bike.glb`, `cruiser_bike.glb`, `sport_bike.glb`, `bicycle.glb` | Parked (all five) and moving (not the bicycle) two-wheelers: TVS XL-style moped, Splendor-style 100 cc commuter, Thunderbird-style cruiser, faired sports bike, roadster bicycle (Nov 27: replaced the deformed SymetrikGames sport bikes). One mesh, vertex colours, body panels alpha 0 = repainted per instance, alpha ~0.78 = contrast graphics (`shaders/vehicle_paint.gdshader`, `PaintSwap.VERTEX_PAINTED`) | Built by `tools/art/make_chennai_vehicles.py` (original, no badges) | Project's own |
| `chennai/hatchback.glb`, `tallboy.glb`, `micro_van.glb`, `mini_truck.glb` | Parked and moving cars: small hatchback, tall-boy hatchback, micro van, mini truck with 20 L water cans; same paint scheme (`PaintSwap.CAR_PAINTS`) | Built by `tools/art/make_chennai_vehicles.py` (original, no badges) | Project's own |
| `../people/shop_people.glb` | Shopkeepers and customers (`ShopPeople.gd`): the eight standing figures of `people/waiting/` on one atlas, baked by `tools/assets/bake_shop_people.py` | Same sources as `people/waiting/` (see `people/CREDITS_static.md`) | CC BY 4.0 |
| `cars/*.glb` | Traffic and parked cars (sedan, SUV, sports in 7 Chennai paints) baked one-mesh by `tools/assets/bake_car_colours.py` from `quaternius_normal_car/suv/sports_car.glb` (sources in `assets_src/incoming/models/quaternius_cars/`, not shipped) | Quaternius Cars Bundle | CC0 |
| `people/waiting/*.glb` | Static standing / bench-seated poses of the city's people for bus stops, baked by `tools/assets/bake_waiting_people.py` (same characters and credits as `people/`) | see people credits | CC BY 4.0 |
| `buses/*.glb` | Chennai buses: MTC ordinary, pink, electric, electric AC, deluxe AC, Premium gold, small bus, college bus, all repainted from the owner's Tripo electric bus by `tools/assets/bake_ebus.py` (60 MB / 1.9 M tris -> ~0.37 MB / 11.7k tris each, one draw call). Liveries and sources: `docs/BUSES.md` | Owner-generated (Tripo AI, paid plan) | Owner |
| `cars/bolero_*.glb`, `cars/bolero_police.glb` | Mahindra Bolero in 5 paints and the police jeep (light bar = "Beacon" surface, `shaders/police_beacon.gdshader`), baked by `tools/assets/bake_bolero.py` from the owner's 25 MB download (34.9k tris, 4k textures) to ~5.3k tris, vertex colours, ~0.5 MB | "Bolero" by Waseem Kadri (Sketchfab) | CC BY 4.0 |
| `share_auto.glb` | Share auto / other autos | Auto Rickshaw, rSquare (Sketchfab) | CC BY 4.0 |
| `bus_tnstc.glb`, `bus_setc.glb` | Town bus, SETC coach | Nobel Tech (Sketchfab) | CC BY 4.0 |
| `lorry.glb` | Goods lorry | Oren garage (Sketchfab) | CC BY 4.0 |
| `svc_ambulance, svc_fire_truck, svc_garbage_truck, svc_school_bus, svc_tow_truck.glb` | Civil service vehicles | "Generic civil service vehicles pack", Comrade1280 (Sketchfab) | CC BY 4.0 |

**People** (`people/`, `PedestrianManager.gd`, `TrafficPolice.gd`; pace and credits in `people.json`):

| File | Source | Licence |
|---|---|---|
| `riders/young_man_rider, man_casual_rider, woman_coat_rider, girl_churidar_rider.glb` | Two-wheeler riders: the same characters as below, baked seated on a scooter by `tools/assets/bake_seated_riders.py` (one mesh, one material each) | as the source character |
| `woman_saree_violet / green / maroon.glb` (+ shared idle) | "Female test", CloudHubOmniTeam (sarees recoloured) | CC BY 4.0 |
| `woman_saree_{mustard,teal,rose,violet_check,blue_check,red_check}.glb` | Owner's two Tripo ladies, two colour variations each (`tools/assets/add_sari_ladies.py`); street, stops, shops and rides | Owner's own |
| `school_boy_{sky,white,cream,yellow}.glb`, `school_girl_{red,green,blue,mustard}.glb` | Owner's two Tripo school children, four looks each (`tools/assets/add_school_children.py`); pavements only | Owner's own |

**City** (`city/`, placed from `data/world/city_props.json`; `city_models.json` holds sizes and credits):
`chennai_central.glb` (SudharsanArivalagan), `water_tower.glb` (TamilarasanRG), `slum_cluster.glb` (aswin.baskaran),
`gas_station.glb` (Karim.Fares, rebranded as the fictional NAMMA GAS) — all Sketchfab, CC BY 4.0.
Roadside shops `shops/tea_stall_<a-d>.glb`, `shops/fruit_cart_<a-d>.glb`, `shops/biryani_stall_<a-d>.glb` and the
transformer tank `eb_transformer.glb`: the owner's own models (Tripo tea stall and transformer; the
biryani stall, source kept at `assets_src/models/biryani_shop_src.glb`), baked by `tools/assets/bake_street_shops.py`
(simplified 1.9 M → 1.4–9k triangles, vertex-painted liveries, painted Tamil signs in Baloo Thambi 2). The fruit carts
are modelled by `tools/art/make_fruit_cart.py` (Nov 27: wooden bed on four spoked wheels, striped canopy, fruit pyramids,
grapes, cut melon and papaya, pineapples, hanging bananas and scale; same liveries and signs, ~4.4k triangles). Used by
`WorldChunkStreamer` (shops via `city_props.json`, the tank merged into chunk meshes on the DP pole structures).
Street trees `trees/neem.glb`, `trees/coconut_palm.glb`, `trees/ashoka_a.glb`, `trees/ashoka_b.glb`, `trees/pungai.glb`
and the far impostor atlas `trees/tree_impostors.png` (+ `trees/trees.json`): the owner's own Tripo models (sources in
`assets_src/models/trees/`), baked to real height with the origin at the trunk base by `tools/assets/bake_trees.py`.
Used by `scripts/world/StreetTrees.gd` (placements in `data/world/dress`).
More street trees (Nov 14, codes 10–19 in `trees.json`, `"cutout": true`): `trees/jj_large_0`, `jj_medium010_0`,
`jj_medium011_0`, `jj_large001_1`, `jj_large009_1`, `jj_medium002_1` ("Realistic Trees Collection" by Jungle Jim),
`trees/mango` ("Mango Tree" by stealth86) and `trees/poplar_a/b/c` ("Tree Animate" by RandyGF, a kit of three trees
split apart) — all Sketchfab, CC BY 4.0, sources kept (gitignored) in `assets_src/incoming/models/trees_cc/`. Baked by
`tools/assets/bake_cc_trees.py` into one primitive + one 1024² atlas each (`<name>_atlas.png`, imported VRAM-compressed
with mipmaps; leaf cards thinned and enlarged, bark simplified: 4.2–10.9k triangles) and impostor rows 5–14. The
collection's Bush006 is a 14 m wide shrub, not a street tree, and is not baked. They replace about half the broadleaf
trees block by block (`StreetTrees.remap_code`); the tree count is unchanged.
The Marina lighthouse is **procedural** (`scripts/world/LandmarkKit.gd`) because the free models are NC-licensed.

`assets/models/landmarks/` (Nov 27, our own work, no licence terms): **San Thome Basilica** (`santhome_basilica.glb`, ~27k tris), the **Kapaleeshwarar temple** (`kapaleeshwarar_temple.glb`, ~98k tris: east 7-tier rajagopuram, west gopuram, shrine vimanas, mandapams, flagstaff, Nandi) and the tank's **neerazhi mandapam** (`kapaleeshwarar_tank_mandapam.glb`). Built by `tools/art/make_landmarks.py` from the owner's photos and published dimensions; one vertex-coloured mesh each (one draw call), placed by `data/world/landmark_models.json` through `scripts/world/LandmarkModels.gd`.

`landmarks/triplicane_south_mada.glb` and `triplicane_east_end.glb` (31 Dec, our own work): the South Mada Street block and the temple's east corner, built by `tools/art/temple_street.py`. `textures/street/real_signs.png`: name boards of real places, made by `tools/osm/place_real_names.py` (our bundled fonts; the names belong to their owners, see docs/CHENNAI_AUTHENTICITY_NOTES.md).

`landmarks/mylapore_mada_hotels.glb` (31 Dec, our own design, nothing copied from map imagery or photos): two separate buildings for Vasanta Bhavan and Hotel Karpagam on South Mada Street, built by `tools/art/mylapore_street.py`.

Credits: `models/CREDITS_models.md`, `models/city/CREDITS_city.md`, `models/people/CREDITS_people.md`, `models/people/CREDITS_static.md`, `models/traffic/CREDITS_static.md`.

### ✨ FX — `assets/fx/` (232 KB)

`smoke_a/b/c`, `puff_a/b`, `puff_black`, `dirt_a/b`, `spark_streak`, `flare`, `scorch.png` — impact sparks, dust and smoke (`CollisionFX.gd`). Nov 3 additions from the Particle Pack, same CC0 licence: `flame_tongue`, `flame_body`, `fire_embers` (engine fire, `DamageFX.gd`), (The Nov 3 `wind_streak` / `dust_puff` / `dust_grit` gust sprites were removed on Nov 4: gust dust is now procedural, `shaders/dust_haze.gdshader`.) Kenney *Particle Pack* + *Smoke Particle Assets*, CC0 (`CREDITS_fx.md`, `MANIFEST.txt`). Regenerate the Pack ones offline with `python3 tools/assets/fetch_fx.py --particle-zip <Particle Pack zip> --offline --only flame_tongue,flame_body,fire_embers`.

### 🧱 Textures — `assets/textures/` (148 KB)

| File | Used for | Source |
|---|---|---|
| `facade_atlas.png` | Chennai building skins, 2048² (8×8 cells): weathered plaster, grilled windows, balconies with washing, stilt parking, staircase jaali, 13 shops with Tamil-first boards, showrooms, bank, clinic, 8 hoardings, tiled / sheet / clay-tile / thatch roofs, temple, church, mosque, school, hospital (`shaders/building_facade.gdshader`, `scripts/world/BuildingStyles.gd`, `docs/CHENNAI_BUILDINGS.md`). Text in Baloo Thambi 2 (OFL); every name is a generic trade | generated by `tools/art/make_facade_atlas.py` (ours) |
| `facade_glow.png` | Windows and shops lit at night | same |
| `ground_detail.png` | Roads, footpaths, paved plots and open ground: four tiling grey detail maps in one 1024² texture (R asphalt, G interlocking pavers, B concrete, A wear / repair patches), read by `shaders/street_surface.gdshader` | generated by `tools/art/make_ground_detail.py` (ours) |
| `pbr_detail.png` | Tiling plaster normal map for building walls, read by `shaders/building_facade.gdshader` (not on the Low preset) | generated by `tools/art/make_pbr_detail.py` (ours) |
| `shop_names.png` | Invented shop names (Tamil, then English) and trade lines for every painted shop board, read as a mask by `shaders/building_facade.gdshader` | generated by `tools/art/make_shop_names.py` (ours; bundled Baloo Thambi 2) |
| `flyover_wall.png` | Flyover parapet with slots, and its black-and-white kerb | generated by `tools/art/make_flyover_art.py` (ours) |
| `hoardings.png` | 8 invented rooftop advertisements, Tamil then English | generated by `tools/art/make_flyover_art.py` (ours; bundled Baloo Thambi 2) |
| `usman_facades.png` | T. Nagar showroom facade cells: glazing, lattices, arches, billboards (no people) | generated by `tools/art/make_usman_art.py` (ours; bundled Baloo Thambi 2) |
| `usman_facades_lit.png` | Night glow mask for the showroom facades | generated by `tools/art/make_usman_art.py` (ours; bundled Baloo Thambi 2) |
| `usman_signs.png` | 16 invented T. Nagar showroom name boards with our own emblems, Tamil then English | generated by `tools/art/make_usman_art.py` (ours; bundled Baloo Thambi 2) |
| `usman_wall.png` | Usman Road flyover parapet with white chevrons, and its kerb | generated by `tools/art/make_usman_art.py` (ours; bundled Baloo Thambi 2) |
| `light_pool.png` | Soft round glow for the flyover lamp pools and halos | generated by `tools/art/make_usman_art.py` (ours; bundled Baloo Thambi 2) |
| `arcot_signs.png` | 32 invented Tamil-first shop boards for the Kodambakkam bridge frontages | generated by `tools/art/make_kodambakkam_art.py` (ours; bundled Baloo Thambi 2) |
| `bazulla_signs.png`, `bazulla_lattice.png` | invented Tamil-first shop boards, road-safety banners and a lattice shopfront pattern for the Bazulla flyover | generated by `tools/art/make_bazulla_art.py` (ours; bundled Baloo Thambi 2) |
| `gopathi_signs.png`, `gopathi_mural.png`, `railway_wall.png`, `railway_wall_lit.png` | invented Tamil-first shop and landmark boards, the Gopathi Narayana flyover parapet mural, and the painted railway boundary wall (no real brands or people) | generated by `tools/art/make_gopathi_art.py` (ours; bundled Baloo Thambi 2) |
| `arcot_corner.png` | Boards for the temple corner: invented stalls, police help booth, street sign | generated by `tools/art/make_kodambakkam_art.py` (ours; bundled Baloo Thambi 2) |
| `arcot_billboards.png` | 8 invented rooftop hoardings (no faces or brands) | generated by `tools/art/make_kodambakkam_art.py` (ours; bundled Baloo Thambi 2) |
| `police_signs.png` | Police assistance booth signs, 2048²: "GREATER CHENNAI CITY POLICE" header, the red badge panel with "சென்னை மாநகர காவல்", and per station (R-1 Mambalam … F-4 Thousand Lights) the "<code> <AREA> POLICE ASSISTANCE BOOTH" and Tamil "<code> <area> காவல் சேவை மையம்" strips (`scripts/world/TrafficPolice.gd`, `shaders/police_sign.gdshader`). Rubik Bold + Baloo Thambi 2 Bold (OFL); the badge is a plain ring and star, not the police seal | generated by `tools/art/make_police_signs.py` (ours) |
| `quest_signs.png` | Painted bilingual name boards of named quest shops, 2048 × 1024 (rows of 1920 × 256): Kannan Degree Coffee, Selvam Tailors, Mohana Book House, Murugan Tea Stall (sq_002) — Tamil name, English name, trade picture, tagline (`scripts/world/QuestPlaces.gd` `SIGN_ROWS`). Baloo Thambi 2 + Bricolage Grotesque (OFL); the names are the quest's fictional characters | generated by `tools/art/make_quest_signs.py` (ours) |
| `charms_albedo.png`, `charms_normal.png` | Dashboard charms, 512² atlas + normal map (4×4 cells of 128 px): lemon rind, green chilli, jasmine petal, cotton thread, turban and robe cloth, painted bobblehead face, rubber, brushed metal, leaf (`scripts/vehicle/AutoCharms.gd` `CELLS`) | generated by `tools/art/gen_charm_textures.py` (ours; keep the cell table in step) |

### 🖼️ UI art — `assets/ui/` (5 MB)

| File | Used for | Source |
|---|---|---|
| `controls_v2.png` | Driving buttons, pause, touch ripple (one atlas, `TouchHUD.ART_CELLS`) | Stitch art 2B–2I via `import_game_art.py` (ours) |
| `hud_v2.png` | Speedometer, LPG dial, needle, mini-map ring and pins, fare meter, ribbons | Stitch 3A–3E (ours) |
| `rewards.png` | Coins, stars, XP, LPG, tick, gift, padlock, rank badges (`UIKit.gd`) | Stitch 5A–5B (ours) |
| `portraits.png` | Rider portraits on the haggle card | Stitch 4F–4G (ours) |
| `logo.png` | Menu logo with Tamil subtitle | Stitch 1G (ours) |
| `loading_bg.jpg` | Splash and loading screen | Stitch 1F (ours) |
| (derived) `android_plugins/namma_reminder/src/main/res/drawable-nodpi/namma_notif_*.webp` | Daily reminder notification cards (coins, gift, badge, night street, app icon) | `tools/art/make_notification_art.py` from `rewards.png`, `loading_bg.jpg`, `icon/icon.png` (ours) |
| `controls_atlas.png` | v1 control icons (fallback) | `make_ui_icons.py` (ours) |

### 📱 App icon and splash — `assets/icon/` (1.9 MB)

`icon.png` (512 px, project icon), `icon_192.png`, `adaptive_fg/bg/mono_432.png` (Android adaptive icon, set in `export_presets.cfg`), `boot_splash.png` (engine boot splash). Stitch 1B, 1D, 1E via `import_game_art.py` (ours).

## Procedural (no files)

| What | Where |
|---|---|
| Player auto body for custom paints, wheels | `scripts/vehicle/AutoRickshawModel.gd`, `WheelModel.gd`, `MeshKit.gd` |
| City: roads, 21.6k buildings, detail (sunshades, parapets, Sintex tanks, awnings), EB poles, wires (trees: owner's models, see above) | `scripts/world/WorldChunkStreamer.gd` from `data/world/` (OpenStreetMap, ODbL) |
| Lighthouse, gopuram | `scripts/world/LandmarkKit.gd` |
| Scooter riders, waving riders at pickups | `scripts/world/PersonMesh.gd` |
| Street-name boards, building name boards | `scripts/world/StreetSigns.gd`, `BuildingBoards.gd` (real OSM names) |
| Menu skyline | `scripts/ui/ChennaiBackdrop.gd` |
| Rain, windscreen drops, wiper | `shaders/rain_overlay.gdshader` |
| Fallback engine putter, EV whine, horn, kick clunk | `scripts/vehicle/VehicleAudio.gd` |

## Wanted next

From the roadmap (README → Roadmap) and `docs/PLAYTEST_OCT26.md`:

- **Voice:** ≈ 20 tutorial + ≈ 70 mission lines, Tamil + English (`TutorialStep.voice_path` is already wired).
- **Portraits:** Murugan Anna (mentor) + 8 mission characters → add cells to `ui/portraits.png`.
- **Damage:** smoke puff and scratch/dent decal textures (in-house).
- **Mission board** model for the auto stands.
- **Cockpit interior:** handlebar, meter box, mirrors, jasmine garland.
- **Hero landmarks:** Napier Bridge, LIC Building as low-poly GLB (≤ 4,000 tris).
- **Audio:** cockpit cabin bed, gravel, bumps and boarding sounds from the kalhan pack (clips listed in `docs/ASSETS.md`); Chennai recordings (T. Nagar crowd, temple bells, tea kadai); a real market loop.
- **Music:** licensed or commissioned (see the music plan in `docs/PLAYTEST_OCT26.md`).

## Licence audit (Oct 2026)

Open items found while writing this catalog — fix before a store release (roadmap Phase 11):

- The Credits text in `MainMenu.gd` lists *"Indian Woman in Saree" by Pixel_Monster (Sketchfab Standard licence)*, but the shipped file is *"Modern Indian Woman"* by Pixel_Monster, **CC BY 4.0**. Standard-licence assets are not allowed; correct the credit line.
- Not yet in the Credits text: Peter Charles (`man_casual`), `@MgsGamer5` (police), Comrade1280 (service vehicles), Karim.Fares (gas station), Kenney particle packs (CC0, optional).
- `man_casual.glb` comes from a model named after a real actor. The face is repainted, but the project rule bans likenesses of real people; consider replacing it.

Architectural approximation pass: `LandmarkKit.lic_building()` and `vivekananda_house()` replace the existing plain landmark boxes with original procedural geometry. See `docs/CHENNAI_ARCHITECTURE_AUDIT.md` for limitations and pending reference/visual validation. No third-party photographs are bundled by this pass.

The same pass adds original procedural Kapaleeshwarar reliefs and Napier arches, plus Santhome/Senate House/Chepauk roof accents in `WorldChunkStreamer`. These use the original OSM footprint and shared atlas/material; no downloaded photo assets are included.

P0 physics pass: original shader dents/scratches reuse the existing player-auto texture and
mask; engine smoke reuses the credited particle textures. The ambulance reuses svc_ambulance.glb
with an original procedural beacon and synthesized siren (no new third-party art/audio).
Compound geometry is generated into the shared building mesh from OSM barriers plus explicitly
labelled procedural separators. The OSM access extract remains © OpenStreetMap contributors,
ODbL. See docs/P0_PHYSICS_PLAYTEST.md for regeneration and fidelity limits.

## Tea kadai textures (`textures/tea_shop/`)
Original, generated by `tools/assets/bake_tea_materials.py` (project-owned): `surface_field.png` (128 px grain / brush field) and `sign_a..d.png` (generic Tamil tea-shop boards, Baloo Thambi 2, SIL OFL). Imported VRAM-compressed with mipmaps.


`assets/shaders/bridge_pbr.gdshader` is our own procedural concrete, chevron, granite and paver shader (no image files).
`assets/shaders/temple_pbr.gdshader` is our own procedural painted-stucco, whitewash, carved-wood and brass shader.

**Sathyam flyover signs** — `textures/sathyam_signs.png`, drawn by `tools/art/make_sathyam_art.py` (invented names, Tamil first, no photographs). Used by `scripts/world/SathyamKit.gd`.

**Royapettah flyover signs** (`textures/royapettah_signs.png`): made by `tools/art/make_royapettah_art.py` from invented names (Tamil first, English second). Own art, no photographs.

**Alwarpet flyover signs** (`textures/alwarpet_signs.png`): made by `tools/art/make_alwarpet_art.py` from invented names (Tamil first, English second). Own art, no photographs.

**Music Academy flyover signs** (`textures/music_signs.png`): made by `tools/art/make_music_art.py` from invented names (Tamil first, English second). Own art, no photographs.

`textures/thiruvika_signs.png`: boards for Royapettah High Road and its Metro works (invented names, Tamil first), made by `tools/art/make_thiruvika_art.py`.

**G. K. Moopanar flyover art** (`textures/moopanar_signs.png`, `textures/moopanar_mural.png`): made by `tools/art/make_moopanar_art.py` from invented names (Tamil first, English second) and our own mountain, wave and flower paintings. No photographs.

## Marina stretch (Kamarajar Salai)

| File | Used by | Source | Licence |
|---|---|---|---|
| `models/landmarks/marina_vivekananda_house.glb`, `marina_presidency_clock_tower.glb`, `marina_winged_horse.glb`, `marina_triumph_of_labour.glb`, `marina_presidency_college.glb` (+ `_colour.jpg`) | `LandmarkModels` via `data/world/landmark_models.json` | Tripo, generated by the owner's account; sources in `assets_src/models/`, sized by `tools/art/make_marina.py` | Owner's |
| `models/landmarks/marina_anna_arch.glb`, `marina_columns.glb`, `marina_labour_plinth.glb`, `marina_road_arch.glb`, `marina_*_fence.glb`, `marina_pwd_wall.glb`, `marina_pool.glb`, `marina_memorial_wall.glb`, `marina_vivekananda_board.glb`, `marina_lamps_NN.glb`, `marina_rail_*`, `marina_metro_NN.glb`, `marina_iron_NN.glb`, `marina_white_NN.glb`, `marina_memorial_{front,walk,kalaignar}.glb` | same | `tools/art/make_marina.py` (built in code) | Project |

## Chepauk, statues and city landmarks (2 Jan 2027)

| File | Used by | Source | Licence |
|---|---|---|---|
| `models/landmarks/chepauk_stadium*.glb`, `walajah_mosque*.glb`, `amir_mahal_*.glb` | `LandmarkModels` via `data/world/landmark_models.json` | `tools/art/make_chepauk.py` (built in code) | Project |
| `models/landmarks/statue_*.glb` (figures) and `statue_gemini_horse.glb` | same | Tripo, generated by the owner's account; sources in `assets_src/models/`, placed by `tools/art/make_statues.py` (pedestals `statue_*_base.glb` are built in code) | Owner's |
| `models/landmarks/icon_valluvar_kottam_chariot.glb`, `icon_thousand_lights_mosque.glb`, `icon_ramakrishna_temple.glb`, `icon_rajaji_hall.glb`, `icon_st_george_cathedral.glb` | same | Tripo, generated by the owner's account; sources in `assets_src/models/`, sized by `tools/art/make_icons.py` | Owner's |
| `models/landmarks/icon_*_board.glb`, `icon_*_garden.glb`, `icon_namma_chennai.glb` | same | `tools/art/make_icons.py` (built in code) | Project |
| `models/landmarks/city_*.glb` | same | `tools/art/make_city.py` (built in code; no photos or map imagery used) | Project |
