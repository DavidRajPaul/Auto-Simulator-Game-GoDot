extends Node
## Dev-only: what the game's scripts cost per frame in the real city, headless (no GPU work).
## Wall-clock frame time is measured while one system's _process / _physics_process is switched
## off and on in turn (A/B/A/B, so drift cancels); the difference is that system's own cost.
## Physics bodies stay in the world (set_process, not process_mode). PROBE_AT / PROBE_MINUTE as
## for the perf probe.  godot --headless --path . res://tests/probe_cpu.tscn
const WINDOW: int = 120
const ROUNDS: int = 4

var main: Node

func _ready() -> void:
	_run.call_deferred()

func _frame_ms(frames: int) -> float:
	var t0: int = Time.get_ticks_usec()
	for i: int in frames:
		await get_tree().process_frame
	return float(Time.get_ticks_usec() - t0) / 1000.0 / float(frames)

## (process ms per frame, physics ms per step) over `frames` frames.
func _monitors(frames: int) -> Vector2:
	var p: float = 0.0
	var q: float = 0.0
	for i: int in frames:
		await get_tree().process_frame
		p += Performance.get_monitor(Performance.TIME_PROCESS)
		q += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	return Vector2(p, q) * 1000.0 / float(frames)

func _set_on(n: Node, on: bool) -> void:
	n.set_process(on and n.has_method("_process"))
	n.set_physics_process(on and n.has_method("_physics_process"))

