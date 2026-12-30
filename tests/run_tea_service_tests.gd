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
				_check(wrist.distance_to(service.cups[j].position) < 0.105, "lost grip")
		stall.position.y += 0.45
		service.select_near(stall.to_global(Vector3(0,1,-5)))
		_check(is_equal_approx(service.global_position.y, stall.position.y), "ground snap")
	service.select_near(Vector3(0,0,-100))
	_check(not service.visible and service.get_child_count() == count, "pool reuse")
	print("Tea service: 564 pose samples, %d failures" % failures)
	quit(1 if failures else 0)
