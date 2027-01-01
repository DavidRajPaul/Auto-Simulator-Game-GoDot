class_name GopathiKit
extends BazullaKit
## Gopathi Narayana flyover (flyovers.json "gopathi"): the painted parapet, slim posts and railing
## down the middle, banded piers, the landmarks in street order and shop houses between them.
## All names and art are our own; the temple is seen from outside only.

const GOLD: Color = Color(0.93, 0.7, 0.16)
const BAND: Color = Color(0.72, 0.33, 0.2)
const CAP_GREEN: Color = Color(0.2, 0.45, 0.36)
const CREAM: Color = Color(0.86, 0.8, 0.66)
const MURAL_M: float = 24.0 ## One repeat of gopathi_mural.png.
const MURAL_H: float = 1.15
const NAMED: Dictionary = {"commercial": 16, "mural": 17, "silk": 18, "wedding": 19, "hall": 20, "bungalow": -1,
	"grill": 22, "flats": 23, "hotel": 28, "office": 29, "louvre": 30, "glass": 31, "screen": -1, "tower": -1,
	"frame": -1, "cream": -1, "temple": -1}

var _mural: SurfaceTool
var _post_run: float = 0.0

func begin() -> void:
	super.begin()
	_mural = _begin()
	_rng.seed = 912

## One face-pair of the painted wall, `la` and `lb` pointing out of the deck.
func parapet(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, run: float, seg: float, solid_below: float) -> void:
	var up: Vector3 = Vector3.UP * MURAL_H
	var ia: Vector3 = a + la * half
	var ib: Vector3 = b + lb * half
	var oa: Vector3 = a + la * (half + 0.3)
	var ob: Vector3 = b + lb * (half + 0.3)
	var u0: float = run / MURAL_M
	var u1: float = (run + seg) / MURAL_M
	for face: Array in [[ia, ib], [oa, ob]]:
		var p: Vector3 = face[0]
		var q: Vector3 = face[1]
		_uv_mural(p + up, q + up, q, p, u0, u1)
	_quad(_trim, ia + up, ib + up, ob + up, oa + up, CREAM.darkened(0.08))
	_quad(_trim, ia + Vector3.UP * 0.22, ib + Vector3.UP * 0.22, ib - lb * 0.18, ia - la * 0.18, YELLOW)
	var low: bool = minf(a.y, b.y) < solid_below
	var da: Vector3 = Vector3.UP * (a.y if low else 0.7)
	var db: Vector3 = Vector3.UP * (b.y if low else 0.7)
	_quad(_trim, oa - da, ob - db, ob, oa, CREAM.darkened(0.16))
	faces.append_array(PackedVector3Array([ia, ib, ib + up, ia, ib + up, ia + up]))
	if low:
		faces.append_array(PackedVector3Array([oa - da, ob - db, ob, oa - da, ob, oa]))

