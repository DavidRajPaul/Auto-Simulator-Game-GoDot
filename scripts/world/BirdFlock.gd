class_name BirdFlock
extends MultiMeshInstance3D
## Chennai's birds (owner request, Dec 31: real species, how they fly and where they sit):
## house crows, blue rock pigeons, common mynas, rose-ringed parakeets, black kites, a brahminy
## kite and cattle egrets. ONE MultiMesh (one draw call, no texture, no shadows). The script
## moves the birds (a few dozen transforms a frame); shaders/bird_flock.gdshader beats and folds
## the wings. Birds sit on lamp posts, tree crowns and roofs, walk and peck on the ground, take
## off together when the auto comes close or the horn sounds, and roost (hidden) at night.
## In the early morning the pigeons gather in flocks on the Marina sand.
## Speeds and wingbeat rates are field-guide approximations, not measurements.
const SHADER: Shader = preload("res://shaders/bird_flock.gdshader")
const AREAS_PATH: String = "res://data/world/areas.json"

enum Species { CROW, PIGEON, MYNA, PARAKEET, BLACK_KITE, BRAHMINY, EGRET }
enum State { FLY, SIT, SOAR }

## Per species: cruise m/s, wingbeats/s, beat amplitude, size (x the 0.9 m mesh), tail stretch,
## colour, share of time spent gliding (wings held flat).
const TRAITS: Array[Dictionary] = [
	{"speed": 9.5, "hz": 3.8, "amp": 0.8, "size": 0.95, "long": 1.0, "col": Color(0.05, 0.05, 0.06), "glide": 0.25},
	{"speed": 14.0, "hz": 5.6, "amp": 0.9, "size": 0.78, "long": 0.9, "col": Color(0.4, 0.43, 0.5), "glide": 0.3},
	{"speed": 10.0, "hz": 6.0, "amp": 0.8, "size": 0.55, "long": 1.0, "col": Color(0.24, 0.15, 0.09), "glide": 0.1},
	{"speed": 15.0, "hz": 7.0, "amp": 0.7, "size": 0.55, "long": 1.7, "col": Color(0.22, 0.62, 0.18), "glide": 0.05},
	{"speed": 8.0, "hz": 2.2, "amp": 0.55, "size": 1.75, "long": 1.05, "col": Color(0.2, 0.12, 0.07), "glide": 0.85},
	{"speed": 8.5, "hz": 2.4, "amp": 0.55, "size": 1.45, "long": 1.0, "col": Color(0.55, 0.22, 0.07, 0.5), "glide": 0.8},
	{"speed": 9.0, "hz": 2.5, "amp": 0.7, "size": 1.05, "long": 1.1, "col": Color(0.95, 0.95, 0.92), "glide": 0.15},
]
## [species, birds in the group]. Groups feed, fly and take fright together.
const GROUPS: Array = [
	[Species.CROW, 3], [Species.CROW, 3], [Species.CROW, 4], [Species.CROW, 2], [Species.CROW, 3], [Species.CROW, 3],
	[Species.PIGEON, 12], [Species.PIGEON, 12], [Species.PIGEON, 8],
	[Species.MYNA, 2], [Species.MYNA, 2], [Species.PARAKEET, 6],
	[Species.EGRET, 5],
	[Species.BLACK_KITE, 1], [Species.BLACK_KITE, 1], [Species.BRAHMINY, 1],
]
const COUNT: int = 68
const SPREAD_M: float = 90.0
## A group further than this from the camera is moved back near it (out of sight).
const RECENTRE_M: float = 110.0
const FAR_M: float = 190.0
## The auto this close puts a sitting group up; the horn reaches further.
const SCARE_M: float = 11.0
const HORN_SCARE_M: float = 35.0
## Birds fly from dawn (05:40) to dusk (18:40); shift minutes.
const DAY_START: float = 340.0
const DAY_END: float = 1120.0
## Pigeons flock on the beach until this time.
const BEACH_END: float = 600.0
const BEACH_REACH_M: float = 260.0

var world: WorldChunkStreamer
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _check_s: float = 0.0
var _placed: bool = false
var _beaches: Array[PackedVector2Array] = []
var _player: Vector3 = Vector3(INF, INF, INF)
## Per group: species, first bird, count, state, seconds left, spot (perch or circle centre),
## waypoints still to fly before landing, on_ground.
var groups: Array[Dictionary] = []
## Per bird (read by tests: the headless renderer keeps no MultiMesh data).
var positions: PackedVector3Array = PackedVector3Array()
var customs: PackedColorArray = PackedColorArray()
var kinds: PackedInt32Array = PackedInt32Array()
var _targets: PackedVector3Array = PackedVector3Array()
var _yaws: PackedFloat32Array = PackedFloat32Array()
var _landed: PackedByteArray = PackedByteArray()
var _timers: PackedFloat32Array = PackedFloat32Array()
var _clock: float = 0.0

