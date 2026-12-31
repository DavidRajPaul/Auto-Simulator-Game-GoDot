class_name ParottaCrewActor
extends AmbientActivityActor
## One prewarmed cook/helper/customer ensemble. Positions are variant-relative and
## props are reconstructed from solved skinned wrist poses, not independent animations.
const PEOPLE: Array[PackedScene] = [
	preload("res://assets/models/people/man_lungi.glb"),
	preload("res://assets/models/people/man_lungi_2.glb"),
	preload("res://assets/models/people/man_lungi_3.glb")]
const COOK_X: Array[float] = [-0.87, -0.62, -1.25]
const COOK_Z: Array[float] = [-0.62, -0.39, -0.78]
const PREP_X: Array[float] = [0.91, 0.66, 0.91]
const PREP_Z: Array[float] = [-0.62, -0.39, -0.61]
const CYCLE: float = 16.0
const CONTACT_RATE: float = 3.0
const GRIP: float = 0.108

var people: Array[Node3D] = []
var rigs: Array[Skeleton3D] = []
var hands: Array = []
var clothes: Array[StandardMaterial3D] = []
# Six permutations of three distinct baked costumes; never tint the skin atlas.
const CASTS: Array[Vector3i] = [Vector3i(0,1,2), Vector3i(1,2,0), Vector3i(2,0,1),
	Vector3i(0,2,1), Vector3i(1,0,2), Vector3i(2,1,0)]
var cast_people: Array[Node3D] = []
var cast_rigs: Array[Skeleton3D] = []
var cast_hands: Array[Array] = []
var cast_index: int = 0
var utensils: Array[MeshInstance3D] = []
var plate: MeshInstance3D
var dough: MeshInstance3D
var turning_food: MeshInstance3D
var sizzle: AudioStreamPlayer3D
var contact: AudioStreamPlayer3D
var clock: float = 0.0
var world_time: float = 0.0
var elapsed: float = 0.0
var prior_strike: int = -1
var contact_count: int = 0
var shop_light: OmniLight3D
var night_strength: float = 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for role: int in 3:
		for model_index: int in PEOPLE.size():
			var person: Node3D = PEOPLE[model_index].instantiate() as Node3D
			add_child(person)
			person.visible = false
			cast_people.append(person)
			for player: Node in person.find_children("*", "AnimationPlayer", true, false):
				(player as AnimationPlayer).stop()
				player.process_mode = Node.PROCESS_MODE_DISABLED
			var rig: Skeleton3D = person.find_child("Skeleton3D", true, false) as Skeleton3D
			rig.reset_bone_poses()
			cast_rigs.append(rig)
			var grip: Array[TeaGrip.Hand] = []
			for node: Node in person.find_children("*", "MeshInstance3D", true, false):
				var body: MeshInstance3D = node as MeshInstance3D
				body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if body.skin != null and grip.is_empty() and role == 0:
					body.mesh = TeaGrip.shape(body.mesh as ArrayMesh, body.skin, rig, grip)
				var original: Material = body.get_active_material(0)
				if original is StandardMaterial3D:
					var cloth: StandardMaterial3D = original.duplicate() as StandardMaterial3D
					cloth.emission_enabled = true
					cloth.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					cloth.emission_texture = cloth.albedo_texture
					cloth.emission = Color(0.88, 0.94, 1.0)
					cloth.emission_energy_multiplier = 0.0
					clothes.append(cloth)
					body.material_override = cloth
			cast_hands.append(grip)
	people.resize(3)
	rigs.resize(3)
	hands.resize(3)
	_select_cast(0)
	var steel: StandardMaterial3D = _food_mat()
	for i: int in 2:
		utensils.append(_piece(_tile_mesh(_spatula(),Vector2i(0,0)), steel))
	plate = _piece(_food_plate(), _food_mat())
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = 0.073
	ball.height = 0.08
	ball.radial_segments = 16
	ball.rings = 8
	dough = _piece(_tile_mesh(ball,Vector2i(2,1)),steel)
	var flip: SurfaceTool = SurfaceTool.new()
	flip.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring(flip,[Vector2(0,0),Vector2(0.092,0.0),Vector2(0.105,0.009),Vector2(0.101,0.02),Vector2(0,0.024)],Vector2i(3,1))
	turning_food = _piece(flip.commit(),steel)
	sizzle = _audio(preload("res://assets/audio/ambient/parotta_sizzle.ogg"), -22.0)
	contact = _audio(preload("res://assets/audio/ambient/parotta_contact.ogg"), -13.0)
	sizzle.finished.connect(_restart_sizzle)
	shop_light = OmniLight3D.new()
	shop_light.light_color = Color(1.0, 0.94, 0.83)
	shop_light.omni_range = 4.5
	shop_light.omni_attenuation = 1.4
	shop_light.shadow_enabled = false
	shop_light.visible = false
	add_child(shop_light)

