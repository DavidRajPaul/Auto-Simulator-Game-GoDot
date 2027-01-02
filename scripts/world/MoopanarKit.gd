class_name MoopanarKit
extends SathyamKit
## G. K. Moopanar flyover (flyovers.json "moopanar") from Turnbulls Road to Cenotaph Road: a solid
## sage parapet with white slants, painted outer walls, coloured fretwork on the ramps, pink and
## yellow girders over the Chamiers Road junction, flower-painted pillars, a planted strip below
## and the buildings along both sides. All names and art are our own.

const SAGE: Color = Color(0.5, 0.66, 0.52)
const ROSE: Color = Color(0.8, 0.24, 0.38)
const LEMON: Color = Color(0.86, 0.84, 0.2)
const MILK: Color = Color(0.9, 0.9, 0.86)
const SKY_BLUE: Color = Color(0.14, 0.5, 0.72)
const PITCH: Color = Color(0.1, 0.1, 0.11)
const LEAF: Color = Color(0.2, 0.44, 0.18)
const FRET: Array[Color] = [Color(0.68, 0.24, 0.2), Color(0.8, 0.68, 0.22), Color(0.3, 0.56, 0.34), Color(0.2, 0.36, 0.62)]
const WALL_H: float = 1.0
const ART_M: float = 10.0 ## One repeat of moopanar_mural.png.
const JUNCTION_Z: Vector2 = Vector2(2075.0, 2235.0) ## Pink girders over Chamiers Road.
const WAVES_Z: float = 2255.0 ## South of here the wall is painted with waves.
## Mark kind to sign cell (tools/art/make_moopanar_art.py).
const SIGN: Dictionary = {"archshow": 16, "carshow": 17, "kitchen": 18, "bank": 19, "meeting": 20, "cafe": 21,
	"arena": 22, "prashanth": 23, "tower": 30}

func begin() -> void:
	super.begin()
	prefix = "Moopanar"
	sheet = "res://assets/textures/moopanar_signs.png"

func edge(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, run: float, seg: float, solid_below: float) -> void:
	var up: Vector3 = Vector3.UP * WALL_H
	var ia: Vector3 = a + la * half
	var ib: Vector3 = b + lb * half
	var oa: Vector3 = a + la * (half + 0.3)
	var ob: Vector3 = b + lb * (half + 0.3)
	_quad(_trim, ia + up, ib + up, ib, ia, SAGE)
	_quad(_trim, ia + up, ib + up, ob + up, oa + up, SAGE.darkened(0.2))
	# The white slanted blocks on the inner face.
	var along: float = 1.6 - fposmod(run, 1.6)
	while along + 0.7 <= seg:
		var p: Vector3 = ia.lerp(ib, along / seg) - la * 0.012
		var q: Vector3 = ia.lerp(ib, (along + 0.6) / seg) - lb * 0.012
		var lean: Vector3 = (b - a).normalized() * 0.18
		_quad(_trim, p + lean + Vector3.UP * 0.55, q + lean + Vector3.UP * 0.55, q + Vector3.UP * 0.08, p + Vector3.UP * 0.08, MILK)
		along += 1.6
	# The painted outer face.
	var top: float = 0.0 if (a.z + b.z) * 0.5 < WAVES_Z else 1.0 / 3.0
	var da: Vector3 = Vector3.UP * minf(0.3, a.y)
	var db: Vector3 = Vector3.UP * minf(0.3, b.y)
	var out: Vector3 = la * 0.015
	_painted_quad([oa + up + out, ob + up + out, ob - db + out, oa - da + out], run / ART_M, (run + seg) / ART_M, top, top + 1.0 / 3.0)
	faces.append_array(PackedVector3Array([ia, ib, ib + up, ia, ib + up, ia + up]))
	if minf(a.y, b.y) < solid_below:
		_ramp_wall(a, b, oa, ob, la, run, seg)
		faces.append_array(PackedVector3Array([oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob, oa - Vector3.UP * a.y, ob, oa]))
		return
	_span(a, b, oa, ob, la, lb, half, seg)

