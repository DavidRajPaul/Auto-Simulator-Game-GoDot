class_name StreetFront
extends Node3D
## The depth of a Chennai street front, built in code in front of the facades round Parthasarathy
## Temple (Dec 31 owner request): step, pillars, name board (invented names,
## tools/art/make_street_front.py), cloth awning, goods, hanging strings, sunshade ledges,
## umbrella stalls at the gates and the bamboo pandal at the east gate. Cloth moves with the wind
## and the auto's wake (shaders/street_cloth.gdshader). Built once at load into CELL_M cells, three
## meshes each (solid, boards, cloth). No colliders: the facade behind stays the wall.

const REGION: Rect2 = Rect2(1740.0, -640.0, 340.0, 180.0)
const CELL_M: float = 70.0
const VISIBLE_M: float = 110.0
## First board and number of boards per trade, in BuildingStyles.SHOPS order (make_street_front.py).
const TRADE_BOARDS: Array[Vector2i] = [Vector2i(0, 2), Vector2i(2, 3), Vector2i(5, 2), Vector2i(7, 2), Vector2i(9, 3), Vector2i(12, 2), Vector2i(14, 2), Vector2i(16, 2), Vector2i(18, 3), Vector2i(21, 2), Vector2i(23, 2), Vector2i(25, 2), Vector2i(27, 5)]
const SIGN_COLS: int = 4
const SIGN_ROWS: int = 8
const DIR: String = "res://assets/textures/street/"
## Real shop names at their map positions (tools/osm/place_real_names.py).
const REAL_PLACES: String = "res://data/world/real_places.json"
const GRANITE: Color = Color(0.52, 0.5, 0.47)
const WOOD: Color = Color(0.4, 0.26, 0.15)
const STEEL: Color = Color(0.3, 0.32, 0.34)
const BAMBOO: Color = Color(0.55, 0.45, 0.25)
const TARP: Array[Color] = [Color(0.2, 0.46, 0.92), Color(0.2, 0.46, 0.92), Color(0.16, 0.62, 0.48), Color(0.82, 0.26, 0.18),
	Color(0.9, 0.76, 0.52), Color(0.66, 0.34, 0.66)]
const GOODS: Array[Color] = [Color(0.95, 0.72, 0.1), Color(0.86, 0.2, 0.16), Color(0.95, 0.45, 0.1), Color(0.2, 0.55, 0.25),
	Color(0.93, 0.92, 0.86), Color(0.2, 0.42, 0.75), Color(0.75, 0.25, 0.55), Color(0.72, 0.6, 0.35)]
## Umbrella stalls seen at the gates: world x, z, yaw of the counter.
const STALLS: Array[Vector3] = [Vector3(1821.4, -560.5, -1.5708), Vector3(1821.2, -543.0, -1.5708),
	Vector3(1954.5, -557.8, 0.0), Vector3(1961.5, -540.5, 3.14159)]
## Bamboo pandal over the east forecourt (poles inside the temple's own cleared plot).
const PANDAL: Rect2 = Rect2(1947.0, -557.6, 13.0, 15.6)
const PANDAL_Y: float = 6.0

var shop_bays: int = 0
var names_used: Dictionary = {}
var _signs: StandardMaterial3D
var _night_wait: float = 0.0
var _service: PackedVector3Array = PackedVector3Array() # where a service cable meets a front
var cables: int = 0
var real_boards: Array[MeshInstance3D] = []
var _real: StandardMaterial3D
var _roads: Array = [] # [a, b, half width] near REGION
var _cells: Dictionary = {} # Vector2i -> [solid, signs, cloth] as SurfaceTool
var _cloth: ShaderMaterial
var _last: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _player: Vector3 = Vector3.ZERO

func _ready() -> void:
	name = "StreetFront"
	_build()
	SignalBus.player_pose_updated.connect(func(p: Vector3, _f: Vector3) -> void: _player = p)

