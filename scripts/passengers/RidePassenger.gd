class_name RidePassenger
extends Node3D
## The paying passenger you can see (Dec 23 tester report: after "Accept" the rider vanished and
## the back seat was empty, so the player did not know the ride had begun). The same character
## that waved from the kerb walks to the auto, climbs in, sits on the rear bench for the whole
## ride, and at the drop-off gets out and walks away.
##
## Purely visual: SavariManager's ride starts on "Accept" as before and never waits for this. If
## the player drives off early, the passenger is seated at once.

signal seated()

enum State { NONE, WALKING, CLIMBING, SEATED, GETTING_OUT, LEAVING }

## Hip on the rear bench (AutoRickshawModel space; the auto drives along -Z).
const SEAT_HIP: Vector3 = Vector3(0.18, AutoRickshawModel.GROUND_Y + 0.78, 0.66)
## Quick enough not to keep the driver waiting: further riders hurry, up to a jog.
const WALK_MPS: float = 1.5
const HURRY_MPS: float = 3.2
const WALK_FOR_S: float = 2.6
const WALK_MAX_S: float = 7.0
const LEAVE_MPS: float = 1.3
const STORM_MPS: float = 2.9 # an angry passenger hurries off
const TURN_RATE: float = 9.0
const KERB_MPS: float = 1.4
## Beside the auto's body (half width ~0.65 m) plus a person: paths to the door keep outside this.
const SIDE_CLEAR_M: float = 1.25
const DRIVE_OFF_KMH: float = 5.0
const DOOR_SIDE_M: float = 1.05
const AT_DOOR_M: float = 0.25
const CLIMB_S: float = 0.7
## Up over the floor edge on the way in and out (the seated body hangs lower than a standing one).
const STEP_UP_M: float = 0.12
## Gone once out of sight; never in front of the player's eyes unless this long has passed.
const LEAVE_S: float = 5.0
const LEAVE_MAX_S: float = 20.0
const LEAVE_FAR_M: float = 30.0

var state: State = State.NONE
var body: Node3D
## Called with the character when it is no longer needed (SavariManager puts it back in its pool).
var give_back: Callable = Callable()

var _pose: SeatedPose
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _speed_kmh: float = 0.0
var _t: float = 0.0
var _dir: Vector3 = Vector3.ZERO
var _from: Transform3D = Transform3D.IDENTITY
var _to: Transform3D = Transform3D.IDENTITY
var _path: Array[Vector3] = [] # auto space: the points to walk through, the door last
var _pace: float = WALK_MPS
var _halted: bool = false
var _leave_mps: float = LEAVE_MPS

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	SignalBus.speed_updated.connect(func(kmh: float) -> void: _speed_kmh = kmh)

## Takes the character off the kerb and sends it to the auto.
func board(character: Node3D) -> void:
	release()
	if character == null:
		return
	body = character
	_anim = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sks: Array[Node] = body.find_children("*", "Skeleton3D", true, false)
	_skeleton = sks[0] as Skeleton3D if not sks.is_empty() else null
	if _skeleton != null:
		_pose = _skeleton.get_node_or_null("Seated") as SeatedPose
		if _pose == null:
			_pose = SeatedPose.new()
			_pose.name = "Seated"
			_skeleton.add_child(_pose)
		_pose.influence = 0.0
		_pose.active = true
	_set_waving(false)
	body.reparent(self)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_plan_walk()
	state = State.WALKING
	_t = 0.0

## Drop-off: climbs down on the kerb (left) side, then off on foot (`hurry`: runs, fed up).
func alight(hurry: bool = false) -> void:
	_leave_mps = STORM_MPS if hurry else LEAVE_MPS
	var auto: Node3D = _auto()
	if body == null or auto == null:
		release()
		return
	var left: Vector3 = _flat(-auto.global_transform.basis.x)
	var fwd: Vector3 = _flat(-auto.global_transform.basis.z)
	var at: Vector3 = _door(auto, -1.0)
	_dir = left
	for d: Vector3 in [left, (left - fwd).normalized(), (left + fwd).normalized(), -fwd]:
		if _clear(at, at + d * 4.0) and SignalBus.walkable(at.x + d.x * 2.0, at.z + d.z * 2.0) and SignalBus.walkable(at.x + d.x * 4.0, at.z + d.z * 4.0):
			_dir = d
			break
	body.reparent(self)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_from = body.global_transform.orthonormalized()
	_to = Transform3D(Basis.looking_at(_dir, Vector3.UP, true), at)
	_halted = false
	state = State.GETTING_OUT
	_t = 0.0

