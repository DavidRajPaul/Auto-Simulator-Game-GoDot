# Ambient activity engine — foundation (1.1)
 
The world-local `AmbientActivityManager` is a reusable scheduler for visual ambient actors:
tea masters, flower sellers, parotta cooks, mechanics, and other everyday activities. This
PR intentionally **does not wire it into gameplay**, migrate TeaService, or add new art.
Static shops and existing pedestrians continue operating exactly as before. Integrate after
PR #185 is reviewed; do not run both independent schedulers for the same activity.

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
   representation on failure. Registry is for streamed sites only, not all 63k shop people.
4. Once per frame, host calls `advance(delta, player_position, shift_hour, graphics_tier, camera)`.
   The world owner obtains inputs from the existing SignalBus/GameState, not fragile node paths.
   The scheduler scans at 4 Hz, immediately on first call / graphics tier change, and never
   runs a catch-up burst. It uses a squared 3D distance from player, frustum-point culling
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
  credits. Credits are provisional units **not measured draw calls**. Set a higher cost for
  expensive actor types (e.g. animated skeleton + transparent FX).
- Nearest eligible candidates first, stable ID breaks ties. Active actors receive a modest
  distance preference plus a 5 m exit-radius margin to reduce swapping.
- A visible new site may start; an active site can survive up to 0.75 s outside the camera
  frustum. The anchor should be at the visible centre of the activity. Large activities may
  need a future radius-aware visibility adapter. No occlusion raycasts.
- At most one new actor starts per pass by default; release before acquisition so active
  count, per-kind capacity and weighted credit caps are never exceeded. On a tier reduction,
  excess actors are parked at once. Only 12 pooled actors and 512 registered sites by default.
- No process callback is installed by the foundation itself. Bounded O(N) candidate scan
  and O(K log K) candidate sort at the throttled interval; transient arrays/dictionaries are
  allocated only per scheduling pass, not on every frame. Profile before increasing limits.
- No scene, world data, renderer, FrameGuard, release branch, tea shop scripts or existing
  streaming integration changed.

## Tests and rollout

```sh
godot --headless --path . --import
timeout 60 godot --headless --path . --fixed-fps 60 res://tests/run_ambient_activity_tests.tscn
```

The suite exercises pool caps, registration, stable priority/ties, count and credit limits,
recycling, visibility grace, distance hysteresis, overnight hours, chunk detach, update
cadence and immediate tier reduction. It is added to the existing Android Build suite.
Actual local engine execution is pending because the implementation environment failed
to start; CI must confirm parsing and runtime behavior. Godot-generated .uid files should
be committed from a real import; no IDs have been invented.

Before migrating the tea shop, measure base and feature builds on Moto G40 and OnePlus Pad
on the same route, settings, thermal conditions and camera. Compare FrameGuard averages,
1% lows, worst frame, hitches, pipeline compiles, draw calls and RAM. Include multiple
visible activities, rapid turns, repeated chunk churn, pause/resume and day/night transitions.
Check actual camera-facing visuals and ensure no duplicate vendors, disappearing props,
audio leakage or start-up shader compilation. The existing 150-draw-call limit still applies.
Do not claim zero regression, Android export acceptance or production readiness without evidence.
