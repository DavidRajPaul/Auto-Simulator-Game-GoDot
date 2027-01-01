class_name ArcotKit
extends ShowroomKit
## The packed frontages beside the Kodambakkam bridge (flyovers.json "arcot"): shop houses with
## windows, sunshades and balconies, Tamil-first boards, rooftop hoardings, a temple tower and a
## white mosque with its minaret. All invented; the two places of worship are seen from outside only.

const FLOOR_H: float = 3.2
const SHOP_H: float = 3.9
const BAY: float = 2.9
const PAINTS: Array[Color] = [Color(0.86, 0.8, 0.66), Color(0.9, 0.89, 0.85), Color(0.78, 0.5, 0.45), Color(0.55, 0.66, 0.74),
	Color(0.88, 0.72, 0.38), Color(0.62, 0.7, 0.55), Color(0.72, 0.63, 0.55), Color(0.62, 0.22, 0.2)]
const AWNINGS: Array[Color] = [Color(0.72, 0.12, 0.1), Color(0.1, 0.3, 0.6), Color(0.9, 0.62, 0.08), Color(0.08, 0.42, 0.3)]
const SHADE: Color = Color(0.68, 0.66, 0.62)
const FRAME: Color = Color(0.2, 0.2, 0.22)
const PANE: Color = Color(0.13, 0.17, 0.22)
const GOPURAM: Array[Color] = [Color(0.22, 0.55, 0.62), Color(0.86, 0.45, 0.5), Color(0.35, 0.6, 0.35), Color(0.9, 0.7, 0.3),
	Color(0.45, 0.45, 0.75)]
const GOLD_PAINT: Color = Color(0.95, 0.72, 0.18)
const WHITE_PAINT: Color = Color(0.94, 0.93, 0.89)
const MINARET_GREEN: Color = Color(0.3, 0.52, 0.34)

var frontages: int = 0
var _panes: SurfaceTool
var _lamps: SurfaceTool
var _boards: SurfaceTool
var _hoards: SurfaceTool
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _plaster: ShaderMaterial

func build_arcot(info: Dictionary) -> void:
	if info.is_empty():
		return
	_trim = _begin()
	_panes = _begin()
	_lamps = _begin()
	_boards = _begin()
	_hoards = _begin()
	_rng.seed = 417
	for s: Dictionary in info.get("shops", []) as Array:
		_house(s)
		frontages += 1
	if info.has("temple"):
		_temple(info["temple"] as Dictionary)
	if info.has("mosque"):
		_mosque(info["mosque"] as Dictionary)
	_plaster = ShaderMaterial.new()
	_plaster.shader = load("res://assets/shaders/bridge_pbr.gdshader") as Shader
	_commit("ArcotWalls", _trim, _plaster)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.roughness = 0.12
	glass.metallic = 0.5
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("ArcotGlass", _panes, glass)
	# Rooms and shop interiors with their lights on.
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.albedo_color = Color(0.34, 0.3, 0.24)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.76, 0.45)
	lit.emission_energy_multiplier = 0.0
	lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("ArcotLit", _lamps, lit)
	_lit.append(lit)
	for entry: Array in [["ArcotSigns", _boards, "res://assets/textures/arcot_signs.png"],
			["ArcotHoardings", _hoards, "res://assets/textures/arcot_billboards.png"]]:
		var picture: Texture2D = load(entry[2]) as Texture2D
		_commit(entry[0], entry[1], _material(picture, picture, 0.6, 0.0))

func set_night(minute: float, raining: bool) -> void:
	super.set_night(minute, raining)
	if _plaster != null:
		_plaster.set_shader_parameter("night", SignGlow.amount(minute, raining))

## A wall quad with metre UVs, for the plaster shader.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var u: float = a.distance_to(b)
	var v: float = b.distance_to(c)
	var uv: Array[Vector2] = [Vector2(0.0, v), Vector2(u, v), Vector2(u, 0.0), Vector2(0.0, v), Vector2(u, 0.0), Vector2(0.0, 0.0)]
	var p: Array[Vector3] = [a, b, c, a, c, d]
	for i: int in 6:
		st.set_color(col)
		st.set_uv(uv[i])
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(p[i])

