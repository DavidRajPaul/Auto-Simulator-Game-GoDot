extends Node
## Records gameplay: drives the real city through the same Input actions a player uses, with
## human habits (reaction time, eased pedals, small steering corrections, a look around).
## Not part of the game (tools/* is excluded from export). Use with --write-movie (.github/workflows/record-gameplay.yml).
## Env: CLIP_SECONDS (30), CLIP_MINUTE (shift clock, 1050 = 17:30), CLIP_SEED (7).

const CITY: String = "res://scenes/main_chennai.tscn"
const FPS: int = 60
const CRUISE_KMH: float = 30.0
const ROUTE_STEP_M: float = 3.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _auto: AutoRickshawController
var _traffic: ChennaiTrafficManager
var _camera: CameraRig
var _path: PackedVector3Array = PackedVector3Array()
var _at: int = 0
var _steer: float = 0.0
var _throttle: float = 0.0
var _brake: float = 0.0
var _target_kmh: float = CRUISE_KMH
var _stuck_s: float = 0.0
var _horn_wait: float = 0.0
var _distance_m: float = 0.0
var _hits: int = 0

func _ready() -> void:
	_run.call_deferred()

func _env(key: String, fallback: float) -> float:
	return float(OS.get_environment(key)) if OS.has_environment(key) else fallback

func _run() -> void:
	_rng.seed = int(_env("CLIP_SEED", 7.0))
	seed(_rng.seed)
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.settings["first_ride_done"] = true
	GameState.shift_minute = _env("CLIP_MINUTE", 1050.0)
	# The developer panel must never appear in footage.
	for n: Node in FrameGuard.get_children():
		if n.get_script() != null and str((n.get_script() as Script).resource_path).contains("devtools"):
			n.queue_free()
	var city: Node = (load(CITY) as PackedScene).instantiate()
	add_child(city)
	for i: int in 120:
		await get_tree().physics_frame
	_auto = city.get_node("AutoRickshaw") as AutoRickshawController
	_traffic = city.get_node("ChennaiTrafficManager") as ChennaiTrafficManager
	_camera = city.get_node("CameraRig") as CameraRig
	var overlay: Node = city.get_node_or_null("DebugOverlay") # FPS / draw-call text
	if overlay != null:
		overlay.queue_free()
	_build_path(SignalBus.current_road_graph)
	if _path.size() < 10:
		push_error("No route to drive")
		get_tree().quit(1)
		return
	var dir: Vector3 = (_path[3] - _path[0]).normalized()
	SignalBus.teleport_requested.emit(Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), _path[0] + Vector3.UP * 0.8))
	SignalBus.player_collision.connect(func(_i: float) -> void: _hits += 1)
	for i: int in 60:
		await get_tree().physics_frame
	var frames: int = int(_env("CLIP_SECONDS", 30.0)) * FPS
	var last: Vector3 = _auto.global_position
	for f: int in frames:
		_drive(1.0 / FPS, f)
		await get_tree().physics_frame
		_distance_m += _auto.global_position.distance_to(last)
		last = _auto.global_position
	print("CLIP distance=%.0fm hits=%d speed=%.0f" % [_distance_m, _hits, _auto.current_speed_kmh])
	get_tree().quit()

## Left-lane route (India drives on the left) from the Mylapore stand to a far point.
func _build_path(graph: RoadGraph) -> void:
	var start: Vector3 = _auto.global_position
	var best: Dictionary = {}
	for i: int in 24:
		var angle: float = TAU * float(i) / 24.0
		var route: Dictionary = graph.find_route(start, start + Vector3(cos(angle), 0.0, sin(angle)) * 450.0)
		if not bool(route.get("ok", false)):
			continue
		# Prefer a long route with few sharp corners: it films better.
		var pts: PackedVector3Array = route["points"]
		var turning: float = 0.0
		for k: int in range(1, pts.size() - 1):
			turning += (pts[k] - pts[k - 1]).angle_to(pts[k + 1] - pts[k])
		var score: float = minf(float(route["length"]), 600.0) - turning * 40.0
		if best.is_empty() or score > float(best["score"]):
			best = {"score": score, "route": route}
	if best.is_empty():
		return
	var route: Dictionary = best["route"]
	var raw: PackedVector3Array = route["points"]
	var starts: PackedInt32Array = route["step_starts"]
	var steps: Array = route["steps"]
	var step: int = 0
	for k: int in raw.size() - 1:
		while step < starts.size() - 1 and k >= starts[step + 1]:
			step += 1
		var seg: Vector3 = raw[k + 1] - raw[k]
		if seg.length() < 0.05:
			continue
		var fwd: Vector3 = seg.normalized()
		var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
		var offset: float = graph.sub_lane_offset(int(steps[step][0]), int(steps[step][1]), 0) * 0.6
		var count: int = ceili(seg.length() / ROUTE_STEP_M)
		for j: int in count:
			_path.append(raw[k] + seg * (float(j) / float(count)) + left * offset)