func _run() -> void:
	Engine.max_fps = 0
	if OS.has_environment("PROBE_MINUTE"):
		GameState.shift_minute = float(OS.get_environment("PROBE_MINUTE"))
	main = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(main)
	for i: int in 60:
		await get_tree().process_frame
	if OS.has_environment("PROBE_AT"):
		var a: PackedStringArray = OS.get_environment("PROBE_AT").split(",")
		var road: Dictionary = SignalBus.current_road_graph.closest_point(Vector3(float(a[0]), 0, float(a[1])))
		var pd: Array[Vector3] = SignalBus.current_road_graph.sample(int(road["edge"]), float(road["s"]), 1)
		SignalBus.teleport_requested.emit(Transform3D(Basis(Vector3.UP, atan2(-pd[1].x, -pd[1].z)), pd[0] + Vector3.UP * 0.6))
	for i: int in 600:
		await get_tree().process_frame
	print("CPU frame (all on): %.2f ms" % await _frame_ms(300))
	var ph: float = 0.0
	for i: int in 300:
		await get_tree().physics_frame
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("Physics step: %.2f ms  active bodies %d  pairs %d  islands %d" % [ph / 300.0 * 1000.0,
		int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)),
		int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT))])
	print("Process: %.2f ms" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0))
	# Direct timing: call each system's frame function many times in a row (state advances, which
	# is fine for a cost estimate).
	var calls: Array = [
		["ChennaiTrafficManager", "_physics_process"], ["PedestrianManager", "_process"], ["World", "_process"],
		["SavariManager", "_physics_process"], ["World/BirdFlock", "_process"], ["World/ShopPeople", "_process"],
		["QuestMarkers", "_process"], ["World/RainSplashes", "_process"], ["AmbienceAudio", "_process"],
		["CameraRig", "_process"], ["AutoRickshaw", "_physics_process"], ["AutoRickshaw/VehicleAudio", "_process"],
		["TouchHUD", "_process"], ["PassengerHUD", "_process"], ["GarageUI", "_process"], ["QuestHUD", "_process"],
		["QuestDiscovery", "_process"], ["QuestRider", "_process"], ["QuestRider", "_physics_process"], ["QuestPlaces", "_process"],
		["MissionDirector", "_process"], ["MissionDirector", "_physics_process"], ["Atmosphere", "_process"], ["Thunderstorm", "_process"],
		["MonsoonFX", "_process"], ["BusStops", "_process"], ["TrafficPolice", "_process"], ["StreetSigns", "_process"],
		["BuildingBoards", "_process"], ["CartSigns", "_process"], ["RouteLine", "_process"], ["CustomNavigation", "_process"],
		["ServicePoints", "_process"], ["ComfortAssist", "_process"], ["ComfortAssist", "_physics_process"], ["World/StreetLights", "_process"],
		["World/Wind", "_process"], ["DebugOverlay", "_process"], ["QuestStory", "_process"], ["ServicePoints", "_physics_process"],
	]
	for cs: Array in calls:
		var n: Node = main.get_node_or_null(str(cs[0]))
		if n == null:
			n = main.find_child(str(cs[0]).get_file(), true, false)
		if n == null or not n.has_method(str(cs[1])):
			continue
		var t0: int = Time.get_ticks_usec()
		for i: int in 60:
			n.call(str(cs[1]), 1.0 / 60.0)
		var us: float = float(Time.get_ticks_usec() - t0) / 60.0
		if us > 20.0:
			print("  CALL %-28s %-18s %7.0f us" % [str(cs[0]), str(cs[1]), us])
	for c: Node in main.find_children("*", "MiniMap", true, false):
		var t1: int = Time.get_ticks_usec()
		for i: int in 60:
			c.call("_process", 1.0 / 60.0)
		print("  CALL MiniMap _process %7.0f us" % (float(Time.get_ticks_usec() - t1) / 60.0))
	var areas: int = 0
	var monitoring: int = 0
	for a: Node in main.find_children("*", "Area3D", true, false):
		areas += 1
		if (a as Area3D).monitoring:
			monitoring += 1
	var anims: int = 0
	for a: Node in main.find_children("*", "AnimationMixer", true, false):
		if (a as AnimationMixer).active and (a as AnimationMixer).is_inside_tree() and (a.get_parent() as Node3D) != null:
			anims += 1
	var skel: int = main.find_children("*", "Skeleton3D", true, false).size()
	var bodies: int = main.find_children("*", "PhysicsBody3D", true, false).size()
	var rays: int = main.find_children("*", "RayCast3D", true, false).size() + main.find_children("*", "ShapeCast3D", true, false).size()
	print("Areas %d (monitoring %d)  active anim players %d  skeletons %d  bodies %d  ray/shape casts %d  nodes %d" % [areas, monitoring, anims, skel, bodies, rays, get_tree().get_node_count()])
	if OS.has_environment("PROBE_PHYS_ONLY"):
		get_tree().quit()
		return
	var nodes: Array[Node] = []
	for c: Node in main.get_children():
		nodes.append(c)
	var world: Node = main.get_node_or_null("World")
	if world != null:
		for c: Node in world.get_children():
			if not String(c.name).begins_with("Chunk_"):
				nodes.append(c)
	var auto: Node = main.get_node_or_null("AutoRickshaw")
	if auto != null:
		for c: Node in auto.get_children():
			nodes.append(c)
	if OS.has_environment("PROBE_ONLY"):
		var keep: Array[Node] = []
		for nm: String in OS.get_environment("PROBE_ONLY").split(","):
			var x: Node = main.get_node_or_null(nm)
			if x != null:
				keep.append(x)
		nodes = keep
	var rows: Array = []
	for n: Node in nodes:
		if n == auto or n.name in ["WorldEnvironment", "Sun", "CameraRig"]:
			continue
		var on_v: Vector2 = Vector2.ZERO
		var off_v: Vector2 = Vector2.ZERO
		var pm: Node.ProcessMode = n.process_mode
		for r: int in ROUNDS:
			on_v += await _monitors(WINDOW)
			n.process_mode = Node.PROCESS_MODE_DISABLED
			off_v += await _monitors(WINDOW)
			n.process_mode = pm
		var d: Vector2 = (on_v - off_v) / float(ROUNDS)
		rows.append([d.x + d.y * 0.4, str(main.get_path_to(n)), d])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for r: Array in rows:
		var d: Vector2 = r[2]
		if absf(d.x) > 0.08 or absf(d.y) > 0.08:
			print("  %-40s process %+.2f ms   physics %+.2f ms/step" % [str(r[1]), d.x, d.y])
	get_tree().quit()
