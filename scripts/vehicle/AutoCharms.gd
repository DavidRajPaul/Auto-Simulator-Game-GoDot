class_name AutoCharms
extends Node3D
## Dashboard charms for the player's auto (garage "Charms" tab, GameState.CHARMS): lemon-chilli
## string, jasmine garland and a dash bobblehead. They are textured (assets/textures/charms_*.png,
## made by tools/art/gen_charm_textures.py) and simulated, not animated: the hanging ones are
## verlet chains pinned to the windscreen header, the bobblehead is a sprung head. All of them
## live in the auto's own frame, so the auto's acceleration (SignalBus.vehicle_dynamics: lateral
## g, longitudinal g, vertical jolt) reaches them as an opposite inertial force. Turn right and
## they swing left, brake and they swing toward the driver, hit a pothole and they bounce.

const NONE: int = 0
const LEMON_CHILLI: int = 1
const GARLAND: int = 2
const BOBBLEHEAD: int = 3
const BULB_HORN: int = 4
const GROUND_Y: float = AutoRickshawModel.GROUND_Y
const G: float = 9.8
## Hang points inside the windscreen header (model space; the auto drives along -Z).
const HANG_POINT: Vector3 = Vector3(0.30, GROUND_Y + 1.60, -0.64)
## The garland is tied low on the two pillars and sags to the dash lip: it curves and swings, but stays
## in the bottom edge of the view and never crosses the road.
const DASH_Y: float = GROUND_Y + 1.14
const GARLAND_LEFT: Vector3 = Vector3(-0.42, DASH_Y + 0.13, -0.64)
const GARLAND_RIGHT: Vector3 = Vector3(0.44, DASH_Y + 0.13, -0.64)
## Bhopu horn (as on real Chennai autos): a green rubber bulb inside the cab beside the driver's
## right hand, a chrome tube over the front-right pillar and a coiled horn clamped to the outside
## of the pillar. Positions are model space.
const BULB_POS: Vector3 = Vector3(0.44, 0.52, -0.50)
const HORN_CLAMP: Vector3 = Vector3(0.47, 0.52, -0.67)
## Coil centre, 2.5 cm off the front-right panel (outer face x = 0.43 there), plane turned to follow it.
const HORN_COIL: Vector3 = Vector3(0.455, 0.37, -0.745)
const HORN_COIL_YAW: float = 0.62
const HORN_COIL_R: float = 0.07
const BULB_SQUEEZE_S: float = 0.24
const BOBBLE_BASE: Vector3 = Vector3(0.40, GROUND_Y + 1.125, -0.60)
## Fixed physics step and solver settings.
const STEP: float = 1.0 / 120.0
const MAX_STEPS: int = 6
const ITERATIONS: int = 5
const AIR_DRAG: float = 0.992
const GARLAND_SLACK: float = 1.045
const GARLAND_NODES: int = 15
const FLOWER_SCALE: float = 1.45
## The windscreen glass sits just behind the header; hanging charms may not pass through it
## (z) and the dash top stops anything that swings down (y).
const GLASS_Z: float = -0.70
const DRIVER_Z: float = -0.40
## Bobblehead spring: natural frequency (Hz) and damping ratio (low, so it nods a few times).
const BOBBLE_HZ: float = 3.2
const BOBBLE_ZETA: float = 0.09
const BOBBLE_LEN: float = 0.04

## Atlas cells, in 128 px units (x, y, w, h). Keep in step with tools/art/gen_charm_textures.py.
const CELLS: Dictionary = {
	"face": Rect2(0, 0, 2, 2), "turban": Rect2(2, 0, 1, 1), "robe": Rect2(3, 0, 1, 1), "lemon": Rect2(2, 1, 1, 1),
	"chilli": Rect2(3, 1, 1, 1), "jasmine": Rect2(0, 2, 1, 1), "thread": Rect2(1, 2, 1, 1), "rubber": Rect2(2, 2, 1, 1),
	"metal": Rect2(3, 2, 1, 1), "leaf": Rect2(0, 3, 1, 1), "brass": Rect2(1, 3, 1, 1), "bulb": Rect2(2, 3, 1, 1), "chrome": Rect2(3, 3, 1, 1),
}

## Mirrors the in-game charm: -1 follows GameState shown charm, otherwise forced (previews).
@export var forced_charm: int = -1

