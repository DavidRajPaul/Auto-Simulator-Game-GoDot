extends Node
## Run as a scene so project autoloads resolve and saves stay disabled.
class TestActor:
	extends AmbientActivityActor
	var starts: int = 0
	var stops: int = 0
	var running: bool = false

	func _on_activate() -> void:
		starts += 1
		running = true

	func _on_deactivate() -> void:
		stops += 1
		running = false

var _passed: int = 0
var _failed: int = 0
var _created: int = 0
var _visible: bool = true
var _visibility_checks: int = 0

func _ready() -> void:
	_run.call_deferred()

func _make_actor() -> AmbientActivityActor:
	_created += 1
	return TestActor.new()

func _can_see(_centre: Vector3, _radius: float) -> bool:
	_visibility_checks += 1
	return _visible

func _spot(x: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)

func _run() -> void:
	print("=== Namma Auto — ambient activity foundation ===")
	var m: AmbientActivityManager = AmbientActivityManager.new()
	m.budget = m.budget.duplicate() as AmbientActivityBudget
	m.budget.site_limit = 6
	m.budget.pool_limit = 3
	add_child(m)
	_check("prewarm two actor kinds", m.prepare_pool("tea", _make_actor, 2, 2) and m.prepare_pool("flowers", _make_actor, 1, 1))
	_check("pool cap and duplicate kind", not m.prepare_pool("extra", _make_actor, 1) and not m.prepare_pool("tea", _make_actor, 1))
	_check("cannot register before seal", not m.register_site("before", "tea", "c0", _spot(1.0), 20.0))
	m.seal()
	_check("pool frozen after seal", not m.prepare_pool("late", _make_actor, 1) and m.pooled_count() == 3 and _created == 3)
	_check("site registration", m.register_site("a", "tea", "c0", _spot(2.0), 20.0) and m.register_site("b", "tea", "c1", _spot(4.0), 20.0) and m.register_site("c", "flowers", "c1", _spot(6.0), 20.0))
	_check("duplicate, unknown kind, invalid range rejected", not m.register_site("a", "tea", "c0", _spot(1.0), 20.0) and not m.register_site("bad", "missing", "c0", _spot(1.0), 20.0) and not m.register_site("bad", "tea", "c0", _spot(1.0), -1.0))
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	_check("one start per pass", m.active_ids() == ["a"])
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	_check("High cap allows three and five credits", m.active_ids() == ["a", "b", "c"] and m.active_credits() == 5)
	var original: TestActor = m.actor_for("a") as TestActor
	_check("actor placed and activated", original != null and original.running and original.visible and original.global_position.is_equal_approx(Vector3(2.0, 0.0, 0.0)))
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25)
	_check("Low cap releases others", m.active_ids() == ["a"] and m.active_credits() == 2)
	m.budget.credit_limits = Vector3i(1, 4, 6)
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25)
	_check("weighted budget skips costly kind", m.active_ids() == ["c"] and m.active_credits() == 1)
	_check("released actor parked and reset", original != null and not original.running and not original.visible and original.process_mode == Node.PROCESS_MODE_DISABLED and original.activity_id.is_empty())
	m.budget.credit_limits = Vector3i(2, 4, 6)
	m.clear_sites()
	_check("clear returns all actors", m.active_ids().is_empty() and m.registered_count() == 0)
	_check("tie sites registered", m.register_site("z", "tea", "c0", _spot(5.0), 20.0) and m.register_site("y", "tea", "c0", _spot(-5.0), 20.0))
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25)
	_check("ties deterministically sorted by id", m.active_ids() == ["y"])
	m.clear_sites()
	_check("visibility and range site registered", m.register_site("view", "tea", "c2", _spot(0.0), 20.0))
	_visible = false
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25, _can_see)
	_check("offscreen does not start", m.active_ids().is_empty())
	_visible = true
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25, _can_see)
	_check("visible enters", m.active_ids() == ["view"])
	m.reconcile(Vector3(24.0, 0.0, 0.0), 12.0, 0, 0.25, _can_see)
	_check("distance hysteresis retains active actor", m.active_ids() == ["view"])
	_visible = false
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25, _can_see)
	_check("short occlusion grace", m.active_ids() == ["view"])
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.5, _can_see)
	_check("long offscreen interval parks actor", m.active_ids().is_empty())
	_visible = true
	m.reconcile(Vector3(21.0, 0.0, 0.0), 12.0, 0, 0.25, _can_see)
	_check("inactive uses smaller entry radius", m.active_ids().is_empty())
	m.reconcile(Vector3.ZERO, 12.0, 0, 0.25, _can_see)
	m.reconcile(Vector3(26.0, 0.0, 0.0), 12.0, 0, 0.25, _can_see)
	_check("past exit radius parks actor", m.active_ids().is_empty())
	m.clear_sites()
	_check("night site registered", m.register_site("night", "flowers", "c3", _spot(1.0), 20.0, Vector2(20.0, 4.0)))
	m.reconcile(Vector3.ZERO, 21.0, 0, 0.25)
	_check("overnight starts before midnight", m.active_ids() == ["night"])
	m.reconcile(Vector3.ZERO, 1.0, 0, 0.25)
	_check("overnight remains open after midnight", m.active_ids() == ["night"])
	m.reconcile(Vector3.ZERO, 4.0, 0, 0.25)
	_check("close endpoint exclusive", m.active_ids().is_empty())
	m.clear_sites()
	for i: int in 6:
		_check("stream site %d registered" % i, m.register_site(str(i), "flowers", "c4", _spot(float(i)), 20.0))
	_check("registry cap", not m.register_site("overflow", "flowers", "c4", _spot(0.0), 20.0))
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	_check("per-kind capacity enforced", m.active_ids() == ["0"])
	var recycled: AmbientActivityActor = m.actor_for("0")
	m.unregister_chunk("c4")
	_check("unloading chunk parks and forgets all sites", m.registered_count() == 0 and m.active_ids().is_empty() and recycled != null and not recycled.visible)
	for i: int in 30:
		_check("reuse cycle %d" % i, m.register_site("recycle", "flowers", "c5", _spot(float(i)), 100.0))
		m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
		_check("same slot %d" % i, m.actor_for("recycle") == recycled)
		m.unregister_chunk("c5")
	_check("no new actors after streaming cycles", _created == 3 and m.get_child_count() == 3)
	_check("frame cadence test site", m.register_site("tick", "flowers", "c6", _spot(0.0), 20.0))
	m.advance(0.0, Vector3.ZERO, 12.0, 2)
	m.advance(0.01, Vector3(30.0, 0.0, 0.0), 12.0, 2)
	_check("no scan on short frame", m.active_ids() == ["tick"])
	m.advance(0.25, Vector3(30.0, 0.0, 0.0), 12.0, 2)
	_check("interval scan releases distant actor", m.active_ids().is_empty())
	m.advance(1.0, Vector3.ZERO, 12.0, 2)
	_check("advance reactivates nearby actor", m.active_ids() == ["tick"])
	m.budget.active_limits = Vector3i(0, 2, 3)
	m.advance(0.0, Vector3.ZERO, 12.0, 0)
	_check("tier changes reconcile immediately, even if budget zero", m.active_ids().is_empty())
	m.clear_sites()
	_check("visibility predicate exercised", _visibility_checks > 0)
	m.free()
	_test_no_empty_street()
	_test_hard_budget()
	_test_camera()
	_test_identity_and_move()
	_test_invalid_input()
	_test_robustness()
	_test_churn_and_determinism()
	_test_kind_policy()
	print("=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _manager(kinds: Dictionary, starts: int = 1) -> AmbientActivityManager:
	var m: AmbientActivityManager = AmbientActivityManager.new()
	m.budget = m.budget.duplicate() as AmbientActivityBudget
	m.budget.starts_per_update = starts
	add_child(m)
	for kind: String in kinds:
		var spec: Vector2i = kinds[kind]  # capacity, credits
		m.prepare_pool(kind, _make_actor, spec.x, spec.y)
	m.seal()
	return m

func _settle(m: AmbientActivityManager, eye: Vector3, tier: int = 2) -> void:
	for i: int in 4:
		m.reconcile(eye, 12.0, tier, 0.25)

func _test_no_empty_street() -> void:
	var m: AmbientActivityManager = _manager({"tea": Vector2i(3, 1), "shoe": Vector2i(3, 1)})
	for i: int in 3:
		m.register_site("left%d" % i, "tea", "c", _spot(-10.0 - i), 60.0)
		m.register_site("right%d" % i, "tea" if i == 0 else "shoe", "c", _spot(10.0 + i), 60.0)
	_settle(m, Vector3(-9.0, 0.0, 0.0))
	_check("left side active", m.active_ids() == ["left0", "left1", "left2"])
	var fewest: int = 3
	for i: int in 4:
		m.reconcile(Vector3(9.0, 0.0, 0.0), 12.0, 2, 0.25)
		fewest = mini(fewest, m.active_ids().size())
	_check("outranked actors stay until replaced", fewest == 3)
	_check("replacements take over", m.active_ids() == ["right0", "right1", "right2"])
	for i: int in 40:
		m.reconcile(Vector3(9.0 if i % 2 == 0 else -9.0, 0.0, 0.0), 12.0, 2, 0.25)
		fewest = mini(fewest, m.active_ids().size())
	_check("jittery movement never drains the budget", fewest == 3)
	m.free()

func _test_hard_budget() -> void:
	var m: AmbientActivityManager = _manager({"big": Vector2i(2, 4), "small": Vector2i(4, 1)}, 3)
	for i: int in 2:
		m.register_site("big%d" % i, "big", "c", _spot(20.0 + i), 60.0)
	for i: int in 4:
		m.register_site("small%d" % i, "small", "c", _spot(-20.0 - i), 60.0)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var within: bool = true
	for i: int in 300:
		var tier: int = random.randi_range(0, 2)
		m.reconcile(Vector3(random.randf_range(-30.0, 30.0), 0.0, 0.0), 12.0, tier, 0.25)
		within = within and m.active_ids().size() <= m.budget.active_limits[tier] \
			and m.active_credits() <= m.budget.credit_limits[tier] and m.pooled_count() == 6
	_check("count and credit caps hold under random movement and tier changes", within)
	m.free()

func _test_camera() -> void:
	var m: AmbientActivityManager = _manager({"tea": Vector2i(1, 1)})
	var camera: Camera3D = Camera3D.new()
	add_child(camera)
	camera.fov = 60.0
	camera.position = Vector3(0.0, 4.0, 0.0)  # level chase camera: the kerb ahead is below frame
	camera.force_update_transform()
	m.register_site("kerb", "tea", "c", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6)), 60.0)
	_check("anchor alone is outside the frustum", not camera.is_position_in_frustum(Vector3(0, 0, -6)))
	m.advance(1.0, Vector3.ZERO, 12.0, 2, camera)
	_check("standing figure whose feet are off screen still starts", m.active_ids() == ["kerb"])
	camera.rotation.y = PI
	camera.force_update_transform()
	m.advance(0.25, Vector3.ZERO, 12.0, 2, camera)
	_check("turning away keeps it through the grace period", m.active_ids() == ["kerb"])
	m.advance(1.0, Vector3.ZERO, 12.0, 2, camera)
	_check("then releases it", m.active_ids().is_empty())
	m.advance(0.25, Vector3.ZERO, 12.0, 2, camera)
	_check("behind the camera does not start", m.active_ids().is_empty())
	camera.free()
	m.advance(0.25, Vector3.ZERO, 12.0, 2, null)
	_check("no camera falls back to distance", m.active_ids() == ["kerb"])
	m.free()

