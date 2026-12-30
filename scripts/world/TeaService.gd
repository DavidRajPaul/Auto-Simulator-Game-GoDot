extends Node3D
## One reusable close-up for the whole city. Stalls are spaced 65 m apart.
const Counter = preload("res://scripts/world/TeaCounter.gd")
const PEOPLE: Array[PackedScene] = [
	preload("res://assets/models/people/man_lungi.glb"),
	preload("res://assets/models/people/man_lungi_2.glb"),
	preload("res://assets/models/people/man_lungi_3.glb")]
const RANGE: float = 27.0
const HAND_TIME: float = 2.35
const SAMPLES: int = 21

var stalls: Array[Node3D] = []
var styles: Array[int] = []
var models: Array[Node3D] = []
var rigs: Array[Skeleton3D] = []
var glass_sets: Array[ArrayMesh] = []
var signs: Array[StandardMaterial3D] = []
var booth_materials: Array[ShaderMaterial] = []
var glass: MeshInstance3D
var sets: Array[ArrayMesh] = []
var counter: MeshInstance3D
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
var scan: float = 0.0
var facing: bool = false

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
	var glass_material: ShaderMaterial = ShaderMaterial.new()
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
		for child: Node in person.find_children("*", "MeshInstance3D", true, false):
			var body: MeshInstance3D = child as MeshInstance3D
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cloth: StandardMaterial3D = body.get_active_material(0).duplicate() as StandardMaterial3D
			if cloth != null:
				cloth.emission_enabled = true
				cloth.emission_texture = cloth.albedo_texture
				cloth.emission = Color(1.0, 0.83, 0.65)
				cloth.emission_energy_multiplier = 0.24
				body.material_override = cloth
	for i: int in 4:
		sets.append(Counter.new().build(i, _side(i)))
		glass_sets.append(Counter.new().build_glass(i,_side(i)))
		var sign_mat: StandardMaterial3D = StandardMaterial3D.new()
		sign_mat.albedo_texture = sign_textures[i]
		sign_mat.roughness = 0.63
		signs.append(sign_mat)
		var booth_mat: ShaderMaterial = metal.duplicate() as ShaderMaterial
		booth_mat.set_shader_parameter("booth",true)
		booth_mat.set_shader_parameter("plastic_booth",i%2==1)
		booth_materials.append(booth_mat)
	counter = _piece(sets[0], metal)
	glass = _piece(glass_sets[0],glass_material)
	steam = _piece(_plume(), vapour)
	var cup: ArrayMesh = _tumbler()
	for i: int in 2:
		cups.append(_piece(cup, metal))
	# Two crossed strips keep the stream visible edge-on. Allocate buffers once.
	points.resize(SAMPLES * 4)
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()
	for i: int in points.size():
		var edge: float = -1.0 if i % 2 == 0 else 1.0
		normals.append(Vector3(edge * 0.55, 0.1, 1.0).normalized())
		colours.append(Color("ba783e") if edge > 0 else Color("85471e"))
		if i % 2 == 0 and i % (SAMPLES * 2) < SAMPLES * 2 - 2:
			indices.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+1,i+3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	flow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	flow.custom_aabb = AABB(Vector3(-0.4,0.9,0.1), Vector3(0.8,0.95,0.5))
	var tea_material: StandardMaterial3D = StandardMaterial3D.new()
	tea_material.vertex_color_use_as_albedo = true
	tea_material.roughness = 0.24
	ribbon = _piece(flow, tea_material)

func _side(style: int) -> float:
	return 1.0 if style < 2 else -1.0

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

func _process(delta: float) -> void:
	scan -= delta
	if scan <= 0.0:
		scan = 0.20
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
		clock = fmod(clock + elapsed * speed, HAND_TIME * 2.0)
		elapsed = 0.0
		pose(clock)