func _ready() -> void:
	name = "BirdFlock"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Moved from _process: interpolation would glide birds between reused slots.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = bird_mesh()
	mm.instance_count = COUNT
	# Instances are placed all over the streets: never cull the batch by its rest AABB.
	mm.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 400.0, 2e5))
	multimesh = mm
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = SHADER
	material_override = mat
	_rng.seed = 7741
	positions.resize(COUNT)
	customs.resize(COUNT)
	kinds.resize(COUNT)
	_targets.resize(COUNT)
	_yaws.resize(COUNT)
	_landed.resize(COUNT)
	_timers.resize(COUNT)
	var i: int = 0
	for g: Array in GROUPS:
		var sp: int = g[0]
		groups.append({"species": sp, "first": i, "count": g[1], "state": State.FLY, "t": 0.0, "spot": Vector3.ZERO, "way": [], "ground": false})
		for k: int in int(g[1]):
			kinds[i] = sp
			mm.set_instance_color(i, TRAITS[sp]["col"])
			i += 1
	_load_beaches()
	SignalBus.player_pose_updated.connect(func(p: Vector3, _f: Vector3) -> void: _player = p)
	SignalBus.horn_blasted.connect(func(origin: Vector3, _d: Vector3, _r: float, _t: int) -> void: scare(origin, HORN_SCARE_M))

## One bird (0.9 m span at size 1): body, head, two swept wings and a tail. Faces +Z.
static func bird_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add: Callable = func(v: Vector3, along: float, part: float) -> void:
		st.set_color(Color(1, 1, 1))
		st.set_uv(Vector2(along, part))
		st.add_vertex(v)
	var body: Array[Vector3] = [Vector3(0.0, 0.01, 0.18), Vector3(0.085, 0.01, 0.0), Vector3(0.0, 0.1, 0.0), Vector3(-0.085, 0.01, 0.0), Vector3(0.0, 0.0, -0.22), Vector3(0.0, -0.07, 0.01)]
	for t: Array in [[0, 1, 2], [0, 2, 3], [2, 1, 4], [3, 2, 4], [0, 5, 1], [0, 3, 5], [1, 5, 4], [3, 4, 5]]:
		for i: int in t:
			add.call(body[i], 0.0, 0.0)
	var head: Array[Vector3] = [Vector3(0.0, 0.05, 0.31), Vector3(0.045, 0.04, 0.17), Vector3(0.0, 0.115, 0.18), Vector3(-0.045, 0.04, 0.17)]
	for t: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 1], [1, 3, 2]]:
		for i: int in t:
			add.call(head[i], 0.0, 2.0)
	for s: float in [-1.0, 1.0]:
		var wing: Array[Vector3] = [Vector3(s * 0.05, 0.03, 0.1), Vector3(s * 0.45, 0.02, -0.05), Vector3(s * 0.05, 0.03, -0.09), Vector3(s * 0.27, 0.025, 0.08)]
		var along: Array[float] = [0.0, 1.0, 0.0, 0.65]
		for i: int in [0, 3, 2, 3, 1, 2]:
			add.call(wing[i], along[i], 1.0)
	for v: Vector3 in [Vector3(0.0, 0.0, -0.18), Vector3(0.065, 0.0, -0.36), Vector3(-0.065, 0.0, -0.36)]:
		add.call(v, 0.0, 0.0)
	st.generate_normals()
	return st.commit()

func _load_beaches() -> void:
	var f: FileAccess = FileAccess.open(AREAS_PATH, FileAccess.READ)
	if f == null:
		return
	var areas: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for poly: Array in areas.get("beach", []):
		var pts: PackedVector2Array = PackedVector2Array()
		for p: Array in poly:
			pts.append(Vector2(float(p[0]), float(p[1])))
		_beaches.append(pts)

func _process(delta: float) -> void:
	var minute: float = fmod(GameState.shift_minute, 1440.0)
	_check_s -= delta
	var recheck: bool = _check_s <= 0.0
	if recheck:
		_check_s = 0.5
		visible = minute >= DAY_START and minute <= DAY_END
	if not visible:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null and recheck:
		var at: Vector3 = cam.global_position
		if not _placed:
			recentre(Vector3(at.x, 0.0, at.z))
		else:
			for g: Dictionary in groups:
				var p: Vector3 = positions[int(g["first"])]
				if Vector2(p.x - at.x, p.z - at.z).length() > FAR_M:
					_place(g, at + Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized() * RECENTRE_M, minute)
	if _placed:
		step(minute, minf(delta, 0.1))

