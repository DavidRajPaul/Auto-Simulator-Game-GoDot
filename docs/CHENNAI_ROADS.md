# Road surface (1.1)

One material (`shaders/street_surface.gdshader`), one draw call per chunk, two texture lookups
per pixel (one on the Low preset). No new textures, meshes, nodes or triangles.

## Conditions
Each road vertex carries a condition 0..1 in `UV.y`: the streamer's world noise, multiplied by
the road class (`RoadIndex.CLASS_CARE`: primary 0.62, secondary 0.78, tertiary 0.9). The factor is
never above 1, so no road gains potholes; arterials lose most of theirs.

| condition | look |
|---|---|
| below 0.30 | fresh: charcoal, crisp paint, paving joints every 38 m, no patches |
| 0.30 to 0.72 | worn: sun-bleached, polished wheel paths, faded paint, repair patches, cable trenches, cracks, kerb dust |
| above 0.72 | damaged: potholes with broken rims, crazed and stripped areas, square mends, loose stone, muddy water after rain |

## Road-following detail
`UV2` = (metres along, lanes from the centre line), `COLOR.a` = half the lane count / 8, from the
nearest road graph segment per triangle. Junctions and odd shapes get 0 and draw without it.

## Potholes and the physics
`RoadWear.pothole_depth` reads the condition through `RoadWearGrid` (2 m raster of the drawn,
interpolated values), so holes are felt where they are painted. Maximum depth stays 5 cm.
Change the noise and thresholds in the shader and in `RoadWear.gd` together.

## Wet road
Darkens first, then a broken gloss (smoother in wheel paths and hollows), puddles in holes, and a
grazing-angle sky sheen (`sheen_colour`, set by the streamer). No planar reflections here.

## Low preset
One lookup, condition colours, lane detail and potholes; no macro variation, cracks, bump or sheen.

## Captures and timings
`tests/shot_road.tscn` (env vars at the top of `tests/shot_road.gd`): five streets, eight weathers,
three cameras, fixed seed, traffic hidden. `ROAD_BENCH=N` prints frame timings for that view.

## Limits
- Mobile performance is UNVERIFIED: measure on a Moto G40 and a OnePlus Pad.
- The wheels do not reproduce the shader's small texture nudge on a pothole edge.
- Markings are the existing ones; none are added.
