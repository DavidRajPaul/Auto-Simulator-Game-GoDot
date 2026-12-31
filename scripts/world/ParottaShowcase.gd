class_name ParottaShowcase
extends Node3D
## Standalone art prototype. NOT wired into the city or an activity pool.
const MODEL: PackedScene = preload("res://assets/models/city/shops/parotta_showcase.glb")
const ALBEDO: Texture2D = preload("res://assets/textures/parotta/albedo.png")
const ORM: Texture2D = preload("res://assets/textures/parotta/orm.png")
const NORMAL_ATLAS: Texture2D = preload("res://assets/textures/parotta/normal.png")
const PBR: Shader = preload("res://shaders/parotta_pbr.gdshader")
const STEAM: Shader = preload("res://shaders/parotta_steam.gdshader")

var furnishing: MeshInstance3D
var gravy: MeshInstance3D
var tube: MeshInstance3D
var opaque_material: ShaderMaterial
var liquid_material: ShaderMaterial
var tube_material: StandardMaterial3D
var steam_material: ShaderMaterial
var steam_mesh: MeshInstance3D
var tube_strength: float = 0.0

func _ready() -> void:
	var model: Node3D = MODEL.instantiate() as Node3D
	add_child(model)
	furnishing = model.find_child("Furnishing", true, false) as MeshInstance3D
	gravy = model.find_child("Gravy", true, false) as MeshInstance3D
	tube = model.find_child("Tube", true, false) as MeshInstance3D
	if furnishing == null or gravy == null or tube == null:
		push_error("Parotta showcase mesh groups missing")
		return
	opaque_material = _pbr(false)
	liquid_material = _pbr(true)
	furnishing.material_override = opaque_material
	gravy.material_override = liquid_material
	tube_material = StandardMaterial3D.new()
	tube_material.albedo_color = Color(0.78, 0.81, 0.84)
	tube_material.roughness = 0.28
	tube_material.emission = Color(0.82, 0.91, 1.0)
	tube_material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	tube.material_override = tube_material
	for part: MeshInstance3D in [furnishing, gravy, tube]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_steam()
	set_conditions(720.0, true)

func _pbr(is_liquid: bool) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = PBR
	mat.set_shader_parameter("albedo_atlas", ALBEDO)
	mat.set_shader_parameter("orm_atlas", ORM)
	mat.set_shader_parameter("normal_atlas", NORMAL_ATLAS)
	mat.set_shader_parameter("liquid", is_liquid)
	mat.set_shader_parameter("tube_strength", 0.0)
	return mat

func _build_steam() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three localized sources, two crossing cards each; one draw call and no particle nodes.
	for at: Vector3 in [Vector3(-0.84, 1.08, -0.91), Vector3(-0.98, 1.20, 0.77), Vector3(0.23, 1.16, 0.77)]:
		for axis: Vector3 in [Vector3.RIGHT, Vector3.FORWARD]:
			for idx: int in [0, 1, 2, 2, 1, 3]:
				var u: float = float(idx % 2)
				var h: float = float(idx >> 1)
				st.set_uv(Vector2(u, 1.0 - h))
				st.add_vertex(at + (u - 0.5) * axis * (0.15 + h * 0.24) + Vector3.UP * h * 0.55)
	steam_mesh = MeshInstance3D.new()
	steam_mesh.name = "CookingSteam"
	steam_mesh.mesh = st.commit()
	steam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam_material = ShaderMaterial.new()
	steam_material.shader = STEAM
	steam_mesh.material_override = steam_material
	add_child(steam_mesh)

## Warm surfaces do not generate more geometry or new materials.
func set_conditions(minute: float, cooking: bool, shop_open: bool = true) -> void:
	var m: float = fposmod(minute, 1440.0)
	tube_strength = (1.0 - smoothstep(330.0, 420.0, m) + smoothstep(1050.0, 1140.0, m)) if shop_open else 0.0
	opaque_material.set_shader_parameter("tube_strength", tube_strength)
	liquid_material.set_shader_parameter("tube_strength", tube_strength)
	tube_material.emission_enabled = tube_strength > 0.001
	tube_material.emission_energy_multiplier = 1.7 * tube_strength
	steam_material.set_shader_parameter("heat", 1.0 if cooking and shop_open else 0.0)
	steam_mesh.visible = cooking and shop_open
