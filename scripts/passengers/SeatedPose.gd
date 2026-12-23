class_name SeatedPose
extends SkeletonModifier3D
## Sits any 22-bone character (tools/assets/process_people.py) on a bench, over whatever clip it
## plays: thighs along the seat, shins down, hands on the lap. `influence` blends standing into
## sitting, so a passenger sits down as they climb in. No baked seated model per person: the same
## characters that wait on the kerb ride in the auto, at no download cost.

const AIMS: Array[Array] = [
	["Spine", "Spine1", Vector3(0.0, 1.0, -0.06)],
	["LeftUpLeg", "LeftLeg", Vector3(0.1, -0.06, 1.0)],
	["RightUpLeg", "RightLeg", Vector3(-0.1, -0.06, 1.0)],
	["LeftLeg", "LeftFoot", Vector3(0.02, -1.0, 0.06)],
	["RightLeg", "RightFoot", Vector3(-0.02, -1.0, 0.06)],
	["LeftArm", "LeftForeArm", Vector3(0.16, -0.92, 0.3)],
	["RightArm", "RightForeArm", Vector3(-0.16, -0.92, 0.3)],
	["LeftForeArm", "LeftHand", Vector3(-0.05, -0.25, 1.0)],
	["RightForeArm", "RightHand", Vector3(0.05, -0.25, 1.0)],
]

var _bones: Array[Vector2i] = []

func _process_modification() -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if _bones.is_empty():
		for a: Array in AIMS:
			_bones.append(Vector2i(sk.find_bone(str(a[0])), sk.find_bone(str(a[1]))))
	for i: int in AIMS.size():
		var b: Vector2i = _bones[i]
		if b.x < 0 or b.y < 0:
			continue
		var g: Transform3D = sk.get_bone_global_pose(b.x)
		var cur: Vector3 = sk.get_bone_global_pose(b.y).origin - g.origin
		if cur.length_squared() < 0.000001:
			continue
		sk.set_bone_global_pose(b.x, Transform3D(HoldPose._turn(cur, AIMS[i][2] as Vector3) * g.basis, g.origin))