func _uv_mural(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float) -> void:
	var uv: Array[Vector2] = [Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0)]
	var p: Array[Vector3] = [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_mural.set_color(Color.WHITE)
		_mural.set_uv(uv[i])
		_mural.add_vertex(p[i])

## Down the middle: slim reflective posts on the deck, the yellow railing with banners near the ends.
func divide(a: Vector3, b: Vector3) -> void:
	if minf(a.y, b.y) < 2.4:
		fence(a, b)
		return
	var length: float = a.distance_to(b)
	var along: float = 2.0 - _post_run
	while along <= length:
		var p: Vector3 = a.lerp(b, along / maxf(length, 0.01))
		var base: Vector3 = Vector3(p.x, 0.0, p.z)
		var x: Vector3 = Vector3(0.05, 0.0, 0.0)
		var z: Vector3 = Vector3(0.0, 0.0, 0.05)
		_box(_trim, base, x, z, p.y, p.y + 0.85, Color(0.24, 0.24, 0.26), false)
		for band: float in [0.5, 0.68]:
			_box(_trim, base, x * 1.15, z * 1.15, p.y + band, p.y + band + 0.08, ARCH_WHITE, false)
		_box(_trim, base, x * 2.6, z * 2.6, p.y, p.y + 0.06, YELLOW, false)
		along += 2.0
	_post_run = fposmod(_post_run + length, 2.0)

## A round column with terracotta bands under a wide cream head with a green cap.
func pier(at: Vector3, left: Vector3, top: float, reach: float) -> void:
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	_prism8(base, 0.85, 0.0, maxf(top - 1.7, 0.6), CREAM)
	for y: float in [0.45, top - 2.1]:
		_prism8(base, 0.9, y, y + 0.28, BAND)
	var neck: Vector3 = base + Vector3.UP * maxf(top - 1.7, 0.6)
	var head: Vector3 = base + Vector3.UP * (top - 0.45)
	var wide: Vector3 = left * reach * 0.8
	var thin: Vector3 = left * 0.85
	var deep: Vector3 = fwd * 0.65
	for face: float in [-1.0, 1.0]:
		_quad(_trim, head - wide + deep * face, head + wide + deep * face, neck + thin + deep * face, neck - thin + deep * face, CREAM.darkened(0.05))
		_quad(_trim, neck + thin * face - deep, neck + thin * face + deep, head + wide * face + deep, head + wide * face - deep, BAND)
	_box(_trim, base, wide, deep * 1.15, top - 0.45, top, CAP_GREEN)

func finish(info: Dictionary) -> void:
	for s: Dictionary in info.get("shops", []) as Array:
		_house(s)
		frontages += 1
	for s: Dictionary in info.get("marks", []) as Array:
		_landmark(s)
		frontages += 1
	_plaster = ShaderMaterial.new()
	_plaster.shader = load("res://assets/shaders/bridge_pbr.gdshader") as Shader
	_commit("GopathiWalls", _trim, _plaster)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.roughness = 0.12
	glass.metallic = 0.5
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("GopathiGlass", _panes, glass)
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.albedo_color = Color(0.34, 0.3, 0.24)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.76, 0.45)
	lit.emission_energy_multiplier = 0.0
	lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("GopathiLit", _lamps, lit)
	_lit.append(lit)
	var paint: StandardMaterial3D = StandardMaterial3D.new()
	paint.albedo_texture = load("res://assets/textures/gopathi_mural.png") as Texture2D
	paint.roughness = 0.85
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("GopathiMural", _mural, paint)
	for entry: Array in [["GopathiSigns", _boards, "res://assets/textures/gopathi_signs.png"],
			["GopathiHoardings", _hoards, "res://assets/textures/arcot_billboards.png"]]:
		var picture: Texture2D = load(entry[2]) as Texture2D
		_commit(entry[0], entry[1], _material(picture, picture, 0.6, 0.0))

