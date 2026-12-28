class_name QuestRider
extends Node3D
## The person a side quest is about (MissionDef.rider_model), so the story has someone in it.
##
## Before the quest she sits on a stone ledge at the quest marker. When the quest starts she walks to
## the auto and climbs into the back seat, rides along for the whole quest, and at the end gets out
## and walks to the door (the last stage's place_pos). Riders follow the same rules as fares: nobody
## stays in a burning auto, so on fire she gets out and waits at the roadside until the fire is out
## and the auto stops beside her again. While she isn't aboard the quest's stops don't count
## (SignalBus.quest_rider_aboard_provider, read by MissionDirector).
##
## One rider at a time, one skinned mesh and one AnimationPlayer: about two draw calls plus a shadow.

enum State { NONE, WAITING, BOARDING, ABOARD, OUT, LEAVING }

const DEFAULT_SIZE: float = 1.55 # the Tripo models are one unit tall; a person is about 1.5 m
var _size: float = DEFAULT_SIZE # this rider's scale (MissionDef.rider_scale)
## Her hip on the auto's rear bench (AutoRickshawModel space; the auto drives along -Z).
const PASSENGER_HIP: Vector3 = Vector3(0.18, AutoRickshawModel.GROUND_Y + 0.78, 0.46)
const SHOW_WAITING_M: float = 140.0
## Start loading the nearest quest's rider, cast and voices (QuestAssets) this far out, so they are
## in memory before she appears at SHOW_WAITING_M and before any cutscene line is spoken.
const WARM_M: float = 450.0
const BOARD_FROM_M: float = 30.0
const PICKUP_M: float = 9.0
const PICKUP_KMH: float = 3.0
const DRIVE_OFF_KMH: float = 6.0
const WALK_MPS: float = 0.75
const DOOR_SIDE_M: float = 1.05 # where she stands beside the auto to climb in or out
const STEP_BACK_M: float = 4.0 # how far from a burning auto she waits
const LEDGE: Vector3 = Vector3(0.62, 0.48, 0.46)
const LEDGE_BASE: Color = Color(0.56, 0.2, 0.14) # red oxide
const LEDGE_TOP: Color = Color(0.78, 0.74, 0.68) # granite slab
## Climbing in or out of the auto takes this long, so it reads as getting in, not vanishing.
const CLIMB_S: float = 0.6
const SCAN_S: float = 1.0
const HOP_M: float = 0.06 # the puppy's hop height while she moves (no walk clip yet)
const WALK_CLIP: String = "walk"
const SIT_CLIP: String = "sit"

@export var director_path: NodePath = NodePath("../MissionDirector")

var director: MissionDirector
var state: State = State.NONE
var quest_id: String = ""
var body: Node3D
var _model_path: String = ""
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _seat_hip: Vector3 = Vector3.ZERO # where her hip is in body space: measured from the sit clip
var _has_sit: bool = false
var _has_walk: bool = false
var _bob_t: float = 0.0 # a rider with no walk clip (the puppy) hops along instead
var _walk_native_mps: float = 1.0
var _ledge: Node3D
var _wait_spot: Transform3D
var _walk_target: Vector3
var _walk_follow_auto: bool = false
var _after_walk: State = State.NONE
var _player_pos: Vector3 = Vector3.ZERO
var _has_pose: bool = false
var _speed_kmh: float = 0.0
var _scan: float = 0.0
var _burning: bool = false
var _climbing: float = 0.0 # > 0 while a climb-in / climb-out tween plays
var _tween: Tween
## A story scene (QuestStory) has her standing out of the auto: she doesn't walk back to it on her
## own until the scene says so (story_in) or the scene ends.
var story_hold: bool = false
var _face_after: Vector3 = Vector3.INF # where she turns once a story walk ends

