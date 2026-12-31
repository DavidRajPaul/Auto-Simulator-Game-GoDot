class_name WaterEnvironmentController
extends Node
## One controller per city; wind is owned by Wind.gd (same shader globals as trees).
## High screen buffers and planar capture are explicit opt-ins, not automatic on Android.
const HIGH_SHADER: Shader = preload("res://shaders/water_advanced.gdshader")
const WATER_LAYER: int = 1 << 19
const REFLECTION_HZ: float = 8.0
const REFLECTION_WIDTH: int = 640
var rain: float = 0.0
var _elapsed: float = 0.0
var _reflect_elapsed: float = 0.0
var _reflection: SubViewport
var _mirror: Camera3D
var _reflection_materials: Array[ShaderMaterial] = []
var _water_nodes: Array[MeshInstance3D] = []
var _shorelines: Array[PackedVector2Array] = []
var _shore_bounds: Array[Rect2] = []

static func quality_for(graphics: int, allow_high: bool) -> int:
	return 0 if graphics <= 0 else (2 if graphics >= 2 and allow_high else 1)

static func make_material(path: String, graphics: int, allow_high: bool) -> ShaderMaterial:
	var mat: ShaderMaterial = (load(path) as ShaderMaterial).duplicate() as ShaderMaterial
	var tier: int = quality_for(graphics, allow_high)
	if tier == 2:
		# Same schema in both variants. Copy the authored values before switching shaders.
		var values: Dictionary = {}
		for info: Dictionary in mat.shader.get_shader_uniform_list():
			var key: String = str(info["name"])
			var value: Variant = mat.get_shader_parameter(key)
			if value != null:
				values[key] = value
		mat.shader = HIGH_SHADER
		for key: String in values:
			mat.set_shader_parameter(key, values[key])
	mat.set_shader_parameter("still", tier == 0)
	mat.set_shader_parameter("quality_tier", tier)
	return mat

func _ready() -> void:
	rain = 1.0 if GameState.is_raining else 0.0
	_publish()
	# The optional planar viewport is created once, only at loading, after the world is ready.
	if bool(ProjectSettings.get_setting("namma_auto/water_high_enabled", false)) and bool(ProjectSettings.get_setting("namma_auto/water_planar_enabled", false)) and int(GameState.settings.get("graphics", 1)) >= 2:
		_prepare_planar.call_deferred()

func _process(delta: float) -> void:
	rain = move_toward(rain, 1.0 if GameState.is_raining else 0.0, delta * 0.35)
	_elapsed += delta
	if _elapsed >= 0.15:
		_elapsed = 0.0
		_publish()
	if _reflection != null:
		_reflect_elapsed += delta
		if _reflect_elapsed >= 1.0 / REFLECTION_HZ:
			_reflect_elapsed = 0.0
			_update_planar()

func _publish() -> void:
	var minute: float = fposmod(GameState.shift_minute, 1440.0)
	var night: float = 1.0 - smoothstep(-0.15, 0.12, Atmosphere.sun_height(minute))
	var sky: Array[Color] = Atmosphere.sky_colours(minute)
	var horizon: Color = sky[2].lerp(sky[3], 0.5).lerp(Color(0.42, 0.47, 0.52), rain * 0.6).srgb_to_linear()
	RenderingServer.global_shader_parameter_set("rain_intensity", rain)
	RenderingServer.global_shader_parameter_set("water_night_factor", night)
	RenderingServer.global_shader_parameter_set("water_sky_colour", Vector3(horizon.r, horizon.g, horizon.b))

