class_name SathyamKit
extends GopathiKit
## Sathyam (Peters Road) flyover (flyovers.json "sathyam"): a slim two-way deck with a yellow
## three-rail railing, ribbed white edge panels, flared copper-clad pier heads, grey block ramp
## walls and the buildings along both sides in street order. All names and art are our own.

const RAIL_YELLOW: Color = Color(0.9, 0.66, 0.16)
const PANEL: Color = Color(0.85, 0.84, 0.8)
const COPPER: Color = Color(0.66, 0.4, 0.2)
const BLOCK: Color = Color(0.56, 0.56, 0.54)
const SHEET_BLUE: Color = Color(0.17, 0.36, 0.7)
const NET_GREEN: Color = Color(0.1, 0.5, 0.36)
const BRICK: Color = Color(0.62, 0.3, 0.2)
const RAIL_H: float = 1.15
const POST_M: float = 2.4
## Mark kind to sign cell (tools/art/make_sathyam_art.py).
const CELLS: Dictionary = {"tyre": 0, "supplements": 1, "travels": 2, "guest": 16, "hq": 17, "bank": 18, "haleem": 19,
	"cafe": 20}

## Node names, sign sheet and colours: RoyapettahKit changes these.
var prefix: String = "Sathyam"
var sheet: String = "res://assets/textures/sathyam_signs.png"
var rail_color: Color = RAIL_YELLOW
var oneway: bool = false ## a single one-way deck: no delineators down the middle
var twin: bool = false ## two one-way decks side by side, each with its own outer edge

## One side of the deck, `la` and `lb` pointing out of it.
func edge(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, run: float, seg: float, solid_below: float) -> void:
	var ia: Vector3 = a + la * half
	var ib: Vector3 = b + lb * half
	var oa: Vector3 = a + la * (half + 0.3)
	var ob: Vector3 = b + lb * (half + 0.3)
	var curb: Vector3 = Vector3.UP * 0.24
	# Black and white kerb, one block to each metre and a half.
	var tone: Color = Color(0.14, 0.14, 0.15) if int(run / 1.5) % 2 == 0 else ARCH_WHITE
	_quad(_trim, ia + curb, ib + curb, ib, ia, tone)
	_quad(_trim, ia + curb, ib + curb, ob + curb, oa + curb, tone)
	for y: float in [0.5, 0.82, RAIL_H]:
		_beam(ia + la * 0.16 + Vector3.UP * y, ib + lb * 0.16 + Vector3.UP * y, 0.045, rail_color)
	var fwd: Vector3 = (b - a).normalized()
	var along: float = POST_M - fposmod(run, POST_M)
	while along <= seg:
		var t: float = along / maxf(seg, 0.01)
		var p: Vector3 = ia.lerp(ib, t) + la * 0.16
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.08, la * 0.08, p.y, p.y + RAIL_H + 0.1, rail_color.darkened(0.08), false)
		along += POST_M
	faces.append_array(PackedVector3Array([ia, ib, ib + Vector3.UP * RAIL_H, ia, ib + Vector3.UP * RAIL_H, ia + Vector3.UP * RAIL_H]))
	if minf(a.y, b.y) < solid_below:
		_ramp_wall(a, b, oa, ob, la, run, seg)
		faces.append_array(PackedVector3Array([oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob, oa - Vector3.UP * a.y, ob, oa]))
		return
	_span(a, b, oa, ob, la, lb, half, seg)

## The ramp's retaining wall, laid in courses of grey block.
func _ramp_wall(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, run: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var fwd: Vector3 = (b - a).normalized()
	_quad(_trim, oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob + curb, oa + curb, BLOCK)
	for i: int in int(seg / 0.8) + 1:
		var t: float = (i * 0.8 + fposmod(-run, 0.8)) / maxf(seg, 0.01)
		if t > 1.0:
			continue
		var p: Vector3 = oa.lerp(ob, t) + la * 0.02
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.012, la * 0.012, 0.0, p.y, BLOCK.darkened(0.35), false)

