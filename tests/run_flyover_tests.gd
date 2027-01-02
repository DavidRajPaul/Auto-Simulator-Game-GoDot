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
	var usman: Array[Dictionary] = decks.filter(func(d: Dictionary) -> bool: return d["flyover"] == Flyover.USMAN)
	_check("all eleven flyovers have decks", decks.size() == 53 and usman.size() == 8, "%d %d" % [decks.size(), usman.size()])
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
	_check("lamps line the T. Nagar deck", fly.lamp_count > 50, str(fly.lamp_count))
	_check("showrooms stand beside it", fly.showrooms != null and fly.showrooms.count >= 18,
		str(fly.showrooms.count if fly.showrooms != null else 0))
	var shut: PackedInt32Array = Flyover.closed_edges("res://data/world/flyovers.json")
	_check("side ramps, the outbound Bazulla arm and the half-demolished Thiru Vi Ka are closed", shut.size() == 17 and graph.edges[shut[0]].closed, str(shut))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = fly.get_world_3d().direct_space_state
	var gaps: Array[String] = []
	var walls: Array[String] = []
	var wide: Array[String] = []
	for d: Dictionary in decks:
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(1, pts.size() - 1):
			var p: Vector3 = pts[k]
			var at: Vector3 = p.lerp(pts[k + 1], 0.02) # just off the seam between two quads
			var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at - Vector3.UP * 0.6)
			var hit: Dictionary = space.intersect_ray(down)
			if p.y > 0.05 and (hit.is_empty() or absf((hit["position"] as Vector3).y - p.y) > 0.25):
				gaps.append(str(Vector3i(p)))
			# Driving along the deck meets no wall at bumper height. A two-way deck has its divider down
			# the middle, so look along each side of it.
			var lane: Vector3 = Vector3.ZERO
			if Flyover.CITY.has(d["flyover"]):
				lane = (pts[k + 1] - p).cross(Vector3.UP).normalized() * 2.0
			var a: Vector3 = pts[k] + lane + Vector3.UP * 0.55
			var b: Vector3 = pts[k + 1] + lane + Vector3.UP * 0.55
			var barrier: bool = p.x < -3150.0 and p.z > 188.0 # where the outbound Bazulla arm leaves the map
			if not barrier and not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty():
				walls.append(str(Vector3i(p)))
	for d: Dictionary in decks.filter(func(d: Dictionary) -> bool: return Flyover.CITY.has(d["flyover"])):
		var ei: int = d["edge"]
		for lane: int in graph.sub_lane_count(ei, 1):
			if absf(graph.sub_lane_offset(ei, 1, lane)) > float(d["w"]) * 0.5 - 0.6:
				wide.append("%d lane %d" % [ei, lane])
	var wrong_way: Array[int] = []
	for d: Dictionary in decks.filter(func(d: Dictionary) -> bool: return d["flyover"] in [Flyover.GOPATHI, Flyover.MUSIC, Flyover.ALWARPET]):
		if not graph.is_one_way(d["edge"]):
			wrong_way.append(d["edge"])
	_check("each one-way deck runs one way only", wrong_way.is_empty(), str(wrong_way))
	GameState.shift_minute = 1170.0
	fly._update_usman()
	var dark: Array[String] = []
	for sheet: String in ["GopathiSigns", "GopathiHoardings", "RailWall", "SathyamSigns", "RoyapettahSigns", "MusicAcademySigns", "AlwarpetSigns", "ThiruVikaSigns", "MoopanarSigns"]:
		var board: MeshInstance3D = fly.find_child(sheet, true, false) as MeshInstance3D
		var mat: StandardMaterial3D = (board.mesh.surface_get_material(0) if board.material_override == null else board.material_override) as StandardMaterial3D
		if not mat.emission_enabled or mat.emission_energy_multiplier <= 0.0:
			dark.append(sheet)
	_check("Gopathi, Peters, Cathedral and TTK Road boards and track adverts glow at night", dark.is_empty(), str(dark))
	_check("traffic lanes stay inside the deck", wide.is_empty(), str(wide.slice(0, 6)))
	_check("the whole deck carries the wheels", gaps.is_empty(), "%d %s" % [gaps.size(), str(gaps.slice(0, 6))])
	_check("no parapet or pier blocks a carriageway", walls.is_empty(), "%d %s" % [walls.size(), str(walls.slice(0, 6))])
	# Ground roads under and beside it stay open at auto height.
	var blocked: Array[String] = []
	for ei: int in graph.edges.size():
		var e: RoadGraph.Edge = graph.edges[ei]
		var by_gemini: bool = absf(e.points[0].x + 900.0) <= 500.0 and absf(e.points[0].z + 350.0) <= 500.0
		var by_usman: bool = absf(e.points[0].x + 2970.0) <= 250.0 and absf(e.points[0].z - 1350.0) <= 900.0
		var by_mahalingapuram: bool = absf(e.points[0].x + 2665.0) <= 100.0 and absf(e.points[0].z + 530.0) <= 260.0
		var by_kodambakkam: bool = absf(e.points[0].x + 3020.0) <= 320.0 and absf(e.points[0].z + 560.0) <= 110.0
		if e.raised or e.closed or not (by_gemini or by_usman or by_mahalingapuram or by_kodambakkam):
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
