class_name PhoneProp
extends Node3D
## A small smartphone that appears in a person's left hand only while their phone-call clip ("talk")
## plays. It is placed from the wrist and head joints, not the hand bone's own axes, so it sits the
## same way on every body. One shared mesh and material (one draw call, only while visible).

const CLIP: String = "talk"
const LENGTH: float = 0.146
const WIDTH: float = 0.072
const DEPTH: float = 0.009
## The ear, from the head joint: out to the left, a little up.
const EAR: Vector3 = Vector3(0.082, 0.04, 0.01)
## How far the phone's centre sits off the hand's middle, towards the ear.
const OFF_PALM: float = 0.022

## The middle of each body's left hand, in the hand bone's own space (by mesh).
static var _palms: Dictionary = {}
static var _mesh: ArrayMesh

var _skeleton: Skeleton3D
var _anim: AnimationPlayer
var _hand: int = -1
var _head: int = -1
var _palm: Vector3 = Vector3.ZERO

## Gives `model` a phone. Does nothing for a model without the rig or the call clip.
static func attach(model: Node) -> PhoneProp:
	if model == null:
		return null
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	var players: Array[Node] = model.find_children("*", "AnimationPlayer", true, false)
	if skeletons.is_empty() or players.is_empty():
		return null
	var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
	var anim: AnimationPlayer = players[0] as AnimationPlayer
	var hand: int = skeleton.find_bone("LeftHand")
	var head: int = skeleton.find_bone("Head")
	if hand < 0 or head < 0 or not anim.has_animation(CLIP):
		return null
	var phone: PhoneProp = PhoneProp.new()
	phone.name = "Phone"
	phone._skeleton = skeleton
	phone._anim = anim
	phone._hand = hand
	phone._head = head
	phone._palm = _palm_of(model, skeleton, hand)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = phone_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 35.0
	phone.add_child(mi)
	phone.visible = false
	phone.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	skeleton.add_child(phone)
	return phone

func _process(_delta: float) -> void:
	var on_call: bool = _anim.is_playing() and _anim.current_animation == CLIP
	visible = on_call
	if on_call:
		follow()

## Puts the phone against the palm, screen towards the face.
func follow() -> void:
	var palm: Vector3 = _skeleton.get_bone_global_pose(_hand) * _palm
	var head: Vector3 = _skeleton.get_bone_global_pose(_head).origin
	var ear: Vector3 = head + EAR
	var centre: Vector3 = palm + (ear - palm).normalized() * OFF_PALM
	# Long side from the mouth up to the ear; the screen (+Z of the mesh) towards the head.
	var up: Vector3 = (ear - (head + Vector3(0.03, -0.02, 0.1))).normalized()
	var inward: Vector3 = Vector3(-1.0, 0.0, 0.25)
	inward = (inward - up * inward.dot(up)).normalized()
	transform = Transform3D(Basis(up.cross(inward), up, inward), centre)

## The centre of the vertices that move with the hand bone. Zero (the wrist) if there are none.
static func _palm_of(model: Node, skeleton: Skeleton3D, hand: int) -> Vector3:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null or mi.skin == null:
			continue
		if _palms.has(mi.mesh):
			return _palms[mi.mesh] as Vector3
		var bind: int = -1
		for i: int in mi.skin.get_bind_count():
			var bone: int = mi.skin.get_bind_bone(i)
			if bone < 0:
				bone = skeleton.find_bone(mi.skin.get_bind_name(i))
			if bone == hand:
				bind = i
		if bind < 0:
			continue
		var sum: Vector3 = Vector3.ZERO
		var total: float = 0.0
		for surface: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per: int = bones.size() / maxi(points.size(), 1)
			for v: int in points.size():
				for k: int in per:
					if bones[v * per + k] == bind and weights[v * per + k] > 0.6:
						sum += points[v]
						total += 1.0
		if total > 0.0:
			var palm: Vector3 = mi.skin.get_bind_pose(bind) * (sum / total)
			_palms[mi.mesh] = palm
			return palm
	return Vector3.ZERO

static func phone_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: Color = Color(0.09, 0.1, 0.12)
	var frame: Color = Color(0.45, 0.47, 0.5)
	var glass: Color = Color(0.02, 0.03, 0.06)
	_slab(st, WIDTH, LENGTH, DEPTH, 0.011, Vector3.ZERO, frame, body)
	# Screen on the front, camera island and two lenses on the back.
	_slab(st, WIDTH - 0.006, LENGTH - 0.008, 0.0006, 0.009, Vector3(0.0, 0.0, DEPTH * 0.5 + 0.0003), glass, glass)
	_slab(st, 0.028, 0.034, 0.002, 0.007, Vector3(0.017, 0.048, -DEPTH * 0.5 - 0.001), frame, frame)
	for y: float in [0.056, 0.041]:
		_slab(st, 0.011, 0.011, 0.001, 0.0055, Vector3(0.017, y, -DEPTH * 0.5 - 0.0025), glass, glass)
	st.generate_normals()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.25
	material.metallic = 0.3
	st.set_material(material)
	_mesh = st.commit()
	return _mesh

## A rounded-corner slab of the given size, centred on `at`, faces along Z.
static func _slab(st: SurfaceTool, w: float, h: float, d: float, r: float, at: Vector3, side: Color, face: Color) -> void:
	var ring: PackedVector2Array = []
	var corners: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for c: int in 4:
		var mid: Vector2 = corners[c] * Vector2(w * 0.5 - r, h * 0.5 - r)
		for i: int in 4:
			ring.append(mid + Vector2.from_angle(PI * 0.5 * (c + i / 3.0)) * r)
	var front: Vector3 = at + Vector3(0.0, 0.0, d * 0.5)
	var back: Vector3 = at - Vector3(0.0, 0.0, d * 0.5)
	st.set_smooth_group(-1)
	for i: int in ring.size():
		var a: Vector3 = Vector3(ring[i].x, ring[i].y, 0.0)
		var b: Vector3 = Vector3(ring[(i + 1) % ring.size()].x, ring[(i + 1) % ring.size()].y, 0.0)
		# Godot's front faces are clockwise.
		for v: Vector3 in [front, front + b, front + a, back, back + a, back + b]:
			st.set_color(face)
			st.add_vertex(v)
		for v: Vector3 in [front + a, front + b, back + b, front + a, back + b, back + a]:
			st.set_color(side)
			st.add_vertex(v)
