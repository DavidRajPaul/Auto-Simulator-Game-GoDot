# Ambient activity engine — foundation (1.1)
 
The world-local `AmbientActivityManager` is a reusable scheduler for visual ambient actors:
tea masters, flower sellers, parotta cooks, mechanics, and other everyday activities. PR #186 merged the unwired foundation. The tea kadai integration makes the first real actor
an opt-in client: one `TeaMasterActor` serving the city-wide baked tea stalls. No new art.
Static shops and existing pedestrians continue operating as before; there is no second tea scheduler.

## Lifecycle

1. A world owner adds one manager (Node3D) during loading, optionally assigns a duplicate
   of `data/ambient/default_budget.tres`, and calls `prepare_pool(kind, factory, capacity, credits)`
   for each activity type. Factory returns a fresh unparented `AmbientActivityActor` root
   with all meshes, rig, animation player and audio prebuilt. Resources/materials are shared
   by the factory where appropriate; no runtime loading. The manager owns and parks each actor.
2. Call `seal()` once before driving. There is no late pool creation. Pool capacity is fixed
   and bounded across all kinds. Every pool must be warm before activation.
3. On main-thread chunk attach, call
   `register_site(id, kind, chunk, world_transform, radius_m, Vector2(open_hour, close_hour))`.
   Use a stable ID derived from world data; the chunk ID is a stable string. Duplicate IDs,
   unknown types, invalid inputs and registry overflow return false; retain the existing static
   representation on failure. Use streamed registration for dynamic chunks; the bounded baked city-prop registry is also supported (186 tea stalls at integration time). Do not register all 63k shop people.
4. Once per frame, host calls `advance(delta, player_position, shift_hour, graphics_tier, camera)`.
   The world owner obtains inputs from the existing SignalBus/GameState, not fragile node paths.
   The scheduler scans at 4 Hz, immediately on first call / graphics tier change, and never
   runs a catch-up burst. It uses a squared 3D distance from player, frustum-sphere culling
   from camera (not raycast/occlusion), and optional hours (default always open; overnight
   windows supported). A null camera means distance-only scheduling.
5. On chunk detach, call `unregister_chunk(chunk)` **before** freeing its scenery; on scene
   shutdown call `clear_sites()` before freeing the manager. Removed active actors return
   immediately to their own type pool. Do not free actor nodes independently.
6. Adapters override `_on_activate()` to set starting/rest pose and resume prebuilt FX; override
   `_on_deactivate()` to stop sound, particles, tweens and animation and clear site-specific state.
   Hooks must be idempotent, main-thread only, and must not mutate the manager. Child processing
   modes must inherit. This is visual-only; no bodies, collision shapes, navigation agents or
   gameplay ownership. Parked actors are hidden and processing-disabled. Teleports reset physics
   interpolation before activation. No per-frame node creation or destruction.

The manager only controls the visual actor, not the site's static geometry. An eventual adapter
must handle a seamless idle/static representation and coordinate with ShopPeople to avoid
duplicate vendors. Activation budget is not a substitute for visual LOD or a measured draw limit.

## Selection and safeguards

- Low / Medium / High start at 1 / 2 / 3 concurrently active actors, with 2 / 4 / 6 weighted
  credits. Credits are provisional units, **not measured draw calls**.
- Nearest eligible candidates first, stable ID breaks ties. Active actors receive a modest
  distance preference plus a 5 m exit-radius margin to reduce swapping.
- The camera test is a sphere against the frustum planes (`view_height`, `view_radius` per pool),
  so a figure whose feet are below the frame still counts. It is **not** occlusion detection.
- At most one new actor starts per pass by default. An outranked actor that is still eligible
  stays until its replacement starts, so movement never drains the street; caps are never
  exceeded, and a lowered tier applies at once.
- `register_site(..., hours, variant)` gives a shop a stable look whichever pooled actor serves
  it. `move_site` follows the streamer's delayed ground snap.
- Calls made from inside an actor hook are refused. An actor freed by someone else is dropped and
  its pool shrinks. Removing the manager from the tree parks everything.
- No process callback is installed. A pass is O(N + active x K) for N registered and K in-range
  sites, with no full sort. Transient arrays are allocated per 4 Hz pass, not per frame.

## Known limits

- A new site starts only once it is in view, one per pass, so a quick turn can show actors
  appearing. Sites need a static idle representation before a visible kind ships.
- Per-kind opt-in policy can override distance hysteresis, switching margin and frustum checks. Optional site anchor and rear plane preserve the tea stall rule. Actual occlusion is not implemented.
- `tests/probe_ambient_scale.tscn` is a synthetic benchmark with empty actors.

## Tests and rollout

```sh
godot --headless --path . --import
timeout 60 godot --headless --path . --fixed-fps 60 res://tests/run_ambient_activity_tests.tscn
```

The suite exercises pool caps, registration, stable priority/ties, count and credit limits,
recycling, visibility grace, distance hysteresis, overnight hours, chunk detach, update
cadence and immediate tier reduction. It is added to the existing Android Build suite.
Run the scale probe with `res://tests/probe_ambient_scale.tscn`.

Before shipping the migrated tea shop, measure base and feature builds on Moto G40 and OnePlus Pad
on the same route, settings, thermal conditions and camera. Compare FrameGuard averages,
1% lows, worst frame, hitches, pipeline compiles, draw calls and RAM. Include multiple
visible activities, rapid turns, repeated chunk churn, pause/resume and day/night transitions.
Check actual camera-facing visuals and ensure no duplicate vendors, disappearing props,
audio leakage or start-up shader compilation. The existing 150-draw-call limit still applies.
Do not claim zero regression, Android export acceptance or production readiness without evidence.

## Tea migration

- TeaService owns the permanent furnishings, stable stall indices and one world-local manager. It prewarms one tea master (2 provisional credits) and seals the pool at loading. Future kinds must be prepared before seal; the host can move to a shared world owner when the next adapter is introduced, without changing the scheduler.
- The existing 5 Hz host scan drives exactly one manager reconciliation. Site selection uses the booth transform, not the actor offset; 45 m strict enter, 52 m strict exit, 10 m active preference and a rear plane at 2.5 m. Frustum scheduling is disabled for this kind to preserve the existing offscreen representation; pose updates remain 30 Hz only when facing the camera. This is not an occlusion test.
- Stable variant is the original stall index. A monotonic accumulated gameplay clock continues while parked. Ground-snap changes update the selection anchor and actor placement together. City props are built once, not streamed by chunk; invalid stalls are unregistered.
- ShopPeople's dress-derived building-front people and procedural stall vendors are separate sources from baked city props; the baked tea crowd only creates customers and parked scooters. Coincidental overlap still needs visual checking.
- No geometry, grip, stream, texture, light or sign changes. Existing visual test thresholds are retained; CI captures merged-baseline and migrated screenshots. Credits are not draw calls. Device measurements remain unverified.