func select_near(eye: Vector3) -> void:
	var best: float = RANGE * RANGE
	var choice: int = -1
	for i: int in stalls.size():
		var offset: Vector3 = eye - stalls[i].global_position
		var d: float = offset.length_squared()
		if d < best and offset.dot(stalls[i].global_basis.z) < 0.35:
			best = d
			choice = i
	if choice < 0:
		active = -1
		hide()
		return
	# Follow the streamer's delayed ground snap, including on the same stall.
	global_transform = stalls[choice].global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0.245, 0, -1.10))
	if choice == active:
		return
	active = choice
	var style: int = styles[choice]
	var who: int = (style + (choice >> 2)) % rigs.size()
	rig = rigs[who]
	for i: int in models.size():
		models[i].visible = i == who
	counter.mesh = sets[style]
	glass.mesh = glass_sets[style]
	steam.position = Vector3(_side(style) * 0.66 + 0.073, 1.564, 0.54)
	vapour.set_shader_parameter("seed_offset", float(choice % 17))
	speed = 0.92 + 0.037 * (choice % 6)
	clock = fmod(choice * 1.37, HAND_TIME * 2.0)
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
				st.set_color(Color(float(layer), 0, 0))
				st.add_vertex(axis * (x - 0.5) * 0.34 + Vector3.UP * h * 0.47)
	return st.commit()

func _tumbler() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector2] = [Vector2(0,-0.062), Vector2(0.032,-0.062),
		Vector2(0.045,0.055), Vector2(0.048,0.057), Vector2(0.048,0.062),
		Vector2(0.042,0.062), Vector2(0.04,0.041), Vector2(0,0.041)]
	for k: int in profile.size() - 1:
		for i: int in 16:
			for c: int in [0, 1, 2, 2, 1, 3]:
				var a: float = TAU * (i + c % 2) / 16.0
				var r: Vector2 = profile[k + (c >> 1)]
				var n: Vector3 = Vector3(cos(a), 0, sin(a))
				st.set_normal(Vector3.UP if k == 6 else n)
				st.set_color(Color(0.49,0.25,0.11,0.25) if k == 6 else Color(0.72,0.75,0.76,0.75))
				st.add_vertex(n * r.x + Vector3.UP * r.y)
	# Rounded welded handle, positioned in the fixed grip.
	for i: int in 12:
		for j: int in 6:
			for k: int in [0,1,2,2,1,3]:
				var a: float = TAU * (i + (k >> 1)) / 12.0
				var b: float = TAU * (j + k % 2) / 6.0
				var n: Vector3 = Vector3(sin(b), cos(a)*cos(b), sin(a)*cos(b))
				st.set_normal(n)
				st.set_color(Color(0.72,0.75,0.76,0.75))
				st.add_vertex(Vector3(0, 0, -0.094) + Vector3(0, cos(a)*0.040, sin(a)*0.057) + n*0.005)
	# Welded bridges at both ends join the handle to the cup wall.
	var bridge: BoxMesh = BoxMesh.new()
	bridge.size = Vector3(0.010,0.012,0.035)
	var arrays: Array = bridge.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inds: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for y: float in [-0.028,0.028]:
		for i: int in inds:
			st.set_normal(normals[i])
			st.set_color(Color(0.72,0.75,0.76,0.75))
			st.add_vertex(verts[i]+Vector3(0,y,-0.051))
	st.index()
	return st.commit()

# Rotate from the actual rest pose so both Mixamo arms keep their bind roll.
func _aim(b: int, rest_dir: Vector3, target: Vector3) -> void:
	var parent: Basis = rig.get_bone_global_pose(rig.get_bone_parent(b)).basis
	var rest: Basis = rig.get_bone_global_rest(b).basis
	var turn: Basis = Basis(Quaternion(rest_dir.normalized(), target.normalized()))
	rig.set_bone_pose_rotation(b, (parent.inverse() * turn * rest).orthonormalized().get_rotation_quaternion())

