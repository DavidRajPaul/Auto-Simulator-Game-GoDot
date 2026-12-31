class_name HandPlacedBuildings
extends Node3D
## Buildings and props the owner places by hand in the Godot editor (docs/EDITOR_MAP.md).
##
## The owner edits ONE scene, LAYER_SCENE, with the whole city drawn around it by the editor's
## Chennai map preview (addons/namma_map_preview). Each child of that scene's root is one
## placement: an instanced model (.glb / .tscn) or a MeshInstance3D. A plain Node3D with no model of
## its own is a folder, and its children are placements.
##
## In the game WorldChunkStreamer loads the layer once, in _ready (the loading screen), and this
## node files every placement under the 250 m chunk its origin stands in. A chunk's placements are
## shown, and their colliders take part in physics, only while the streamer has that chunk loaded,
## so they follow the same 3x3 window as the OSM city and add nothing to the draw calls elsewhere.
## Nothing is instantiated or freed while driving (AGENTS.md Rule 5): only visibility and
## process mode change.
##
## A placement with no collider of its own gets one static box round its meshes (layer 1, like the
## chunk buildings). Every placement's footprint also goes into the walk mask of each chunk it
## touches, so pedestrians go round it.

const LAYER_SCENE: String = "res://scenes/world/hand_placed_buildings.tscn"
## Draw calls (mesh surfaces) all placements in any 3x3 block of chunks may add; the 150-call
## frame budget (Rule 5) has little room. Guarded by tests/run_hand_placed_tests.
const MAX_DRAWS_NEAR: int = 12
## Node types that cost too much on a budget phone, or change every frame: not allowed in the layer.
const FORBIDDEN_TYPES: Array[String] = ["CSGShape3D", "Light3D", "GPUParticles3D", "CPUParticles3D",
	"Camera3D", "AudioStreamPlayer3D", "RigidBody3D", "CharacterBody3D", "VehicleBody3D"]

var chunk_size: float = 250.0
## Vector2i -> Node3D holding that chunk's placements.
var buckets: Dictionary = {}
## Vector2i -> Array of ["hand", cx, cz, 0.0, x0, z0, x1, z1, x2, z2, x3, z3] footprint records,
## in the format WorldChunkStreamer._building_mask reads for islands.
var outlines: Dictionary = {}
## Every placement (after load), for tests and the draw-call check.
var placements: Array[Node3D] = []

## Load `scene_path` (if it exists) and file its placements by chunk. Call once, before streaming.
func load_layer(scene_path: String, size: float) -> void:
	chunk_size = size
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		return
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_warning("HandPlacedBuildings: could not load %s" % scene_path)
		return
	var root: Node3D = packed.instantiate() as Node3D
	if root == null:
		return
	adopt(root)
	root.free()

## File every placement under `root` (a not-yet-added instance of the layer scene) into buckets.
func adopt(root: Node3D) -> void:
	var found: Array[Array] = [] # [node, transform relative to root]
	_collect(root, Transform3D.IDENTITY, found)
	for item: Array in found:
		var node: Node3D = item[0]
		var xf: Transform3D = item[1]
		node.get_parent().remove_child(node)
		node.owner = null
		node.transform = xf
		ensure_collider(node)
		var k: Vector2i = Vector2i(floori(xf.origin.x / chunk_size), floori(xf.origin.z / chunk_size))
		_bucket(k).add_child(node)
		placements.append(node)
		var rec: Array = footprint(node)
		if rec.is_empty():
			continue
		for fk: Vector2i in _chunks_touched(rec):
			if not outlines.has(fk):
				outlines[fk] = []
			(outlines[fk] as Array).append(rec)

## Show (and turn on the colliders of) chunk k's placements, or hide them.
func set_chunk_active(k: Vector2i, active: bool) -> void:
	var b: Node3D = buckets.get(k) as Node3D
	if b == null:
		return
	b.visible = active
	b.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED

## Placement or folder? A folder is a plain Node3D with no model of its own.
static func is_folder(n: Node) -> bool:
	return n.get_class() == "Node3D" and n.scene_file_path == "" and n.get_script() == null

func _collect(parent: Node, xf: Transform3D, out: Array[Array]) -> void:
	for c: Node in parent.get_children():
		var n3: Node3D = c as Node3D
		if n3 == null:
			continue
		var cxf: Transform3D = xf * n3.transform
		if is_folder(n3) and n3.get_child_count() > 0:
			_collect(n3, cxf, out)
		else:
			out.append([n3, cxf])

func _bucket(k: Vector2i) -> Node3D:
	if buckets.has(k):
		return buckets[k] as Node3D
	var b: Node3D = Node3D.new()
	b.name = "Chunk_%d_%d" % [k.x, k.y]
	add_child(b)
	buckets[k] = b
	set_chunk_active(k, false) # until the streamer loads the chunk
	return b

