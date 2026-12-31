extends Node
## Hand-placed buildings layer and the editor's Chennai map preview (docs/EDITOR_MAP.md):
## scripts/world/HandPlacedBuildings.gd, scenes/world/hand_placed_buildings.tscn,
## addons/namma_map_preview (editor only, never exported).
## Run: godot --headless --path . --fixed-fps 60 res://tests/run_hand_placed_tests.tscn

const FIXTURE: String = "res://tests/fixtures/hand_placed_fixture.tscn"
const PREVIEW: String = "res://addons/namma_map_preview/city_map_preview.gd"
const MYLAPORE: Vector2 = Vector2(1067.93, 1606.08)

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("\n=== Namma Auto — hand-placed buildings + editor map preview tests ===")
	_run.call_deferred()

func _run() -> void:
	_test_layer_scene()
	_test_layer_rules()
	_test_export_and_plugin()
	_test_preview()
	await _test_in_city()
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

## The real layer the owner edits: loads, follows the rules, stays inside the draw-call budget.
func _test_layer_scene() -> void:
	_check("Hand-placed layer scene exists", ResourceLoader.exists(HandPlacedBuildings.LAYER_SCENE))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/manifest.json")) as Dictionary
	var h: HandPlacedBuildings = HandPlacedBuildings.new()
	h.load_layer(HandPlacedBuildings.LAYER_SCENE, float(manifest["chunk_size"]))
	var problems: Array[String] = h.problems(manifest["bounds"] as Array)
	_check("Layer: no lights, CSG, particles, bodies or scripts, nothing off the map", problems.is_empty(), "; ".join(problems))
	_check("Layer: at most %d draw calls in any 3x3 block of chunks" % HandPlacedBuildings.MAX_DRAWS_NEAR,
		h.worst_window_draws() <= HandPlacedBuildings.MAX_DRAWS_NEAR, "%d" % h.worst_window_draws())
	var missing: Array[String] = []
	for p: Node3D in h.placements:
		if p.find_children("*", "CollisionObject3D", true, false).is_empty() and not p is CollisionObject3D:
			missing.append(str(p.name))
	_check("Layer: every placement has a collider", missing.is_empty(), ", ".join(missing))
	print("  info  layer has %d placement(s)" % h.placements.size())
	h.free()

## Loader rules on the fixture: folders, colliders, chunk filing, footprints, forbidden types.
func _test_layer_rules() -> void:
	var h: HandPlacedBuildings = HandPlacedBuildings.new()
	h.load_layer(FIXTURE, 250.0)
	_check("Fixture: three placements found (a folder's child counts, the folder does not)", h.placements.size() == 3, "%d" % h.placements.size())
	var near: Node3D = _placement(h, "NearShop")
	var far: Node3D = _placement(h, "FarKiosk")
	var own: Node3D = _placement(h, "WithOwnCollider")
	_check("A folder's transform carries to its child", far != null and far.transform.origin.distance_to(Vector3(-2460.0, 1.5, 900.0)) < 0.01)
	_check("A placement without a collider gets a static box round its mesh",
		near != null and near.get_node_or_null("AutoCollider") is StaticBody3D)
	if near != null and near.get_node_or_null("AutoCollider") != null:
		var cs: CollisionShape3D = near.get_node("AutoCollider").get_child(0) as CollisionShape3D
		var size: Vector3 = (cs.shape as BoxShape3D).size
		_check("Its box matches the mesh (10 x 8 x 10 m)", size.distance_to(Vector3(10, 8, 10)) < 0.01, str(size))
		_check("The box is on layer 1 like the city's buildings", (near.get_node("AutoCollider") as StaticBody3D).collision_layer == 1)
	_check("A placement with its own collider keeps it and gets no extra box",
		own != null and own.get_node_or_null("AutoCollider") == null)
	var kn: Vector2i = Vector2i(floori(1110.0 / 250.0), floori(1606.0 / 250.0))
	_check("Placements are filed under the chunk their origin stands in",
		near != null and near.get_parent() == h.buckets.get(kn) and far.get_parent() == h.buckets.get(Vector2i(-10, 3)))
	_check("Every chunk's placements start hidden and switched off until the chunk streams in",
		not (h.buckets[kn] as Node3D).visible and (h.buckets[kn] as Node3D).process_mode == Node.PROCESS_MODE_DISABLED)
	h.set_chunk_active(kn, true)
	_check("Streaming a chunk in shows its placements", (h.buckets[kn] as Node3D).visible and (h.buckets[kn] as Node3D).process_mode == Node.PROCESS_MODE_INHERIT)
	h.set_chunk_active(kn, false)
	var recs: Array = h.outlines.get(kn, [])
	_check("Each footprint is recorded for the walk mask", recs.size() == 2, "%d" % recs.size())
	var s: WorldChunkStreamer = WorldChunkStreamer.new()
	var mask: PackedByteArray = s._building_mask(kn, [], [], recs)
	var n: int = int(ceil(250.0 / WorldChunkStreamer.BLOCK_CELL_M))
	var cell: Callable = func(x: float, z: float) -> int:
		return mask[int((z - float(kn.y) * 250.0) / WorldChunkStreamer.BLOCK_CELL_M) * n + int((x - float(kn.x) * 250.0) / WorldChunkStreamer.BLOCK_CELL_M)]
	_check("Walkers are kept out of a hand-placed footprint and not beside it",
		int(cell.call(1110.0, 1606.0)) == 1 and int(cell.call(1120.0, 1606.0)) == 0)
	s.free()
	_check("A placement's draw calls are its mesh surfaces", near != null and HandPlacedBuildings.draw_calls(near) == 1)
	h.free()
	# Rules: a CSG box or a light in the layer is reported.
	var bad: Node3D = Node3D.new()
	var csg: CSGBox3D = CSGBox3D.new()
	csg.name = "CsgHouse"
	bad.add_child(csg)
	var lamp: Node3D = Node3D.new()
	lamp.name = "LampPost"
	lamp.add_child(OmniLight3D.new())
	bad.add_child(lamp)
	var h2: HandPlacedBuildings = HandPlacedBuildings.new()
	h2.adopt(bad)
	var problems: Array[String] = h2.problems([-10.0, -10.0, 10.0, 10.0])
	_check("CSG shapes and lights in the layer are reported", problems.size() == 2, "; ".join(problems))
	bad.free()
	h2.free()