## Gone at once (fire, a new ride, the end of the walk): the character goes back to the pool.
func release() -> void:
	var c: Node3D = body
	body = null
	state = State.NONE
	if c == null or not is_instance_valid(c):
		_pose = null
		return
	if _pose != null:
		_pose.influence = 0.0
		_pose.active = false
		_pose = null
	for w: Node in c.find_children("*", "SkeletonModifier3D", true, false):
		if w is WaveModifier:
			(w as WaveModifier).active = true
	c.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) # as SavariManager made it
	c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	if give_back.is_valid():
		give_back.call(c)
	else:
		c.queue_free()

func is_seated() -> bool:
	return state == State.SEATED

func _process(delta: float) -> void:
	if state == State.NONE:
		return
	if body == null or not is_instance_valid(body):
		body = null
		_pose = null
		state = State.NONE
		return
	_t += delta
	match state:
		State.WALKING:
			_step_to_door(delta)
		State.CLIMBING:
			var k: float = smoothstep(0.0, 1.0, minf(_t / CLIMB_S, 1.0))
			body.transform = _from.interpolate_with(_seat(), k)
			body.position.y += STEP_UP_M * sin(PI * k)
			if _pose != null: # down into the sit before the head reaches the canopy
				_pose.influence = smoothstep(0.1, 0.65, _t / CLIMB_S)
			if _t >= CLIMB_S:
				_sit()
		State.GETTING_OUT:
			var k: float = smoothstep(0.0, 1.0, minf(_t / CLIMB_S, 1.0))
			body.global_transform = _from.interpolate_with(_to, k)
			body.global_position.y += STEP_UP_M * sin(PI * k)
			if _pose != null:
				_pose.influence = 1.0 - smoothstep(0.5, 0.95, _t / CLIMB_S)
			if _t >= CLIMB_S:
				_play("run" if _leave_mps > 2.0 and _anim != null and _anim.has_animation("run") else "walk", _leave_mps)
				state = State.LEAVING
				_t = 0.0
		State.LEAVING:
			_step_away(delta)

func _step_away(delta: float) -> void:
	var p: Vector3 = body.global_position + _dir * _leave_mps * delta
	var ahead: Vector3 = body.global_position + _dir * 0.6
	if not _halted and not SignalBus.walkable(ahead.x, ahead.z):
		_halted = true # home: stands at the wall rather than walking into it
		_play("idle", 0.0)
	if not _halted:
		p.y = _step_y(p, delta)
		body.global_position = p
	if _t < LEAVE_S:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	var seen: bool = cam != null and cam.global_position.distance_to(body.global_position) < LEAVE_FAR_M and cam.is_position_in_frustum(body.global_position + Vector3.UP)
	if not seen or _t > LEAVE_MAX_S:
		release()

## The way to the nearer door, in the auto's own space so it still fits if the auto creeps.
## Someone standing ahead of or behind the auto goes round its corner, never through it, and round
## a parked vehicle if one is in the way.
func _plan_walk() -> void:
	_path.clear()
	var auto: Node3D = _auto()
	if auto == null:
		return
	var inv: Transform3D = auto.global_transform.affine_inverse()
	var me: Vector3 = inv * body.global_position
	var side: float = signf(me.x) if absf(me.x) > 0.8 else -1.0 # dead ahead or behind: kerb side
	var door: Vector3 = inv * _door(auto, side)
	var direct: Array[Vector3] = [door]
	if absf(me.x) < SIDE_CLEAR_M and absf(me.z) > 0.8:
		direct = [Vector3(side * SIDE_CLEAR_M, door.y, me.z), Vector3(side * SIDE_CLEAR_M, door.y, door.z), door]
	_path = direct
	if not _route_clear(auto, me, direct):
		for along: float in [-2.6, 2.6, -4.2, 4.2]:
			var way: Array[Vector3] = [Vector3(side * SIDE_CLEAR_M, door.y, door.z + along), Vector3(side * SIDE_CLEAR_M, door.y, door.z), door]
			if _route_clear(auto, me, way):
				_path = way
				break
	var length: float = 0.0
	var last: Vector3 = me
	for p: Vector3 in _path:
		length += Vector2(p.x - last.x, p.z - last.z).length()
		last = p
	_pace = clampf(length / WALK_FOR_S, WALK_MPS, HURRY_MPS)
	_play("run" if _pace > 2.6 and _anim != null and _anim.has_animation("run") else "walk", _pace)

