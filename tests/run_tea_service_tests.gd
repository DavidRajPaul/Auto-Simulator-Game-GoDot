extends SceneTree
## Run after import: godot --headless --script res://tests/run_tea_service_tests.gd
const Service = preload("res://scripts/world/TeaService.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 5:
			push_error(label)

func _exercise() -> void:
	var service: Service = Service.new()
	root.add_child(service)
	var count: int = service.get_child_count()
	for i: int in 4:
		var stall: Node3D = Node3D.new()
		root.add_child(stall)
		stall.position = Vector3(70 * i, 0.12, 0)
		stall.rotation.y = i * 0.8
		service.register(stall, "tea_stall_" + "abcd"[i] + ".glb")
		service.select_near(stall.to_global(Vector3(0,1,5)))
		_check(not service.visible, "rear of booth")
		service.select_near(stall.to_global(Vector3(0,1,-5)))
		_check(service.active == i and service.visible, "street approach")
		_check(service.counter.mesh == service.sets[i], "livery")
		_check(service.models[i % 3].visible, "master")
		for frame: int in 141:
			var t: float = frame / 30.0
			service.pose(t)
			var local: float = fmod(t, Service.HAND_TIME)
			if local < 0.58 or local > 1.84:
				_check(not service.ribbon.visible, "tea during reset")
			if local >= 1.0 and local <= 1.29:
				var target: int = 1 if t < Service.HAND_TIME else 0
				var hit: Vector3 = service.cups[target].position + Vector3.UP * 0.042
				_check(service.ribbon.visible and service.points[Service.SAMPLES*2-1].distance_to(hit) < 0.012, "missed cup")
			for j: int in 2:
				var bone: int = service.rig.find_bone("RightHand" if j == 0 else "LeftHand")
				var wrist: Vector3 = service.rig.get_bone_global_pose(bone).origin
				var cup: Transform3D = service.cups[j].transform
				var offset: Vector3 = Vector3(-0.055 if j == 0 else 0.055,-0.018,-0.234)
				_check(wrist.distance_to(cup*offset) < 0.002, "lost handle grip")
				if frame % 15 == 0:
					_check(_hand_clear(service.rig, bone, cup), "hand intersects cup wall")
		stall.position.y += 0.45
		service.select_near(stall.to_global(Vector3(0,1,-5)))
		_check(is_equal_approx(service.global_position.y, stall.position.y), "ground snap")
	service.select_near(Vector3(0,0,-100))
	_check(not service.visible and service.get_child_count() == count, "pool reuse")
	print("Tea service: 564 pose samples, %d failures" % failures)
	quit(1 if failures else 0)

## Check actual skinned hand geometry, including soft-weighted vertices,
## against a conservative cylinder enclosing the vessel. The handle is excluded.
func _hand_clear(rig: Skeleton3D, hand: int, cup: Transform3D) -> bool:
	var body: MeshInstance3D = rig.find_child("Body") as MeshInstance3D
	var data: Array = body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var transforms: Array[Transform3D] = []
	var bind_bones: Array[int] = []
	for i: int in body.skin.get_bind_count():
		var b: int = rig.find_bone(body.skin.get_bind_name(i))
		bind_bones.append(b)
		transforms.append(cup.affine_inverse() * rig.get_bone_global_pose(b) * body.skin.get_bind_pose(i))
	for i: int in vertices.size():
		var weight: float = 0.0
		for j: int in 4:
			var k: int = i*4+j
			if bind_bones[bones[k]] == hand:
				weight += weights[k]
		if weight < 0.35:
			continue
		var pos: Vector3 = Vector3.ZERO
		for j: int in 4:
			var k: int = i*4+j
			pos += (transforms[bones[k]]*vertices[i])*weights[k]
		if absf(pos.y) < 0.062 and Vector2(pos.x,pos.z).length() < 0.048:
			return false
	return true
