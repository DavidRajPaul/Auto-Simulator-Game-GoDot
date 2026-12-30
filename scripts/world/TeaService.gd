extends Node3D
## One animated tea master for the whole city, moved to the nearest stall (they are spaced 65 m
## apart). Each stall's counter and jars are its own, so only the man and his mugs come and go.
const Counter = preload("res://scripts/world/TeaCounter.gd")
const PEOPLE: Array[PackedScene] = [
	preload("res://assets/models/people/man_lungi.glb"),
	preload("res://assets/models/people/man_lungi_2.glb"),
	preload("res://assets/models/people/man_lungi_3.glb")]
const RANGE: float = 45.0        ## the master appears within this of the camera ...
const KEEP_RANGE: float = 52.0   ## ... stays until this ...
const SWITCH_M: float = 10.0     ## ... and only moves to a stall that is this much nearer
const COUNTER_VIEW_M: float = 70.0
const GLASS_VIEW_M: float = 34.0
const STALL_OFFSET: Vector3 = Vector3(0.245, 0, -1.10)
const CUP_TOP_Y: float = 0.062
const POUR_TILT: float = 1.45
const RING: int = 6
const HAND_TIME: float = 2.35
const SAMPLES: int = 21
# The baked shop walls use these exact livery colours (bake_street_shops.py).
const WALL_LOW: Array[Color] = [Color("1f7a8c"), Color("2f8f3a"), Color("b8322a"), Color("5b3c9a")]
const WALL_HIGH: Array[Color] = [Color("e8c547"), Color("f2efe6"), Color("f4d06f"), Color("8fd3e8")]

var stalls: Array[Node3D] = []
var styles: Array[int] = []
var models: Array[Node3D] = []
var rigs: Array[Skeleton3D] = []
var glass_sets: Array[ArrayMesh] = []
var signs: Array[StandardMaterial3D] = []
var booth_materials: Array[ShaderMaterial] = []
var counters: Array[MeshInstance3D] = []
var glasses: Array[MeshInstance3D] = []
var glass_material: ShaderMaterial = ShaderMaterial.new()
var cup_materials: Array[ShaderMaterial] = []
var grips: Array = []  ## per model: [right TeaGrip.Hand, left]
var wrist_bend: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])  ## radians, for tests
var sets: Array[ArrayMesh] = []
var steam: MeshInstance3D
var cups: Array[MeshInstance3D] = []
var flow: ArrayMesh = ArrayMesh.new()
var ribbon: MeshInstance3D
var points: PackedVector3Array = PackedVector3Array()
var metal: ShaderMaterial = ShaderMaterial.new()
var vapour: ShaderMaterial = ShaderMaterial.new()
var active: int = -1
var rig: Skeleton3D
var clock: float = 0.0
var speed: float = 1.0
var elapsed: float = 0.0
var world_time: float = 0.0  ## never reset, so the pour carries on across activations
var scan: float = 0.0
var facing: bool = false
var tube_strength: float = -1.0
var master_materials: Array[StandardMaterial3D] = []