## Corners top-left, top-right, bottom-right, bottom-left, from one band of the painting sheet.
func _painted_quad(p: Array, u0: float, u1: float, v0: float, v1: float) -> void:
	var uv: Array[Vector2] = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_mural.set_color(Color.WHITE)
		_mural.set_uv(uv[k])
		_mural.add_vertex(p[k])

## The ramp's wall: coloured fretwork panels, a new colour every three metres.
func _ramp_wall(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, run: float, seg: float) -> void:
	var low: Vector3 = Vector3.UP * 0.3
	if maxf(a.y, b.y) <= 0.3:
		return
	var col: Color = FRET[int(run / 3.0) % FRET.size()]
	_quad(_trim, oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob - low, oa - low, col)
	var fwd: Vector3 = (b - a).normalized()
	for i: int in int(seg / 0.5):
		var p: Vector3 = oa.lerp(ob, (i + 0.5) * 0.5 / seg) + la * 0.04
		if p.y > 0.6:
			_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.07, la * 0.03, 0.15, p.y - 0.4, col.darkened(0.25), false)

## The girders: rose with a lemon facia over the junction, sage elsewhere.
func _span(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, lb: Vector3, half: float, seg: float) -> void:
	var junction: bool = (a.z + b.z) * 0.5 > JUNCTION_Z.x and (a.z + b.z) * 0.5 < JUNCTION_Z.y
	var facia: Color = LEMON if junction else SAGE
	var girder: Color = ROSE if junction else SAGE.darkened(0.18)
	var drop: Vector3 = Vector3.UP * 0.3
	var mid: Vector3 = Vector3.UP * 0.85
	var deep: Vector3 = Vector3.UP * 1.35
	_quad(_trim, oa - mid, ob - mid, ob - drop, oa - drop, facia)
	var ma: Vector3 = a + la * (half * 0.6)
	var mb: Vector3 = b + lb * (half * 0.6)
	_quad(_trim, ma - deep, mb - deep, ob - mid, oa - mid, girder)
	_quad(_trim, ma - deep, mb - deep, b - deep, a - deep, girder.darkened(0.25))
	_beam(a + la * (half + 0.2) - mid, b + lb * (half + 0.2) - mid, 0.08, girder.darkened(0.1))

## A pillar painted with flowers, flaring into a wide head, on a green and white ring.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var neck: float = maxf(top - 1.9, 0.6)
	var sides: int = 12
	for i: int in sides:
		var a: Vector3 = Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
		var b: Vector3 = Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
		var ring: Color = LEAF if i % 2 == 0 else MILK
		_quad(_trim, base + a * 1.05, base + b * 1.05, base + b * 1.05 + Vector3.UP * 0.4, base + a * 1.05 + Vector3.UP * 0.4, ring)
		_painted_quad([base + a * 0.72 + Vector3.UP * neck, base + b * 0.72 + Vector3.UP * neck,
			base + b * 0.72 + Vector3.UP * 0.4, base + a * 0.72 + Vector3.UP * 0.4],
			float(i) / sides, float(i + 1) / sides, 2.0 / 3.0, 1.0)
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var head: Color = PITCH if base.z > JUNCTION_Z.x and base.z < JUNCTION_Z.y else SKY_BLUE
	var low: Vector3 = base + Vector3.UP * neck
	var high: Vector3 = base + Vector3.UP * (top - 0.35)
	var thin: Vector3 = left * 0.75
	var wide: Vector3 = left * (half * 0.8)
	var deep: Vector3 = fwd * 0.65
	for face: float in [-1.0, 1.0]:
		_quad(_trim, low - thin + deep * face, low + thin + deep * face, high + wide + deep * face, high - wide + deep * face, head)
		_quad(_trim, low + thin * face - deep, low + thin * face + deep, high + wide * face + deep, high + wide * face - deep, head.darkened(0.25))
	_box(_trim, base, wide, deep, top - 0.35, top, head.lightened(0.1))

