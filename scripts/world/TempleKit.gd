class_name TempleKit
extends ShowroomKit
## The temple corner at the west end of the Kodambakkam bridge: the tall tower over the east
## door, compound walls and gilt gate, the painted two-storey hall along Arcot Road, the police
## help booth and street sign, the side road and the stalls across it. Exterior only.

const STUCCO: float = 0.0
const WHITEWASH: float = 1.0
const WOOD: float = 2.0
const GILT: float = 3.0
const LATTICE: float = 4.0
const SHEET: float = 5.0
const EAST: Vector3 = Vector3.RIGHT
const NORTH: Vector3 = Vector3.FORWARD
const SOUTH: Vector3 = Vector3.BACK
const BLUE: Color = Color(0.3, 0.55, 0.74)
const DEEP_BLUE: Color = Color(0.17, 0.3, 0.55)
const PINK: Color = Color(0.84, 0.47, 0.57)
const TEAL: Color = Color(0.22, 0.62, 0.6)
const CREAM: Color = Color(0.88, 0.85, 0.76)
const GOLD_PAINT: Color = Color(0.9, 0.68, 0.18)
const RED: Color = Color(0.7, 0.2, 0.16)
const GREEN: Color = Color(0.32, 0.58, 0.3)
const WHITE_PAINT: Color = Color(0.9, 0.89, 0.85)
const STEEL_PAINT: Color = Color(0.32, 0.33, 0.35)
const FIGURES: Array[Color] = [Color(0.86, 0.3, 0.26), Color(0.95, 0.75, 0.25), Color(0.25, 0.55, 0.35), Color(0.9, 0.88, 0.8),
	Color(0.35, 0.4, 0.75), Color(0.85, 0.5, 0.65)]

var _kind: float = STUCCO
var _sway: float = 0.0
var _boards: SurfaceTool

func build_corner(temple: Dictionary, stalls: Array) -> void:
	_trim = _begin()
	_boards = _begin()
	var front: Vector3 = Vector3(float(temple["x"]), 0.0, float(temple["z"]))
	_side_road(front)
	_walls_and_gate(front)
	_tower(front + Vector3(-5.5, 0.0, -2.0))
	_hall(front + Vector3(-9.5, 0.0, 8.0))
	_police_booth(front + Vector3(-14.0, 0.0, 12.6))
	_street_sign(front + Vector3(-4.0, 0.0, 12.8))
	for i: int in stalls.size():
		_stall(stalls[i] as Dictionary, i)
	var paint: ShaderMaterial = ShaderMaterial.new()
	paint.shader = load("res://assets/shaders/temple_pbr.gdshader") as Shader
	_trim.generate_normals()
	_trim.generate_tangents()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "TempleMasonry"
	mi.mesh = _trim.commit()
	mi.material_override = paint
	add_child(mi)
	_masonry = paint
	var picture: Texture2D = load("res://assets/textures/arcot_corner.png") as Texture2D
	_commit("CornerBoards", _boards, _material(picture, picture, 0.6, 0.0))

var _masonry: ShaderMaterial

func set_night(minute: float, raining: bool) -> void:
	super.set_night(minute, raining)
	if _masonry != null:
		_masonry.set_shader_parameter("night", SignGlow.amount(minute, raining))

## Quads carry metre UVs (v running down) and the finish being painted.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var u: float = a.distance_to(b)
	var v: float = maxf(a.distance_to(d), b.distance_to(c))
	var uv: Array[Vector2] = [Vector2(0.0, v), Vector2(u, v), Vector2(u, 0.0), Vector2(0.0, v), Vector2(u, 0.0), Vector2.ZERO]
	var p: Array[Vector3] = [a, b, c, a, c, d]
	for i: int in 6:
		st.set_color(col)
		st.set_uv(uv[i])
		st.set_uv2(Vector2(_kind, _sway if i == 0 or i == 1 or i == 3 else 0.0))
		st.add_vertex(p[i])