## Above the parking: the ribbed white edge panels, the drain pipe and the beam's shadow.
func _span(a: Vector3, b: Vector3, oa: Vector3, ob: Vector3, la: Vector3, lb: Vector3, half: float, seg: float) -> void:
	var curb: Vector3 = Vector3.UP * 0.24
	var fwd: Vector3 = (b - a).normalized()
	var drop: Vector3 = Vector3.UP * 0.55
	_quad(_trim, oa - drop, ob - drop, ob + curb, oa + curb, PANEL)
	for i: int in int(seg / 0.5):
		var p: Vector3 = oa.lerp(ob, (i + 0.5) * 0.5 / seg) + la * 0.04
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.05, la * 0.03, p.y - 0.5, p.y + 0.18, PANEL.darkened(0.14), false)
	var low: Vector3 = Vector3.UP * 0.75
	_beam(a + la * (half + 0.15) - low, b + lb * (half + 0.15) - low, 0.07, ARCH_WHITE)
	_quad(_trim, a + la * (half * 0.75) - low * 1.6, b + lb * (half * 0.75) - low * 1.6, ob - drop, oa - drop, PANEL.darkened(0.08))

## A round column opening into a fluted copper-clad bowl under a white cross beam.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var neck: float = maxf(top - 2.6, 0.5)
	var cap: float = top - 0.9
	_prism8(base, 0.62, 0.0, neck, COPPER.darkened(0.35))
	var sides: int = 16
	for i: int in sides:
		var a: Vector3 = Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides))
		var b: Vector3 = Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides))
		var shade: Color = COPPER if i % 2 == 0 else COPPER.darkened(0.22)
		var mid: float = lerpf(neck, cap, 0.6)
		_quad(_trim, base + a * 0.66 + Vector3.UP * neck, base + b * 0.66 + Vector3.UP * neck,
			base + b * 0.95 + Vector3.UP * mid, base + a * 0.95 + Vector3.UP * mid, shade)
		_quad(_trim, base + a * 0.95 + Vector3.UP * mid, base + b * 0.95 + Vector3.UP * mid,
			base + b * 1.6 + Vector3.UP * cap, base + a * 1.6 + Vector3.UP * cap, shade.lightened(0.08))
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	_box(_trim, base, left * half, fwd * 0.75, cap, top, PANEL)
	# The warm uplight on the cladding after dark.
	for k: int in 4:
		var way: Vector3 = (left if k % 2 == 0 else fwd) * (1.0 if k < 2 else -1.0)
		_pane(_lamps, base + way * 0.72, Vector3(-way.z, 0.0, way.x) * 0.12, neck + 0.1, neck + 0.34)

## A curved-arm street light standing off the deck edge, `inward` pointing over the road.
func lamp(base: Vector3, inward: Vector3) -> void:
	var iron: Color = Color(0.55, 0.57, 0.6)
	var last: Vector3 = base + Vector3.UP * 5.2
	_beam(base, last, 0.07, iron)
	for i: int in range(1, 5):
		var t: float = i / 4.0
		var next: Vector3 = base + inward * (1.6 * t) + Vector3.UP * (5.2 + sin(t * PI * 0.5) * 0.8)
		_beam(last, next, 0.04, iron)
		last = next
	var side: Vector3 = Vector3(-inward.z, 0.0, inward.x)
	_box(_trim, Vector3(last.x, 0.0, last.z), inward * 0.3, side * 0.12, last.y - 0.16, last.y, iron, false)
	var x: Vector3 = inward * 0.24
	var z: Vector3 = side * 0.09
	var face: Vector3 = last - Vector3.UP * 0.17
	for v: Vector3 in [face - x - z, face + x - z, face + x + z, face - x - z, face + x + z, face - x + z]:
		_lamps.set_color(PANE)
		_lamps.add_vertex(v)
	# The lit bowl under the head, seen from along the deck.
	for way: Vector3 in [inward, side]:
		_pane(_lamps, last, (Vector3(-way.z, 0.0, way.x)) * 0.22, -0.3, -0.16)