func _audio(stream: AudioStream, db: float) -> AudioStreamPlayer3D:
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.volume_db = db
	voice.unit_size = 4.0
	voice.max_distance = 22.0
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(voice)
	return voice

func _restart_sizzle() -> void:
	if not activity_id.is_empty() and visible:
		sizzle.play()

func _piece(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _food_mat() -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = ParottaShowcase.ALBEDO
	m.roughness = 1.0
	m.roughness_texture = ParottaShowcase.ORM
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	m.metallic = 1.0
	m.metallic_texture = ParottaShowcase.ORM
	m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	m.normal_enabled = true
	m.normal_texture = ParottaShowcase.NORMAL_ATLAS
	return m

func _tile_mesh(source: Mesh, tile: Vector2i) -> ArrayMesh:
	var arr: Array = source.surface_get_arrays(0)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i: int in uv.size():
		uv[i] = (Vector2(tile)*256.0+Vector2(8.0,8.0)+uv[i]*240.0)/1024.0
	arr[Mesh.ARRAY_TEX_UV] = uv
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

func _ring(st: SurfaceTool, profile: Array[Vector2], slot: Vector2i) -> void:
	for j: int in profile.size() - 1:
		for i: int in 20:
			for k: int in [0,1,2,2,1,3]:
				var a: float = TAU * float(i + k % 2) / 20.0
				var r: Vector2 = profile[j + (k >> 1)]
				st.set_normal(Vector3.UP)
				st.set_uv((Vector2(slot) * 256.0 + Vector2(128.0,128.0) + Vector2(cos(a),sin(a))*r.x*700.0)/1024.0)
				st.add_vertex(Vector3(cos(a)*r.x,r.y,sin(a)*r.x))

func _food_plate() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring(st,[Vector2(0,0),Vector2(0.14,0),Vector2(0.15,0.012),Vector2(0.125,0.017),Vector2(0,0.012)],Vector2i(0,0))
	_ring(st,[Vector2(0,0.016),Vector2(0.095,0.017),Vector2(0.104,0.035),Vector2(0.099,0.048),Vector2(0.065,0.051),Vector2(0,0.050)],Vector2i(3,1))
	return st.commit()

func _spatula() -> ArrayMesh:
	# Short thin vertical handle goes through the audited curved-hand bar; blade
	# extends down from the hand. Single mesh, no collision or extra attachment.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rod: CylinderMesh = CylinderMesh.new()
	rod.top_radius = TeaGrip.BAR_RADIUS
	rod.bottom_radius = TeaGrip.BAR_RADIUS
	rod.height = 0.13
	rod.radial_segments = 8
	rod.rings = 1
	st.append_from(rod,0,Transform3D(Basis.IDENTITY,Vector3(0,-0.04,0)))
	var blade: BoxMesh = BoxMesh.new()
	blade.size = Vector3(0.085,0.092,0.003)
	st.append_from(blade,0,Transform3D(Basis.IDENTITY,Vector3(0,-0.145,0)))
	return st.commit()

func _select_cast(index: int) -> void:
	cast_index = index
	var casting: Vector3i = CASTS[index]
	for person: Node3D in cast_people:
		person.visible = false
	for role: int in 3:
		var slot: int = role * PEOPLE.size() + casting[role]
		people[role] = cast_people[slot]
		rigs[role] = cast_rigs[slot]
		hands[role] = cast_hands[slot]
		people[role].visible = true

func _on_activate() -> void:
	elapsed = 0.0
	prior_strike = -1
	contact_count = 0
	var site_seed: int = activity_id.trim_prefix("parotta_").to_int()
	_select_cast(posmod(site_seed, CASTS.size()))
	shop_light.position = Vector3(0.0, [2.22, 2.02, 2.44][variant] - 0.12, -0.55)
	set_night(night_strength)
	clock = fposmod(world_time + float(variant)*2.3,CYCLE)
	pose(clock)
	sizzle.position = Vector3(COOK_X[variant],1.0,COOK_Z[variant])
	contact.position = sizzle.position
	sizzle.play()

func _on_deactivate() -> void:
	shop_light.visible = false
	if is_instance_valid(sizzle):
		sizzle.stop()
		contact.stop()
	prior_strike = -1
	elapsed = 0.0

func set_night(night: float) -> void:
	night_strength = night
	shop_light.light_energy = 0.85 * night
	shop_light.visible = night > 0.001 and not activity_id.is_empty()
	for cloth: StandardMaterial3D in clothes:
		cloth.emission_energy_multiplier = 0.04 * night

func tick(delta: float) -> void:
	if activity_id.is_empty():
		return
	elapsed += delta
	if elapsed < 1.0/30.0:
		return
	elapsed = 0.0
	clock = fposmod(world_time+float(variant)*2.3,CYCLE)
	pose(clock)
	var strike: int = floori((clock-6.0)*CONTACT_RATE*2.0) if clock >= 6.0 and clock < 10.0 else -1
	if strike >= 0 and prior_strike >= 0 and strike != prior_strike:
		contact.pitch_scale = 0.92 + float(strike%5)*0.035
		contact.play()
		contact_count += 1
	prior_strike = strike

static func _aim(rig: Skeleton3D, b: int, rest_dir: Vector3, target: Vector3) -> void:
	var parent: Basis = rig.get_bone_global_pose(rig.get_bone_parent(b)).basis
	var rest: Basis = rig.get_bone_global_rest(b).basis
	var turn: Basis = Basis(Quaternion(rest_dir.normalized(), target.normalized()))
	rig.set_bone_pose_rotation(b,(parent.inverse()*turn*rest).orthonormalized().get_rotation_quaternion())

static func _arm(rig: Skeleton3D, bone: int, wrist: Vector3, side: float) -> void:
	var arm: int = bone-2
	var fore: int = bone-1
	var start: Vector3 = rig.get_bone_global_pose(arm).origin
	var upper: Vector3 = rig.get_bone_global_rest(fore).origin-rig.get_bone_global_rest(arm).origin
	var lower: Vector3 = rig.get_bone_global_rest(bone).origin-rig.get_bone_global_rest(fore).origin
	var line: Vector3 = wrist-start
	var d: float = clampf(line.length(),absf(upper.length()-lower.length())+0.01,upper.length()+lower.length()-0.006)
	var along: float = (upper.length_squared()-lower.length_squared()+d*d)/(2.0*d)
	var pole: Vector3 = Vector3(side*0.65,-1.0,-0.18).slide(line.normalized()).normalized()
	var elbow: Vector3 = line.normalized()*along+pole*sqrt(maxf(0.0,upper.length_squared()-along*along))
	_aim(rig,arm,upper,elbow)
	_aim(rig,fore,lower,line.normalized()*d-elbow)

func _reach(person: int, i: int, goal: Vector3, tilt: float = 0.0) -> Vector3:
	var rig: Skeleton3D = rigs[person]
	var side: float = -1.0 if i == 0 else 1.0
	var hand: int = rig.find_bone("RightHand" if i == 0 else "LeftHand")
	var grip: TeaGrip.Hand = (hands[0] as Array)[i] as TeaGrip.Hand if person == 0 else null
	var rest: Basis = rig.get_bone_global_rest(hand).basis
	var fingers: Vector3 = Vector3(0.0,-0.10,1.0).normalized()
	var up: Vector3 = Vector3.UP.slide(fingers).normalized().rotated(fingers,tilt)
	var tool: Basis = Basis(up.cross(fingers),up,fingers)
	var turn: Basis = tool*grip.rest_frame().inverse() if grip != null else Basis(Quaternion((rig.get_bone_global_rest(hand).origin-rig.get_bone_global_rest(hand-1).origin).normalized(),fingers))
	var offset: Vector3 = turn*grip.bar_offset() if grip != null else fingers*0.09
	_arm(rig,hand,goal-offset,side)
	var parent: Basis = rig.get_bone_global_pose(hand-1).basis
	rig.set_bone_pose_rotation(hand,(parent.inverse()*turn*rest).orthonormalized().get_rotation_quaternion())
	var actual: Vector3 = rig.get_bone_global_pose(hand).origin+offset
	if grip != null:
		utensils[i].transform = people[person].transform * Transform3D(tool,actual)
	return people[person].transform*actual

func _lean(person: int, pitch: float, yaw: float) -> void:
	var rig: Skeleton3D = rigs[person]
	var spine: int = rig.find_bone("Spine")
	if spine < 0:
		return
	var parent: Basis = rig.get_bone_global_pose(rig.get_bone_parent(spine)).basis
	var desired: Basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*rig.get_bone_global_rest(spine).basis
	rig.set_bone_pose_rotation(spine,(parent.inverse()*desired).orthonormalized().get_rotation_quaternion())

func _look(person: int, pitch: float, yaw: float) -> void:
	var rig: Skeleton3D = rigs[person]
	var head: int = rig.find_bone("Head")
	if head < 0:
		return
	var parent: Basis = rig.get_bone_global_pose(rig.get_bone_parent(head)).basis
	var desired: Basis = Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)*rig.get_bone_global_rest(head).basis
	rig.set_bone_pose_rotation(head,(parent.inverse()*desired).orthonormalized().get_rotation_quaternion())