## A box from its ground centre: `wide` along z, `deep` along x.
func _block(at: Vector3, deep: float, wide: float, y0: float, y1: float, col: Color, kind: float = STUCCO) -> void:
	_kind = kind
	_box(_trim, Vector3(at.x, 0.0, at.z), Vector3(deep * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, wide * 0.5), y0, y1, col)
	_kind = STUCCO

## A flat horseshoe arch (kudu) standing out of a cornice.
func _kudu(at: Vector3, out: Vector3, r: float, col: Color) -> void:
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	for i: int in 5:
		var a0: float = PI * i / 5.0
		var a1: float = PI * (i + 1) / 5.0
		var p0: Vector3 = at + right * (cos(a0) * r) + Vector3.UP * (sin(a0) * r)
		var p1: Vector3 = at + right * (cos(a1) * r) + Vector3.UP * (sin(a1) * r)
		_kind = GILT if i == 2 else STUCCO
		_quad(_trim, at, at, p1, p0, col)
		_quad(_trim, p0, p1, p1 - out * 0.18, p0 - out * 0.18, col.darkened(0.2))
	_kind = STUCCO

## A small painted figure: skirt, torso, head and crown.
func _figure(at: Vector3, out: Vector3, tall: float, col: Color) -> void:
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var y: float = at.y
	_box(_trim, base, right * (tall * 0.17), out * (tall * 0.1), y, y + tall * 0.42, col.darkened(0.15))
	_box(_trim, base, right * (tall * 0.13), out * (tall * 0.09), y + tall * 0.42, y + tall * 0.7, Color(0.8, 0.56, 0.42))
	_box(_trim, base, right * (tall * 0.08), out * (tall * 0.08), y + tall * 0.7, y + tall * 0.86, col.lightened(0.15))
	_kind = GILT
	_pyramid(at + Vector3.UP * (tall * 0.86), right * (tall * 0.09), out * (tall * 0.08), tall * 0.24, GOLD_PAINT)
	_kind = STUCCO

## A miniature barrel-roofed shrine, as sit along every storey's ledge.
func _shrine(at: Vector3, out: Vector3, w: float, tall: float, col: Color) -> void:
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var y: float = at.y
	for e: float in [-1.0, 1.0]:
		_box(_trim, base + right * (w * 0.4 * e), right * 0.05, out * 0.16, y, y + tall * 0.55, WHITE_PAINT, false)
	_box(_trim, base, right * (w * 0.5), out * 0.2, y + tall * 0.55, y + tall * 0.68, col)
	_kudu(at + out * 0.22 + Vector3.UP * (tall * 0.68), out, w * 0.34, col.lightened(0.2))
	_kind = GILT
	_pyramid(at + Vector3.UP * (tall * 0.68 + w * 0.3), right * 0.06, out * 0.06, 0.3, GOLD_PAINT)
	_kind = STUCCO
	_figure(at + out * 0.12, out, tall * 0.55, FIGURES[int(absf(at.x * 3.0 + at.z * 5.0 + y)) % FIGURES.size()])