func _process(delta: float) -> void:
	var now: float = _player.distance_to(_last) / maxf(delta, 0.001)
	_last = _player
	_speed = lerpf(_speed, minf(now, 20.0), minf(delta * 3.0, 1.0))
	_cloth.set_shader_parameter("mover_pos", _player)
	_cloth.set_shader_parameter("mover_speed", _speed)
	_night_wait -= delta
	if _night_wait <= 0.0: # boards light up with the facade windows
		_night_wait = 1.0
		var night: float = 1.0 - smoothstep(-0.05, 0.2, Atmosphere.sun_height(GameState.shift_minute))
		_signs.emission_energy_multiplier = 0.6 * night
		_real.emission_energy_multiplier = 0.6 * night
		_cloth.set_shader_parameter("day", 1.0 - night)

static func _hash(n: int) -> int:
	return absi((n * 2654435761) ^ (n >> 7)) & 0x7FFFFFFF

## Free ground between a point and the nearest carriageway edge, metres (negative: on the road).
func clearance(p: Vector2) -> float:
	var best: float = 100.0
	for r: Array in _roads:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, r[0], r[1]).distance_to(p) - float(r[2]))
	return best

func _load_roads() -> void:
	var f: FileAccess = FileAccess.open("res://data/world/road_graph.json", FileAccess.READ)
	for e: Dictionary in (JSON.parse_string(f.get_as_text()) as Dictionary)["edges"]:
		var pts: Array = e["pts"]
		for i: int in range(1, pts.size()):
			var a: Vector2 = Vector2(float(pts[i - 1][0]), float(pts[i - 1][1]))
			var b: Vector2 = Vector2(float(pts[i][0]), float(pts[i][1]))
			if REGION.grow(30.0).has_point(a) or REGION.grow(30.0).has_point(b):
				_roads.append([a, b, float(e["w"]) * 0.5])

func _build() -> void:
	_load_roads()
	var size: float = 250.0
	for i: int in range(floori(REGION.position.x / size), floori(REGION.end.x / size) + 1):
		for j: int in range(floori(REGION.position.y / size), floori(REGION.end.y / size) + 1):
			var f: FileAccess = FileAccess.open("res://data/world/chunks/c_%d_%d.json" % [i, j], FileAccess.READ)
			if f == null:
				continue
			for b: Dictionary in (JSON.parse_string(f.get_as_text()) as Dictionary).get("blds", []):
				_building(b)
	for s: Vector3 in STALLS:
		_stall(Vector3(s.x, 0.0, s.y), s.z)
	_pandal()
	_cables()
	_real_cloth()
	_commit()
	_real_places()

## The same bays the facade builds (WorldChunkStreamer._front_wall), so that every new board and
## awning sits on the shop painted behind it.
func _building(b: Dictionary) -> void:
	var flat: Array = b["p"]
	var pts: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, flat.size(), 2):
		pts.append(Vector2(float(flat[i]), float(flat[i + 1])))
	if pts.size() < 3 or not REGION.has_point(pts[0]) or not b.has("t") or WorldChunkStreamer.heritage_style(b) != "":
		return
	var area2: float = 0.0
	for i: int in pts.size():
		area2 += pts[i - 1].cross(pts[i])
	var h: float = float(b["h"])
	var seed_i: int = absi(int(b.get("s", 0)) * 7919 + int(pts[0].x * 3.0) + int(pts[0].y * 5.0)) & 0x7FFFFFFF
	var walls: Array = b.get("fw", [])
	if walls.is_empty():
		return
	var st: Dictionary = BuildingStyles.style(str(b["t"]), str(b.get("z", "")), h, seed_i, int(walls[0][1]))
	BuildingStyles.named_front(st, b)
	for w: Array in walls:
		var i: int = int(w[0])
		var a: Vector2 = pts[i - 1]
		var c: Vector2 = pts[i]
		var length: float = a.distance_to(c)
		if length < 2.4:
			continue
		var e: Vector2 = (c - a) / length
		var out2: Vector2 = Vector2(e.y, -e.x) * (1.0 if area2 > 0.0 else -1.0)
		var nb: int = maxi(1, int(roundf(length / WorldChunkStreamer.BAY_M)))
		var wall_seed: int = seed_i + i * 131
		var showroom: bool = w == walls[0] and int(st["sign"]) >= 0
		for k: int in nb:
			var mid: Vector2 = a.lerp(c, (float(k) + 0.5) / float(nb))
			var cell: Vector2 = WorldChunkStreamer.ground_cell(st, wall_seed, k, nb)
			# The facade repeats a shop's board on the first floor for some bays.
			var upper: bool = h >= WorldChunkStreamer.FLOOR_M * 2.0 and not showroom \
				and BuildingStyles.h01(wall_seed + k * 7, 56) < 0.45
			_bay(Vector3(mid.x, 0.0, mid.y), Vector3(out2.x, 0.0, out2.y), length / float(nb), h,
				_hash(wall_seed + k * 7 + int(mid.x * 3.0)), BuildingStyles.SHOPS.find(cell), upper)

