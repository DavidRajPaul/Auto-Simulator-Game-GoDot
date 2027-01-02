extends Node
## The map edge (MapBoundaryGuard): warnings, hard stop and the return after 30 seconds.

var _passed: int = 0
var _failed: int = 0
var _warnings: Array[int] = []
var _returns: Array[Transform3D] = []

func _ready() -> void:
	var guard: MapBoundaryGuard = MapBoundaryGuard.new()
	add_child(guard)
	guard.set_physics_process(false)
	var auto: RigidBody3D = RigidBody3D.new()
	auto.freeze = true
	add_child(auto)
	SignalBus.map_boundary_warning.connect(func(left: int) -> void: _warnings.append(left))
	SignalBus.teleport_requested.connect(func(x: Transform3D) -> void: _returns.append(x))

	auto.global_position = Vector3(0.0, 1.0, -2200.0)
	guard.tick(auto, 0.1)
	_check("Inside the box: no warning", _warnings.is_empty() and guard.outside_s == 0.0)
	_check("Pantheon Road's north end is outside the box", not MapBoundaryGuard.inside(Vector3(0.0, 0.0, -2400.0)))
	auto.global_position = Vector3(0.0, 1.0, -2400.0)
	for i: int in 295:
		guard.tick(auto, 0.1)
	_check("Warned at 0, 10 and 20 seconds", _warnings == ([30, 20, 10] as Array[int]), str(_warnings))
	_check("Not returned before 30 seconds", _returns.is_empty())
	for i: int in 10:
		guard.tick(auto, 0.1)
		if not _returns.is_empty():
			break
	_check("Returned after 30 seconds", _returns.size() == 1 and MapBoundaryGuard.inside(_returns[0].origin))
	_check("Returned facing back into the city", _returns.size() == 1 and _returns[0].basis.z.z < -0.9)
	auto.global_position = Vector3(9000.0, 1.0, 0.0)
	auto.linear_velocity = Vector3(12.0, 0.0, 3.0)
	guard.tick(auto, 0.1)
	_check("Hard stop 250 m past the edge", is_equal_approx(auto.global_position.x, MapBoundaryGuard.BOX.end.x + MapBoundaryGuard.HARD_M))
	auto.global_position = Vector3.ZERO
	guard.tick(auto, 0.1)
	_check("Back inside: timer cleared", guard.outside_s == 0.0)

	var wall: MapEdgeWall = MapEdgeWall.new()
	add_child(wall)
	var road: RoadGraph = RoadGraph.new()
	var f: FileAccess = FileAccess.open("res://data/world/road_graph.json", FileAccess.READ)
	var raw: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for e: Dictionary in raw["edges"]:
		var edge: RoadGraph.Edge = RoadGraph.Edge.new()
		for q: Array in e["pts"]:
			edge.points.append(Vector3(float(q[0]), 0.0, float(q[1])))
		road.edges.append(edge)
	wall._find_crossings(road)
	_check("Roads cross the edge", wall.crossings.size() > 20, str(wall.crossings.size()))
	_check("Crossings sit on the edge", wall.crossings.all(func(c: Vector3) -> bool:
		return MapBoundaryGuard.BOX.grow(1.0).has_point(Vector2(c.x, c.z)) and not MapBoundaryGuard.BOX.grow(-1.0).has_point(Vector2(c.x, c.z))))
	wall.show_near(Vector3(782.0, 0.0, 2300.0))
	_check("Only the near side is drawn", wall._walls[1].visible and not wall._walls[0].visible and not wall._walls[2].visible)
	_check("A board stands at the nearby road", wall._boards[0].visible)
	wall.show_near(Vector3.ZERO)
	_check("Nothing drawn in the middle of the map", not wall._walls.any(func(w: MeshInstance3D) -> bool: return w.visible))

	print("%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _check(name_: String, ok: bool, extra: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok  ", name_)
	else:
		_failed += 1
		print("FAIL  ", name_, " ", extra)
