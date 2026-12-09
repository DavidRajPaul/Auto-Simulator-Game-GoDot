extends Node3D
## Dev-only: the three dashboard charms from the driver's seat, looking through the windscreen
## (cockpit view) and from the front, stacked 2x3. Run:
## SHOT_OUT=/tmp/charms.png xvfb-run godot --path . res://tests/shot_charms.tscn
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
	var charms: AutoCharms = AutoCharms.new()
	charms.forced_charm = 0
	model.add_child(charms)
	var cam: Camera3D = Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.make_current()
	var shots: Array[Image] = []
	for view: int in 2:
		for charm: int in [1, 2, 3]:
			charms.set_charm(charm)
			var focus: Vector3 = model.global_transform * (Vector3(0.1, -0.745 + 1.4, -0.62) if view == 0 else Vector3(0.1, -0.745 + 1.4, -0.62))
			var dir: Vector3 = Vector3(0.1, 0.18, 1.0) if view == 0 else Vector3(0.35, 0.12, -1.0)
			cam.position = focus + dir.normalized() * (0.75 if view == 0 else 0.95)
			cam.look_at(focus, Vector3.UP)
			var g: float = float(OS.get_environment("SHOT_G")) if OS.has_environment("SHOT_G") else 0.0
			for i: int in 40:
				charms.apply_dynamics(g, 0.0, 0.0)
				charms.step(AutoCharms.STEP * 3.0)
				await get_tree().process_frame
			var img: Image = get_viewport().get_texture().get_image()
			img.resize(427, 360)
			shots.append(img)
			if view == 0:
				print("charm %d triangles %d" % [charm, charms.triangle_count])
	var out: Image = Image.create(1281, 720, false, shots[0].get_format())
	for i: int in 6:
		out.blit_rect(shots[i], Rect2i(0, 0, 427, 360), Vector2i((i % 3) * 427, (i / 3) * 360))
	out.save_png(OS.get_environment("SHOT_OUT") if OS.has_environment("SHOT_OUT") else "/tmp/charms.png")
	get_tree().quit()
