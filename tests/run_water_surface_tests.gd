extends Node
var passed: int = 0
var failed: int = 0
func _ready() -> void:
	_run.call_deferred()
func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		printerr("FAIL: ", label)
func _run() -> void:
	_check(WaterEnvironmentController.quality_for(0, true) == 0, "Low never advanced")
	_check(WaterEnvironmentController.quality_for(1, true) == 1, "Medium never advanced")
	_check(WaterEnvironmentController.quality_for(2, false) == 1, "High graphics stays safe without explicit opt-in")
	_check(WaterEnvironmentController.quality_for(2, true) == 2, "High is explicit")
	for path: String in ["water_inland", "water_ocean", "water_river", "water_tank"]:
		var file: String = "res://assets/materials/" + path + ".tres"
		var low: ShaderMaterial = WaterEnvironmentController.make_material(file, 0, true)
		var medium: ShaderMaterial = WaterEnvironmentController.make_material(file, 1, true)
		var high: ShaderMaterial = WaterEnvironmentController.make_material(file, 2, true)
		_check(low != medium and medium != high, path + " independent")
		_check(bool(low.get_shader_parameter("still")) and int(low.get_shader_parameter("quality_tier")) == 0, path + " static Low")
		_check(not bool(medium.get_shader_parameter("still")) and int(medium.get_shader_parameter("quality_tier")) == 1, path + " Medium")
		_check(high.shader == WaterEnvironmentController.HIGH_SHADER and int(high.get_shader_parameter("quality_tier")) == 2, path + " High")
		_check(is_equal_approx(float(high.get_shader_parameter("wave_height")), float(medium.get_shader_parameter("wave_height"))), path + " High preserves preset amplitudes")
		_check(high.get_shader_parameter("ripple_noise") == medium.get_shader_parameter("ripple_noise"), path + " High keeps shared texture")
		_check(is_zero_approx(float(medium.get_shader_parameter("night_bioluminescence"))), path + " natural default")
	var puddle: ShaderMaterial = preload("res://assets/materials/water_puddle.tres")
	_check(puddle.shader != WaterEnvironmentController.HIGH_SHADER, "Puddles remain cheap transparent")
	var polygon: PackedVector2Array = PackedVector2Array([Vector2(0,0),Vector2(160,0),Vector2(160,96),Vector2(64,96),Vector2(64,64),Vector2(0,64)])
	var mesh: ArrayMesh = WaterOceanMesh.build(polygon,-0.05)
	_check(mesh != null and mesh.get_surface_count() == 1, "Ocean remains one surface")
	var arr: Array = mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var pinned: int = 0
	var inside: bool = true
	var area: float = 0.0
	for i: int in range(0, idx.size(), 3):
		var a: Vector3 = vertices[idx[i]]
		var b: Vector3 = vertices[idx[i+1]]
		var c: Vector3 = vertices[idx[i+2]]
		var mid: Vector3 = (a+b+c)/3.0
		inside = inside and Geometry2D.is_point_in_polygon(Vector2(mid.x,mid.z), polygon)
		area += (b-a).cross(c-a).length()*0.5
	for p: Vector2 in uv:
		if p.x < 0.01:
			pinned += 1
	_check(inside and absf(area - 13312.0) < 0.2, "No spill or hole in concave clipped polygon")
	_check(pinned > 3 and vertices.size() > 12, "Subdivided, pinned shoreline")
	var f: FileAccess = FileAccess.open("res://data/world/areas.json", FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	var actual: PackedVector2Array = PackedVector2Array()
	for point: Array in data["sea"][0]:
		actual.append(Vector2(float(point[0]),float(point[1])))
	var start: int = Time.get_ticks_msec()
	var real_mesh: ArrayMesh = WaterOceanMesh.build(actual,-0.05)
	var elapsed: int = Time.get_ticks_msec()-start
	var real_indices: PackedInt32Array = real_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	print("Ocean mesh: %d triangles, build %d ms (host CPU, not mobile)" % [real_indices.size()/3,elapsed])
	_check(real_indices.size()/3 > 100 and real_indices.size()/3 <= 40000, "Real Bay triangle budget")
	print("Water surface: %d passed, %d failed" % [passed,failed])
	get_tree().quit(1 if failed else 0)
