extends RefCounted
## Local +Z points at the street. All hard furnishings share one surface.
const ENAMEL: Array[Color] = [Color("186864"), Color("327045"), Color("972d22"), Color("573960")]
const STEEL: Color = Color(0.72, 0.77, 0.80, 0.75)
const COPPER: Color = Color(0.80, 0.37, 0.19, 0.75)
const DARK: Color = Color("38251c")
var batch: SurfaceTool = SurfaceTool.new()
var cube: BoxMesh = BoxMesh.new()
var round_body: CylinderMesh = CylinderMesh.new()

func _part(shape: PrimitiveMesh, centre: Vector3, size: Vector3, tint: Color) -> void:
	var arrays: Array = shape.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i: int in indices:
		batch.set_normal((normals[i] / size).normalized())
		batch.set_color(tint)
		batch.add_vertex(centre + vertices[i] * size)

func _box(p: Vector3, size: Vector3, tint: Color) -> void:
	_part(cube, p, size, tint)

func _tin(p: Vector3, radius: float, height: float, tint: Color) -> void:
	_part(round_body, p, Vector3(radius, height, radius), tint)

func build(style: int, side: float) -> ArrayMesh:
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	round_body.radial_segments = 20
	round_body.rings = 0
	round_body.height = 1.0
	round_body.top_radius = 1.0
	round_body.bottom_radius = 1.0
	var paint: Color = ENAMEL[style]
	if style % 2 == 1:
		paint.a = 0.5
	var metal: Color = COPPER if style % 2 == 0 else STEEL
	# Short service ledge on legs, with a rolled steel lip and an enamel fascia.
	_box(Vector3(0, 0.87, 0.56), Vector3(1.85, 0.055, 0.36), STEEL)
	_box(Vector3(0, 0.73, 0.70), Vector3(1.82, 0.23, 0.055), paint)
	_box(Vector3(0, 0.63, 0.73), Vector3(1.81, 0.016, 0.01), COPPER)
	for x: float in [-0.83, 0.83]:
		_box(Vector3(x, 1.46, -0.08), Vector3(0.048, 1.16, 0.055), paint)
		_box(Vector3(x * 0.69, 2.02, -0.12), Vector3(0.036, 0.042, 0.43), STEEL)
		_box(Vector3(x, 0.43, 0.58), Vector3(0.065, 0.86, 0.08), DARK)
	# Shadowed back, shelf, tins and hanging strings of sachets.
	for plank: int in 8:
		var tone: Color = DARK.lightened(0.055 + 0.022 * sin(plank * 2.1))
		_box(Vector3(-0.797 + plank*0.228,1.47,-0.34),Vector3(0.225,1.1,0.04),tone)
	_box(Vector3(0, 1.34, -0.25), Vector3(1.8, 0.04, 0.16), paint)
	# Glass jars are a second, shared transparent surface. Biscuits are opaque.
	for i: int in 5:
		var p: Vector3 = Vector3(-0.70 + i * 0.29, 1.36, -0.23)
		_jar(p, 0.079, 0.22 + 0.02 * (i % 3), style, i)
	
	for i: int in 3:
		for j: int in 5:
			var bag: Vector3 = Vector3(-side * (0.67 + i * 0.092), 1.94 - j * 0.108, 0.10)
			var packet: Color = ENAMEL[(style+i)%4]
			packet.a = 0.5
			_box(bag, Vector3(0.085, 0.105, 0.025), packet)
			_box(bag + Vector3(0, 0.014, 0.015), Vector3(0.066, 0.025, 0.01), Color("ffd77b"))
	_box(Vector3(0, 2.02, 0.06), Vector3(1.32, 0.065, 0.10), DARK)
	_box(Vector3(0, 1.987, 0.09), Vector3(1.26, 0.035, 0.065), Color(0.90, 0.96, 1.0, 0))
	# Boiler on its stove: waisted drum, raised bands, domed lid and chimney, sight glass, brass tap.
	var base: Vector3 = Vector3(side * 0.66, 0.90, 0.54)
	_tin(base + Vector3.UP * 0.065, 0.17, 0.13, DARK)
	_tin(base + Vector3.UP * 0.119, 0.155, 0.026, Color(1, 0.36, 0.06, 0))
	var trim: Color = Color(metal.r * 1.12, metal.g * 1.12, metal.b * 1.12, 0.75)
	_turned(base, [Vector2(0.140, 0.132), Vector2(0.168, 0.150), Vector2(0.168, 0.168), Vector2(0.153, 0.185),
		Vector2(0.146, 0.330), Vector2(0.153, 0.500), Vector2(0.168, 0.515), Vector2(0.168, 0.535), Vector2(0.150, 0.548),
		Vector2(0.138, 0.575), Vector2(0.105, 0.608), Vector2(0.050, 0.628), Vector2(0.0, 0.632)], metal)
	_tin(base + Vector3.UP * 0.262, 0.153, 0.012, trim)
	_tin(base + Vector3.UP * 0.652, 0.026, 0.045, DARK)
	_tin(base + Vector3(0.073, 0.65, 0), 0.016, 0.10, trim)
	for x: float in [-0.172, 0.172]:
		_box(base + Vector3(x, 0.44, 0), Vector3(0.018, 0.11, 0.025), DARK)
	_box(base + Vector3(0.07, 0.36, 0.15), Vector3(0.021, 0.24, 0.02), STEEL)
	_box(base + Vector3(0, 0.23, 0.19), Vector3(0.035, 0.035, 0.11), COPPER)
	_tin(base + Vector3(0, 0.213, 0.235), 0.019, 0.065, COPPER)
	_box(base + Vector3(0, 0.266, 0.22), Vector3(0.085, 0.024, 0.03), DARK)
	for i: int in 3:
		var jar: Vector3 = Vector3(-side * (0.48 + 0.17 * i), 0.90, 0.55)
		_jar(jar, 0.076, _front_height(style, i), style, i+5)
	# What differs between shops: a hand of bananas on one side, or a tray of vadai and buns.
	if style % 2 == 1:
		var hook: Vector3 = Vector3(-side * 0.42, 1.93, 0.14)
		_box(hook + Vector3(0, -0.07, 0), Vector3(0.008, 0.16, 0.008), DARK)
		for row: int in 3:
			for i: int in 5:
				var p: Vector3 = hook + Vector3(-0.07 + i * 0.035, -0.15 - row * 0.085, 0.012 * (i % 2))
				_tin(p, 0.017, 0.082, Color(0.93, 0.76 - 0.03 * row, 0.16, 1.0))
	else:
		var tray: Vector3 = Vector3(side * 0.16, 0.912, 0.62)
		_tin(tray, 0.13, 0.016, STEEL)
		for i: int in 7:
			var a: float = TAU * i / 6.0
			var p: Vector3 = tray + (Vector3.ZERO if i == 6 else Vector3(cos(a), 0, sin(a)) * 0.078)
			_tin(p + Vector3.UP * 0.022, 0.033, 0.028, Color(0.66, 0.36, 0.10, 0.25))
	batch.index()
	return batch.commit()