var charm: int = NONE
var triangle_count: int = 0
var draw_calls: int = 0
## Latest auto acceleration, in g, in the auto's frame.
var lateral_g: float = 0.0
var longitudinal_g: float = 0.0
var _jolt: float = 0.0
var _jolt_t: float = 0.0
var _t: float = 0.0
var _acc: float = 0.0
var _material: StandardMaterial3D
## Hanging charms: chains plus what is drawn on them.
var _chain: Chain
var _items: Array[Node3D] = []
var _threads: MultiMeshInstance3D
var _flowers: MultiMeshInstance3D
var _flower_phase: PackedFloat32Array = PackedFloat32Array()
var _lemon: Node3D
var _chillies: Node3D
## Bobblehead state: angle about X (nod) and Z (side tilt) plus their rates.
var _head: Node3D
var _bulb_horn: Node3D
var _bulb: MeshInstance3D
var _squeeze: float = 0.0
var _nod: Vector2 = Vector2.ZERO
var _nod_rate: Vector2 = Vector2.ZERO

class Chain extends RefCounted:
	var p: PackedVector3Array = PackedVector3Array()
	var q: PackedVector3Array = PackedVector3Array()
	var rest: PackedFloat32Array = PackedFloat32Array()
	var pinned: PackedByteArray = PackedByteArray()

	func add_node(pos: Vector3, pin: bool, link_to_previous: float = 0.0) -> void:
		p.append(pos)
		q.append(pos)
		pinned.append(1 if pin else 0)
		if p.size() > 1:
			rest.append(link_to_previous)

	func step(dt: float, accel: Vector3, drag: float, iterations: int) -> void:
		for i: int in p.size():
			if pinned[i] == 1:
				continue
			var v: Vector3 = (p[i] - q[i]) * drag
			q[i] = p[i]
			p[i] = p[i] + v + accel * dt * dt
		for _it: int in iterations:
			for i: int in p.size() - 1:
				var d: Vector3 = p[i + 1] - p[i]
				var l: float = d.length()
				if l < 0.00001:
					continue
				var corr: Vector3 = d * ((l - rest[i]) / l)
				var a_fixed: bool = pinned[i] == 1
				var b_fixed: bool = pinned[i + 1] == 1
				if a_fixed and b_fixed:
					continue
				if a_fixed:
					p[i + 1] = p[i + 1] - corr
				elif b_fixed:
					p[i] = p[i] + corr
				else:
					p[i] = p[i] + corr * 0.5
					p[i + 1] = p[i + 1] - corr * 0.5

func _ready() -> void:
	name = "Charms"
	_material = StandardMaterial3D.new()
	_material.albedo_texture = load("res://assets/textures/charms_albedo.png") as Texture2D
	_material.normal_enabled = true
	_material.normal_texture = load("res://assets/textures/charms_normal.png") as Texture2D
	_material.normal_scale = 0.8
	_material.roughness = 0.55
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if Engine.is_editor_hint():
		return
	SignalBus.vehicle_loadout_changed.connect(func(_s: VehicleStats) -> void: refresh())
	SignalBus.vehicle_dynamics.connect(apply_dynamics)
	SignalBus.horn_blasted.connect(func(_o: Vector3, _f: Vector3, _r: float, _t: int) -> void: squeeze())
	refresh()

func refresh() -> void:
	set_charm(forced_charm if forced_charm >= 0 else GameState.charm_equipped)

## Feeds the auto's acceleration in (g, in the auto's frame; vertical is the size of the last bump).
func apply_dynamics(lat_g: float, lon_g: float, jolt: float) -> void:
	lateral_g = lat_g
	longitudinal_g = lon_g
	if jolt > 0.15:
		_jolt = maxf(_jolt, minf(jolt, 4.0))
		_jolt_t = 0.0

## The driver squeezes the bulb (called on every horn blast).
func squeeze() -> void:
	if _bulb != null:
		_squeeze = 1.0

func set_charm(index: int) -> void:
	charm = index
	for c: Node in get_children():
		c.queue_free()
	_items.clear()
	_chain = null
	_threads = null
	_flowers = null
	_lemon = null
	_chillies = null
	_head = null
	_bulb_horn = null
	_bulb = null
	_squeeze = 0.0
	triangle_count = 0
	draw_calls = 0
	_nod = Vector2.ZERO
	_nod_rate = Vector2.ZERO
	match index:
		LEMON_CHILLI:
			_build_lemon_chilli()
		GARLAND:
			_build_garland()
		BOBBLEHEAD:
			_build_bobblehead()
		BULB_HORN:
			_build_bulb_horn()
	set_physics_process(false)
	set_process(_chain != null or _head != null or _bulb != null)

