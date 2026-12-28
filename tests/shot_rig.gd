extends Node3D
## Screenshots of the rigged auto in the game (run under xvfb): -- <outdir>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 90:
		await get_tree().process_frame
	var auto: AutoRickshawController = city.find_child("AutoRickshaw", true, false) as AutoRickshawController
	var model: AutoRickshawModel = auto.get_node("Model") as AutoRickshawModel
	GameState.set_style(2, "TN 09 CK 4242", "நம்ம ஆட்டோ")
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	for v: Array in [["front", Vector3(-2.2, 0.9, -3.0), Vector3(0, 0, 0), 0.0, false], ["rear", Vector3(2.0, 0.8, 3.2), Vector3(0, 0, 0), 0.0, false],
			["turn_brake", Vector3(-1.4, 0.7, -3.0), Vector3(0, -0.1, -0.6), 1.0, true], ["driver", Vector3(-0.05, 0.80, -0.05), Vector3(0, 0.3, -0.95), 1.0, false],
			["cutaway", Vector3(-2.6, 0.55, -0.55), Vector3(0, -0.1, -0.55), -1.0, false]]:
		auto.freeze = true
		if float(v[3]) > 0.0:
			Input.action_press("steer_left")
		elif float(v[3]) < 0.0:
			Input.action_press("steer_right")
		if v[4]:
			Input.action_press("brake")
			auto.set_indicator(-1)
		if v[0] == "driver":
			SignalBus.camera_mode_changed.emit("Cockpit")
			SignalBus.wiper_toggled.emit(true)
		for i: int in 34:
			await get_tree().process_frame
		if v[4]:
			while not auto.indicator_lamp_on:
				await get_tree().process_frame
		cam.global_position = auto.global_transform * (v[1] as Vector3)
		cam.look_at(auto.global_transform * (v[2] as Vector3))
		cam.fov = 75.0 if v[0] == "driver" else 50.0
		cam.current = true
		for i: int in 6:
			cam.current = true
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + str(v[0]) + ".png")
		for a: String in ["steer_left", "steer_right", "brake"]:
			Input.action_release(a)
		auto.set_indicator(0)
		SignalBus.camera_mode_changed.emit("Chase")
	get_tree().quit()
