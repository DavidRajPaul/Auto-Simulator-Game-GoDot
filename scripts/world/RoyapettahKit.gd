class_name RoyapettahKit
extends SathyamKit
## Royapettah flyover (flyovers.json "royapettah"), the next one east on Peters Road: ochre
## three-rail railing, pale panel walls over dark block on the ramps, a plain girder span on round
## concrete piers, and the buildings along both sides in street order. All names and art are our own.

const OCHRE: Color = Color(0.78, 0.62, 0.34)
const WASH: Color = Color(0.8, 0.8, 0.73)
const GIRDER: Color = Color(0.56, 0.6, 0.52)
const DARK_BLOCK: Color = Color(0.36, 0.35, 0.33)
const BRICK_RED: Color = Color(0.58, 0.21, 0.17)
const TILE: Color = Color(0.64, 0.24, 0.17)
const STEEL_DARK: Color = Color(0.3, 0.31, 0.33)
## Mark kind to sign cell (tools/art/make_royapettah_art.py).
const BOARDS_AT: Dictionary = {"xerox": 16, "college": 17, "ymca": 18, "chambers": 19, "mahal": 20, "hotel": 21,
	"hospital": 22, "fins": 23, "toilet": 24, "fuel": 25, "hardware": 26, "metro": 27}

func begin() -> void:
	super.begin()
	prefix = "Royapettah"
	sheet = "res://assets/textures/royapettah_signs.png"
	rail_color = OCHRE

