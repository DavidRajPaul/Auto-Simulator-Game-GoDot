class_name ThiruVikaKit
extends SathyamKit
## Royapettah High Road during the Metro works (flyovers.json "thiruvika"): the south half of the
## Thiru Vi Ka flyover still stands and ends in a broken edge, the north half is gone behind blue
## hoardings with a crawler crane and a piling rig, and the buildings line both sides. None of the
## deck is driven. All names and art are our own.

const DECK_HALF: float = 3.5
const CONCRETE: Color = Color(0.62, 0.62, 0.58)
const SAGE: Color = Color(0.66, 0.76, 0.66)
const CREAM_WHITE: Color = Color(0.9, 0.89, 0.84)
const STRIPE_BLUE: Color = Color(0.3, 0.55, 0.72)
const HAZARD: Color = Color(0.94, 0.72, 0.08)
const METRO_BLUE: Color = Color(0.2, 0.58, 0.82)
const ASPHALT: Color = Color(0.2, 0.2, 0.21)
const EARTH: Color = Color(0.42, 0.3, 0.2)
const CRANE_GREEN: Color = Color(0.1, 0.62, 0.48)
const IRON: Color = Color(0.22, 0.23, 0.25)
const TEAL: Color = Color(0.1, 0.55, 0.47)
## Mark kind to sign cell (tools/art/make_thiruvika_art.py).
const BOARDS_AT: Dictionary = {"hotel": 16, "cornerglass": 17, "glasshosp": 18, "arched": 20, "marine": 21,
	"showroom": 22, "clinic": 23, "institute": 24, "lab": 25}
const EMERGENCY: int = 19
const METRO: int = 26 ## cells 26-27: the hoarding lettering
const DANGER: int = 28 ## cells 28-29: road closed, work in progress
const POSTERS: int = 30 ## cells 30-31: painted notices on the ramp wall

func begin() -> void:
	super.begin()
	prefix = "ThiruVika"
	sheet = "res://assets/textures/thiruvika_signs.png"
	rail_color = Color(0.6, 0.55, 0.4)

