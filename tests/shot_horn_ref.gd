extends Node3D
## Dev-only: orthographic right-side / front / three-quarter views of the right A-pillar with a
## 10 cm grid of tick marks, to place the bulb horn. SHOT_OUT=/tmp/h.png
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
	model.driver.visible = OS.has_environment("SHOT_DRIVER")
	var charms: AutoCharms = AutoCharms.new()
	charms.forced_charm = int(OS.get_environment("SHOT_CHARM")) if OS.has_environment("SHOT_CHARM") else 0
	model.add_child(charms)
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.make_current()
	var c: Vector3 = Vector3(0.45, 0.45, -0.6)
	var views: Array = [[Vector3(1, 0, 0), "ortho", 1.3], [Vector3(0, 0, -1) * -1, "ortho", 1.3], [Vector3(0.8, 0.25, 0.6), "persp", 0.0], [Vector3(0.9, 0.2, -0.6), "persp", 0.0]]
	var shots: Array[Image] = []
	for v: Array in views:
		var dir: Vector3 = (v[0] as Vector3).normalized()
		if v[1] == "ortho":
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = v[2] as float
		else:
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 35.0
		cam.global_position = model.global_transform * (c + dir * (2.0 if v[1] == "ortho" else 0.75))
		cam.look_at(model.global_transform * c, Vector3.UP)
		for i: int in 6:
			await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(640, 360)
		shots.append(img)
	var out: Image = Image.create(1280, 720, false, shots[0].get_format())
	for i: int in 4:
		out.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
	out.save_png(OS.get_environment("SHOT_OUT") if OS.has_environment("SHOT_OUT") else "/tmp/horn_ref.png")
	get_tree().quit()
