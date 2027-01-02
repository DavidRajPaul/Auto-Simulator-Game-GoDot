extends Node3D
## World-local host for the first ambient activity. Static city-wide furnishings stay on stalls.
const Counter = preload("res://scripts/world/TeaCounter.gd")
const KIND: String = "tea_master"
const RANGE: float = 45.0
const KEEP_RANGE: float = 52.0
const SWITCH_M: float = 10.0
const COUNTER_VIEW_M: float = 70.0
const GLASS_VIEW_M: float = 34.0
const STALL_OFFSET: Vector3 = Vector3(0.245, 0, -1.10)
# The baked shop walls use these exact livery colours (bake_street_shops.py).
const WALL_LOW: Array[Color] = [Color("1f7a8c"), Color("2f8f3a"), Color("b8322a"), Color("5b3c9a")]
const WALL_HIGH: Array[Color] = [Color("e8c547"), Color("f2efe6"), Color("f4d06f"), Color("8fd3e8")]

var stalls: Array[Node3D] = []
var styles: Array[int] = []
var glass_sets: Array[ArrayMesh] = []
var signs: Array[StandardMaterial3D] = []
var booth_materials: Array[ShaderMaterial] = []
var counters: Array[MeshInstance3D] = []
var glasses: Array[MeshInstance3D] = []
var glass_material: ShaderMaterial = ShaderMaterial.new()
var sets: Array[ArrayMesh] = []
var metal: ShaderMaterial = ShaderMaterial.new()
var tube_strength: float = -1.0
var world_time: float = 0.0
var scan: float = 0.0
var manager: AmbientActivityManager
var enable_parotta: bool = false
var parotta: ParottaService
var master: TeaMasterActor
var _anchors: Array[Transform3D] = []
var _registered: Array[bool] = []

func _make_master() -> AmbientActivityActor:
	master = TeaMasterActor.new()
	master.styles = styles
	return master

func _ready() -> void:
	manager = AmbientActivityManager.new()
	manager.name = "AmbientActivityManager"
	add_child(manager)
	if not manager.prepare_pool(KIND, _make_master, 1, 2) or not manager.configure_pool(KIND, KEEP_RANGE - RANGE, SWITCH_M, false, true):
		push_error("TeaService: could not prewarm tea master")
	if enable_parotta:
		parotta = ParottaService.new()
		parotta.name = "ParottaService"
		add_child(parotta)
		if not parotta.prepare(manager):
			push_error("TeaService: could not prewarm parotta crew")
	manager.seal()
	metal.shader = preload("res://scripts/world/TeaMetal.gdshader")
	metal.set_shader_parameter("surface_field", preload("res://assets/textures/tea_shop/surface_field.png"))
	glass_material.shader = preload("res://scripts/world/TeaGlass.gdshader")
	var sign_textures: Array[Texture2D] = [preload("res://assets/textures/tea_shop/sign_a.png"),
		preload("res://assets/textures/tea_shop/sign_b.png"),preload("res://assets/textures/tea_shop/sign_c.png"),
		preload("res://assets/textures/tea_shop/sign_d.png")]
	for i: int in 4:
		sets.append(Counter.new().build(i, _side(i)))
		glass_sets.append(Counter.new().build_glass(i,_side(i)))
		var sign_mat: StandardMaterial3D = StandardMaterial3D.new()
		sign_mat.albedo_texture = sign_textures[i]
		sign_mat.roughness = 0.63
		# Shop boards stay readable at night, tinted by their own paint.
		sign_mat.emission_enabled = true
		sign_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		sign_mat.emission = Color.WHITE
		sign_mat.emission_texture = sign_textures[i]
		sign_mat.emission_energy_multiplier = 0.12
		signs.append(sign_mat)
		var booth_mat: ShaderMaterial = metal.duplicate() as ShaderMaterial
		booth_mat.set_shader_parameter("booth",true)
		booth_mat.set_shader_parameter("plastic_booth",i%2==1)
		var lo: Color = WALL_LOW[i].srgb_to_linear()
		var hi: Color = WALL_HIGH[i].srgb_to_linear()
		booth_mat.set_shader_parameter("wall_low", Vector3(lo.r, lo.g, lo.b))
		booth_mat.set_shader_parameter("wall_high", Vector3(hi.r, hi.g, hi.b))
		booth_materials.append(booth_mat)
	set_tube_light(GameState.shift_minute)