## One face of a storey: pilasters, a dark opening, figures between and shrines along the ledge.
func _storey_face(c: Vector3, out: Vector3, half: float, deep: float, y: float, tall: float, door: bool, tier: int) -> void:
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var face: Vector3 = c + out * deep
	var bays: int = maxi(3, int(half * 2.0 / 1.15))
	for i: int in bays + 1:
		var x: float = half * 1.9 * (float(i) / bays - 0.5)
		_box(_trim, face + right * x, right * 0.08, out * 0.14, y + 0.08, y + tall - 0.5, CREAM if tier % 2 == 0 else GOLD_PAINT, false)
	for i: int in bays:
		var x: float = half * 1.9 * ((i + 0.5) / bays - 0.5)
		var at: Vector3 = face + right * x
		if door and absf(x) < 0.5:
			_box(_trim, at, right * 0.42, out * 0.06, y + 0.05, y + tall * 0.72, Color(0.07, 0.05, 0.05), false)
			for e: float in [-0.5, 0.5]:
				_box(_trim, at + right * e, right * 0.07, out * 0.2, y, y + tall * 0.75, GOLD_PAINT, false)
		else:
			_figure(at + out * 0.12 + Vector3.UP * (y + 0.1), out, tall * 0.52, FIGURES[(tier * 7 + i * 3) % FIGURES.size()])
	# Ledge, its row of horseshoe arches and the little shrines standing on it.
	_box(_trim, face, right * (half + 0.3), out * 0.34, y + tall - 0.46, y + tall - 0.28, WHITE_PAINT)
	_box(_trim, face, right * (half + 0.16), out * 0.24, y + tall - 0.28, y + tall - 0.12, RED if tier % 2 == 0 else GREEN)
	var arches: int = maxi(3, int(half * 2.0 / 0.9))
	for i: int in arches:
		var x: float = half * 1.9 * ((i + 0.5) / arches - 0.5)
		_kudu(face + right * x + out * 0.36 + Vector3.UP * (y + tall - 0.44), out, 0.24, TEAL if (i + tier) % 2 == 0 else PINK)
	var shrines: int = maxi(2, int(half * 2.0 / 1.8))
	for i: int in shrines:
		var x: float = half * 1.8 * ((i + 0.5) / shrines - 0.5)
		_shrine(face + right * x + out * 0.18 + Vector3.UP * (y + tall - 0.12), out, minf(1.0, half * 0.35), 0.9,
			FIGURES[(tier + i) % FIGURES.size()])

