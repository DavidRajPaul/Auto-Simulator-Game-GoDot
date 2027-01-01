# Chennai map in the editor + hand-placed buildings

The city is not stored in a scene: `WorldChunkStreamer` builds it from `data/world` while the game runs,
in 250 m chunks round the player. So opening a scene in the Godot editor shows an empty 3D view. Two
pieces fix that:

| Piece | What it does | Ships in the game? |
|---|---|---|
| `addons/namma_map_preview/` (editor plugin) | A **Chennai map** menu in the 3D view's toolbar draws the real city in the editor | **No** (excluded in both Android presets) |
| `scenes/world/hand_placed_buildings.tscn` | The scene you put your own buildings and props in | Yes: the game streams it in |
| `scripts/world/HandPlacedBuildings.gd` | Game-side loader for that scene | Yes |

## How to use it (owner, on the Mac)

1. Open the project in **Godot 4.5.1** (the version CI builds with; see "Which Godot" below).
2. In the 3D view's toolbar, click **Chennai map → Open hand-placed buildings scene**.
3. Click **Chennai map → Show 1.75 km round the view** (or 750 m / 3.25 km / the whole city). The map is
   drawn round the point in the middle of the 3D view, nearest chunks first; the Output panel says when it
   is done. The yellow names are auto stands, the blue ones landmarks. Mylapore Tank auto stand is at about
   x 1068, z 1606.
4. Move round: right mouse button + W A S D to fly (hold Shift to go faster), mouse wheel to zoom. To see far,
   raise **View → Settings… → View Z-Far** (for example 20000). To draw another area, point the view there
   and pick a size again.
5. Add a building: drag a `.glb` or `.tscn` from the FileSystem dock (for example `assets/models/city/...`)
   onto the **HandPlacedBuildings** node, or add a `MeshInstance3D` with a Box mesh. Move, turn and scale it
   with the gizmo. **Page Down** (Snap Object to Floor) drops it onto the ground.
6. Group things in plain `Node3D` "folders" if you like; each child is still one building.
7. Save (Cmd+S). Only your buildings are saved: the map is never written into the scene.
   Opening the editor also re-saves `project.godot` (it drops comments and default values) and a few
   `.import` files. Keep only `scenes/world/hand_placed_buildings.tscn` (and any new models you added
   under `assets/`) when you send changes back; throw the other edits away.
8. Press Play: your buildings stand in the city, with collision, and pedestrians walk round them.

**Chennai map → Hide the map** removes the drawing. Closing the scene removes it too.

## Rules (checked by `tests/run_hand_placed_tests`)

* Scenery only: no lights, CSG shapes, particles, cameras, sounds, rigid/character/vehicle bodies, and no
  scripts on placed nodes.
* Every placement stands inside the map bounds.
* At most `HandPlacedBuildings.MAX_DRAWS_NEAR` (12) draw calls (mesh surfaces) from placements in any
  3 × 3 block of chunks, because the frame budget is 150 (AGENTS.md Rule 5). One-mesh, one-material
  models (like those `tools/assets/process_city.py` makes) cost one each.
* A placement without its own collider gets a static box round its meshes. Give a model its own simple
  colliders (`StaticBody3D` + box shapes) when a box round the whole thing is wrong (an arch, a gate).
* Placements do not remove OSM buildings, trees or lamps that stand in the same spot; place on empty
  ground, or ask for a "remove" list if you need to replace an OSM building.
* Do not put a building on a road: traffic follows the road graph and will drive into it.

## How it works

**Preview (editor only).** The plugin adds `city_map_preview.gd` to the open scene with **no owner**
(and as an internal child), so Godot never saves it and the Scene dock never lists it. It builds the map with the game's own code: a `WorldChunkStreamer` that is never
added to the tree runs `prepare_builders()` and then `build_chunk(k)` on worker threads, the same calls
streaming makes, plus `build_backdrop()` (ground, sea, beach, parks, water) and `build_landmarks_into()`
(landmarks and city props, `scenery_only` so no tea service, crowds or riders). Game scripts on built
nodes are removed before they enter the editor's tree (autoloads are inactive in the editor), and chunk
colliders are dropped (the ground's collider stays for Snap to Floor). Trees, lamps, parked vehicles,
people and traffic are not drawn: the game places them at run time.

Godot does not run static variable initialisers of non-tool scripts in the editor, so the scripts the
chunk build uses are `@tool`: `WorldChunkStreamer` (its `_ready` / `_process` return at once in the
editor), `StreetStallKit`, `BeachCartKit` and `MeshKit`. `TrafficModelFit.stand_on_world` also works off
the tree now (same result in the tree).

Measured on a 4-core Linux box (headless editor): 9 chunks ≈ 2 s; the whole city (515 chunks, ≈ 14.6 M
triangles) ≈ 32 s and ≈ 3 GB of memory. Use the whole-city view only on a Mac with plenty of memory.

**Game.** `WorldChunkStreamer._ready` makes a `HandPlacedBuildings` child and loads `hand_placed_scene`
(default `HandPlacedBuildings.LAYER_SCENE`) once, on the loading screen. Every placement is filed under
the chunk its origin stands in; a chunk's placements are shown, and their colliders are in physics, only
while the streamer has that chunk loaded (`set_chunk_active` from `_attach` and the unload loop). Nothing
is instantiated or freed while driving. Footprints go into the walk mask of every chunk they touch.

## Which Godot

The project is pinned to **Godot 4.5.1** (CI, Sentry SDK, export templates). Opening it in a newer
editor such as 4.8 asks to upgrade the project: it rewrites `project.godot` (features 4.8) and re-saves
scenes and import files in the newer format when you save them, and those files then may not open in
4.5.1 or build in CI. For work you want to keep, install 4.5.1 (macOS universal build from the Godot
download archive) next to 4.8 and open the project with it. Looking around in 4.8 is fine on a copy you
will not commit.