func _ready() -> void:
	director = get_node_or_null(director_path) as MissionDirector
	SignalBus.quest_rider_aboard_provider = func() -> bool: return state == State.ABOARD
	SignalBus.player_pose_updated.connect(func(p: Vector3, _h: Vector3) -> void:
		_player_pos = p
		_has_pose = true)
	SignalBus.speed_updated.connect(func(v: float) -> void: _speed_kmh = absf(v))
	SignalBus.mission_ownership_changed.connect(_on_ownership)
	SignalBus.mission_finished.connect(_on_finished)
	SignalBus.vehicle_burning.connect(_on_burning)
	# A scene that let her out and ended (or was skipped past) hands her back to the fare rules.
	SignalBus.quest_cinematic_changed.connect(func(on: bool) -> void:
		if not on:
			story_hold = false)

func _exit_tree() -> void:
	SignalBus.quest_rider_aboard_provider = Callable()

## The quest this rider belongs to needs her aboard for its stops to count.
func needs_rider(id: String) -> bool:
	return director != null and _definition(id) != null and _definition(id).rider_model != ""

func _definition(id: String) -> MissionDef:
	return director.registry.get_mission(id) if director != null and id != "" else null

func _process(delta: float) -> void:
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN_S
		_update_waiting()
	if _climbing > 0.0:
		_climbing -= delta
		return
	match state:
		State.BOARDING:
			if _speed_kmh > DRIVE_OFF_KMH:
				_stand_out() # the auto left without her: she waits where she is
			else:
				_walk_target = _door_point()
				if _step_walk(delta):
					_sit_in_auto(true)
		State.OUT:
			if not story_hold and not _burning and not GameState.is_on_fire() and _auto() != null and _speed_kmh <= PICKUP_KMH \
					and body.global_position.distance_to(_auto().global_position) <= PICKUP_M:
				_start_walk(_door_point(), State.ABOARD, true)
				state = State.BOARDING
		State.LEAVING:
			if _step_walk(delta):
				if _after_walk == State.OUT:
					state = State.OUT
					_stand()
					_turn_to(_face_after)
				else:
					_clear()

# --- Waiting at the marker -------------------------------------------------------

## Shows the rider of the nearest available quest sitting at its marker, and hides her when the
## player is far away or another quest owns the career.
func _update_waiting() -> void:
	_warm_quest_assets()
	if state not in [State.NONE, State.WAITING] or director == null or not _has_pose:
		return
	var best: MissionDef = null
	if not GameState.mission_active and not GameState.tutorial_active:
		var best_d: float = SHOW_WAITING_M
		for id: String in director.registry.definitions:
			var d: MissionDef = director.registry.get_mission(id)
			if d.rider_model == "" or not director.registry.available(id, GameState.driver_level(), GameState.mission_completed):
				continue
			var dist: float = _player_pos.distance_to(d.start_anchor)
			if dist < best_d:
				best_d = dist
				best = d
	if best == null:
		if state == State.WAITING:
			_clear()
		return
	if state == State.WAITING and quest_id == best.id:
		return
	_clear()
	if not _spawn(best):
		return
	_wait_spot = _ledge_spot(best.start_anchor)
	_ledge = _make_ledge()
	add_child(_ledge)
	_ledge.global_transform = _wait_spot
	_place_sitting(_wait_spot.origin + Vector3(0.0, LEDGE.y + 0.07, 0.0), _wait_spot.basis.z)
	state = State.WAITING

## The running quest stays warm; otherwise the nearest available quest within WARM_M.
func _warm_quest_assets() -> void:
	if director == null:
		return
	if GameState.mission_active and director.run != null:
		QuestAssets.warm(_definition(director.run.quest_id))
		return
	if not _has_pose:
		return
	var best: MissionDef = null
	var best_d: float = WARM_M
	for id: String in director.registry.definitions:
		var d: MissionDef = director.registry.get_mission(id)
		if d.rider_model == "" and d.story == null:
			continue
		var dist: float = _player_pos.distance_to(d.start_anchor)
		if dist < best_d and director.registry.available(id, GameState.driver_level(), GameState.mission_completed):
			best_d = dist
			best = d
	QuestAssets.warm(best)