func _test_identity_and_move() -> void:
	var m: AmbientActivityManager = _manager({"tea": Vector2i(2, 1)})
	m.register_site("shop", "tea", "c", _spot(1.0), 30.0, Vector2(0, 24), 3)
	_settle(m, Vector3.ZERO)
	_check("actor receives the site's variant", m.actor_for("shop") != null and m.actor_for("shop").variant == 3)
	_check("late ground snap moves site and actor", m.move_site("shop", Transform3D(Basis.IDENTITY, Vector3(1, 0.4, 0))) \
		and is_equal_approx(m.actor_for("shop").global_position.y, 0.4))
	_check("moving an unknown site fails", not m.move_site("none", _spot(0.0)))
	m.free()

func _test_invalid_input() -> void:
	var m: AmbientActivityManager = _manager({"tea": Vector2i(1, 1)})
	_check("non-finite placement refused", not m.register_site("n", "tea", "c", _spot(NAN), 10.0))
	_check("non-finite range and hours refused", not m.register_site("n", "tea", "c", _spot(0.0), INF) \
		and not m.register_site("n", "tea", "c", _spot(0.0), 10.0, Vector2(NAN, 4.0)))
	m.register_site("shut", "tea", "c", _spot(0.0), 10.0, Vector2(8.0, 8.0))
	_settle(m, Vector3.ZERO)
	_check("equal hours mean closed", m.active_ids().is_empty())
	m.register_site("ok", "tea", "c", _spot(0.0), 10.0)
	_settle(m, Vector3.ZERO)
	m.reconcile(Vector3(NAN, 0, 0), 12.0, 2, 0.25)
	_check("a broken player position parks everything", m.active_ids().is_empty())
	m.advance(-1.0, Vector3.ZERO, 12.0, 2)
	m.advance(NAN, Vector3.ZERO, 12.0, 2)
	_check("bad frame times ignored", m.active_ids().is_empty())
	_settle(m, Vector3.ZERO, 99)
	_check("tier is clamped", m.active_ids() == ["ok"])
	m.free()

