class_name AutoCharms
extends Node3D
## Dashboard charms for the player's auto (garage "Charms" tab, GameState.CHARMS): lemon-chilli
## string, jasmine garland and a dash bobblehead. Each is one small vertex-coloured mesh (one
## draw call, under 400 triangles) hung in the windscreen. Hanging charms sway with the auto's
## sideways g-force, which arrives on SignalBus.vehicle_dynamics.

const NONE: int = 0
const LEMON_CHILLI: int = 1
const GARLAND: int = 2
const BOBBLEHEAD: int = 3
const GROUND_Y: float = AutoRickshawModel.GROUND_Y
## Hang points inside the windscreen header (model space; the auto drives along -Z).
const HANG_POINT: Vector3 = Vector3(0.30, GROUND_Y + 1.60, -0.64)
const GARLAND_LEFT: Vector3 = Vector3(-0.42, GROUND_Y + 1.60, -0.64)
const GARLAND_RIGHT: Vector3 = Vector3(0.44, GROUND_Y + 1.60, -0.64)
const BOBBLE_BASE: Vector3 = Vector3(0.40, GROUND_Y + 1.125, -0.60)
const SWAY_GAIN: float = 0.9
const SWAY_STIFFNESS: float = 38.0
const SWAY_DAMPING: float = 5.5

## Mirrors the in-game charm: -1 follows GameState.shown charm, otherwise forced (previews).
@export var forced_charm: int = -1

var charm: int = NONE
var triangle_count: int = 0
var _pivot: Node3D
var _head: Node3D
var _sway: float = 0.0
var _sway_speed: float = 0.0
var _lateral_g: float = 0.0
var _t: float = 0.0
var _material: StandardMaterial3D

func _ready() -> void:
	name = "Charms"
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = 0.6
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if Engine.is_editor_hint():
		return
	SignalBus.vehicle_loadout_changed.connect(func(_s: VehicleStats) -> void: refresh())
	SignalBus.vehicle_dynamics.connect(func(lat: float, _lon: float, _j: float) -> void: _lateral_g = lat)
	refresh()

func refresh() -> void:
	set_charm(forced_charm if forced_charm >= 0 else GameState.charm_equipped)

func set_charm(index: int) -> void:
	charm = index
	for c: Node in get_children():
		c.queue_free()
	_pivot = null
	_head = null
	triangle_count = 0
	_sway = 0.0
	_sway_speed = 0.0
	match index:
		LEMON_CHILLI:
			_build_lemon_chilli()
		GARLAND:
			_build_garland()
		BOBBLEHEAD:
			_build_bobblehead()
	set_process(_pivot != null or _head != null)

func _process(delta: float) -> void:
	_t += delta
	# Damped spring: the charm swings out against the turn and settles.
	var target: float = clampf(_lateral_g * SWAY_GAIN, -0.6, 0.6)
	_sway_speed += ((target - _sway) * SWAY_STIFFNESS - _sway_speed * SWAY_DAMPING) * delta
	_sway += _sway_speed * delta
	var idle: float = sin(_t * 2.3) * 0.03
	if _pivot != null:
		_pivot.rotation.z = _sway + idle
		_pivot.rotation.x = sin(_t * 1.7) * 0.02
	if _head != null:
		_head.rotation.z = _sway * 1.4 + sin(_t * 7.0) * 0.07
		_head.rotation.x = cos(_t * 6.1) * 0.08

func _mesh_node(st: SurfaceTool, parent: Node3D, node_name: String) -> MeshInstance3D:
	var mesh: ArrayMesh = MeshKit.finish(st, _material)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	for s: int in mesh.get_surface_count():
		triangle_count += mesh.surface_get_array_len(s) / 3
	return mi

func _sphere(st: SurfaceTool, centre: Vector3, r: float, colour: Color, segs: int = 6) -> void:
	MeshKit.lathe_x(st, centre, PackedVector2Array([Vector2(0.0, -r), Vector2(r * 0.8, -r * 0.6), Vector2(r, 0.0), Vector2(r * 0.8, r * 0.6), Vector2(0.0, r)]), segs, colour)

