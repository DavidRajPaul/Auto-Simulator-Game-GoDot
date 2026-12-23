extends Node
## Dev-only: a filmstrip of boarding and getting out, the "Turn around" prompt, and the
## passenger's reactions. SHOT_OUT=/tmp/prefix xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shot_ride_guide.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	get_window().size = Vector2i(1280, 576)
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.settings["quest_lesson_done"] = true
	GameState.shift_minute = 660.0
	if OS.has_environment("SHOT_LANG"):
		GameState.set_setting("language", OS.get_environment("SHOT_LANG"))
	var out: String = OS.get_environment("SHOT_OUT")
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	await _frames(80)
	var auto: AutoRickshawController = city.get_node("AutoRickshaw") as AutoRickshawController
	var savari: SavariManager = city.get_node("SavariManager") as SavariManager
	var own: Camera3D = get_viewport().get_camera_3d()
	var cam: Camera3D = Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	var t: Transform3D = auto.global_transform
	var h: Dictionary = savari.spawn_hail_at(t * Vector3(-2.6, 0.0, -3.4), load("res://data/passengers/tnagar_shopper.tres") as PassengerArchetype)
	savari.start_haggle(h)
	await _frames(5)
	# A destination behind the auto, by any road.
	var graph: RoadGraph = SignalBus.current_road_graph
	savari.destination = {"name": "Mylapore Tank", "kind": "street", "pos": graph.sample(int(graph.closest_point(t * Vector3(0, 0, 420.0))["edge"]), 5.0, 1)[0]}
	savari.route = graph.find_route(auto.global_position, savari.destination["pos"])
	SignalBus.haggle_choice_made.emit(0)
	cam.look_at_from_position(t * Vector3(-4.6, 1.3, -2.6), t * Vector3(-0.3, 0.2, 0.0))
	cam.current = true
	for i: int in 8:
		await _save(out + "_in_%d.png" % i)
		await _frames(24)
	own.current = true
	# Same spot, facing the other way: the route is now behind.
	savari.set_physics_process(false)
	var there: Transform3D = auto.global_transform
	SignalBus.teleport_requested.emit(Transform3D(Basis(Vector3.UP, PI) * there.basis, there.origin + Vector3(0, 0.2, 0)))
	await _frames(70)
	savari._guide_go()
	savari._on_route_behind(true)
	await _frames(20)
	await _save(out + "_turnaround.png")
	SignalBus.teleport_requested.emit(there)
	await _frames(60)
	savari._react("brake")
	savari.feel.value = 0.62
	SignalBus.ride_updated.emit({"destination": "Mylapore Tank", "remaining_m": 900.0, "time_left_s": 170.0, "comfort": 0.62, "fare": 45, "near_misses": 0, "archetype": "x"})
	await _frames(25)
	await _save(out + "_brake.png")
	savari._react("close")
	SignalBus.hint_requested.emit("", 0.0)
	savari.feel.value = 0.2
	SignalBus.ride_updated.emit({"destination": "Mylapore Tank", "remaining_m": 700.0, "time_left_s": 150.0, "comfort": 0.2, "fare": 45, "near_misses": 1, "archetype": "x"})
	await _frames(25)
	await _save(out + "_close.png")
	cam.current = true
	savari.passenger.alight()
	for i: int in 4:
		await _frames(18)
		await _save(out + "_out_%d.png" % i)
	get_tree().quit()

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