func _house(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var floors: int = int(s["floors"])
	var style: int = int(s["style"])
	var paint: Color = PAINTS[style]
	var h: float = SHOP_H + FLOOR_H * (floors - 1)
	_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), 0.0, h, paint)
	_box(_trim, c - out * 0.12, right * (w * 0.5), out * 0.12, h, h + 0.9, paint.lightened(0.15)) # parapet
	_box(_trim, c - out * (d * 0.65) + right * (w * _rng.randf_range(-0.3, 0.3)), right * 0.8, out * 0.8, h, h + 1.5,
		Color(0.12, 0.12, 0.13)) # water tank
	# Ground floor: shop mouth lit inside, shutters, a sloping awning and the name board.
	var bays: int = maxi(1, roundi(w / BAY))
	var bay: float = w / bays
	for b: int in bays:
		var at: Vector3 = c + right * (bay * (b + 0.5) - w * 0.5) + out * 0.03
		if _rng.randf() < 0.75:
			_pane(_lamps if _rng.randf() < 0.6 else _panes, at, right * (bay * 0.42), 0.15, 2.75)
			for m: float in [-0.33, 0.0, 0.33]:
				_box(_trim, at + right * (bay * m), right * 0.03, out * 0.03, 0.15, 2.75, FRAME, false)
		else:
			for k: int in 7:
				_box(_trim, at, right * (bay * 0.42), out * 0.02, 0.2 + k * 0.37, 0.52 + k * 0.37, SHADE.darkened(0.1 * float(k % 2)), false)
	var awning: Color = AWNINGS[(style + floors) % AWNINGS.size()]
	var half: Vector3 = right * (w * 0.48)
	_quad(_trim, c - half + Vector3.UP * 3.05, c + half + Vector3.UP * 3.05, c + half + out * 1.0 + Vector3.UP * 2.65,
		c - half + out * 1.0 + Vector3.UP * 2.65, awning)
	var board_w: float = minf(w * 0.94, 11.0)
	_board(c + out * 0.2 + Vector3.UP * 3.12, right * (board_w * 0.5), minf(board_w * 0.25, 1.7), int(s["sign"]))
	# Upper floors: windows under sunshades, and on some floors a balcony.
	for f: int in range(1, floors):
		var y: float = SHOP_H + FLOOR_H * (f - 1)
		_box(_trim, c + out * 0.08, right * (w * 0.5), out * 0.08, y - 0.12, y + 0.1, paint.darkened(0.18))
		var balcony: bool = (style + f) % 3 == 0
		for b: int in bays:
			var at: Vector3 = c + right * (bay * (b + 0.5) - w * 0.5) + out * 0.03
			var y0: float = y + (0.15 if balcony else 0.95)
			_pane(_lamps if _rng.randf() < 0.22 else _panes, at, right * (bay * 0.28), y0, y + 2.35)
			_box(_trim, at, right * 0.04, out * 0.03, y0, y + 2.35, FRAME, false)
			_box(_trim, at + out * 0.22, right * (bay * 0.36), out * 0.25, y + 2.42, y + 2.52, SHADE)
			if _rng.randf() < 0.18:
				_box(_trim, at + right * (bay * 0.32) + out * 0.18, right * 0.38, out * 0.18, y + 0.35, y + 0.85, WHITE_PAINT) # cooler unit
		if balcony:
			_box(_trim, c + out * 0.5, right * (w * 0.46), out * 0.5, y - 0.02, y + 0.12, SHADE)
			_box(_trim, c + out * 0.97, right * (w * 0.46), out * 0.03, y + 1.0, y + 1.08, FRAME, false)
			var posts: int = int(w / 0.55)
			for i: int in posts + 1:
				_box(_trim, c + out * 0.97 + right * (w * 0.92 * (float(i) / maxi(posts, 1) - 0.5)), right * 0.018, out * 0.018,
					y + 0.12, y + 1.0, FRAME, false)
	# The flanks show down every cross street, so they get windows and floor bands too.
	for way: float in [-1.0, 1.0]:
		var flank: Vector3 = c + right * (way * (w * 0.5 + 0.03))
		for f: int in range(0, floors):
			var y: float = SHOP_H + FLOOR_H * (f - 1)
			if f > 0:
				_box(_trim, flank - out * (d * 0.5), right * 0.05, out * (d * 0.5), y - 0.12, y + 0.06, paint.darkened(0.18))
			for k: int in maxi(1, int(d / 3.2)):
				var at: Vector3 = flank - out * (1.8 + k * 3.2)
				var sill: float = 1.3 if f == 0 else y + 0.95
				_pane(_lamps if _rng.randf() < 0.18 else _panes, at, out * 0.6, sill, sill + 1.3)
				_box(_trim, at + right * (way * 0.18), right * 0.2, out * 0.75, sill + 1.36, sill + 1.44, SHADE)
	# A blade board standing out from one corner, read downwards from either direction.
	if int(s["blade"]) >= 0 and floors >= 3:
		var at: Vector3 = c + right * (w * 0.46) + out * 0.75
		var top: float = minf(h - 0.3, 10.5)
		_box(_trim, at, right * 0.06, out * 0.62, 5.0, top, FRAME)
		for way: float in [-1.0, 1.0]:
			var face: Vector3 = at + right * (0.08 * way)
			_uv_quad(_boards, [face + out * (0.58 * way) + Vector3.UP * top, face - out * (0.58 * way) + Vector3.UP * top,
				face - out * (0.58 * way) + Vector3.UP * 5.0, face + out * (0.58 * way) + Vector3.UP * 5.0], _cell_uv(int(s["blade"])), true)
	if int(s["board"]) >= 0:
		_hoarding(c - out * 1.2, out, right, minf(w, 10.0), h, int(s["board"]))
	faces.append_array(_front_faces(c, right, out, w, d))

