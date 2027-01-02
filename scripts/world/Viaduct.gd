class_name Viaduct
extends Node3D
## The elevated MRTS line through Mylapore and its trains (data/world/viaduct.json, made by
## tools/osm/build_viaduct.py). Built in code: a concrete deck with parapets, T-headed piers, two
## tracks with masts, three stations, and two four-car trains that shuttle on their own track and
## stop at the stations. Scenery only: nothing in the game rides or depends on them.
## Draw calls: one per deck piece in range, plus two per train (end cars and middle cars).

const DATA: String = "res://data/world/viaduct.json"
const DECK_TOP: float = 1.4      # above the soffit
const TRACK_OFFSET: float = 2.1  # each track from the centre line
const PIECE_M: float = 200.0
const VIEW_M: float = 520.0
const CARS: int = 4
const CAR_M: float = 20.0
const GAP_M: float = 0.8
const TOP_SPEED: float = 13.0
const ACCEL: float = 0.8
const DWELL_S: float = 12.0

const CONCRETE: Color = Color(0.70, 0.68, 0.63)
const CONCRETE_DARK: Color = Color(0.55, 0.53, 0.50)
const STEEL: Color = Color(0.24, 0.23, 0.22)
const ROOF: Color = Color(0.62, 0.25, 0.19)
const BODY: Color = Color(0.82, 0.84, 0.86)
const BLUE: Color = Color(0.05, 0.26, 0.62)
const GLASS: Color = Color(0.08, 0.11, 0.15)

var data: Dictionary = {}
var length: float = 0.0
## One per train: {node, s, v, dir, wait, side}. `s` is the middle of the train along the line.
var trains: Array[Dictionary] = []
var _path: PackedVector2Array = PackedVector2Array()
var _at: PackedFloat32Array = PackedFloat32Array()
static var _material: StandardMaterial3D = null

static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.75
	return _material

func _ready() -> void:
	var f: FileAccess = FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		set_physics_process(false)
		return
	data = JSON.parse_string(f.get_as_text()) as Dictionary
	for p: Array in data["path"]:
		var v: Vector2 = Vector2(float(p[0]), float(p[1]))
		_at.append(0.0 if _path.is_empty() else length + _path[_path.size() - 1].distance_to(v))
		length = _at[_at.size() - 1]
		_path.append(v)
	_build_line()
	_build_piers()
	_build_stations()
	var end_car: ArrayMesh = car_mesh(true)
	var middle_car: ArrayMesh = car_mesh(false)
	for i: int in 2:
		var node: Node3D = Node3D.new()
		node.name = "Train_%d" % i
		add_child(node)
		for spec: Array in [["Ends", end_car, 2], ["Middle", middle_car, CARS - 2]]:
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = spec[1] as Mesh
			mm.instance_count = int(spec[2])
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = str(spec[0])
			mmi.multimesh = mm
			mmi.visibility_range_end = VIEW_M
			mmi.visibility_range_end_margin = ViewRange.margin(VIEW_M)
			node.add_child(mmi)
		var half: float = train_length() * 0.5
		trains.append({"node": node, "s": half if i == 0 else length - half, "v": 0.0, "dir": 1 if i == 0 else -1,
			"wait": 2.0 + 9.0 * i, "side": -1.0 if i == 0 else 1.0})
		_place(trains[i])

static func train_length() -> float:
	return CARS * CAR_M + (CARS - 1) * GAP_M

## Point and heading (flat) at `s` metres along the line.
func sample(s: float) -> Array:
	var i: int = clampi(_at.bsearch(clampf(s, 0.0, length)) - 1, 0, _path.size() - 2)
	var a: Vector2 = _path[i]
	var d: Vector2 = (_path[i + 1] - a).normalized()
	var p: Vector2 = a + d * (clampf(s, 0.0, length) - _at[i])
	return [Vector3(p.x, 0.0, p.y), Vector3(d.x, 0.0, d.y)]

func rail_height() -> float:
	return float(data["soffit"]) + DECK_TOP + 0.25