## trade: index into BuildingStyles.SHOPS, or -1 for a door, shutter or house bay.
func _bay(at: Vector3, out: Vector3, width: float, height: float, seed_i: int, trade: int, upper: bool) -> void:
	var side: Vector3 = Vector3.UP.cross(out) # so that side x up = out
	var half: float = width * 0.5
	var paint: Color = GOODS[seed_i % GOODS.size()].lerp(Color(0.85, 0.8, 0.7), 0.6)
	var f: Array = [at, side, out]
	# Nothing low may stand in the carriageway; "room" is the free ground in front of this bay.
	var room: float = 100.0
	for x: float in [-half, 0.0, half]:
		var q: Vector3 = _w(f, x, 0.0, 0.0)
		room = minf(room, clearance(Vector2(q.x, q.z)))
	if room < 0.45:
		return
	_service.append(_w(f, half * 0.6, minf(height - 0.2, 4.6 + 0.2 * float(seed_i % 5)), 0.05))
	_box(f, Vector3(0.0, 0.09, 0.18), Vector3(width, 0.18, 0.36), GRANITE)
	for x: float in [-half + 0.07, half - 0.07]:
		_box(f, Vector3(x, 1.2, 0.09), Vector3(0.14, 2.4, 0.18), paint)
	# Sunshade ledges over each upper floor's windows.
	var floor_y: float = WorldChunkStreamer.FLOOR_M + 2.55
	while floor_y < minf(height - 0.4, 13.0):
		_box(f, Vector3(0.0, floor_y, 0.24), Vector3(width * 0.86, 0.09, 0.48), paint.darkened(0.08))
		floor_y += WorldChunkStreamer.FLOOR_M
	if trade < 0:
		return
	shop_bays += 1
	var boards: Vector2i = TRADE_BOARDS[trade]
	var board: int = boards.x + (seed_i / 11) % boards.y
	names_used[board] = true
	# The new board covers the generic one painted in the facade cell, proud of the wall.
	var r: Rect2 = BuildingStyles.SHOP_BOARD_UV
	var sw: float = width * r.size.x
	var y0: float = r.position.y * WorldChunkStreamer.FLOOR_M
	var sh: float = r.size.y * WorldChunkStreamer.FLOOR_M
	_box(f, Vector3(0.0, y0 + sh * 0.5, 0.07), Vector3(sw + 0.06, sh + 0.08, 0.14), STEEL)
	_sign(f, sw, y0, sh, 0.155, board)
	if upper:
		_sign(f, width - 0.14, WorldChunkStreamer.FLOOR_M + 0.22, minf(0.98, (width - 0.2) * 0.24), 0.17, board)
	var kind: int = (seed_i / 97) % 4
	if kind != 3:
		var col: Color = TARP[(seed_i / 13) % TARP.size()]
		var reach: float = minf(0.8 + 0.5 * float((seed_i / 7) % 5) / 4.0, room + 0.3)
		var stripe: Color = Color(0.9, 0.88, 0.8) if kind == 2 else col
		_awning(f, width - 0.16, y0 - 0.03, y0 - 0.45, reach, col, stripe, float(seed_i % 100) / 100.0)
	# Goods: a low table or crates hard against the shop, so walkers still pass.
	var x: float = -half + 0.35
	var n2: int = 0
	while room > 0.6 and x < half - 0.35 and n2 < 5:
		var s2: int = _hash(seed_i + n2 * 41)
		var h: float = 0.25 + 0.08 * float(s2 % 4)
		if s2 % 3 == 0:
			_box(f, Vector3(x, 0.18 + h * 0.5, 0.2), Vector3(0.46, h, 0.3), WOOD)
			for m: int in 3:
				_box(f, Vector3(x - 0.14 + 0.14 * m, 0.18 + h + 0.07, 0.22), Vector3(0.12, 0.14, 0.2), GOODS[(s2 / 5 + m) % GOODS.size()])
		x += 0.55
		n2 += 1
	if (seed_i / 29) % 3 == 0: # strings of packets / garlands by the pillars
		for x2: float in [-half + 0.32, half - 0.32]:
			for m: int in 6:
				_flag(f, x2, y0 - 0.5 - 0.22 * m, 0.3, 0.14, 0.18, GOODS[(seed_i + m) % GOODS.size()], float(m) / 6.0)