func _front_faces(c: Vector3, right: Vector3, out: Vector3, w: float, d: float) -> PackedVector3Array:
	var ring: Array[Vector3] = [c - right * (w * 0.5), c + right * (w * 0.5), c + right * (w * 0.5) - out * d,
		c - right * (w * 0.5) - out * d]
	var tris: PackedVector3Array = PackedVector3Array()
	for i: int in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		tris.append_array(PackedVector3Array([a, b, b + Vector3.UP * 4.0, a, b + Vector3.UP * 4.0, a + Vector3.UP * 4.0]))
	return tris

## A tall board on a steel frame on the roof, lamps on arms over it.
func _hoarding(at: Vector3, out: Vector3, right: Vector3, w: float, roof: float, cell: int) -> void:
	var half: Vector3 = right * (w * 0.5)
	var y0: float = roof + 1.8
	var y1: float = y0 + w * 0.95
	for x: float in [-0.8, 0.0, 0.8]:
		_box(_trim, at + half * x - out * 0.15, right * 0.09, out * 0.09, roof, y1 - 0.3, FRAME)
		_box(_trim, at + half * x + out * 0.35, right * 0.03, out * 0.5, y1 + 0.35, y1 + 0.42, FRAME)
		_pane(_lamps, at + half * x + out * 0.85, right * 0.22, y1 + 0.18, y1 + 0.36)
	_quad(_trim, at - half - out * 0.04 + Vector3.UP * y0, at + half - out * 0.04 + Vector3.UP * y0,
		at + half - out * 0.04 + Vector3.UP * y1, at - half - out * 0.04 + Vector3.UP * y1, FRAME)
	var u: float = float(cell % 4) * 0.25
	var v: float = float(cell / 4) * 0.5
	_uv_quad(_hoards, [at - half + Vector3.UP * y1, at + half + Vector3.UP * y1, at + half + Vector3.UP * y0,
		at - half + Vector3.UP * y0], Rect2(u, v, 0.25, 0.5), false)

