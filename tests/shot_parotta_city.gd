extends Node
## Developer capture: real city, actual generated sites, deterministic action poses.
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var out: String = OS.get_environment("SHOT_OUT")
	if out.is_empty():
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	GameState.reset_profile()
	GameState.set_setting("graphics",1)
	GameState.shift_minute = 720.0
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 30:
		await get_tree().physics_frame
	var tea: Node3D = city.find_child("TeaService",true,false) as Node3D
	if tea == null:
		push_error("No shared activity host")
		get_tree().quit(1)
		return
	var service: ParottaService = tea.get("parotta") as ParottaService
	if service == null:
		push_error("No parotta service")
		get_tree().quit(1)
		return
	var camera_rig: Node = city.get_node("CameraRig")
	var camera: Camera3D = camera_rig.get_node("Camera") as Camera3D
	var atmo: Atmosphere = city.get_node("Atmosphere") as Atmosphere
	for variant: int in 3:
		var shop: ParottaShowcase = null
		for stall: ParottaShowcase in service.stalls:
			if stall.variant == variant:
				shop = stall
				break
		if shop == null:
			push_error("Missing city variant %d" % variant)
			get_tree().quit(1)
			return
		var eye: Vector3 = shop.to_global(Vector3(1.0,1.85,-6.4))
		SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY,Vector3(eye.x,1.0,eye.z)))
		SignalBus.player_pose_updated.emit(eye,Vector3.FORWARD)
		for i: int in 90:
			await get_tree().physics_frame
		camera_rig.set_process(false)
		camera.global_position = shop.to_global(Vector3(1.0,1.85,-6.4))
		camera.look_at(shop.to_global(Vector3(0,1.23,0)))
		(city.get_node("AutoRickshaw") as Node3D).visible = false
		tea.set_process(false)
		atmo.set_process(false)
		for minute: float in [720.0,1095.0,1200.0]:
			GameState.shift_minute = minute
			atmo.apply(minute,0.0)
			tea.call("set_tube_light",minute)
			tea.call("reconcile_at",camera.global_position,1,camera)
			if service.crew.activity_id.is_empty():
				tea.call("reconcile_at",camera.global_position,1,camera)
			if service.crew.activity_id.is_empty() or service.crew.variant != variant:
				push_error("Crew not scheduled at city site")
				get_tree().quit(1)
				return
			for phase: float in [7.1,11.6,13.0]:
				service.crew.pose(phase)
				for wait: int in 5:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var count: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				var filename: String = "city_v%d_%d_p%d.png" % [variant,int(minute),int(phase*10.0)]
				print("PAROTTA_CITY %s draw_calls=%d" % [filename,count])
				if count > 150:
					push_error("PAROTTA_CITY budget exceeded: %d" % count)
					get_tree().quit(1)
					return
				if get_viewport().get_texture().get_image().save_png(out.path_join(filename)) != OK:
					push_error("PAROTTA_CITY screenshot failed")
					get_tree().quit(1)
					return
		tea.set_process(true)
		camera_rig.set_process(true)
	get_tree().quit()

