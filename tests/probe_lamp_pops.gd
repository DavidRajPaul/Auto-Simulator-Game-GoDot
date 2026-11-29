extends Node
## Dev-only: street-lamp pop hunt (Nov 29 owner report: "in a stretch of road during the night I see
## lot of street lights flashing … it is trying to load the distant street lights").
## Loads the city at 21:01, carries the auto along a real ~2 km road route at PROBE_KMH (default 60)
## with normal threaded chunk streaming, and every frame reads what StreetLights is drawing: each
## lens and its effective brightness (instance alpha × the shader's distance fade). A POP is a lamp
## in front of the camera whose brightness changes by more than 0.25 between two frames: what the
## eye reads as a light flashing on or off.
##   xvfb-run -a godot --path . --rendering-method gl_compatibility res://tests/probe_lamp_pops.tscn
## Prints "LAMP POPS <n> over <frames> frames" and the distances where they happened.

const POP: float = 0.25
var _route: PackedVector3Array = PackedVector3Array()
var _s: float = 0.0
var _speed: float = 16.7
var _driving: bool = false
var _player: RigidBody3D
var _lights: StreetLights
var _prev: Dictionary = {}
var _pops: Array[float] = []
var _appears: Array[float] = [] # lamps that come out of nothing well inside the lens range
var _frames: int = 0
## PIXELS=1: also judge what the eye sees. Every frame, bright pixels (lights) that appear where the
## previous frame had nothing bright within FLASH_R px, or vanish the same way, count as flashes.
## Lights sliding across the screen with the drive do not count; lights blinking on / off do.
var _pixels: bool = false
var _prev_img: PackedByteArray = PackedByteArray()
var _flash_frames: Array[int] = []   # flash pixel count per frame
var _worst: Array = []               # [count, frame, image, previous image]
const PIX_W: int = 320
const PIX_H: int = 180
const BRIGHT: int = 175              # 0-255 luminance that counts as a light
const FLASH_R: int = 5

func _ready() -> void:
	process_priority = 1000
	_run.call_deferred()

func _run() -> void:
	var main: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(main)
	GameState.shift_minute = 1261.0
	if OS.has_environment("PROBE_KMH"):
		_speed = float(OS.get_environment("PROBE_KMH")) / 3.6
	for i: int in 30:
		await get_tree().process_frame
	var world: WorldChunkStreamer = main.find_children("*", "WorldChunkStreamer", true, false)[0] as WorldChunkStreamer
	_lights = world.lights
	_player = world._player as RigidBody3D
	_route = _make_route(Vector3(float(OS.get_environment("PROBE_X")) if OS.has_environment("PROBE_X") else 0.0, 0.0,
		float(OS.get_environment("PROBE_Z")) if OS.has_environment("PROBE_Z") else 0.0), _length() + 100.0)
	_pixels = OS.get_environment("PIXELS") == "1"
	# PROBE_HIDE=Name,Name: hide those nodes (find what draws a flash).
	for nm: String in OS.get_environment("PROBE_HIDE").split(",", false):
		for n: Node in main.find_children(nm, "", true, false):
			if n is Node3D:
				(n as Node3D).visible = false
				n.set_process(false)
	if _pixels:
		for n: Node in main.find_children("*", "CanvasLayer", true, false):
			(n as CanvasLayer).visible = false
	_player.freeze = true
	_place(0.0)
	SignalBus.teleport_requested.emit(_player.global_transform)
	await get_tree().create_timer(12.0).timeout
	_prev.clear()
	_driving = true