class MeddlingActor:
	extends AmbientActivityActor
	var host: AmbientActivityManager
	var refused: bool = false

	func _on_deactivate() -> void:
		if host != null:
			refused = not host.unregister_site("s")

func _test_robustness() -> void:
	var m: AmbientActivityManager = AmbientActivityManager.new()
	add_child(m)
	var meddler: MeddlingActor = MeddlingActor.new()
	m.prepare_pool("m", func() -> AmbientActivityActor: return meddler, 1)
	m.prepare_pool("tea", _make_actor, 2)
	m.seal()
	meddler.host = m
	m.register_site("s", "m", "c", _spot(1.0), 30.0)
	_settle(m, Vector3.ZERO)
	_settle(m, Vector3(500, 0, 0))
	_check("a hook cannot re-enter the manager", meddler.refused and m.registered_count() == 1)
	m.register_site("t", "tea", "c", _spot(2.0), 30.0)
	_settle(m, Vector3.ZERO)
	m.actor_for("t").free()
	_check("an actor freed behind our back reads as none", m.actor_for("t") == null)
	_settle(m, Vector3.ZERO)
	_check("its pool shrinks and the spare takes over", m.actor_for("t") != null and m.pooled_count() == 2)
	remove_child(m)
	_check("leaving the tree parks everything", m.active_ids().is_empty())
	add_child(m)
	_settle(m, Vector3.ZERO)
	_check("and it resumes on re-entry", m.active_ids() == ["s", "t"])
	m.free()

