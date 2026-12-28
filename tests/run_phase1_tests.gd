extends Node
## Phase 1 headless verification suite. Runs as a scene (not `-s`) so autoload
## globals such as SignalBus resolve when game scripts compile.
## Run:  godot --headless --path . --fixed-fps 60 res://tests/run_phase1_tests.tscn
## Exit code 0 = all passed, 1 = at least one failure.

const MAIN_SCENE: String = "res://scenes/main_phase1_greybox.tscn"
const REQUIRED_RESOURCES: PackedStringArray = [
	"res://autoloads/SignalBus.gd",
	"res://autoloads/GameState.gd",
	"res://data/vehicles/VehicleStats.gd",
	"res://data/vehicles/Bajaj_RE_4S.tres",
	"res://data/passengers/PassengerArchetype.gd",
	"res://scripts/vehicle/AutoRickshawController.gd",
	"res://scripts/vehicle/CameraRig.gd",
	"res://scripts/traffic/ChennaiTrafficManager.gd",
	"res://scripts/traffic/TrafficVehicleAI.gd",
	"res://scripts/ui/TouchHUD.gd",
	"res://scenes/vehicles/auto_rickshaw.tscn",
	"res://scenes/traffic/ai_traffic_vehicle.tscn",
	"res://scenes/ui/touch_hud.tscn",
	MAIN_SCENE,
]

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Phase 1 tests ===")
	await get_tree().process_frame
	_test_resources_load()
	_test_vehicle_stats()
	_test_meter_fare()

	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	var auto: AutoRickshawController = main.get_node("AutoRickshaw") as AutoRickshawController
	var traffic: ChennaiTrafficManager = main.get_node("ChennaiTrafficManager") as ChennaiTrafficManager
	await _physics(30)

	_test_traffic_pool(traffic, auto)
	var child_count_before: int = traffic.get_child_count()

	# Physics tests run on an empty road so traffic can't interfere.
	_park_all(traffic)
	await _physics(90) # let suspension settle
	_check("Auto settles on 3 wheels", auto.wheels_grounded == 3, "grounded=%d" % auto.wheels_grounded)
	_test_gear_shift_safety(auto)
	await _test_acceleration(auto)
	await _test_steering_roll(auto)
	await _reset_auto(auto)
	await _test_feel_targets(auto)
	await _reset_auto(auto)
	await _test_no_spin(auto)
	await _reset_auto(auto)
	await _test_horn(traffic, auto)
	await _test_water_stall_and_kick_start(auto)
	_test_passenger_mass(auto)
	await _test_audio(auto)
	_test_model(auto)
	_test_proportions()
	_check("No traffic instantiate/free during driving", traffic.get_child_count() == child_count_before,
		"children %d -> %d" % [child_count_before, traffic.get_child_count()])

	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

# --- Tests -----------------------------------------------------------------

func _test_gear_shift_safety(auto: AutoRickshawController) -> void:
	# No movement required: gear shift limit must reject a moving trike and
	# permit a stationary change. Restore drive before acceleration tests.
	var saved_speed: float = auto.current_speed_kmh
	auto.current_speed_kmh = AutoRickshawController.GEAR_SHIFT_MAX_KMH + 0.5
	_check("Reject reverse shift while moving", not auto.set_gear(AutoRickshawController.GEAR_REVERSE)
		and auto.gear == AutoRickshawController.GEAR_DRIVE)
	auto.current_speed_kmh = 0.0
	_check("Allow reverse shift when stationary", auto.set_gear(AutoRickshawController.GEAR_REVERSE)
		and auto.gear == AutoRickshawController.GEAR_REVERSE)
	_check("Restore drive gear", auto.set_gear(AutoRickshawController.GEAR_DRIVE))
	auto.current_speed_kmh = saved_speed

func _test_resources_load() -> void:
	for path: String in REQUIRED_RESOURCES:
		_check("Loads " + path, ResourceLoader.load(path) != null)