## Follow the graph from the nearest road, always taking the straightest continuation.
func _make_route(start: Vector3, length: float) -> PackedVector3Array:
	var g: RoadGraph = SignalBus.current_road_graph
	var hit: Dictionary = g.closest_point(start)
	var ei: int = int(hit["edge"])
	var dir: int = 1
	var out: PackedVector3Array = PackedVector3Array()
	var total: float = 0.0
	var fwd: Vector3 = Vector3.ZERO
	for hop: int in 200:
		var e: RoadGraph.Edge = g.edges[ei]
		var pts: PackedVector3Array = e.points.duplicate()
		if dir < 0:
			pts.reverse()
		for p: Vector3 in pts:
			if not out.is_empty():
				total += out[-1].distance_to(p)
			out.append(p)
		fwd = (pts[-1] - pts[-2]).normalized()
		if total >= length:
			break
		var node: int = e.b if dir > 0 else e.a
		var best: int = -1
		var best_dir: int = 1
		var best_dot: float = -2.0
		for other: int in g.node_edges[node]:
			if other == ei:
				continue
			var o: RoadGraph.Edge = g.edges[other]
			var od: int = 1 if o.a == node else -1
			var op: PackedVector3Array = o.points
			var ofwd: Vector3 = (op[1] - op[0]).normalized() if od > 0 else (op[op.size() - 2] - op[op.size() - 1]).normalized()
			if ofwd.dot(fwd) > best_dot:
				best_dot = ofwd.dot(fwd)
				best = other
				best_dir = od
		if best < 0:
			break
		ei = best
		dir = best_dir
	return out

func _judge_pixels() -> void:
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(PIX_W, PIX_H, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_L8)
	var cur: PackedByteArray = img.get_data()
	if _prev_img.size() == cur.size() and _frames > 0:
		var count: int = 0
		for y: int in range(FLASH_R, PIX_H - FLASH_R):
			for x: int in range(FLASH_R, PIX_W - FLASH_R):
				var i: int = y * PIX_W + x
				var on_now: bool = cur[i] >= BRIGHT
				var on_before: bool = _prev_img[i] >= BRIGHT
				if on_now == on_before:
					continue
				# Appeared (or vanished): was anything bright nearby in the other frame?
				var other: PackedByteArray = _prev_img if on_now else cur
				var near: bool = false
				for dy: int in range(-FLASH_R, FLASH_R + 1):
					var row: int = (y + dy) * PIX_W
					for dx: int in range(-FLASH_R, FLASH_R + 1):
						if other[row + x + dx] >= BRIGHT:
							near = true
							break
					if near:
						break
				if not near:
					count += 1
		_flash_frames.append(count)
		if count >= 6:
			var before: Image = Image.create_from_data(PIX_W, PIX_H, false, Image.FORMAT_L8, _prev_img)
			_worst.append([count, _frames, img, before])
			if _worst.size() > 40:
				_worst.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
				_worst.resize(20)
	_prev_img = cur

## Brightness of the lamp at key k in `d`, allowing the neighbouring 1 m cells (rounding).
func _near(d: Dictionary, k: Vector2i) -> float:
	if d.has(k):
		return float(d[k])
	for dx: int in [-10, 0, 10]:
		for dz: int in [-10, 0, 10]:
			var o: Vector2i = k + Vector2i(dx, dz)
			if d.has(o):
				return float(d[o])
	return 0.0

func _pos(k: Vector2i) -> Vector3:
	return Vector3(float(k.x / 10), 0.0, float(k.y) / 10.0)

func _ahead(k: Vector2i, at: Vector3, fwd: Vector3) -> bool:
	var p: Vector3 = _pos(k)
	p.y = at.y
	return (p - at).normalized().dot(fwd) >= 0.5

func _length() -> float:
	return float(OS.get_environment("PROBE_LEN")) if OS.has_environment("PROBE_LEN") else 1900.0

func _point(s: float) -> Vector3:
	var acc: float = 0.0
	for i: int in range(1, _route.size()):
		var seg: float = _route[i - 1].distance_to(_route[i])
		if acc + seg >= s or i == _route.size() - 1:
			return _route[i - 1].lerp(_route[i], clampf((s - acc) / maxf(seg, 0.001), 0.0, 1.0))
		acc += seg
	return _route[-1]

func _place(s: float) -> void:
	if OS.get_environment("PROBE_SMOOTH") == "1":
		# Heading from 8 m behind to 8 m ahead: no camera swing at every polyline bend.
		var f2: Vector3 = (_point(s + 8.0) - _point(maxf(s - 8.0, 0.0))).normalized()
		_player.global_transform = Transform3D(Basis(Vector3.UP, atan2(-f2.x, -f2.z)), _point(s) + Vector3.UP * 0.6)
		return
	var acc: float = 0.0
	for i: int in range(1, _route.size()):
		var seg: float = _route[i - 1].distance_to(_route[i])
		if acc + seg >= s or i == _route.size() - 1:
			var t: float = clampf((s - acc) / maxf(seg, 0.001), 0.0, 1.0)
			var p: Vector3 = _route[i - 1].lerp(_route[i], t)
			var f: Vector3 = (_route[i] - _route[i - 1]).normalized()
			_player.global_transform = Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), p + Vector3.UP * 0.6)
			return
		acc += seg