## Put every group round `centre`.
func recentre(centre: Vector3) -> void:
	_placed = true
	var minute: float = fmod(GameState.shift_minute, 1440.0)
	for g: Dictionary in groups:
		_place(g, centre + Vector3(_rng.randf_range(-SPREAD_M, SPREAD_M), 0.0, _rng.randf_range(-SPREAD_M, SPREAD_M)), minute)
	step(minute, 0.0)

func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, SignalBus.surface_height(x, z, 0.08), z)

## A point on the sand near `at`, or INF when the beach is out of reach.
func beach_spot(at: Vector3) -> Vector3:
	var here: Vector2 = Vector2(at.x, at.z)
	for tries: int in 80:
		var p: Vector2 = here + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(25.0, BEACH_REACH_M * 0.6)
		for poly: PackedVector2Array in _beaches:
			if Geometry2D.is_point_in_polygon(p, poly):
				return _ground(p.x, p.y)
	return Vector3(INF, INF, INF)

## Where a group of this species likes to sit near `near`: {"spot", "ground"}; spot INF = none.
func _perch(sp: int, near: Vector3, minute: float) -> Dictionary:
	if sp == Species.PIGEON and minute < BEACH_END:
		var sand: Vector3 = beach_spot(near)
		if sand.x != INF:
			return {"spot": sand, "ground": true}
	var roll: float = _rng.randf()
	var options: PackedVector3Array = PackedVector3Array()
	var lamps: bool = sp == Species.CROW or sp == Species.MYNA
	var trees: bool = sp == Species.CROW or sp == Species.MYNA or sp == Species.PARAKEET or sp == Species.EGRET
	if sp == Species.PIGEON or (sp == Species.CROW and roll < 0.35):
		if world != null:
			options = world.roofs_near(near, SPREAD_M)
	elif lamps and roll < 0.65 and world != null and world.lights != null:
		options = world.lights.heads_near(near, SPREAD_M)
	elif trees and world != null and world.trees != null:
		options = world.trees.crowns_near(near, SPREAD_M)
	if not options.is_empty():
		return {"spot": options[_rng.randi_range(0, options.size() - 1)], "ground": false}
	# Pigeons, crows and mynas feed on the ground when there is nothing to sit on.
	if sp == Species.PIGEON or sp == Species.MYNA or sp == Species.CROW:
		return {"spot": _ground(near.x + _rng.randf_range(-20.0, 20.0), near.z + _rng.randf_range(-20.0, 20.0)), "ground": true}
	return {"spot": Vector3(INF, INF, INF), "ground": false}

## Where bird `n` of a group sits relative to the group's spot.
func _seat(g: Dictionary, n: int) -> Vector3:
	var spot: Vector3 = g["spot"]
	var sp: int = g["species"]
	if g["ground"]:
		var a: float = float(n) * 2.4
		var p: Vector3 = spot + Vector3(cos(a), 0.0, sin(a)) * (0.45 * sqrt(float(n)) + 0.1)
		return _ground(p.x, p.z) + Vector3(0.0, 0.11 * float(TRAITS[sp]["size"]), 0.0)
	var along: float = (float(n) - float(g["count"]) * 0.5) * (0.7 if sp != Species.EGRET else 1.1)
	return spot + Vector3(along, 0.1 * float(TRAITS[sp]["size"]), along * 0.3)

func _place(g: Dictionary, near: Vector3, minute: float) -> void:
	var sp: int = g["species"]
	var first: int = g["first"]
	var soaring: bool = sp == Species.BLACK_KITE or sp == Species.BRAHMINY
	var perch: Dictionary = {"spot": Vector3(INF, INF, INF), "ground": false} if soaring else _perch(sp, near, minute)
	var spot: Vector3 = perch["spot"]
	g["way"] = []
	g["ground"] = perch["ground"]
	if soaring:
		g["state"] = State.SOAR
		g["spot"] = Vector3(near.x, _rng.randf_range(42.0, 62.0), near.z)
		g["t"] = _rng.randf() * TAU
	elif spot.x != INF:
		g["state"] = State.SIT
		g["spot"] = spot
		g["t"] = _rng.randf_range(5.0, 25.0)
	else:
		g["state"] = State.FLY
		g["spot"] = Vector3(near.x, _rng.randf_range(14.0, 28.0), near.z)
		g["way"] = [(g["spot"] as Vector3) + Vector3(_rng.randf_range(-50.0, 50.0), 0.0, _rng.randf_range(-50.0, 50.0))]
		g["t"] = 0.0
	for n: int in int(g["count"]):
		var i: int = first + n
		_yaws[i] = _rng.randf() * TAU
		_timers[i] = _rng.randf_range(0.2, 2.0)
		if g["state"] == State.SIT:
			positions[i] = _seat(g, n)
			_landed[i] = 1
		else:
			positions[i] = (g["spot"] as Vector3) + _offset(sp, n)
			_landed[i] = 0
		_targets[i] = positions[i]

