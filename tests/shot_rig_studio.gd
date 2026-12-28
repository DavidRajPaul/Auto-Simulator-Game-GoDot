extends Node3D
## Close-up visual check of the rig in plain light: -- <outdir>

func _ready() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.72, 0.82)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.75)
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 150, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var model: AutoRickshawModel = AutoRickshawModel.new()
	add_child(model)
	await get_tree().process_frame
	model.driver.visible = false
	var parts: ShaderMaterial = model.parts_material
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.current = true
	for v: Array in [["lamps_front", Vector3(-1.1, 0.3, -2.3), Vector3(-0.2, -0.05, -1.0), 0.0], ["lamps_rear", Vector3(1.0, 0.2, 2.5), Vector3(0.2, -0.1, 1.2), 0.0],
			["wheel", Vector3(-1.7, -0.3, -1.1), Vector3(0.0, -0.45, -1.0), 0.0], ["bar", Vector3(-0.02, 0.72, 0.1), Vector3(-0.08, 0.2, -0.7), 0.6],
			["screen", Vector3(-0.35, 0.55, -2.6), Vector3(0.0, 0.4, -0.8), 0.0],
			["meter", Vector3(-0.22, 0.55, 0.85), Vector3(-0.3, 0.3, 0.1), 0.0]]:
		for p: String in ["head_on", "brake_on", "ind_left", "ind_right"]:
			parts.set_shader_parameter(p, 1.0 if str(v[0]).begins_with("lamps") else 0.0)
		parts.set_shader_parameter("steer", float(v[3]))
		parts.set_shader_parameter("pedal", 0.28 if v[0] == "bar" else 0.0)
		cam.position = v[1]
		cam.look_at(v[2])
		cam.fov = 45.0
		for i: int in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out + "/" + str(v[0]) + ".png")
	get_tree().quit()
