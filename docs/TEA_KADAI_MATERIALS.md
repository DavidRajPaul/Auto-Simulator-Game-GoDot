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


## Follow-up after independent audit (a0af44d9)
- Mugs retain their original body profile. The handle is a single continuous, rounded
  welded rod (4.8 mm diameter), with a shorter 87 mm centre offset (previously 95 mm).
  The private grip curl was recalibrated, not rescaled. The mugs still derive their pose
  from the solved hand. Tests check the full two-way cycle at 60 Hz, including the
  entire handle centreline and joins (not just the vertical segment).
- Tube-light bounce uses shift time, shares existing materials, retains multiplied
  albedo on the master, and adds no lights or surfaces. The measured wall region and
  the two baked linear livery hues restrict booth grain and bounce. This is a conservative
  mask, not a semantic material ID: the source GLB is one painted primitive, so verify
  all four liveries visually before approving. The timber counter planks retain their grain.
- Shaped hand mesh remains at the source base triangle count (9286 / 9298 / 9237 for
  the three masters). Import LOD effectiveness and GPU time cannot be measured in the
  available headless environment, so LODs have deliberately not been modified.
- Isolated Godot 4.8 headless run with audited GLBs: baseline 201/0, candidate 217/0.
  All three sampled full-handle vertex penetrations 0.00 mm (not an exhaustive triangle
  intersection proof), mug 0.0 mm, handle gap 1.2–1.6 mm, wrap 323–332 degrees,
  drift 0.00 mm, wrist 21–27 degrees. Motion 22.7 mm / 6.5 degrees per frame.
  The full Godot 4.5.1 project, renderer and physical Android remain separate gates.
- PR-only Tea visual evidence job captures the audited and candidate shop scenes and
  the same in-city stall at noon, sunset and night through Godot under Xvfb. Inspect the
  artifact rather than assuming visual success from headless checks. The job does not
  publish or modify release settings. Remove its branch-specific gate/job once review
  evidence is collected if no longer needed.