## `c` is the middle of the tower's plan; its door faces east.
func _tower(c: Vector3) -> void:
	var half: float = 5.4 # along the street
	var deep: float = 3.4
	var door_half: float = 1.75
	var east: float = c.x + deep
	# The base: two piers and a lintel round a recessed door of studded wood.
	for e: float in [-1.0, 1.0]:
		var z: float = c.z + e * (half + door_half) * 0.5
		_block(Vector3(c.x, 0.0, z), deep * 2.0, half - door_half, 0.0, 9.4, BLUE)
		for k: int in 4:
			var pz: float = c.z + e * (door_half + 0.35 + k * 1.0)
			_block(Vector3(east + 0.1, 0.0, pz), 0.24, 0.26, 0.9, 4.3, DEEP_BLUE)
			_block(Vector3(east + 0.16, 0.0, pz), 0.36, 0.4, 4.3, 4.55, CREAM)
			_block(Vector3(east + 0.1, 0.0, pz), 0.24, 0.26, 5.3, 8.4, DEEP_BLUE)
		for k: int in 3:
			var pz: float = c.z + e * (door_half + 0.85 + k * 1.0)
			_figure(Vector3(east + 0.14, 5.4, pz), EAST, 1.7, FIGURES[(k + 2) % FIGURES.size()].lerp(BLUE, 0.5))
			_kudu(Vector3(east + 0.25, 7.5, pz), EAST, 0.42, PINK)
			_block(Vector3(east + 0.08, 0.0, pz), 0.12, 0.6, 1.4, 3.7, DEEP_BLUE.darkened(0.3), LATTICE)
		_block(Vector3(east + 0.12, 0.0, c.z + e * door_half), 0.34, 0.34, 0.0, 9.0, GOLD_PAINT, GILT)
	_block(Vector3(c.x - 0.9, 0.0, c.z), deep * 2.0 - 1.8, door_half * 2.0, 0.0, 8.5, Color(0.36, 0.2, 0.11), WOOD)
	_block(Vector3(c.x, 0.0, c.z), deep * 2.0, door_half * 2.0, 8.5, 9.4, BLUE)
	for y: float in [0.0, 4.55, 9.15]: # plinth and the two great cornices
		var col: Color = CREAM if y > 0.0 else Color(0.55, 0.5, 0.45)
		for e: float in [-1.0, 1.0]:
			_block(Vector3(east + 0.18, 0.0, c.z + e * (half + door_half) * 0.5), 0.5, half - door_half + 0.4, y, y + 0.3, col)
	for i: int in 11:
		_kudu(Vector3(east + 0.46, 9.42, c.z - half + 0.4 + i * (half * 2.0 - 0.8) / 10.0), EAST, 0.36, PINK if i % 2 == 0 else TEAL)
	# Seven storeys, each a little smaller than the one below.
	var y: float = 9.45
	var hw: float = half - 0.15
	var hd: float = deep - 0.15
	for tier: int in 7:
		var tall: float = 3.0 - tier * 0.22
		_block(c, hd * 2.0, hw * 2.0, y, y + tall, [PINK, TEAL, BLUE.lightened(0.1)][tier % 3])
		for way: float in [-1.0, 1.0]:
			_storey_face(Vector3(c.x, 0.0, c.z), Vector3(way, 0.0, 0.0), hw, hd, y, tall, way > 0.0, tier)
			_storey_face(Vector3(c.x, 0.0, c.z), Vector3(0.0, 0.0, way), hd, hw, y, tall, false, tier + 1)
		y += tall
		hw *= 0.9
		hd *= 0.89
	# The barrel roof with its great end arches and row of gilt pots.
	var rise: float = 2.6
	for i: int in 8:
		var a0: float = PI * i / 8.0
		var a1: float = PI * (i + 1) / 8.0
		var p0: Vector3 = Vector3(c.x + cos(a0) * hd * 1.1, y + pow(sin(a0), 0.7) * rise, c.z)
		var p1: Vector3 = Vector3(c.x + cos(a1) * hd * 1.1, y + pow(sin(a1), 0.7) * rise, c.z)
		var side: Vector3 = Vector3(0.0, 0.0, hw)
		_quad(_trim, p0 - side, p0 + side, p1 + side, p1 - side, [RED, GREEN, GOLD_PAINT, TEAL][i % 4])
		for e: float in [-1.0, 1.0]:
			var foot: Vector3 = Vector3(c.x, y, c.z + hw * e)
			_quad(_trim, foot, foot, p1 + side * e, p0 + side * e, PINK)
	for e: float in [-1.0, 1.0]:
		_kudu(Vector3(c.x, y + 0.2, c.z + (hw + 0.2) * e), Vector3(0.0, 0.0, e), hd * 0.8, GOLD_PAINT)
	_kind = GILT
	for i: int in 7:
		var at: Vector3 = Vector3(c.x, y + rise, c.z + hw * 0.8 * (i - 3) / 3.0)
		_dome(at, 0.28, 0.6, GOLD_PAINT)
		_box(_trim, Vector3(at.x, 0.0, at.z), Vector3(0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.05), at.y + 0.55, at.y + 1.5, GOLD_PAINT)
	_kind = STUCCO
	faces.append_array(_ring_faces(c, deep, half))

func _ring_faces(c: Vector3, hx: float, hz: float) -> PackedVector3Array:
	var ring: Array[Vector3] = [Vector3(c.x - hx, 0.0, c.z - hz), Vector3(c.x + hx, 0.0, c.z - hz),
		Vector3(c.x + hx, 0.0, c.z + hz), Vector3(c.x - hx, 0.0, c.z + hz)]
	var tris: PackedVector3Array = PackedVector3Array()
	for i: int in 4:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		tris.append_array(PackedVector3Array([a, b, b + Vector3.UP * 4.0, a, b + Vector3.UP * 4.0, a + Vector3.UP * 4.0]))
	return tris