## A kerb point beside the marker, facing the road.
func _ledge_spot(anchor: Vector3) -> Transform3D:
	var graph: RoadGraph = SignalBus.current_road_graph
	var spot: Vector3 = anchor + Vector3(2.5, 0.0, 0.0)
	var facing: Vector3 = Vector3(-1.0, 0.0, 0.0)
	if graph != null:
		var cp: Dictionary = graph.closest_point(anchor)
		if int(cp["edge"]) >= 0:
			var pd: Array[Vector3] = graph.sample(int(cp["edge"]), float(cp["s"]), 1)
			var left: Vector3 = Vector3(pd[1].z, 0.0, -pd[1].x).normalized()
			var side: float = signf((anchor - pd[0]).dot(left))
			side = side if side != 0.0 else 1.0
			spot = pd[0] + left * side * (graph.edges[int(cp["edge"])].width * 0.5 + 1.3)
			facing = -left * side
	spot.y = SignalBus.surface_height(spot.x, spot.z, anchor.y)
	return Transform3D(Basis.looking_at(facing, Vector3.UP, true), spot)

## A thinnai for her to wait on: a red-oxide block under a pale granite slab, so it reads as a
## seat and not as more pavement (Nov 9: a pavement-grey box looked like the road had swallowed
## her legs). One vertex-coloured mesh, one draw call.
func _make_ledge() -> Node3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slab: float = 0.07
	# Behind her hip (she faces +Z), so her legs hang in front of it.
	_box(st, Vector3(0.0, (LEDGE.y - slab) * 0.5, -0.1), Vector3(LEDGE.x, LEDGE.y - slab, LEDGE.z), LEDGE_BASE)
	_box(st, Vector3(0.0, LEDGE.y - slab * 0.5, -0.08), Vector3(LEDGE.x + 0.08, slab, LEDGE.z + 0.08), LEDGE_TOP)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Ledge"
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

static func _box(st: SurfaceTool, c: Vector3, size: Vector3, colour: Color) -> void:
	var h: Vector3 = size * 0.5
	var faces: Array = [
		[Vector3.UP, [Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z)]],
		[Vector3.BACK, [Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]],
		[Vector3.FORWARD, [Vector3(h.x, -h.y, -h.z), Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3.RIGHT, [Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z)]],
		[Vector3.LEFT, [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z)]],
	]
	for f: Array in faces:
		var q: Array = f[1]
		# The sides are a shade darker than the top, so the edge reads.
		var shade: Color = colour if f[0] == Vector3.UP else colour.darkened(0.25)
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(shade)
			st.set_normal(f[0])
			st.add_vertex(c + (q[i] as Vector3))

# --- Quest life cycle ------------------------------------------------------------

func _on_ownership(active: bool) -> void:
	if not active or director == null or director.run == null or not needs_rider(director.run.quest_id):
		return
	var id: String = director.run.quest_id
	if state == State.WAITING and quest_id == id and _auto() != null \
			and body.global_position.distance_to(_auto().global_position) <= BOARD_FROM_M:
		_clear_ledge_later()
		_start_walk(_door_point(), State.ABOARD, true)
		state = State.BOARDING
		return
	if state in [State.BOARDING, State.ABOARD, State.OUT] and quest_id == id:
		return
	# Resumed or retried away from the marker: she is already in the auto.
	_clear()
	if _spawn(_definition(id)):
		_sit_in_auto()

func _on_finished(id: String, status: String, _reason: String) -> void:
	if id != quest_id or state in [State.NONE, State.WAITING]:
		return
	var door: Vector3 = Vector3.INF
	if status == "completed":
		var d: MissionDef = _definition(id)
		if d != null:
			door = door_for(d)
	_get_out(door, State.NONE)

## Where the rider gets out when the quest is done: the last stop that has a place (the puppy's
## quest ends on a dialogue after its clinic stop). Vector3.INF when no stop has one.
static func door_for(d: MissionDef) -> Vector3:
	for i: int in range(d.stages.size() - 1, -1, -1):
		if d.stages[i].place_pos != Vector3.ZERO:
			return d.stages[i].place_pos
	return Vector3.INF

