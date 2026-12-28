class_name AutoMirrors
extends Node
## Working rear-view mirrors for the driver's view: one small viewport looking back, shared by
## both mirror glasses and redrawn a few times a second. Off (no render at all) in other views.

const SIZE: Vector2i = Vector2i(256, 128)
const REDRAW_S: float = 0.12
const EYE: Vector3 = Vector3(0.0, 0.62, 1.45) # auto space, just behind the hood

var material: ShaderMaterial
var active: bool = false
var _view: SubViewport
var _camera: Camera3D
var _t: float = 0.0

func setup(mat: ShaderMaterial) -> void:
	material = mat
	if active:
		set_active(true) # the model was rebuilt (new paint): hand it the view again

func set_active(on: bool) -> void:
	active = on
	if on and _view == null:
		_view = SubViewport.new()
		_view.name = "MirrorView"
		_view.size = SIZE
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.positional_shadow_atlas_size = 0
		add_child(_view)
		_camera = Camera3D.new()
		_camera.fov = 48.0
		_camera.near = 0.3
		_camera.far = 70.0
		_view.add_child(_camera)
		_camera.current = true
	if material != null:
		material.set_shader_parameter("has_view", 1.0 if on else 0.0)
		if on:
			material.set_shader_parameter("view_tex", _view.get_texture())
	_t = REDRAW_S

func _process(delta: float) -> void:
	if not active:
		return
	var auto: Node3D = get_parent() as Node3D
	# Camera3D looks along -Z: half a turn looks back down the road.
	_camera.global_transform = auto.global_transform * Transform3D(Basis(Vector3.UP, PI), EYE)
	_t += delta
	if _t >= REDRAW_S:
		_t = 0.0
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