func _prepare_planar() -> void:
	# One shared horizontal plane at the inland water height. Ocean differs by only 3 cm.
	# A reflected camera is expensive: do not create it by default. Exclude all water
	# render layers to avoid recursive reads. This is not an oblique clipping plane.
	for node: Node in get_tree().get_nodes_in_group("water_surface"):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or not mesh.material_override is ShaderMaterial:
			continue
		var material: ShaderMaterial = mesh.material_override as ShaderMaterial
		if material.shader != HIGH_SHADER:
			continue
		_water_nodes.append(mesh)
		_reflection_materials.append(material)
	if _water_nodes.is_empty():
		return
	# Bounds of the single inland mesh span most of Chennai. Use individual actual
	# OSM shore outlines for the expensive capture gate, not that combined AABB.
	var f: FileAccess = FileAccess.open("res://data/world/areas.json", FileAccess.READ)
	if f == null:
		return
	var areas: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for key: String in ["water", "sea"]:
		for raw: Array in areas.get(key, []):
			var poly: PackedVector2Array = PackedVector2Array()
			for point: Array in raw:
				poly.append(Vector2(float(point[0]), float(point[1])))
			if poly.size() < 3:
				continue
			var bounds: Rect2 = Rect2(poly[0], Vector2.ZERO)
			for point: Vector2 in poly:
				bounds = bounds.expand(point)
			_shorelines.append(poly)
			_shore_bounds.append(bounds.grow(45.0))
	_reflection = SubViewport.new()
	_reflection.name = "WaterReflection"
	_reflection.size = Vector2i(REFLECTION_WIDTH, 360)
	_reflection.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_reflection.disable_3d = false
	_reflection.world_3d = get_viewport().world_3d
	add_child(_reflection)
	_mirror = Camera3D.new()
	_mirror.cull_mask = ((1 << 20) - 1) & ~WATER_LAYER
	_reflection.add_child(_mirror)
	_mirror.current = true
	for material: ShaderMaterial in _reflection_materials:
		material.set_shader_parameter("planar_texture", _reflection.get_texture())
		material.set_shader_parameter("planar_enabled", false)

func _update_planar() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	# Reject distant bodies cheaply; only then check shoreline segment distance.
	var nearby: bool = false
	var p: Vector2 = Vector2(camera.global_position.x, camera.global_position.z)
	for i: int in _shorelines.size():
		if not _shore_bounds[i].has_point(p):
			continue
		var poly: PackedVector2Array = _shorelines[i]
		if Geometry2D.is_point_in_polygon(p, poly):
			nearby = true
			break
		for j: int in poly.size():
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, poly[j], poly[(j + 1) % poly.size()])) < 2025.0:
				nearby = true
				break
		if nearby:
			break
	if not nearby or camera.global_position.y <= 0.1:
		for m: ShaderMaterial in _reflection_materials:
			m.set_shader_parameter("planar_enabled", false)
		return
	var h: float = -0.02
	var eye: Vector3 = camera.global_position
	eye.y = 2.0 * h - eye.y
	var forward: Vector3 = -camera.global_basis.z
	forward.y = -forward.y
	var up: Vector3 = camera.global_basis.y
	up.y = -up.y
	_mirror.global_position = eye
	_mirror.look_at(eye + forward, up)
	_mirror.fov = camera.fov
	_mirror.near = camera.near
	_mirror.far = minf(camera.far, 400.0)
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	_reflection.size = Vector2i(REFLECTION_WIDTH, maxi(1, roundi(REFLECTION_WIDTH * viewport_size.y / maxf(viewport_size.x, 1.0))))
	var projection: Projection = _mirror.get_camera_projection() * Projection(_mirror.global_transform.affine_inverse())
	for m: ShaderMaterial in _reflection_materials:
		m.set_shader_parameter("planar_height", h)
		m.set_shader_parameter("planar_view_projection", projection)
		m.set_shader_parameter("planar_enabled", true)
	_reflection.render_target_update_mode = SubViewport.UPDATE_ONCE

func _exit_tree() -> void:
	for material: ShaderMaterial in _reflection_materials:
		material.set_shader_parameter("planar_enabled", false)
	RenderingServer.global_shader_parameter_set("rain_intensity", 0.0)
	RenderingServer.global_shader_parameter_set("water_night_factor", 0.0)