func _process(delta: float) -> void:
	_acc += minf(delta, STEP * float(MAX_STEPS))
	while _acc >= STEP:
		_acc -= STEP
		step(STEP)
	_pose()

## One physics step: the auto's acceleration acts on the charm as an opposite force.
func step(dt: float) -> void:
	_t += dt
	_squeeze = maxf(0.0, _squeeze - dt / BULB_SQUEEZE_S)
	# A bump is an up-then-down kick that dies out in about a tenth of a second.
	var vertical: float = 0.0
	if _jolt > 0.0:
		_jolt_t += dt
		vertical = _jolt * 55.0 * sin(_jolt_t * 2.0 * PI * 9.0) * exp(-_jolt_t * 22.0)
		if _jolt_t > 0.4:
			_jolt = 0.0
	# Auto acceleration in its own frame: +x right, +y up, -z forward.
	var car: Vector3 = Vector3(lateral_g * G, vertical, -longitudinal_g * G)
	# A little engine rumble so a parked charm is never perfectly still.
	car.x += sin(_t * 61.0) * 0.05
	car.y += sin(_t * 83.0) * 0.08
	if _chain != null:
		_chain.step(dt, Vector3(0.0, -G, 0.0) - car, AIR_DRAG, ITERATIONS)
		_confine_chain()
	if _head != null:
		_step_head(dt, car)

func _step_head(dt: float, car: Vector3) -> void:
	# Inverted-pendulum-on-a-spring in the auto's frame. Angles: x = side tilt (about Z), y = nod (about X).
	var w0: float = 2.0 * PI * BOBBLE_HZ
	var force: Vector2 = Vector2(-car.x, car.z) / BOBBLE_LEN # inertial push: opposite the auto's acceleration
	# Bumps squash the spring, which kicks the head sideways a little too (the head is never centred).
	force.x += car.y * 0.35 * sin(_t * 17.0)
	force.y += car.y * 0.45
	var acc: Vector2 = force - _nod * (w0 * w0) - _nod_rate * (2.0 * BOBBLE_ZETA * w0)
	_nod_rate += acc * dt
	_nod += _nod_rate * dt
	_nod = _nod.clamp(Vector2(-0.7, -0.7), Vector2(0.7, 0.7))

## Keeps the chain out of the glass, off the driver and above the dash.
func _confine_chain() -> void:
	for i: int in _chain.p.size():
		if _chain.pinned[i] == 1:
			continue
		var v: Vector3 = _chain.p[i]
		v.z = clampf(v.z, GLASS_Z, DRIVER_Z)
		v.y = maxf(v.y, DASH_Y + 0.012)
		_chain.p[i] = v

func _pose() -> void:
	if _bulb != null:
		# Quick squash, slower rubber recovery.
		var k: float = pow(_squeeze, 0.5)
		_bulb.scale = Vector3(1.0 + 0.22 * k, 1.0 - 0.38 * k, 1.0 + 0.22 * k)
		return
	if _head != null:
		_head.rotation = Vector3(_nod.y, 0.0, -_nod.x)
		return
	if _chain == null:
		return
	if _flowers != null:
		_pose_garland()
	else:
		_pose_lemon()

# ---------------------------------------------------------------- mesh building

func _uv(cell: String, u: float, v: float) -> Vector2:
	var r: Rect2 = CELLS[cell]
	var inset: float = 0.03
	return Vector2((r.position.x + inset + u * (r.size.x - 2.0 * inset)) / 4.0, (r.position.y + inset + v * (r.size.y - 2.0 * inset)) / 4.0)

