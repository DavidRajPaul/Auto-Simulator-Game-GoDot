# Cinematic effects (1.1, optional)

Both are **off by default**, appear in Settings only on the High preset, and are independent of
each other. Builds on the road surface work (`docs/CHENNAI_ROADS.md`).

| effect | switch | runs when | cost while running | cost when off |
|---|---|---|---|---|
| Wet road reflections | `fx_reflections` | road wet, not top-down | a second render of the city, 384 px wide, 8 a second, plus one texture read per wet road pixel | none: no viewport, original shader |
| Sun rays | `fx_light_shafts` | low sun ahead, not under closed cloud | one screen copy and 10 reads per pixel around the sun | none: nothing is drawn |

## Reflections (`RoadReflection.gd`)
One mirrored camera in a small viewport, reprojected in the road shader so it stays anchored in
turns. Roads and the ground plane are on render layer 19, which the mirror skips, so nothing below
the road leaks in and the road never reflects itself. There is no oblique clipping: geometry below
road height on other layers could still appear. Puddles mirror sharply; asphalt breaks the picture
up. Past 55 m, or outside the captured frame, the analytic sky sheen remains. The shader is a
second build of `street_surface.gdshader` with `ROAD_REFLECTIONS` defined, compiled when first
switched on (expect one hitch then). The road is treated as one flat plane.

PR #182 (water) has its own optional mirror camera. If both are merged and both switched on, the
city is drawn a third time; they should then share one reflection budget (not done here).

**Draw budget.** The mirror adds 55 to 65 draw calls (about 19 are its shadow pass, which Godot
cannot switch off per camera). It only runs while main view + mirror + HUD fit in 150, and fades
to the ordinary wet road otherwise. The busiest views in the perf probe (about 110 draws) leave no
room, so there reflections are off; quieter streets show them.

**How visible.** In fixed captures after rain the reflections are clear on Kamarajar Salai and on
the broken lane, faint on Anna Salai and in Mylapore (matte asphalt mirroring mostly sky), and off
at the Luz junction (over budget). The strength is one line in `street_surface.gdshader`.

## Sun rays (`SunShafts.gd`, `sun_shafts.gdshader`)
From each pixel near the sun, step toward it and collect bright sky. Leaves and buildings are dark
against that sky, so they cut the shafts; there are none at night, near noon, in heavy rain or
facing away. A bright white surface close to the sun can also glow faintly. The Compatibility
renderer's screen copy is display-encoded, so the shader squares it there. The effect is subtle.

## Motion blur: not built
A correct 1-3 px blur needs per-pixel motion or depth, which the Mobile and Compatibility
renderers only give through another full-screen copy, and at that size it is barely visible.
A blur without it would smear the auto, people and signs, so it is left out.

## Device validation
Performance on Moto G40 and OnePlus Pad is UNVERIFIED. Try each switch alone, on a dry and a rainy
drive, watching `perf_overlay`. Captures: `tests/shot_road.tscn` with `ROAD_GFX=2 ROAD_FX=...`.