func _reach(side: float, cup: Transform3D, lift: float) -> void:
	var arm: int = rig.find_bone("LeftArm" if side > 0 else "RightArm")
	var fore: int = arm + 1
	var hand: int = arm + 2
	var start: Vector3 = rig.get_bone_global_rest(arm).origin
	var upper: Vector3 = rig.get_bone_global_rest(fore).origin - start
	var lower: Vector3 = rig.get_bone_global_rest(hand).origin - start - upper
	var wrist: Vector3 = cup.origin + cup.basis * Vector3(side * 0.055, -0.018, -0.234)
	var line: Vector3 = wrist - start
	var d: float = minf(line.length(), upper.length() + lower.length() - 0.001)
	var along: float = (upper.length_squared() - lower.length_squared() + d*d) / (2.0*d)
	var bend: Vector3 = Vector3(side * (0.5 + lift), -1, -0.3).slide(line.normalized()).normalized()
	var elbow: Vector3 = line.normalized() * along + bend * sqrt(maxf(0.0, upper.length_squared() - along*along))
	_aim(arm, upper, elbow)
	_aim(fore, lower, line.normalized() * d - elbow)
	# Lock the palm to the mug's handle as the wrist tips the tea.
	var rest_hand: Basis = rig.get_bone_global_rest(hand).basis
	var grip_turn: Basis = Basis(Quaternion(lower.normalized(), Vector3(-side * 0.22, 0.12, 1.0).normalized()))
	var fore_basis: Basis = rig.get_bone_global_pose(fore).basis
	rig.set_bone_pose_rotation(hand, (fore_basis.inverse() * cup.basis * grip_turn * rest_hand).orthonormalized().get_rotation_quaternion())
	# Keep the actual hand and mug locked even if the arm hits full extension.
	cups[0 if side < 0 else 1].position += rig.get_bone_global_pose(hand).origin - wrist

func pose(t: float) -> void:
	var time: float = fmod(t, HAND_TIME)
	var high: int = 0 if t < HAND_TIME else 1
	var up: float = smoothstep(0.0, 0.72, time) * (1.0 - smoothstep(1.79, 2.32, time))
	var tilt: float = smoothstep(0.34, 0.80, time) * (1.0 - smoothstep(1.78, 2.10, time))
	var side: float = -1.0 if high == 0 else 1.0
	for i: int in 2:
		var sign_x: float = -1.0 if i == 0 else 1.0
		var lifted: float = up if high == i else 0.0
		var angle: float = sign_x * tilt * 1.52 if high == i else 0.0
		var p: Vector3 = Vector3(sign_x * (0.118 + lifted * 0.12 - (up - lifted) * 0.074),
			1.135 + lifted * 0.472 - (up - lifted) * 0.089 + 0.009 * sin(TAU * t / HAND_TIME),
			0.551 - lifted * 0.055)
		cups[i].transform = Transform3D(Basis(Vector3.BACK, angle), p)
		_reach(sign_x, cups[i].transform, lifted)
	var head: int = rig.find_bone("Head")
	var glance: Basis = Basis(Vector3.UP, -side * up * 0.10) * Basis(Vector3.RIGHT, 0.18 + 0.13 * up)
	var neck: Basis = rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
	rig.set_bone_pose_rotation(head, (neck.inverse() * glance * rig.get_bone_global_rest(head).basis).orthonormalized().get_rotation_quaternion())
	var lip: Vector3 = cups[high].transform * Vector3(-side * 0.044, 0.061, 0)
	_pour(lip, cups[1-high].position + Vector3.UP * 0.042, time)

func _pour(lip: Vector3, catch: Vector3, time: float) -> void:
	ribbon.hide()
	var fall: float = lip.y - catch.y
	if fall <= 0.02 or time <= 0.59:
		return
	var flight: float = sqrt(2.0 * fall / 9.81)
	var start: float = maxf(0.0, (time - 1.44) / flight)
	var end: float = minf(1.0, (time - 0.59) / flight)
	if start >= end:
		return
	for i: int in SAMPLES:
		var u: float = lerpf(start, end, float(i) / (SAMPLES - 1))
		var age: float = time - u * flight
		var centre: Vector3 = lip.lerp(catch, u)
		centre.y = lip.y - fall * u*u
		centre.x += 0.003 * sin(33.0 * age) * sin(PI * u)
		var volume: float = smoothstep(0.59, 0.69, age) * (1.0 - smoothstep(1.30, 1.44, age))
		var radius: float = (0.010 - 0.004 * u) * sqrt(volume) * (1.0 + 0.09 * sin(54.0 * age))
		var across: Vector3 = Vector3(2.0 * fall * u, catch.x - lip.x, 0).normalized()
		points[i*2] = centre - across * radius
		points[i*2+1] = centre + across * radius
		points[(SAMPLES+i)*2] = centre - Vector3.BACK * radius
		points[(SAMPLES+i)*2+1] = centre + Vector3.BACK * radius
	flow.surface_update_vertex_region(0, 0, points.to_byte_array())
	ribbon.show()