## The buildings, then the gantry at the west foot.
func finish(info: Dictionary) -> void:
	for s: Dictionary in info.get("shops", []) as Array:
		_house(s)
		frontages += 1
	for s: Dictionary in info.get("marks", []) as Array:
		_side(s)
		frontages += 1
	# Asphalt where the service roads were moved out to make room for the ramps.
	for q: Array in info.get("verge", []) as Array:
		var p: Array[Vector3] = []
		for i: int in 4:
			p.append(Vector3(float(q[i * 2]), 0.035, float(q[i * 2 + 1])))
		_quad(_trim, p[0], p[1], p[2], p[3], Color(0.2, 0.2, 0.21))
	for g: Array in info.get("gantry", []) as Array:
		_gantry(Vector3(float(g[0]), 0.0, float(g[1])), Vector3(float(g[2]), 0.0, float(g[3])))
	_plaster = ShaderMaterial.new()
	_plaster.shader = load("res://assets/shaders/bridge_pbr.gdshader") as Shader
	_commit(prefix + "Walls", _trim, _plaster)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.roughness = 0.12
	glass.metallic = 0.5
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit(prefix + "Glass", _panes, glass)
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.albedo_color = Color(0.34, 0.3, 0.24)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.76, 0.45)
	lit.emission_energy_multiplier = 0.0
	lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit(prefix + "Lit", _lamps, lit)
	_lit.append(lit)
	for entry: Array in [[prefix + "Signs", _boards, sheet],
			[prefix + "Hoardings", _hoards, "res://assets/textures/arcot_billboards.png"]]:
		var picture: Texture2D = load(entry[2]) as Texture2D
		_commit(entry[0], entry[1], _material(picture, picture, 0.6, 0.0))

