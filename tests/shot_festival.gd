extends Node
## Dev-only: a Mylapore street during a festival. FEST=pongal|deepavali SHOT_OUT=/tmp/f.png
## xvfb-run godot --path . res://tests/shot_festival.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.settings["first_ride_done"] = true
	GameState.festival_override = OS.get_environment("FEST")
	GameState.shift_minute = 1000.0
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 240:
		await get_tree().physics_frame
	var overlay: Node = city.get_node_or_null("DebugOverlay")
	if overlay != null:
		overlay.queue_free()
	var auto: Node3D = city.get_node("AutoRickshaw") as Node3D
	for c: Node in city.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.fov = 70.0
	cam.current = true
	cam.global_position = auto.global_position + Vector3(0, 2.2, 0) + auto.global_basis.z * 4.0
	cam.look_at(auto.global_position + Vector3(0, 4.5, 0) - auto.global_basis.z * 30.0)
	for i: int in 30:
		cam.current = true
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT"))
	get_tree().quit()