func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _vtx(st: SurfaceTool, p: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(p)

func _tri_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	_vtx(st, a, ua)
	_vtx(st, b, ub)
	_vtx(st, c, uc)

## Quad a-b-c-d (counter-clockwise from outside).
func _quad_uv(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	_tri_uv(st, a, c, b, ua, uc, ub)
	_tri_uv(st, a, d, c, ua, ud, uc)

func _commit(st: SurfaceTool, node_name: String, parent: Node3D) -> MeshInstance3D:
	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _material)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	triangle_count += mesh.surface_get_array_len(0) / 3
	draw_calls += 1
	return mi

func _mesh_of(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _material)
	return mesh

## Surface of revolution about Y: profile points are (radius, y), bottom to top; u runs round, v up.
func _lathe(st: SurfaceTool, centre: Vector3, profile: PackedVector2Array, segs: int, cell: String, squash: Vector3 = Vector3.ONE) -> void:
	var rings: int = profile.size()
	for i: int in rings - 1:
		for s: int in segs:
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var p00: Vector3 = centre + Vector3(sin(a0) * profile[i].x * squash.x, profile[i].y * squash.y, cos(a0) * profile[i].x * squash.z)
			var p10: Vector3 = centre + Vector3(sin(a1) * profile[i].x * squash.x, profile[i].y * squash.y, cos(a1) * profile[i].x * squash.z)
			var p01: Vector3 = centre + Vector3(sin(a0) * profile[i + 1].x * squash.x, profile[i + 1].y * squash.y, cos(a0) * profile[i + 1].x * squash.z)
			var p11: Vector3 = centre + Vector3(sin(a1) * profile[i + 1].x * squash.x, profile[i + 1].y * squash.y, cos(a1) * profile[i + 1].x * squash.z)
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var v0: float = 1.0 - float(i) / float(rings - 1)
			var v1: float = 1.0 - float(i + 1) / float(rings - 1)
			# Counter-clockwise from outside: bottom-left, bottom-right, top-right, top-left.
			if profile[i].x > 0.00001 and profile[i + 1].x > 0.00001:
				_quad_uv(st, p00, p10, p11, p01, _uv(cell, u0, v0), _uv(cell, u1, v0), _uv(cell, u1, v1), _uv(cell, u0, v1))
			elif profile[i].x <= 0.00001:
				_tri_uv(st, p00, p11, p01, _uv(cell, u0, v0), _uv(cell, u1, v1), _uv(cell, u0, v1))
			else:
				_tri_uv(st, p00, p10, p11, _uv(cell, u0, v0), _uv(cell, u1, v0), _uv(cell, u0, v1))

## Sphere-ish profile: radius r with an optional pointed end for a lemon.
func _ball_profile(r: float, rings: int, point: float = 0.0) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in rings + 1:
		var a: float = PI * float(i) / float(rings)
		var y: float = -cos(a) * r
		var rad: float = sin(a) * r
		if point > 0.0 and i == rings:
			y += point
		out.append(Vector2(rad, y))
	return out

## Tapering tube along `dir` (local to a node), for chillies and the spring.
func _cone_tube(st: SurfaceTool, from: Vector3, to: Vector3, r0: float, r1: float, segs: int, cell: String, bend: Vector3 = Vector3.ZERO, rings: int = 4) -> void:
	var axis: Vector3 = (to - from).normalized()
	var side: Vector3 = axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var up: Vector3 = axis.cross(side).normalized()
	var prev: PackedVector3Array = PackedVector3Array()
	for i: int in rings + 1:
		var f: float = float(i) / float(rings)
		var centre: Vector3 = from.lerp(to, f) + bend * sin(f * PI * 0.5) * f
		var r: float = lerpf(r0, r1, pow(f, 0.7))
		var ring: PackedVector3Array = PackedVector3Array()
		for s: int in segs:
			var a: float = TAU * float(s) / float(segs)
			ring.append(centre + side * cos(a) * r + up * sin(a) * r)
		if i > 0:
			for s: int in segs:
				var s2: int = (s + 1) % segs
				var u0: float = float(s) / float(segs)
				var u1: float = float(s + 1) / float(segs)
				var v0: float = float(i - 1) / float(rings)
				var v1: float = float(i) / float(rings)
				_quad_uv(st, prev[s], prev[s2], ring[s2], ring[s], _uv(cell, u0, v0), _uv(cell, u1, v0), _uv(cell, u1, v1), _uv(cell, u0, v1))
		prev = ring

## Unit cylinder along +Y (radius 1, length 1) for thread segments, scaled per segment.
func _unit_thread_mesh() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	_cone_tube(st, Vector3.ZERO, Vector3.UP, 1.0, 1.0, 5, "thread", Vector3.ZERO, 1)
	return _mesh_of(st)

func _make_threads(count: int) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _unit_thread_mesh()
	mm.instance_count = count
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Thread"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	triangle_count += count * 10
	draw_calls += 1
	return mmi

func _set_thread(mmi: MultiMeshInstance3D, i: int, a: Vector3, b: Vector3, radius: float) -> void:
	var d: Vector3 = b - a
	var l: float = d.length()
	if l < 0.0001:
		return
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	mmi.multimesh.set_instance_transform(i, Transform3D(Basis(x * radius, y * l, z * radius), a))

## A node's frame hanging along the chain: -Y points down the chain towards the next node.
func _hang_basis(from: Vector3, to: Vector3) -> Basis:
	var down: Vector3 = (to - from).normalized()
	var y: Vector3 = -down
	var x: Vector3 = y.cross(Vector3.BACK).normalized()
	if x.length() < 0.1:
		x = Vector3.RIGHT
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)

