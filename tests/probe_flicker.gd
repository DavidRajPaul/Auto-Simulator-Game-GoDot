extends Node
## Dev-only: night flicker hunt. Loads the city at PROBE_MINUTE (default 21:01) and PROBE_AT
## ("x,z"), waits for streaming, then grabs FLICKER_FRAMES consecutive frames with the auto parked
## (or crawling with FLICKER_DRIVE=1) and reports how many pixels jump between frames. Pairs whose
## jump is far above the median are saved to /tmp/flicker_<n>_{a,b}.png for a look.
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --path . \
##     --rendering-method mobile res://tests/probe_flicker.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(main)
	GameState.shift_minute = float(OS.get_environment("PROBE_MINUTE")) if OS.has_environment("PROBE_MINUTE") else 1261.0
	for i: int in 30:
		await get_tree().process_frame
	if OS.has_environment("PROBE_AT"):
		var a: PackedStringArray = OS.get_environment("PROBE_AT").split(",")
		var at: Vector3 = Vector3(float(a[0]), 0.6, float(a[1]))
		var road: Dictionary = SignalBus.current_road_graph.closest_point(at)
		var pd: Array[Vector3] = SignalBus.current_road_graph.sample(int(road["edge"]), float(road["s"]), 1)
		SignalBus.teleport_requested.emit(Transform3D(Basis(Vector3.UP, atan2(-pd[1].x, -pd[1].z)), pd[0] + Vector3.UP * 0.6))
	await get_tree().create_timer(float(OS.get_environment("FLICKER_WAIT")) if OS.has_environment("FLICKER_WAIT") else 25.0).timeout
	if OS.get_environment("FLICKER_DRIVE") == "1":
		Input.action_press("accelerate", 0.35)
	var n: int = int(OS.get_environment("FLICKER_FRAMES")) if OS.has_environment("FLICKER_FRAMES") else 60
	var prev: Image = null
	var jumps: Array[int] = []
	var imgs: Array[Image] = []
	for i: int in n:
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
		imgs.append(img)
		if prev != null:
			var c: int = 0
			for y: int in range(0, 140): # skip the HUD-free top? keep most of the frame
				for x: int in 320:
					var d: float = absf(img.get_pixel(x, y).get_luminance() - prev.get_pixel(x, y).get_luminance())
					if d > 0.12:
						c += 1
			jumps.append(c)
		prev = img
	var sorted: Array[int] = jumps.duplicate()
	sorted.sort()
	var med: int = sorted[sorted.size() / 2]
	print("FLICKER median %d  max %d  jumps %s" % [med, sorted[-1], str(jumps)])
	var saved: int = 0
	for i: int in jumps.size():
		if jumps[i] > maxi(med * 4, 40) and saved < 6:
			imgs[i].save_png("/tmp/flicker_%d_a.png" % i)
			imgs[i + 1].save_png("/tmp/flicker_%d_b.png" % i)
			saved += 1
	get_tree().quit()