func _side(style: int) -> float:
	return 1.0 if style < 2 else -1.0

func _furnish(stall: Node3D, mesh: ArrayMesh, material: Material, view_m: float) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.transform = Transform3D(Basis(Vector3.UP, PI), STALL_OFFSET)
	part.visibility_range_end = view_m
	part.visibility_range_end_margin = ViewRange.margin(view_m)
	stall.add_child(part)
	return part

func register(stall: Node3D, path: String) -> void:
	stalls.append(stall)
	var style: int = maxi(0, "abcd".find(path.get_basename().right(1)))
	styles.append(style)
	var sign_mesh: MeshInstance3D = stall.find_child("sign",true,false) as MeshInstance3D
	var booth_mesh: MeshInstance3D = stall.find_child("stall",true,false) as MeshInstance3D
	if sign_mesh != null:
		sign_mesh.material_override = signs[style]
	if booth_mesh != null:
		booth_mesh.material_override = booth_materials[style]
	counters.append(_furnish(stall, sets[style], metal, COUNTER_VIEW_M))
	glasses.append(_furnish(stall, glass_sets[style], glass_material, GLASS_VIEW_M))
	var index: int = stalls.size() - 1
	var anchor: Transform3D = stall.global_transform
	_anchors.append(anchor)
	_registered.append(manager.register_site(_site_id(index), KIND, "city_props", _placement(anchor), RANGE, Vector2(0.0, 24.0), index, anchor, 2.5))
	if not _registered[index]:
		push_warning("TeaService: activity registration failed for stall %d" % index)


## Baked-looking, albedo-tinted tube-light bounce. Only updates shared materials, no lights.
## The shot scene can set this explicitly for deterministic comparisons.
func set_tube_light(minute: float) -> void:
	var m: float = fposmod(minute, 1440.0)
	var night: float = 1.0 - smoothstep(330.0, 420.0, m) + smoothstep(1050.0, 1140.0, m)
	if absf(night - tube_strength) < 0.01:
		return
	tube_strength = night
	metal.set_shader_parameter("tube_strength", night)
	for mat: ShaderMaterial in booth_materials:
		mat.set_shader_parameter("tube_strength", night)
	master.set_tube_strength(night)
	for sign_mat: StandardMaterial3D in signs:
		sign_mat.emission_energy_multiplier = lerpf(0.05, 0.19, night)

func _site_id(index: int) -> String:
	return "tea_%05d" % index

func _placement(anchor: Transform3D) -> Transform3D:
	return anchor * Transform3D(Basis(Vector3.UP, PI), STALL_OFFSET)

## City props are loaded once, not chunk-streamed. Ground snaps can arrive later.
func _sync_sites() -> void:
	for i: int in stalls.size():
		if not _registered[i]:
			continue
		if not is_instance_valid(stalls[i]) or not stalls[i].is_inside_tree():
			manager.unregister_site(_site_id(i))
			_registered[i] = false
			continue
		var anchor: Transform3D = stalls[i].global_transform
		if not anchor.is_equal_approx(_anchors[i]):
			manager.move_site(_site_id(i), _placement(anchor), anchor)
			_anchors[i] = anchor

## One scheduling pass; also used by deterministic test and screenshot scenes.
func reconcile_at(eye: Vector3, tier: int = 2, camera: Camera3D = null) -> void:
	_sync_sites()
	master.world_time = world_time
	if parotta != null:
		parotta.sync(GameState.shift_minute, world_time)
	var visibility: Callable = Callable()
	if is_instance_valid(camera) and camera.is_inside_tree():
		visibility = AmbientActivityManager._sphere_in_frustum.bind(camera.get_frustum())
	manager.reconcile(eye, GameState.shift_minute / 60.0, tier, 0.20, visibility)

func _process(delta: float) -> void:
	world_time += delta
	master.world_time = world_time
	scan -= delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	if scan <= 0.0:
		scan = 0.20
		set_tube_light(GameState.shift_minute)
		if camera == null:
			reconcile_at(Vector3.INF)
			return
		reconcile_at(camera.global_position, int(GameState.settings.get("graphics", 1)), camera)
	master.tick(delta, camera)
	if parotta != null:
		parotta.tick(delta, world_time)
