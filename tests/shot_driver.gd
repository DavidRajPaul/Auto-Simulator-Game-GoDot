extends Node3D
## Dev-only: the player auto's seated driver from four close angles (left side, right side,
## front 3/4 through the windscreen, top) stacked 2x2 — checks his hands are on the handlebar.
## Run: SHOT_OUT=/tmp/d.png xvfb-run godot --path . res://tests/shot_driver.tscn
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
	var hide: String = OS.get_environment("SHOT_HIDE_BODY")
	var cam: Camera3D = Camera3D.new()
	cam.fov = 35.0
	add_child(cam)
	cam.make_current()
	await get_tree().process_frame
	if hide == "1":
		for c: Node in model.get_children():
			if c != model.driver and c is Node3D:
				(c as Node3D).visible = false
	if OS.get_environment("SHOT_NO_DRIVER") == "1":
		model.driver.visible = false
	var focus: Vector3 = model.driver.global_position + Vector3(0, 0.25, -0.3)
	var dirs: Array[Vector3] = [Vector3(-1, 0.15, 0), Vector3(1, 0.15, 0), Vector3(0.5, 0.3, -1.0), Vector3(0.05, 1.0, 0.01)]
	var dist: float = 2.4
	if OS.get_environment("SHOT_COCKPIT") == "1":
		# Over the driver's shoulder, onto the handlebar; then close side views at grip height.
		focus = model.driver.global_position + Vector3(0, 0.25, -0.45)
		dirs = [Vector3(0.25, 0.9, 0.8), Vector3(-1, 0.1, -0.15), Vector3(1, 0.1, -0.15), Vector3(0.0, 0.35, -1.0)]
		dist = 1.1
	if OS.get_environment("SHOT_GRIP") == "1":
		# Close on the right (throttle) fist: outside, above, front, inside-low.
		focus = model.global_transform * AutoRickshawModel.GRIP_R
		dirs = [Vector3(1, 0.2, 0.1), Vector3(0.2, 1.0, 0.4), Vector3(0.15, 0.1, -1.0), Vector3(-1, -0.2, 0.2)]
		dist = 0.45
		model.real_body.visible = false
	if OS.get_environment("SHOT_POV") == "1":
		# From the driver's eyes and over each shoulder, looking down at the bar, body visible.
		focus = model.global_transform * Vector3(-0.03, AutoRickshawModel.GRIP_R.y, AutoRickshawModel.GRIP_R.z)
		dirs = [Vector3(0.0, 0.75, 0.62), Vector3(0.35, 0.7, 0.62), Vector3(-0.35, 0.7, 0.62), Vector3(0.0, 0.9, 0.3)]
		dist = 0.65
		model.driver.visible = OS.get_environment("SHOT_NO_DRIVER") != "1"
	if OS.get_environment("SHOT_BAR") == "1":
		# The handlebar alone, from above, behind, the side and the front, body and driver hidden.
		focus = model.global_transform * Vector3(-0.03, AutoRickshawModel.GRIP_R.y, AutoRickshawModel.GRIP_R.z)
		dirs = [Vector3(0.0, 1.0, 0.05), Vector3(0.0, 0.4, 1.0), Vector3(1.0, 0.1, 0.0), Vector3(0.0, 0.2, -1.0)]
		dist = 1.0
		model.real_body.visible = false
		model.driver.visible = false
	var shots: Array[Image] = []
	for d: Vector3 in dirs:
		cam.position = focus + d.normalized() * dist
		cam.look_at(focus, Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3.FORWARD)
		for i: int in 6:
			await get_tree().process_frame
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(640, 360)
		shots.append(img)
	var out: Image = Image.create(1280, 720, false, shots[0].get_format())
	for i: int in 4:
		out.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
	out.save_png(OS.get_environment("SHOT_OUT") if OS.has_environment("SHOT_OUT") else "/tmp/driver.png")
	get_tree().quit()