func _run_script(order: Array[int]) -> Array:
	var m: AmbientActivityManager = _manager({"a": Vector2i(2, 2), "b": Vector2i(2, 1)})
	for i: int in order:
		m.register_site("s%02d" % i, "a" if i % 2 == 0 else "b", "c%d" % (i % 3), _spot(float(i * 5 % 37)), 25.0)
	var trace: Array = []
	for step: int in 60:
		m.reconcile(Vector3(fposmod(step * 6.5, 40.0), 0, 0), 12.0, step % 3, 0.25)
		trace.append(m.active_ids())
	m.free()
	return trace

func _test_churn_and_determinism() -> void:
	var order: Array[int] = []
	for i: int in 20:
		order.append(i)
	var first: Array = _run_script(order)
	order.reverse()
	_check("same choices whatever the registration order", _run_script(order) == first)
	var m: AmbientActivityManager = _manager({"tea": Vector2i(3, 1)})
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for cycle: int in 100:
		for i: int in 50:
			m.register_site("x%d" % i, "tea", "c%d" % (i % 4), _spot(float(i)), 40.0)
		_settle(m, Vector3.ZERO)
		for c: int in 4:
			m.unregister_chunk("c%d" % c)
	_check("5000 register / unload cycles leave nothing behind", m.registered_count() == 0 and m.active_ids().is_empty() \
		and m.get_child_count() == 3 and int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == nodes)
	m.free()

