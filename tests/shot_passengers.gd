extends Node
## Dev-only: every passenger character on the rear bench, from the kerb side, then the boarding
## and in-ride views of one real ride. SHOT_OUT=/tmp/prefix xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shot_passengers.tscn
var _cam: Camera3D

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	get_window().size = Vector2i(1280, 640)
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.shift_minute = 660.0
	var out: String = OS.get_environment("SHOT_OUT")
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	await _frames(80)
	var auto: AutoRickshawController = city.get_node("AutoRickshaw") as AutoRickshawController
	var savari: SavariManager = city.get_node("SavariManager") as SavariManager
	var own: Camera3D = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.fov = 45.0
	add_child(_cam)
	savari.state = SavariManager.State.COOLDOWN
	savari._state_timer = 999.0
	for id: String in ["young_man", "man_casual", "old_man_veshti", "mixamo_ch22", "woman_coat", "girl_churidar", "girl_pavadai", "woman_saree_green", "woman_saree_maroon", "woman_saree_kanchi"]:
		var ch: Node3D = savari._take_character(id)
		savari.add_child(ch)
		savari.passenger.board(ch)
		savari.passenger._climb(auto)
		savari.passenger._sit()
		var t: Transform3D = auto.global_transform
		var hip: Vector3 = (auto.get_node("Model") as Node3D).global_transform * RidePassenger.SEAT_HIP
		_cam.look_at_from_position(hip + t.basis * Vector3(-2.1, 0.45, -1.2), hip + Vector3(0, 0.2, 0))
		_cam.current = true
		await _frames(4)
		await _save(out + "_seat_%s.png" % id)
	savari.passenger.release()
	own.current = true
	savari.state = SavariManager.State.CRUISING
	var f: Vector3 = -auto.global_transform.basis.z
	var side: Vector3 = -auto.global_transform.basis.x
	var h: Dictionary = savari.spawn_hail_at(auto.global_position + side * 3.4 + f * 3.0, load("res://data/passengers/tnagar_shopper.tres") as PassengerArchetype)
	savari.start_haggle(h)
	await _frames(5)
	SignalBus.haggle_choice_made.emit(0)
	await _frames(30)
	await _save(out + "_ride_1_walking.png")
	await _frames(150)
	await _save(out + "_ride_2_seated.png")
	get_tree().quit()

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
