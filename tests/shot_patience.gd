extends Node
## Dev-only: the passenger's warnings, the police call and the walk-out.
## SHOT_OUT=/tmp/prefix xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shot_patience.tscn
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
	savari.start_haggle(savari.spawn_hail_at(auto.global_transform * Vector3(-2.6, 0.0, -2.0), load("res://data/passengers/tnagar_shopper.tres") as PassengerArchetype))
	await _frames(5)
	SignalBus.haggle_choice_made.emit(0)
	await _frames(330)
	savari.set_physics_process(false)
	for lvl: int in [1, 2, 3, 4]:
		savari.patience.level = lvl as RidePatience.Level
		savari.patience.cause = "stray"
		savari._warn()
		await _frames(20)
		await _save(out + "_%d.png" % lvl)
	await _frames(240)
	savari.walk_out()
	await _frames(45)
	await _save(out + "_5.png")
	get_tree().quit()

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