func _stall(at: Vector3, yaw: float) -> void:
	var out: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var f: Array = [at, Vector3.UP.cross(out), out]
	_box(f, Vector3(0.0, 0.45, 0.0), Vector3(1.5, 0.9, 0.7), Color(0.12, 0.28, 0.5))
	for n: int in 24:
		var s: int = _hash(n + int(at.x))
		_box(f, Vector3(-0.66 + 0.19 * (n % 8), 0.96, -0.24 + 0.24 * (n / 8)), Vector3(0.15, 0.1, 0.17), GOODS[s % GOODS.size()])
	_box(f, Vector3(0.0, 1.55, -0.3), Vector3(0.05, 1.3, 0.05), STEEL)
	var top: Vector3 = at + Vector3(0.0, 2.45, 0.0)
	for k: int in 8:
		var a0: float = TAU * k / 8.0
		var a1: float = TAU * (k + 1) / 8.0
		var p0: Vector3 = at + Vector3(cos(a0) * 1.15, 2.1, sin(a0) * 1.15)
		var p1: Vector3 = at + Vector3(cos(a1) * 1.15, 2.1, sin(a1) * 1.15)
		var col: Color = [Color(0.82, 0.22, 0.2), Color(0.95, 0.75, 0.2), Color(0.15, 0.5, 0.45), Color(0.85, 0.85, 0.8)][k % 4]
		_cloth_tri(top, p0, p1, col, Vector3(0.0, 0.6, 0.6))

func _pandal() -> void:
	var y: float = PANDAL_Y
	var f: Array = [Vector3.ZERO, Vector3.RIGHT, Vector3.BACK]
	for ix: int in 3:
		var x: float = PANDAL.position.x + PANDAL.size.x * ix / 2.0
		for z: float in [PANDAL.position.y, PANDAL.end.y]:
			_box(f, Vector3(x, y * 0.5, z), Vector3(0.14, y, 0.14), BAMBOO)
	for k: int in 11:
		var x: float = PANDAL.position.x + PANDAL.size.x * k / 10.0
		_box(f, Vector3(x, y, PANDAL.get_center().y), Vector3(0.09, 0.09, PANDAL.size.y + 0.6), BAMBOO)
	for k: int in 9:
		var z: float = PANDAL.position.y + PANDAL.size.y * k / 8.0
		_box(f, Vector3(PANDAL.get_center().x, y + 0.09, z), Vector3(PANDAL.size.x + 0.6, 0.09, 0.09), BAMBOO.darkened(0.15))