## A turned body from (radius, height) pairs.
func _turned(base: Vector3, profile: Array[Vector2], tint: Color) -> void:
	for k: int in profile.size() - 1:
		var slope: Vector2 = profile[k + 1] - profile[k]
		var out: Vector2 = Vector2(slope.y, -slope.x).normalized()
		for i: int in 20:
			for c: int in [0, 1, 2, 2, 1, 3]:
				var a: float = TAU * (i + c % 2) / 20.0
				var r: Vector2 = profile[k + (c >> 1)]
				batch.set_normal(Vector3(cos(a) * out.x, out.y, sin(a) * out.x))
				batch.set_color(tint)
				batch.add_vertex(base + Vector3(cos(a) * r.x, r.y, sin(a) * r.x))

func _front_height(style: int, i: int) -> float:
	return 0.19 + 0.043 * ((style + i) % 3)

func _jar(p: Vector3, r: float, h: float, style: int, i: int) -> void:
	var cap: Color = ENAMEL[style]
	cap.a = 0.5
	_tin(p + Vector3.UP * (h-0.011), r*0.91, 0.022, cap)
	round_body.radial_segments = 10
	var count: int = int((h - 0.045)/0.023)
	for j: int in count:
		var y: float = 0.023 + j * 0.023
		var biscuit: Color = Color(0.80 + 0.05*sin(float(j+i)), 0.48 + 0.06*cos(float(i+j)), 0.21, 0.25)
		var centre: Vector3 = p + Vector3(0.007*sin(float(j)*2.1),y,0.006*cos(float(j)*2.1))
		if i % 3 == 1:
			_box(centre, Vector3(r*1.26, 0.018, r*1.25), biscuit)
			_box(centre + Vector3.UP*0.011, Vector3(r*1.12,0.005,r*1.1), Color(0.91,0.64,0.33,0.25))
		else:
			_tin(centre, r*0.78, 0.018, biscuit)
	round_body.radial_segments = 20

func build_glass(style: int, side: float) -> ArrayMesh:
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 5:
		_glass_jar(Vector3(-0.70 + i*0.29, 1.36, -0.23), 0.079, 0.22+0.02*(i%3))
	for i: int in 3:
		_glass_jar(Vector3(-side*(0.48+0.17*i),0.90,0.55),0.076,_front_height(style,i))
	batch.index()
	return batch.commit()

func _glass_jar(p: Vector3, r: float, h: float) -> void:
	var profile: Array[Vector2] = [Vector2(r*0.86, 0.007), Vector2(r,0.021),
		Vector2(r,h-0.039),Vector2(r*0.9,h-0.023),Vector2(r*0.86,h-0.012)]
	for k: int in profile.size()-1:
		for i: int in 16:
			for c: int in [0,2,1,2,3,1]:
				var a: float = TAU*(i+c%2)/16.0
				var n: Vector3 = Vector3(cos(a),0,sin(a))
				var pos: Vector2 = profile[k+(c>>1)]
				batch.set_normal(n)
				batch.add_vertex(p+n*pos.x+Vector3.UP*pos.y)