## The ramp wall: blue and white slanting stripes under a plain coping.
func _ramp_wall(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, run: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	_quad(_trim, oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob + curb, oa + curb, CREAM_WHITE.darkened(0.14))
	var out: Vector3 = la * 0.02
	var fwd: Vector3 = (b - a).normalized()
	for i: int in int(seg / 0.9):
		var p: Vector3 = oa.lerp(ob, i * 0.9 / seg) + out
		var tall: float = minf(1.2, p.y)
		if tall < 0.15:
			continue
		var foot: Vector3 = Vector3(p.x, 0.0, p.z)
		var lean: Vector3 = fwd * 0.35
		_quad(_trim, foot, foot + fwd * 0.45, foot + fwd * 0.45 + lean + Vector3.UP * tall, foot + lean + Vector3.UP * tall, STRIPE_BLUE)

## The deck edge: sage-green panels, a drain pipe and the deep girder set in under them.
func _span(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, lb: Vector3, half: float, _seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var drop: Vector3 = Vector3.UP * 0.55
	var deep: Vector3 = Vector3.UP * 1.2
	_quad(_trim, oa - drop, ob - drop, ob + curb, oa + curb, SAGE)
	var ma: Vector3 = a + la * (half * 0.6)
	var mb: Vector3 = b + lb * (half * 0.6)
	_quad(_trim, ma - deep, mb - deep, ob - drop, oa - drop, SAGE.darkened(0.16))
	_quad(_trim, ma - deep, mb - deep, b - deep, a - deep, SAGE.darkened(0.32))
	_beam(a + la * (half + 0.1) - Vector3.UP * 0.7, b + lb * (half + 0.1) - Vector3.UP * 0.7, 0.08, SAGE.darkened(0.25))

## A fluted concrete column flaring into its head.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var neck: float = maxf(top - 2.3, 0.4)
	var lip: float = maxf(top - 0.5, neck + 0.2)
	var sides: int = 16
	for i: int in sides:
		var a: Vector3 = Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
		var b: Vector3 = Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
		var tone: Color = CONCRETE if i % 2 == 0 else CONCRETE.darkened(0.14)
		_quad(_trim, base + a * 0.65, base + b * 0.65, base + b * 0.65 + Vector3.UP * neck, base + a * 0.65 + Vector3.UP * neck, tone)
		_quad(_trim, base + a * 0.65 + Vector3.UP * neck, base + b * 0.65 + Vector3.UP * neck,
			base + b * 1.6 + Vector3.UP * lip, base + a * 1.6 + Vector3.UP * lip, tone.lightened(0.06))
	_box(_trim, base, left * half, Vector3(-left.z, 0.0, left.x) * 0.7, lip, top, CONCRETE)

func _board_of(kind: String, c: Vector3, right: Vector3, out: Vector3, w: float, y: float, off: float) -> void:
	_board(c + out * off + Vector3.UP * y, right * minf(w * 0.4, 5.6), minf(w * 0.1, 1.4), int(BOARDS_AT[kind]))

func _painted(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float, floors: int, paint: Color) -> void:
	_body(c, right, out, w, d, h, paint)
	_windows(c, right, out, w, floors, 3.2, 0.3)

func _slab(c: Vector3, right: Vector3, out: Vector3, w: float, y: float, reach: float, col: Color) -> void:
	_box(_trim, c + out * reach, right * (w * 0.5), out * reach, y, y + 0.22, col)

## Floors of blue glass banded in white.
func _curtain(c: Vector3, right: Vector3, out: Vector3, w: float, floors: int) -> void:
	for f: int in floors:
		_glazing(c, right * (w * 0.46), out, 4.0 + f * 3.4, 6.5 + f * 3.4, 1, Color(0.18, 0.34, 0.48))
		_slab(c, right, out, w, 6.8 + f * 3.4, 0.35, CREAM_WHITE)

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"hotel":
			# The tall cream hotel behind its row of palms.
			_painted(c - out * 3.0, right, out, w, d - 3.0, 30.0, 8, Color(0.82, 0.7, 0.54))
			for x: float in [-0.46, 0.0, 0.46]:
				_box(_trim, c - out * 2.8 + right * (w * x), right * 0.8, out * 0.3, 0.0, 32.0, Color(0.66, 0.46, 0.32))
			_board_of(kind, c - out * 3.0, right, out, w, 4.4, 0.4)
			for i: int in int(w / 5.0):
				var at: Vector3 = c + right * (i * 5.0 - w * 0.5 + 2.5) - out * 0.9
				_prism8(at, 0.2, 0.0, 5.5, Color(0.4, 0.3, 0.2))
				_pyramid(at + Vector3.UP * 5.0, right * 1.7, out * 1.7, 1.6, Color(0.2, 0.42, 0.18))
		"house":
			_painted(c, right, out, w, d, 10.5, 2, CREAM_WHITE)
			_slab(c, right, out, w, 3.4, 0.5, CONCRETE)
			for i: int in int(w / 3.5):
				_box(_trim, c + right * (i * 3.5 - w * 0.5 + 2.0) + out * 0.25, right * 0.45, out * 0.22, 6.0, 6.7, Color(0.72, 0.73, 0.75))
		"cornerglass":
			_painted(c, right, out, w, d, 17.0, 1, CREAM_WHITE)
			_curtain(c, right, out, w, 3)
			_board_of(kind, c, right, out, w, 3.9, 0.75)
		"glasshosp":
			# The glass hospital with its emergency porch.
			_painted(c - out * 2.0, right, out, w, d - 2.0, 24.0, 1, CREAM_WHITE)
			_curtain(c - out * 2.0, right, out, w * 0.65, 5)
			_board_of(kind, c - out * 2.0, right, out, w, 22.4, 0.4)
			_slab(c - out * 2.0, right, out, w, 3.4, 1.0, CONCRETE)
			_board(c + out * 0.1 - right * (w * 0.28) + Vector3.UP * 4.7, right * 3.4, 1.0, EMERGENCY)
		"arched":
			# The pink block with round-headed windows behind a corrugated fence.
			var pink: Color = Color(0.82, 0.56, 0.5)
			_painted(c - out * 1.5, right, out, w, d - 1.5, 14.0, 3, pink)
			for i: int in int(w / 3.2):
				var at: Vector3 = c + right * (i * 3.2 - w * 0.5 + 1.8) - out * 1.4
				for v: Vector3 in [at - right * 0.9 + Vector3.UP * 12.6, at + right * 0.9 + Vector3.UP * 12.6, at + Vector3.UP * 13.6]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
			_board_of(kind, c - out * 1.5, right, out, w, 4.6, 0.4)
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 2.6, CONCRETE.darkened(0.08 * (i % 2)), false)
		"sheets":
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 3.6,
					METRO_BLUE.darkened(0.3 + 0.07 * (i % 2)), false)
			_painted(c - out * 3.0, right, out, w * 0.7, d - 3.0, 9.0, 2, Color(0.74, 0.7, 0.6))
		"marine":
			# The white tower with glass stripes and the film-style hoarding on its roof.
			_painted(c, right, out, w, d, 20.0, 1, CREAM_WHITE)
			_curtain(c, right, out, w * 0.5, 4)
			_board_of(kind, c, right, out, w, 3.9, 0.75)
			_box(_trim, c - out * 0.6, right * 0.2, out * 0.2, 20.0, 22.0, IRON)
			_board(c + out * 0.1 + Vector3.UP * 24.5, right * (w * 0.32), 3.0, 0)
		"showroom":
			# Tall glass over a red-edged awning, steps and a black rail up to the shop.
			_painted(c - out * 2.0, right, out, w, d - 2.0, 21.0, 1, Color(0.8, 0.8, 0.78))
			_curtain(c - out * 2.0, right, out, w * 0.9, 4)
			_slab(c - out * 2.0, right, out, w, 3.7, 1.1, Color(0.72, 0.1, 0.1))
			_board_of(kind, c - out * 2.0, right, out, w, 5.0, 2.25)
			for i: int in 3:
				_box(_trim, c - out * (1.7 - i * 0.5), right * (w * 0.5), out * 0.25, 0.0, 0.9 - i * 0.3, CREAM_WHITE.darkened(0.1))
			for i: int in int(w / 1.5) + 1:
				_box(_trim, c + right * (i * 1.5 - w * 0.5) - out * 0.4, right * 0.04, out * 0.04, 0.3, 1.5, IRON, false)
			_box(_trim, c - out * 0.4, right * (w * 0.5), out * 0.05, 1.5, 1.58, IRON, false)
		"clinic":
			_painted(c, right, out, w, d, 12.0, 3, CREAM_WHITE)
			_board_of(kind, c, right, out, w, 3.9, 0.5)
			_box(_trim, c + out * 0.4 + right * (w * 0.3) + Vector3.UP * 0.0, right * 0.9, out * 0.12, 7.4, 9.2, IRON)
			_box(_trim, c + out * 0.54 + right * (w * 0.3), right * 0.75, out * 0.03, 7.55, 9.05, CREAM_WHITE, false)
		"frame":
			# The stained old block with a bare steel hoarding frame across its face.
			_painted(c - out * 1.0, right, out, w, d - 1.0, 16.0, 4, Color(0.66, 0.64, 0.57))
			for i: int in 5:
				var x: float = w * (i / 4.0 - 0.5) * 0.96
				_beam(c + right * x + out * 0.1 + Vector3.UP * 4.0, c + right * x + out * 0.1 + Vector3.UP * 18.0, 0.06, IRON)
			for y: float in [4.0, 9.0, 14.0, 18.0]:
				_beam(c - right * (w * 0.48) + out * 0.1 + Vector3.UP * y, c + right * (w * 0.48) + out * 0.1 + Vector3.UP * y, 0.05, IRON)
			_beam(c - right * (w * 0.48) + out * 0.1 + Vector3.UP * 4.0, c + right * (w * 0.48) + out * 0.1 + Vector3.UP * 14.0, 0.04, IRON)
		"institute":
			# The institution's white compound wall, black gate and board.
			_painted(c - out * 4.0, right, out, w * 0.8, d - 4.0, 11.0, 3, CREAM_WHITE)
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, 3.0, CREAM_WHITE)
			_box(_trim, c - right * (w * 0.28) + out * 0.05, right * 2.0, out * 0.08, 0.0, 2.8, IRON)
			_board_of(kind, c - right * -(w * 0.14), right, out, w * 0.55, 2.0, 0.08)
		"tealfence":
			# The cleared plot: rubble and grass behind a tall teal sheet fence.
			var back: Vector3 = c - out * 9.0
			for i: int in int(w / 1.2):
				_box(_trim, back + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 3.4,
					TEAL.darkened(0.08 * (i % 2)), false)
			_quad(_trim, back - right * (w * 0.5) + Vector3.UP * 0.05, back + right * (w * 0.5) + Vector3.UP * 0.05,
				c + right * (w * 0.5) + Vector3.UP * 0.05, c - right * (w * 0.5) + Vector3.UP * 0.05, EARTH.lightened(0.14))
			for i: int in 22:
				var at: Vector3 = back + right * (w * (fposmod(i * 0.37, 1.0) - 0.5) * 0.92) + out * (1.0 + fposmod(i * 2.7, 7.0))
				_pyramid(at, right * (0.3 + 0.2 * (i % 3)), out * 0.4, 0.25 + 0.12 * (i % 4),
					Color(0.3, 0.42, 0.18) if i % 3 == 0 else CONCRETE.darkened(0.2))
		"lab":
			_painted(c, right, out, w, d, 19.0, 1, Color(0.82, 0.83, 0.84))
			_curtain(c, right, out, w * 0.7, 4)
			_board_of(kind, c, right, out, w, 4.6, 0.5)
			for i: int in int(w / 0.5) + 1:
				_box(_trim, c + right * (i * 0.5 - w * 0.5) + out * 0.5, right * 0.03, out * 0.03, 0.0, 2.2, IRON, false)
	faces.append_array(_front_faces(c, right, out, w, d))