func _test_vehicle_stats() -> void:
	var s: VehicleStats = load("res://data/vehicles/Bajaj_RE_4S.tres") as VehicleStats
	_check("Bajaj_RE_4S is VehicleStats", s != null)
	if s == null:
		return
	_check("Front steer angle is 45°", is_equal_approx(s.max_steer_angle_deg, 45.0))
	_check("Rear-biased centre of mass", s.center_of_mass_offset.is_equal_approx(Vector3(0.0, -0.25, 0.35)))
	_check("Two-wheel tilt window 12–18°", is_equal_approx(s.two_wheel_tilt_min_deg, 12.0) and is_equal_approx(s.max_safe_roll_angle_deg, 18.0))

func _test_meter_fare() -> void:
	var gs: Node = get_node("/root/GameState")
	_check("Meter: 1 km = ₹50", int(gs.call("calculate_meter_fare", 1.0)) == 50)
	_check("Meter: 5 km = ₹130", int(gs.call("calculate_meter_fare", 5.0)) == 130)
	_check("Meter: 5 km night = ₹195", int(gs.call("calculate_meter_fare", 5.0, true)) == 195)

func _test_traffic_pool(traffic: ChennaiTrafficManager, auto: AutoRickshawController) -> void:
	_check("Traffic pool is 18", traffic.pool.size() == ChennaiTrafficManager.MAX_POOL)
	var active: Array[TrafficVehicleAI] = traffic.active_vehicles()
	_check("Active traffic ≤ 18", active.size() <= 18 and active.size() > 0, "active=%d" % active.size())
	var far: int = 0
	for v: TrafficVehicleAI in active:
		if v.global_position.distance_to(auto.global_position) > ChennaiTrafficManager.RECYCLE_RADIUS_M:
			far += 1
	_check("All active traffic within 120 m", far == 0, "far=%d" % far)

func _test_acceleration(auto: AutoRickshawController) -> void:
	Input.action_press("accelerate")
	var airborne_front_frames: int = 0
	for i: int in 240: # 4.0 s at 60 Hz
		await get_tree().physics_frame
		if not auto.front_wheel_ray.is_colliding():
			airborne_front_frames += 1
	Input.action_release("accelerate")
	_check("No wheelie under full throttle", airborne_front_frames < 6, "front airborne %d frames" % airborne_front_frames)
	_check("Throttle 4 s → ≥ 35 km/h", auto.current_speed_kmh >= 35.0, "%.1f km/h" % auto.current_speed_kmh)
	_check("Top speed respected", auto.current_speed_kmh <= auto.stats.max_speed_kmh + 3.0, "%.1f km/h" % auto.current_speed_kmh)

func _test_steering_roll(auto: AutoRickshawController) -> void:
	# Bring speed to ~30 km/h.
	Input.action_press("brake")
	var guard: int = 0
	while auto.current_speed_kmh > 31.0 and guard < 600:
		await get_tree().physics_frame
		guard += 1
	Input.action_release("brake")
	var start_speed: float = auto.current_speed_kmh
	var max_roll: float = 0.0
	Input.action_press("steer_right", 1.0)
	for i: int in 180:
		await get_tree().physics_frame
		max_roll = maxf(max_roll, auto.current_roll_deg)
	Input.action_release("steer_right")
	_check("Full steer at ~30 km/h: roll < 22°", max_roll < 22.0, "start %.1f km/h, max roll %.1f°" % [start_speed, max_roll])
	_check("Auto still upright after turn", auto.global_transform.basis.y.y > 0.8)

