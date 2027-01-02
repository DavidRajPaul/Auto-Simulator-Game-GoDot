class_name MapBoundaryGuard
extends Node
## Keeps the auto in the built part of the city (the planning box of Plan_1_1_Landmarks:
## 13.028-13.070 N, 80.230-80.288 E). Outside it the driver is warned at once and every
## 10 seconds (each card can be closed); after 30 seconds the auto is put back inside,
## facing the city. It can never go more than HARD_M past the edge.

## World x/z of the box (x east, z south, origin 13.049 N 80.259 E).
const BOX: Rect2 = Rect2(-3145.0, -2327.0, 6290.0, 4654.0)
const WARN_EVERY_S: float = 10.0
const RETURN_AFTER_S: float = 30.0
const HARD_M: float = 250.0
## A return point is only remembered this far inside the edge, so it does not re-trigger.
const SAFE_INSET_M: float = 60.0
const CHECK_S: float = 0.1

var outside_s: float = 0.0
var _warnings: int = 0
var _elapsed: float = 0.0
var _safe: Transform3D = Transform3D.IDENTITY
var _has_safe: bool = false

static func inside(p: Vector3) -> bool:
	return BOX.has_point(Vector2(p.x, p.z))

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < CHECK_S:
		return
	var step_s: float = _elapsed
	_elapsed = 0.0
	var auto: RigidBody3D = get_tree().get_first_node_in_group("player_auto") as RigidBody3D
	if auto != null:
		tick(auto, step_s)

func tick(auto: RigidBody3D, step_s: float) -> void:
	var p: Vector3 = auto.global_position
	if inside(p):
		if outside_s > 0.0:
			outside_s = 0.0
			_warnings = 0
			SignalBus.map_boundary_cleared.emit()
		if BOX.grow(-SAFE_INSET_M).has_point(Vector2(p.x, p.z)) and auto.global_basis.y.y > 0.9:
			_safe = auto.global_transform
			_has_safe = true
		return
	_hold(auto)
	outside_s += step_s
	if outside_s >= RETURN_AFTER_S:
		_bring_back(auto)
	elif outside_s >= float(_warnings) * WARN_EVERY_S:
		_warnings += 1
		SignalBus.map_boundary_warning.emit(ceili(RETURN_AFTER_S - outside_s - 0.5))

## The hard stop: clamp to HARD_M past the edge and take away the outward speed.
func _hold(auto: RigidBody3D) -> void:
	var limit: Rect2 = BOX.grow(HARD_M)
	var p: Vector3 = auto.global_position
	var q: Vector3 = Vector3(clampf(p.x, limit.position.x, limit.end.x), p.y, clampf(p.z, limit.position.y, limit.end.y))
	if q == p:
		return
	var v: Vector3 = auto.linear_velocity
	if q.x != p.x:
		v.x = 0.0
	if q.z != p.z:
		v.z = 0.0
	auto.linear_velocity = v
	auto.global_position = q

func _bring_back(auto: RigidBody3D) -> void:
	var back: Transform3D = _safe
	if _has_safe:
		# The remembered heading pointed out of the city: turn around.
		back.basis = back.basis.rotated(Vector3.UP, PI)
		back.origin.y += 0.5
	else:
		var p: Vector3 = auto.global_position
		var in_box: Rect2 = BOX.grow(-SAFE_INSET_M)
		var to: Vector3 = Vector3(clampf(p.x, in_box.position.x, in_box.end.x), p.y + 1.5,
			clampf(p.z, in_box.position.y, in_box.end.y))
		back = Transform3D(Basis.looking_at(Vector3(to.x - p.x, 0.0, to.z - p.z).normalized()), to)
	SignalBus.teleport_requested.emit(back)
	outside_s = 0.0
	_warnings = 0
	SignalBus.map_boundary_returned.emit()