func _pane(st: SurfaceTool, at: Vector3, half: Vector3, y0: float, y1: float) -> void:
	for v: Vector3 in [at - half + Vector3.UP * y0, at + half + Vector3.UP * y0, at + half + Vector3.UP * y1,
			at - half + Vector3.UP * y0, at + half + Vector3.UP * y1, at - half + Vector3.UP * y1]:
		st.set_color(PANE)
		st.add_vertex(v)

func _board(at: Vector3, half: Vector3, tall: float, i: int) -> void:
	var up: Vector3 = Vector3.UP * tall
	_uv_quad(_boards, [at - half + up, at + half + up, at + half, at - half], _cell_uv(i), false)

static func _cell_uv(i: int) -> Rect2:
	return Rect2(float(i % 4) * 0.25, float(i / 4) * 0.125, 0.25, 0.125)

## Corners top-left, top-right, bottom-right, bottom-left; `down` turns the words to read downwards.
func _uv_quad(st: SurfaceTool, p: Array, r: Rect2, down: bool) -> void:
	var uv: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	if down:
		uv = [r.position, Vector2(r.position.x, r.end.y), r.end, Vector2(r.end.x, r.position.y)]
		uv = [uv[0], uv[1], uv[2], uv[3]]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color.WHITE)
		st.set_uv(uv[k])
		st.add_vertex(p[k])