## GDD/tech-spec feel targets: 0–45 km/h within 6 s, ~2.4 m U-turn radius,
## hard turn at 45 km/h stays upright.
func _test_feel_targets(auto: AutoRickshawController) -> void:
	var t45: float = -1.0
	Input.action_press("accelerate")
	for i: int in 420:
		await get_tree().physics_frame
		if auto.current_speed_kmh >= 45.0:
			t45 = i / 60.0
			break
	Input.action_release("accelerate")
	_check("0–45 km/h within 6 s", t45 > 0.0 and t45 <= 6.0, "%.2f s" % t45)
	_check("0–45 km/h not arcade-instant (≥ 3 s)", t45 >= 3.0, "%.2f s" % t45)

	# Hard turn at 45 km/h: stays upright, roll < 22°.
	Input.action_press("steer_left", 1.0)
	var max_roll: float = 0.0
	for i: int in 180:
		await get_tree().physics_frame
		max_roll = maxf(max_roll, auto.current_roll_deg)
	Input.action_release("steer_left")
	_check("Hard turn at 45 km/h: roll < 22° and upright", max_roll < 22.0 and auto.global_transform.basis.y.y > 0.8, "max roll %.1f°" % max_roll)

	# Low-speed U-turn radius.
	await _reset_auto(auto)
	while auto.current_speed_kmh < 10.0:
		Input.action_press("accelerate", 1.0)
		await get_tree().physics_frame
	Input.action_release("accelerate")
	Input.action_press("steer_right", 1.0)
	var pts: Array[Vector3] = []
	for i: int in 240:
		Input.action_press("accelerate", 0.4) if auto.current_speed_kmh < 10.0 else Input.action_release("accelerate")
		await get_tree().physics_frame
		if i > 60:
			pts.append(auto.global_position)
	Input.action_release("steer_right")
	Input.action_release("accelerate")
	var centre: Vector3 = Vector3.ZERO
	for p: Vector3 in pts:
		centre += p
	centre /= float(pts.size())
	var radius: float = 0.0
	for p: Vector3 in pts:
		radius += Vector2(p.x - centre.x, p.z - centre.z).length()
	radius /= float(pts.size())
	_check("U-turn radius at 10 km/h ≈ 2.4 m (1.5–3.2)", radius >= 1.5 and radius <= 3.2, "%.2f m" % radius)

## Dec 23 tester report: "it skids and spins around". ACCEL held + a full-lock tap used to slide
## the auto past 100 deg. Better tyres must also really turn tighter (they changed nothing).
func _test_no_spin(auto: AutoRickshawController) -> void:
	var stock: float = auto.stats.tyre_grip
	var turned: Array[float] = []
	for grip: float in [1.0, 1.18]:
		auto.stats.tyre_grip = grip
		for kmh: float in [30.0, 55.0]:
			await _reset_auto(auto)
			auto.linear_velocity = -auto.global_transform.basis.z * (kmh / 3.6)
			Input.action_press("accelerate")
			await _physics(6)
			Input.action_press("steer_left")
			var slip: float = 0.0
			var yaw: float = auto.global_rotation.y
			var turn: float = 0.0
			for i: int in 120:
				await get_tree().physics_frame
				if i < 60:
					turn += angle_difference(yaw, auto.global_rotation.y)
					yaw = auto.global_rotation.y
				var v: Vector3 = Vector3(auto.linear_velocity.x, 0.0, auto.linear_velocity.z)
				var f: Vector3 = -auto.global_transform.basis.z
				f.y = 0.0
				if v.length() > 2.0:
					slip = maxf(slip, rad_to_deg(f.angle_to(v)))
			Input.action_release("steer_left")
			Input.action_release("accelerate")
			turned.append(rad_to_deg(turn))
			_check("Hard turn on the throttle at %.0f km/h (grip %.2f) never spins" % [kmh, grip], slip < 25.0 and auto.global_transform.basis.y.y > 0.8, "slide %.0f deg" % slip)
	auto.stats.tyre_grip = stock
	_check("It still turns well at 30 km/h", turned[0] > 35.0, "%.0f deg in 1 s" % turned[0])
	_check("Better tyres turn tighter", turned[2] > turned[0] * 1.08 and turned[3] > turned[1] * 1.08, str(turned))