# ---------------------------------------------------------------- lemon + chillies

## Lemon + chillies on a cotton thread: the nazar charm every Chennai auto hangs up. A two-link
## chain (thread, lemon, thread, chillies) so the lemon and the chillies swing out of step.
func _build_lemon_chilli() -> void:
	_chain = Chain.new()
	_chain.add_node(HANG_POINT, true)
	_chain.add_node(HANG_POINT + Vector3(0, -0.085, 0), false, 0.085)
	_chain.add_node(HANG_POINT + Vector3(0, -0.19, 0), false, 0.105)
	_threads = _make_threads(2)
	# Lemon: ball with a small nipple, flattened a little, calyx dot on top.
	_lemon = Node3D.new()
	_lemon.name = "Lemon"
	add_child(_lemon)
	var st: SurfaceTool = _begin()
	_lathe(st, Vector3.ZERO, _ball_profile(0.036, 9, 0.006), 12, "lemon", Vector3(1.0, 1.12, 1.0))
	_lathe(st, Vector3(0, 0.045, 0), PackedVector2Array([Vector2(0.0, -0.004), Vector2(0.008, 0.0), Vector2(0.004, 0.012), Vector2(0.0, 0.014)]), 5, "leaf")
	_commit(st, "LemonMesh", _lemon)
	# Chillies: five tapered curved pods on a short stalk, the thread passing through the calyx.
	_chillies = Node3D.new()
	_chillies.name = "Chillies"
	add_child(_chillies)
	var cs: SurfaceTool = _begin()
	for i: int in 5:
		var f: float = float(i) - 2.0
		var from: Vector3 = Vector3(f * 0.006, -0.004, f * 0.003)
		var to: Vector3 = Vector3(f * 0.026, -0.078 - 0.008 * float(i % 2), f * -0.004)
		_cone_tube(cs, from, to, 0.0085, 0.0015, 6, "chilli", Vector3(f * 0.004, 0.0, 0.006), 4)
		_lathe(cs, from + Vector3(0, 0.004, 0), PackedVector2Array([Vector2(0.0, -0.006), Vector2(0.010, -0.004), Vector2(0.007, 0.006), Vector2(0.0, 0.012)]), 5, "leaf")
	_commit(cs, "ChilliMesh", _chillies)
	_pose_lemon()

func _pose_lemon() -> void:
	var a: Vector3 = _chain.p[0]
	var b: Vector3 = _chain.p[1]
	var c: Vector3 = _chain.p[2]
	_set_thread(_threads, 0, a, b + (a - b).normalized() * 0.04, 0.0035)
	_set_thread(_threads, 1, b, c, 0.0035)
	_lemon.transform = Transform3D(_hang_basis(a, c), b)
	_chillies.transform = Transform3D(_hang_basis(b, c), c)

# ---------------------------------------------------------------- jasmine garland

## Jasmine garland strung between the two pillars: a chain pinned at both ends, with a flower on
## each link, so it sags, sways and ripples with the auto.
func _build_garland() -> void:
	_chain = Chain.new()
	var span: float = GARLAND_LEFT.distance_to(GARLAND_RIGHT)
	var link: float = span * GARLAND_SLACK / float(GARLAND_NODES - 1)
	for i: int in GARLAND_NODES:
		var f: float = float(i) / float(GARLAND_NODES - 1)
		var pos: Vector3 = GARLAND_LEFT.lerp(GARLAND_RIGHT, f)
		pos.y -= sin(f * PI) * 0.1
		_chain.add_node(pos, i == 0 or i == GARLAND_NODES - 1, link)
	_threads = _make_threads(GARLAND_NODES - 1)
	var fm: MultiMesh = MultiMesh.new()
	fm.transform_format = MultiMesh.TRANSFORM_3D
	fm.mesh = _flower_mesh()
	var flowers: int = GARLAND_NODES - 2
	fm.instance_count = flowers
	_flowers = MultiMeshInstance3D.new()
	_flowers.name = "Flowers"
	_flowers.multimesh = fm
	_flowers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flowers)
	triangle_count += flowers * (fm.mesh.surface_get_array_len(0) / 3)
	draw_calls += 1
	_flower_phase.resize(flowers)
	for i: int in flowers:
		_flower_phase[i] = float((i * 53) % 17) / 17.0 * TAU
	# Settle the sag before the first frame.
	for _i: int in 240:
		step(STEP)
	_pose_garland()