func _landmark(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	var cell_i: int = int(NAMED.get(kind, -1))
	match kind:
		"mural":
			_body(c, right, out, w, d, 24.0, ARCH_WHITE)
			_windows(c, right, out, w, 7, 3.2, 0.22)
			# The tall patterned panel up the middle.
			var cols: Array[Color] = [Color(0.9, 0.5, 0.1), Color(0.12, 0.45, 0.65), Color(0.75, 0.16, 0.2), Color(0.95, 0.75, 0.15), Color(0.12, 0.55, 0.45)]
			_quad(_trim, c + out * 0.3 - right * w * 0.2 + Vector3.UP * 20.5, c + out * 0.3 + right * w * 0.2 + Vector3.UP * 20.5,
				c + out * 0.3 + right * w * 0.2 + Vector3.UP * 6.5, c + out * 0.3 - right * w * 0.2 + Vector3.UP * 6.5, cols[1])
			for i: int in 7:
				var y: float = 7.0 + i * 1.9
				for k: int in 3:
					var p: Vector3 = c + out * 0.34 + right * (w * 0.13 * (k - 1)) + Vector3.UP * (y + 0.9)
					var r: Vector3 = right * (w * 0.065)
					_quad(_trim, p + Vector3.UP * 0.9, p + r, p - Vector3.UP * 0.9, p - r, cols[(i + k * 2) % cols.size()])
		"tower":
			_body(c, right, out, w, d, 22.0, Color(0.72, 0.74, 0.76))
			_glazing(c, right * (w * 0.28), out, 0.6, 21.0, 6, Color(0.2, 0.34, 0.6))
		"office":
			_body(c, right, out, w, d, 17.0, ARCH_WHITE)
			_windows(c, right, out, w, 5, 3.2, 0.2)
			for i: int in 5:
				_box(_trim, c + out * 0.35, right * (w * 0.5), out * 0.35, 3.6 + i * 3.2, 3.95 + i * 3.2, Color(0.75, 0.14, 0.12))
		"silk":
			_body(c, right, out, w, d, 18.0, Color(0.8, 0.5, 0.52))
			for i: int in int(w / 1.1):
				_box(_trim, c + right * (i * 1.1 - w * 0.5 + 0.55) + out * 0.08, right * 0.18, out * 0.08, 4.4, 17.4, Color(0.9, 0.68, 0.68), false)
			# White arched porch.
			for x: float in [-0.22, 0.22]:
				_box(_trim, c + right * (w * x) + out * 1.2, right * 0.45, out * 0.45, 0.0, 6.6, ARCH_WHITE)
			_box(_trim, c + out * 1.2, right * (w * 0.27), out * 0.6, 6.6, 7.8, ARCH_WHITE)
			_dome(c + out * 1.2 + Vector3.UP * 7.8, 2.0, 1.6, ARCH_WHITE)
			_posters(c + right * (w * 0.33), right, out, 3, 1.9, 9.0, 15.0)
		"wedding":
			_body(c, right, out, w, d, 15.0, Color(0.88, 0.36, 0.14))
			for k: int in 3:
				var at: Vector3 = c + right * (w * 0.31 * (k - 1)) + out * 0.08
				_posters(at, right, out, 1, w * 0.2, 5.2, 11.6)
				_dome(at + Vector3.UP * 11.9, w * 0.11, 1.4, GOLD)
				for x: float in [-1.0, 1.0]:
					_box(_trim, at + right * (w * 0.13 * x), right * 0.18, out * 0.2, 4.2, 13.2, CREAM, false)
			_box(_trim, c - out * (d * 0.5), right * (w * 0.5 + 0.3), out * (d * 0.5 + 0.3), 15.0, 15.6, Color(0.35, 0.2, 0.14))
		"frame":
			# The unfinished tower: bare slabs and columns behind a scaffold.
			var raw: Color = Color(0.62, 0.6, 0.56)
			for f: int in 9:
				_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), f * 3.3 + 3.1, f * 3.3 + 3.4, raw)
			for x: int in 5:
				for z: float in [0.3, 0.9]:
					_box(_trim, c + right * (w * (x / 4.0 - 0.5) * 0.96) - out * (d * z), right * 0.2, out * 0.2, 0.0, 30.0, raw.darkened(0.12), false)
			for x: int in int(w / 2.0) + 1:
				_box(_trim, c + right * (x * 2.0 - w * 0.5) + out * 0.7, right * 0.03, out * 0.03, 0.0, 30.0, Color(0.5, 0.42, 0.26), false)
			for f: int in 10:
				_box(_trim, c + out * 0.7, right * (w * 0.5), out * 0.03, f * 3.0 + 2.4, f * 3.0 + 2.47, Color(0.5, 0.42, 0.26), false)
		"glass":
			_body(c, right, out, w, d, 11.0, Color(0.7, 0.72, 0.72))
			_glazing(c, right * (w * 0.47), out, 0.3, 10.4, 3, Color(0.24, 0.36, 0.42))
		"cream":
			_body(c, right, out, w, d, 17.5, CREAM)
			for f: int in 4:
				_glazing(c, right * (w * 0.4), out, 4.4 + f * 3.2, 6.5 + f * 3.2, 1, PANE)
				_box(_trim, c + out * 0.18, right * (w * 0.5), out * 0.18, 6.8 + f * 3.2, 7.0 + f * 3.2, ARCH_WHITE)
			_box(_trim, c - out * 0.2, right * (w * 0.52), out * 0.5, 17.5, 18.1, ARCH_WHITE)
		"louvre":
			_body(c, right, out, w, d, 15.0, Color(0.74, 0.76, 0.76))
			for i: int in 14:
				_box(_trim, c + out * 0.3, right * (w * 0.5), out * 0.25, 6.0 + i * 0.6, 6.25 + i * 0.6, Color(0.42, 0.44, 0.46), false)
			_glazing(c, right * (w * 0.4), out, 0.3, 3.0, 1, PANE)
		"commercial":
			_body(c, right, out, w, d, 14.0, ARCH_WHITE.darkened(0.08))
			for f: int in 3:
				_glazing(c, right * (w * 0.48), out, 3.9 + f * 3.2, 6.4 + f * 3.2, 1, Color(0.1, 0.12, 0.14))
				for k: int in 5:
					_box(_trim, c + right * (w * (k / 5.0 - 0.4)) + out * 0.3, right * 0.45, out * 0.22, 6.45 + f * 3.2, 6.95 + f * 3.2, ARCH_WHITE)
			for k: int in 3:
				_board(c + right * (w * 0.3 * (k - 1)) + out * 0.36 + Vector3.UP * (4.3 + (k % 2) * 3.2), right * 2.1, 1.05, k * 2 + 1)
		"bungalow":
			_body(c, right, out, w, d, 7.4, Color(0.93, 0.9, 0.78))
			_windows(c, right, out, w, 2, 3.2, 0.2)
			_box(_trim, c - out * 0.2, right * (w * 0.52), out * 0.45, 7.4, 8.2, Color(0.86, 0.5, 0.42))
		"hall":
			_body(c, right, out, w, d, 10.5, Color(0.88, 0.4, 0.14))
			_box(_trim, c + out * 0.2, right * (w * 0.3), out * 0.2, 4.0, 9.6, ARCH_WHITE)
			for x: float in [-0.41, 0.41]:
				_glazing(c + right * (w * x), right * (w * 0.07), out, 1.0, 9.0, 2, Color(0.14, 0.08, 0.06))
			_board(c + out * 0.46 + Vector3.UP * 6.0, right * (w * 0.27), w * 0.135, cell_i)
			_twin_boards(c + right * (w * 0.12) - out * 2.0, out, right)
		"hotel":
			_body(c, right, out, w, d, 36.0, ARCH_WHITE)
			for f: int in 10:
				var y: float = 4.4 + f * 3.15
				var step: float = (f % 2) * 0.3
				_box(_trim, c + out * (0.5 + step), right * (w * (0.5 - f * 0.006)), out * 0.5, y, y + 0.35, ARCH_WHITE.darkened(0.04))
				_glazing(c + out * 0.02, right * (w * 0.47), out, y + 0.5, y + 2.5, 1, PANE)
			_glazing(c, right * (w * 0.3), out, 0.3, 3.6, 1, Color(0.16, 0.2, 0.2))
			for k: int in int(w / 1.6): # the clipped hedge in front
				_prism8(c + out * 1.6 + right * (k * 1.6 - w * 0.5 + 0.8), 0.75, 0.0, 1.1 + 0.15 * (k % 2), Color(0.16, 0.34, 0.12))
		"screen":
			_body(c, right, out, w, d, 16.0, Color(0.66, 0.65, 0.62))
			for x: int in int(w / 0.9):
				for f: int in 11:
					if (x + f) % 2 == 0:
						_pane(_panes, c + right * (x * 0.9 - w * 0.5 + 0.45) + out * 0.04, right * 0.18, 4.2 + f, 4.6 + f)
		"flats":
			_body(c, right, out, w, d, 33.0, Color(0.46, 0.32, 0.24))
			for x: float in [-0.25, 0.25]:
				_box(_trim, c + right * (w * x) + out * 0.05, right * (w * 0.15), out * 0.05, 4.0, 32.0, CREAM.darkened(0.1))
				for f: int in 9:
					_pane(_lamps if _rng.randf() < 0.2 else _panes, c + right * (w * x) + out * 0.12, right * (w * 0.11), 4.6 + f * 3.1, 6.6 + f * 3.1)
					_box(_trim, c + right * (w * x) + out * 0.55, right * (w * 0.14), out * 0.5, 4.3 + f * 3.1, 4.55 + f * 3.1, ARCH_WHITE.darkened(0.1))
		"grill":
			_body(c, right, out, w, d, 15.0, ARCH_WHITE)
			_windows(c, right, out, w, 4, 3.2, 0.5)
			_board(c + out * 0.4 + Vector3.UP * 7.4, right * (w * 0.44), 2.2, cell_i)
			_board(c + out * 0.4 + Vector3.UP * 10.4, right * (w * 0.44), 2.2, 21)
			var blade: Vector3 = c + right * (w * 0.5) + out * 1.0
			_box(_trim, blade, right * 0.08, out * 0.75, 6.0, 16.5, BAND)
			for way: float in [-1.0, 1.0]:
				var face: Vector3 = blade + right * (0.1 * way)
				_uv_quad(_boards, [face + out * (0.7 * way) + Vector3.UP * 16.3, face - out * (0.7 * way) + Vector3.UP * 16.3,
					face - out * (0.7 * way) + Vector3.UP * 6.2, face + out * (0.7 * way) + Vector3.UP * 6.2], _cell_uv(23), true)
		"temple":
			_temple(c, right, out, w, d)
	if cell_i >= 0 and not kind in ["hall", "grill"]:
		_board(c + out * 0.45 + Vector3.UP * 3.2, right * minf(w * 0.34, 4.6), minf(w * 0.085, 1.5), cell_i)
	if kind != "hotel":
		_box(_trim, c + out * 0.55, right * (w * 0.5), out * 0.55, 3.0, 3.16, SHADE)
	faces.append_array(_front_faces(c, right, out, w, d))

