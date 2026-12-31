class_name ParottaShowcase
extends Node3D
## Shared static art; city service owns placement and activity scheduling.
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/city/shops/parotta_showcase.glb"),
	preload("res://assets/models/city/shops/parotta_showcase_1.glb"),
	preload("res://assets/models/city/shops/parotta_showcase_2.glb"),
]
const SIGNS: Texture2D = preload("res://assets/textures/parotta/signs.png")
const FOOTPRINTS: Array[Vector2] = [Vector2(3.74, 2.80), Vector2(2.70, 2.12), Vector2(5.10, 3.30)]
@export_range(0, 2) var variant: int = 0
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
	variant = clampi(variant, 0, MODELS.size() - 1)
	var model: Node3D = MODELS[variant].instantiate() as Node3D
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
	tube_material.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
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
	mat.set_shader_parameter("sign_atlas", SIGNS)
	mat.set_shader_parameter("variant", variant)
	mat.set_shader_parameter("footprint", FOOTPRINTS[variant])
	mat.set_shader_parameter("tube_y", [2.22, 2.02, 2.44][variant])
	mat.set_shader_parameter("tube_strength", 0.0)
	return mat

func _build_steam() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Three localized sources, two crossing cards each; one draw call and no particle nodes.
	var sources: Array[Vector3] = [Vector3(-0.87, 1.08, -0.62), Vector3(-0.88, 1.18, 0.865), Vector3(0.47, 1.18, 0.83)]
	if variant == 1:
		sources = [Vector3(-0.62, 1.08, -0.39), Vector3(-0.42, 1.20, 0.575)]
	elif variant == 2:
		sources = [Vector3(-1.25, 1.08, -0.78), Vector3(-1.52, 1.23, 1.12), Vector3(-0.18, 1.18, 1.08)]
	for at: Vector3 in sources:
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
	tube_material.emission_energy_multiplier = 1.15 * tube_strength
	steam_material.set_shader_parameter("heat", 1.0 if cooking and shop_open else 0.0)
	steam_mesh.visible = cooking and shop_open