## The tangle over an old Chennai street: more lines on every EB span (the chunk mesh already
## draws the top two) and service cables from each pole to the fronts around it.
func _cables() -> void:
	var size: float = 250.0
	for i: int in range(floori(REGION.position.x / size), floori(REGION.end.x / size) + 1):
		for j: int in range(floori(REGION.position.y / size), floori(REGION.end.y / size) + 1):
			var f: FileAccess = FileAccess.open("res://data/world/dress/c_%d_%d.json" % [i, j], FileAccess.READ)
			if f == null:
				continue
			var dress: Dictionary = JSON.parse_string(f.get_as_text())
			for w: Array in dress.get("wires", []):
				var a: Vector3 = Vector3(float(w[0]), 0.0, float(w[1]))
				var b: Vector3 = Vector3(float(w[2]), 0.0, float(w[3]))
				if not REGION.has_point(Vector2(a.x, a.z)):
					continue
				var across: Vector3 = Vector3(a.z - b.z, 0.0, b.x - a.x).normalized()
				for k: int in 5:
					var off: Vector3 = across * (float(k % 3) - 1.0) * 0.45 + Vector3(0.0, WorldChunkStreamer.POLE_ARM_Y - 0.25 - 0.28 * k, 0.0)
					_cable(a + off, b + off, 0.3 + 0.13 * float((k * 3) % 5))
			for p: Array in dress.get("poles", []):
				var top: Vector3 = Vector3(float(p[0]), WorldChunkStreamer.POLE_ARM_Y - 0.2, float(p[1]))
				if not REGION.has_point(Vector2(top.x, top.z)):
					continue
				var used: int = 0
				for n: int in _service.size():
					var d: float = Vector2(_service[n].x - top.x, _service[n].z - top.z).length()
					if d > 3.0 and d < 14.0 and _hash(n + int(top.x)) % 3 == 0:
						_cable(top, _service[n], 0.15 + 0.03 * d)
						used += 1
						if used == 7:
							break

func _cable(a: Vector3, b: Vector3, sag: float) -> void:
	cables += 1
	var st: SurfaceTool = _tool((a + b) * 0.5, 0)
	var side: Vector3 = Vector3(a.z - b.z, 0.0, b.x - a.x).normalized()
	var col: Color = Color(0.06, 0.06, 0.06)
	var prev: Vector3 = a
	var uv: Array = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for k: int in range(1, 6):
		var t: float = float(k) / 5.0
		var p: Vector3 = a.lerp(b, t) - Vector3(0.0, sag * 4.0 * t * (1.0 - t), 0.0)
		var up: Vector3 = Vector3(0.0, 0.028, 0.0)
		_quad(st, [prev, p, p + up, prev + up], side, col, uv)
		_quad(st, [prev, p, p + up, prev + up], -side, col, uv)
		prev = p

## Cloth awnings (they move with the wind and the auto) over the named shops away from the temple,
## and the brackets of their side signs.
func _real_cloth() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.open(REAL_PLACES, FileAccess.READ).get_as_text())
	for b: Dictionary in data["boards"]:
		var out: Vector3 = Vector3(sin(float(b["yaw"])), 0.0, cos(float(b["yaw"])))
		var side: Vector3 = Vector3.UP.cross(out)
		if b.has("awning"):
			var a: Array = b["awning"]
			var col: Color = Color(float(a[3][0]), float(a[3][1]), float(a[3][2]))
			_awning([Vector3(float(a[0]), 0.0, float(a[1])), side, out], float(a[2]), 2.85, 2.4, 1.2, col,
				col.lerp(Color(0.92, 0.9, 0.82), 0.7), float(int(b["cell"]) % 10) / 10.0)
		if b.has("blade"):
			var p: Vector3 = Vector3(float(b["blade"][0]), 0.0, float(b["blade"][2]))
			var y: float = float(b["blade"][1])
			for dy: float in [-0.8, 0.8]:
				_box([p, side, out], Vector3(0.0, y + dy, 0.12), Vector3(0.05, 0.05, 0.24), STEEL)

