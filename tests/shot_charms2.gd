extends Node3D
## Dev-only: garland and bulb horn seen from the cockpit camera's eye, and the horn close up
## (rest / squeezed). SHOT_OUT=/tmp/c2.png xvfb-run godot --path . res://tests/shot_charms2.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.72, 0.82)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var model: AutoRickshawModel = AutoRickshawModel.new()
	add_child(model)
	model.driver.visible = false # the cockpit camera hides him too
	var charms: AutoCharms = AutoCharms.new()
	charms.forced_charm = 0
	model.add_child(charms)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 75.0
	cam.near = 0.05
	add_child(cam)
	cam.make_current()
	var shots: Array[Image] = []
	var specs: Array = [[AutoCharms.GARLAND, false, 0], [AutoCharms.BULB_HORN, false, 0], [AutoCharms.BULB_HORN, false, 1], [AutoCharms.BULB_HORN, true, 1]]
	for sp: Array in specs:
		charms.set_charm(sp[0] as int)
		var close: bool = (sp[2] as int) == 1
		if close:
			var focus: Vector3 = model.global_transform * (AutoCharms.BULB_MOUNT + Vector3(0.12, 0.0, 0.0))
			cam.fov = 40.0
			cam.global_position = focus + Vector3(0.3, 0.45, 0.9)
			cam.look_at(focus, Vector3.UP)
		else:
			cam.fov = 75.0
			cam.global_position = model.global_transform * Vector3(0.0, 0.58, -0.25)
			cam.look_at(model.global_transform * Vector3(0.0, 0.45, -3.0), Vector3.UP)
		if sp[1] as bool:
			charms.squeeze()
			charms.step(AutoCharms.BULB_SQUEEZE_S * 0.25)
		for i: int in 6:
			await get_tree().process_frame
			if sp[1] as bool:
				charms._squeeze = 0.75
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(640, 360)
		shots.append(img)
		print("charm %d triangles %d draws %d" % [sp[0], charms.triangle_count, charms.draw_calls])
	var out: Image = Image.create(1280, 720, false, shots[0].get_format())
	for i: int in 4:
		out.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
	out.save_png(OS.get_environment("SHOT_OUT") if OS.has_environment("SHOT_OUT") else "/tmp/charms2.png")
	get_tree().quit()