func _route_clear(auto: Node3D, me: Vector3, way: Array[Vector3]) -> bool:
	var last: Vector3 = auto.global_transform * me
	for p: Vector3 in way:
		var next: Vector3 = auto.global_transform * p
		if not _clear(last, next):
			return false
		last = next
	return true

## Nothing solid between two points at knee height (parked vehicles, poles, stalls, walls).
func _clear(a: Vector3, b: Vector3) -> bool:
	if a.distance_to(b) < 0.05:
		return true
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a + Vector3.UP * 0.55, b + Vector3.UP * 0.55, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty()

func _step_to_door(delta: float) -> void:
	var auto: Node3D = _auto()
	if auto == null:
		release()
		return
	if _path.is_empty() or _speed_kmh > DRIVE_OFF_KMH or _t > WALK_MAX_S:
		_climb(auto)
		return
	var to: Vector3 = auto.global_transform * _path[0] - body.global_position
	to.y = 0.0
	if to.length() <= AT_DOOR_M:
		_path.pop_front()
		if _path.is_empty():
			_climb(auto)
		return
	var p: Vector3 = body.global_position + to.normalized() * minf(_pace * delta, to.length())
	p.y = _step_y(p, delta)
	var face: Quaternion = body.global_basis.get_rotation_quaternion().slerp(Basis.looking_at(to.normalized(), Vector3.UP, true).get_rotation_quaternion(), 1.0 - exp(-TURN_RATE * delta))
	body.global_transform = Transform3D(Basis(face), p)

## Up and down kerbs in a stride, not in one frame.
func _step_y(p: Vector3, delta: float) -> float:
	return move_toward(p.y, SignalBus.surface_height(p.x, p.z, p.y), KERB_MPS * delta)

func _climb(auto: Node3D) -> void:
	var model: Node3D = auto.get_node_or_null("Model") as Node3D
	body.reparent(model if model != null else auto)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_play("idle", 0.0)
	_from = body.transform.orthonormalized()
	# Driving off with the passenger still on the pavement: no gliding after the auto.
	if _speed_kmh > DRIVE_OFF_KMH or _from.origin.length() > 2.5:
		_sit()
		return
	state = State.CLIMBING
	_t = 0.0

func _sit() -> void:
	body.transform = _seat()
	body.reset_physics_interpolation()
	if _pose != null:
		_pose.influence = 1.0
	state = State.SEATED
	seated.emit()

func _seat() -> Transform3D:
	var b: Basis = Basis(Vector3.UP, PI) # glTF faces +Z
	var hip: Vector3 = Vector3(0.0, 0.88, 0.0)
	if _skeleton != null:
		var bone: int = _skeleton.find_bone("Hips")
		if bone >= 0:
			# The rest hip, not the live one: the idle's sway must not slide them on the bench.
			hip = _to_body(_skeleton) * _skeleton.get_bone_global_rest(bone).origin
	return Transform3D(b, SEAT_HIP - b * hip)

func _to_body(n: Node3D) -> Transform3D:
	var t: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != body:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _door(auto: Node3D, side: float) -> Vector3:
	var t: Transform3D = auto.global_transform
	var p: Vector3 = t.origin + _flat(t.basis.x) * side * DOOR_SIDE_M + _flat(t.basis.z) * 0.35
	p.y = SignalBus.surface_height(p.x, p.z, t.origin.y + AutoRickshawModel.GROUND_Y)
	return p

static func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD

func _play(clip: String, pace: float) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	# The clips' own pace (people.json walk_speed / run_speed), so the feet don't slide.
	_anim.speed_scale = pace / (2.9 if clip == "run" else 1.32) if pace > 0.0 else 1.0
	_anim.play(clip, 0.2)

func _set_waving(on: bool) -> void:
	for w: Node in body.find_children("*", "SkeletonModifier3D", true, false):
		if w is WaveModifier:
			(w as WaveModifier).active = on

func _auto() -> Node3D:
	return get_tree().get_first_node_in_group("player_auto") as Node3D