## Seen from the road only: a low striped compound wall, and over its gate a narrow painted tower
## that steps in as it rises to a barrel roof with gilt pots.
func _temple(c: Vector3, right: Vector3, out: Vector3, w: float, d: float) -> void:
	var red: Color = Color(0.62, 0.17, 0.12)
	# Red and white stripes, as on temple compound walls.
	var stripes: int = int(w / 0.8)
	for i: int in stripes:
		var x: float = (i + 0.5) * w / stripes - w * 0.5
		if absf(x) > 2.6:
			_box(_trim, c + right * x - out * 0.4, right * (w / stripes * 0.5), out * 0.4, 0.0, 3.2, ARCH_WHITE if i % 2 == 0 else red)
	for e: float in [-1.0, 1.0]:
		_box(_trim, c + right * (e * (w * 0.25 + 1.3)) - out * 0.4, right * (w * 0.25 - 1.3), out * 0.55, 3.2, 3.5, CREAM)
		_box(_trim, c + right * (e * 2.0) - out * 1.2, right * 0.65, out * 1.25, 0.0, 5.0, Color(0.3, 0.52, 0.7))
	_box(_trim, c - out * 1.2, right * 2.65, out * 1.25, 4.2, 5.0, Color(0.3, 0.52, 0.7))
	_box(_trim, c - out * 1.8, right * 1.35, out * 0.1, 0.0, 4.2, Color(0.24, 0.13, 0.07)) # wooden door
	_box(_trim, c - out * (d - 1.0), right * (w * 0.4), out * 1.0, 0.0, 4.0, CREAM.darkened(0.15))
	var paints: Array[Color] = [Color(0.84, 0.47, 0.57), Color(0.22, 0.62, 0.6), Color(0.35, 0.56, 0.75)]
	var figures: Array[Color] = [Color(0.86, 0.3, 0.26), Color(0.95, 0.75, 0.25), Color(0.25, 0.55, 0.35), ARCH_WHITE]
	var mid: Vector3 = c - out * 1.4
	var y: float = 5.0
	var half: float = 2.6
	var deep: float = 1.35
	for tier: int in 4:
		var tall: float = 2.0 - tier * 0.18
		_box(_trim, mid, right * half, out * deep, y, y + tall, paints[tier % 3])
		var face: Vector3 = mid + out * deep
		_box(_trim, face, right * 0.34, out * 0.06, y + 0.1, y + tall * 0.7, Color(0.08, 0.05, 0.05)) # niche
		var pairs: int = maxi(1, int((half - 0.5) / 0.6))
		for k: int in pairs:
			for e: float in [-1.0, 1.0]:
				var at: Vector3 = face + right * (e * (0.72 + k * 0.6)) + out * 0.1
				var col: Color = figures[(tier + k) % figures.size()]
				_box(_trim, at, right * 0.14, out * 0.09, y + 0.1, y + tall * 0.55, col)
				_box(_trim, at, right * 0.08, out * 0.08, y + tall * 0.55, y + tall * 0.72, GOLD)
		_box(_trim, mid, right * (half + 0.22), out * (deep + 0.22), y + tall - 0.3, y + tall - 0.14, ARCH_WHITE)
		_box(_trim, mid, right * (half + 0.1), out * (deep + 0.1), y + tall - 0.14, y + tall, red)
		y += tall
		half *= 0.85
		deep *= 0.86
	# Barrel roof, then the row of gilt pots along its ridge.
	var rise: float = 1.2
	for i: int in 6:
		var a0: float = PI * i / 6.0
		var a1: float = PI * (i + 1) / 6.0
		var p0: Vector3 = mid + out * (cos(a0) * deep) + Vector3.UP * (y + sin(a0) * rise)
		var p1: Vector3 = mid + out * (cos(a1) * deep) + Vector3.UP * (y + sin(a1) * rise)
		var side: Vector3 = right * half
		_quad(_trim, p0 - side, p0 + side, p1 + side, p1 - side, paints[0] if i % 2 == 0 else paints[1])
		for e: float in [-1.0, 1.0]:
			var foot: Vector3 = mid + right * (half * e) + Vector3.UP * y
			_quad(_trim, foot, foot, p1 + side * e, p0 + side * e, GOLD)
	for i: int in 5:
		var at: Vector3 = mid + right * ((i - 2.0) * half * 0.4) + Vector3.UP * (y + rise - 0.05)
		_dome(at, 0.17, 0.4, GOLD)
		_pyramid(at + Vector3.UP * 0.35, right * 0.05, out * 0.05, 0.45, GOLD)