func _test_horn(traffic: ChennaiTrafficManager, auto: AutoRickshawController) -> void:
	_park_all(traffic)
	# Greybox graph: edge 0 runs +Z → -Z, one-way, 6 sub-lanes. s = distance from z=+1500.
	var player_s: float = ChennaiTrafficManager.GREYBOX_LENGTH_M * 0.5 - auto.global_position.z
	var lane: int = traffic.sub_lane_at(0, 1, auto.global_position)
	var bike: TrafficVehicleAI = _first_of(traffic, TrafficVehicleAI.Archetype.TWO_WHEELER)
	var bus: TrafficVehicleAI = _first_of(traffic, TrafficVehicleAI.Archetype.MTC_BUS)
	traffic.place_vehicle(bike, 0, player_s + 10.0, 1, lane)
	bike.cruise_speed_mps = 0.0
	bike.current_speed_mps = 0.0
	var bus_lane: int = 0 if lane >= 3 else 5
	traffic.place_vehicle(bus, 0, player_s + 14.0, 1, bus_lane)
	bus.cruise_speed_mps = 0.0
	bus.current_speed_mps = 0.0
	auto.stats.horn_tier = 1 # starter has the bulb horn (tier 0); this checks the twin horn
	await _physics(2)
	Input.action_press("horn")
	await _physics(1)
	Input.action_release("horn")
	await _physics(60)
	_check("Horn (tier 1): two-wheeler within 18 m shifts sub-lane", bike.sub_lane != lane, "lane %d -> %d" % [lane, bike.sub_lane])
	_check("Horn (tier 1): MTC bus ignores twin horn", bus.sub_lane == bus_lane)
	_check("AI faces its direction of travel", (-bike.global_transform.basis.z).dot(Vector3.FORWARD) > 0.99)
	_park_all(traffic)

func _test_water_stall_and_kick_start(auto: AutoRickshawController) -> void:
	var bus: Node = get_node("/root/SignalBus")
	bus.emit_signal("water_depth_changed", 0.35)
	await _physics(3)
	_check("Deep water at low revs stalls the engine", auto.is_engine_stalled)
	bus.emit_signal("water_depth_changed", 0.0)
	for i: int in auto.stats.kick_start_pulls_needed:
		Input.action_press("kick_start")
		await _physics(1)
		Input.action_release("kick_start")
		await _physics(2)
	_check("Kick-start restarts the engine", not auto.is_engine_stalled)

func _test_passenger_mass(auto: AutoRickshawController) -> void:
	var bus: Node = get_node("/root/SignalBus")
	bus.emit_signal("passenger_boarded", 3, 45.0)
	var expected: float = auto.stats.base_mass_kg + 3.0 * auto.stats.passenger_mass_kg + 45.0
	_check("Passengers + luggage add mass", is_equal_approx(auto.mass, expected), "%.1f kg" % auto.mass)
	_check("Load shifts CoM rearward", auto.center_of_mass.z > auto.stats.center_of_mass_offset.z)
	bus.emit_signal("passenger_alighted")
	_check("Alighting restores base mass", is_equal_approx(auto.mass, auto.stats.base_mass_kg))

func _test_audio(auto: AutoRickshawController) -> void:
	var audio: VehicleAudio = auto.get_node_or_null("VehicleAudio") as VehicleAudio
	_check("VehicleAudio present on auto prefab", audio != null)
	if audio == null:
		return
	var engine: AudioStreamPlayer3D = audio.get_node("Engine") as AudioStreamPlayer3D
	var horn: AudioStreamPlayer3D = audio.get_node("Horn") as AudioStreamPlayer3D
	# On fire the limping engine keeps coughing under the fire roar (Nov 9); only a wreck kills it.
	audio._set_engine(true)
	audio._set_burning(true)
	_check("On fire the fire roars over a still-running engine", engine.playing and audio._fire.playing)
	audio._set_dead(true)
	_check("Wrecked, the engine goes silent", not engine.playing)
	audio._set_engine(true)
	_check("…and stays silent even after a restart", not engine.playing)
	audio._set_dead(false)
	audio._set_burning(false)
	_check("Engine back and fire out when the fire is put out", engine.playing and not audio._fire.playing)
	# Either the real recorded loop (assets/audio/vehicle, looping OGG) or the procedural fallback.
	var engine_wav: AudioStreamWAV = engine.stream as AudioStreamWAV
	var engine_ogg: AudioStreamOggVorbis = engine.stream as AudioStreamOggVorbis
	var engine_ok: bool = (engine_wav != null and engine_wav.data.size() > 10000 and engine_wav.loop_mode == AudioStreamWAV.LOOP_FORWARD) \
		or (engine_ogg != null and engine_ogg.loop)
	_check("Engine loop generated & looping", engine_ok)
	_check("Horn sample present", horn.stream != null)
	var idle_pitch: float = engine.pitch_scale
	Input.action_press("accelerate")
	await _physics(150)
	Input.action_release("accelerate")
	_check("Engine pitch rises with speed", engine.pitch_scale > idle_pitch + 0.3, "pitch %.2f -> %.2f at %.0f km/h" % [idle_pitch, engine.pitch_scale, auto.current_speed_kmh])