func _physics_process(delta: float) -> void:
	if not _driving:
		return
	_s += _speed * delta
	_place(_s)

func _process(_delta: float) -> void:
	if not _driving:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var mm: MultiMesh = (_lights.get_node("LampLenses") as MultiMeshInstance3D).multimesh
	var mat: ShaderMaterial = (_lights.get_node("LampLenses") as MultiMeshInstance3D).material_override as ShaderMaterial
	var fade_v: Variant = mat.get_shader_parameter("fade_m")
	var fade_m: float = float(fade_v) if fade_v != null else 0.0
	var at: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var now: Dictionary = {}
	for i: int in mm.visible_instance_count:
		var p: Vector3 = mm.get_instance_transform(i).origin
		var d: float = at.distance_to(p)
		var b: float = mm.get_instance_custom_data(i).a
		if fade_m > 0.0:
			b *= 1.0 - smoothstep(fade_m * 0.8, fade_m, d)
		# Keyed on a 1 m grid: the same lamp from the index and from its chunk may differ by a
		# rounding of the stored coordinates.
		now[Vector2i(roundi(p.x), roundi(p.z)) * 10 + Vector2i(int(p.y) % 10, 0)] = b
	if _frames > 0:
		for k: Vector2i in now:
			var was: float = _near(_prev, k)
			if absf(float(now[k]) - was) > POP and _ahead(k, at, fwd):
				_pops.append(at.distance_to(_pos(k)))
			# A lamp born within 400 m ahead (a streamed row fading in, however slowly).
			if was <= 0.0 and float(now[k]) > 0.0 and at.distance_to(_pos(k)) < 400.0 and _ahead(k, at, fwd):
				_appears.append(at.distance_to(_pos(k)))
		for k: Vector2i in _prev:
			if not now.has(k) and _near(now, k) < 0.001 and float(_prev[k]) > POP and _ahead(k, at, fwd):
				_pops.append(at.distance_to(_pos(k)))
	_prev = now
	if _pixels:
		_judge_pixels()
	if OS.has_environment("FRAMES_OUT"):
		get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [OS.get_environment("FRAMES_OUT"), _frames])
	_frames += 1
	if _frames % 300 == 0:
		print("LAMP PROBE %d frames, %.0f m, %d pops" % [_frames, _s, _pops.size()])
	if _s >= _length() or _frames > 3600:
		_pops.sort()
		var buckets: Dictionary = {}
		for d: float in _pops:
			var b: int = int(d / 100.0) * 100
			buckets[b] = int(buckets.get(b, 0)) + 1
		print("LAMP POPS %d over %d frames (%.0f m driven)  by distance: %s" % [_pops.size(), _frames, _s, str(buckets)])
		print("LAMP APPEARS %d (lamps born from nothing within 400 m ahead)" % _appears.size())
		if _pixels:
			var total: int = 0
			var bad: int = 0
			for c: int in _flash_frames:
				total += c
				if c >= 6:
					bad += 1
			print("PIXEL FLASHES %d px over %d frames; frames with >= 6 flashing px: %d" % [total, _flash_frames.size(), bad])
			var srt: Array[int] = _flash_frames.duplicate()
			srt.sort()
			var pc: Callable = func(q: float) -> int: return srt[clampi(int(q * float(srt.size())), 0, srt.size() - 1)]
			print("PIXEL FLASH px per frame: p50 %d  p90 %d  p99 %d  max %d" % [pc.call(0.5), pc.call(0.9), pc.call(0.99), srt[-1]])
			_worst.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
			var out: String = OS.get_environment("PIXELS_OUT") if OS.has_environment("PIXELS_OUT") else "/tmp/flash"
			for i: int in mini(4, _worst.size()):
				(_worst[i][3] as Image).save_png("%s_%d_a.png" % [out, i])
				(_worst[i][2] as Image).save_png("%s_%d_b.png" % [out, i])
				print("  worst %d: %d px at frame %d" % [i, int(_worst[i][0]), int(_worst[i][1])])
		get_tree().quit()