## Loose formation in the air: egrets fly in a V, the others in a ragged bunch.
func _offset(sp: int, n: int) -> Vector3:
	if sp == Species.EGRET:
		var side: float = -1.0 if n % 2 == 0 else 1.0
		var back: float = float((n + 1) / 2)
		return Vector3(side * back * 1.3, 0.0, -back * 1.1)
	var a: float = float(n) * 2.4
	var r: float = (0.9 if sp == Species.PARAKEET else 1.4) * sqrt(float(n))
	return Vector3(cos(a) * r, sin(float(n) * 1.7) * 0.8, sin(a) * r)

## Send a sitting group into the air: a few waypoints (pigeons wheel in a full circle and often
## come back to the same place), then a new perch.
func take_off(g: Dictionary) -> void:
	var sp: int = g["species"]
	var from: Vector3 = g["spot"]
	var way: Array[Vector3] = []
	if sp == Species.PIGEON:
		var r: float = _rng.randf_range(16.0, 28.0)
		var start: float = _rng.randf() * TAU
		var turn: float = 1.0 if _rng.randf() < 0.5 else -1.0
		var h: float = maxf(from.y, 0.0) + _rng.randf_range(10.0, 18.0)
		for k: int in 9:
			var a: float = start + turn * float(k) * TAU / 7.0
			way.append(Vector3(from.x + cos(a) * r, h + sin(float(k)) * 2.0, from.z + sin(a) * r))
	else:
		var far: Vector2 = Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(30.0, 70.0)
		var h: float = maxf(from.y, 0.0) + _rng.randf_range(5.0, 14.0)
		way.append(Vector3(from.x + far.x * 0.5, h, from.z + far.y * 0.5))
		way.append(Vector3(from.x + far.x, h + _rng.randf_range(-3.0, 4.0), from.z + far.y))
	g["way"] = way
	g["state"] = State.FLY
	g["ground"] = false
	for n: int in int(g["count"]):
		var i: int = int(g["first"]) + n
		_landed[i] = 0
		positions[i].y += 0.15
		_yaws[i] = atan2(way[0].x - positions[i].x, way[0].z - positions[i].z) + _rng.randf_range(-0.6, 0.6)

## Put up every sitting group within `radius` of `at`.
func scare(at: Vector3, radius: float) -> void:
	if not visible or not _placed:
		return
	for g: Dictionary in groups:
		if g["state"] == State.SIT:
			var s: Vector3 = g["spot"]
			if Vector2(s.x - at.x, s.z - at.z).length() < radius and s.y - at.y < 12.0:
				take_off(g)