func _on_burning(on: bool) -> void:
	_burning = on
	if on and state == State.ABOARD:
		_get_out(Vector3.INF, State.OUT)
		SignalBus.hint_requested.emit(tr("RIDER_OUT_FIRE") % _name(), 5.0)

## Climbs out on the kerb side and walks to `to` (a door), or a few steps away from the auto.
func _get_out(to: Vector3, then: State) -> void:
	var auto: AutoRickshawController = _auto()
	if auto != null and state == State.ABOARD:
		# Step down from the seat to the kerb-side door, then walk on.
		var seat: Vector3 = body.global_position
		body.reparent(self, true)
		body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		var out: Vector3 = _door_point()
		var face: Vector3 = Vector3(out.x - seat.x, 0.0, out.z - seat.z)
		face = face.normalized() if face.length_squared() > 0.0001 else Vector3.FORWARD
		body.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP, true).scaled(Vector3.ONE * _size), seat)
		if to == Vector3.INF:
			var away: Vector3 = out - auto.global_position
			away.y = 0.0
			to = out + away.normalized() * STEP_BACK_M
		_walk_target = to
		_after_walk = then
		_walk_follow_auto = false
		_play(WALK_CLIP, WALK_MPS / (_walk_native_mps * _size), 0.2)
		_kill_tween()
		_tween = create_tween()
		_tween.tween_property(body, "global_position", out, CLIMB_S)
		_climbing = CLIMB_S
		state = State.LEAVING
		return
	if to == Vector3.INF:
		var away2: Vector3 = body.global_position - (auto.global_position if auto != null else body.global_position + Vector3.FORWARD)
		away2.y = 0.0
		to = body.global_position + away2.normalized() * STEP_BACK_M
	_start_walk(to, then, false)
	state = State.LEAVING

func _stand_out() -> void:
	state = State.OUT
	_stand()
	SignalBus.hint_requested.emit(tr("RIDER_LEFT_BEHIND") % _name(), 4.0)

# --- Body ------------------------------------------------------------------------

func _spawn(d: MissionDef) -> bool:
	if d == null or d.rider_model == "" or not ResourceLoader.exists(d.rider_model):
		return false
	var scene: PackedScene = QuestAssets.get_resource(d.rider_model) as PackedScene
	if scene == null:
		return false
	body = scene.instantiate() as Node3D
	body.name = "Rider"
	_size = DEFAULT_SIZE * maxf(d.rider_scale, 0.05)
	body.scale = Vector3.ONE * _size
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(body)
	quest_id = d.id
	_model_path = d.rider_model
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer if not body.find_children("*", "AnimationPlayer", true, false).is_empty() else null
	_skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D if not body.find_children("*", "Skeleton3D", true, false).is_empty() else null
	_prepare_clips()
	return true

## Tripo exports `sit.001` / `walk.001` that play once and walk forward. Make looping, in-place
## copies; the node moves by code so her feet stay on the pavement. Where her hip sits and how fast
## she walks are measured on the posed skeleton (track values are bone-local, not model units).
func _prepare_clips() -> void:
	if _anim == null:
		return
	var lib: AnimationLibrary = AnimationLibrary.new()
	_has_sit = false
	_has_walk = false
	_seat_hip = Vector3.ZERO
	for clip: String in _anim.get_animation_list():
		var key: String = WALK_CLIP if clip.begins_with("walk") else (SIT_CLIP if clip.begins_with("sit") else "")
		if key == "":
			continue
		var source: Animation = _anim.get_animation(clip)
		var a: Animation = source.duplicate(true) as Animation
		a.loop_mode = Animation.LOOP_LINEAR
		if key == SIT_CLIP:
			_has_sit = true
			_seat_hip = _hip_at(clip, 0.0)
		else:
			_has_walk = true
			var drift: Vector3 = _hip_at(clip, source.length) - _hip_at(clip, 0.0)
			drift.y = 0.0
			_walk_native_mps = maxf(drift.length() / maxf(source.length, 0.01), 0.05)
			_strip_root_motion(a)
		lib.add_animation(key, a)
	_anim.add_animation_library("rider", lib)
	_anim.stop()