## A sign that sticks out from the wall, readable from both ways along the street.
func _blade(st: SurfaceTool, b: Dictionary, origin: Vector3, out: Vector3) -> void:
	var at: Vector3 = Vector3(float(b["blade"][0]), float(b["blade"][1]), float(b["blade"][2])) - origin + out * 0.65
	var u0: Vector2 = Vector2(float(b["blade_uv"][0]), float(b["blade_uv"][1]))
	var size: Vector2 = Vector2(float(b["blade_uv"][2]), float(b["blade_uv"][3]))
	for n: Vector3 in [Vector3.UP.cross(out), -Vector3.UP.cross(out)]:
		var right: Vector3 = Vector3.UP.cross(n) * 0.45
		var up: Vector3 = Vector3(0.0, 0.95, 0.0)
		var c: Vector3 = at + n * 0.03
		_quad(st, [c - right + up, c + right + up, c + right - up, c - right - up], n, Color.WHITE,
			[u0, u0 + Vector2(size.x, 0), u0 + size, u0 + Vector2(0, size.y)])

## One mesh a board (they are far apart), each drawn only near by.
func _real_places() -> void:
	_real = StandardMaterial3D.new()
	_real.albedo_texture = load(DIR + "real_signs.png")
	_real.emission_enabled = true
	_real.emission_texture = _real.albedo_texture
	_real.emission_energy_multiplier = 0.0
	_real.roughness = 0.5
	var data: Dictionary = JSON.parse_string(FileAccess.open(REAL_PLACES, FileAccess.READ).get_as_text())
	var cell: Vector2 = Vector2(1.0 / float(data["cols"]), 1.0 / float(data["rows"]))
	for b: Dictionary in data["boards"]:
		var w: float = float(b["w"]) * 0.5
		var h: float = float(b["h"]) * 0.5
		var n: int = int(b["cell"])
		var u0: Vector2 = Vector2(n % int(data["cols"]), n / int(data["cols"])) * cell
		var out: Vector3 = Vector3(sin(float(b["yaw"])), 0.0, cos(float(b["yaw"])))
		var f: Array = [Vector3.ZERO, Vector3.UP.cross(out), out]
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var q: Array = [_w(f, -w, h, 0.0), _w(f, w, h, 0.0), _w(f, w, -h, 0.0), _w(f, -w, -h, 0.0)]
		_quad(st, q, out, Color.WHITE, [u0, u0 + Vector2(cell.x, 0), u0 + cell, u0 + Vector2(0, cell.y)])
		if b.has("band"): # in the board's own background colour, over the facade's painted names
			var at: Vector3 = Vector3(float(b["band"][0]) - float(b["x"]), float(b["band"][1]) - float(b["y"]), float(b["band"][2]) - float(b["z"]))
			var bw: float = float(b["band"][3]) * 0.5
			var bh: float = float(b["band"][4]) * 0.5
			var bg: Vector2 = u0 + cell * Vector2(0.004, 0.02)
			_quad(st, [at + _w(f, -bw, bh, 0.0), at + _w(f, bw, bh, 0.0), at + _w(f, bw, -bh, 0.0), at + _w(f, -bw, -bh, 0.0)],
				out, Color.WHITE, [bg, bg, bg, bg])
		if b.has("blade"):
			_blade(st, b, Vector3(float(b["x"]), float(b["y"]), float(b["z"])), out)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _real
		mi.position = Vector3(float(b["x"]), float(b["y"]), float(b["z"]))
		mi.visibility_range_end = VISIBLE_M
		mi.visibility_range_end_margin = ViewRange.margin(VISIBLE_M)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("place", str(b["name"]))
		real_boards.append(mi)
		add_child(mi)

