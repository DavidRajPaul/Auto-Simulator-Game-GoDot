extends Node
## Tea kadai suite: grip, stream, loop, pooling, activation and placement.
## godot --headless --path . --fixed-fps 60 res://tests/run_tea_service_tests.tscn

const Service = preload("res://scripts/world/TeaService.gd")
const FRAMES: int = 282  ## one full two-way pour at 60 Hz

var _passed: int = 0
var _failed: int = 0

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", label)

func _ready() -> void:
	_run.call_deferred()

func _stall(service: Service, i: int, at: Vector3) -> Node3D:
	var letter: String = "abcd"[i % 4]
	var stall: Node3D = (load("res://assets/models/city/shops/tea_stall_%s.glb" % letter) as PackedScene).instantiate() as Node3D
	add_child(stall)
	stall.position = at
	stall.rotation.y = i * 0.8
	service.register(stall, "tea_stall_%s.glb" % letter)
	return stall

func _front(stall: Node3D, metres: float) -> Vector3:
	return stall.to_global(Vector3(0, 1.6, -metres))

func _run() -> void:
	var service: Service = Service.new()
	add_child(service)
	service.set_process(false)
	var stalls: Array[Node3D] = []
	for i: int in 4:
		stalls.append(_stall(service, i, Vector3(130.0 * i, 0.12, 0.0)))
	_test_grip(service, stalls)
	_test_motion(service, stalls)
	_test_activation(service, stalls)
	_test_pool(service, stalls)
	_test_placement(service, stalls)
	_test_resources(service)
	_test_tube(service)
	_test_scheduler_policy(service, stalls)
	print("Tea service: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

## Skinned positions (service space) of the vertices that belong to one hand.
func _hand_points(rig: Skeleton3D, bone: int) -> PackedVector3Array:
	var body: MeshInstance3D = rig.find_child("Body") as MeshInstance3D
	var data: Array = body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var bound: PackedInt32Array = TeaGrip.bind_bones_of(body.skin, rig)
	var moves: Array[Transform3D] = []
	for i: int in body.skin.get_bind_count():
		moves.append(rig.get_bone_global_pose(bound[i]) * body.skin.get_bind_pose(i))
	var out: PackedVector3Array = PackedVector3Array()
	var stride: int = int(bones.size() / float(vertices.size()))
	for i: int in vertices.size():
		if TeaGrip.weight_of(i, bone, bones, weights, bound, stride) < 0.6:
			continue
		var at: Vector3 = Vector3.ZERO
		for j: int in stride:
			var k: int = i * stride + j
			at += (moves[bones[k]] * vertices[i]) * weights[k]
		out.append(at)
	return out

func _test_grip(service: Service, stalls: Array[Node3D]) -> void:
	for who: int in 3:
		service.reconcile_at(_front(stalls[who], 5.0))
		_check(service.master.models[who].visible, "tea master %d shown" % who)
		var rig: Skeleton3D = service.master.rig
		var relation: Array[Transform3D] = []
		var cup_hit: float = 0.0
		var bar_hit: float = 0.0
		var welded_hit: float = 0.0
		var handle: PackedVector3Array = TeaMasterActor.handle_path()
		var drift: float = 0.0
		var bend: float = 0.0
		var loosest: float = 0.0
		var least_wrap: float = TAU
		for frame: int in FRAMES:
			service.master.pose(frame / 60.0)
			for j: int in 2:
				var hand: TeaGrip.Hand = (service.master.grips[who] as Array)[j]
				var cup: Transform3D = service.master.cups[j].transform
				var now: Transform3D = cup.affine_inverse() * rig.get_bone_global_pose(hand.bone)
				if frame == 0:
					relation.append(now)
				drift = maxf(drift, now.origin.distance_to(relation[j].origin))
				drift = maxf(drift, (now.basis.x - relation[j].basis.x).length() * 0.1)
				bend = maxf(bend, service.master.wrist_bend[j])
				var near: float = 1.0
				var angles: PackedFloat32Array = PackedFloat32Array()
				var to_cup: Transform3D = cup.affine_inverse()
				for point: Vector3 in _hand_points(rig, hand.bone):
					var p: Vector3 = to_cup * point
					# Mug wall: a cone from 32 mm radius at the foot to 48 mm at the rim.
					if absf(p.y) < 0.062:
						cup_hit = maxf(cup_hit, lerpf(0.032, 0.048, (p.y + 0.062) / 0.124) - Vector2(p.x, p.z).length())
					# Check the joins and return arms, not only the gripped vertical bar.
					for k: int in handle.size() - 1:
						var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, handle[k], handle[k + 1])
						welded_hit = maxf(welded_hit, TeaGrip.BAR_RADIUS - p.distance_to(q))
					var across: Vector2 = Vector2(p.x, p.z + TeaGrip.HANDLE_TO_CUP)
					if absf(p.y) < 0.045:
						var gap: float = across.length() - TeaGrip.BAR_RADIUS
						near = minf(near, gap)
						bar_hit = maxf(bar_hit, -gap)
						if gap < 0.028:
							angles.append(atan2(across.x, across.y))
				loosest = maxf(loosest, near)
				# How far round the handle the hand reaches: 360 degrees less its largest gap.
				angles.sort()
				var hole: float = TAU
				if angles.size() > 1:
					hole = angles[0] + TAU - angles[angles.size() - 1]
					for i: int in angles.size() - 1:
						hole = maxf(hole, angles[i + 1] - angles[i])
				least_wrap = minf(least_wrap, TAU - hole)
		print("master %d: into mug %.1f mm, into handle %.1f mm, handle gap %.1f mm, wrap %.0f deg, drift %.2f mm, wrist %.0f deg" % [
			who, cup_hit * 1000.0, bar_hit * 1000.0, loosest * 1000.0, rad_to_deg(least_wrap), drift * 1000.0, rad_to_deg(bend)])
		print("master %d: complete welded handle penetration %.2f mm" % [who, welded_hit * 1000.0])
		_check(welded_hit < 0.0005, "master %d: welded handle intersects hand vertices" % who)
		_check(cup_hit < 0.004, "master %d: hand goes into the mug" % who)
		_check(bar_hit < 0.006, "master %d: hand goes through the handle" % who)
		_check(loosest < 0.005, "master %d: mug floats off the fingers" % who)
		_check(least_wrap > deg_to_rad(180.0), "master %d: fingers do not wrap the handle" % who)
		_check(drift < 0.0005, "master %d: grip slides" % who)
		_check(bend < deg_to_rad(40.0), "master %d: wrist bends too far" % who)
		var body: MeshInstance3D = rig.find_child("Body") as MeshInstance3D
		var shared: MeshInstance3D = (TeaMasterActor.PEOPLE[who].instantiate() as Node3D).find_child("Body", true, false) as MeshInstance3D
		_check(body.mesh != shared.mesh, "master %d: shared pedestrian mesh left alone" % who)
		var orig_triangles: int = shared.mesh.surface_get_array_index_len(0) / 3
		var shaped_triangles: int = body.mesh.surface_get_array_index_len(0) / 3
		print("master %d: source %d triangles, shaped %d triangles (LOD impact requires renderer/device)" % [who, orig_triangles, shaped_triangles])
		_check(orig_triangles == shaped_triangles, "hand shaping preserves base triangle count")
		shared.owner.free()
		# Added emission on top of the skin texture rendered him as a glowing white figure.
		var cloth: StandardMaterial3D = body.material_override as StandardMaterial3D
		_check(cloth != null and cloth.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "master %d: keeps his colours" % who)