func _test_export_and_plugin() -> void:
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("Both Android presets leave the editor map preview out of the game",
		presets.count("addons/namma_map_preview/*") == 2)
	var project: String = FileAccess.get_file_as_string("res://project.godot")
	_check("The map preview editor plugin is enabled", project.contains("res://addons/namma_map_preview/plugin.cfg"))
	_check("Game code never refers to the editor preview",
		not FileAccess.get_file_as_string("res://scripts/world/WorldChunkStreamer.gd").contains("res://addons/namma_map_preview")
		and not FileAccess.get_file_as_string("res://scripts/world/HandPlacedBuildings.gd").contains("res://addons/namma_map_preview"))
	var main: String = FileAccess.get_file_as_string("res://scenes/main_chennai.tscn")
	_check("main_chennai keeps the default layer (no override)", not main.contains("hand_placed_scene"))

## The preview builds chunks with the game's own code and leaves nothing that a scene would save.
func _test_preview() -> void:
	var script: Script = load(PREVIEW) as Script
	_check("Editor map preview script loads", script != null)
	if script == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "EditedScene"
	add_child(root)
	var marker: Node3D = Node3D.new()
	marker.name = "Placed"
	root.add_child(marker)
	marker.owner = root
	var pv: Node3D = script.new() as Node3D
	root.add_child(pv, false, Node.INTERNAL_MODE_BACK)
	var t0: int = Time.get_ticks_msec()
	var ok: bool = bool(pv.call("show_area", MYLAPORE, 0, true))
	var ms: int = Time.get_ticks_msec() - t0
	_check("Preview draws the chunk round Mylapore", ok and int(pv.get("attached")) == 1, "%d ms" % ms)
	var chunks: Node = pv.get_node_or_null("Chunks")
	var k: Vector2i = Vector2i(floori(MYLAPORE.x / 250.0), floori(MYLAPORE.y / 250.0))
	var chunk: Node = chunks.get_node_or_null("Chunk_%d_%d" % [k.x, k.y]) if chunks != null else null
	_check("Preview shows the backdrop (ground, sea, parks) and landmarks",
		pv.get_node_or_null("Backdrop") != null and pv.get_node("Backdrop").get_child_count() > 0
		and pv.get_node_or_null("Landmarks") != null and pv.get_node("Landmarks").get_child_count() > 0)
	# Reuse, not a copy: the preview's building mesh is the streamer's own build of that chunk.
	var s: WorldChunkStreamer = WorldChunkStreamer.new()
	s.prepare_builders()
	var game: Node3D = s.build_chunk(k)
	_check("Preview chunk is built by the game's own chunk code (same building mesh)",
		chunk != null and _vertex_count(chunk, "Buildings/BuildingMeshes") > 0
		and _vertex_count(chunk, "Buildings/BuildingMeshes") == _vertex_count(game, "Buildings/BuildingMeshes"),
		"%d vs %d" % [_vertex_count(chunk, "Buildings/BuildingMeshes") if chunk != null else -1, _vertex_count(game, "Buildings/BuildingMeshes")])
	_check("Preview drops the chunk colliders it never needs", chunk != null and chunk.find_children("*", "CollisionShape3D", true, false).is_empty())
	game.free()
	s.free()
	var stray: int = 0
	for n: Node in pv.find_children("*", "", true, false):
		if n.owner == root:
			stray += 1
	_check("No preview node is owned by the edited scene", stray == 0, "%d" % stray)
	var scripted: int = 0
	for n: Node in pv.find_children("*", "", true, false):
		if n.get_script() != null:
			scripted += 1
	_check("No game script rides along in the preview (nothing runs in the editor)", scripted == 0, "%d" % scripted)
	var packed: PackedScene = PackedScene.new()
	packed.pack(root)
	var copy: Node = packed.instantiate()
	_check("Saving the scene keeps the placed node and none of the preview",
		copy.get_child_count(true) == 1 and copy.get_node_or_null("Placed") != null)
	copy.free()
	var labels: Node = pv.get_node_or_null("Labels")
	_check("Preview labels the auto stands", labels != null and labels.get_child_count() >= 3)
	pv.call("clear")
	_check("Hiding the map removes everything it drew", pv.get_child_count() == 0)
	root.queue_free()
	_check("Chunk list: nearest first, radius respected, -1 = all",
		(script.call("chunks_for", [Vector2i(0, 0), Vector2i(5, 5), Vector2i(1, 0)] as Array[Vector2i], Vector2(10, 10), 1, 250.0) as Array) == [Vector2i(0, 0), Vector2i(1, 0)]
		and (script.call("chunks_for", [Vector2i(0, 0), Vector2i(5, 5)] as Array[Vector2i], Vector2(10, 10), -1, 250.0) as Array).size() == 2)