# --- geometry ------------------------------------------------------------------------------------

func _tool(p: Vector3, layer: int) -> SurfaceTool:
	var k: Vector2i = Vector2i(floori(p.x / CELL_M), floori(p.z / CELL_M))
	if not _cells.has(k):
		_cells[k] = [null, null, null]
	if _cells[k][layer] == null:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cells[k][layer] = st
	return _cells[k][layer]

## f = [origin, side, out]; local x along the wall, y up, z out from the wall.
static func _w(f: Array, x: float, y: float, z: float) -> Vector3:
	return (f[0] as Vector3) + (f[1] as Vector3) * x + Vector3(0.0, y, 0.0) + (f[2] as Vector3) * z

## Godot's front faces wind clockwise: order the corners so that the face looks along n.
static func _quad(st: SurfaceTool, q: Array, n: Vector3, col: Color, uv: Array, uv2: Array = []) -> void:
	var order: Array = [0, 1, 2, 0, 2, 3]
	if ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).dot(n) > 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(uv[i])
		if not uv2.is_empty():
			st.set_uv2(uv2[i])
		st.add_vertex(q[i])

func _box(f: Array, c: Vector3, s: Vector3, col: Color) -> void:
	var st: SurfaceTool = _tool(_w(f, c.x, c.y, c.z), 0)
	var h: Vector3 = s * 0.5
	var uv: Array = [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	for axis: int in 3:
		for sign_: float in [-1.0, 1.0]:
			if axis == 1 and sign_ < 0.0 and c.y - h.y < 0.05:
				continue
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var q: Array = []
			for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = c
				p[axis] += h[axis] * sign_
				p[u] += h[u] * k.x
				p[v] += h[v] * k.y
				q.append(_w(f, p.x, p.y, p.z))
			var n: Vector3 = [f[1], Vector3.UP, f[2]][axis] * sign_
			_quad(st, q, n, col, uv)

func _sign(f: Array, w: float, y0: float, h: float, z: float, board: int) -> void:
	var cell: Vector2 = Vector2(1.0 / SIGN_COLS, 1.0 / SIGN_ROWS)
	var u0: Vector2 = Vector2(board % SIGN_COLS, board / SIGN_COLS) * cell
	var q: Array = [_w(f, -w * 0.5, y0 + h, z), _w(f, w * 0.5, y0 + h, z), _w(f, w * 0.5, y0, z), _w(f, -w * 0.5, y0, z)]
	_quad(_tool(q[0], 1), q, f[2], Color.WHITE, [u0, u0 + Vector2(cell.x, 0), u0 + cell, u0 + Vector2(0, cell.y)])

func _awning(f: Array, w: float, y_wall: float, y_out: float, out: float, col: Color, stripe: Color, seed_f: float) -> void:
	var nx: int = maxi(4, int(w / 0.4))
	var nz: int = 4
	var up: Vector3 = (Vector3.UP * out + (f[2] as Vector3) * (y_wall - y_out)).normalized()
	var st: SurfaceTool = _tool(_w(f, 0.0, y_wall, 0.3), 2)
	var point: Callable = func(i: int, j: int) -> Array:
		var x: float = -w * 0.5 + w * i / nx
		var t: float = float(j) / nz
		# The sheet sags between its ties, more towards the free edge.
		var sag: float = 0.07 * t * absf(sin(PI * 2.0 * i / nx * (w / 1.6)))
		var free: float = t * (0.55 + 0.45 * absf(sin(PI * 2.0 * i / nx * (w / 1.6))))
		return [_w(f, x, lerpf(y_wall, y_out, t) - sag, 0.14 + out * t), Vector2(x, t * out), Vector2(free, seed_f)]
	for i: int in nx:
		var c: Color = stripe if i % 2 == 1 else col
		for j: int in nz:
			var v: Array = [point.call(i, j), point.call(i + 1, j), point.call(i + 1, j + 1), point.call(i, j + 1)]
			_quad(st, [v[0][0], v[1][0], v[2][0], v[3][0]], up, c, [v[0][1], v[1][1], v[2][1], v[3][1]], [v[0][2], v[1][2], v[2][2], v[3][2]])
		var a: Array = point.call(i, nz)
		var b: Array = point.call(i + 1, nz)
		var drop: Vector3 = Vector3(0.0, -0.2, 0.0)
		_quad(st, [a[0], b[0], b[0] + drop, a[0] + drop], f[2], c.darkened(0.08),
			[a[1], b[1], b[1] + Vector2(0, 0.2), a[1] + Vector2(0, 0.2)], [a[2], b[2], Vector2(1.0, seed_f), Vector2(1.0, seed_f)])

func _flag(f: Array, x: float, y: float, z: float, w: float, h: float, col: Color, free: float) -> void:
	var q: Array = [_w(f, x - w * 0.5, y, z), _w(f, x + w * 0.5, y, z), _w(f, x + w * 0.5, y - h, z), _w(f, x - w * 0.5, y - h, z)]
	_quad(_tool(q[0], 2), q, f[2], col, [Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)],
		[Vector2(free * 0.4, x), Vector2(free * 0.4, x), Vector2(free * 0.6 + 0.2, x), Vector2(free * 0.6 + 0.2, x)])

