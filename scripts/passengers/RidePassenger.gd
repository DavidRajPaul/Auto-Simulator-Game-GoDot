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

enum State { NONE, WALKING, CLIMBING, SEATED, LEAVING }

## Hip on the rear bench (AutoRickshawModel space; the auto drives along -Z).
const SEAT_HIP: Vector3 = Vector3(0.18, AutoRickshawModel.GROUND_Y + 0.78, 0.66)
const WALK_MPS: float = 2.0
const WALK_MAX_S: float = 4.0
const DRIVE_OFF_KMH: float = 5.0
const DOOR_SIDE_M: float = 1.05
const AT_DOOR_M: float = 0.25
const CLIMB_S: float = 0.6
const LEAVE_S: float = 5.0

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
	_play("walk", WALK_MPS)
	state = State.WALKING
	_t = 0.0

## Drop-off: out on the kerb (left) side, then off on foot.
func alight() -> void:
	var auto: Node3D = _auto()
	if body == null or auto == null:
		release()
		return
	var left: Vector3 = _flat(-auto.global_transform.basis.x)
	var fwd: Vector3 = _flat(-auto.global_transform.basis.z)
	var at: Vector3 = _door(auto, -1.0)
	body.reparent(self)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if _pose != null:
		_pose.influence = 0.0
	_dir = -fwd
	for d: Vector3 in [left, (left - fwd).normalized(), (left + fwd).normalized(), -fwd]:
		var end: Vector3 = at + d * 4.0
		if SignalBus.walkable(end.x, end.z) and SignalBus.walkable(at.x + d.x * 2.0, at.z + d.z * 2.0):
			_dir = d
			break
	body.global_transform = Transform3D(Basis.looking_at(_dir, Vector3.UP, true), at)
	_play("walk", 1.3)
	state = State.LEAVING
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
			if _pose != null:
				_pose.influence = k
			if _t >= CLIMB_S:
				_sit()
		State.LEAVING:
			var p: Vector3 = body.global_position + _dir * 1.3 * delta
			p.y = SignalBus.surface_height(p.x, p.z, p.y)
			body.global_position = p
			if _t >= LEAVE_S:
				release()

func _step_to_door(delta: float) -> void:
	var auto: Node3D = _auto()
	if auto == null:
		release()
		return
	var side: float = signf((body.global_position - auto.global_position).dot(auto.global_transform.basis.x))
	var to: Vector3 = _door(auto, side if side != 0.0 else -1.0) - body.global_position
	to.y = 0.0
	if to.length() <= AT_DOOR_M or _speed_kmh > DRIVE_OFF_KMH or _t > WALK_MAX_S:
		_climb(auto)
		return
	var p: Vector3 = body.global_position + to.normalized() * minf(WALK_MPS * delta, to.length())
	p.y = SignalBus.surface_height(p.x, p.z, p.y)
	body.global_transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP, true), p)

func _climb(auto: Node3D) -> void:
	var model: Node3D = auto.get_node_or_null("Model") as Node3D
	body.reparent(model if model != null else auto)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_play("idle", 0.0)
	_from = body.transform.orthonormalized()
	# Driving off with the passenger still on the pavement: no gliding after the auto.
	if _speed_kmh > DRIVE_OFF_KMH or _from.origin.length() > 3.0:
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
	p.y = SignalBus.surface_height(p.x, p.z, t.origin.y)
	return p

static func _flat(v: Vector3) -> Vector3:
	var f: Vector3 = Vector3(v.x, 0.0, v.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD

func _play(clip: String, pace: float) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_anim.speed_scale = pace / 1.32 if pace > 0.0 else 1.0 # the walk clips' own pace (people.json)
	_anim.play(clip, 0.2)

func _set_waving(on: bool) -> void:
	for w: Node in body.find_children("*", "SkeletonModifier3D", true, false):
		if w is WaveModifier:
			(w as WaveModifier).active = on

func _auto() -> Node3D:
	return get_tree().get_first_node_in_group("player_auto") as Node3D