func finish(info: Dictionary) -> void:
	# The planted strip and its railing down the middle, under the high deck.
	var line: Array = info.get("median", []) as Array
	for i: int in range(1, line.size()):
		var a: Vector3 = Vector3(float(line[i - 1][0]), 0.0, float(line[i - 1][1]))
		var b: Vector3 = Vector3(float(line[i][0]), 0.0, float(line[i][1]))
		if a.distance_to(b) > 12.0:
			continue # the gap at the junction
		var fwd: Vector3 = (b - a).normalized()
		var across: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		for way: float in [-1.4, 1.4]:
			var off: Vector3 = across * way
			for y: float in [0.45, 0.95]:
				_beam(a + off + Vector3.UP * y, b + off + Vector3.UP * y, 0.04, Color(0.55, 0.57, 0.6))
			_box(_trim, a + off, fwd * 0.05, across * 0.05, 0.0, 1.05, Color(0.5, 0.52, 0.55), false)
		var bush: Vector3 = a.lerp(b, 0.5)
		var r: float = 0.55 + 0.2 * (i % 3)
		var tall: float = 0.5 + 0.18 * (i % 4)
		# Three clumps of leaves, each narrower at the top, so the bush reads as round.
		for k: int in 3:
			var clump: Vector3 = bush + fwd * (r * 0.8 * (k - 1)) + across * (0.15 * (k % 2))
			var h: float = tall * (1.0 if k == 1 else 0.7)
			var leaf: Color = LEAF.darkened(0.08 * ((i + k) % 3))
			_prism8(clump, r * 0.5, 0.0, h * 0.5, leaf.darkened(0.15))
			_prism8(clump, r * 0.62, h * 0.4, h, leaf)
			_prism8(clump, r * 0.4, h, h + 0.22, leaf.lightened(0.1))
			_prism8(clump, r * 0.18, h + 0.22, h + 0.34, leaf.lightened(0.16))
	var kiosk: Array = info.get("kiosk", []) as Array
	if kiosk.size() == 2:
		var at: Vector3 = Vector3(float(kiosk[0]), 0.0, float(kiosk[1]))
		var x: Vector3 = Vector3.RIGHT
		var z: Vector3 = Vector3.BACK
		_box(_trim, at, x * 0.75, z * 0.75, 0.0, 2.4, Color(0.55, 0.62, 0.52))
		_box(_trim, at, x * 0.9, z * 0.9, 2.4, 2.6, SAGE.darkened(0.3))
		for way: float in [-1.0, 1.0]:
			_board(at + z * (way * 0.78) + Vector3.UP * 1.9, x * (-way * 0.72), 0.36, 29)
	var pillar: Array = info.get("pillar", []) as Array
	if pillar.size() == 4:
		# The city's stone marker at the north foot: a dark slab with its lit blue oval board.
		var at: Vector3 = Vector3(float(pillar[0]), 0.0, float(pillar[1]))
		var fwd: Vector3 = Vector3(float(pillar[2]), 0.0, float(pillar[3])).normalized()
		var across: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		_box(_trim, at, fwd * 0.9, across * 0.15, 0.0, 1.3, PITCH)
		_box(_trim, at, fwd * 0.45, across * 0.13, 1.3, 4.3, Color(0.15, 0.15, 0.16))
		for way: float in [-1.0, 1.0]:
			var face: Vector3 = across * way
			var right: Vector3 = Vector3(face.z, 0.0, -face.x)
			_board(at + face * 0.17 + Vector3.UP * 3.2, right * 0.85, 0.5, 27)
			_board(at + face * 0.17 + Vector3.UP * 0.55, right * 0.88, 0.45, 28)
	super.finish(info)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_texture = load("res://assets/textures/moopanar_mural.png") as Texture2D
	paint.roughness = 0.85
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("MoopanarMural", _mural, paint)

func _storeys(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, floors: int, paint: Color, trim: Color) -> void:
	var h: float = 3.6 + floors * 3.1
	_body(c, right, out, w, d, h, paint)
	_windows(c, right, out, w, floors, 3.1, 0.3)
	for f: int in floors:
		_box(_trim, c + out * 0.35, right * (w * 0.5), out * 0.35, 3.6 + f * 3.1, 3.8 + f * 3.1, trim)
	_box(_trim, c + out * 0.15, right * (w * 0.5), out * 0.25, h, h + 0.8, trim)