func _body(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float, paint: Color) -> void:
	if h < 30.0 or d > 0.0:
		_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), 0.0, h, paint)
	_box(_trim, c - out * (d * 0.5) + right * (w * 0.18), right * (w * 0.16), out * (d * 0.22), h, h + 2.0, paint.darkened(0.12))
	# Ground floor: lit shop glass between columns.
	var bays: int = maxi(2, int(w / 3.2))
	for b: int in bays:
		var at: Vector3 = c + right * (w / bays * (b + 0.5) - w * 0.5) + out * 0.03
		if h > 6.0:
			_pane(_lamps if _rng.randf() < 0.6 else _panes, at, right * (w / bays * 0.42), 0.2, 2.9)

func _windows(c: Vector3, right: Vector3, out: Vector3, w: float, floors: int, step: float, lit: float) -> void:
	var bays: int = maxi(2, int(w / 2.6))
	var bay: float = w / bays
	for f: int in floors:
		var y: float = 4.2 + f * step
		for b: int in bays:
			var at: Vector3 = c + right * (bay * (b + 0.5) - w * 0.5) + out * 0.04
			_pane(_lamps if _rng.randf() < lit else _panes, at, right * (bay * 0.28), y, y + 1.7)
			_box(_trim, at + out * 0.2, right * (bay * 0.34), out * 0.2, y + 1.78, y + 1.88, SHADE)