## Her Hip bone in body space (model units, before _size) at `time` into `clip`.
func _hip_at(clip: String, time: float) -> Vector3:
	if _skeleton == null:
		return _seat_hip
	_anim.play(clip)
	_anim.seek(time, true)
	_skeleton.force_update_all_bone_transforms()
	var hip: int = _hip_bone()
	if hip < 0:
		return Vector3.ZERO
	var world: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(hip).origin
	return body.global_transform.affine_inverse() * world

## The older Tripo rigs call it "Hip", the Mixamo-preset ones "Hips". -1 without either.
func _hip_bone() -> int:
	var hip: int = _skeleton.find_bone("Hip")
	return hip if hip >= 0 else _skeleton.find_bone("Hips")

## Removes the walk clip's forward travel from the Hip track, in that track's own space.
func _strip_root_motion(a: Animation) -> void:
	for t: int in a.get_track_count():
		if a.track_get_type(t) != Animation.TYPE_POSITION_3D or not (str(a.track_get_path(t)).ends_with(":Hip") or str(a.track_get_path(t)).ends_with(":Hips")):
			continue
		var n: int = a.track_get_key_count(t)
		if n < 2:
			return
		var first: Vector3 = a.track_get_key_value(t, 0) as Vector3
		var last: Vector3 = a.track_get_key_value(t, n - 1) as Vector3
		var drift: Vector3 = Vector3(last.x - first.x, 0.0, last.z - first.z)
		for k: int in n:
			var v: Vector3 = a.track_get_key_value(t, k) as Vector3
			var f: float = a.track_get_key_time(t, k) / maxf(a.length, 0.01)
			a.track_set_key_value(t, k, Vector3(v.x - drift.x * f, v.y, v.z - drift.z * f))

func _play(clip: String, pace: float = 1.0, blend: float = 0.25) -> void:
	if _anim != null and _anim.has_animation("rider/" + clip):
		_anim.play("rider/" + clip, blend)
		_anim.speed_scale = pace

func _stand() -> void:
	if _anim != null:
		_anim.stop()
	if _skeleton != null:
		_skeleton.reset_bone_poses() # the bind pose is a natural standing pose…
		_lower_t_pose_arms() # …except a T-pose bind (the musician): bring the arms down

## A rider rigged in a T-pose would stand with his arms straight out (Nov 27 Margazhi shots): when a
## hand sits level with its shoulder, turn each upper arm down to the side in the body's front plane.
func _lower_t_pose_arms() -> void:
	for side: Array in [["L_Upperarm", "L_Hand"], ["R_Upperarm", "R_Hand"]]:
		var arm: int = _skeleton.find_bone(str(side[0]))
		var hand: int = _skeleton.find_bone(str(side[1]))
		if arm < 0 or hand < 0:
			continue
		var g: Transform3D = _skeleton.get_bone_global_pose(arm)
		var reach: Vector3 = _skeleton.get_bone_global_pose(hand).origin - g.origin
		if reach.length() < 0.001 or absf(reach.y) > reach.length() * 0.35:
			continue # already hanging down
		var turn: float = -signf(reach.x) * deg_to_rad(78.0) # +x arm turns clockwise (down), -x anticlockwise
		_skeleton.set_bone_global_pose(arm, Transform3D(Basis(Vector3(0, 0, 1), turn) * g.basis, g.origin))

## Sits with her hip at `hip`, facing `facing`.
func _place_sitting(hip: Vector3, facing: Vector3) -> void:
	var b: Basis = Basis.looking_at(facing, Vector3.UP, true)
	body.global_transform = Transform3D(b.scaled(Vector3.ONE * _size), hip - b * (_seat_hip * _size))
	_play(SIT_CLIP, 1.0, 0.0)

