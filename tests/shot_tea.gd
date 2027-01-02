extends Node3D
## Dev-only: renders the tea kadai from a real stall GLB and the pooled TeaService.
## SHOT_OUT=dir, SHOT_SET=views|grip|stages|lip|variants|night|video (comma list). Run under xvfb, not headless.

var _service: Node3D
var _master: TeaMasterActor
var _cam: Camera3D
var _sun: DirectionalLight3D
var _env: Environment
var _stalls: Array[Node3D] = []
var _out: String = ""

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	_out = OS.get_environment("SHOT_OUT")
	DirAccess.make_dir_recursive_absolute(_out)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.85, 2.6, 0.0)
	add_child(_sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(400, 40)
	ground.mesh = plane
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.36, 0.33, 0.3)
	ground.material_override = gm
	add_child(ground)
	_light(false)
	_service = (load("res://scripts/world/TeaService.gd") as GDScript).new() as Node3D
	add_child(_service)
	_service.set_process(false)
	_master = _service.get("master") as TeaMasterActor
	_service.call("set_tube_light", 720.0)
	for i: int in 4:
		var stall: Node3D = (load("res://assets/models/city/shops/tea_stall_%s.glb" % "abcd"[i]) as PackedScene).instantiate() as Node3D
		stall.position = Vector3(70.0 * i, 0.0, 0.0)
		add_child(stall)
		_stalls.append(stall)
		_service.call("register", stall, "tea_stall_%s.glb" % "abcd"[i])
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_cam.near = 0.05
	for which: String in OS.get_environment("SHOT_SET").split(","):
		await _capture(which)
	get_tree().quit()

func _light(night: bool) -> void:
	_env.background_color = Color(0.03, 0.04, 0.09) if night else Color(0.55, 0.72, 0.92)
	_env.ambient_light_color = Color(0.22, 0.26, 0.42) if night else Color(0.72, 0.76, 0.85)
	_env.ambient_light_energy = 0.5 if night else 0.75
	_sun.light_energy = 0.04 if night else 1.0
	if is_instance_valid(_service):
		_service.call("set_tube_light", 1200.0 if night else 720.0)

func _select(style: int) -> void:
	_service.call("reconcile_at", _stalls[style].to_global(Vector3(0, 1.5, -5.0)))

## Camera and target are in the service's space (+Z is the street).
func _shot(name_: String, eye: Vector3, at: Vector3, fov: float) -> void:
	_cam.fov = fov
	_cam.global_position = _master.to_global(eye)
	_cam.look_at(_master.to_global(at))
	for i: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join(name_ + ".png"))

func _capture(which: String) -> void:
	var views: Array = [["front", Vector3(0, 1.55, 2.6), 45.0], ["three", Vector3(1.7, 1.75, 2.0), 45.0], ["side", Vector3(2.5, 1.45, 0.45), 40.0]]
	_select(0)
	if which == "views":
		for v: Array in views:
			_master.pose( 1.1)
			await _shot(v[0], v[1], Vector3(0, 1.25, 0.2), v[2])
		await _shot("street", Vector3(1.0, 1.7, 5.5), Vector3(0, 1.3, 0), 50.0)
	elif which == "stages":
		for t: float in [0.0, 0.45, 0.75, 1.1, 1.5, 1.95, 2.35, 3.45]:
			_master.pose( t)
			await _shot("stage_%03d" % int(t * 100.0), Vector3(0.25, 1.55, 1.9), Vector3(0, 1.32, 0.4), 40.0)
	elif which == "grip":
		for t: float in [0.0, 1.1, 2.0]:
			_master.pose( t)
			var cups: Array = _master.cups
			for j: int in 2:
				var c: Vector3 = (cups[j] as Node3D).position + Vector3(0, 0, -0.07)
				var sx: float = -1.0 if j == 0 else 1.0
				await _shot("grip%d_%03d_out" % [j, int(t * 100.0)], c + Vector3(sx * 0.42, 0.1, 0.1), c, 28.0)
				await _shot("grip%d_%03d_front" % [j, int(t * 100.0)], c + Vector3(sx * 0.12, 0.16, 0.45), c, 28.0)
	elif which == "lip":
		for t: float in [0.72, 1.1, 1.62]:
			_master.pose( t)
			var mugs: Array = _master.cups
			var src: Vector3 = (mugs[0] as Node3D).position
			var dst: Vector3 = (mugs[1] as Node3D).position
			await _shot("lip_%03d" % int(t * 100.0), src + Vector3(0.05, 0.08, 0.55), src, 24.0)
			await _shot("catch_%03d" % int(t * 100.0), dst + Vector3(0.1, 0.28, 0.35), dst, 24.0)
			await _shot("arm_side_%03d" % int(t * 100.0), Vector3(-1.5, 1.7, 0.8), Vector3(0, 1.4, 0.2), 36.0)
			await _shot("arm_top_%03d" % int(t * 100.0), Vector3(-0.4, 2.7, 1.1), Vector3(0, 1.3, 0.2), 36.0)
	elif which == "variants":
		for style: int in 4:
			_select(style)
			_master.pose( 1.1)
			await _shot("style_%d" % style, Vector3(1.0, 1.8, 4.2), Vector3(0, 1.45, 0), 50.0)
	elif which == "video":
		# One full two-way pour at 30 fps: ffmpeg -framerate 30 -i pour_%03d.png pour.mp4
		for f: int in 141:
			_master.pose( f / 30.0)
			await _shot("pour_%03d" % f, Vector3(0.5, 1.6, 2.2), Vector3(0, 1.3, 0.3), 40.0)
	elif which == "night":
		_light(true)
		_master.pose( 1.1)
		await _shot("night_front", Vector3(1.0, 1.7, 4.2), Vector3(0, 1.4, 0), 50.0)
		await _shot("night_close", Vector3(0.6, 1.6, 2.0), Vector3(0, 1.3, 0.3), 45.0)
		_light(false)

