# Tea kadai: furnishing, tea master and materials

## What is in the scene
- Every `tea_stall` in `city_props.json` gets its counter and jars (two meshes, shared per livery) from
  `TeaService.register`, called once from `WorldChunkStreamer._build_city_props`. The stalls are built
  once for the whole map, not per chunk. Visibility ranges: counter 70 m, jars 34 m.
- One tea master (3 models), two mugs, one stream and one steam plume are pooled and move to the
  nearest stall (45 m in, 52 m out, 10 m switching margin). His pour runs on a world clock, so it
  does not restart when he reappears.
- The four boards use generic Tamil names (no locality or business names).

## Grip
The pedestrian rigs have no finger bones. `TeaGrip.shape` makes a private copy of each tea master's
body mesh with the fingers curled round a vertical handle bar; only hand-weighted vertices move, and
the shared pedestrian meshes are untouched. The mug is placed from the solved hand every pose, so the
two cannot drift apart. The rebuilt mesh has no import LODs.

## Materials
One 128 px field (`tools/assets/bake_tea_materials.py`) drives `TeaMetal.gdshader` (timber, plastic,
steel, copper, biscuit, lamp; picked by vertex alpha). The city has no sky reflections, so metal fakes
them as a tint on ALBEDO. Added emission is kept tiny or multiplied by the surface colour: a flat
addition rendered the tea master as a glowing white figure. No lights, physics or screen reads.

## Checks
`tests/run_tea_service_tests.tscn` (in CI) measures the deformed hand against the mug and handle, grip
drift, wrist bend, frame-to-frame motion, stream endpoints, activation, pooling and ground alignment.
`tests/shot_tea.tscn` renders stills and a pour cycle (run under xvfb, not headless).
Frame time on real phones and tablets has not been measured.
