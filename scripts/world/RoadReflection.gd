class_name RoadReflection
extends Node
## Optional planar reflections on the wet road (High preset, Settings → "Wet road reflections").
## One mirrored camera for the whole city, drawn into a small viewport a few times a second and
## re-projected by the road shader, so it stays anchored while the view turns. Nothing exists
## until the setting is on, and nothing is drawn while the road is dry.
## See docs/CINEMATIC_EFFECTS.md.

## Roads and the ground plane sit on this render layer, which the mirror skips: nothing below the
## road may leak into the picture, and the road never reflects itself. (Layer 20 is water.)
const UNREFLECTED_LAYER: int = 1 << 18
const MIRROR_CULL_MASK: int = ((1 << 18) - 1)
const ROAD_Y: float = 0.06
const WIDTH: int = 384
const RATE_HZ: float = 8.0
const FAR_M: float = 70.0
## A little wider than the view, so a turn between two captures doesn't run off the picture.
const EXTRA_FOV: float = 10.0
const MIN_WETNESS: float = 0.05
## The game's 150 draw-call budget includes the mirror (about 55 on its own, shadows included).
## It stops when main view + mirror would pass the budget and starts again only with room to
## spare, so a street on the edge doesn't flicker. HUD_DRAWS is kept back for the HUD.
const DRAW_BUDGET: int = 150
const HUD_DRAWS: int = 10
const RESUME_MARGIN: int = 10
const FADE_PER_S: float = 2.0

var _streamer: WorldChunkStreamer
var _material: ShaderMaterial
var _plain: Shader
var _variant: Shader
var _viewport: SubViewport
var _mirror: Camera3D
var _elapsed: float = 1.0
var _fits: bool = true
var _amount: float = 0.0
var _mirror_draws: int = 55

func _init(streamer: WorldChunkStreamer = null, material: ShaderMaterial = null) -> void:
	name = "RoadReflection"
	_streamer = streamer
	_material = material
	if material != null:
		_plain = material.shader

static func wanted(settings: Dictionary) -> bool:
	return bool(settings.get("fx_reflections", false)) and int(settings.get("graphics", 1)) >= 2

static func variant_code(code: String) -> String:
	return code.replace("shader_type spatial;", "shader_type spatial;\n#define ROAD_REFLECTIONS")

func _process(delta: float) -> void:
	if _material == null:
		return
	if not wanted(GameState.settings):
		_remove()
		return
	if _viewport == null:
		_create()
	var camera: Camera3D = get_viewport().get_camera_3d()
	# Dry road, or a view looking down from above: no capture.
	if camera == null or _streamer.wetness < MIN_WETNESS or -camera.global_basis.z.y < -0.6:
		_amount = 0.0
		_material.set_shader_parameter("reflection_amount", 0.0)
		_elapsed = 1.0
		return
	var measured: int = _draws(_viewport.get_viewport_rid())
	if measured > 0:
		_mirror_draws = measured
	_fits = within_budget(_draws(get_viewport().get_viewport_rid()), _mirror_draws, _fits)
	# Fades out to the plain wet road (and back) instead of popping.
	_amount = move_toward(_amount, 1.0 if _fits else 0.0, delta * FADE_PER_S)
	_elapsed += delta
	if _fits and _elapsed >= 1.0 / RATE_HZ:
		_elapsed = 0.0
		_capture(camera)
	_material.set_shader_parameter("reflection_amount", _amount)

static func within_budget(main_draws: int, mirror_draws: int, was_within: bool) -> bool:
	var limit: int = DRAW_BUDGET - HUD_DRAWS - (0 if was_within else RESUME_MARGIN)
	return main_draws + mirror_draws <= limit

## 3D draws (visible + shadow) of a viewport's last frame; 0 if it hasn't drawn.
static func _draws(viewport: RID) -> int:
	var total: int = 0
	for type: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		total += RenderingServer.viewport_get_render_info(viewport, type, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	return total

func _create() -> void:
	# Compiled once, when first switched on.
	_variant = Shader.new()
	_variant.code = variant_code(_plain.code)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(WIDTH, WIDTH * 9 / 16)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	_viewport.world_3d = get_viewport().world_3d
	add_child(_viewport)
	_mirror = Camera3D.new()
	_mirror.cull_mask = MIRROR_CULL_MASK
	_mirror.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_viewport.add_child(_mirror)
	_mirror.make_current()
	_material.shader = _variant
	_material.set_shader_parameter("reflection_texture", _viewport.get_texture())
	_material.set_shader_parameter("reflection_height", ROAD_Y)
	_material.set_shader_parameter("reflection_amount", 0.0)

func _remove() -> void:
	if _viewport == null:
		return
	_material.shader = _plain
	_material.set_shader_parameter("reflection_texture", null)
	_viewport.queue_free()
	_viewport = null
	_mirror = null
	_variant = null

## `xf` mirrored in the road plane: the eye below the road, looking up by what the view looks down.
static func mirrored(xf: Transform3D, height: float) -> Transform3D:
	var eye: Vector3 = xf.origin
	eye.y = 2.0 * height - eye.y
	var forward: Vector3 = -xf.basis.z
	forward.y = -forward.y
	var up: Vector3 = xf.basis.y
	up.y = -up.y
	return Transform3D(Basis.looking_at(forward, up), eye)

func _capture(camera: Camera3D) -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var size: Vector2i = Vector2i(WIDTH, maxi(1, roundi(WIDTH * view.y / maxf(view.x, 1.0))))
	if _viewport.size != size:
		_viewport.size = size
	_mirror.global_transform = mirrored(camera.global_transform, ROAD_Y)
	_mirror.fov = minf(camera.fov + EXTRA_FOV, 100.0)
	_mirror.keep_aspect = camera.keep_aspect
	_mirror.near = camera.near
	_mirror.far = FAR_M
	_material.set_shader_parameter("reflection_matrix",
		_mirror.get_camera_projection() * Projection(_mirror.global_transform.affine_inverse()))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