func _drive(delta: float, frame: int) -> void:
	var pos: Vector3 = _auto.global_position
	var fwd: Vector3 = -_auto.global_basis.z
	for k: int in range(_at, mini(_at + 12, _path.size())):
		if pos.distance_squared_to(_path[k]) < pos.distance_squared_to(_path[_at]):
			_at = k
	var speed: float = maxf(_auto.current_speed_kmh, 0.0) / 3.6
	var aim: Vector3 = _path[mini(_at + 2 + int(speed * 0.35), _path.size() - 1)] - pos
	var error: float = Vector2(fwd.x, fwd.z).angle_to(Vector2(aim.x, aim.z)) # + = target on the right
	var wobble: float = sin(float(frame) * 0.021) * 0.02 + sin(float(frame) * 0.057) * 0.01
	var want_steer: float = clampf(-error * 1.7 + wobble, -1.0, 1.0)
	_steer = move_toward(lerpf(_steer, want_steer, 1.0 - exp(-8.0 * delta)), want_steer, delta * 0.2)
	# Decide speed a few times a second, like a person glancing, not every frame.
	if frame % 12 == 0:
		_target_kmh = _wanted_speed(pos, fwd)
	var diff: float = _target_kmh - _auto.current_speed_kmh
	var want_throttle: float = clampf(diff / 8.0, 0.0, 0.85)
	var want_brake: float = clampf(-diff / 10.0, 0.0, 1.0) if diff < -2.0 or _target_kmh < 1.0 else 0.0
	if _target_kmh < 1.0 and _auto.current_speed_kmh < 2.0:
		want_brake = 0.0 # holding brake at a stop would select reverse
	_throttle = move_toward(_throttle, want_throttle, delta * 1.8)
	_brake = move_toward(_brake, want_brake, delta * 3.5)
	_press("steer_left", maxf(_steer, 0.0))
	_press("steer_right", maxf(-_steer, 0.0))
	_press("accelerate", _throttle)
	_press("brake", _brake)
	# Engine stalled: pull the kick-start in a steady rhythm.
	if _auto.is_engine_stalled:
		_press("kick_start", 1.0 if frame % 45 < 4 else 0.0)
	# Blocked: honk the way a Chennai driver would.
	_stuck_s = _stuck_s + delta if _auto.current_speed_kmh < 2.0 else 0.0
	_horn_wait -= delta
	var honk: bool = _stuck_s > 1.5 and _horn_wait <= 0.0
	if honk:
		_horn_wait = _rng.randf_range(2.0, 4.0)
	_press("horn", 1.0 if honk else 0.0)
	# One look from the driver's seat mid-clip, then back to the chase view.
	var total: int = int(_env("CLIP_SECONDS", 30.0)) * FPS
	if frame == total * 45 / 100:
		_camera.cycle_mode() # chase -> cockpit
	elif frame == total * 70 / 100:
		_camera.cycle_mode() # cockpit -> top-down -> chase, in one frame
		_camera.cycle_mode()

func _wanted_speed(pos: Vector3, fwd: Vector3) -> float:
	var want: float = CRUISE_KMH + _rng.randf_range(-3.0, 3.0)
	# Slow for bends ahead.
	if _at + 8 < _path.size():
		var now: Vector3 = _path[_at + 2] - _path[_at]
		var later: Vector3 = _path[_at + 8] - _path[_at + 6]
		want = minf(want, lerpf(CRUISE_KMH, 11.0, clampf(now.angle_to(later) / 1.2, 0.0, 1.0)))
	# Slow for whatever is in the way.
	var right: Vector3 = fwd.cross(Vector3.UP)
	for v: TrafficVehicleAI in _traffic.pool:
		if not v.is_visible_in_tree():
			continue
		var to: Vector3 = v.global_position - pos
		var ahead: float = to.dot(fwd)
		if ahead > 0.0 and ahead < 18.0 and absf(to.dot(right)) < 1.6:
			want = minf(want, maxf(0.0, (ahead - 5.0) * 2.2))
	want = minf(want, _signal_speed(pos, fwd))
	if _at >= _path.size() - 6:
		want = 0.0
	return want

## Stop at the line for amber and red, so no traffic fine appears in the footage.
func _signal_speed(pos: Vector3, fwd: Vector3) -> float:
	var graph: RoadGraph = _traffic.graph
	var road: Dictionary = graph.closest_point(pos)
	var edge_id: int = int(road["edge"])
	if edge_id < 0:
		return CRUISE_KMH
	var edge: RoadGraph.Edge = graph.edges[edge_id]
	var forward: bool = graph.sample(edge_id, float(road["s"]), 1)[1].dot(fwd) > 0.0
	var node: int = edge.b if forward else edge.a
	if not _traffic.is_signal_junction(node) or _traffic.approach_light(node, edge_id) == ChennaiTrafficManager.Light.GREEN:
		return CRUISE_KMH
	var gap: float = (edge.length - float(road["s"]) if forward else float(road["s"])) - _traffic.signal_stop_back(node)
	if gap < 0.0 or gap > 25.0:
		return CRUISE_KMH
	return maxf(0.0, (gap - 1.5) * 1.6)

func _press(action: String, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, minf(strength, 1.0))
	elif Input.is_action_pressed(action):
		Input.action_release(action)