## `at` is the post on the kerb, `across` points over the road; the boards face up the road.
func _gantry(at: Vector3, across: Vector3) -> void:
	var face: Vector3 = Vector3(across.z, 0.0, -across.x)
	if face.x > 0.0:
		face = -face
	_prism8(at, 0.16, 0.0, 6.9, Color(0.6, 0.62, 0.64))
	_beam(at + Vector3.UP * 6.7, at + across * 5.4 + Vector3.UP * 6.7, 0.09, Color(0.5, 0.52, 0.55))
	var right: Vector3 = Vector3(face.z, 0.0, -face.x)
	for i: int in 2:
		var c: Vector3 = at + across * (1.5 + i * 2.5) + face * 0.12 + Vector3.UP * 5.6
		_board(c, right * 1.15, 1.0, 24 + (i if right.dot(across) > 0.0 else 1 - i))
	_board(at + across * 2.75 + face * 0.12 + Vector3.UP * 5.0, right * 2.4, 0.55, 26)

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"tyre":
			_body(c, right, out, w, d, 14.0, Color(0.8, 0.78, 0.72))
			_windows(c, right, out, w, 3, 3.3, 0.2)
			_board(c + out * 0.5 + Vector3.UP * 3.2, right * (w * 0.47), 1.9, 0)
			_board(c + out * 0.45 + Vector3.UP * 8.6, right * (w * 0.4), 1.5, 1)
		"brown":
			_body(c, right, out, w, d, 14.0, Color(0.28, 0.19, 0.2))
			_windows(c, right, out, w, 3, 3.2, 0.3)
			_body(c - out * 2.0, right, out, w * 0.3, 4.0, 21.0, Color(0.85, 0.8, 0.68))
		"travels":
			_body(c, right, out, w, d, 11.0, Color(0.5, 0.66, 0.76))
			_windows(c, right, out, w, 2, 3.3, 0.2)
		"guest":
			_body(c, right, out, w, d, 13.5, Color(0.86, 0.78, 0.66))
			_windows(c, right, out, w, 3, 3.2, 0.3)
			for i: int in 5:
				var at: Vector3 = c + right * (w * (i / 4.0 - 0.5) * 0.92) + out * 0.9
				_prism8(at, 0.28, 0.0, 7.4, ARCH_WHITE)
			_box(_trim, c + out * 0.6, right * (w * 0.5), out * 0.6, 7.4, 7.9, ARCH_WHITE)
			_box(_trim, c + out * 0.2, right * (w * 0.52), out * 0.35, 13.5, 14.1, ARCH_WHITE)
		"apartment":
			_body(c, right, out, w, d, 21.0, ARCH_WHITE)
			_windows(c, right, out, w, 5, 3.2, 0.25)
			var brown: Color = Color(0.36, 0.2, 0.16)
			_box(_trim, c + out * 0.35, right * 0.4, out * 0.35, 3.4, 22.0, brown)
			for f: int in 6:
				for side: float in [-1.0, 1.0]:
					var y: float = 3.8 + f * 3.2
					_box(_trim, c + right * (side * w * 0.27) + out * 0.5, right * (w * 0.2), out * 0.5, y, y + 0.2, brown)
		"wall":
			# The college compound: a long stained wall, its admissions board and big trees.
			var grey: Color = Color(0.68, 0.66, 0.6)
			_box(_trim, c - out * 0.3, right * (w * 0.5), out * 0.3, 0.0, 2.9, grey)
			_box(_trim, c - out * 0.3, right * (w * 0.5), out * 0.36, 2.9, 3.05, grey.darkened(0.3))
			_board(c + out * 0.06 + Vector3.UP * 0.9, right * 3.4, 1.7, 21)
		"hq":
			_body(c, right, out, w, d, 19.0, Color(0.62, 0.6, 0.54))
			for i: int in int(w / 0.7):
				_box(_trim, c + right * (i * 0.7 - w * 0.5 + 0.35) + out * 0.2, right * 0.1, out * 0.2, 4.4, 19.0,
					Color(0.52, 0.5, 0.45), false)
			_glazing(c, right * (w * 0.4), out, 0.3, 3.4, 1, PANE)
			_board(c + out * 0.46 + Vector3.UP * 12.0, right * (w * 0.34), w * 0.17 * 0.5, 17)
		"redband":
			_body(c, right, out, w, d, 16.0, Color(0.84, 0.82, 0.76))
			for f: int in 4:
				_box(_trim, c + out * 0.2, right * (w * 0.5), out * 0.2, 3.6 + f * 3.4, 3.85 + f * 3.4, Color(0.7, 0.18, 0.14))
			for f: int in 3:
				_glazing(c + right * (w * 0.22), right * (w * 0.24), out, 4.3 + f * 3.4, 6.6 + f * 3.4, 1, Color(0.36, 0.22, 0.12))
		"netsite":
			# A building going up behind blue sheets and green net, with its two silos.
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 3.4 + 0.15 * (i % 3),
					SHEET_BLUE.darkened(0.06 * (i % 2)), false)
			for f: int in 3:
				_box(_trim, c - out * (d * 0.6), right * (w * 0.4), out * (d * 0.35), 3.4 + f * 3.2, 3.7 + f * 3.2, BLOCK)
			_quad(_trim, c - out * 1.6 - right * (w * 0.46) + Vector3.UP * 7.4, c - out * 1.6 + right * (w * 0.1) + Vector3.UP * 7.4,
				c - out * 1.6 + right * (w * 0.1) + Vector3.UP * 3.4, c - out * 1.6 - right * (w * 0.46) + Vector3.UP * 3.4, NET_GREEN)
			for x: float in [0.22, 0.38]:
				var silo: Vector3 = c + right * (w * x) - out * 2.4
				_prism8(silo, 1.25, 1.2, 12.5, Color(0.28, 0.5, 0.34))
				_pyramid(silo + Vector3.UP * 12.5, right * 1.2, out * 1.2, 1.2, Color(0.34, 0.56, 0.4))
		"whitetower":
			# The tall unfinished white block: open floor slabs on thin columns, seen from far off.
			var pale: Color = Color(0.9, 0.9, 0.86)
			for f: int in 17:
				_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), f * 3.2 + 2.9, f * 3.2 + 3.45, pale)
			for x: int in 7:
				for z: float in [0.04, 0.5, 0.96]:
					_box(_trim, c + right * (w * (x / 6.0 - 0.5) * 0.97) - out * (d * z), right * 0.22, out * 0.22, 0.0, 57.8,
						pale.darkened(0.08), false)
			_box(_trim, c - out * (d * 0.6), right * (w * 0.22), out * (d * 0.3), 0.0, 57.8, pale.darkened(0.2))
		"bank":
			# The long white shop block with pointed-arch windows.
			_body(c, right, out, w, d, 10.0, ARCH_WHITE)
			var bays: int = maxi(3, int(w / 4.0))
			for i: int in bays:
				var at: Vector3 = c + right * (w / bays * (i + 0.5) - w * 0.5) + out * 0.06
				var half: Vector3 = right * 0.75
				_pane(_panes, at, half, 6.4, 8.0)
				for v: Vector3 in [at - half + Vector3.UP * 8.0, at + half + Vector3.UP * 8.0, at + Vector3.UP * 8.9]:
					_panes.set_color(PANE)
					_panes.add_vertex(v)
				_box(_trim, at + right * (w / bays * 0.5), right * 0.22, out * 0.25, 3.4, 10.6, ARCH_WHITE.darkened(0.07))
			for i: int in 3:
				_board(c + right * (w * 0.31 * (i - 1)) + out * 0.5 + Vector3.UP * 4.4, right * (w * 0.13), 1.15, [18, 19, 18][i])
		"haleem":
			_body(c, right, out, w, d, 8.0, Color(0.86, 0.82, 0.7))
			_windows(c, right, out, w, 1, 3.2, 0.25)
			_board(c + out * 1.5 + Vector3.UP * 3.1, right * (w * 0.46), 1.6, 19)
		"cafe":
			_body(c, right, out, w, d, 15.0, Color(0.86, 0.8, 0.62))
			_windows(c, right, out, w, 3, 3.3, 0.35)
			for i: int in int(w / 1.0):
				_box(_trim, c + right * (i - w * 0.5 + 0.5) - out * 0.2, right * 0.14, out * 0.14, 15.0, 15.9, ARCH_WHITE)
			_box(_trim, c - out * (d * 0.5), right * 2.2, out * 2.2, 15.0, 19.5, Color(0.86, 0.8, 0.62))
		"dept":
			var buff: Color = Color(0.8, 0.74, 0.6)
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, 3.2, buff)
			for i: int in int(w / 3.0) + 1:
				_box(_trim, c + right * (i * 3.0 - w * 0.5) - out * 0.2, right * 0.24, out * 0.34, 0.0, 3.7, ARCH_WHITE)
			_board(c + out * 0.16 + Vector3.UP * 3.4, right * 5.0, 1.3, 23)
		"kiosk":
			_box(_trim, c - out * 1.0, right * 1.6, out * 1.0, 0.0, 3.1, Color(0.2, 0.24, 0.34))
			_board(c + out * 0.08 + Vector3.UP * 3.2, right * 2.2, 1.5, 22)
			_glazing(c, right * 1.2, out, 0.9, 2.5, 1, PANE)
		"brick":
			_body(c, right, out, w, d, 15.0, BRICK)
			_windows(c, right, out, w, 3, 3.3, 0.3)
			_box(_trim, c + out * 0.3, right * (w * 0.5), out * 0.3, 14.4, 15.3, Color(0.16, 0.46, 0.3))
	if CELLS.has(kind) and kind in ["travels", "guest", "cafe"]:
		_board(c + out * 0.5 + Vector3.UP * 3.2, right * minf(w * 0.4, 4.6), minf(w * 0.1, 1.4), int(CELLS[kind]))
	faces.append_array(_front_faces(c, right, out, w, d))