## A placement without a collider of its own gets one static box round its meshes.
static func ensure_collider(node: Node3D) -> void:
	if node is CollisionObject3D or not node.find_children("*", "CollisionObject3D", true, false).is_empty():
		return
	var box: AABB = local_bounds(node)
	if box.size.x <= 0.01 or box.size.z <= 0.01:
		return
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "AutoCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(box.size.x, maxf(box.size.y, 0.5), box.size.z)
	cs.shape = shape
	cs.position = box.get_center()
	body.add_child(cs)
	node.add_child(body)

## Bounds of every mesh under `node`, in node's own space (node's transform not applied).
static func local_bounds(node: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	var geos: Array[Node] = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		geos.append(node)
	for g: Node in geos:
		var gi: GeometryInstance3D = g as GeometryInstance3D
		var box: AABB = gi.get_aabb()
		var xf: Transform3D = Transform3D.IDENTITY
		var n: Node = gi
		while n != node and n is Node3D:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		box = xf * box
		out = box if first else out.merge(box)
		first = false
	return out

## Ground footprint of a placement: the four bottom corners of its mesh bounds in world x/z.
static func footprint(node: Node3D) -> Array:
	var box: AABB = local_bounds(node)
	if box.size.x <= 0.01 or box.size.z <= 0.01:
		return []
	var xf: Transform3D = node.transform
	var y: float = box.position.y
	var corners: Array[Vector3] = [
		xf * Vector3(box.position.x, y, box.position.z), xf * Vector3(box.end.x, y, box.position.z),
		xf * Vector3(box.end.x, y, box.end.z), xf * Vector3(box.position.x, y, box.end.z)]
	var rec: Array = ["hand", xf.origin.x, xf.origin.z, 0.0]
	for c: Vector3 in corners:
		rec.append(c.x)
		rec.append(c.z)
	return rec

func _chunks_touched(rec: Array) -> Array[Vector2i]:
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in range(4, rec.size() - 1, 2):
		lo = Vector2(minf(lo.x, float(rec[i])), minf(lo.y, float(rec[i + 1])))
		hi = Vector2(maxf(hi.x, float(rec[i])), maxf(hi.y, float(rec[i + 1])))
	var out: Array[Vector2i] = []
	for i: int in range(floori(lo.x / chunk_size), floori(hi.x / chunk_size) + 1):
		for j: int in range(floori(lo.y / chunk_size), floori(hi.y / chunk_size) + 1):
			out.append(Vector2i(i, j))
	return out

## Mesh surfaces (≈ draw calls) a placement adds while shown.
static func draw_calls(node: Node3D) -> int:
	var n: int = 0
	var geos: Array[Node] = node.find_children("*", "GeometryInstance3D", true, false)
	if node is GeometryInstance3D:
		geos.append(node)
	for g: Node in geos:
		var vis: VisualInstance3D = g as VisualInstance3D
		if not vis.visible:
			continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			n += (g as MeshInstance3D).mesh.get_surface_count()
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
			n += (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
		else:
			n += 1
	return n

## The largest draw-call count all placements add in any 3x3 block of chunks.
func worst_window_draws() -> int:
	var per: Dictionary = {}
	for k: Vector2i in buckets:
		var sum: int = 0
		for c: Node in (buckets[k] as Node3D).get_children():
			sum += draw_calls(c as Node3D)
		per[k] = sum
	var worst: int = 0
	for k: Vector2i in per:
		var total: int = 0
		for dx: int in range(-1, 2):
			for dz: int in range(-1, 2):
				total += int(per.get(k + Vector2i(dx, dz), 0))
		worst = maxi(worst, total)
	return worst

## Problems in the layer that the tests reject: forbidden node types, scripts, placements off the
## map. `bounds` = manifest "bounds" [min_x, min_z, max_x, max_z].
func problems(bounds: Array) -> Array[String]:
	var out: Array[String] = []
	for p: Node3D in placements:
		var nodes: Array[Node] = p.find_children("*", "", true, false)
		nodes.append(p)
		for n: Node in nodes:
			for t: String in FORBIDDEN_TYPES:
				if n.is_class(t):
					out.append("%s: %s is not allowed (%s)" % [p.name, n.name, t])
			var scr: Script = n.get_script() as Script
			if scr != null:
				out.append("%s: %s has a script (%s); placements are scenery only" % [p.name, n.name, scr.resource_path])
		var o: Vector3 = p.transform.origin
		if bounds.size() == 4 and (o.x < float(bounds[0]) or o.x > float(bounds[2]) or o.z < float(bounds[1]) or o.z > float(bounds[3])):
			out.append("%s: stands outside the map (%.0f, %.0f)" % [p.name, o.x, o.z])
	return out