func _test_motion(service: Service, stalls: Array[Node3D]) -> void:
	service.reconcile_at(_front(stalls[0], 5.0))
	var previous: Array[Transform3D] = []
	var step: float = 0.0
	var turn: float = 0.0
	var start_miss: float = 0.0
	var end_miss: float = 0.0
	var streamed: int = 0
	# One frame past the loop, so the wrap back to the start is checked too.
	for frame: int in FRAMES + 2:
		var t: float = fmod(frame / 60.0, TeaMasterActor.HAND_TIME * 2.0)
		service.master.pose(t)
		for j: int in 2:
			var cup: Transform3D = service.master.cups[j].transform
			if frame > 0:
				step = maxf(step, cup.origin.distance_to(previous[j].origin))
				turn = maxf(turn, cup.basis.get_rotation_quaternion().angle_to(previous[j].basis.get_rotation_quaternion()))
		previous = [service.master.cups[0].transform, service.master.cups[1].transform]
		var local: float = fmod(t, TeaMasterActor.HAND_TIME)
		if local < 0.58 or local > 2.2:
			_check(not service.master.ribbon.visible, "stream while the mugs are level, t=%.2f" % t)
		if local >= 1.05 and local <= 1.45:
			streamed += 1
			var high: int = 0 if t < TeaMasterActor.HAND_TIME else 1
			var first: Vector3 = Vector3.ZERO
			var last: Vector3 = Vector3.ZERO
			for j: int in TeaMasterActor.RING:
				first += service.master.points[j] / TeaMasterActor.RING
				last += service.master.points[service.master.points.size() - TeaMasterActor.RING + j] / TeaMasterActor.RING
			var lip: Vector3 = service.master.cups[high].transform.affine_inverse() * first
			start_miss = maxf(start_miss, Vector2(Vector2(lip.x, lip.z).length() - 0.045, lip.y - TeaMasterActor.CUP_TOP_Y).length())
			end_miss = maxf(end_miss, last.distance_to(service.master.tea_catch(high, local)))
			var inside: Vector3 = service.master.cups[1 - high].transform.affine_inverse() * last
			_check(service.master.ribbon.visible and Vector2(inside.x, inside.z).length() < 0.04 and inside.y < TeaMasterActor.CUP_TOP_Y, "stream ends in the mug, t=%.2f" % t)
	print("motion: %.1f mm and %.1f deg per frame, stream start %.1f mm, end %.1f mm" % [step * 1000.0, rad_to_deg(turn), start_miss * 1000.0, end_miss * 1000.0])
	_check(step < 0.03, "mug jumps between frames")
	_check(turn < deg_to_rad(8.0), "mug snaps round between frames")
	_check(streamed > 20 and start_miss < 0.008, "stream leaves the lip")
	_check(end_miss < 0.008, "stream reaches the tea")

