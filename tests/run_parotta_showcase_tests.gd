extends Node
var passed: int = 0
var failed: int = 0
func _ready() -> void:
	_run.call_deferred()
func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)
func _run() -> void:
	for variant: int in range(3):
		_test_variant(variant)
	print("Parotta showcase: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _test_variant(variant: int) -> void:
	var shop: ParottaShowcase = ParottaShowcase.new()
	shop.variant = variant
	add_child(shop)
	_check(shop.furnishing != null and shop.gravy != null and shop.tube != null, "three named mesh groups")
	if shop.furnishing == null or shop.gravy == null or shop.tube == null:
		return
	_check(int(shop.opaque_material.get_shader_parameter("variant")) == variant, "variant shader selection")
	var bounds: AABB = shop.furnishing.get_aabb()
	var size: Vector2 = ParottaShowcase.FOOTPRINTS[variant]
	_check(absf(bounds.size.x - size.x) <= 0.32 and absf(bounds.size.z - size.y) <= 0.40, "authored footprint %d" % variant)
	var tris: int = 0
	for part: MeshInstance3D in [shop.furnishing, shop.gravy, shop.tube, shop.steam_mesh]:
		_check(part.mesh.get_surface_count() == 1, "one surface: " + str(part.name))
		var arr: Array = part.mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		tris += (indices.size() if not indices.is_empty() else vertices.size()) / 3
	_check(tris > 0 and tris <= 35000, "showcase triangle ceiling: %d" % tris)
	var uv: PackedVector2Array = shop.furnishing.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var tiles: Dictionary = {}
	var valid: bool = true
	for p: Vector2 in uv:
		valid = valid and p.is_finite() and p.x >= 0.0 and p.x <= 1.0 and p.y >= 0.0 and p.y <= 1.0
		tiles[Vector2i(floori(p.x * 4), floori(p.y * 4))] = true
	_check(valid and tiles.size() >= 12, "bounded UVs span at least twelve material tiles")
	for tex: Texture2D in [ParottaShowcase.ALBEDO, ParottaShowcase.ORM, ParottaShowcase.NORMAL_ATLAS]:
		_check(tex.get_width() == 1024 and tex.get_height() == 1024, "shared 1024 atlas: " + tex.resource_path)
	_check(shop.opaque_material != shop.liquid_material and bool(shop.liquid_material.get_shader_parameter("liquid")), "liquid has its own shader state")
	shop.set_conditions(720.0, true)
	_check(is_zero_approx(shop.tube_strength) and not shop.tube_material.emission_enabled and shop.steam_mesh.visible, "noon tube off, cooking steam on")
	shop.set_conditions(1095.0, true)
	_check(is_equal_approx(shop.tube_strength, 0.5), "tube fades at sunset")
	shop.set_conditions(1200.0, false)
	_check(is_equal_approx(shop.tube_strength, 1.0) and shop.tube_material.emission_enabled, "night tube on")
	_check(not shop.steam_mesh.visible and is_zero_approx(float(shop.steam_material.get_shader_parameter("heat"))), "closed cooking steam off")
	_check(is_equal_approx(float(shop.opaque_material.get_shader_parameter("tube_strength")), 1.0), "bounce follows local tube")
	shop.set_conditions(1200.0, true, false)
	_check(not shop.tube_material.emission_enabled and not shop.steam_mesh.visible, "closed shop at night disables tube and steam")
	var count: int = shop.get_child_count()
	var mat: Material = shop.furnishing.material_override
	for i: int in 100:
		shop.set_conditions(float(i * 25), i % 2 == 0)
	_check(shop.get_child_count() == count and shop.furnishing.material_override == mat, "no allocation of scene nodes/materials on condition changes")
	shop.queue_free()