## Seats her on the rear bench. `climb`: she steps in from where she stands (the door) over
## CLIMB_S, sitting down as she goes, and the HUD says she's in; otherwise she is placed (resume).
func _sit_in_auto(climb: bool = false) -> void:
	var auto: AutoRickshawController = _auto()
	if auto == null or body == null:
		return
	var model: Node3D = auto.get_node_or_null("Model") as Node3D
	var parent: Node3D = model if model != null else auto
	var from: Vector3 = body.global_position
	body.reparent(parent, false)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	var b: Basis = Basis(Vector3.UP, PI) # glTF faces +Z; the auto drives along -Z
	var seat: Vector3 = PASSENGER_HIP - b * (_seat_hip * _size)
	_kill_tween()
	if climb:
		body.transform = Transform3D(b.scaled(Vector3.ONE * _size), parent.global_transform.affine_inverse() * from)
		_play(SIT_CLIP, 1.0, 0.3)
		_tween = create_tween()
		_tween.tween_property(body, "position", seat, CLIMB_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_climbing = CLIMB_S
		SignalBus.hint_requested.emit(tr("RIDER_IN") % _name(), 2.5)
	else:
		body.transform = Transform3D(b.scaled(Vector3.ONE * _size), seat)
		_play(SIT_CLIP, 1.0, 0.0) # placed straight in: no blend from whatever pose she had
	_clear_ledge_later()
	state = State.ABOARD

func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_climbing = 0.0

func _detach_to_world(at: Vector3) -> void:
	body.reparent(self, false)
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	at.y = SignalBus.surface_height(at.x, at.z, at.y)
	body.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _size), at)

## Beside the auto on the kerb side (the side she is on, else the left), just behind the middle.
func _door_point() -> Vector3:
	var auto: AutoRickshawController = _auto()
	if auto == null:
		return body.global_position if body != null else Vector3.ZERO
	var t: Transform3D = auto.global_transform
	var right: Vector3 = t.basis.x.normalized()
	var side: float = 1.0
	if body != null and body.get_parent() == self:
		side = signf((body.global_position - t.origin).dot(right))
		side = side if side != 0.0 else 1.0
	var p: Vector3 = t.origin + right * side * DOOR_SIDE_M + t.basis.z.normalized() * 0.35
	p.y = SignalBus.surface_height(p.x, p.z, t.origin.y)
	return p

func _start_walk(to: Vector3, then: State, follow_auto: bool) -> void:
	_walk_target = to
	_after_walk = then
	_walk_follow_auto = follow_auto
	if body.get_parent() != self:
		_detach_to_world(body.global_position)
	elif body.global_position.distance_to(to) > 0.3:
		# Standing up from the ledge: feet on the pavement in front of it.
		var p: Vector3 = body.global_position
		p.y = SignalBus.surface_height(p.x, p.z, p.y)
		body.global_position = p
	_play(WALK_CLIP, WALK_MPS / (_walk_native_mps * _size))

## Where her hip is in the auto's model space, for checks: the measured hip, or her body origin when
## she has no hip bone (the puppy, which sits as a standing dog on the bench).
func seat_point_in_auto() -> Vector3:
	var auto: AutoRickshawController = _auto()
	var model: Node3D = auto.get_node_or_null("Model") as Node3D if auto != null else null
	if model == null or body == null or body.get_parent() != model:
		return Vector3.INF
	if _skeleton == null or _hip_bone() < 0:
		return model.global_transform.affine_inverse() * body.global_position
	var world: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(_hip_bone()).origin
	return model.global_transform.affine_inverse() * world

## Moves her toward the walk target. True on arrival. Without a walk clip she hops, at a walking pace.
func _step_walk(delta: float) -> bool:
	var to: Vector3 = _walk_target - body.global_position
	to.y = 0.0
	var d: float = to.length()
	if d <= 0.25:
		return true
	var step: Vector3 = to / d * minf(WALK_MPS * delta, d)
	var p: Vector3 = body.global_position + step
	p.y = SignalBus.surface_height(p.x, p.z, p.y)
	if not _has_walk:
		_bob_t += delta
		p.y += absf(sin(_bob_t * 9.0)) * HOP_M
	body.global_transform = Transform3D(Basis.looking_at(to / d, Vector3.UP, true).scaled(Vector3.ONE * _size), p)
	return false

