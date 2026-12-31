# Story quests: voiced cutscenes, searching and talking in the world

Owner request (Nov 2026): side quests were "all button clicks". In Red Kite the game said "look
around for a boy" and a button finished the step without the boy ever being there. Make side quests
play in the world like RDR2: forced cutscenes with the camera inside the auto, real people and
things to find, and voiced dialogue that stays in sync with the scenes.

"The Little Red Kite" (`sq_007`, content version 3) was the first quest built this way;
"Paati Knows the Way" (`sq_004`, content version 3) is the second, and the first with a rider.
"The Wedding Gold" (`sq_001`, content version 4) is the third (Nov 27 owner report: "zero dialogues, the
cut scenes are very fast, no NPCs talking"). "Margazhi Missing Beat" (`sq_003`, content version 3) is the
fourth, the second with a rider. "Filter Coffee, No Spill" (`sq_002`, content version 3) is the fifth, with no
rider: the shopkeepers walk up to the driver's window.

## How a story quest is built

| Piece | File | What it does |
|---|---|---|
| Stage kinds | `data/missions/MissionStage.gd` | `cutscene` (plays a scene, controls locked), `ask` (stop beside a person: they talk, no button), `spot` (a search: find the thing on screen and tap it), plus `next_id` (jump forward) |
| Story data | `data/missions/QuestStoryData.gd`, `data/missions/stories/sq_007_story.tres` | Cast, props, cutscene beats, lines said while driving, speakers |
| Content builders | `tools/quests/build_sq07_story.py`, `build_sq04_story.py` (+ `story_tres.py`, the shared writer) | Write `sq_NNN.tres` and its story from Python (positions are real spots read off `data/world`) |
| Director | `scripts/missions/MissionDirector.gd` | Still owns all progress; checks every "found it" and "scene done" |
| Player | `scripts/missions/QuestStory.gd` (+ `QuestActor.gd`, `KiteProp.gd`) | Camera, letterbox, subtitles, voices, people, props, taps |
| Rider | `scripts/missions/QuestRider.gd` | The quest's own passenger (`MissionDef.rider_model`): `story_out` / `story_walk` / `story_in` / `story_show` for scenes |
| Voices | `assets/audio/voice/sq0N/<line>_<en/ta>.ogg` | Made by Actions -> Generate quest voices (`docs/voice/README.md`) |
| Subtitles | `translations/ui.csv` `VO_<LINE>`, `VO_SPK_*` | English and Tamil |

## Rules

* **No button ever moves a story forward.** A stage ends because something happened in the world:
  the auto stopped beside someone, the player tapped the thing they were looking for, a scene ended.
* **The director decides.** `QuestStory` only reports `mission_spot_requested` (the tap hit the
  thing) and `mission_cutscene_finished`. `MissionDirector.spot()` checks the auto really is
  within `spot_range_m` and at or below `spot_max_kmh`.
* **A tap counts only if you could see it**: in front of the camera, close enough on screen, in
  range, slow enough and not behind a building, car or tree trunk (physics ray). Tapping a
  look-alike (`decoy_for`) gets the "not that one" line; tapping empty sky does nothing.
  Taps above the top HUD row or over the controls (`TAP_TOP_FRAC`, `TAP_BOTTOM_FRAC`) are ignored.
* **Searches are circles, not pins.** GPS leads to the circle (`target`, `radius_m`) and goes quiet
  inside it; after `shrink_after_s` the circle closes in on the thing but never centres on it.
  The mini-map draws it in the pin batch (no extra draw call).
* **Cutscenes lock the controls**: the auto is frozen, `ui_modal_changed` hides the HUDs, the story
  camera takes over, and everything comes back when the scene chain ends, is skipped, or the quest
  ends any other way. A held last beat (`"hold": true`) keeps the scene open for the next
  dialogue stage and shows its choices in the letterbox.
* **Dialogue is timed from the voice files**, not the audio driver: a beat lasts at least its line,
  lines never overlap, and lines while driving queue one after another. Subtitles show the speaker.
* **Camera marks are relative to the auto** (`[right, up, forward]`, kerb side is left) or framed on
  a person or prop (`{"from": "role:karthik", "dist", "up", "side"}`), so a scene plays wherever the
  player stopped. Every camera position is checked: never inside a building, never behind a parked
  car, bus or tree trunk; otherwise the shot is mirrored, moved closer or lifted.
* **People who are not needed walk off** and are freed once the player is 70 m away; nobody pops
  out of existence in view.
* **Sarees never sit**, so Lakshmi rides along as a voice from the back seat (she climbs in and out
  in the scenes). There is no child model yet: Karthik and the beach kids are the street-people
  models scaled down and repainted (`PaintSwap`). A proper boy model is a later art task.

## The Little Red Kite

1. **Intro** (cutscene, driver's eye): a red kite swoops across the windscreen, Lakshmi runs up:
   her son Karthik chased it. She gets in.
2. **Ask** the tea stall man on Santhome High Road (stop beside him). A flower seller on the way gives
   a wrong lead if you stop by her.
3. **Search** near Santhome Church for the kite: it is caught on the EB wire over Sullivan Street.
   A blue kite on Rosary Church Road is the wrong one. Tap the red kite.
4. **Children** run up: big boys cut his string; he ran to the beach.
5. **Search** the sand off Foreshore Estate Link: six children, some flying kites. Karthik is the
   only blue shirt without a kite. Tap him.
6. **Reunion**, then the choice in the letterbox: "The kite's gone, let's go home" or "I know where
   your kite is!"
7. Kite branch: **park right under the kite**; Karthik climbs on the roof and takes it.
8. **Ride home gently** (comfort bar; Lakshmi shouts if you brake hard or crash; Karthik giggles over
   speed breakers).
9. **Home**: take the fare (Rs 220) or refuse it (+40 XP respect).

Tests: `tests/run_story_quest_tests.tscn` plays the whole quest with the real auto, rig, director and
story player (both branches, skip, abandon, taps from too far / too fast / on decoys, voices and
subtitles in both languages). `tests/shot_story.tscn` renders every scene in the city (dev only).

## Riders in a story (`"rider"` beats)

A quest with `MissionDef.rider_model` has its passenger in the auto (QuestRider). A beat can move her:
`"rider": {"out": mark, "face": look}` (she climbs out on the kerb side and walks to the mark),
`{"walk": mark}`, `{"in": true}` (back to the door and in), `{"show": false}`, and `"now": true` for a
cut. `"wait": "rider"` waits until she has stopped walking or climbing; looks and eyes take `"rider"`.

* While a scene has her out (`QuestRider.story_hold`) she doesn't walk back to the auto by herself; when
  the scene ends or is skipped she follows the fare rules again (stopped within 9 m: she gets in).
  Skip applies every remaining rider beat at once, so she ends up wherever the scene would leave her.
* Her stops still only count while she is aboard (`MissionDirector.rider_missing()`), so a scene that
  lets her out must put her back in (`"in"`) before the next drive.
* Frame a seated rider with `{"from": "rider", "dist": 2.9, "side": -1.1}` (lens ahead on the kerb
  side, past the driver). Once she stands beside the auto, use marks relative to the auto: framed
  "from" her, a positive `dist` points through the auto and puts the lens inside the canopy.
* At the flower stall the shop front (QuestPlaces) has no collider and fills the kerb: keep cameras
  on the road there. Shop fronts and tree canopies are not in any camera check.

## Paati Knows the Way

1. **Intro** (cutscene): Kamakshi Paati gets up from her thinnai and comes to the auto. She came from
   Kumbakonam yesterday, went to the temple and can't find her granddaughter Meena's new house. No phone,
   no address: only the jasmine stall she remembers. She gets in after "hop in, Paati".
2. **Ask** Valli at her flower stall on Venkatesa Agraharam Road (stop beside her). A watchman on the way
   jokes that there are a hundred new flats on this road.
3. **Valli remembers** her (and her forgotten change) and comes over to the auto. Paati asked about the
   temple tank and the market: the choice in the letterbox. The market gets "no bag in my hand, it was
   the tank".
4. **Ask** the old sundal seller on South Mada Street by the Kapaleeshwarar tank: a girl in a pink
   churidar was asking everyone for her Paati and went toward the temple.
5. **Search** East Tank Square Street: Meena is the only pink churidar in the city (the street's
   green churidar, a girl in a pink pavadai, an office coat and a violet saree are look-alikes). Tap
   her. Meena is her own model, `assets/models/people/quest/meena.glb` (`tools/assets/make_meena.py`
   bakes the churidar pink into her own texture): a PaintSwap repaint can silently fail in the city
   (see AGENTS.md), and the stock churidar walks every street, so a search target must never be one.
6. **Reunion**: Paati gets out; Meena cries and scolds; "the temple hasn't changed, only the roads have";
   their house is two minutes away. Both get in.
7. **Ride home gently** (comfort bar) to the green gate on RK Mutt Road corner.
8. **Home**: take the fare (Rs 180) or refuse it (+40 XP); Paati gives you Kumbakonam athirasam either way.

Tests: `tests/run_story_quest_tests.tscn` plays it too (both choices, skips, the rider out and in).
`SHOT_QUEST=sq_004` in `tests/shot_story.tscn` renders its scenes.

## The Wedding Gold

`tools/quests/build_sq01_story.py` holds every line once and writes the mission, the story, the voice
script and the subtitles. No rider: the people are at the places.

1. **Ask** Sundaram, the organiser, at the wedding hall on Ponnambalam Vathiyar Street (stop beside him).
2. **The hall** (cutscene, ~13 lines): he walks up to the auto; Kavya (the bride's cousin, Kanchi silk
   saree) runs up from ahead and Revathi (violet saree) walks up from behind; all three stand in a row on
   the kerb facing the auto. Kavya knows what is in the pouch (a mango-design chain, two thin bangles);
   Revathi can't say. The receipt has a blue lotus stamp from M.R. Flowers on East Tank Square Street.
3. **Ask** Muthu at M.R. Flowers (the driver mutters lines on the way).
4. **The stall** (cutscene, ~9 lines): Kamala amma bought the blue-lotus pouch for her niece Kavya; and a
   lady in a violet saree left a red pouch on his counter this morning. He hands it over.
5. **Back at the hall**: both women wait at the gate; the verdict scene ends held on all three, and the
   choice (Kavya / Revathi) shows in the letterbox.
6. **Ending**: Kavya gets her gold and Revathi her forgotten red pouch, and Sundaram invites you to the
   feast (Rs 155); or Revathi opens it, finds a mango chain that isn't hers, and Sundaram tells you to trust
   what you found out (Rs 45).

Places (Nov 28): the hall is on the EAST side of Ponnambalam Vathiyar Street, facing the temple wall
across the street, and M.R. Flowers is a flower cart on the east kerb of East Tank Square Street just
south of the temple corner. Both used to stand where the Kapaleeshwarar compound is now;
`tools/quests/audit_quest_map.py` checks every quest against the map.

Voices: `docs/voice/SQ01_Wedding_Gold_Voice_Script.md` (Sundaram, Kavya, Revathi and Muthu have their own
Parler voices in `tools/voice/cast.json`). `SHOT_QUEST=sq_001` in `tests/shot_story.tscn` renders it.

## Margazhi Missing Beat

`tools/quests/build_sq03_story.py` holds every line once (46 lines) and writes the mission, the story, the
voice script `docs/voice/SQ03_Margazhi_Voice_Script.md` and the subtitles. Sankaran rides in the back
(QuestRider, `quest/musician.glb`).

1. **Intro** (cutscene): Sankaran, a mridangam player, stops the auto: his concert at the sabha is in an
   hour and his mridangam is still at Ganesan's music shop (new straps). "A freshly tuned mridangam is like a
   newborn baby: no bumps." He gets in.
2. **Ask** Ganesan at the music shop (stop beside him). He brings the drum to the auto, warns "under thirty",
   and passes on the sabha secretary's message: artists and instruments go in by the **back gate**.
3. **Drive to the hall** (timed 200 s, capped at 32 km/h, quality "instrument": every knock costs the drum,
   below 15 the quest fails). Sankaran hums, and cries out at every bump.
4. **The front gate** (cutscene): a queue of rasikas and a flustered volunteer: "which way is the
   mridangam going?" Sankaran asks whether you remember what Ganesan said: the choice in the letterbox.
   Front gate: the volunteer sends you round. Back gate: "good memory, thambi".
5. **Ask** Lalitha, the sabha secretary, at the back gate (the drum must still be safe).
6. **Backstage**: Sankaran gets out, tests the drum ("tham! tha dhi!"), Lalitha offers you an empty chair:
   take the fare (Rs 155) or stay for the concert (+45 XP).

The musician's rig is bound in a T-pose (the other riders' bind poses hang the arms down), so a standing
rider whose hands sit level with the shoulders gets the upper arms turned down (`QuestRider._lower_t_pose_arms`).
Tests: `run_story_quest_tests` plays it (wrong gate, back gate, staying); `SHOT_QUEST=sq_003` in
`tests/shot_story.tscn` renders it.

## Filter Coffee, No Spill

Owner request (Nov 28): "the script must be interesting and funny and witty … finalise the NPC characters,
unique only for this quest … the shops must be easily identifiable with the name board and look realistic".
`tools/quests/build_sq02_story.py` holds every line once (40 lines) and writes the mission, the story, the
voice script `docs/voice/SQ02_Filter_Coffee_Voice_Script.md` and the subtitles. No rider: the coffee rides in
the auto and the driver talks to it.

The cast (new voices in `tools/voice/cast.json`):

| Who | Model | Wears (QuestWear) | Shop (QuestPlaceKit kind) |
|---|---|---|---|
| Kaapi Kannan, coffee master, theatrical | `old_man_veshti` | brass davara-tumbler | Kannan Degree Coffee (`coffee_bar`) at the Luz junction |
| Selvam, tailor in wedding season | `young_man` | measuring tape, pencil behind the ear | Selvam Tailors (`tailors`) |
| Mohana Teacher, retired Tamil teacher who sells no books | `woman_saree_violet` | spectacles, jasmine, a book | Mohana Book House (`bookhouse`) |
| Murugan, tea master with a secret | `man_casual` | towel on the shoulder, steel glass | Murugan Tea Stall (`tea_kadai`, board says NO COFFEE) |

1. **Intro** (cutscene): Kannan waves the auto over at his coffee bar, walks to the driver's window and
   briefs: three coffees, "brake hard, the foam dies … spill it, and I die". The tea stall orders coffee?
   "Ask no questions. Him last, always." Holds on the choice: Selvam Tailors or Mohana Book House first.
2. **Three timed drives** (190 / 210 / 210 s, quality "coffee", below 20 fails; the old skill rules). The
   driver talks to the coffee and yelps at bumps and hard braking.
3. **The tailor**: the wedding is tomorrow and the groom put on five kilos of engagement sweets.
   **The book house**: Mohana corrects "heavy-ah", and none of her books are for sale ("so people come and
   talk to me"). The first-shop choice decides which scene plays at which stop (`if_choice` on "order").
4. **The tea stall**: "Who ordered coffee at MY tea stall?", then a whisper: tea is his job, coffee his
   weakness, one tumbler a day behind the boiler. Choice: keep his secret (+30 XP, free tea for life) or
   tease him in front of the street (+Rs 20, "not for the coffee, for your acting").

Engine pieces added for it: cast entries take `"wear"` (QuestWear items fixed to the rig with a
BoneAttachment3D each, placed where they sit in the idle clip; a few draw calls, only for story people);
the mark `"beside:<role>"` is the driver's window on that person's side of the auto, so a shopkeeper walks
up from their own side wherever the player stopped; a `{"from": "role:x", …}` eye takes `"ahead": true` to
put its sideways step towards the auto's nose on either side. Shots of someone at the window frame from
ahead on THEIR side (`close`, `two_shot`, `walking` in the builder): a fixed front-right camera hid
them behind the auto whenever they came from the left. The four shops are lit, furnished QuestPlaceKit
fronts with painted bilingual boards from one atlas (`tools/art/make_quest_signs.py` →
`assets/textures/quest_signs.png`, `QuestPlaces.SIGN_ROWS`; those places take no Label3D name slot).
Tests: `run_story_quest_tests` plays it both ways round and both endings; `run_twelve_quest_tests` keeps
the spill / resume / retry rules; `SHOT_QUEST=sq_002` (SHOT_CHOICE, SHOT_SECRET) in `tests/shot_story.tscn`
renders it, and `PLACE_KEY=SQ02_P_COFFEE` (…_TAILOR, _BOOKS, _TEA) in `tests/shot_places.tscn` renders a shop.

## Room for an Ambulance

Owner request (Nov 28): more side quests with cutscenes and dialogue, in the order Room for an Ambulance,
The Monsoon Supply Run, A Mirror Through Mount Road, Three Clues to Madras, Narrow-Lane Promise, Rain Before
Pack-Up. `tools/quests/build_sq16_story.py` holds every line once (44 lines) and writes the mission, the
story, `docs/voice/SQ16_Ambulance_Voice_Script.md` and the subtitles. The shots and the ui.csv / voice-script
writers are shared in `tools/quests/story_common.py` (new builders use it; sq_002 still carries its own copy).
No rider. The drive is the old one: three `yield` stages (indicator, then stop on the marker; the pooled
ambulance from `MissionDirector`), 170 Rs + 20 XP.

| Who | Model | Wears (QuestWear) | Where |
|---|---|---|---|
| Constable Pandian, 22 years with a whistle that has stopped nothing | `police/officer_cap` | whistle | the start, Royapettah High Road |
| Kanagu akka, vegetable seller | `woman_saree_maroon` | basket, jasmine | stop 1, Westcott Road |
| Sundar, retired ambulance driver now in an auto | `old_man_veshti` | towel, spectacles | stop 2, Peters Road |
| Sister Kavitha, the nurse | `woman_coat` | stethoscope, clipboard | stop 3, the hospital gate |

1. **Intro**: Pandian waves the auto over and makes the driver his "second constable": indicator on, kerb,
   marker. "In Chennai the indicator is a decoration, like the garland on a new auto." Holds on one choice
   ("I'll make way") so the job card shows first.
2. **Stop 1**: brinjals in the gutter, "thirty vehicles and only you used an indicator". **Stop 2**: Sundar,
   "we never cut through, you open the road, the siren only asks". **Stop 3**: mother and baby are fine, and
   the family named the boy after what the driver did: Indicator Kumar.
3. Each person has their own cutscene stage after its `yield` stage (`scene_a` / `scene_b` / `scene_c`), so a
   person is in the cast only for their `yield` + scene stages.

Tests: `run_story_quest_tests` `_ambulance_playthrough`; `run_six_quest_tests` keeps the yield rules;
`SHOT_QUEST=sq_016` in `tests/shot_story.tscn`.

## The Monsoon Supply Run

`tools/quests/build_sq17_story.py` (39 lines, `docs/voice/SQ17_Monsoon_Voice_Script.md`). Rain quest
(`scenario_weather = "rain"`): the bundles lose quality in the wet, the flooded junction fails the run,
the shelter takes two bundles and the desk one in the order the player picks. 205 Rs + 20 XP. The cargo
stages keep every old field (`story_tres.ORDER` now also writes `cargo_delta`, `cargo_delta_options`,
`weather_loss_per_s`, `avoid_center`, `avoid_radius_m`, `action_key`).

| Who | Model | Wears (QuestWear) | Where |
|---|---|---|---|
| Vasanthi Madam, relief store coordinator | `woman_saree_kanchi` | spectacles, clipboard | the relief store |
| Rafiq, volunteer who shouts from inside | `young_man` | steel glass | the relief store |
| Jeyaraj, flood watchman (measures in his own knees) | `old_man_veshti` | umbrella held open over his head, towel | the flood sign |
| Maragatham Paati, runs the shelter (one rule: a share each, nobody gets two) | `woman_saree_green` | steel glass, jasmine | the shelter |
| Pooja, relief desk ("signing makes you a volunteer") | `girl_churidar` | pencil behind the ear, clipboard | the relief desk |

Flow: intro scene, **load** (stop-and-do, not a scene), **read the sign** (stop-and-do) → the watchman's scene,
held on the order choice, two timed deliveries each followed by the matching scene (`first_drop` /
`second_drop`, `if_choice` on "order"), then a closing line over the second scene.
Tests: `run_story_quest_tests` `_monsoon_playthrough` (both orders); `run_twenty_four_quest_tests` keeps the
cargo rules; `SHOT_QUEST=sq_017` (SHOT_CHOICE) in `tests/shot_story.tscn`.
New QuestWear items: `whistle`, `stethoscope`, `basket`, `umbrella`, `clipboard`.

**Flood (Nov 28, owner: "it is raining but it does not look like a serious situation").** The quest
floods the streets round its places while it runs: `MissionDef.scenario_flood` names a grid written by
`tools/quests/build_flood.py` (called from the SQ17 builder: `FLOOD_AREAS` circles, `FLOOD_BASINS`) into
`data/missions/floods/sq_017.json` (exported: `include_filter` has `data/missions/floods/*`). Water stands
only on the real drawn roads, junctions and footpaths (chunk `surf` triangles rasterised at 0.5 m), fades
out at the kerbs and at the ragged outer edge, ~0.07-0.15 m deep, and 0.42 m+ in the junction the quest
says to avoid (past the auto's 0.28 m stall depth). `scripts/world/QuestFlood.gd` (in `main_chennai.tscn`)
draws it as ONE mesh (`shaders/flood_water.gdshader`: muddy, rain rings, silver sky sheen at grazing
angles, foam at the edges; one cell lookup per ring layer for budget phones) and sends the depth under
the auto on `SignalBus.water_depth_changed`, so the auto's water drag (still ~30 km/h in 0.12 m), stall
rules and spray apply. `MissionDirector` asks for it in `_claim` and clears it in `_finish`
(`SignalBus.quest_flood_requested`). Spray: three wheel emitters and a two-sided bow wave from the front
wheel in water ≥ 0.08 m (CPU particles, `shaders/water_spray.gdshader`), harder with depth and speed.
`SHOT_QUEST=sq_017 SHOT_ONLY=r06_flood` drives through it and films the chase view, the kerb, the junction.

People (same day, owner: "the umbrella is in the wrong position … white projections on the shoulder"):
the umbrella is `"hold": "overhead"`: QuestActor stands it over the head at a grip in front of the right
shoulder and `HoldPose` (SkeletonModifier3D, two-bone reach) keeps the hand on the shaft in every clip.
The towel is a soft drape over the shoulder that follows `Spine1` (the shoulder bone swings 50-60° in the
talk clips; every chest bone rolls 20-40°, so nothing may stand off the body). Pooja's towel became a
clipboard. `tests/shot_wear.tscn` (`SHOT_WEAR="model:item,item;…"`, `SHOT_SPAN`, `SHOT_AIM_Y`) renders a
person with their items in idle and talk from four sides.

## The street during a scene

Street life does not stop for a cutscene (Nov 28): people keep walking and traffic keeps moving,
but the scene gets room, the way open-world games clear an area round a mission scene. No new
traffic drives into ~45 m round the auto, cars there that the camera can't see are moved
elsewhere, nobody honks over the dialogue, and passers-by turn back before they walk into the
cast or the camera. Traffic drives round the parked auto instead of queueing behind it (on every
road, not only in quests). When the scene ends the bubble fades over a few seconds. Every 0.25 s
the camera checks its shot again: if a vehicle, a wall or the hero auto comes between the lens and
anyone in the frame, it cuts to a clear angle.

