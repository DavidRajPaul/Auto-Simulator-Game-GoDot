class_name TeaGrip
extends RefCounted
## The street people have no finger bones, so the tea masters get a private copy of their mesh with
## the hands curled round a mug handle. Only vertices skinned to a hand move, the bend starts at
## zero at the knuckles (no seam), and the shared pedestrian model is never touched.
##
## A grip is measured from the mesh itself, in the hand's rest frame: s runs from the wrist to the
## finger tips, w across the palm towards the thumb, n out of the palm.

const KNUCKLE_S: float = 0.105  ## fingers bend from here
const BEND_R: float = 0.026     ## radius of the finger centre line round the handle
const BAR_S: float = 0.108      ## handle bar centre
const BAR_N: float = 0.008
const BAR_RADIUS: float = 0.0024
const HANDLE_TO_CUP: float = 0.087  ## handle bar to the cup's axis

class Hand extends RefCounted:
	var bone: int = -1
	var wrist: Vector3 = Vector3.ZERO  ## rest position of the hand bone
	var along: Vector3 = Vector3.ZERO  ## s axis
	var across: Vector3 = Vector3.ZERO  ## w axis
	var palm: Vector3 = Vector3.ZERO    ## n axis
	var mirror: float = 1.0             ## +1 left, -1 right

	func point(s: float, w: float, n: float) -> Vector3:
		return wrist + along * s + across * w + palm * n

	## Rest-pose offset from the wrist to the middle of the gripped handle bar.
	func bar_offset() -> Vector3:
		return point(BAR_S, 0.0, BAR_N) - wrist

	func rest_frame() -> Basis:
		return Basis(across.cross(along), across, along)

## Share of vertex i's weight that belongs to bone.
static func weight_of(i: int, bone: int, bones: PackedInt32Array, weights: PackedFloat32Array,
		bind_bones: PackedInt32Array, stride: int) -> float:
	var total: float = 0.0
	for j: int in stride:
		if bind_bones[bones[i * stride + j]] == bone:
			total += weights[i * stride + j]
	return total

static func bind_bones_of(skin: Skin, rig: Skeleton3D) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	for i: int in skin.get_bind_count():
		var named: int = rig.find_bone(skin.get_bind_name(i))
		out.append(named if named >= 0 else skin.get_bind_bone(i))
	return out

static func measure(vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array,
		bind_bones: PackedInt32Array, rig: Skeleton3D, left: bool) -> Hand:
	var hand: Hand = Hand.new()
	hand.bone = rig.find_bone("LeftHand" if left else "RightHand")
	hand.mirror = 1.0 if left else -1.0
	hand.wrist = rig.get_bone_global_rest(hand.bone).origin
	var stride: int = int(bones.size() / float(vertices.size()))
	var tips: Vector3 = Vector3.ZERO
	var count: int = 0
	for i: int in vertices.size():
		var offset: Vector3 = vertices[i] - hand.wrist
		if offset.length() > 0.14 and weight_of(i, hand.bone, bones, weights, bind_bones, stride) > 0.5:
			tips += offset
			count += 1
	hand.along = (tips / maxf(1.0, count)).normalized()
	hand.across = (Vector3.BACK - hand.along * hand.along.dot(Vector3.BACK)).normalized()
	hand.palm = hand.along.cross(hand.across) * hand.mirror
	return hand

## Where the finger centre line lies (they are already a little curled in the rest pose).
static func _centre_n(s: float) -> float:
	return lerpf(-0.015, 0.006, clampf((s - 0.13) / 0.07, 0.0, 1.0))

## [position, rotation] of one hand-skinned vertex in the gripping shape.
static func _bend(hand: Hand, at: Vector3) -> Array:
	var offset: Vector3 = at - hand.wrist
	var s: float = offset.dot(hand.along)
	var w: float = offset.dot(hand.across)
	var n: float = offset.dot(hand.palm)
	var thumb: float = smoothstep(0.012, 0.038, w) * smoothstep(0.004, 0.018, n) * (1.0 - smoothstep(0.15, 0.165, s))
	var finger_s: float = s
	var finger_n: float = n
	var turn: Basis = Basis.IDENTITY
	var finger: float = 1.0 - thumb
	if s > KNUCKLE_S:
		var past: float = s - KNUCKLE_S
		var angle: float = past / BEND_R
		var radius: float = BEND_R - (n - _centre_n(s))
		finger_s = KNUCKLE_S + radius * sin(angle)
		finger_n = _centre_n(KNUCKLE_S) + BEND_R - radius * cos(angle)
		# Turning from +s towards +n about the w axis.
		turn = Basis(hand.along.cross(hand.palm).normalized(), angle * finger)
	# The thumb lies along the top of the handle.
	var reach: float = smoothstep(0.05, 0.125, s) * thumb
	var out: Vector3 = hand.point(lerpf(s, finger_s, finger), w + 0.006 * reach, lerpf(n, finger_n, finger) - 0.016 * reach)
	return [out, turn]

## Copy of source with both hands curled. Returns the mesh and fills grips with [right, left].
static func shape(source: ArrayMesh, skin: Skin, rig: Skeleton3D, grips: Array[Hand]) -> ArrayMesh:
	var bind_bones: PackedInt32Array = bind_bones_of(skin, rig)
	var out: ArrayMesh = ArrayMesh.new()
	grips.clear()
	for surface: int in source.get_surface_count():
		var arrays: Array = source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride: int = int(bones.size() / float(vertices.size()))
		var shaped: PackedVector3Array = vertices.duplicate()
		var turned: PackedVector3Array = normals.duplicate()
		for left: bool in [false, true]:
			var hand: Hand = measure(vertices, bones, weights, bind_bones, rig, left)
			if surface == 0:
				grips.append(hand)
			for i: int in vertices.size():
				var share: float = weight_of(i, hand.bone, bones, weights, bind_bones, stride)
				if share < 0.01:
					continue
				var bent: Array = _bend(hand, vertices[i])
				shaped[i] = vertices[i].lerp(bent[0] as Vector3, share)
				turned[i] = normals[i].lerp((bent[1] as Basis) * normals[i], share).normalized()
		arrays[Mesh.ARRAY_VERTEX] = shaped
		arrays[Mesh.ARRAY_NORMAL] = turned
		arrays[Mesh.ARRAY_TANGENT] = null
		var flags: int = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if stride == 8 else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
		out.surface_set_material(surface, source.surface_get_material(surface))
	return out

