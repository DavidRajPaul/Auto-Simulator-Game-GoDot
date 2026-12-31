extends Node
## Anna (Gemini) Flyover: deck data, the road graph, collision under the wheels and clear roads.

var _fails: int = 0
var _passes: int = 0

func _check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passes += 1
	else:
		_fails += 1
		print("FAIL: ", what, " ", detail)

func _ready() -> void:
	var graph: RoadGraph = RoadGraph.from_json_file("res://data/world/road_graph.json")
	var decks: Array[Dictionary] = Flyover.read("res://data/world/flyovers.json")
	_check("the flyover has decks", decks.size() == 8, str(decks.size()))
	var top: float = 0.0
	var steepest: float = 0.0
	var all_raised: bool = true
	for d: Dictionary in decks:
		all_raised = all_raised and graph.edges[int(d["edge"])].raised
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(1, pts.size()):
			top = maxf(top, pts[k].y)
			var flat: float = Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).length()
			if flat > 0.5:
				steepest = maxf(steepest, absf(pts[k].y - pts[k - 1].y) / flat)
	_check("every deck edge is raised in the road graph", all_raised)
	_check("the deck clears a bus underneath", top >= 5.5, "%.2f" % top)
	_check("ramps are no steeper than 8%", steepest <= 0.08, "%.3f" % steepest)
	var fly: Flyover = Flyover.new()
	add_child(fly)
	fly.build("res://data/world/flyovers.json", graph, StandardMaterial3D.new())
	_check("piers hold it up", fly.pier_count >= 8, str(fly.pier_count))
	_check("the two directions share a deck, divided by posts", fly.post_count > 100, str(fly.post_count))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = fly.get_world_3d().direct_space_state
	var gaps: Array[String] = []
	var walls: Array[String] = []
	for d: Dictionary in decks:
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(1, pts.size() - 1):
			var p: Vector3 = pts[k]
			var at: Vector3 = p.lerp(pts[k + 1], 0.02) # just off the seam between two quads
			var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at - Vector3.UP * 0.6)
			var hit: Dictionary = space.intersect_ray(down)
			if p.y > 0.05 and (hit.is_empty() or absf((hit["position"] as Vector3).y - p.y) > 0.25):
				gaps.append(str(Vector3i(p)))
			# Driving along the deck meets no wall at bumper height.
			var a: Vector3 = pts[k] + Vector3.UP * 0.55
			var b: Vector3 = pts[k + 1] + Vector3.UP * 0.55
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty():
				walls.append(str(Vector3i(p)))
	_check("the whole deck carries the wheels", gaps.is_empty(), "%d %s" % [gaps.size(), str(gaps.slice(0, 6))])
	_check("no parapet or pier blocks a carriageway", walls.is_empty(), "%d %s" % [walls.size(), str(walls.slice(0, 6))])
	# Ground roads under and beside it stay open at auto height.
	var blocked: Array[String] = []
	for ei: int in graph.edges.size():
		var e: RoadGraph.Edge = graph.edges[ei]
		if e.raised or absf(e.points[0].x + 900.0) > 500.0 or absf(e.points[0].z + 350.0) > 500.0:
			continue
		var s: float = 6.0
		while s < e.length - 6.0:
			var a: Vector3 = graph.sample(ei, s, 1)[0] + Vector3.UP * 0.8
			var b: Vector3 = graph.sample(ei, minf(s + 3.0, e.length), 1)[0] + Vector3.UP * 0.8
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty():
				blocked.append("%d %s" % [ei, str(Vector3i(a))])
			s += 3.0
	_check("ground roads near the flyover are not walled off", blocked.is_empty(), "%d %s" % [blocked.size(), str(blocked.slice(0, 8))])
	print("flyover: %d passed, %d failed" % [_passes, _fails])
	get_tree().quit(1 if _fails > 0 else 0)