func _cloth_tri(a: Vector3, b: Vector3, c: Vector3, col: Color, free: Vector3) -> void:
	var st: SurfaceTool = _tool(a, 2)
	var n: Vector3 = (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	var pts: Array = [a, b, c]
	var order: Array = [0, 1, 2] if (b - a).cross(c - a).dot(n) < 0.0 else [0, 2, 1]
	for i: int in order:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(Vector2((pts[i] as Vector3).x, (pts[i] as Vector3).z))
		st.set_uv2(Vector2(free[i], 0.3))
		st.add_vertex(pts[i])

func _commit() -> void:
	var bump: Texture2D = load(DIR + "surface_normal.png")
	var solid: StandardMaterial3D = StandardMaterial3D.new()
	solid.vertex_color_use_as_albedo = true
	solid.vertex_color_is_srgb = true
	solid.roughness = 0.82
	solid.normal_enabled = true
	solid.normal_texture = bump
	solid.normal_scale = 0.6
	solid.uv1_triplanar = true
	solid.uv1_world_triplanar = true
	solid.uv1_scale = Vector3.ONE * 0.8
	var signs: StandardMaterial3D = StandardMaterial3D.new()
	_signs = signs
	signs.emission_enabled = true
	signs.emission_texture = load(DIR + "shop_signs.png")
	signs.emission_energy_multiplier = 0.0
	signs.albedo_texture = load(DIR + "shop_signs.png")
	signs.roughness = 0.5
	_cloth = ShaderMaterial.new()
	_cloth.shader = load("res://shaders/street_cloth.gdshader")
	_cloth.set_shader_parameter("weave", load(DIR + "cloth_albedo.png"))
	_cloth.set_shader_parameter("bump", load(DIR + "cloth_normal.png"))
	var mats: Array[Material] = [solid, signs, _cloth]
	for k: Vector2i in _cells:
		for layer: int in 3:
			var st: SurfaceTool = _cells[k][layer]
			if st == null:
				continue
			st.generate_tangents()
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = "%s_%d_%d" % [["Solid", "Signs", "Cloth"][layer], k.x, k.y]
			mi.mesh = st.commit()
			mi.material_override = mats[layer]
			mi.visibility_range_end = VISIBLE_M
			mi.visibility_range_end_margin = ViewRange.margin(VISIBLE_M)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
	_cells.clear()
