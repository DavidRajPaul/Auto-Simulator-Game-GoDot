extends Node
## Dev-only: road-material before/after captures and relative cost, from fixed cameras.
##   ROAD_OUT=dir      where the PNGs go (required)
##   ROAD_LOCS=a,b     subset of LOCS      ROAD_WEATHER=a,b  subset of WEATHER
##   ROAD_CAMS=a,b     close,driver,chase  ROAD_GFX=0|1|2    graphics preset (default 1)
##   ROAD_BENCH=N      instead of pictures, time N frames per view (software GPU: relative only)
##   ROAD_FX=a,b       switch on reflections and/or shafts (needs ROAD_GFX=2)
##   ROAD_YAW=rad      override the heading (the sunset sun is at 1.91, the sunrise sun at -1.91)
##   ROAD_TAG=name     appended to the picture names
##   ROAD_CLIP=N       instead of stills, N driver-eye frames along a camera path with a swerve
##                     (first weather, each location), for before/after clips
## Traffic, people and the HUD are hidden so two builds differ only in what they draw of the city.
##   xvfb-run -a godot --path . --rendering-method mobile --fixed-fps 60 res://tests/shot_road.tscn

## [x, z, heading]: points on real OSM roads.
const LOCS: Dictionary = {
	"marina": [2394.0, -317.0, 2.98], # Kamarajar Salai, Marina
	"anna": [-1006.0, -60.0, -0.13], # Anna Salai (arterial)
	"mylapore": [1496.0, 1327.0, -0.20], # Nachiappa Street, Mylapore (residential)
	"junction": [449.5, 1277.4, -1.75], # Luz Church Road x Luz Avenue
	"damaged": [1827.0, 2081.0, -1.70], # Appu Street 1st Lane (worst condition band)
}
## [shift minute, sky rain blend, raining, road wetness]
const WEATHER: Dictionary = {
	"midday": [750.0, 0.0, false, 0.0],
	"sunrise": [390.0, 0.0, false, 0.0],
	"sunset": [1075.0, 0.0, false, 0.0],
	"overcast": [750.0, 0.85, false, 0.0],
	"rain": [750.0, 1.0, true, 1.0],
	"after_rain": [780.0, 0.25, false, 1.0],
	"night": [1290.0, 0.0, false, 0.0],
	"rain_night": [1290.0, 1.0, true, 1.0],
	"wet_evening": [1060.0, 0.2, false, 1.0],
}
const CAMS: PackedStringArray = ["close", "driver", "chase"]

var _city: Node
var _streamer: WorldChunkStreamer
var _cam: Camera3D

func _ready() -> void:
	_run.call_deferred()

static func _list(env: String, all: PackedStringArray) -> PackedStringArray:
	return OS.get_environment(env).split(",") if OS.has_environment(env) else all