func _test_activation(service: Service, stalls: Array[Node3D]) -> void:
	var near: Node3D = stalls[0]
	service.reconcile_at(Vector3(0, 0, -5000))
	service.reconcile_at(_front(near, Service.RANGE + 3.0))
	_check(not service.master.visible, "no master far away")
	service.reconcile_at(_front(near, Service.RANGE - 1.0))
	_check(service.master.visible and service.manager.actor_for("tea_00000") == service.master, "master on approach")
	service.reconcile_at(_front(near, Service.KEEP_RANGE - 1.0))
	_check(service.master.visible, "no flicker at the edge of range")
	service.reconcile_at(_front(near, Service.KEEP_RANGE + 1.0))
	_check(not service.master.visible, "master leaves when far")
	_check(service.counters[0].visible and service.counters[0].get_parent() == near, "counter stays with its stall")
	_check(is_equal_approx(service.counters[0].visibility_range_end, Service.COUNTER_VIEW_M), "counter has a view range")
	service.world_time = 100.0
	service.reconcile_at(_front(near, 5.0))
	var before: float = service.master.clock
	service.reconcile_at(Vector3(0, 0, -5000))
	service.world_time = 101.0
	service.reconcile_at(_front(near, 5.0))
	_check(absf(fposmod(service.master.clock - before, TeaMasterActor.HAND_TIME * 2.0) - 0.92) < 0.01, "pour carries on, no reset")

func _test_pool(service: Service, stalls: Array[Node3D]) -> void:
	var nodes: int = service.get_child_count()
	var stream: RID = service.master.flow.get_rid()
	var mesh: Mesh = (service.master.rigs[0].find_child("Body") as MeshInstance3D).mesh
	var parts: int = stalls[0].get_child_count()
	var objects: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for i: int in 600:
		service.reconcile_at(_front(stalls[i % 4], 4.0 if i % 3 != 0 else 90.0))
		service.master.pose(i / 30.0)
	_check(service.get_child_count() == nodes and stalls[0].get_child_count() == parts, "nothing added per activation")
	_check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == objects, "node count stable")
	_check(service.master.flow.get_rid() == stream and service.master.flow.get_surface_count() == 1, "one stream buffer")
	_check((service.master.rigs[0].find_child("Body") as MeshInstance3D).mesh == mesh, "hands shaped once")