func _test_kind_policy() -> void:
	var m: AmbientActivityManager = AmbientActivityManager.new()
	add_child(m)
	_check("two policy pools", m.prepare_pool("custom", _make_actor, 1, 2) and m.prepare_pool("default", _make_actor, 1, 1))
	_check("configure custom kind before seal", m.configure_pool("custom", 7.0, 10.0, false, true))
	m.seal()
	_check("policy immutable after seal", not m.configure_pool("custom", 0.0, 0.0))
	_check("site with independent anchor registers", m.register_site("custom", "custom", "c", _spot(10.0), 45.0, Vector2(0, 24), 0, _spot(0.0), 2.5))
	_check("invalid anchor refused", not m.register_site("bad", "custom", "c", _spot(0.0), 45.0, Vector2(0, 24), 0, "invalid"))
	m.register_site("default", "default", "c", _spot(0.0), 45.0)
	_visible = false
	m.reconcile(Vector3(45, 0, 0), 12.0, 2, 0.25, _can_see)
	_check("strict entry at anchor, not placement", m.active_ids().is_empty())
	m.reconcile(Vector3(44, 0, 0), 12.0, 2, 0.25, _can_see)
	_check("custom offscreen activation, default still culled", m.active_ids() == ["custom"] and is_equal_approx(m.actor_for("custom").global_position.x, 10.0))
	for i: int in 6:
		m.reconcile(Vector3(51, 0, 0), 12.0, 2, 0.25, _can_see)
	_check("custom offscreen retention at exit margin", m.active_ids() == ["custom"])
	m.reconcile(Vector3(52, 0, 0), 12.0, 2, 0.25, _can_see)
	_check("strict exit boundary", m.active_ids().is_empty())
	m.reconcile(Vector3(0, 0, 3), 12.0, 2, 0.25, _can_see)
	_check("rear plane excludes site", m.active_ids().is_empty())
	m.reconcile(Vector3(0, 0, -3), 12.0, 2, 0.25, _can_see)
	_check("front plane allows site", m.active_ids() == ["custom"])
	m.move_site("custom", _spot(110.0), _spot(100.0))
	m.reconcile(Vector3(0, 0, -3), 12.0, 2, 0.25, _can_see)
	_check("move updates selection anchor too", m.active_ids().is_empty())
	m.clear_sites()
	m.register_site("z_held", "custom", "c", _spot(5.0), 45.0)
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	m.register_site("a_challenger", "custom", "c", _spot(0.0), 45.0)
	m.reconcile(Vector3.ZERO, 12.0, 2, 0.25)
	_check("switch margin retains close active site even against zero-distance challenger", m.active_ids() == ["z_held"])
	m.free()
