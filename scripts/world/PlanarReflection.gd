class_name PlanarReflection
extends SubViewport
## Mirror image of the city in the wet road: a second camera under the road plane, drawn small and
## only while the road is wet, on the High graphics preset. It draws the scene a second time, so
## lower presets keep the lamp streaks only. Road meshes sit on ROAD_LAYER and are left out.

const ROAD_LAYER: int = 1 << 1
const ROAD_Y: float = 0.06
const SCALE: float = 0.33
const FAR_M: float = 90.0
const HIGH: int = 2

var world: Node # WorldChunkStreamer (wetness)
var materials: Array[ShaderMaterial] = []
var _cam: Camera3D

func _ready() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	handle_input_locally = false
	_cam = Camera3D.new()
	_cam.cull_mask = 0xFFFFF & ~ROAD_LAYER
	_cam.far = FAR_M
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cam)
	_cam.make_current()
	process_priority = 1000 # after the driving camera has moved

## The camera seen in a mirror lying on the road (the image comes out upside down).
static func mirrored(t: Transform3D, plane_y: float) -> Transform3D:
	var x: Vector3 = t.basis.x
	var y: Vector3 = t.basis.y
	var z: Vector3 = t.basis.z
	return Transform3D(Basis(Vector3(x.x, -x.y, x.z), Vector3(-y.x, y.y, -y.z), Vector3(z.x, -z.y, z.z)),
		Vector3(t.origin.x, 2.0 * plane_y - t.origin.y, t.origin.z))

static func wanted(quality: int, wetness: float) -> bool:
	return quality >= HIGH and wetness > 0.05

func _process(_delta: float) -> void:
	var main: Viewport = get_parent().get_viewport()
	var view: Camera3D = main.get_camera_3d()
	var on: bool = view != null and wanted(int(GameState.settings.get("graphics", 1)), float(world.get("wetness")))
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	for m: ShaderMaterial in materials:
		m.set_shader_parameter("mirror", 1.0 if on else 0.0)
	if not on:
		return
	var wanted_size: Vector2i = Vector2i(main.get_visible_rect().size * SCALE).max(Vector2i(64, 64))
	if size != wanted_size:
		size = wanted_size
	_cam.fov = view.fov
	_cam.near = view.near
	_cam.keep_aspect = view.keep_aspect
	_cam.global_transform = mirrored(view.get_camera_transform(), ROAD_Y)
	for m: ShaderMaterial in materials:
		m.set_shader_parameter("mirror_tex", get_texture())