## A streamer with the fixture layer: placements follow streaming and really collide.
func _test_in_city() -> void:
	var player: Node3D = Node3D.new()
	player.name = "Player"
	add_child(player)
	var world: WorldChunkStreamer = WorldChunkStreamer.new()
	world.name = "World"
	world.hand_placed_scene = FIXTURE
	world.player_path = NodePath("../Player")
	add_child(world)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var h: HandPlacedBuildings = world.hand_placed
	_check("Streamer loads the hand-placed layer", h != null and h.placements.size() == 3)
	if h == null:
		return
	var near: Node3D = _placement(h, "NearShop")
	var far: Node3D = _placement(h, "FarKiosk")
	_check("Near Mylapore (where the player is) the placement is shown", near.is_visible_in_tree())
	_check("Far away (T. Nagar) the placement is hidden", not far.is_visible_in_tree())
	var hit: Dictionary = _ray_down(Vector3(1110.0, 60.0, 1606.0))
	_check("The auto collides with a hand-placed building (box top at 8 m)",
		not hit.is_empty() and hit["collider"] == near.get_node("AutoCollider") and absf((hit["position"] as Vector3).y - 8.0) < 0.05,
		str(hit.get("position", "no hit")))
	_check("Pedestrians walk round it", not world.is_walkable(1110.0, 1606.0))
	player.global_position = Vector3(-2479.85, 1.0, 861.29)
	var deadline: int = Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline and (not far.is_visible_in_tree() or near.is_visible_in_tree()):
		world.update_streaming(false)
		await get_tree().process_frame
	_check("After driving to T. Nagar its placement streams in", far.is_visible_in_tree())
	_check("and the Mylapore one is hidden again", not near.is_visible_in_tree())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var gone: Dictionary = _ray_down(Vector3(1110.0, 60.0, 1606.0))
	_check("A hidden placement's collider is out of physics", gone.is_empty() or gone["collider"] != near.get_node("AutoCollider"))
	world.queue_free()
	player.queue_free()

func _ray_down(from: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 70, 0))
	return space.intersect_ray(q)

func _placement(h: HandPlacedBuildings, node_name: String) -> Node3D:
	for p: Node3D in h.placements:
		if p.name == node_name:
			return p
	return null

func _vertex_count(root: Node, path: String) -> int:
	var mi: MeshInstance3D = root.get_node_or_null(path) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return 0
	var n: int = 0
	for i: int in mi.mesh.get_surface_count():
		n += (mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  " + test_name)
	else:
		_failed += 1
		print("  FAIL  " + test_name + ("" if detail == "" else "  (" + detail + ")"))