## Advance every bird by `delta` seconds.
func step(minute: float, delta: float) -> void:
	_clock += delta
	if _player.x != INF:
		scare(_player, SCARE_M)
	for g: Dictionary in groups:
		var sp: int = g["species"]
		var tr: Dictionary = TRAITS[sp]
		var speed: float = tr["speed"]
		var count: int = g["count"]
		var first: int = g["first"]
		if g["state"] == State.SIT:
			g["t"] = float(g["t"]) - delta
			if float(g["t"]) <= 0.0:
				take_off(g)
		elif g["state"] == State.FLY:
			# Past the last waypoint the group picks where to sit, once, and flies there.
			var way: Array = g["way"]
			if not way.is_empty() and positions[first].distance_to(way[0]) < maxf(5.0, speed * 0.5):
				way.pop_front()
				if way.is_empty():
					var perch: Dictionary = _perch(sp, positions[first], minute)
					var spot: Vector3 = perch["spot"]
					if spot.x != INF:
						g["spot"] = spot
						g["ground"] = perch["ground"]
					else:
						# Nothing to sit on (parakeets or egrets over open ground): fly on.
						var on: Vector3 = positions[first] + Vector3(_rng.randf_range(-60.0, 60.0), 0.0, _rng.randf_range(-60.0, 60.0))
						way.append(Vector3(on.x, _rng.randf_range(14.0, 28.0), on.z))
		var all_down: bool = true
		for n: int in count:
			var i: int = first + n
			var p: Vector3 = positions[i]
			var amp: float = 0.0
			var folded: float = 0.0
			var pitch: float = 0.0
			var bank: float = 0.0
			if g["state"] == State.SOAR:
				# Kites: wide slow circles on the thermals, the centre drifting with the wind.
				var c: Vector3 = g["spot"]
				var r: float = 22.0 + 10.0 * sin(_clock * 0.05 + float(i))
				var turn: float = 1.0 if i % 2 == 0 else -1.0
				var a: float = float(g["t"]) + turn * _clock * speed / 27.0
				var next: Vector3 = c + Vector3(cos(a) * r, 3.0 * sin(_clock * 0.13 + float(i)), sin(a) * r)
				_yaws[i] = atan2(-sin(a) * turn, cos(a) * turn)
				p = next
				bank = -0.38 * turn
				# Mostly stretched wings; now and then two or three slow beats.
				amp = float(tr["amp"]) if fposmod(_clock * 0.17 + float(i) * 0.37, 1.0) > float(tr["glide"]) else 0.0
			elif _landed[i] == 1:
				folded = 1.0
				pitch = -0.3 # sitting up, tail down
				_timers[i] -= delta
				if _timers[i] <= 0.0:
					# Look about; on the ground, walk a step or two and peck.
					_timers[i] = _rng.randf_range(0.4, 2.6)
					_yaws[i] += _rng.randf_range(-1.2, 1.2)
					if g["ground"]:
						var walk: Vector3 = p + Vector3(sin(_yaws[i]), 0.0, cos(_yaws[i])) * _rng.randf_range(0.15, 0.6)
						if walk.distance_to(g["spot"]) < 4.0:
							_targets[i] = _ground(walk.x, walk.z) + Vector3(0.0, p.y - SignalBus.surface_height(p.x, p.z, 0.08), 0.0)
				p = p.move_toward(_targets[i], 0.6 * delta)
				if g["ground"] and fposmod(_clock * 1.6 + float(i) * 0.61, 1.0) < 0.3:
					pitch = 0.75 # head down, pecking
			else:
				all_down = false
				var way: Array = g["way"]
				var landing: bool = way.is_empty()
				var aim: Vector3 = _seat(g, n) if landing else (way[0] as Vector3) + _offset(sp, n)
				var to: Vector3 = aim - p
				var dist: float = to.length()
				var v: float = speed
				if landing:
					v = clampf(dist * 1.3, 2.0, speed)
				var want: float = atan2(to.x, to.z)
				var turn: float = wrapf(want - _yaws[i], -PI, PI)
				var rate: float = 6.0 if landing and dist < 8.0 else 2.6
				_yaws[i] += clampf(turn, -rate * delta, rate * delta)
				bank = clampf(-turn * 0.6, -0.6, 0.6)
				# Flap-and-glide: crows and pigeons rest their wings in short spells.
				var gliding: bool = fposmod(_clock * 0.6 + float(i) * 0.29, 1.0) < float(tr["glide"]) and not landing
				amp = 0.08 if gliding else float(tr["amp"])
				var flat: float = Vector2(to.x, to.z).length()
				var vy: float = clampf(to.y / maxf(flat / maxf(v, 0.1), 0.25), -v * 0.6, v * 0.5)
				pitch = -atan2(vy, v)
				p += Vector3(sin(_yaws[i]) * v * delta, vy * delta, cos(_yaws[i]) * v * delta)
				if sp == Species.MYNA or sp == Species.PARAKEET:
					p.y += sin(_clock * 7.0 + float(i)) * 0.6 * delta # bouncing flight
				if landing and dist < maxf(0.5, v * delta * 1.5):
					p = aim
					_targets[i] = aim
					_landed[i] = 1
				elif landing and dist < 4.0:
					p = p.move_toward(aim, 2.5 * delta)
			positions[i] = p
			var basis: Basis = Basis.from_euler(Vector3(pitch, _yaws[i], bank))
			var size: float = tr["size"]
			customs[i] = Color(amp, float(tr["hz"]), float(i) * 1.9, folded)
			multimesh.set_instance_transform(i, Transform3D(basis.scaled_local(Vector3(size, size, size * float(tr["long"]))), p))
			multimesh.set_instance_custom_data(i, customs[i])
		if g["state"] == State.FLY and (g["way"] as Array).is_empty() and all_down:
			g["state"] = State.SIT
			# Kept sitting a while; the beach flocks feed for longer.
			g["t"] = _rng.randf_range(8.0, 30.0) * (2.0 if g["ground"] else 1.0)