func _test_model(auto: AutoRickshawController) -> void:
	var model: AutoRickshawModel = auto.get_node_or_null("Model") as AutoRickshawModel
	_check("Procedural Bajaj RE body present", model != null and model.body_mesh != null)
	if model == null:
		return
	var tris: int = model.triangle_count()
	for w: String in ["FrontWheelMesh", "RearLeftWheelMesh", "RearRightWheelMesh"]:
		var wm: MeshInstance3D = auto.get_node(w).get_node_or_null("WheelMesh") as MeshInstance3D
		if wm != null:
			tris += (wm.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	_check("Player auto ≤ 6,500 triangles (assets budget)", tris > 500 and tris <= 6500, "%d tris" % tris)
	_check("Body is ≤ 3 surfaces (draw calls)", model.body_mesh.mesh.get_surface_count() <= 3)

## The owner's size rules: the loaded model itself is measured, not the constants.
func _test_proportions() -> void:
	var scene: Node = (load(AutoRickshawModel.REAL_MODEL) as PackedScene).instantiate()
	var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var xf: Transform3D = mi.transform
	var up: Node = mi.get_parent()
	while up != scene:
		xf = (up as Node3D).transform * xf
		up = up.get_parent()
	var all: AABB = xf * mi.mesh.get_aabb()
	var front_points: PackedVector3Array = PackedVector3Array()
	var rear_points: PackedVector3Array = PackedVector3Array()
	for s: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_TEX_UV2] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv2: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		for i: int in verts.size():
			if int(uv2[i].x + 0.5) != 12: # tyre rubber
				continue
			var p: Vector3 = xf * verts[i]
			if int(uv2[i].y + 0.5) == 2:
				front_points.append(p)
			elif p.x > 0.0:
				rear_points.append(p)
	scene.free()
	var front: AABB = _bounds(front_points)
	var rear: AABB = _bounds(rear_points)
	var wheelbase: float = absf(front.get_center().z - rear.get_center().z)
	_check("Auto length matches a real Bajaj RE", absf(all.size.z - AutoRickshawModel.LENGTH_M) < 0.08, "%.2f m" % all.size.z)
	_check("Auto height matches a real Bajaj RE", absf(all.size.y - AutoRickshawModel.HEIGHT_M) < 0.08, "%.2f m" % all.size.y)
	_check("Front tyre is 4.00-8 size", absf(front.size.y - AutoRickshawModel.TYRE_DIAMETER_M) < 0.015, "%.3f m" % front.size.y)
	_check("Rear tyres match the front", absf(rear.size.y - front.size.y) < 0.005, "%.3f m" % rear.size.y)
	_check("Wheelbase in proportion", absf(wheelbase - AutoRickshawModel.WHEELBASE_M) < 0.06, "%.2f m" % wheelbase)

func _bounds(points: PackedVector3Array) -> AABB:
	if points.is_empty():
		return AABB()
	var box: AABB = AABB(points[0], Vector3.ZERO)
	for p: Vector3 in points:
		box = box.expand(p)
	return box

# --- Helpers ---------------------------------------------------------------

func _physics(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame

func _park_all(traffic: ChennaiTrafficManager) -> void:
	traffic.active_count = 0
	for v: TrafficVehicleAI in traffic.pool:
		v.deactivate()

func _first_of(traffic: ChennaiTrafficManager, kind: TrafficVehicleAI.Archetype) -> TrafficVehicleAI:
	for v: TrafficVehicleAI in traffic.pool:
		if v.archetype == kind:
			return v
	return traffic.pool[0]

func _reset_auto(auto: AutoRickshawController) -> void:
	auto.global_transform = Transform3D(Basis.IDENTITY, Vector3(1.1, 1.0, auto.global_position.z))
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	await _physics(60)

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", test_name, ("  (" + detail + ")") if detail != "" else "")
	else:
		_failed += 1
		printerr("  FAIL  ", test_name, ("  (" + detail + ")") if detail != "" else "")