## White weathered walls along the side road and Arcot Road; a gilt gate before the tower door.
func _walls_and_gate(front: Vector3) -> void:
	var gate_z: float = front.z - 2.0
	for span: Array in [[front.z - 11.0, gate_z - 2.0], [gate_z + 2.0, front.z + 11.0]]:
		var z0: float = span[0]
		var z1: float = span[1]
		var mid: Vector3 = Vector3(front.x, 0.0, (z0 + z1) * 0.5)
		_block(mid, 0.35, z1 - z0, 0.0, 3.3, WHITE_PAINT, WHITEWASH)
		_block(mid, 0.45, z1 - z0, 3.3, 3.42, CREAM.darkened(0.2), WHITEWASH)
		faces.append_array(_ring_faces(mid, 0.2, (z1 - z0) * 0.5))
	var south: Vector3 = Vector3(front.x - 9.0, 0.0, front.z + 11.0)
	_block(south, 18.0, 0.35, 0.0, 2.5, WHITE_PAINT, WHITEWASH)
	faces.append_array(_ring_faces(south, 9.0, 0.2))
	# The gate: two leaves of gilt bars under an arched, spiked top.
	var gold: Color = Color(0.78, 0.62, 0.2)
	var x: float = front.x
	for i: int in 27:
		var t: float = i / 26.0
		var z: float = gate_z - 1.95 + 3.9 * t
		var top: float = 3.2 + sin(t * PI) * 0.75
		_block(Vector3(x, 0.0, z), 0.07, 0.06, 0.15, top, gold, GILT)
		_kind = GILT
		_pyramid(Vector3(x, top, z), Vector3(0.06, 0.0, 0.0), Vector3(0.0, 0.0, 0.06), 0.24, gold)
		_kind = STUCCO
	for y: float in [0.2, 1.4, 2.9]:
		_block(Vector3(x, 0.0, gate_z), 0.1, 3.9, y, y + 0.12, gold, GILT)
	_block(Vector3(x + 0.04, 0.0, gate_z), 0.04, 3.9, 0.3, 1.4, gold.darkened(0.25), LATTICE)
	faces.append_array(_ring_faces(Vector3(x, 0.0, gate_z), 0.15, 2.0))

## The two-storey hall with carved window hoods and gilt pots along its roof, facing south.
func _hall(c: Vector3) -> void:
	var wide: float = 16.0 # along Arcot Road
	var deep: float = 5.6
	var h: float = 8.4
	var south: float = c.z + deep * 0.5
	_kind = STUCCO
	_box(_trim, Vector3(c.x, 0.0, c.z), Vector3(wide * 0.5, 0.0, 0.0), Vector3(0.0, 0.0, deep * 0.5), 0.0, h, CREAM)
	_box(_trim, Vector3(c.x + wide * 0.5 - 1.6, 0.0, c.z + 0.08), Vector3(1.62, 0.0, 0.0), Vector3(0.0, 0.0, deep * 0.5), 0.0, h + 0.05,
		PINK.lightened(0.2))
	for y: float in [3.8, h - 0.25]:
		_box(_trim, Vector3(c.x, 0.0, south + 0.15), Vector3(wide * 0.5 + 0.15, 0.0, 0.0), Vector3(0.0, 0.0, 0.2), y, y + 0.28, WHITE_PAINT)
	for i: int in 5:
		var x: float = c.x - wide * 0.5 + 1.7 + i * 2.95
		for floor_y: float in [1.0, 4.9]:
			_block(Vector3(x, 0.0, south + 0.04), 1.3, 0.08, floor_y, floor_y + 1.7, Color(0.4, 0.2, 0.12), LATTICE)
			for e: float in [-0.74, 0.74]:
				_block(Vector3(x + e, 0.0, south + 0.1), 0.16, 0.2, floor_y - 0.1, floor_y + 1.85, BLUE.lightened(0.2))
			_block(Vector3(x, 0.0, south + 0.15), 1.9, 0.34, floor_y - 0.25, floor_y - 0.1, WHITE_PAINT)
			_block(Vector3(x, 0.0, south + 0.2), 2.0, 0.44, floor_y + 1.85, floor_y + 2.02, BLUE.lightened(0.2))
			_kudu(Vector3(x, floor_y + 2.02, south + 0.4), SOUTH, 0.46, GOLD_PAINT)
	# The end facing the side road.
	var end: float = c.x + wide * 0.5 + 0.06
	for z: float in [c.z - 1.2, c.z + 1.4]:
		for floor_y: float in [1.0, 4.9]:
			_block(Vector3(end, 0.0, z), 0.08, 1.2, floor_y, floor_y + 1.7, Color(0.4, 0.2, 0.12), LATTICE)
			_block(Vector3(end + 0.14, 0.0, z), 0.4, 1.8, floor_y + 1.85, floor_y + 2.02, BLUE.lightened(0.2))
			_kudu(Vector3(end + 0.35, floor_y + 2.02, z), EAST, 0.44, GOLD_PAINT)
	# The painted panel between the floors, and the roof frieze.
	_kudu(Vector3(c.x + wide * 0.5 - 1.6, 6.7, south + 0.3), SOUTH, 0.8, TEAL)
	_figure(Vector3(c.x + wide * 0.5 - 1.6, 4.4, south + 0.3), SOUTH, 2.0, GOLD_PAINT)
	_block(Vector3(c.x, 0.0, south - 0.2), wide, 0.4, h, h + 0.7, GOLD_PAINT.darkened(0.1))
	for i: int in 22:
		var x: float = c.x - wide * 0.5 + 0.4 + i * (wide - 0.8) / 21.0
		_kind = GILT
		_dome(Vector3(x, h + 0.7, south - 0.2), 0.2, 0.42, GOLD_PAINT)
		_pyramid(Vector3(x, h + 1.08, south - 0.2), Vector3(0.05, 0.0, 0.0), Vector3(0.0, 0.0, 0.05), 0.28, GOLD_PAINT)
		_kind = STUCCO
	faces.append_array(_ring_faces(c, wide * 0.5, deep * 0.5))

