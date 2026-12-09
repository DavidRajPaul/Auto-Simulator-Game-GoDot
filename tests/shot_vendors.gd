extends Node3D
## Dev-only: the filter-coffee kadai and the tender-coconut cart (StreetStallKit kinds 7, 8), each
## from the front 3/4 and the side, 2x2. SHOT_OUT=/tmp/vendors.png xvfb-run godot --path . res://tests/shot_vendors.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.66, 0.76, 0.86)
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.75)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	add_child(env)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(60, 30)
	ground.mesh = pm
	var gm: StandardMaterial3D = StandardMaterial3D.new()
	gm.albedo_color = Color(0.55, 0.53, 0.5)
	ground.material_override = gm
	add_child(ground)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	var kit: Array[Dictionary] = StreetStallKit.arrays()
	for i: int in 2:
		var d: Dictionary = kit[7 + i]
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = d["v"]
		a[Mesh.ARRAY_NORMAL] = d["n"]
		var cols: PackedColorArray = d["c"]
		for k: int in cols.size():
			cols[k] = Color(cols[k].r / StreetStallKit.PAINT_LIFT, cols[k].g / StreetStallKit.PAINT_LIFT, cols[k].b / StreetStallKit.PAINT_LIFT)
		a[Mesh.ARRAY_COLOR] = cols
		var mesh: ArrayMesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		mesh.surface_set_material(0, mat)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = Vector3(float(i) * 10.0, 0.0, 0.0)
		add_child(mi)
		print("kind %d: %d triangles" % [7 + i, (d["v"] as PackedVector3Array).size() / 3])
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 40
	var shots: Array[Image] = []
	for i: int in 2:
		var centre: Vector3 = Vector3(float(i) * 10.0, 1.1, 0.0)
		for dir: Vector3 in [Vector3(0.7, 0.35, 1.0), Vector3(-1.0, 0.3, 0.45)]:
			cam.position = centre + dir.normalized() * 6.2
			cam.look_at(centre)
			for f: int in 6:
				await get_tree().process_frame
			var img: Image = get_viewport().get_texture().get_image()
			img.resize(640, 360)
			shots.append(img)
	var out: Image = Image.create(1280, 720, false, shots[0].get_format())
	for i: int in 4:
		out.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i((i % 2) * 640, (i / 2) * 360))
	out.save_png(OS.get_environment("SHOT_OUT"))
	get_tree().quit()