## One jasmine blossom: five cupped petals round a yellow eye, facing +Z (towards the driver).
func _flower_mesh() -> ArrayMesh:
	var st: SurfaceTool = _begin()
	var petals: int = 5
	for i: int in petals:
		var a: float = TAU * float(i) / float(petals)
		var dir: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var side: Vector3 = Vector3(-dir.y, dir.x, 0.0)
		var base: Vector3 = dir * 0.004 + Vector3(0, 0, 0.004)
		var l: Vector3 = dir * 0.017 + side * 0.0085 + Vector3(0, 0, 0.0095)
		var r: Vector3 = dir * 0.017 - side * 0.0085 + Vector3(0, 0, 0.0095)
		var tip: Vector3 = dir * 0.029 + Vector3(0, 0, 0.007)
		# base, right shoulder, tip, left shoulder (as seen from +Z the star runs counter-clockwise)
		_quad_uv(st, base, r, tip, l, _uv("jasmine", 0.5, 0.0), _uv("jasmine", 1.0, 0.35), _uv("jasmine", 0.5, 1.0), _uv("jasmine", 0.0, 0.35))
	# Golden eye and a green calyx behind.
	_lathe(st, Vector3(0, 0, 0.0075), PackedVector2Array([Vector2(0.0, -0.002), Vector2(0.0055, 0.0), Vector2(0.0, 0.003)]), 5, "turban")
	_lathe(st, Vector3(0, 0, 0.0), PackedVector2Array([Vector2(0.0, -0.002), Vector2(0.007, 0.0), Vector2(0.0, 0.006)]), 5, "leaf", Vector3(1, 1, 1))
	return _mesh_of(st)

func _pose_garland() -> void:
	var n: int = _chain.p.size()
	for i: int in n - 1:
		_set_thread(_threads, i, _chain.p[i], _chain.p[i + 1], 0.0032)
	for i: int in n - 2:
		var node: int = i + 1
		var tangent: Vector3 = (_chain.p[node + 1] - _chain.p[node - 1]).normalized()
		var x: Vector3 = tangent
		var z: Vector3 = Vector3.BACK
		var y: Vector3 = z.cross(x).normalized()
		z = x.cross(y).normalized()
		var roll: float = _flower_phase[i] + _chain.p[node].x * 3.0
		var b: Basis = Basis(x, y, z).rotated(z, roll).scaled(Vector3.ONE * FLOWER_SCALE)
		var offset: Vector3 = Vector3(0, -0.006, 0.004 * float(1 - 2 * (i % 2)))
		_flowers.multimesh.set_instance_transform(i, Transform3D(b, _chain.p[node] + offset))

# ---------------------------------------------------------------- bobblehead

