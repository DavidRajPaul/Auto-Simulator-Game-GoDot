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

	print("%d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _check(name_: String, ok: bool, extra: String = "") -> void:
	if ok:
		_passed += 1
		print("  ok  ", name_)
	else:
		_failed += 1
		print("FAIL  ", name_, " ", extra)