## A curtain wall `half` wide from y0 to y1, ruled into `rows`.
func _glazing(c: Vector3, half: Vector3, out: Vector3, y0: float, y1: float, rows: int, col: Color) -> void:
	var at: Vector3 = c + out * 0.07
	for v: Vector3 in [at - half + Vector3.UP * y1, at + half + Vector3.UP * y1, at + half + Vector3.UP * y0,
			at - half + Vector3.UP * y1, at + half + Vector3.UP * y0, at - half + Vector3.UP * y0]:
		_panes.set_color(col)
		_panes.add_vertex(v)
	var right: Vector3 = half.normalized()
	var bays: int = maxi(1, int(half.length() / 0.8))
	for b: int in bays + 1:
		_box(_trim, at + out * 0.03 + half * (2.0 * b / bays - 1.0), right * 0.04, out * 0.03, y0, y1, SHADE, false)
	for r: int in rows + 1:
		var y: float = lerpf(y0, y1, float(r) / rows)
		_box(_trim, at + out * 0.03, half, out * 0.03, y - 0.05, y + 0.05, SHADE, false)

## Tall printed panels: dress colours and a border, no people.
func _posters(at: Vector3, right: Vector3, out: Vector3, n: int, wide: float, y0: float, y1: float) -> void:
	var cloth: Array[Color] = [Color(0.55, 0.06, 0.2), Color(0.06, 0.28, 0.34), Color(0.78, 0.55, 0.14), Color(0.3, 0.1, 0.4)]
	for i: int in n:
		var p: Vector3 = at + right * ((i - (n - 1) * 0.5) * wide * 1.15) + out * 0.2
		var r: Vector3 = right * (wide * 0.5)
		_quad(_trim, p - r + Vector3.UP * y1, p + r + Vector3.UP * y1, p + r + Vector3.UP * y0, p - r + Vector3.UP * y0, GOLD)
		var q: Vector3 = p + out * 0.03
		var col: Color = cloth[(i + frontages) % cloth.size()]
		_quad(_trim, q - r * 0.82 + Vector3.UP * (y1 - 0.25), q + r * 0.82 + Vector3.UP * (y1 - 0.25),
			q + r * 0.82 + Vector3.UP * (y0 + 0.25), q - r * 0.82 + Vector3.UP * (y0 + 0.25), CREAM)
		# A draped silk: a narrow shoulder falling to a wide hem.
		var s: Vector3 = p + out * 0.06
		_quad(_trim, s - r * 0.18 + Vector3.UP * (y1 - 1.0), s + r * 0.18 + Vector3.UP * (y1 - 1.0),
			s + r * 0.68 + Vector3.UP * (y0 + 0.5), s - r * 0.68 + Vector3.UP * (y0 + 0.5), col)

