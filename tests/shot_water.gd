extends Node
## Dev-only: every kind of water from fixed cameras, by day and night, plus what each view costs.
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json SHOT_DIR=/tmp/w xvfb-run -a godot --path . \
##     --rendering-method mobile --fixed-fps 60 res://tests/shot_water.tscn
## SHOT_ONLY=canal,ocean picks views, SHOT_MINS=660,1260 the clock, SHOT_GFX the graphics preset,
## SHOT_RAIN=1 renders the monsoon.
## SHOT_FRAMES=n measures n frames per view (GPU / CPU render time, draws, memory; 0 = pictures only).
## SHOT_ISOLATE=1 hides everything but the water, so the timing is the water material alone.
## The same cameras before and after a change make the comparison pictures.

## name -> [eye, look-at]
const VIEWS: Dictionary = {
	"canal": [Vector3(2369.0, 4.5, -1690.0), Vector3(2352.0, 0.0, -1640.0)],
	"river": [Vector3(2690.0, 8.0, -2130.0), Vector3(2752.0, 0.0, -2185.0)],
	"tank": [Vector3(1075.0, 6.0, 1826.0), Vector3(1052.0, 0.0, 1740.0)],
	"pond": [Vector3(-440.0, 5.0, -62.0), Vector3(-478.0, 0.0, -76.0)],
	"reservoir": [Vector3(-1590.0, 7.0, -262.0), Vector3(-1625.0, 0.0, -320.0)],
	"ocean": [Vector3(2585.0, 5.0, 300.0), Vector3(2680.0, 0.0, 360.0)],
	"ocean_overlook": [Vector3(2440.0, 32.0, 800.0), Vector3(2640.0, 0.0, 660.0)],
}

func _ready() -> void:
	_run.call_deferred()

func _env(key: String, fallback: String) -> String:
	return OS.get_environment(key) if OS.has_environment(key) else fallback

func _settle(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i: int in frames:
		await get_tree().physics_frame
	RenderingServer.render_loop_enabled = true

func _run() -> void:
	GameState.reset_profile()
	GameState.set_setting("graphics", int(_env("SHOT_GFX", "1")))
	ProjectSettings.set_setting("namma_auto/water_high_enabled", _env("SHOT_ADVANCED", "0") == "1")
	ProjectSettings.set_setting("namma_auto/water_planar_enabled", _env("SHOT_PLANAR", "0") == "1")
	GameState.set_rain(_env("SHOT_RAIN", "0") == "1")
	GameState.shift_running = false
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	await _settle(30)
	var world: WorldChunkStreamer = city.get_node("World") as WorldChunkStreamer
	var rig: CameraRig = city.get_node("CameraRig") as CameraRig
	var cam: Camera3D = rig.get_node("Camera") as Camera3D
	for node: Node in city.get_children():
		if node is CanvasLayer:
			(node as CanvasLayer).visible = false
	(city.get_node("AutoRickshaw") as Node3D).visible = false
	var frames: int = int(_env("SHOT_FRAMES", "0"))
	var rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	print("RENDERER ", RenderingServer.get_video_adapter_name(), " / ", RenderingServer.get_current_rendering_method())
	var views: Dictionary = VIEWS.duplicate()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/manifest.json")) as Dictionary
	var spots: Array = manifest.get("flood_spots", [])
	if not spots.is_empty():
		var spot: Dictionary = spots[0]
		var at: Vector3 = Vector3(float(spot["x"]), 0.0, float(spot["z"]))
		views["puddle"] = [at + Vector3(6, 3.0, 7), at]
	var sea: MeshInstance3D = world.get_node_or_null("Area_sea") as MeshInstance3D
	if sea != null and _env("SHOT_BIO", "0") == "1":
		(sea.material_override as ShaderMaterial).set_shader_parameter("night_bioluminescence", 0.85)
	var only: PackedStringArray = _env("SHOT_ONLY", ",".join(PackedStringArray(VIEWS.keys()))).split(",")
	for minute: String in _env("SHOT_MINS", "660,1260").split(","):
		GameState.shift_minute = float(minute)
		if OS.get_environment("SHOT_RAIN") == "1":
			GameState.set_rain(true)
		for view: String in only:
			var eye: Vector3 = views[view][0]
			rig.set_process(false)
			SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY, Vector3(eye.x, 1.0, eye.z)))
			await _settle(5)
			world.update_streaming(true) # every chunk in view, not only the ones already built
			await _settle(60)
			if OS.get_environment("SHOT_ISOLATE") == "1":
				for n: Node in city.find_children("*", "GeometryInstance3D", true, false):
					(n as Node3D).visible = String(n.name) in ["Area_water", "Area_sea"]
				cam.get_world_3d().environment.background_mode = Environment.BG_COLOR
			cam.global_position = eye
			cam.look_at(views[view][1] as Vector3)
			cam.reset_physics_interpolation()
			for i: int in 12:
				await RenderingServer.frame_post_draw
			var tag: String = "%s_%s" % [view, minute]
			if OS.has_environment("SHOT_DIR"):
				var err: Error = get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(tag + ".png"))
				if err != OK:
					push_error("Water screenshot failed: " + tag)
					get_tree().quit(1)
					return
			var gpu: Array[float] = []
			var cpu: Array[float] = []
			for i: int in frames:
				await RenderingServer.frame_post_draw
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
			gpu.sort()
			cpu.sort()
			print("VIEW %s draws=%d prims=%d vram=%.1fMB ram=%.1fMB gpu_med=%.3f gpu_p95=%.3f cpu_med=%.3f" % [tag,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
				int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
				Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				gpu[frames / 2] if frames > 0 else 0.0, gpu[int(frames * 0.95)] if frames > 0 else 0.0, cpu[frames / 2] if frames > 0 else 0.0])
	get_tree().quit()