## Where each car of a train stands, front to back (nose towards -Z): each follows the curve.
func car_transforms(t: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var dir: float = float(t["dir"])
	for car: int in CARS:
		var s: float = float(t["s"]) + dir * (train_length() * 0.5 - CAR_M * 0.5 - car * (CAR_M + GAP_M))
		var front: Vector3 = sample(s + dir * CAR_M * 0.4)[0]
		var back: Vector3 = sample(s - dir * CAR_M * 0.4)[0]
		var fwd: Vector3 = (front - back).normalized()
		# Each track stays on its own side of the line, whichever way the train runs.
		var line: Vector3 = sample(s)[1]
		var side: Vector3 = Vector3(line.z, 0.0, -line.x) * float(t["side"])
		out.append(Transform3D(Basis.looking_at(fwd, Vector3.UP), (front + back) * 0.5 + side * TRACK_OFFSET + Vector3.UP * rail_height()))
	return out

func _place(t: Dictionary) -> void:
	var at: Array[Transform3D] = car_transforms(t)
	var node: Node3D = t["node"] as Node3D
	node.position = at[1].origin
	var ends: MultiMesh = (node.get_child(0) as MultiMeshInstance3D).multimesh
	var middle: MultiMesh = (node.get_child(1) as MultiMeshInstance3D).multimesh
	for car: int in CARS:
		var local: Transform3D = Transform3D(at[car].basis, at[car].origin - node.position)
		if car == 0:
			ends.set_instance_transform(0, local)
		elif car == CARS - 1:
			ends.set_instance_transform(1, local * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		else:
			middle.set_instance_transform(car - 1, local)

## Distance to the next place this train must stop: a station ahead, or the end of the line.
func _next_stop(s: float, dir: int) -> float:
	var half: float = train_length() * 0.5
	var best: float = (length - half - s) if dir > 0 else (s - half)
	for st: Dictionary in data["stations"]:
		var at: float = clampf(float(st["s"]), half, length - half)
		var ahead: float = (at - s) * dir
		if ahead > 0.01 and ahead < best:
			best = ahead
	return best

func _physics_process(delta: float) -> void:
	for t: Dictionary in trains:
		step(t, delta)

func step(t: Dictionary, delta: float) -> void:
	if float(t["wait"]) > 0.0:
		t["wait"] = float(t["wait"]) - delta
		return
	var left: float = _next_stop(float(t["s"]), int(t["dir"]))
	var v: float = minf(minf(float(t["v"]) + ACCEL * delta, TOP_SPEED), sqrt(maxf(2.0 * ACCEL * left, 0.0)) + 0.4)
	var move: float = minf(v * delta, left)
	t["s"] = float(t["s"]) + move * int(t["dir"])
	t["v"] = v
	if left - move <= 0.05:
		t["s"] = float(t["s"]) + (left - move) * int(t["dir"]) # pull up exactly on the mark
		t["v"] = 0.0
		t["wait"] = DWELL_S
		var half: float = train_length() * 0.5
		if (int(t["dir"]) > 0 and float(t["s"]) >= length - half - 0.5) or (int(t["dir"]) < 0 and float(t["s"]) <= half + 0.5):
			t["dir"] = -int(t["dir"])
	_place(t)

# --- Building --------------------------------------------------------------------------------

func _finish(st: SurfaceTool, at: Vector3, label: String) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = label
	mi.mesh = MeshKit.finish(st, material())
	mi.position = at
	mi.visibility_range_end = VIEW_M
	mi.visibility_range_end_margin = ViewRange.margin(VIEW_M)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A box lying along the line: `x` across (left is +), `y` up, centred between `a` and `b`.
static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, x: float, y: float, w: float, h: float, colour: Color) -> void:
	var d: Vector3 = b - a
	var basis: Basis = Basis.looking_at(d.normalized(), Vector3.UP)
	MeshKit.box(st, (a + b) * 0.5 - basis.x * x + Vector3.UP * y, Vector3(w, h, d.length() + 0.15), colour, basis)

## Deck, parapets and both tracks, in PIECE_M pieces so only the near ones are drawn.
func _build_line() -> void:
	var soffit: float = float(data["soffit"])
	var half: float = float(data["half_w"])
	var s: float = 0.0
	var piece: int = 0
	while s < length - 0.1:
		var end: float = minf(s + PIECE_M, length)
		var origin: Vector3 = sample((s + end) * 0.5)[0]
		var st: SurfaceTool = MeshKit.begin()
		var u: float = s
		var bay: int = 0
		while u < end - 0.1:
			var v: float = minf(u + 6.0, end)
			var a: Vector3 = sample(u)[0] - origin
			var b: Vector3 = sample(v)[0] - origin
			_beam(st, a, b, 0.0, soffit + 0.45, half * 1.3, 0.9, CONCRETE_DARK) # box girder
			_beam(st, a, b, 0.0, soffit + 1.15, half * 2.0, 0.5, CONCRETE)      # slab
			for side: float in [-1.0, 1.0]:
				_beam(st, a, b, side * (half - 0.12), soffit + DECK_TOP + 0.55, 0.24, 1.1, CONCRETE)
				for rail: float in [-0.84, 0.84]: # broad gauge, 1.676 m
					_beam(st, a, b, side * TRACK_OFFSET + rail, soffit + DECK_TOP + 0.17, 0.08, 0.16, STEEL)
				_beam(st, a, b, side * TRACK_OFFSET, soffit + DECK_TOP + 0.05, 2.5, 0.1, CONCRETE_DARK)
				_beam(st, a, b, side * TRACK_OFFSET, soffit + DECK_TOP + 6.0, 0.03, 0.03, STEEL) # 25 kV wire
			if bay % 5 == 0: # overhead masts and their cross arm
				_beam(st, a, a.lerp(b, 0.04), 0.0, soffit + DECK_TOP + 3.1, 0.2, 6.2, STEEL)
				_beam(st, a, a.lerp(b, 0.03), 0.0, soffit + DECK_TOP + 6.2, TRACK_OFFSET * 2.2, 0.1, STEEL)
			u = v
			bay += 1
		_finish(st, origin, "Deck_%02d" % piece)
		s = end
		piece += 1

## One column and hammerhead per pier, merged by deck piece, with a solid body the auto can hit.
func _build_piers() -> void:
	var soffit: float = float(data["soffit"])
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "PierBodies"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = 0.95
	shape.height = soffit
	var piers: Array = data["piers"]
	for from: int in range(0, piers.size(), 8):
		var st: SurfaceTool = MeshKit.begin()
		var origin: Vector3 = Vector3(float(piers[from][0]), 0.0, float(piers[from][1]))
		for p: Array in piers.slice(from, from + 8):
			var at: Vector3 = Vector3(float(p[0]), 0.0, float(p[1])) - origin
			var basis: Basis = Basis(Vector3.UP, float(p[2]))
			# An eight-sided column (two boxes turned 45 degrees), a flared cap and the crosshead.
			for turn: float in [0.0, PI * 0.25]:
				MeshKit.box(st, at + Vector3(0.0, (soffit - 1.6) * 0.5, 0.0), Vector3(1.5, soffit - 1.6, 1.5), CONCRETE, basis.rotated(Vector3.UP, turn))
			MeshKit.box(st, at + Vector3(0.0, soffit - 1.25, 0.0), Vector3(3.2, 0.7, 1.7), CONCRETE, basis)
			MeshKit.box(st, at + Vector3(0.0, soffit - 0.45, 0.0), Vector3(6.0, 0.9, 1.9), CONCRETE_DARK, basis)
			var c: CollisionShape3D = CollisionShape3D.new()
			c.shape = shape
			c.position = at + origin + Vector3(0.0, soffit * 0.5, 0.0)
			body.add_child(c)
		_finish(st, origin, "Piers_%02d" % (from / 8))

## Side platforms under a pitched roof, open sides on columns, and a name board on both faces.
func _build_stations() -> void:
	var soffit: float = float(data["soffit"])
	var out: float = float(data["station_half_w"])
	var long: float = float(data["station_len"])
	for st_data: Dictionary in data["stations"]:
		var mid: float = clampf(float(st_data["s"]), long * 0.5, length - long * 0.5)
		var origin: Vector3 = sample(mid)[0]
		var st: SurfaceTool = MeshKit.begin()
		var u: float = mid - long * 0.5
		var bay: int = 0
		while u < mid + long * 0.5 - 0.1:
			var v: float = minf(u + 10.0, mid + long * 0.5)
			var a: Vector3 = sample(u)[0] - origin
			var b: Vector3 = sample(v)[0] - origin
			var floor_y: float = soffit + DECK_TOP + 1.15
			for side: float in [-1.0, 1.0]:
				_beam(st, a, b, side * (out - 2.2), soffit + 1.15, 4.4, 0.5, CONCRETE)        # wider slab
				_beam(st, a, b, side * (out - 2.2), floor_y - 0.15, 4.0, 0.3, CONCRETE_DARK)  # platform
				_beam(st, a, b, side * (out - 0.15), floor_y + 0.55, 0.3, 1.1, CONCRETE)      # outer wall
				_beam(st, a, a.lerp(b, 0.05), side * (out - 0.35), floor_y + 2.6, 0.35, 5.2, CONCRETE)
				var basis: Basis = Basis.looking_at((b - a).normalized(), Vector3.UP)
				MeshKit.box(st, (a + b) * 0.5 - basis.x * (side * out * 0.5) + Vector3.UP * (floor_y + 5.6),
					Vector3(out + 0.5, 0.22, a.distance_to(b) + 0.15), ROOF, basis * Basis(Vector3.BACK, side * 0.16))
			u = v
			bay += 1
		_finish(st, origin, "Station_%s" % str(st_data["name"]).to_pascal_case())
		var here: Array = sample(mid)
		var fwd: Vector3 = here[1]
		for side: float in [-1.0, 1.0]:
			var normal: Vector3 = Vector3(fwd.z, 0.0, -fwd.x) * side
			var board: Label3D = Label3D.new()
			board.text = "%s\n%s" % [st_data["tamil"], st_data["name"]]
			board.font_size = 96
			board.pixel_size = 0.011
			board.modulate = Color(1.0, 0.95, 0.7)
			board.outline_modulate = BLUE
			board.outline_size = 28
			board.position = (here[0] as Vector3) + normal * (out + 0.2) + Vector3.UP * (soffit + 1.2)
			board.basis = Basis.looking_at(-normal, Vector3.UP)
			board.visibility_range_end = 220.0
			board.visibility_range_end_margin = ViewRange.margin(220.0)
			add_child(board)

# --- Train -----------------------------------------------------------------------------------

## One Chennai Metro style car, centred on the origin, rail top at y 0: silver body with a blue
## band, dark window strip, sliding doors and bogies. A `cab` car has its nose towards -Z.
static func car_mesh(cab: bool) -> ArrayMesh:
	var st: SurfaceTool = MeshKit.begin()
	var trim: float = 2.0 if cab else 0.0
	var cz: float = trim * 0.5
	var body_len: float = CAR_M - trim
	MeshKit.box(st, Vector3(0, 2.45, cz), Vector3(2.9, 2.7, body_len), BODY)
	MeshKit.box(st, Vector3(0, 3.95, cz), Vector3(2.5, 0.3, body_len - 0.4), BODY.darkened(0.12))
	MeshKit.box(st, Vector3(0, 4.2, cz), Vector3(1.5, 0.22, body_len * 0.5), STEEL.lightened(0.3)) # air conditioning
	MeshKit.box(st, Vector3(0, 2.85, cz), Vector3(2.93, 0.95, body_len - 1.0), GLASS)
	MeshKit.box(st, Vector3(0, 1.85, cz), Vector3(2.94, 0.42, body_len), BLUE)
	MeshKit.box(st, Vector3(0, 3.55, cz), Vector3(2.94, 0.12, body_len), BLUE)
	for door: int in 4:
		var dz: float = cz - body_len * 0.5 + body_len * (door + 0.5) / 4.0
		MeshKit.box(st, Vector3(0, 2.25, dz), Vector3(2.96, 2.25, 1.35), BODY.darkened(0.08))
		MeshKit.box(st, Vector3(0, 2.7, dz), Vector3(2.98, 1.0, 1.05), GLASS)
		MeshKit.box(st, Vector3(0, 2.25, dz), Vector3(2.985, 2.25, 0.04), STEEL)
	MeshKit.box(st, Vector3(0, 0.95, cz), Vector3(2.3, 0.35, body_len - 0.6), STEEL)
	for bogie: float in [-1.0, 1.0]:
		MeshKit.box(st, Vector3(0, 0.5, bogie * (CAR_M * 0.5 - 3.6)), Vector3(2.0, 0.6, 2.8), STEEL.darkened(0.2))
	MeshKit.box(st, Vector3(0, 2.3, CAR_M * 0.5), Vector3(2.3, 2.3, GAP_M), STEEL) # gangway
	if cab:
		# The nose steps in and slopes back: blue face, big dark windscreen, two lamps.
		var tip: float = -CAR_M * 0.5
		MeshKit.box(st, Vector3(0, 1.85, tip + 1.0), Vector3(2.86, 1.5, 2.0), BLUE)
		MeshKit.box(st, Vector3(0, 3.0, tip + 1.45), Vector3(2.8, 1.6, 1.1), BODY)
		MeshKit.box(st, Vector3(0, 2.95, tip + 0.75), Vector3(2.5, 1.5, 0.16), GLASS, Basis(Vector3.RIGHT, 0.45))
		for x: float in [-0.95, 0.95]:
			MeshKit.box(st, Vector3(x, 1.55, tip - 0.02), Vector3(0.4, 0.18, 0.06), Color(1.0, 0.96, 0.8))
	return MeshKit.finish(st, material())