## Two big boards back to back in a V on one steel column.
func _twin_boards(at: Vector3, out: Vector3, right: Vector3) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	_prism8(base, 0.35, 0.0, 20.0, Color(0.62, 0.63, 0.64))
	for way: float in [-1.0, 1.0]:
		var face: Vector3 = (out * 0.92 + right * (0.4 * way)).normalized()
		var side: Vector3 = Vector3(face.z, 0.0, -face.x)
		var c: Vector3 = base + right * (way * 4.3) + out * 2.4
		var half: Vector3 = side * 4.0
		var back: Vector3 = c - face * 0.06
		_quad(_trim, back - half + Vector3.UP * 19.5, back + half + Vector3.UP * 19.5, back + half + Vector3.UP * 12.5,
			back - half + Vector3.UP * 12.5, FRAME)
		var cell_i: int = 2 if way > 0.0 else 5
		_uv_quad(_hoards, [c - half + Vector3.UP * 19.5, c + half + Vector3.UP * 19.5, c + half + Vector3.UP * 12.5,
			c - half + Vector3.UP * 12.5], Rect2(float(cell_i % 4) * 0.25, float(cell_i / 4) * 0.5, 0.25, 0.5), false)
		for x: float in [-0.7, 0.0, 0.7]:
			var tip: Vector3 = c + half * x + face * 0.9 + Vector3.UP * 20.1
			_beam(c + half * x + Vector3.UP * 19.5, tip, 0.03, FRAME)
			_pane(_lamps, tip, side * 0.22, -0.18, 0.0)
		_beam(base + Vector3.UP * 13.0, c + Vector3.UP * 13.0, 0.12, FRAME)