## Work phases: scrape/flip, alternating rhythmic kothu, helper kneads, hands over
## plate, customer raises it and pauses; both return smoothly to the work cycle.
func pose(t: float) -> void:
	t = fposmod(t,CYCLE)
	people[0].position = Vector3(COOK_X[variant],0.09,COOK_Z[variant]+0.54)
	people[0].rotation.y = PI
	people[1].position = Vector3(PREP_X[variant],0.09,PREP_Z[variant]+0.55)
	people[1].rotation.y = PI
	people[2].position = Vector3(PREP_X[variant]+0.04,0.09,PREP_Z[variant]-0.80)
	people[2].rotation.y = 0.0
	var chopping: bool = t>=6.0 and t<10.0
	_lean(0,0.045+0.015*sin(t*4.0),0.03*sin(t*2.1))
	_lean(1,0.065+0.02*sin(t*5.0),0.02*sin(t*1.8))
	_lean(2,0.025*sin(t*2.1),0.025*sin(t*1.3))
	for i: int in 2:
		var side: float = -1.0 if i==0 else 1.0
		var wave: float = 0.5-0.5*cos(TAU*(t*CONTACT_RATE+float(i)*0.5))
		var lift: float = 0.14*wave if chopping else 0.08*(0.5+0.5*sin(t*2.0+float(i)*PI))
		var sweep: float = 0.055*sin(t*2.1+float(i))
		_reach(0,i,Vector3(side*0.16+sweep,1.15+lift,0.49),0.16*sin(t*1.8+float(i)))
	_look(0,0.28,0.07*sin(t*1.6))
	var serving: float = smoothstep(10.0,11.0,t)*(1.0-smoothstep(12.0,13.0,t))
	var eating: float = smoothstep(12.0,13.0,t)*(1.0-smoothstep(14.0,15.0,t))
	var knead: float = 0.035*sin(t*5.0)*(1.0-serving)
	var help_right: Vector3 = _reach(1,0,Vector3(-0.12,0.91+knead,0.43).lerp(Vector3(-0.12,1.07,0.64),serving))
	var help_left: Vector3 = _reach(1,1,Vector3(0.12,0.91-knead,0.43).lerp(Vector3(0.12,1.07,0.64),serving))
	var reach: float = smoothstep(10.5,12.0,t)*(1.0-smoothstep(14.5,15.7,t))
	var guest_right: Vector3 = _reach(2,0,Vector3(-0.18,1.00,0.20).lerp(Vector3(-0.12,1.07+0.22*eating,0.60-0.28*eating),reach))
	var guest_left: Vector3 = _reach(2,1,Vector3(0.18,0.98,0.20).lerp(Vector3(0.12,1.07+0.22*eating,0.60-0.28*eating),reach))
	_look(1,0.23*(1.0-serving),0.08*sin(t))
	_look(2,0.15+0.15*eating,0.08*sin(t*0.7))
	# Hold opposite plate edges. Near transfer, both pairs of hands are within
	# the 30 cm plate diameter; the interpolation stays over the counter.
	var a: Vector3 = (help_right+help_left)*0.5 + Vector3(0,0.015,-0.12)
	var b: Vector3 = (guest_right+guest_left)*0.5 + Vector3(0,0.015,0.12)
	plate.position = a.lerp(b,smoothstep(11.3,12.0,t))
	if eating>0.01:
		_reach(2,0,Vector3(-0.06,1.39,0.24).lerp(Vector3(-0.06,1.49,0.19),eating))
		plate.position = guest_left+Vector3(-0.10,0.015,0.08)
	# A quick flip during the non-chopping preparation phase.
	var flip_phase: float = clampf((t-3.4)/0.8,0.0,1.0)
	turning_food.visible = t>3.4 and t<4.2
	turning_food.position = Vector3(COOK_X[variant]+0.2,1.055+0.21*sin(PI*flip_phase),COOK_Z[variant]+0.07)
	turning_food.rotation.x = TAU*flip_phase
	plate.visible = t>=10.0 and t<15.5
	dough.position = (help_right+help_left)*0.5
	dough.position.y = 0.96
	dough.scale = Vector3(1.0+0.08*sin(t*5.0),1.0-0.08*sin(t*5.0),1.0)
	dough.visible = t<10.0