func _name_board(kind: String, c: Vector3, right: Vector3, out: Vector3, w: float, y: float, off: float) -> void:
	_board(c + out * off + Vector3.UP * y, right * minf(w * 0.4, 5.4), minf(w * 0.1, 1.3), int(SIGN[kind]))

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"sheets":
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 4.2,
					MILK.darkened(0.1 + 0.1 * (i % 2)), false)
		"archshow":
			_body(c, right, out, w, d, 12.0, MILK)
			var bays: int = maxi(3, int(w / 5.0))
			for i: int in bays:
				var at: Vector3 = c + right * (w / bays * (i + 0.5) - w * 0.5) + out * 0.06
				var half: Vector3 = right * (w / bays * 0.34)
				_pane(_panes, at, half, 5.6, 8.6)
				for v: Vector3 in [at - half + Vector3.UP * 8.6, at + half + Vector3.UP * 8.6, at + Vector3.UP * 10.2]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
			_box(_trim, c + out * 0.2, right * (w * 0.5), out * 0.2, 10.6, 11.3, ROSE.darkened(0.2))
			_name_board(kind, c, right, out, w, 3.4, 0.45)
		"carshow":
			_body(c, right, out, w, d, 13.0, Color(0.78, 0.8, 0.82))
			_glazing(c, right * (w * 0.46), out, 0.3, 3.5, 1, PANE)
			for f: int in 2:
				_glazing(c + right * (w * 0.22), right * (w * 0.24), out, 5.4 + f * 3.4, 8.0 + f * 3.4, 1, Color(0.16, 0.32, 0.46))
			_name_board(kind, c, right, out, w, 4.2, 0.4)
		"treewall", "grove":
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, 2.6, Color(0.66, 0.65, 0.6))
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.3, 2.6, 2.75, Color(0.45, 0.44, 0.4))
		"kitchen":
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, 3.0, Color(0.7, 0.62, 0.48))
			_box(_trim, c + right * (w * 0.28), right * (w * 0.16), out * 0.06, 0.0, 2.6, Color(0.2, 0.46, 0.34))
			_board(c - right * (w * 0.15) + out * 0.08 + Vector3.UP * 3.1, right * 3.4, 1.5, int(SIGN[kind]))
		"pergola":
			_storeys(c, right, out, w, d, 4, Color(0.8, 0.68, 0.48), Color(0.9, 0.86, 0.74))
			var roof: float = 3.6 + 4 * 3.1 + 2.6
			for x: float in [-0.46, 0.0, 0.46]:
				_box(_trim, c + right * (w * x) - out * 0.4, right * 0.18, out * 0.18, roof - 1.8, roof, Color(0.4, 0.24, 0.14), false)
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6) - out * 1.5, right * 0.1, out * 1.5, roof, roof + 0.18, Color(0.4, 0.24, 0.14))
			for i: int in 14:
				_pyramid(c + right * (w * (i / 13.0 - 0.5) * 0.9) + out * 0.5 + Vector3.UP * (3.7 + 0.25 * (i % 3)),
					right * 0.7, out * 0.5, 0.8, Color(0.68, 0.18, 0.5))
		"whiteflats":
			_storeys(c, right, out, w, d, 4, MILK, Color(0.4, 0.24, 0.18))
			_box(_trim, c + out * 0.2, right * (w * 0.5), out * 0.2, 0.0, 2.8, Color(0.32, 0.28, 0.26))
		"bank":
			_storeys(c - out * 3.0, right, out, w, d - 3.0, 3, MILK, Color(0.7, 0.72, 0.74))
			for i: int in int(w / 0.5):
				_box(_trim, c + right * (i * 0.5 - w * 0.5 + 0.25), right * 0.03, out * 0.03, 0.0, 1.9, Color(0.2, 0.3, 0.6), false)
			_board(c + right * (w * 0.2) + out * 0.1 + Vector3.UP * 3.0, right * 3.6, 1.5, int(SIGN[kind]))
			_name_board(kind, c - out * 3.0, right, out, w, 10.0, 0.5)
			_board(c - right * (w * 0.3) + out * 0.1 + Vector3.UP * 1.6, right * 1.2, 0.6, 26)
		"meeting":
			_body(c, right, out, w, d, 5.0, Color(0.88, 0.7, 0.2))
			for i: int in int(w / 0.9):
				_box(_trim, c + right * (i * 0.9 - w * 0.5 + 0.45) + out * 0.03, right * 0.05, out * 0.03, 0.0, 5.0, Color(0.74, 0.56, 0.14), false)
			_name_board(kind, c, right, out, w, 3.4, 0.4)
		"cafe":
			_storeys(c, right, out, w, d, 5, Color(0.86, 0.8, 0.64), Color(0.76, 0.68, 0.5))
			_box(_trim, c + out * 0.45, right * (w * 0.5), out * 0.45, 3.0, 4.4, Color(0.18, 0.28, 0.24))
			_name_board(kind, c, right, out, w, 3.15, 0.95)
		"arena":
			_storeys(c, right, out, w, d, 3, MILK, Color(0.72, 0.74, 0.76))
			_glazing(c, right * (w * 0.46), out, 0.3, 3.5, 1, Color(0.18, 0.34, 0.5))
			_name_board(kind, c, right, out, w, 4.0, 0.8)
			_box(_trim, c - right * (w * 0.44) + out * 1.2, right * 0.12, out * 0.12, 0.0, 5.0, Color(0.6, 0.62, 0.64))
			_board(c - right * (w * 0.44) + out * 1.34 + Vector3.UP * 5.0, right * 1.1, 1.1, int(SIGN[kind]))
		"towerblock":
			_storeys(c, right, out, w, d, 6, MILK, Color(0.9, 0.74, 0.22))
			var roof: float = 3.6 + 6 * 3.1
			for x: float in [-0.9, 0.9]:
				for z: float in [-0.9, 0.9]:
					var foot: Vector3 = c - out * (d * 0.5) + right * x + out * z
					_beam(foot + Vector3.UP * roof, c - out * (d * 0.5) + Vector3.UP * (roof + 7.0), 0.07, Color(0.55, 0.57, 0.6))
		"prashanth":
			_storeys(c - out * 1.0, right, out, w, d - 1.0, 4, Color(0.88, 0.8, 0.6), Color(0.74, 0.62, 0.44))
			for i: int in int(w * 0.5 / 0.35):
				_box(_trim, c - right * (w * 0.46 - i * 0.35), right * 0.03, out * 0.03, 0.0, 2.2, PITCH, false)
			_board(c - right * (w * 0.26) + out * 0.08 + Vector3.UP * 1.9, right * 1.9, 0.55, int(SIGN[kind]))
			_board(c + right * (w * 0.14) + out * 0.1 + Vector3.UP * 3.0, right * 3.0, 1.2, 24)
			_board(c + right * (w * 0.38) + out * 0.1 + Vector3.UP * 3.0, right * 2.4, 1.0, 25)
		"creamflats":
			_storeys(c, right, out, w, d, 4, Color(0.9, 0.84, 0.66), Color(0.8, 0.72, 0.54))
		"gableflats":
			_storeys(c, right, out, w, d, 4, Color(0.68, 0.6, 0.6), Color(0.86, 0.82, 0.74))
			var eave: float = 3.6 + 4 * 3.1 + 0.8
			for x: float in [-0.28, 0.28]:
				_pyramid(c + right * (w * x) - out * 1.6 + Vector3.UP * eave, right * (w * 0.18), out * 1.7, 2.6, Color(0.86, 0.82, 0.74))
		"tower":
			_body(c, right, out, w, d, 52.0, MILK)
			_windows(c, right, out, w, 15, 3.1, 0.25)
			for x: float in [-0.22, 0.22]:
				_box(_trim, c + right * (w * x) + out * 0.25, right * 1.0, out * 0.25, 4.0, 52.0, Color(0.9, 0.76, 0.3))
			_name_board(kind, c, right, out, w, 3.2, 0.6)
	faces.append_array(_front_faces(c, right, out, w, d))
