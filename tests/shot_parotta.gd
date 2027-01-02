extends Node3D
## Real Godot viewport captures, not headless.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out.is_empty():
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(-0.72, -0.48, 0.0)
	add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(20, 20)
	ground.mesh = plane
	var ground_mat: StandardMaterial3D = StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.37, 0.34, 0.31)
	ground_mat.roughness = 0.85
	ground.material_override = ground_mat
	add_child(ground)
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.near = 0.04
	camera.fov = 47.0
	for variant: int in range(3):
		var shop: ParottaShowcase = ParottaShowcase.new()
		shop.variant = variant
		add_child(shop)
		for minute: float in [720.0, 1095.0, 1200.0]:
			var dusk: float = smoothstep(1050.0, 1140.0, minute)
			env.background_color = Color(0.62, 0.74, 0.86).lerp(Color(0.035, 0.047, 0.085), dusk)
			env.ambient_light_color = Color(0.87, 0.91, 1.0).lerp(Color(0.42, 0.48, 0.64), dusk)
			env.ambient_light_energy = lerpf(0.85, 0.45, dusk)
			sun.light_energy = lerpf(1.2, 0.08, dusk)
			shop.set_conditions(minute, true)
			camera.global_position = Vector3(3.9, 2.45, -5.5) * (ParottaShowcase.FOOTPRINTS[variant].x / 3.74)
			camera.look_at(Vector3(0, 1.34, 0))
			await _save(out.path_join("variant_%d_shop_%d.png" % [variant, int(minute)]))
			if variant != 0 and minute != 720.0:
				continue
			camera.global_position = Vector3(0.6, 2.16, -2.12)
			camera.look_at(Vector3(-0.10, 0.91, -0.48))
			await _save(out.path_join("variant_%d_food_%d.png" % [variant, int(minute)]))
			camera.global_position = Vector3(-1.7, 1.98, -1.18)
			camera.look_at(Vector3(-0.55, 1.10, 0.65))
			await _save(out.path_join("variant_%d_vessels_%d.png" % [variant, int(minute)]))
		shop.queue_free()
		await get_tree().process_frame
	get_tree().quit()

func _save(path: String) -> void:
	for i: int in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var draw_count: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("Parotta showcase draw calls: %d (%s)" % [draw_count, path.get_file()])
	if draw_count > 150:
		push_error("Parotta showcase draw call limit exceeded")
	var img: Image = get_viewport().get_texture().get_image()
	if img.save_png(path) != OK:
		push_error("Could not save " + path)
