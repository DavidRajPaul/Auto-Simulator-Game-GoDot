extends RefCounted
## Local +Z points at the street. All hard furnishings share one surface.
const ENAMEL: Array[Color] = [Color("186864"), Color("327045"), Color("972d22"), Color("573960")]
const STEEL: Color = Color("b5bfc2")
const BRASS: Color = Color("cb8840")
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
	round_body.radial_segments = 14
	round_body.rings = 0
	round_body.height = 1.0
	round_body.top_radius = 1.0
	round_body.bottom_radius = 1.0
	var paint: Color = ENAMEL[style]
	var metal: Color = BRASS if style % 2 == 0 else STEEL
	# Short service ledge on legs, with a rolled steel lip and an enamel fascia.
	_box(Vector3(0, 0.87, 0.56), Vector3(1.85, 0.055, 0.36), STEEL)
	_box(Vector3(0, 0.73, 0.70), Vector3(1.82, 0.23, 0.055), paint)
	_box(Vector3(0, 0.63, 0.73), Vector3(1.81, 0.016, 0.01), BRASS)
	for x: float in [-0.83, 0.83]:
		_box(Vector3(x, 1.46, -0.08), Vector3(0.048, 1.16, 0.055), paint)
		_box(Vector3(x * 0.69, 2.02, -0.12), Vector3(0.036, 0.042, 0.43), STEEL)
		_box(Vector3(x, 0.43, 0.58), Vector3(0.065, 0.86, 0.08), DARK)
	# Shadowed back, shelf, tins and hanging strings of sachets.
	_box(Vector3(0, 1.47, -0.34), Vector3(1.82, 1.1, 0.04), DARK)
	_box(Vector3(0, 1.34, -0.25), Vector3(1.8, 0.04, 0.16), paint)
	for i: int in 9:
		var p: Vector3 = Vector3(-0.76 + i * 0.19, 1.46, -0.23)
		_tin(p, 0.072, 0.20, STEEL if i % 2 else BRASS)
		_tin(p + Vector3.UP * 0.10, 0.076, 0.025, paint)
	for i: int in 3:
		for j: int in 5:
			var bag: Vector3 = Vector3(-side * (0.67 + i * 0.092), 1.94 - j * 0.108, 0.10)
			_box(bag, Vector3(0.085, 0.105, 0.025), ENAMEL[(style + i) % 4])
			_box(bag + Vector3(0, 0.014, 0.015), Vector3(0.066, 0.025, 0.01), Color("ffd77b"))
	_box(Vector3(0, 2.02, 0.06), Vector3(1.32, 0.065, 0.10), DARK)
	_box(Vector3(0, 1.987, 0.09), Vector3(1.26, 0.035, 0.065), Color(1, 0.87, 0.62, 0))
	# Banded boiler, stepped lid, steam vent, gauge, tap and burner.
	var base: Vector3 = Vector3(side * 0.66, 0.90, 0.54)
	_tin(base + Vector3.UP * 0.065, 0.17, 0.13, DARK)
	_tin(base + Vector3.UP * 0.119, 0.155, 0.026, Color(1, 0.36, 0.06, 0))
	_tin(base + Vector3.UP * 0.345, 0.159, 0.42, metal)
	for y: float in [0.15, 0.19, 0.51, 0.55]:
		_tin(base + Vector3.UP * y, 0.169, 0.018, metal.lightened(0.32))
	_tin(base + Vector3.UP * 0.578, 0.127, 0.05, metal)
	_tin(base + Vector3.UP * 0.627, 0.032, 0.06, DARK)
	_tin(base + Vector3(0.073, 0.63, 0), 0.013, 0.068, STEEL)
	_box(base + Vector3(0.07, 0.36, 0.15), Vector3(0.021, 0.24, 0.02), STEEL)
	_box(base + Vector3(0, 0.23, 0.19), Vector3(0.035, 0.035, 0.11), BRASS)
	_tin(base + Vector3(0, 0.213, 0.235), 0.019, 0.065, BRASS)
	_box(base + Vector3(0, 0.266, 0.22), Vector3(0.085, 0.024, 0.03), DARK)
	for i: int in 3:
		var jar: Vector3 = Vector3(-side * (0.48 + 0.16 * i), 0.90, 0.55)
		var h: float = 0.19 + 0.043 * ((style + i) % 3)
		_tin(jar + Vector3.UP * h * 0.5, 0.072, h, Color("bc772f").lightened(i * 0.12))
		_tin(jar + Vector3.UP * h, 0.076, 0.03, paint)
		_tin(jar + Vector3.UP * h * 0.55, 0.073, 0.056, Color("efd9ac"))
	batch.index()
	return batch.commit()