func _run() -> void:
	seed(20270101)
	GameState.reset_profile()
	GameState.set_setting("graphics", int(OS.get_environment("ROAD_GFX")) if OS.has_environment("ROAD_GFX") else 1)
	var fx: PackedStringArray = OS.get_environment("ROAD_FX").split(",")
	GameState.settings["fx_reflections"] = "reflections" in fx
	GameState.settings["fx_light_shafts"] = "shafts" in fx
	_city = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(_city)
	for i: int in 20:
		await get_tree().process_frame
	_streamer = _city.find_children("*", "WorldChunkStreamer", true, false)[0] as WorldChunkStreamer
	var rig: CameraRig = _city.get_node("CameraRig") as CameraRig
	rig.set_process(false)
	_cam = rig.get_node("Camera") as Camera3D
	for nm: String in ["ChennaiTrafficManager", "PedestrianManager", "ShopPeople"]:
		for n: Node in _city.find_children(nm, "", true, false):
			n.process_mode = Node.PROCESS_MODE_DISABLED
			if n is Node3D:
				(n as Node3D).visible = false
	var auto: Node3D = _city.get_node("AutoRickshaw") as Node3D
	var out: String = OS.get_environment("ROAD_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var bench: int = int(OS.get_environment("ROAD_BENCH"))
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for loc: String in _list("ROAD_LOCS", PackedStringArray(LOCS.keys())):
		var l: Array = LOCS[loc]
		var at: Vector3 = Vector3(float(l[0]), 0.0, float(l[1]))
		var basis: Basis = Basis(Vector3.UP, float(OS.get_environment("ROAD_YAW")) if OS.has_environment("ROAD_YAW") else float(l[2]))
		var fwd: Vector3 = -basis.z
		SignalBus.teleport_requested.emit(Transform3D(basis, at + Vector3(0, 0.9, 0)))
		SignalBus.player_pose_updated.emit(at, fwd)
		for i: int in 5:
			await get_tree().physics_frame
		_streamer.update_streaming(true)
		for i: int in 40:
			await get_tree().process_frame
		for c: Node in _city.find_children("*", "CanvasLayer", true, false):
			(c as CanvasLayer).visible = false
		for w: String in _list("ROAD_WEATHER", PackedStringArray(WEATHER.keys())):
			_weather(WEATHER[w] as Array)
			if OS.has_environment("ROAD_CLIP"):
				await _clip(WEATHER[w] as Array, at, fwd, out.path_join("%s%s" % [loc, OS.get_environment("ROAD_TAG")]))
				break
			for cam_name: String in _list("ROAD_CAMS", CAMS):
				_place(cam_name, at, fwd)
				auto.visible = cam_name == "chase"
				for i: int in 20:
					_hold(WEATHER[w] as Array)
					await get_tree().process_frame
				if bench > 0:
					var gpu: PackedFloat64Array = PackedFloat64Array()
					var cpu: PackedFloat64Array = PackedFloat64Array()
					var draws: float = 0.0
					var mirror: Array[Node] = _city.find_children("*", "SubViewport", true, false).filter(
						func(n: Node) -> bool: return n.get_parent() is RoadReflection)
					var mirror_ms: float = 0.0
					if not mirror.is_empty():
						RenderingServer.viewport_set_measure_render_time((mirror[0] as SubViewport).get_viewport_rid(), true)
					for i: int in bench:
						_hold(WEATHER[w] as Array)
						await get_tree().process_frame
						gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
						cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
						draws = maxf(draws, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
						if not mirror.is_empty():
							mirror_ms = maxf(mirror_ms, RenderingServer.viewport_get_measured_render_time_gpu((mirror[0] as SubViewport).get_viewport_rid()))
					gpu.sort()
					cpu.sort()
					print("BENCH,%s,%s,%s,gpu_med=%.2f,gpu_p95=%.2f,cpu_med=%.2f,draws_max=%d,mirror_ms=%.2f,prims=%d,mem_mb=%.0f,tex_mb=%.1f" % [
						loc, w, cam_name, gpu[bench / 2], gpu[int(bench * 0.95)], cpu[bench / 2],
						draws, mirror_ms,
						Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
						Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
						Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
				else:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(out.path_join("%s__%s__%s%s.png" % [loc, w, cam_name, OS.get_environment("ROAD_TAG")]))
					print("SHOT ", loc, " ", w, " ", cam_name)
	get_tree().quit(0)

## The camera drives 0.35 m a frame and looks left then right on the way, streaming as it goes.
func _clip(w: Array, at: Vector3, fwd: Vector3, dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var frames: int = int(OS.get_environment("ROAD_CLIP"))
	for c: Node in _city.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	(_city.get_node("AutoRickshaw") as Node3D).visible = false
	var pos: Vector3 = at
	for i: int in frames + 10:
		var turn: float = 0.45 * sin(TAU * float(maxi(i - 10, 0)) / float(frames))
		var ahead: Vector3 = fwd.rotated(Vector3.UP, turn)
		if i >= 10:
			pos += fwd.rotated(Vector3.UP, turn * 0.15) * 0.35
		SignalBus.player_pose_updated.emit(pos, fwd)
		_place("driver", pos, ahead)
		_hold(w)
		await get_tree().process_frame
		if i >= 10:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(dir.path_join("f%04d.png" % (i - 10)))

func _weather(w: Array) -> void:
	GameState.shift_minute = float(w[0])
	GameState.is_raining = bool(w[2])
	SignalBus.weather_changed.emit(bool(w[2]))
	var atmo: Atmosphere = _city.get_node("Atmosphere") as Atmosphere
	atmo.set_process(false)
	atmo.apply(float(w[0]), float(w[1]))
	for nm: String in ["MonsoonFX", "RainSplashes"]:
		for n: Node in _city.find_children(nm, "", true, false):
			n.set("rain", 1.0 if bool(w[2]) else 0.0)
	for n: Node in _city.find_children("SunShafts", "", true, false):
		n.set("_rain", float(w[1]))

func _hold(w: Array) -> void:
	GameState.shift_minute = float(w[0])
	_streamer.wetness = float(w[3])
	# Push the held value into the materials (the streamer only does so while it is changing).
	_streamer.wetness = clampf(float(w[3]), 0.0, 1.0)
	for mat: ShaderMaterial in [_streamer.get("_street_mat"), _streamer.get("_ground_mat")]:
		if mat != null:
			mat.set_shader_parameter("wet", float(w[3]))

func _place(cam_name: String, at: Vector3, fwd: Vector3) -> void:
	var eye: Vector3 = at + Vector3(0, 1.35, 0)
	var look: Vector3 = at + fwd * 14.0 + Vector3(0, 0.2, 0)
	if cam_name == "close":
		eye = at + Vector3(0, 1.7, 0)
		look = at + fwd * 3.2
	elif cam_name == "chase":
		eye = at - fwd * 5.6 + Vector3(0, 2.4, 0)
		look = at + fwd * 5.0
	_cam.global_position = eye
	_cam.look_at(look)