func _clear_ledge_later() -> void:
	if _ledge != null:
		_ledge.queue_free()
		_ledge = null

# --- Story scenes (QuestStory) ---------------------------------------------------

## Gets out of the auto (kerb side) and walks to `to`, then stands facing `face_to`. `now`: she is
## simply there (a cut, or a skipped scene). She stays out until story_in() or the scene ends.
func story_out(to: Vector3, face_to: Vector3, now: bool = false) -> void:
	if body == null or state in [State.NONE, State.WAITING]:
		return
	story_hold = true
	_face_after = face_to
	if now:
		_kill_tween()
		if body.get_parent() != self:
			body.reparent(self, false)
			body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		to.y = SignalBus.surface_height(to.x, to.z, to.y)
		body.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _size), to)
		state = State.OUT
		_stand()
		_turn_to(face_to)
		return
	if state == State.ABOARD:
		_get_out(to, State.OUT)
	else:
		_start_walk(to, State.OUT, false)
		state = State.LEAVING

## Walks to `to` on foot (out of the auto first if she is in it) and stands there.
func story_walk(to: Vector3, face_to: Vector3 = Vector3.INF) -> void:
	story_out(to, face_to, false)

## Back into the auto: walks to the door and climbs in. `now`: she is in her seat at once.
func story_in(now: bool = false) -> void:
	if body == null or state in [State.NONE, State.WAITING]:
		return
	story_hold = false
	_face_after = Vector3.INF
	if state == State.ABOARD and not now:
		return
	if now:
		if state != State.ABOARD or _climbing > 0.0:
			_kill_tween()
			_sit_in_auto(false)
		return
	if state != State.BOARDING:
		_start_walk(_door_point(), State.ABOARD, true)
		state = State.BOARDING

## Hidden (gone through her door at the end of a scene) or shown again.
func story_show(on: bool) -> void:
	if body != null:
		body.visible = on

## Standing out of the auto: turns to look at `point`.
func story_face(point: Vector3) -> void:
	_face_after = point
	if state == State.OUT:
		_turn_to(point)

## True while she is walking, climbing in or out: a scene can wait for her.
func story_moving() -> bool:
	return body != null and (_climbing > 0.0 or state in [State.BOARDING, State.LEAVING])

func is_aboard() -> bool:
	return state == State.ABOARD

## Her feet, or where she sits, in the world (Vector3.INF with no rider).
func story_point() -> Vector3:
	return body.global_position if body != null else Vector3.INF

## Her head (for a camera to look at), seated or standing.
func head_point() -> Vector3:
	if body == null:
		return Vector3.INF
	if _skeleton != null and _skeleton.find_bone("Head") >= 0:
		return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone("Head")).origin
	return body.global_position + Vector3.UP * (_size * (0.6 if state == State.ABOARD else 0.88))

func _turn_to(point: Vector3) -> void:
	if body == null or point == Vector3.INF or body.get_parent() != self:
		return
	var to: Vector3 = point - body.global_position
	to.y = 0.0
	if to.length_squared() > 0.0004:
		body.global_transform = Transform3D(Basis.looking_at(to.normalized(), Vector3.UP, true).scaled(Vector3.ONE * _size), body.global_position)

func _clear() -> void:
	story_hold = false
	_face_after = Vector3.INF
	_kill_tween()
	_clear_ledge_later()
	if body != null:
		body.queue_free()
		body = null
	_anim = null
	_skeleton = null
	quest_id = ""
	state = State.NONE

func _auto() -> AutoRickshawController:
	return get_tree().get_first_node_in_group("player_auto") as AutoRickshawController

func _name() -> String:
	var d: MissionDef = _definition(quest_id)
	return tr(d.rider_name_key) if d != null and d.rider_name_key != "" else ""