## Pale recessed panels on top of the ramp, dark block under them.
func _ramp_wall(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, run: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var fwd: Vector3 = (b - a).normalized()
	var ma: Vector3 = Vector3(oa.x, maxf(a.y - 1.3, 0.0), oa.z)
	var mb: Vector3 = Vector3(ob.x, maxf(b.y - 1.3, 0.0), ob.z)
	_quad(_trim, Vector3(oa.x, 0.0, oa.z), Vector3(ob.x, 0.0, ob.z), mb, ma, DARK_BLOCK)
	_quad(_trim, ma, mb, ob + curb, oa + curb, WASH)
	var along: float = fposmod(-run, 1.6)
	while along <= seg:
		var t: float = along / maxf(seg, 0.01)
		var top: Vector3 = oa.lerp(ob, t) + la * 0.02
		var low: float = maxf(top.y - 1.3, 0.0)
		_box(_trim, Vector3(top.x, 0.0, top.z), fwd * 0.04, la * 0.03, low, top.y + 0.2, WASH.darkened(0.22), false)
		along += 1.6

## The open span: a painted deck slab edge over two deep girders, with a pipe along them.
func _span(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, lb: Vector3, half: float, _seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var drop: Vector3 = Vector3.UP * 0.4
	_quad(_trim, oa - drop, ob - drop, ob + curb, oa + curb, WASH)
	for f: float in [0.8, 0.4]:
		var ia: Vector3 = a + la * (half * f)
		var ib: Vector3 = b + lb * (half * f)
		_quad(_trim, ia - drop * 3.0, ib - drop * 3.0, ib - drop, ia - drop, GIRDER.darkened(0.8 - f))
	_quad(_trim, a + la * (half * 0.8) - drop, b + lb * (half * 0.8) - drop, ob - drop, oa - drop, GIRDER.darkened(0.25))
	var low: Vector3 = Vector3.UP * 0.62
	_beam(a + la * (half + 0.1) - low, b + lb * (half + 0.1) - low, 0.05, STEEL_DARK)

## A plain round column under a wide cross head.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var head: float = maxf(top - 1.5, 0.5)
	_prism8(base, 0.75, 0.0, head, GIRDER)
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	_box(_trim, base, left * (half * 0.9), fwd * 0.8, head, top - 0.6, GIRDER.lightened(0.06))

func _board_of(kind: String, c: Vector3, right: Vector3, out: Vector3, w: float, y: float, off: float) -> void:
	_board(c + out * off + Vector3.UP * y, right * minf(w * 0.44, 5.2), minf(w * 0.11, 1.3), int(BOARDS_AT[kind]))

## A plain painted block with its window rows.
func _painted(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float, floors: int, paint: Color) -> void:
	_body(c, right, out, w, d, h, paint)
	_windows(c, right, out, w, floors, 3.2, 0.3)

func _slab(c: Vector3, right: Vector3, out: Vector3, w: float, y: float, reach: float, col: Color) -> void:
	_box(_trim, c + out * reach, right * (w * 0.5), out * reach, y, y + 0.25, col)

## A slim minaret: shaft, balcony ring, small dome.
func _minaret(at: Vector3) -> void:
	_prism8(at, 0.55, 0.0, 19.0, Color(0.9, 0.88, 0.82))
	_prism8(at, 0.95, 15.4, 15.8, Color(0.86, 0.84, 0.78))
	_dome(at + Vector3.UP * 19.0, 0.75, 1.5, Color(0.3, 0.5, 0.42))

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"college":
			var buff: Color = Color(0.85, 0.72, 0.5)
			_painted(c, right, out, w, d, 13.5, 3, buff)
			for f: int in 3:
				_slab(c, right, out, w, 3.6 + f * 3.2, 0.45, Color(0.5, 0.28, 0.2))
			_board_of(kind, c, right, out, w, 12.6, 0.2)
		"grove":
			# A compound wall and gate under the big flowering trees.
			var grey: Color = Color(0.72, 0.68, 0.6)
			_box(_trim, c - out * 0.3, right * (w * 0.5), out * 0.3, 0.0, 2.4, grey)
			for i: int in 9:
				_box(_trim, c + right * (i * 0.36 - 1.44) + out * 0.02, right * 0.04, out * 0.04, 0.0, 2.8, STEEL_DARK, false)
			for side: float in [-1.0, 1.0]:
				_box(_trim, c + right * (side * 2.0), right * 0.3, out * 0.3, 0.0, 3.1, BRICK_RED)
		"ymca":
			_painted(c, right, out, w, d, 7.5, 1, ARCH_WHITE)
			_board_of(kind, c, right, out, w, 5.9, 0.25)
		"chapel":
			var pink: Color = Color(0.86, 0.6, 0.55)
			_painted(c, right, out, w, d, 16.0, 4, pink)
			for i: int in 5:
				_box(_trim, c + right * (w * (i / 4.0 - 0.5) * 0.96) + out * 0.25, right * 0.22, out * 0.25, 3.4, 16.0, ARCH_WHITE)
			var red: Color = Color(0.72, 0.12, 0.1)
			_box(_trim, c - out * 0.4, right * 0.12, out * 0.12, 16.0, 19.2, red)
			_box(_trim, c - out * 0.4, right * 0.75, out * 0.1, 17.8, 18.1, red)
		"metro":
			# The station works: blue sheets, a steel frame and rebar waiting for concrete.
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 2.6,
					SHEET_BLUE.darkened(0.08 * (i % 2)), false)
			var rust: Color = Color(0.5, 0.33, 0.2)
			for i: int in 6:
				var x: float = w * (i / 5.0 - 0.5) * 0.9
				for z: float in [1.6, d * 0.7]:
					_box(_trim, c + right * x - out * z, right * 0.12, out * 0.12, 0.0, 6.4, rust, false)
				_beam(c + right * x - out * 1.6 + Vector3.UP * 6.4, c + right * x - out * (d * 0.7) + Vector3.UP * 6.4, 0.1, rust)
			for y: float in [3.4, 6.4]:
				_beam(c - right * (w * 0.45) - out * 1.6 + Vector3.UP * y, c + right * (w * 0.45) - out * 1.6 + Vector3.UP * y, 0.1, rust)
			var crane: Color = Color(0.94, 0.72, 0.1)
			_box(_trim, c + right * (w * 0.3) - out * 4.0, right * 0.3, out * 0.3, 0.0, 14.0, crane, false)
			_beam(c + right * (w * 0.3) - out * 4.0 + Vector3.UP * 14.0, c - right * (w * 0.4) - out * 4.0 + Vector3.UP * 12.0, 0.16, crane)
			_board_of(kind, c, right, out, w, 1.0, 0.12)
		"towers":
			var pale: Color = Color(0.76, 0.76, 0.73)
			_painted(c, right, out, w, d, 19.0, 4, pale)
			for f: int in 4:
				_slab(c, right, out, w, 6.6 + f * 3.2, 0.3, pale.darkened(0.2))
			for x: float in [-0.22, 0.2]:
				var foot: Vector3 = c + right * (w * x) - out * (d * 0.5)
				for k: Vector3 in [right + out, right - out, -right + out, -right - out]:
					_beam(foot + k * 0.9 + Vector3.UP * 19.0, foot + k * 0.25 + Vector3.UP * 31.0, 0.06, STEEL_DARK)
				for y: float in [22.0, 25.0, 28.0]:
					_box(_trim, foot, right * 0.8, out * 0.8, y, y + 0.08, STEEL_DARK, false)
				_box(_trim, foot, right * 0.55, out * 0.1, 29.4, 30.8, ARCH_WHITE)
		"flats":
			_painted(c, right, out, w, d, 17.0, 4, ARCH_WHITE)
			_box(_trim, c + out * 0.2, right * (w * 0.14), out * 0.2, 3.4, 18.0, Color(0.55, 0.27, 0.18))
			for f: int in 4:
				_slab(c + right * (w * 0.32), right, out, w * 0.34, 3.8 + f * 3.2, 0.5, ARCH_WHITE.darkened(0.08))
		"glass":
			_body(c, right, out, w, d, 17.0, ARCH_WHITE)
			var blue: Color = Color(0.12, 0.34, 0.6)
			for side: float in [-1.0, 1.0]:
				_glazing(c + right * (side * w * 0.33), right * (w * 0.16), out, 4.0, 13.8, 3, blue)
			for f: int in 3:
				_box(_trim, c + out * 0.15, right * (w * 0.15), out * 0.15, 5.6 + f * 3.4, 7.2 + f * 3.4, BRICK_RED)
			# The stepped entrance.
			for i: int in 5:
				_box(_trim, c + out * (1.6 - i * 0.3), right * (w * 0.2), out * 0.15, 0.0, 0.25 + i * 0.25, BRICK_RED, false)
		"greyhouse":
			_painted(c, right, out, w, d, 11.0, 2, Color(0.7, 0.72, 0.74))
			_slab(c, right, out, w, 10.9, 0.5, ARCH_WHITE)
		"tiled":
			_painted(c, right, out, w, d, 6.6, 1, Color(0.84, 0.78, 0.66))
			_pyramid(c - out * (d * 0.5) + Vector3.UP * 6.6, right * (w * 0.55), out * (d * 0.55), 3.0, TILE)
		"bluetop":
			_painted(c, right, out, w, d, 11.5, 2, ARCH_WHITE)
			_box(_trim, c + out * 0.4, right * (w * 0.52), out * 0.4, 11.5, 12.4, Color(0.15, 0.36, 0.72))
			for i: int in int(w / 1.3):
				_box(_trim, c + right * (i * 1.3 - w * 0.5 + 0.65) + out * 0.5, right * 0.45, out * 0.35, 8.9, 9.25,
					Color(0.76, 0.24, 0.4), false)
		"xerox":
			_painted(c, right, out, w, d, 8.0, 1, Color(0.9, 0.74, 0.2))
			_board_of(kind, c, right, out, w, 3.2, 0.6)
		"arched":
			var ochre: Color = Color(0.82, 0.56, 0.3)
			_painted(c, right, out, w, d, 12.5, 2, ochre)
			var bays: int = maxi(3, int(w / 3.0))
			for i: int in bays:
				var at: Vector3 = c + right * (w / bays * (i + 0.5) - w * 0.5) + out * 0.09
				var half: Vector3 = right * (w / bays * 0.32)
				for v: Vector3 in [at - half + Vector3.UP * 9.8, at + half + Vector3.UP * 9.8, at + Vector3.UP * 11.2]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
				_box(_trim, at + right * (w / bays * 0.5), right * 0.18, out * 0.2, 3.4, 12.5, ARCH_WHITE)
			_slab(c, right, out, w, 12.4, 0.45, BRICK_RED)
		"chambers":
			var maroon: Color = Color(0.4, 0.12, 0.16)
			_body(c, right, out, w, d, 15.0, maroon)
			for f: int in 2:
				_box(_trim, c + out * 0.2, right * (w * 0.38), out * 0.2, 4.4 + f * 4.2, 7.8 + f * 4.2, ARCH_WHITE)
				_glazing(c + out * 0.34, right * (w * 0.1), out, 4.9 + f * 4.2, 7.3 + f * 4.2, 1, PANE)
			_board_of(kind, c, right, out, w, 13.4, 0.46)
		"mahal":
			var cream: Color = Color(0.92, 0.85, 0.68)
			_body(c, right, out, w, d, 18.5, cream)
			var blue: Color = Color(0.1, 0.26, 0.55)
			_glazing(c, right * (w * 0.44), out, 4.2, 9.4, 2, blue)
			for side: float in [-1.0, 1.0]:
				_glazing(c + right * (side * w * 0.3), right * (w * 0.11), out, 11.0, 16.8, 2, blue)
			for i: int in 4:
				_box(_trim, c + right * (w * (i / 3.0 - 0.5) * 0.94) + out * 0.3, right * 0.24, out * 0.3, 10.2, 17.8, cream.lightened(0.2))
			for y: float in [10.0, 17.8]:
				_slab(c, right, out, w, y, 0.55, cream.lightened(0.2))
			_board_of(kind, c, right, out, w, 3.4, 1.15)
		"hotel":
			var tan: Color = Color(0.66, 0.55, 0.42)
			_painted(c, right, out, w, d, 19.0, 4, tan)
			_box(_trim, c + right * (w * 0.2) + out * 0.2, right * (w * 0.24), out * 0.2, 9.0, 16.0, Color(0.1, 0.1, 0.12))
			_board_of(kind, c, right, out, w, 17.4, 0.5)
		"fins":
			var stone: Color = Color(0.66, 0.66, 0.62)
			_painted(c, right, out, w, d, 16.0, 4, stone)
			var fins: int = maxi(4, int(w / 2.6))
			for i: int in fins + 1:
				_box(_trim, c + right * (w / fins * i - w * 0.5) + out * 0.35, right * 0.16, out * 0.35, 3.4, 16.8, stone.lightened(0.12))
			_box(_trim, c - right * (w * 0.4) - out * 3.0, right * (w * 0.1), out * 3.0, 0.0, 23.0, stone)
			_board_of(kind, c, right, out, w, 3.3, 0.85)
		"hospital":
			# The red-brick heritage block: white-trimmed arches, tiled roofs, minarets behind.
			_body(c, right, out, w, d, 10.0, BRICK_RED)
			var bays: int = maxi(6, int(w / 3.6))
			for i: int in bays:
				var at: Vector3 = c + right * (w / bays * (i + 0.5) - w * 0.5) + out * 0.08
				var half: Vector3 = right * 0.85
				_pane(_panes, at, half, 5.0, 7.8)
				for v: Vector3 in [at - half + Vector3.UP * 7.8, at + half + Vector3.UP * 7.8, at + Vector3.UP * 8.9]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
				_box(_trim, at + right * (w / bays * 0.5), right * 0.18, out * 0.14, 3.4, 10.0, ARCH_WHITE)
			for y: float in [4.4, 9.8]:
				_slab(c, right, out, w, y, 0.25, ARCH_WHITE)
			for i: int in 3:
				var roof: Vector3 = c + right * (w * 0.33 * (i - 1)) - out * (d * 0.5) + Vector3.UP * 10.0
				_pyramid(roof, right * (w * 0.165), out * (d * 0.55), 3.4, TILE)
			for x: float in [-0.12, 0.16]:
				_minaret(c + right * (w * x) - out * (d + 3.0))
			_board_of(kind, c, right, out, w, 3.2, 0.4)
		"toilet":
			_body(c, right, out, w, d, 4.6, ARCH_WHITE)
			_box(_trim, c + right * (w * 0.28) + out * 0.08, right * (w * 0.2), out * 0.06, 0.5, 3.6, Color(0.3, 0.62, 0.78))
			_box(_trim, c + right * (w * 0.28) + out * 0.16, right * (w * 0.2), out * 0.02, 0.5, 1.6, Color(0.28, 0.5, 0.24))
			_board_of(kind, c, right, out, w * 0.7, 4.2, 0.16)
		"fuel":
			# The gas station: a red canopy on posts, two dispensers, the office behind.
			_body(c - out * (d * 0.7), right, out, w * 0.5, d * 0.3, 4.0, ARCH_WHITE)
			for x: float in [-0.4, 0.4]:
				_box(_trim, c + right * (w * x) - out * 2.4, right * 0.16, out * 0.16, 0.0, 4.6, Color(0.8, 0.8, 0.8), false)
				_box(_trim, c + right * (w * x * 0.5) - out * 2.4, right * 0.35, out * 0.25, 0.0, 1.7, Color(0.16, 0.5, 0.28))
			_box(_trim, c - out * 2.6, right * (w * 0.5), out * 2.6, 4.6, 5.5, Color(0.78, 0.14, 0.1))
			_board_of(kind, c, right, out, w * 0.7, 5.05, 0.06)
		"orange":
			var orange: Color = Color(0.86, 0.46, 0.28)
			_painted(c, right, out, w, d, 14.0, 3, orange)
			_slab(c, right, out, w, 10.2, 0.6, orange.darkened(0.15))
			_slab(c, right, out, w, 13.9, 0.4, orange.darkened(0.15))
		"balcony":
			var cream: Color = Color(0.9, 0.8, 0.52)
			_painted(c, right, out, w, d, 15.0, 3, cream)
			for f: int in 3:
				_box(_trim, c + out * 0.55, right * (w * 0.46), out * 0.55, 3.9 + f * 3.4, 4.7 + f * 3.4, cream.darkened(0.16))
		"lattice":
			var sand: Color = Color(0.88, 0.78, 0.5)
			_body(c, right, out, w, d, 19.0, sand)
			var bays: int = 4
			for i: int in bays:
				var at: Vector3 = c + right * (w / bays * (i + 0.5) - w * 0.5) + out * 0.14
				_pane(_panes, at, right * (w / bays * 0.4), 5.0, 14.6)
				for v: Vector3 in [at - right * (w / bays * 0.4) + Vector3.UP * 14.6, at + right * (w / bays * 0.4) + Vector3.UP * 14.6,
						at + Vector3.UP * 16.4]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
				for k: int in 12:
					_box(_trim, at + out * 0.06, right * (w / bays * 0.4), out * 0.03, 5.4 + k * 0.75, 5.56 + k * 0.75, sand, false)
		"old":
			var stained: Color = Color(0.74, 0.68, 0.5)
			_painted(c, right, out, w, d, 11.5, 2, stained)
			_box(_trim, c + out * 0.1, right * (w * 0.5), out * 0.1, 9.8, 11.5, stained.darkened(0.45))
			_slab(c, right, out, w, 3.5, 0.8, Color(0.18, 0.34, 0.6))
		"hardware":
			_body(c, right, out, w, d, 7.0, Color(0.62, 0.72, 0.64))
			for i: int in int(w / 0.6):
				_box(_trim, c + right * (i * 0.6 - w * 0.5 + 0.3) + out * 0.08, right * 0.14, out * 0.06, 4.4, 9.4,
					SHEET_BLUE.darkened(0.1 * (i % 2)), false)
			_board_of(kind, c, right, out, w * 0.6, 3.5, 0.7)
	faces.append_array(_front_faces(c, right, out, w, d))