## The tower over a temple's street door: a stone base, storeys of painted niches, a barrel roof
## and gilt finials, behind a striped compound wall.
func _temple(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var front: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var deep: float = minf(float(s["d"]) * 0.5, 4.0)
	var c: Vector3 = front - out * (deep + 0.5)
	for i: int in int(w / 0.5): # red and white stripes
		var x: float = -w * 0.5 + 0.25 + i * 0.5
		if absf(x) > 2.4:
			_box(_trim, front + right * x - out * 0.2, right * 0.25, out * 0.15, 0.0, 2.6,
				Color(0.66, 0.16, 0.12) if i % 2 == 0 else WHITE_PAINT)
	var half_w: float = minf(w * 0.42, 5.5)
	_box(_trim, c, right * half_w, out * deep, 0.0, 6.0, Color(0.72, 0.66, 0.56))
	_pane(_panes, c + out * (deep + 0.02), right * 1.6, 0.0, 4.6) # the doorway, dark within
	for x: float in [-1.8, 1.8]:
		_box(_trim, c + out * (deep + 0.12) + right * x, right * 0.22, out * 0.14, 0.0, 4.9, GOLD_PAINT)
	var y: float = 6.0
	var hw: float = half_w
	var hd: float = deep
	for tier: int in 6:
		var tall: float = 2.5 - tier * 0.18
		var paint: Color = GOPURAM[tier % GOPURAM.size()]
		_box(_trim, c, right * hw, out * hd, y, y + tall, paint)
		_box(_trim, c, right * (hw + 0.35), out * (hd + 0.35), y + tall - 0.28, y + tall, WHITE_PAINT if tier % 2 == 0 else GOLD_PAINT)
		var niches: int = maxi(3, int(hw * 1.5))
		for way: float in [-1.0, 1.0]:
			for i: int in niches:
				var at: Vector3 = c + out * ((hd + 0.06) * way) + right * (hw * 1.8 * (float(i) / maxi(niches - 1, 1) - 0.5))
				_box(_trim, at, right * 0.22, out * 0.1, y + 0.15, y + tall * 0.55, GOPURAM[(tier + i + 2) % GOPURAM.size()].lightened(0.2))
				_box(_trim, at, right * 0.12, out * 0.16, y + tall * 0.55, y + tall * 0.72, GOLD_PAINT) # little figure-like finials
		y += tall
		hw *= 0.86
		hd *= 0.86
	for i: int in 6: # barrel roof
		var a0: float = PI * i / 6.0
		var a1: float = PI * (i + 1) / 6.0
		var p0: Vector3 = out * (cos(a0) * hd) + Vector3.UP * (y + sin(a0) * 1.7)
		var p1: Vector3 = out * (cos(a1) * hd) + Vector3.UP * (y + sin(a1) * 1.7)
		_quad(_trim, c - right * hw + p0, c + right * hw + p0, c + right * hw + p1, c - right * hw + p1, GOPURAM[i % 2 * 3])
		for end: float in [-1.0, 1.0]:
			_quad(_trim, c + right * (hw * end) + Vector3.UP * y, c + right * (hw * end) + p0, c + right * (hw * end) + p1,
				c + right * (hw * end) + Vector3.UP * y, GOPURAM[1])
	for i: int in 5:
		var at: Vector3 = c + right * (hw * (i - 2) * 0.4)
		_dome(at + Vector3.UP * (y + 1.6), 0.24, 0.55, GOLD_PAINT)
		_box(_trim, at, right * 0.04, out * 0.04, y + 2.0, y + 2.9, GOLD_PAINT)
	faces.append_array(_front_faces(front, right, out, w, deep * 2.0 + 0.5))

## A white three-storey front of pointed arches, small domes, and a tall banded minaret.
func _mosque(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var h: float = 11.4
	_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), 0.0, h, WHITE_PAINT)
	var bays: int = maxi(3, int(w / 2.6))
	var bay: float = w / bays
	for f: int in 3:
		for b: int in bays:
			var at: Vector3 = c + right * (bay * (b + 0.5) - w * 0.5) + out * 0.04
			var y0: float = 0.3 + f * 3.8
			var half: Vector3 = right * (bay * 0.32)
			_pane(_lamps if _rng.randf() < 0.2 else _panes, at, half, y0, y0 + 2.2)
			var tip: Vector3 = at + Vector3.UP * (y0 + 3.2) # the pointed head
			for v: Vector3 in [at - half + Vector3.UP * (y0 + 2.2), at + half + Vector3.UP * (y0 + 2.2), tip]:
				_panes.set_color(PANE)
				_panes.add_vertex(v)
			_box(_trim, at - right * (bay * 0.5), right * 0.12, out * 0.16, y0 - 0.3, y0 + 3.5, WHITE_PAINT.darkened(0.06))
		_box(_trim, c + out * 0.2, right * (w * 0.5), out * 0.2, f * 3.8 + 3.75, f * 3.8 + 3.95, MINARET_GREEN)
	for i: int in bays + 1:
		_dome(c + right * (bay * i - w * 0.5) - out * 0.4 + Vector3.UP * h, 0.5, 0.9, WHITE_PAINT)
	_dome(c - out * (d * 0.5) + Vector3.UP * h, minf(d * 0.35, 3.6), 4.2, MINARET_GREEN)
	var m: Vector3 = c + right * (w * 0.5 - 1.3) - out * 1.3
	var y: float = h
	var r: float = 1.25
	for k: int in 4:
		_prism8(m, r, y, y + 4.6, WHITE_PAINT if k % 2 == 0 else Color(0.86, 0.84, 0.66))
		_prism8(m, r + 0.55, y + 4.6, y + 4.9, MINARET_GREEN)
		_prism8(m, r + 0.5, y + 5.5, y + 5.6, WHITE_PAINT)
		y += 4.9
		r *= 0.86
	_dome(m + Vector3.UP * (y + 0.7), r, 1.9, MINARET_GREEN)
	_box(_trim, m, right * 0.06, out * 0.06, y + 2.5, y + 4.0, GOLD_PAINT)
	faces.append_array(_front_faces(c, right, out, w, d))

func _prism8(at: Vector3, r: float, y0: float, y1: float, col: Color) -> void:
	for i: int in 8:
		var p: Vector3 = at + Vector3(cos(TAU * i / 8), 0.0, sin(TAU * i / 8)) * r
		var q: Vector3 = at + Vector3(cos(TAU * (i + 1) / 8), 0.0, sin(TAU * (i + 1) / 8)) * r
		_quad(_trim, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1, col)