func _piece(shape: Mesh, material: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = shape
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _ready() -> void:
	hide()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	metal.shader = preload("res://scripts/world/TeaMetal.gdshader")
	metal.set_shader_parameter("surface_field", preload("res://assets/textures/tea_shop/surface_field.png"))
	glass_material.shader = preload("res://scripts/world/TeaGlass.gdshader")
	var sign_textures: Array[Texture2D] = [preload("res://assets/textures/tea_shop/sign_a.png"),
		preload("res://assets/textures/tea_shop/sign_b.png"),preload("res://assets/textures/tea_shop/sign_c.png"),
		preload("res://assets/textures/tea_shop/sign_d.png")]
	vapour.shader = preload("res://scripts/world/TeaSteam.gdshader")
	for scene: PackedScene in PEOPLE:
		var person: Node3D = scene.instantiate() as Node3D
		add_child(person)
		person.hide()
		models.append(person)
		person.process_mode = Node.PROCESS_MODE_DISABLED
		var bones: Skeleton3D = person.find_child("Skeleton3D", true, false) as Skeleton3D
		bones.reset_bone_poses()
		rigs.append(bones)
		var hands: Array[TeaGrip.Hand] = []
		grips.append(hands)
		for child: Node in person.find_children("*", "MeshInstance3D", true, false):
			var body: MeshInstance3D = child as MeshInstance3D
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if body.skin != null and hands.is_empty():
				body.mesh = TeaGrip.shape(body.mesh as ArrayMesh, body.skin, bones, hands)
			var cloth: StandardMaterial3D = body.get_active_material(0).duplicate() as StandardMaterial3D
			if cloth != null:
				cloth.emission_enabled = true
				cloth.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				cloth.emission_texture = cloth.albedo_texture
				cloth.emission = Color(0.87, 0.94, 1.0)
				# A touch of the tube light above him, tinted by his own colours so he never glows.
				cloth.emission_energy_multiplier = 0.06
				master_materials.append(cloth)
				body.material_override = cloth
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
	steam = _piece(_plume(), vapour)
	var cup: ArrayMesh = _tumbler()
	for i: int in 2:
		var tea_cup: ShaderMaterial = metal.duplicate() as ShaderMaterial
		cup_materials.append(tea_cup)
		cups.append(_piece(cup, tea_cup))
	_build_stream()
	set_tube_light(GameState.shift_minute)

## The poured tea: one small tube, its buffer allocated once and rewritten in place.
func _build_stream() -> void:
	points.resize(SAMPLES * RING)
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in points.size():
		var a: float = TAU * (i % RING) / RING
		normals.append(Vector3(cos(a), 0.0, sin(a)))
		uvs.append(Vector2(float(i % RING) / RING, float(i / RING) / (SAMPLES - 1)))
	for i: int in SAMPLES - 1:
		for j: int in RING:
			var a: int = i * RING + j
			var b: int = i * RING + (j + 1) % RING
			indices.append_array(PackedInt32Array([a, b, a + RING, a + RING, b, b + RING]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	flow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	flow.custom_aabb = AABB(Vector3(-0.5, 0.8, 0.1), Vector3(1.0, 1.1, 0.6))
	var tea_material: ShaderMaterial = ShaderMaterial.new()
	tea_material.shader = preload("res://scripts/world/TeaPour.gdshader")
	ribbon = _piece(flow, tea_material)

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
	for mat: ShaderMaterial in cup_materials:
		mat.set_shader_parameter("tube_strength", night)
	for cloth: StandardMaterial3D in master_materials:
		cloth.emission_energy_multiplier = lerpf(0.06, 0.30, night)
	for sign_mat: StandardMaterial3D in signs:
		sign_mat.emission_energy_multiplier = lerpf(0.05, 0.19, night)

func _process(delta: float) -> void:
	world_time += delta
	scan -= delta
	if scan <= 0.0:
		scan = 0.20
		set_tube_light(GameState.shift_minute)
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera == null:
			hide()
			active = -1
			return
		select_near(camera.global_position)
		facing = active >= 0 and not camera.is_position_behind(to_global(Vector3.UP * 1.35))
	if active < 0 or not facing:
		return
	elapsed += delta
	if elapsed + 0.000001 >= 1.0 / 30.0:
		elapsed = 0.0
		clock = _clock_for(active)
		pose(clock)

func _clock_for(stall: int) -> float:
	return fmod(world_time * (0.92 + 0.037 * (stall % 6)) + stall * 1.37, HAND_TIME * 2.0)

## Distance from eye to a stall it can be shown at, or INF. Behind the booth it is hidden anyway.
func _reach_of(i: int, eye: Vector3) -> float:
	var offset: Vector3 = eye - stalls[i].global_position
	return offset.length() if offset.dot(stalls[i].global_basis.z) < 2.5 else INF

func select_near(eye: Vector3) -> void:
	var best: float = RANGE
	var choice: int = -1
	for i: int in stalls.size():
		var d: float = _reach_of(i, eye)
		if d < best:
			best = d
			choice = i
	if active >= 0:
		var held: float = _reach_of(active, eye)
		if held < KEEP_RANGE and (choice < 0 or best > held - SWITCH_M):
			choice = active
	if choice < 0:
		active = -1
		hide()
		return
	# Follow the streamer's delayed ground snap, including on the same stall.
	global_transform = stalls[choice].global_transform * Transform3D(Basis(Vector3.UP, PI), STALL_OFFSET)
	if choice == active:
		return
	active = choice
	var style: int = styles[choice]
	var who: int = (style + (choice >> 2)) % rigs.size()
	rig = rigs[who]
	for i: int in models.size():
		models[i].visible = i == who
	steam.position = Vector3(_side(style) * 0.66 + 0.073, 1.61, 0.54)
	vapour.set_shader_parameter("seed_offset", float(choice % 17))
	clock = _clock_for(choice)
	elapsed = 0.0
	pose(clock)
	reset_physics_interpolation()
	show()

func _plume() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer: int in 2:
		var axis: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, -0.48 + layer * 1.33)
		for row: int in 8:
			for corner: int in [0, 1, 2, 2, 1, 3]:
				var x: float = float(corner % 2)
				var h: float = (row + (corner >> 1)) / 8.0
				st.set_uv(Vector2(x, 1.0 - h))
				st.set_normal(axis.cross(Vector3.UP))
				st.set_color(Color(float(layer), 0, 0))
				st.add_vertex(axis * (x - 0.5) * 0.34 + Vector3.UP * h * 0.47)
	return st.commit()

func _ring_quads(st: SurfaceTool, profile: Array[Vector2], tints: Array[Color]) -> void:
	for k: int in profile.size() - 1:
		var slope: Vector2 = profile[k + 1] - profile[k]
		var out: Vector2 = Vector2(slope.y, -slope.x).normalized()
		for i: int in 16:
			for c: int in [0, 1, 2, 2, 1, 3]:
				var a: float = TAU * (i + c % 2) / 16.0
				var r: Vector2 = profile[k + (c >> 1)]
				st.set_normal(Vector3(cos(a) * out.x, out.y, sin(a) * out.x))
				st.set_color(tints[k])
				st.add_vertex(Vector3(cos(a) * r.x, r.y, sin(a) * r.x))

## Rounded D-shaped welded steel rod. Ends enter the wall; no separate draw call.
static func handle_path() -> PackedVector3Array:
	var z: float = -TeaGrip.HANDLE_TO_CUP
	return PackedVector3Array([
		Vector3(0, -0.048, -0.033), Vector3(0, -0.049, z + 0.027),
		Vector3(0, -0.047, z + 0.003), Vector3(0, -0.046, z),
		Vector3(0, 0.040, z), Vector3(0, 0.053, z + 0.006),
		Vector3(0, 0.057, z + 0.027), Vector3(0, 0.044, -0.043)])

func _welded_handle(st: SurfaceTool, tint: Color) -> void:
	var path: PackedVector3Array = handle_path()
	var axes: PackedVector3Array = PackedVector3Array()
	for i: int in path.size():
		var tangent: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		axes.append(tangent.cross(Vector3.RIGHT).normalized())
	for i: int in path.size() - 1:
		for j: int in 8:
			for c: int in [0, 2, 1, 2, 3, 1]:
				var row: int = i + (c >> 1)
				var a: float = TAU * (j + c % 2) / 8.0
				var n: Vector3 = axes[row] * cos(a) - Vector3.RIGHT * sin(a)
				st.set_normal(n)
				st.set_color(tint)
				st.add_vertex(path[row] + n * TeaGrip.BAR_RADIUS)

## Steel mug: a vertical handle bar the fingers close round, at -Z. Tea surface vertices carry
## alpha 0.25 so the shader can raise and lower the level.
func _tumbler() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel: Color = Color(0.74, 0.77, 0.79, 0.75)
	var tea: Color = Color(0.66, 0.43, 0.24, 0.25)
	_ring_quads(st, [Vector2(0, -0.062), Vector2(0.032, -0.062), Vector2(0.045, 0.055),
		Vector2(0.048, 0.058), Vector2(0.047, CUP_TOP_Y), Vector2(0.043, CUP_TOP_Y), Vector2(0.033, -0.054), Vector2(0, -0.054)],
		[steel, steel, steel, steel, steel, steel, steel])
	_ring_quads(st, [Vector2(0.041, 0.038), Vector2(0, 0.038)], [tea])
	_welded_handle(st, steel)
	st.index()
	return st.commit()

# Rotate from the actual rest pose so both Mixamo arms keep their bind roll.
func _aim(b: int, rest_dir: Vector3, target: Vector3) -> void:
	var parent: Basis = rig.get_bone_global_pose(rig.get_bone_parent(b)).basis
	var rest: Basis = rig.get_bone_global_rest(b).basis
	var turn: Basis = Basis(Quaternion(rest_dir.normalized(), target.normalized()))
	rig.set_bone_pose_rotation(b, (parent.inverse() * turn * rest).orthonormalized().get_rotation_quaternion())

func _arm_to(arm: int, wrist: Vector3, pole: Vector3) -> Vector3:
	var fore: int = arm + 1
	var start: Vector3 = rig.get_bone_global_rest(arm).origin
	var upper: Vector3 = rig.get_bone_global_rest(fore).origin - start
	var lower: Vector3 = rig.get_bone_global_rest(arm + 2).origin - start - upper
	var line: Vector3 = wrist - start
	var d: float = clampf(line.length(), absf(upper.length() - lower.length()) + 0.01, upper.length() + lower.length() - 0.004)
	var along: float = (upper.length_squared() - lower.length_squared() + d*d) / (2.0*d)
	var bend: Vector3 = pole.slide(line.normalized()).normalized()
	var elbow: Vector3 = line.normalized() * along + bend * sqrt(maxf(0.0, upper.length_squared() - along*along))
	_aim(arm, upper, elbow)
	_aim(fore, lower, line.normalized() * d - elbow)
	return (line.normalized() * d - elbow).normalized()

## One relationship ties mug and hand: the handle bar sits in the curled fingers. The arm is
## solved for the wanted mug, then the mug is placed from the hand that was actually reached.
func _reach(i: int, side: float, centre: Vector3, roll: float, lift: float) -> void:
	var hand: TeaGrip.Hand = (grips[_who()] as Array)[i]
	var arm: int = hand.bone - 2
	var fingers: Vector3 = Vector3(-side * sin(0.36), 0.0, cos(0.36))
	var pole: Vector3 = Vector3(side * (0.45 + 0.75 * lift), -1.0 + 0.55 * lift, -0.3)
	var turn: Basis = Basis.IDENTITY
	var cup: Basis = Basis.IDENTITY
	var forearm: Vector3 = fingers
	var wrist: Vector3 = centre
	for step: int in 3:
		var across: Vector3 = (Vector3.UP - fingers * fingers.y).normalized().rotated(fingers, roll)
		cup = Basis(across.cross(fingers), across, fingers)
		turn = cup * hand.rest_frame().inverse()
		wrist = centre - fingers * TeaGrip.HANDLE_TO_CUP - turn * hand.bar_offset()
		forearm = _arm_to(arm, wrist, pole)
		# The hand follows the forearm part of the way up or down, so the wrist stays easy.
		var pitch: float = clampf(asin(clampf(forearm.y, -1.0, 1.0)) * 0.6, -0.5, 0.6)
		fingers = Vector3(-side * sin(0.36) * cos(pitch), sin(pitch), cos(0.36) * cos(pitch))
	# Carry most of the pour's roll in the forearm (pronation) so the wrist skin does not pinch.
	var fore: int = arm + 1
	var rest_hand: Basis = rig.get_bone_global_rest(hand.bone).basis
	var fore_rest: Basis = rig.get_bone_global_rest(fore).basis
	var follow: Basis = rig.get_bone_global_pose(fore).basis * fore_rest.inverse() * rest_hand
	var want: Quaternion = (turn * rest_hand).orthonormalized().get_rotation_quaternion()
	var rel: Quaternion = want * follow.orthonormalized().get_rotation_quaternion().inverse()
	if rel.w < 0.0:
		rel = -rel
	var twist: float = 2.0 * atan2(Vector3(rel.x, rel.y, rel.z).dot(forearm), rel.w)
	var rolled: Basis = Basis(forearm, twist * 0.7) * rig.get_bone_global_pose(fore).basis
	var upper_basis: Basis = rig.get_bone_global_pose(arm).basis
	rig.set_bone_pose_rotation(fore, (upper_basis.inverse() * rolled).orthonormalized().get_rotation_quaternion())
	var fore_basis: Basis = rig.get_bone_global_pose(fore).basis
	rig.set_bone_pose_rotation(hand.bone, (fore_basis.inverse() * turn * rest_hand).orthonormalized().get_rotation_quaternion())
	wrist_bend[i] = forearm.angle_to(turn * hand.along)
	var solved: Vector3 = rig.get_bone_global_pose(hand.bone).origin
	var bar: Vector3 = solved + turn * hand.bar_offset()
	cups[i].transform = Transform3D(cup, bar + cup.z * TeaGrip.HANDLE_TO_CUP)

func _who() -> int:
	return rigs.find(rig)

func pose(t: float) -> void:
	var time: float = fmod(t, HAND_TIME)
	var high: int = 0 if t < HAND_TIME else 1
	var up: float = smoothstep(0.0, 0.72, time) * (1.0 - smoothstep(1.79, 2.32, time))
	var tilt: float = smoothstep(0.34, 0.80, time) * (1.0 - smoothstep(1.78, 2.10, time))
	var side: float = -1.0 if high == 0 else 1.0
	var breathe: float = 0.007 * sin(TAU * t / HAND_TIME)
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var rest: Vector3 = Vector3(sx * 0.15, 1.10 + breathe, 0.43)
		var pouring: bool = high == i
		var goal: Vector3 = Vector3(sx * 0.24, 1.57, 0.41) if pouring else Vector3(sx * 0.035, 1.03, 0.45)
		var roll: float = sx * tilt * POUR_TILT if pouring else 0.0
		_reach(i, sx, rest.lerp(goal, up), roll, up if pouring else 0.0)
	var head: int = rig.find_bone("Head")
	var glance: Basis = Basis(Vector3.UP, -side * up * 0.10) * Basis(Vector3.RIGHT, 0.18 + 0.13 * up)
	var neck: Basis = rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
	rig.set_bone_pose_rotation(head, (neck.inverse() * glance * rig.get_bone_global_rest(head).basis).orthonormalized().get_rotation_quaternion())
	# Tea leaves one mug and fills the other while the stream runs.
	var poured: float = smoothstep(0.62, 1.66, time)
	cup_materials[high].set_shader_parameter("tea_level", lerpf(0.040, -0.038, poured))
	cup_materials[1 - high].set_shader_parameter("tea_level", lerpf(-0.038, 0.040, poured))
	# The lip is the lowest point of the pouring rim; the stream ends on the other mug's tea.
	var source: Transform3D = cups[high].transform
	var down: Vector3 = Vector3.DOWN.slide(source.basis.y)
	if down.length() < 0.05:
		down = Vector3(-side, 0.0, 0.0).slide(source.basis.y)
	var lip: Vector3 = source * Vector3(0.0, CUP_TOP_Y, 0.0) + down.normalized() * 0.045
	_pour(lip, cups[1 - high].transform * Vector3(0.0, lerpf(-0.030, 0.038, poured), 0.0), time)

func tea_catch(high: int, time: float) -> Vector3:
	return cups[1 - high].transform * Vector3(0.0, lerpf(-0.030, 0.038, smoothstep(0.62, 1.66, time)), 0.0)

func _pour(lip: Vector3, catch: Vector3, time: float) -> void:
	ribbon.hide()
	var fall: float = lip.y - catch.y
	if fall <= 0.08 or time <= 0.59:
		return
	var flight: float = sqrt(2.0 * fall / 9.81)
	var start: float = maxf(0.0, (time - 1.66) / flight)
	var end: float = minf(1.0, (time - 0.59) / flight)
	if start >= end:
		return
	for i: int in SAMPLES:
		var u: float = lerpf(start, end, float(i) / (SAMPLES - 1))
		var age: float = time - u * flight
		var centre: Vector3 = lip.lerp(catch, u)
		# A little push off the lip, then gravity.
		centre.y = lip.y - fall * (0.22 * u + 0.78 * u * u)
		centre.x += 0.0025 * sin(33.0 * age) * sin(PI * u)
		var volume: float = smoothstep(0.59, 0.74, age) * (1.0 - smoothstep(1.50, 1.66, age))
		# Thins as it speeds up, with a slight ripple.
		var radius: float = 0.012 / sqrt(1.0 + 2.2 * u) * sqrt(volume) * (1.0 + 0.11 * sin(54.0 * age))
		var tangent: Vector3 = Vector3(catch.x - lip.x, -fall * (0.22 + 1.56 * u), catch.z - lip.z).normalized()
		var out: Vector3 = tangent.cross(Vector3.BACK).normalized()
		var other: Vector3 = tangent.cross(out)
		for j: int in RING:
			var a: float = TAU * j / RING
			points[i * RING + j] = centre + (out * cos(a) + other * sin(a)) * radius
	flow.surface_update_vertex_region(0, 0, points.to_byte_array())
	ribbon.show()