## The standing half, the works north of the junction, then the buildings.
func finish(info: Dictionary) -> void:
	var deck: PackedVector3Array = PackedVector3Array()
	for p: Array in info.get("deck", []) as Array:
		deck.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	if deck.size() > 1:
		_standing(deck)
	var works: PackedVector3Array = PackedVector3Array()
	for p: Array in info.get("works", []) as Array:
		works.append(Vector3(float(p[0]), 0.0, float(p[1])))
	if works.size() > 1:
		_works(works)
	super.finish(info)

func _side_of(pts: PackedVector3Array, k: int) -> Vector3:
	var d: Vector3 = pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
	return Vector3(d.z, 0.0, -d.x).normalized()

func _standing(pts: PackedVector3Array) -> void:
	var run: float = 0.0
	var since: float = 12.0
	var notice: int = 0
	for k: int in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var la: Vector3 = _side_of(pts, k)
		var lb: Vector3 = _side_of(pts, k + 1)
		var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
		var top: Array[Vector3] = [a - la * DECK_HALF, a + la * DECK_HALF, b + lb * DECK_HALF, b - lb * DECK_HALF]
		var up: Vector3 = Vector3.UP * 0.02
		_quad(_trim, top[0] + up, top[1] + up, top[2] + up, top[3] + up, ASPHALT)
		faces.append_array(PackedVector3Array([top[0], top[1], top[2], top[0], top[2], top[3]]))
		edge(a, b, la, lb, DECK_HALF, run, seg, 3.2)
		edge(a, b, -la, -lb, DECK_HALF, run, seg, 3.2)
		# The dirt strip under the deck, over the old lane markings.
		var ga: Vector3 = Vector3(a.x, 0.045, a.z)
		var gb: Vector3 = Vector3(b.x, 0.045, b.z)
		_quad(_trim, ga - la * DECK_HALF, ga + la * DECK_HALF, gb + lb * DECK_HALF, gb - lb * DECK_HALF, EARTH.darkened(0.25))
		since += seg
		if a.y >= 3.2 and since >= 24.0:
			since = 0.0
			flared_pier(a, la, a.y - 1.2, DECK_HALF * 0.6)
			faces.append_array(_post_faces(a, 0.65, a.y - 1.2))
		if a.y > 1.0 and a.y < 3.0 and k % 4 == 0:
			for s: float in [-1.0, 1.0]:
				var out: Vector3 = la * s
				_board(a + out * (DECK_HALF + 0.36) - Vector3.UP * (a.y - 0.65), Vector3(out.z, 0.0, -out.x) * 1.3, 0.5, POSTERS + notice % 2)
				notice += 1
		run += seg
	_broken_end(pts[pts.size() - 1], _side_of(pts, pts.size() - 1), (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized())
	_barricade(pts[0], _side_of(pts, 0), (pts[0] - pts[1]).normalized())

## Where the deck was cut: a ragged face, hanging reinforcement and the rubble below.
func _broken_end(at: Vector3, left: Vector3, ahead: Vector3) -> void:
	var flat: Vector3 = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var low: Vector3 = Vector3.UP * 1.2
	_quad(_trim, at - left * DECK_HALF, at + left * DECK_HALF, at + left * DECK_HALF * 0.6 - low, at - left * DECK_HALF * 0.6 - low,
		CONCRETE.darkened(0.25))
	for i: int in 13:
		var x: float = (i / 12.0 - 0.5) * DECK_HALF * 1.9
		var root: Vector3 = at + left * x - Vector3.UP * (0.15 + 0.07 * (i % 5))
		_box(_trim, Vector3(root.x, 0.0, root.z) + flat * 0.15, left * 0.22, flat * (0.15 + 0.09 * (i % 4)),
			root.y - 0.2, root.y + 0.1, CONCRETE.darkened(0.1 * (i % 3)))
		_beam(root, root + flat * (0.5 + 0.2 * (i % 3)) - Vector3.UP * (0.3 + 0.25 * (i % 4)), 0.015, Color(0.42, 0.2, 0.12))
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	for i: int in 16:
		var p: Vector3 = base + left * ((fposmod(i * 0.41, 1.0) - 0.5) * DECK_HALF * 1.8) + flat * (0.4 + fposmod(i * 1.3, 3.0))
		_pyramid(p, left * (0.3 + 0.18 * (i % 3)), flat * 0.4, 0.3 + 0.16 * (i % 4), CONCRETE.darkened(0.15 + 0.08 * (i % 3)))
	_barricade(base + flat * 4.2, left, flat)

## Red and white blocks across the way in, with the road-closed board facing whoever comes.
func _barricade(at: Vector3, left: Vector3, toward: Vector3) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var flat: Vector3 = Vector3(toward.x, 0.0, toward.z).normalized()
	for i: int in 7:
		_box(_trim, base + left * (i - 3.0), left * 0.46, flat * 0.25, 0.0, 1.0,
			Color(0.8, 0.12, 0.1) if i % 2 == 0 else CREAM_WHITE)
	var right: Vector3 = Vector3(flat.z, 0.0, -flat.x)
	_board(base + flat * 0.3 + Vector3.UP * 1.75, right * 1.9, 0.6, DANGER)
	faces.append_array(PackedVector3Array([base - left * 3.5, base + left * 3.5, base + left * 3.5 + Vector3.UP * 1.4,
		base - left * 3.5, base + left * 3.5 + Vector3.UP * 1.4, base - left * 3.5 + Vector3.UP * 1.4]))

## The station works: hoardings down both sides, dug earth, the crane, the rig and the stores.
func _works(pts: PackedVector3Array) -> void:
	var half: float = 4.3
	var run: float = 0.0
	var n: int = 0
	for k: int in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var la: Vector3 = _side_of(pts, k)
		var lb: Vector3 = _side_of(pts, k + 1)
		var up: Vector3 = Vector3.UP * 0.05
		_quad(_trim, a - la * half + up, a + la * half + up, b + lb * half + up, b - lb * half + up, EARTH)
		for s: float in [-1.0, 1.0]:
			var pa: Vector3 = a + la * (s * half)
			var pb: Vector3 = b + lb * (s * half)
			var high: Vector3 = Vector3.UP * 2.3
			var foot: Vector3 = Vector3.UP * 0.35
			_quad(_trim, pa + foot, pb + foot, pb + high, pa + high, METRO_BLUE)
			_quad(_trim, pa, pb, pb + foot, pa + foot, HAZARD if k % 2 == 0 else IRON)
			_beam(pa, pa + high + Vector3.UP * 0.15, 0.05, CREAM_WHITE)
			faces.append_array(PackedVector3Array([pa, pb, pb + high, pa, pb + high, pa + high]))
			if k % 3 == 1:
				var out: Vector3 = la * s
				_board((pa + pb) * 0.5 + out * 0.07 + Vector3.UP * 1.4, Vector3(out.z, 0.0, -out.x) * 1.7, 0.6, METRO + n % 2)
				n += 1
		run += a.distance_to(b)
	var ends: Array[int] = [0, pts.size() - 1]
	for i: int in ends:
		var ahead: Vector3 = (pts[i] - pts[1 if i == 0 else i - 1]).normalized()
		_barricade(pts[i] + ahead * 0.4, _side_of(pts, i), ahead)
	_crane(_along(pts, run * 0.72), (pts[pts.size() - 1] - pts[0]).normalized())
	_rig(_along(pts, run * 0.34), (pts[pts.size() - 1] - pts[0]).normalized())
	# Stacked steel, pipes and the site cabins.
	var fwd: Vector3 = (pts[pts.size() - 1] - pts[0]).normalized()
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	for spot: float in [0.12, 0.52, 0.9]:
		var at: Vector3 = _along(pts, run * spot)
		_box(_trim, at - left * 1.6, left * 1.1, fwd * 2.6, 0.0, 2.6, CREAM_WHITE.darkened(0.12))
		_box(_trim, at - left * 0.45, left * 0.05, fwd * 2.2, 0.9, 1.9, IRON, false)
		for i: int in 9:
			var p: Vector3 = at + left * (0.8 + (i % 3) * 0.55) + Vector3.UP * (0.3 + int(i / 3.0) * 0.5)
			_beam(p - fwd * 3.0, p + fwd * 3.0, 0.2, Color(0.46, 0.24, 0.14).lightened(0.06 * (i % 3)))

func _along(pts: PackedVector3Array, s: float) -> Vector3:
	for k: int in pts.size() - 1:
		var seg: float = pts[k].distance_to(pts[k + 1])
		if s <= seg:
			return pts[k].lerp(pts[k + 1], s / maxf(seg, 0.01))
		s -= seg
	return pts[pts.size() - 1]

## A crawler crane with a green lattice boom.
func _crane(at: Vector3, fwd: Vector3) -> void:
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	for s: float in [-1.5, 1.5]:
		_box(_trim, at + left * s, left * 0.4, fwd * 2.8, 0.0, 1.0, IRON)
	_box(_trim, at, left * 1.5, fwd * 2.0, 1.0, 2.9, CRANE_GREEN)
	_box(_trim, at - fwd * 2.5, left * 1.5, fwd * 0.6, 1.2, 2.8, IRON)
	_box(_trim, at + fwd * 1.2 + left * 0.9, left * 0.55, fwd * 0.7, 2.9, 4.3, CREAM_WHITE)
	var foot: Vector3 = at + fwd * 1.8 + Vector3.UP * 2.4
	var tip: Vector3 = at + fwd * 11.0 + Vector3.UP * 27.0
	for s: float in [-0.5, 0.5]:
		for lift: float in [0.0, 0.8]:
			_beam(foot + left * s + Vector3.UP * lift, tip + left * (s * 0.4) + Vector3.UP * (lift * 0.4), 0.07, CRANE_GREEN)
	for i: int in 12:
		var p: Vector3 = foot.lerp(tip, i / 12.0)
		var q: Vector3 = foot.lerp(tip, (i + 1) / 12.0)
		var s: float = 0.5 - 0.025 * i
		_beam(p - left * s, q + left * s, 0.035, CRANE_GREEN)
		_beam(p + left * s, p + left * s + Vector3.UP * 0.7, 0.035, CRANE_GREEN)
	_beam(at - fwd * 1.8 + Vector3.UP * 5.5, tip, 0.02, IRON)
	_beam(at - fwd * 1.8 + Vector3.UP * 2.8, at - fwd * 1.8 + Vector3.UP * 5.5, 0.08, CRANE_GREEN)
	_beam(tip, Vector3(tip.x, 6.0, tip.z), 0.015, IRON)
	_box(_trim, Vector3(tip.x, 0.0, tip.z), left * 0.25, fwd * 0.25, 5.3, 6.0, HAZARD)
	faces.append_array(_post_faces(at, 2.4, 3.0))

## The piling rig: a yellow mast, its auger and the cable drums.
func _rig(at: Vector3, fwd: Vector3) -> void:
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	for s: float in [-1.4, 1.4]:
		_box(_trim, at + left * s, left * 0.38, fwd * 2.4, 0.0, 0.95, IRON)
	_box(_trim, at - fwd * 0.6, left * 1.3, fwd * 1.7, 0.95, 2.7, HAZARD)
	var mast: Vector3 = at + fwd * 2.2
	for s: float in [-0.35, 0.35]:
		_box(_trim, mast + left * s, left * 0.12, fwd * 0.2, 0.0, 22.0, HAZARD)
	for i: int in 11:
		_beam(mast - left * 0.35 + Vector3.UP * (2.0 * i), mast + left * 0.35 + Vector3.UP * (2.0 * i + 1.6), 0.05, HAZARD)
	_prism8(mast + fwd * 0.4, 0.32, 0.0, 9.0, Color(0.4, 0.28, 0.18))
	for s: float in [-0.9, 0.9]:
		for i: int in 8:
			var a: float = TAU * i / 8.0
			var b: float = TAU * (i + 1) / 8.0
			var hub: Vector3 = at - fwd * 1.4 + left * s + Vector3.UP * 3.8
			_beam(hub + (fwd * cos(a) + Vector3.UP * sin(a)) * 1.2, hub + (fwd * cos(b) + Vector3.UP * sin(b)) * 1.2, 0.14, HAZARD.darkened(0.2))
	faces.append_array(_post_faces(at, 2.2, 2.8))

## Four upright faces round a solid thing the auto must not drive through.
func _post_faces(at: Vector3, r: float, h: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var ring: Array[Vector3] = [base + Vector3(r, 0, r), base + Vector3(-r, 0, r), base + Vector3(-r, 0, -r), base + Vector3(r, 0, -r)]
	for i: int in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var up: Vector3 = Vector3.UP * h
		out.append_array(PackedVector3Array([a, b, b + up, a, b + up, a + up]))
	return out