## Nodding dash bobblehead on a spring: a painted round head (moustache, tilak), saffron turban,
## red robe on a rubber dash pad. The head is a sprung oscillator driven by the auto's acceleration.
func _build_bobblehead() -> void:
	var base: Node3D = Node3D.new()
	base.position = BOBBLE_BASE
	base.name = "BobbleBase"
	add_child(base)
	var st: SurfaceTool = _begin()
	# Rubber pad, flared robe, brushed-metal spring (a real helix) up to the head.
	_lathe(st, Vector3.ZERO, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.044, 0.0), Vector2(0.046, 0.006), Vector2(0.040, 0.012), Vector2(0.0, 0.012)]), 14, "rubber")
	_lathe(st, Vector3(0, 0.012, 0), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.034, 0.0), Vector2(0.030, 0.02), Vector2(0.022, 0.044), Vector2(0.016, 0.058), Vector2(0.0, 0.058)]), 14, "robe")
	var coils: int = 3
	var segs_per: int = 6
	var spring_y0: float = 0.07
	var prev: Vector3 = Vector3(0.012, spring_y0, 0.0)
	for i: int in coils * segs_per:
		var f: float = float(i + 1) / float(coils * segs_per)
		var a: float = TAU * float(coils) * f
		var pt: Vector3 = Vector3(cos(a) * 0.012, spring_y0 + 0.022 * f, sin(a) * 0.012)
		_cone_tube(st, prev, pt, 0.0018, 0.0018, 3, "metal", Vector3.ZERO, 1)
		prev = pt
	_commit(st, "BobbleBody", base)
	_head = Node3D.new()
	_head.name = "BobbleHead"
	_head.position = Vector3(0, 0.092, 0)
	base.add_child(_head)
	var hs: SurfaceTool = _begin()
	_head_sphere(hs, Vector3(0, 0.044, 0), 0.04)
	# Turban: a flattened ball hugging the top of the head, cloth wound round.
	_lathe(hs, Vector3(0, 0.07, 0), _ball_profile(0.036, 6), 12, "turban", Vector3(1.0, 0.7, 1.0))
	_lathe(hs, Vector3(0, 0.092, 0), PackedVector2Array([Vector2(0.0, -0.004), Vector2(0.012, -0.002), Vector2(0.008, 0.012), Vector2(0.0, 0.016)]), 6, "turban")
	# Ears.
	for sx: float in [-1.0, 1.0]:
		_lathe(hs, Vector3(sx * 0.04, 0.044, 0.0), _ball_profile(0.007, 4), 5, "face", Vector3(0.6, 1.2, 1.0))
	_commit(hs, "BobbleHeadMesh", _head)

## Sphere whose u wraps the face cell so the painted face lands on the +Z side (facing the driver).
func _head_sphere(st: SurfaceTool, centre: Vector3, r: float) -> void:
	var segs: int = 16
	var rings: int = 10
	var face: Rect2 = CELLS["face"]
	for i: int in rings:
		var a0: float = PI * float(i) / float(rings)
		var a1: float = PI * float(i + 1) / float(rings)
		for s: int in segs:
			var b0: float = TAU * float(s) / float(segs)
			var b1: float = TAU * float(s + 1) / float(segs)
			var p00: Vector3 = centre + _sph(a0, b0) * r
			var p10: Vector3 = centre + _sph(a0, b1) * r
			var p01: Vector3 = centre + _sph(a1, b0) * r
			var p11: Vector3 = centre + _sph(a1, b1) * r
			# u = 0.5 is the front (+Z). Only about a third of the sphere carries the face; the rest is skin.
			var u0: float = 0.5 + _wrap(b0) / TAU * 1.0
			var u1: float = 0.5 + _wrap(b1) / TAU * 1.0
			var v0: float = float(i) / float(rings)
			var v1: float = float(i + 1) / float(rings)
			var f2: Vector2 = Vector2(face.size.x, face.size.y)
			var uv: Callable = func(u: float, v: float) -> Vector2:
				return Vector2((face.position.x + 0.03 + clampf(u, 0.0, 1.0) * (f2.x - 0.06)) / 4.0, (face.position.y + 0.03 + clampf(v, 0.0, 1.0) * (f2.y - 0.06)) / 4.0)
			_quad_uv(st, p00, p10, p11, p01, uv.call(u0, v0), uv.call(u1, v0), uv.call(u1, v1), uv.call(u0, v1))

func _sph(polar: float, azimuth: float) -> Vector3:
	# polar 0 = top; azimuth 0 = +Z (front).
	return Vector3(sin(polar) * sin(azimuth), cos(polar), sin(polar) * cos(azimuth))

func _wrap(angle: float) -> float:
	return fposmod(angle + PI, TAU) - PI

# ---------------------------------------------------------------- brass bulb horn