## Lemon + chillies on a cotton thread: the nazar charm every Chennai auto hangs up.
func _build_lemon_chilli() -> void:
	_pivot = Node3D.new()
	_pivot.name = "Swing"
	_pivot.position = HANG_POINT
	add_child(_pivot)
	var st: SurfaceTool = MeshKit.begin()
	var thread: Color = Color(0.9, 0.88, 0.8)
	MeshKit.tube(st, Vector3.ZERO, Vector3(0, -0.07, 0), 0.004, thread, 4)
	_sphere(st, Vector3(0, -0.105, 0), 0.036, Color(0.96, 0.84, 0.12), 7) # lemon
	MeshKit.tube(st, Vector3(0, -0.14, 0), Vector3(0, -0.20, 0), 0.004, thread, 4)
	for i: int in 5:
		var x: float = (float(i) - 2.0) * 0.013
		var tip: Vector3 = Vector3(x * 2.2, -0.205 - 0.075 - 0.01 * float(i % 2), 0.0)
		MeshKit.tube(st, Vector3(x * 0.3, -0.2, 0.0), tip, 0.007, Color(0.2, 0.62, 0.16), 5) # green chilli
		MeshKit.tube(st, Vector3(x * 0.3, -0.2, 0.0), Vector3(x * 0.3, -0.21, 0.0), 0.009, Color(0.1, 0.35, 0.1), 5)
	_mesh_node(st, _pivot, "LemonChilli")

## Jasmine garland draped along the windscreen header, sagging between the two pillars.
func _build_garland() -> void:
	var st: SurfaceTool = MeshKit.begin()
	var thread: Color = Color(0.25, 0.4, 0.15)
	var flowers: int = 9
	var prev: Vector3 = GARLAND_LEFT
	for i: int in flowers + 1:
		var f: float = float(i) / float(flowers)
		var p: Vector3 = GARLAND_LEFT.lerp(GARLAND_RIGHT, f)
		p.y -= sin(f * PI) * 0.09
		if i > 0:
			MeshKit.tube(st, prev, p, 0.005, thread, 3)
		var white: Color = Color(1.0, 0.98, 0.93) if i % 3 != 0 else Color(0.98, 0.9, 0.55)
		var r: float = 0.027
		MeshKit.lathe_x(st, p + Vector3(0, -0.012, 0), PackedVector2Array([Vector2(0.0, -r), Vector2(r * 0.9, -r * 0.3), Vector2(r * 0.9, r * 0.3), Vector2(0.0, r)]), 4, white)
		prev = p
	_mesh_node(st, self, "Garland")

## Nodding dash bobblehead on a spring: a round head and a red-gold turban-style cap.
func _build_bobblehead() -> void:
	var base: Node3D = Node3D.new()
	base.position = BOBBLE_BASE
	base.name = "BobbleBase"
	add_child(base)
	var st: SurfaceTool = MeshKit.begin()
	MeshKit.tube(st, Vector3.ZERO, Vector3(0, 0.012, 0), 0.04, Color(0.12, 0.12, 0.12), 8)
	MeshKit.tube(st, Vector3(0, 0.012, 0), Vector3(0, 0.07, 0), 0.026, Color(0.78, 0.15, 0.1), 6) # robe
	MeshKit.tube(st, Vector3(0, 0.07, 0), Vector3(0, 0.085, 0), 0.008, Color(0.7, 0.7, 0.72), 4) # spring
	_mesh_node(st, base, "BobbleBody")
	_head = Node3D.new()
	_head.name = "BobbleHead"
	_head.position = Vector3(0, 0.085, 0)
	base.add_child(_head)
	var hs: SurfaceTool = MeshKit.begin()
	_sphere(hs, Vector3(0, 0.04, 0), 0.04, Color(0.86, 0.6, 0.4), 8) # head
	_sphere(hs, Vector3(0, 0.068, 0), 0.034, Color(0.9, 0.7, 0.1), 7) # cap
	MeshKit.box(hs, Vector3(-0.014, 0.043, -0.037), Vector3(0.012, 0.012, 0.006), Color(0.05, 0.05, 0.05))
	MeshKit.box(hs, Vector3(0.014, 0.043, -0.037), Vector3(0.012, 0.012, 0.006), Color(0.05, 0.05, 0.05))
	_mesh_node(hs, _head, "BobbleHeadMesh")