func _test_placement(service: Service, stalls: Array[Node3D]) -> void:
	for i: int in 4:
		stalls[i].position.y += 0.45  # the streamer's late ground snap
		service.reconcile_at(_front(stalls[i], 5.0))
		_check(is_equal_approx(service.master.global_position.y, stalls[i].position.y), "master follows ground snap")
		var feet: AABB = service.counters[i].mesh.get_aabb()
		_check(absf(feet.position.y) < 0.012, "counter stands on the ground")
		var far_side: AABB = service.counters[i].transform * feet
		_check(far_side.position.z > -2.0, "counter stays inside the stall's walk-mask block")

func _test_resources(service: Service) -> void:
	for path: String in ["res://scripts/world/TeaMetal.gdshader", "res://scripts/world/TeaGlass.gdshader",
			"res://scripts/world/TeaSteam.gdshader", "res://scripts/world/TeaPour.gdshader",
			"res://assets/textures/tea_shop/surface_field.png", "res://assets/textures/tea_shop/sign_a.png",
			"res://assets/textures/tea_shop/sign_b.png", "res://assets/textures/tea_shop/sign_c.png",
			"res://assets/textures/tea_shop/sign_d.png"]:
		_check(ResourceLoader.exists(path), "resource " + path)
	_check(service.signs.size() == 4 and service.sets.size() == 4, "four liveries")


func _test_tube(service: Service) -> void:
	service.set_tube_light(720.0)
	_check(is_zero_approx(service.tube_strength), "tube bounce off at noon")
	service.set_tube_light(1095.0)
	_check(absf(service.tube_strength - 0.5) < 0.01, "tube bounce fades in at sunset")
	service.set_tube_light(1200.0)
	_check(is_equal_approx(service.tube_strength, 1.0), "tube bounce on at night")
	for mat: StandardMaterial3D in service.master.master_materials:
		_check(mat.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY and is_equal_approx(mat.emission_energy_multiplier, 0.30), "night master retains albedo")
	for mat: ShaderMaterial in service.booth_materials:
		_check(is_equal_approx(float(mat.get_shader_parameter("tube_strength")), 1.0), "shared booth bounce updated")
	service.set_tube_light(720.0)

func _test_scheduler_policy(service: Service, stalls: Array[Node3D]) -> void:
	service.reconcile_at(Vector3.INF)
	_check(service.manager.pooled_count() == 1 and service.manager.registered_count() == 4, "one pooled activity for all stalls")
	var near: Node3D = stalls[0]
	service.reconcile_at(near.to_global(Vector3(0, 1.6, 3.0)))
	_check(service.manager.active_ids().is_empty(), "behind the booth is ineligible")
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.global_position = _front(near, 5.0)
	camera.look_at(camera.global_position + near.global_basis.z * -1.0)
	service.reconcile_at(camera.global_position, 0, camera)
	_check(service.master.visible and service.manager.active_credits() == 2, "offscreen tea actor retained on Low")
	for i: int in 6:
		service.reconcile_at(camera.global_position, 0, camera)
	_check(service.manager.active_ids() == ["tea_00000"], "offscreen rotation does not park tea master")
	camera.free()
	service.reconcile_at(Vector3.INF)
	# Two stalls sharing a street: a held master only switches when the new site is at least 10 m nearer.
	stalls[0].global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	stalls[1].global_transform = Transform3D(Basis.IDENTITY, Vector3(40.0, 0.0, 0.0))
	service.reconcile_at(Vector3(0, 0, -4))
	service.reconcile_at(Vector3(23, 0, -4))
	_check(service.manager.active_ids() == ["tea_00000"], "retain master within 10 m switching margin")
	service.reconcile_at(Vector3(27, 0, -4))
	_check(service.manager.active_ids() == ["tea_00001"], "switch once challenger is 10 m nearer")
	_check(service.master.variant == 1 and service.master.models[1].visible, "stable variant after swap")
	stalls[1].free()
	service.reconcile_at(Vector3(27, 0, -4))
	_check(service.manager.registered_count() == 3 and service.manager.actor_for("tea_00001") == null, "removed stall unregisters and parks actor")
