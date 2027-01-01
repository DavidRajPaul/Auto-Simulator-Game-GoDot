class_name SunShafts
extends Node
## Optional light shafts through trees and between buildings at a low sun (High preset,
## Settings → "Sun rays"). Hidden, and so free, at night, around noon, under heavy cloud, when
## facing away from the sun and when switched off. See docs/CINEMATIC_EFFECTS.md.

const SHADER: Shader = preload("res://shaders/sun_shafts.gdshader")
const MAX_STRENGTH: float = 0.5

var _streamer: WorldChunkStreamer
var _quad: MeshInstance3D
var _material: ShaderMaterial
var _rain: float = 0.0

func _init(streamer: WorldChunkStreamer = null) -> void:
	name = "SunShafts"
	_streamer = streamer

static func wanted(settings: Dictionary) -> bool:
	return bool(settings.get("fx_light_shafts", false)) and int(settings.get("graphics", 1)) >= 2

static func sun_direction(minute: float) -> Vector3:
	var t: float = (minute - Atmosphere.SUNRISE_MIN) / (Atmosphere.SUNSET_MIN - Atmosphere.SUNRISE_MIN)
	return Vector3(cos(PI * t), Atmosphere.sun_height(minute) * sin(deg_to_rad(Atmosphere.MAX_ELEVATION_DEG)), 0.35).normalized()

## 0..1 for this time and weather: a low sun above the horizon, not under a closed sky. Wet air
## just after rain, with the cloud breaking, shows them strongest.
static func weather_strength(minute: float, rain: float, wetness: float) -> float:
	var h: float = Atmosphere.sun_height(minute)
	var low: float = smoothstep(0.01, 0.09, h) * (1.0 - smoothstep(0.35, 0.55, h))
	return low * (1.0 - smoothstep(0.25, 0.7, rain)) * lerpf(0.75, 1.0, wetness)

func _process(delta: float) -> void:
	_rain = move_toward(_rain, 1.0 if GameState.is_raining else 0.0, delta * 0.25)
	var camera: Camera3D = get_viewport().get_camera_3d()
	var amount: float = 0.0
	var sun: Vector3 = Vector3.UP
	if wanted(GameState.settings) and camera != null:
		var wetness: float = _streamer.wetness if _streamer != null else 0.0
		amount = weather_strength(GameState.shift_minute, _rain, wetness)
		sun = sun_direction(GameState.shift_minute)
		# Fades in as the view turns toward the sun.
		amount *= smoothstep(0.45, 0.8, sun.dot(-camera.global_basis.z))
	if amount <= 0.005:
		if _quad != null:
			_quad.visible = false
		return
	if _quad == null:
		_create()
	_quad.visible = true
	_quad.global_position = camera.global_position
	_material.set_shader_parameter("sun_direction", sun)
	_material.set_shader_parameter("shaft_colour", Atmosphere.sky_colours(GameState.shift_minute)[7])
	_material.set_shader_parameter("strength", amount * MAX_STRENGTH)

func _create() -> void:
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.render_priority = 100
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(1.0, 1.0)
	_quad = MeshInstance3D.new()
	_quad.mesh = mesh
	_quad.material_override = _material
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.extra_cull_margin = 10000.0
	_quad.layers = RoadReflection.UNREFLECTED_LAYER
	_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_quad)