## The bhopu horn from the reference photos. The bulb is its own mesh (it squashes); the chrome
## tube, coil, clamp plate and bracket are one static mesh joined to the pillar.
func _build_bulb_horn() -> void:
	_bulb_horn = Node3D.new()
	_bulb_horn.name = "BulbHorn"
	add_child(_bulb_horn)
	# Bulb: a pear of green rubber. Local +Y is the neck and points forward (-Z) along the tube.
	var node: Node3D = Node3D.new()
	node.name = "BulbPivot"
	node.position = BULB_POS
	node.basis = Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	_bulb_horn.add_child(node)
	var bs: SurfaceTool = _begin()
	_lathe(bs, Vector3.ZERO, PackedVector2Array([Vector2(0.0, -0.06), Vector2(0.022, -0.054), Vector2(0.040, -0.034), Vector2(0.046, -0.008), Vector2(0.040, 0.016), Vector2(0.026, 0.034), Vector2(0.016, 0.046), Vector2(0.012, 0.056), Vector2(0.0, 0.056)]), 14, "bulb")
	_bulb = _commit(bs, "Bulb", node)
	var ts: SurfaceTool = _begin()
	var neck: Vector3 = BULB_POS + Vector3(0, 0, -0.056)
	# Chrome tube: neck clip, straight run over the pillar, then it drops to the top of the coil.
	_cone_tube(ts, neck, neck + Vector3(0, 0, -0.025), 0.016, 0.016, 8, "chrome", Vector3.ZERO, 1)
	var run_start: Vector3 = neck + Vector3(0, 0, -0.025)
	var coil_top: Vector3 = HORN_COIL + Vector3(0, HORN_COIL_R, 0)
	_cone_tube(ts, run_start, HORN_CLAMP, 0.0085, 0.0085, 6, "chrome", Vector3.ZERO, 2)
	var bend: Vector3 = HORN_CLAMP.lerp(coil_top, 0.55)
	bend.x += 0.012
	_cone_tube(ts, HORN_CLAMP, bend, 0.0085, 0.0085, 6, "chrome", Vector3.ZERO, 1)
	_cone_tube(ts, bend, coil_top, 0.0085, 0.0085, 6, "chrome", Vector3.ZERO, 1)
	# Ferrule rings where the tube is joined.
	for f: float in [0.35, 0.8]:
		var at: Vector3 = run_start.lerp(HORN_CLAMP, f)
		_cone_tube(ts, at, at + Vector3(0, 0, -0.012), 0.0115, 0.0115, 8, "chrome", Vector3.ZERO, 1)
	var cb: Basis = Basis(Vector3.UP, HORN_COIL_YAW)
	# The coil: about one and a half turns, tightening, in the Y-Z plane, ending in a flared bell.
	var segs: int = 22
	var prev: Vector3 = coil_top
	var last_dir: Vector3 = Vector3.ZERO
	for i: int in segs:
		var f: float = float(i + 1) / float(segs)
		var phi: float = TAU * 1.12 * f
		var r: float = HORN_COIL_R * lerpf(1.0, 0.52, f)
		var pt: Vector3 = HORN_COIL + cb * Vector3(0.0, cos(phi) * r, -sin(phi) * r)
		_cone_tube(ts, prev, pt, lerpf(0.0085, 0.012, f), lerpf(0.0085, 0.012, f + 0.05), 6, "chrome", Vector3.ZERO, 1)
		last_dir = (pt - prev).normalized()
		prev = pt
	# Bell mouth: flares outwards (+X) from the end of the coil.
	_cone_tube(ts, prev, prev + cb * Vector3(0.05, 0, 0), 0.012, 0.034, 10, "chrome", Vector3.ZERO, 3)
	# Clamp plate and bracket tying the coil to the front panel (x 0.46 is the pillar's outer face).
	_box_mesh(ts, HORN_COIL + cb * Vector3(-0.018, HORN_COIL_R * 0.95, 0.0), Vector3(0.05, 0.03, 0.05), "chrome")
	_box_mesh(ts, HORN_COIL + cb * Vector3(-0.018, -HORN_COIL_R * 0.55, HORN_COIL_R * 0.7), Vector3(0.05, 0.022, 0.03), "chrome")
	_box_mesh(ts, HORN_CLAMP + Vector3(-0.012, -0.012, 0.0), Vector3(0.05, 0.035, 0.03), "chrome")
	_commit(ts, "Horn", _bulb_horn)

## Axis-aligned box with a texture cell (clamps, brackets).
func _box_mesh(st: SurfaceTool, centre: Vector3, size: Vector3, cell: String) -> void:
	var h: Vector3 = size * 0.5
	var c: Array[Vector3] = []
	for i: int in 8:
		c.append(centre + Vector3(h.x * (1.0 if (i & 1) != 0 else -1.0), h.y * (1.0 if (i & 2) != 0 else -1.0), h.z * (1.0 if (i & 4) != 0 else -1.0)))
	var uv: Vector2 = _uv(cell, 0.5, 0.5)
	for f: Array in [[0, 1, 3, 2], [5, 4, 6, 7], [4, 0, 2, 6], [1, 5, 7, 3], [2, 3, 7, 6], [4, 5, 1, 0]]:
		_quad_uv(st, c[f[0] as int], c[f[1] as int], c[f[2] as int], c[f[3] as int], uv, uv, uv, uv)
