class_name AlwarpetKit
extends SathyamKit
## Alwarpet flyover (flyovers.json "alwarpet") on TTK Road: a one-way deck with pale green girders,
## a yellow rail, tiled ramp walls, flared pillars over painted shafts, orange barriers below and
## the buildings along both sides in street order. All names and art are our own.

const MINT: Color = Color(0.72, 0.84, 0.58)
const CLAY: Color = Color(0.55, 0.25, 0.16)
const CREAM_WHITE: Color = Color(0.9, 0.89, 0.84)
const ORANGE: Color = Color(0.92, 0.52, 0.08)
const WOOD: Color = Color(0.46, 0.24, 0.13)
const METAL: Color = Color(0.34, 0.36, 0.38)
const TILES: Array[Color] = [Color(0.13, 0.34, 0.66), Color(0.2, 0.55, 0.3), Color(0.9, 0.76, 0.18)]
## Mark kind to sign cell (tools/art/make_alwarpet_art.py).
const BOARDS_AT: Dictionary = {"jewel": 16, "homestore": 17, "autoshow": 19, "silver": 21, "hospital": 22,
	"woodgate": 24, "acflats": 25, "bunk": 26}
const BANNERS: int = 27 ## cells 27-30: the road-safety banners on the barriers

func begin() -> void:
	super.begin()
	prefix = "Alwarpet"
	sheet = "res://assets/textures/alwarpet_signs.png"
	oneway = true

