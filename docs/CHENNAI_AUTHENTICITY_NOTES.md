# Making it look like Chennai: notes and follow-ups (31 Dec 2026)

## Tester feedback
- "It plays like an auto simulator but does not look even 40% like Chennai." Street names are
  right; the places are not yet recognisable.
- Lighting should look more like a film (they named GTA 6 and Red Dead Redemption 2).
- There were no birds they noticed.

## Parthasarathy Temple (done, first pass)
- Exterior only: compound wall, two gopurams, vimana tops, mandapam, temple car. No interior.
- Built on the real OSM outline (about 147 m long). Nine generated filler buildings removed.
- Gopurams: one Tripo model (31 Dec), east at full size (19 m) and west at 0.7, each door facing its
  street (`tools/art/process_gopuram.py`). The back of the model has no door; it faces into the compound.
- Left out: the shop row in front of the west gopuram (the road leaves no room), the green metal
  shed and the pandal frame on the street side.
- About 9 m2 of the compound overlaps the footpath at the east end.
- Regenerate: `tools/art/make_landmarks.py` (builder `temple_parthasarathy.py`), then
  `tools/osm/clear_landmark_sites.py`, then `tools/quests/audit_quest_map.py`.

## Temple area: side quests to verify later
No side quest anchor is within 700 m, and `audit_quest_map.py` reports 0 problems. Still to
drive on a phone:
- `sq_014` (Triplicane School), about 730 m from the temple.
- `sq_015` (Chepauk Bus Stop, about 820 m) and `sq_012` (Chepauk, about 950 m).
- "Follow That Auto!" (planned in MISSIONS_PLAN.md) runs through Triplicane: plan its route with
  the temple's new walls in mind.

## Other follow-up
- Kapaleeshwarar temple collision reaches about 1.8 m into East Tank Square Street
  (Agurchand about 0.5 m, Gove about 0.1 m). Not fixed.

## Birds (`scripts/world/BirdFlock.gd`)
House crow, rock pigeon, common myna, rose-ringed parakeet, black kite, brahminy kite, cattle
egret. Speeds and wingbeat rates are field-guide approximations, not measurements. Check on a
phone: size at a distance, how often they take off, whether parapet and tree perches look right.

## Lighting plan (not started)
The game already has ACES tonemapping, a time-of-day sky, colour grade and soft glow. Proposed,
one step at a time, each with before/after shots and a perf probe on a phone:
1. Stronger sun against cooler, lighter shade. Shaded walls read almost black-brown now
   (temple south wall), while sunlit ground washes out.
2. Film-style colour grade per time of day (warm highlights, teal-leaning shadows) using a
   small LUT in `Environment.adjustment_color_correction`.
3. Grounding: baked darkening where walls, vehicles and people meet the ground (vertex colour
   and blob shadows; no screen-space AO on mobile).
4. Longer sun shadows than the current 40 m, only if the frame time allows.
5. Haze by distance and time of day (humid Chennai mornings, orange evenings).
Check both renderers: the Mobile renderer on phones and GL Compatibility.

## Street fronts round Parthasarathy Temple (31 Dec 2026)
- Road-facing gaps are filled with buildings (`tools/osm/build_frontage.py --flag=5`).
- `scripts/world/StreetFront.gd` adds name boards, cloth awnings, goods, ledges, umbrella stalls and the
  east gate pandal; `shaders/street_cloth.gdshader` moves the cloth with the wind and the auto's wake
  (a shader look, not a cloth solver; other vehicles do not disturb it).
- Shop names are invented (`tools/art/make_street_front.py`), except the few the owner asked for by name
  (below).
- Parked cars and share autos: `tools/osm/place_temple_parking.py` (lanes stay open); extra overhead cables are drawn by StreetFront.
- East gate police barricades and doorstep kolams: same script.
- Render checks must use the Mobile renderer (`--rendering-method mobile`, needs mesa-vulkan-drivers here):
  the Compatibility renderer drew parked vertex-painted cars as flat shapes (fixed in RoadsideParking).

## Real places round the temple and on Triplicane High Road (31 Dec 2026, owner request)
- `tools/art/temple_street.py`: the Athangi Swami Thirumaligai and its neighbours on South Mada Street, the
  16-pillared mandapam, temple car and shed, police outpost, crowd railings and bamboo arch. Modelled by
  hand; Street View was looked at only, nothing kept or traced.
- `tools/osm/place_real_names.py`: real business names (`data/world/real_places.json`). **Before a store
  release, get the owners' permission or change the names in that script and re-run it.** No logos, no
  private people's names.
- Mylapore Mada Streets (`STREETS` in the same script): names from published news and shop listings; positions
  along the street are estimates until the owner corrects them. Do not collect names or positions from
  Google Maps. The nine earlier boards took positions from map viewing: redo them from open data before release.