func _police_booth(at: Vector3) -> void:
	_block(at, 3.2, 1.8, 0.0, 0.5, Color(0.5, 0.48, 0.45), WHITEWASH)
	_block(at, 3.0, 1.6, 0.5, 2.9, Color(0.66, 0.16, 0.12))
	for i: int in 9:
		_block(at + Vector3(-1.2 + i * 0.3, 0.0, 0.82), 0.04, 0.05, 1.1, 2.3, WHITE_PAINT)
	_block(at, 3.4, 2.1, 2.9, 3.05, STEEL_PAINT, SHEET)
	_panel(at + Vector3(0.0, 2.35, 0.92), SOUTH, 3.0, 0.62, 3)
	_panel(at + Vector3(0.0, 3.08, 0.95), SOUTH, 3.2, 0.9, 5)
	faces.append_array(_ring_faces(at, 1.6, 0.9))

func _street_sign(at: Vector3) -> void:
	for e: float in [-1.0, 1.0]:
		_block(at + Vector3(e, 0.0, 0.0), 0.09, 0.09, 0.0, 3.0, STEEL_PAINT, SHEET)
	_panel(at + Vector3(0.0, 1.75, 0.07), SOUTH, 2.4, 0.95, 4)

## Board `i` of arcot_corner.png, its bottom centre at `at`.
func _panel(at: Vector3, out: Vector3, w: float, tall: float, i: int) -> void:
	var half: Vector3 = Vector3(out.z, 0.0, -out.x) * (w * 0.5)
	var u: float = float(i % 4) * 0.25
	var v: float = float(i / 4) * 0.5
	var p: Array[Vector3] = [at - half + Vector3.UP * tall, at + half + Vector3.UP * tall, at + half, at - half]
	var uv: Array[Vector2] = [Vector2(u, v), Vector2(u + 0.25, v), Vector2(u + 0.25, v + 0.5), Vector2(u, v + 0.5)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_boards.set_color(Color.WHITE)
		_boards.set_uv(uv[k])
		_boards.add_vertex(p[k])

## A short length of tarred road past the temple door, with kerbs and a centre line.
func _side_road(front: Vector3) -> void:
	var x: float = front.x + 3.6
	_block(Vector3(x, 0.0, -565.0), 6.2, 70.0, -0.1, 0.03, Color(0.24, 0.24, 0.25), WHITEWASH)
	for i: int in 17:
		_block(Vector3(x, 0.0, -598.0 + i * 4.0), 0.12, 2.0, 0.03, 0.04, WHITE_PAINT)
	# The tar from this junction up to the foot of the bridge.
	var start: float = front.x + 6.5
	var finish: float = -3330.5
	_block(Vector3((start + finish) * 0.5, 0.0, -559.0), finish - start, 8.4, -0.1, 0.02, Color(0.24, 0.24, 0.25), WHITEWASH)

## A two-storey stall on the corner: counter, sheet awning, board, balustraded balcony, flags.
func _stall(s: Dictionary, i: int) -> void:
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var paint: Color = [CREAM, Color(0.86, 0.82, 0.62), Color(0.66, 0.76, 0.6)][i % 3]
	_block(c - Vector3(0.0, 0.0, d * 0.5 + 0.6), w, d - 1.2, 0.0, 7.2, paint)
	_block(c - Vector3(0.0, 0.0, 0.6), w, 1.2, 3.5, 3.7, paint.darkened(0.2)) # balcony floor
	for e: float in [-1.0, 1.0]:
		_block(c + Vector3(e * (w * 0.5 - 0.12), 0.0, -0.6), 0.24, 1.2, 0.0, 3.5, paint)
	_block(c - Vector3(0.0, 0.0, 1.15), w - 0.4, 0.06, 0.0, 2.9, Color(0.16, 0.11, 0.08), LATTICE) # the dim shop
	_block(c - Vector3(0.0, 0.0, 0.35), w - 1.2, 0.6, 0.0, 1.05, Color(0.55, 0.57, 0.6), SHEET) # steel counter
	for k: int in 12:
		_block(c + Vector3(-w * 0.5 + 0.8 + k * 0.38, 0.0, -0.35), 0.22, 0.3, 1.05, 1.28 + 0.06 * (k % 3),
			FIGURES[(k + i) % FIGURES.size()])
	_panel(c + Vector3(0.0, 2.7, 0.08), SOUTH, w - 0.15, 1.15, [0, 1, 2][i % 3])
	if i == 2:
		_panel(c + Vector3(0.0, 1.9, -0.05), SOUTH, w - 1.4, 0.7, 7)
	for k: int in int(w / 0.28): # balustrade
		_block(c + Vector3(-w * 0.5 + 0.18 + k * 0.28, 0.0, -0.1), 0.09, 0.09, 3.9, 4.65, WHITE_PAINT)
	_block(c - Vector3(0.0, 0.0, 0.1), w, 0.18, 4.65, 4.8, WHITE_PAINT)
	for k: int in 3: # upper windows
		_block(c + Vector3((k - 1) * 1.7, 0.0, -1.18), 1.0, 0.08, 4.3, 6.1, Color(0.35, 0.18, 0.12), LATTICE)
	var back: float = c.z - 1.4
	_kind = SHEET
	_quad(_trim, Vector3(c.x - w * 0.5, 6.4, c.z + 0.35), Vector3(c.x + w * 0.5, 6.4, c.z + 0.35),
		Vector3(c.x + w * 0.5, 7.3, back), Vector3(c.x - w * 0.5, 7.3, back), Color(0.28, 0.24, 0.24))
	_kind = STUCCO
	# Pennant flags strung along the front, swinging in the wind.
	var flags: int = int(w / 0.42)
	for k: int in flags:
		var x: float = c.x - w * 0.5 + 0.1 + k * 0.42
		var y: float = 2.68 - sin(PI * (k + 0.5) / flags) * 0.22
		_sway = 1.0
		_quad(_trim, Vector3(x + 0.15, y - 0.4, c.z + 0.4), Vector3(x + 0.17, y - 0.4, c.z + 0.4), Vector3(x + 0.32, y, c.z + 0.4),
			Vector3(x, y, c.z + 0.4), RED if k % 2 == 0 else WHITE_PAINT)
		_sway = 0.0
	faces.append_array(_ring_faces(c - Vector3(0.0, 0.0, d * 0.5), w * 0.5, d * 0.5))