## The ramp wall: a band of blue, green and yellow triangle tiles under a concrete coping.
func _ramp_wall(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, run: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	_quad(_trim, oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob + curb, oa + curb, CREAM_WHITE.darkened(0.2))
	var out: Vector3 = la * 0.02
	for i: int in int(seg / 0.8) + 1:
		var t0: float = (i * 0.8 + fposmod(-run, 0.8)) / maxf(seg, 0.01)
		var t1: float = t0 + 0.8 / maxf(seg, 0.01)
		if t1 > 1.0:
			continue
		var p: Vector3 = oa.lerp(ob, t0) + out
		var q: Vector3 = oa.lerp(ob, t1) + out
		var tall: float = minf(1.3, minf(p.y, q.y))
		if tall < 0.15:
			continue
		var n: int = int((run + i * 0.8) / 0.8)
		var pb: Vector3 = Vector3(p.x, 0.0, p.z)
		var qb: Vector3 = Vector3(q.x, 0.0, q.z)
		var up: Vector3 = Vector3.UP * tall
		for v: Vector3 in [pb, qb, pb + up]:
			_trim.set_color(TILES[n % 3])
			_trim.add_vertex(v)
		for v: Vector3 in [qb, qb + up, pb + up]:
			_trim.set_color(TILES[(n + 1) % 3])
			_trim.add_vertex(v)

## The pale green girders: a deep facia, a second girder set in under it and the drain pipe.
func _span(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, lb: Vector3, half: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var drop: Vector3 = Vector3.UP * 0.6
	var deep: Vector3 = Vector3.UP * 1.35
	_quad(_trim, oa - drop, ob - drop, ob + curb, oa + curb, MINT)
	var ma: Vector3 = a + la * (half * 0.62)
	var mb: Vector3 = b + lb * (half * 0.62)
	_quad(_trim, ma - deep, mb - deep, ob - drop, oa - drop, MINT.darkened(0.14))
	_quad(_trim, ma - deep, mb - deep, b - deep, a - deep, MINT.darkened(0.3))
	_beam(a + la * (half - 0.1) - Vector3.UP * 0.8, b + lb * (half - 0.1) - Vector3.UP * 0.8, 0.09, MINT.darkened(0.22))

## A painted terracotta shaft with a white creeper, flaring into a white fluted head.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var neck: float = maxf(top - 2.2, 0.5)
	var lip: float = maxf(top - 1.15, neck + 0.2)
	var sides: int = 16
	for i: int in sides:
		var a: Vector3 = Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
		var b: Vector3 = Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
		var clay: Color = CLAY if i % 2 == 0 else CLAY.lightened(0.16)
		var white: Color = CREAM_WHITE if i % 2 == 0 else CREAM_WHITE.darkened(0.13)
		_quad(_trim, base + a * 0.7, base + b * 0.7, base + b * 0.7 + Vector3.UP * neck, base + a * 0.7 + Vector3.UP * neck, clay)
		_quad(_trim, base + a * 0.7 + Vector3.UP * neck, base + b * 0.7 + Vector3.UP * neck,
			base + b * 1.65 + Vector3.UP * lip, base + a * 1.65 + Vector3.UP * lip, white)
		_quad(_trim, base + a * 1.65 + Vector3.UP * lip, base + b * 1.65 + Vector3.UP * lip,
			base + b * 1.65 + Vector3.UP * (lip + 0.5), base + a * 1.65 + Vector3.UP * (lip + 0.5), clay)
	# The creeper: a stem with leaves in pairs, on two sides.
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	for way: Vector3 in [fwd, -fwd]:
		var across: Vector3 = Vector3(-way.z, 0.0, way.x)
		var foot: Vector3 = base + way * 0.73 + Vector3.UP * (neck * 0.25)
		_beam(foot, foot + Vector3.UP * (neck * 0.65), 0.02, CREAM_WHITE)
		for i: int in 5:
			var from: Vector3 = foot + Vector3.UP * (neck * 0.13 * i)
			_beam(from, from + across * (0.25 if i % 2 == 0 else -0.25) + Vector3.UP * 0.2, 0.025, CREAM_WHITE)
	_box(_trim, base, left * (half * 0.8), fwd * 0.8, lip + 0.5, top, MINT.darkened(0.1))

func _board_of(kind: String, c: Vector3, right: Vector3, out: Vector3, w: float, y: float, off: float) -> void:
	_board(c + out * off + Vector3.UP * y, right * minf(w * 0.4, 5.6), minf(w * 0.1, 1.4), int(BOARDS_AT[kind]))

func _painted(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float, floors: int, paint: Color) -> void:
	_body(c, right, out, w, d, h, paint)
	_windows(c, right, out, w, floors, 3.2, 0.3)

func _slab(c: Vector3, right: Vector3, out: Vector3, w: float, y: float, reach: float, col: Color) -> void:
	_box(_trim, c + out * reach, right * (w * 0.5), out * reach, y, y + 0.22, col)

func _wall(c: Vector3, right: Vector3, out: Vector3, w: float, h: float, paint: Color, cap: Color) -> void:
	_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, h, paint)
	for i: int in int(w / 4.0) + 1:
		_box(_trim, c + right * (i * 4.0 - w * 0.5) - out * 0.2, right * 0.2, out * 0.3, 0.0, h + 0.3, cap)

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"jewel":
			_painted(c, right, out, w, d, 14.0, 3, CREAM_WHITE)
			_glazing(c, right * (w * 0.4), out, 0.3, 3.4, 1, PANE)
			_slab(c, right, out, w, 3.5, 0.6, METAL)
			_board_of(kind, c, right, out, w, 4.9, 0.5)
		"shophouse":
			_painted(c, right, out, w, d, 9.5, 2, Color(0.76, 0.68, 0.58))
			_slab(c, right, out, w, 3.3, 0.7, Color(0.5, 0.28, 0.2))
			for i: int in 3:
				_board(c + right * (w * 0.3 * (i - 1)) + out * 0.4 + Vector3.UP * 4.2, right * (w * 0.13), 0.8, i * 5)
		"oldwall":
			# A long weather-stained wall with dark damp patches along its top.
			_wall(c, right, out, w, 2.8, Color(0.62, 0.62, 0.58), Color(0.5, 0.5, 0.46))
			for i: int in int(w / 2.0):
				_box(_trim, c + right * (i * 2.0 - w * 0.5 + 1.0) + out * 0.03, right * (0.3 + 0.25 * (i % 3)), out * 0.02,
					2.8 - 0.4 * ((i * 7) % 4), 2.8, Color(0.3, 0.32, 0.28), false)
		"bunk":
			_painted(c - out * 5.0, right, out, w * 0.5, d - 5.0, 4.0, 1, CREAM_WHITE)
			for x: float in [-0.35, 0.35]:
				_box(_trim, c + right * (w * x) - out * 1.4, right * 0.18, out * 0.18, 0.0, 4.6, METAL)
				_box(_trim, c + right * (w * x * 0.6) - out * 1.4, right * 0.35, out * 0.25, 0.0, 1.5, Color(0.1, 0.45, 0.3))
			_box(_trim, c - out * 1.6, right * (w * 0.48), out * 2.0, 4.6, 5.3, Color(0.16, 0.36, 0.66))
			_board_of(kind, c, right, out, w, 4.95, 0.45)
		"autoshow":
			# The dark car showroom with its glass floors and the tall fitness hoarding above.
			_painted(c, right, out, w, d, 17.0, 1, Color(0.14, 0.15, 0.17))
			for f: int in 3:
				_glazing(c - right * (w * 0.14), right * (w * 0.32), out, 0.4 + f * 4.2, 3.4 + f * 4.2, 1, Color(0.16, 0.3, 0.4))
			_board_of(kind, c - right * (w * 0.14), right, out, w * 0.7, 12.9, 0.5)
			var tall: Vector3 = c + right * (w * 0.33) + out * 0.5
			_box(_trim, tall - out * 0.3, right * (w * 0.16), out * 0.25, 9.0, 21.0, Color(0.1, 0.1, 0.11))
			for i: int in 3:
				_board(tall + Vector3.UP * (12.0 + i * 3.2), right * (w * 0.15), 1.2, 20)
		"homestore":
			_painted(c - out * 4.0, right, out, w, d - 4.0, 18.0, 5, Color(0.84, 0.83, 0.8))
			_glazing(c - out * 4.0, right * (w * 0.46), out, 0.3, 3.4, 1, PANE)
			_board_of(kind, c - out * 4.0, right, out, w, 4.4, 0.4)
			# The hospital's tall poster and the black spear-topped fence.
			_box(_trim, c - right * (w * 0.3), right * 0.12, out * 0.12, 0.0, 3.4, METAL)
			_board(c - right * (w * 0.3) + out * 0.16 + Vector3.UP * 4.6, right * 2.6, 1.2, 18)
			_box(_trim, c, right * (w * 0.5), out * 0.05, 1.5, 1.62, Color(0.5, 0.12, 0.1), false)
			for i: int in int(w / 0.6) + 1:
				var at: Vector3 = c + right * (i * 0.6 - w * 0.5)
				_box(_trim, at, right * 0.025, out * 0.025, 0.0, 2.1, Color(0.07, 0.07, 0.08), false)
		"blueblock":
			_painted(c, right, out, w, d, 12.0, 3, Color(0.44, 0.6, 0.76))
			_slab(c, right, out, w, 3.4, 0.6, Color(0.62, 0.14, 0.12))
			for i: int in 2:
				_board(c + right * (w * (0.24 if i == 0 else -0.24)) + out * 0.5 + Vector3.UP * 4.3, right * (w * 0.2), 0.9, 3 + i * 4)
		"louvre":
			# The white office block with upright sun fins, cars parked in its open ground floor.
			_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), 3.8, 24.0, CREAM_WHITE)
			_box(_trim, c - out * (d * 0.85), right * (w * 0.5), out * (d * 0.12), 0.0, 3.8, METAL)
			for i: int in 5:
				_prism8(c + right * (w * (i / 4.0 - 0.5) * 0.92) - out * 0.5, 0.35, 0.0, 3.8, CREAM_WHITE)
			for f: int in 6:
				var y: float = 4.6 + f * 3.2
				_glazing(c, right * (w * 0.47), out, y, y + 2.0, 1, Color(0.2, 0.34, 0.42))
				_slab(c, right, out, w, y + 2.3, 0.45, CREAM_WHITE)
			for i: int in int(w / 1.4):
				_box(_trim, c + right * (i * 1.4 - w * 0.5 + 0.7) + out * 0.5, right * 0.08, out * 0.2, 4.4, 23.4, CREAM_WHITE, false)
		"silver":
			# The stone-clad jeweller's with wide display windows.
			var stone: Color = Color(0.6, 0.52, 0.42)
			_body(c, right, out, w, d, 8.0, stone)
			for i: int in 9:
				_box(_trim, c + out * 0.05, right * (w * 0.5), out * 0.04, 3.7 + i * 0.46, 3.76 + i * 0.46, stone.darkened(0.25), false)
			_glazing(c - right * (w * 0.14), right * (w * 0.3), out, 0.5, 3.1, 1, PANE)
			_glazing(c + right * (w * 0.35), right * (w * 0.09), out, 0.2, 3.1, 1, Color(0.35, 0.2, 0.1))
			_slab(c, right, out, w, 3.3, 0.5, WOOD)
			_board_of(kind, c, right, out, w, 5.4, 0.25)
		"glassblue":
			_painted(c, right, out, w, d, 19.0, 1, CREAM_WHITE)
			for f: int in 4:
				_glazing(c, right * (w * 0.44), out, 4.0 + f * 3.6, 6.8 + f * 3.6, 1, Color(0.12, 0.3, 0.55))
				_slab(c, right, out, w, 7.1 + f * 3.6, 0.3, Color(0.7, 0.16, 0.14))
		"acflats":
			# The white flats block with its air-conditioner boxes, and shops below.
			_painted(c, right, out, w, d, 24.0, 6, CREAM_WHITE)
			for f: int in 6:
				for i: int in int(w / 4.0):
					if (i + f) % 2 == 0:
						_box(_trim, c + right * (i * 4.0 - w * 0.5 + 3.0) + out * 0.25, right * 0.45, out * 0.22,
							4.4 + f * 3.2, 5.0 + f * 3.2, Color(0.72, 0.73, 0.75))
			_board_of(kind, c, right, out, w, 4.0, 0.4)
		"sheets":
			# Tall grey corrugated sheets around a building site.
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 5.0 + 1.6 * int(i % 7 < 3),
					METAL.darkened(0.07 * (i % 2)), false)
			_painted(c - out * 3.0, right, out, w * 0.7, d - 3.0, 10.0, 3, Color(0.55, 0.52, 0.46))
		"woodgate":
			# The tall residences behind their wooden-slat entrance arch.
			var back: Vector3 = c - out * 7.0
			_painted(back, right, out, w * 0.8, d - 7.0, 46.0, 13, CREAM_WHITE)
			for x: float in [-0.28, 0.0, 0.28]:
				_box(_trim, back + right * (w * x) + out * 0.25, right * 0.9, out * 0.25, 7.0, 46.5, WOOD)
			for f: int in 13:
				_slab(back, right, out, w * 0.8, 3.6 + f * 3.2, 0.5, CREAM_WHITE.darkened(0.12))
			for x: float in [-6.0, 6.0]:
				for i: int in 5:
					_box(_trim, c + right * (x + i * 0.4 - 0.8), right * 0.09, out * 0.3, 0.0, 5.4, WOOD)
			_box(_trim, c, right * 7.0, out * 0.35, 5.4, 7.4, WOOD)
			for i: int in 28:
				_box(_trim, c + right * (i * 0.5 - 6.75) + out * 0.37, right * 0.08, out * 0.04, 5.4, 7.4, WOOD.darkened(0.3), false)
			_board(c + out * 0.45 + Vector3.UP * 6.4, right * 3.6, 0.65, int(BOARDS_AT[kind]))
			for side: float in [-1.0, 1.0]:
				_wall(c + right * (side * (w * 0.5 - 4.0)), right, out, 8.0, 2.4, CREAM_WHITE, WOOD)
		"hospital":
			# The white hospital block with its grey front, emergency porch and long poster wall.
			_painted(c - out * 2.0, right, out, w, d - 2.0, 22.0, 5, CREAM_WHITE)
			_box(_trim, c - out * 1.8 + right * (w * 0.22), right * (w * 0.26), out * 0.3, 7.0, 15.0, Color(0.56, 0.58, 0.6))
			_board(c + out * -1.4 + right * (w * 0.22) + Vector3.UP * 11.0, right * (w * 0.2), 2.0, 22)
			_board(c - out * 1.6 + Vector3.UP * 20.6, right * (w * 0.4), 1.4, int(BOARDS_AT[kind]))
			_slab(c - out * 2.0, right, out, w * 0.6, 3.4, 1.0, METAL)
			_board(c - out * 0.0 - right * (w * 0.15) + Vector3.UP * 4.2, right * 3.6, 0.7, 23)
			_wall(c, right * 0.55, out, w * 0.55, 1.1, CREAM_WHITE, METAL)
			for i: int in 3:
				_board(c + right * (i * 4.6 - w * 0.25) + out * 0.08 + Vector3.UP * 1.9, right * 2.2, 0.75, 22 + i % 2)
		"longwall":
			_wall(c, right, out, w, 4.6, Color(0.6, 0.61, 0.62), CREAM_WHITE)
			_box(_trim, c - out * 0.2, right * (w * 0.5), out * 0.28, 2.6, 4.9, CREAM_WHITE)
		"gardenwall":
			_wall(c, right, out, w, 2.6, Color(0.8, 0.77, 0.7), Color(0.5, 0.46, 0.4))
			for i: int in int(w / 5.0):
				var at: Vector3 = c + right * (i * 5.0 - w * 0.5 + 2.5) - out * 2.5
				_prism8(at, 0.22, 0.0, 3.6, Color(0.34, 0.25, 0.17))
				_pyramid(at + Vector3.UP * 3.0, right * 2.4, out * 2.0, 3.6, Color(0.2, 0.4, 0.17))
	faces.append_array(_front_faces(c, right, out, w, d))

## The orange traffic barriers, a road-safety banner on every other one.
func finish(info: Dictionary) -> void:
	var rows: Array = info.get("barriers", []) as Array
	for i: int in rows.size():
		var r: Array = rows[i]
		var at: Vector3 = Vector3(float(r[0]), 0.0, float(r[1]))
		var along: Vector3 = Vector3(float(r[2]), 0.0, float(r[3]))
		var face: Vector3 = Vector3(-along.z, 0.0, along.x) # towards the west road
		if face.x > 0.0:
			face = -face
		for y: float in [0.45, 1.35]:
			_beam(at - along * 1.15 + Vector3.UP * y, at + along * 1.15 + Vector3.UP * y, 0.05, ORANGE)
		for x: float in [-1.15, 0.0, 1.15]:
			_box(_trim, at + along * x, along * 0.04, face * 0.04, 0.0, 1.45, ORANGE, false)
		if i % 2 == 0:
			var right: Vector3 = Vector3(face.z, 0.0, -face.x)
			_board(at + face * 0.09 + Vector3.UP * 0.9, right * 1.0, 0.4, BANNERS + (i / 2) % 4)
	super.finish(info)
