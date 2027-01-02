class_name ShowroomKit
extends Node3D
## The T. Nagar showrooms beside the Usman Road flyover (data/world/flyovers.json "usman", from
## tools/osm/usman_road.py): tall shops with their own shapes, drawn in four meshes (walls, glass,
## signs, trim). Names, emblems and façades are our own (tools/art/make_usman_art.py).

const GROUND_M: float = 4.4
const FLOOR_M: float = 3.5
const BAY_M: float = 3.6
const PLAIN: int = 15
const DISPLAY: int = 11
const SAREE: int = 12
const NECKLACE: int = 13
## cell: façade atlas cell; trim: piers and cornices; wall: side and back paint; glass: shiny.
const STYLES: Dictionary = {
	"grid": {"cell": 0, "trim": Color(0.93, 0.93, 0.91), "wall": Color(0.9, 0.9, 0.88), "glass": true, "pier": 0.45},
	"arch": {"cell": 1, "trim": Color(0.84, 0.64, 0.24), "wall": Color(0.35, 0.45, 0.72), "glass": false, "pier": 0.2},
	"sails": {"cell": 2, "trim": Color(0.93, 0.94, 0.95), "wall": Color(0.62, 0.64, 0.68), "glass": true, "pier": 0.0},
	"lattice": {"cell": 3, "trim": Color(0.84, 0.66, 0.26), "wall": Color(0.92, 0.9, 0.84), "glass": false, "pier": 0.3},
	"victorian": {"cell": 4, "trim": Color(0.93, 0.91, 0.85), "wall": Color(0.66, 0.34, 0.26), "glass": false, "pier": 0.35},
	"classic": {"cell": 5, "trim": Color(0.96, 0.92, 0.78), "wall": Color(0.92, 0.86, 0.72), "glass": false, "pier": 0.35},
	"diamond": {"cell": 6, "trim": Color(0.93, 0.89, 0.8), "wall": Color(0.82, 0.74, 0.64), "glass": true, "pier": 0.0},
	"gold": {"cell": 7, "trim": Color(0.92, 0.8, 0.55), "wall": Color(0.76, 0.62, 0.42), "glass": false, "pier": 0.25},
	"tower": {"cell": 2, "trim": Color(0.92, 0.92, 0.9), "wall": Color(0.82, 0.8, 0.74), "glass": true, "pier": 0.3},
	"arcade": {"cell": 9, "trim": Color(0.95, 0.9, 0.78), "wall": Color(0.93, 0.87, 0.75), "glass": false, "pier": 0.35},
	"steps": {"cell": 10, "trim": Color(0.94, 0.94, 0.92), "wall": Color(0.9, 0.9, 0.88), "glass": true, "pier": 0.25},
	"porthole": {"cell": 14, "trim": Color(0.86, 0.74, 0.55), "wall": Color(0.8, 0.68, 0.5), "glass": false, "pier": 0.0},
	"tiles": {"cell": 15, "trim": Color(0.72, 0.34, 0.2), "wall": Color(0.93, 0.89, 0.78), "glass": false, "pier": 0.3},
}
const STONE: int = 8
const ROOF_TILE: Color = Color(0.62, 0.27, 0.17)
const ROOF_RED: Color = Color(0.66, 0.16, 0.12)
const STEEL: Color = Color(0.3, 0.31, 0.33)
const CANOPY: Array[Color] = [Color(0.7, 0.1, 0.12), Color(0.12, 0.3, 0.55), Color(0.85, 0.62, 0.1), Color(0.1, 0.42, 0.3)]

var faces: PackedVector3Array = PackedVector3Array() ## Collision: the auto stops at a shop front.
var count: int = 0
var _walls: SurfaceTool
var _glass: SurfaceTool
var _signs: SurfaceTool
var _trim: SurfaceTool
var _lit: Array[StandardMaterial3D] = []

func build(shops: Array) -> void:
	if shops.is_empty():
		return
	_walls = _begin()
	_glass = _begin()
	_signs = _begin()
	_trim = _begin()
	for s: Dictionary in shops:
		_shop(s)
		count += 1
	var atlas: Texture2D = load("res://assets/textures/usman_facades.png") as Texture2D
	var glow: Texture2D = load("res://assets/textures/usman_facades_lit.png") as Texture2D
	var board: Texture2D = load("res://assets/textures/usman_signs.png") as Texture2D
	var wall: StandardMaterial3D = _material(atlas, glow, 0.85, 0.0)
	var glass: StandardMaterial3D = _material(atlas, glow, 0.14, 0.45)
	var sign_mat: StandardMaterial3D = _material(board, board, 0.6, 0.0)
	_commit("ShopWalls", _walls, wall)
	_commit("ShopGlass", _glass, glass)
	_commit("ShopSigns", _signs, sign_mat)
	var trim: StandardMaterial3D = StandardMaterial3D.new()
	trim.vertex_color_use_as_albedo = true
	trim.vertex_color_is_srgb = true
	trim.roughness = 0.75
	trim.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("ShopTrim", _trim, trim)

## Signs, billboards and lit windows bloom at night and in rain (AGENTS.md "Signs glow").
func set_night(minute: float, raining: bool) -> void:
	for m: StandardMaterial3D in _lit:
		m.emission_energy_multiplier = SignGlow.energy(minute, raining) * 1.1

func _material(picture: Texture2D, glow: Texture2D, roughness: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_texture = picture
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	SignGlow.material(m, glow)
	_lit.append(m)
	return m

static func _begin() -> SurfaceTool:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _commit(mesh_name: String, st: SurfaceTool, material: Material) -> void:
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = st.commit()
	mi.material_override = material
	add_child(mi)

func _shop(s: Dictionary) -> void:
	var style: Dictionary = STYLES[str(s["style"])]
	var kind: String = str(s["style"])
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x) # the viewer's right, facing the shop
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var h: float = float(s["h"])
	var cell: int = style["cell"]
	var wall_col: Color = style["wall"]
	var trim_col: Color = style["trim"]
	var face: SurfaceTool = _glass if bool(style["glass"]) else _walls
	var fl: Vector3 = c - right * (w * 0.5)
	var fr: Vector3 = c + right * (w * 0.5)
	var bl: Vector3 = fl - out * d
	var br: Vector3 = fr - out * d
	var floors: int = maxi(1, roundi((h - GROUND_M) / FLOOR_M))
	var floor_h: float = (h - GROUND_M) / floors
	var bays: int = maxi(2, roundi(w / BAY_M))
	var bay: Vector3 = right * (w / bays)
	# Front: a lit display floor, then one atlas cell per bay per floor.
	for b: int in bays:
		var at: Vector3 = fl + bay * b
		_cell(_glass, at, at + bay, 0.0, GROUND_M, DISPLAY, Color.WHITE)
		for f: int in floors:
			_cell(face, at, at + bay, GROUND_M + floor_h * f, GROUND_M + floor_h * (f + 1), cell, Color.WHITE)
	# Sides and back: plainer, the same height.
	for side: Array in [[bl, fl], [fr, br], [br, bl]]:
		var a: Vector3 = side[0]
		var b: Vector3 = side[1]
		var n: int = maxi(1, roundi(a.distance_to(b) / 4.5))
		var step: Vector3 = (b - a) / n
		for i: int in n:
			for f: int in floors + 1:
				var y0: float = 0.0 if f == 0 else GROUND_M + floor_h * (f - 1)
				var y1: float = GROUND_M if f == 0 else GROUND_M + floor_h * f
				_cell(_walls, a + step * i, a + step * (i + 1), y0, y1, PLAIN, wall_col)
	_flat(_trim, [fl, fr, br, bl], h, Color(0.45, 0.43, 0.4))
	_box(_trim, c - out * (d * 0.5), right * (w * 0.5 + 0.1), out * (d * 0.5 + 0.1), h, h + 0.7, wall_col, false)
	# Depth: piers between bays, a ledge at every floor, a canopy over the doors.
	var pier: float = style["pier"]
	if pier > 0.0:
		for b: int in bays + 1:
			_box(_trim, fl + bay * b + out * (pier * 0.5), right * 0.18, out * (pier * 0.5), GROUND_M, h + 0.4, trim_col)
	for f: int in floors + 1:
		_box(_trim, c + out * 0.16, right * (w * 0.5 + 0.15), out * 0.16, GROUND_M + floor_h * f - 0.12,
			GROUND_M + floor_h * f + 0.08, trim_col)
	var canopy: Color = CANOPY[int(s["sign"]) % CANOPY.size()]
	_quad(_trim, fl + Vector3.UP * 4.0, fr + Vector3.UP * 4.0, fr + out * 1.5 + Vector3.UP * 3.45, fl + out * 1.5 + Vector3.UP * 3.45, canopy)
	_quad(_trim, fl + out * 1.5 + Vector3.UP * 3.45, fr + out * 1.5 + Vector3.UP * 3.45, fr + out * 1.5 + Vector3.UP * 3.1,
		fl + out * 1.5 + Vector3.UP * 3.1, canopy.darkened(0.25))
	# The name board over the ground floor, and a big one on a steel frame on the roof.
	var sign_i: int = int(s["sign"])
	var board_w: float = minf(w * 0.86, 15.0)
	_sign(c + out * 0.75, right, board_w, 4.15, sign_i)
	var roof_w: float = minf(w * 0.92, 20.0)
	_sign(c - out * 0.3, right, roof_w, h + 1.6, sign_i)
	for x: float in [-0.45, -0.15, 0.15, 0.45]:
		var foot: Vector3 = c - out * 0.5 + right * (roof_w * x)
		_box(_trim, foot, right * 0.08, out * 0.08, h, h + 1.6 + roof_w * 0.25, STEEL)
		_box(_trim, foot + out * 0.9, right * 0.06, out * 0.3, h + 1.35, h + 1.5, STEEL) # its spotlight arm
	_extras(s, kind, c, out, right, w, d, h, trim_col)
	for pair: Array in [[fl, fr], [fr, br], [br, bl], [bl, fl]]:
		var a: Vector3 = pair[0]
		var b: Vector3 = pair[1]
		faces.append_array(PackedVector3Array([a, b, b + Vector3.UP * 4.0, a, b + Vector3.UP * 4.0, a + Vector3.UP * 4.0]))

## What makes each shop its own shape.
func _extras(s: Dictionary, kind: String, c: Vector3, out: Vector3, right: Vector3, w: float, d: float,
		h: float, trim_col: Color) -> void:
	var fl: Vector3 = c - right * (w * 0.5)
	var fr: Vector3 = c + right * (w * 0.5)
	match kind:
		"sails": # tall white ribs that swell out like filled sails
			var ribs: int = 6
			for i: int in ribs:
				var x: Vector3 = fl + right * (w * (i + 0.5) / ribs)
				var bow: float = 1.2 + 1.0 * sin(PI * (i + 0.5) / ribs)
				for k: int in 10:
					var t0: float = k / 10.0
					var t1: float = (k + 1) / 10.0
					var a: Vector3 = x + out * (0.3 + sin(t0 * PI) * bow) + Vector3.UP * lerpf(GROUND_M + 0.4, h + 1.0, t0)
					var b: Vector3 = x + out * (0.3 + sin(t1 * PI) * bow) + Vector3.UP * lerpf(GROUND_M + 0.4, h + 1.0, t1)
					var half: Vector3 = right * (0.2 + 0.75 * sin((t0 + t1) * 0.5 * PI))
					_quad(_trim, a - half * 0.5, a + half * 0.5, b + half * 0.5, b - half * 0.5, trim_col)
		"tower": # a stone drum at one corner and a white lift shaft with a lit cap
			_drum(fl + out * 0.4, 3.4, h + 5.0, STONE)
			_dome(fl + out * 0.4 + Vector3.UP * (h + 5.0), 3.6, 2.0, trim_col)
			_box(_trim, fr - out * 2.0, right * 1.6, out * 1.8, 0.0, h + 7.0, Color(0.93, 0.93, 0.92))
			_sign(fr - out * 0.15, right, 3.0, h + 5.4, int(s["sign"]))
		"classic": # red pyramid roofs
			for x: float in [-0.3, 0.3]:
				_pyramid(c + right * (w * x) - out * 3.0 + Vector3.UP * h, right * 2.8, out * 2.8, 3.6, ROOF_RED)
		"tiles": # terracotta roofs and little turrets
			_quad(_trim, fl + out * 1.0 + Vector3.UP * h, fr + out * 1.0 + Vector3.UP * h,
				fr - out * 3.0 + Vector3.UP * (h + 2.4), fl - out * 3.0 + Vector3.UP * (h + 2.4), ROOF_TILE)
			for x: float in [-0.42, 0.42]:
				_pyramid(c + right * (w * x) - out * 1.0 + Vector3.UP * (h + 1.0), right * 1.3, out * 1.3, 3.0, ROOF_TILE)
		"victorian": # a clock-tower bay with a spire
			_box(_trim, c - out * 1.5, right * 2.0, out * 2.0, h, h + 4.0, Color(0.66, 0.3, 0.22))
			_pyramid(c - out * 1.5 + Vector3.UP * (h + 4.0), right * 2.3, out * 2.3, 4.5, Color(0.3, 0.32, 0.36))
			_box(_trim, c - out * 1.5, right * 0.06, out * 0.06, h + 8.5, h + 10.5, STEEL)
		"arch": # a parapet of small gilded domes
			for i: int in 4:
				_dome(fl + right * (w * (i + 0.5) / 4.0) - out * 1.0 + Vector3.UP * (h + 0.7), 1.3, 1.6, trim_col)
		"steps": # stepped back towers
			_box(_trim, c - out * 4.0, right * (w * 0.32), out * 3.0, h, h + 3.5, trim_col)
			_box(_trim, c - out * 4.5, right * (w * 0.18), out * 2.0, h + 3.5, h + 6.5, trim_col)
		"arcade": # one tall blind arch over the middle
			for i: int in 8:
				var a0: float = PI * i / 8.0
				var a1: float = PI * (i + 1) / 8.0
				var base: Vector3 = c + out * 0.5 + Vector3.UP * (h - 1.0)
				_quad(_trim, base + right * (cos(a0) * 4.0) + Vector3.UP * (sin(a0) * 4.0), base + right * (cos(a1) * 4.0) + Vector3.UP * (sin(a1) * 4.0),
					base + right * (cos(a1) * 3.3) + Vector3.UP * (sin(a1) * 3.3), base + right * (cos(a0) * 3.3) + Vector3.UP * (sin(a0) * 3.3), trim_col.darkened(0.2))
	# A painted billboard (a saree or a necklace, never a person) high on some fronts.
	if kind in ["diamond", "gold", "porthole", "lattice"]:
		var art: int = NECKLACE if kind in ["gold", "lattice"] else SAREE
		var bw: float = minf(w * 0.55, 9.0)
		var mid: Vector3 = c + out * 0.55
		_cell(_walls, mid - right * (bw * 0.5), mid + right * (bw * 0.5), h * 0.45, h * 0.45 + bw * 0.95, art, Color.WHITE)
	# A vertical blade sign standing out from one corner.
	if kind in ["gold", "grid", "porthole", "victorian"]:
		var at: Vector3 = fr + out * 0.25
		_box(_trim, at + out * 0.7, right * 0.12, out * 0.75, 5.2, minf(h - 1.0, 14.0), CANOPY[(int(s["sign"]) + 1) % CANOPY.size()])
		for face_dir: float in [-1.0, 1.0]:
			var x: Vector3 = right * (0.14 * face_dir)
			var u: Vector3 = out * (0.65 * face_dir)
			var mid: Vector3 = at + out * 0.7 + x
			_sign_uv(mid + u + Vector3.UP * 12.6, mid + u + Vector3.UP * 6.2, mid - u + Vector3.UP * 6.2, mid - u + Vector3.UP * 12.6,
				int(s["sign"]))

## A round tower wrapped in one atlas cell per bay.
func _drum(at: Vector3, r: float, h: float, cell: int) -> void:
	var sides: int = 12
	var floors: int = maxi(1, roundi(h / FLOOR_M))
	for i: int in sides:
		var a: Vector3 = at + Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides)) * r
		var b: Vector3 = at + Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides)) * r
		for f: int in floors:
			_cell(_walls, b, a, h * f / floors, h * (f + 1) / floors, cell, Color.WHITE)

func _dome(at: Vector3, r: float, tall: float, col: Color) -> void:
	for k: int in 3:
		var a0: float = PI * 0.5 * k / 3.0
		var a1: float = PI * 0.5 * (k + 1) / 3.0
		for i: int in 10:
			var p: Vector3 = Vector3(cos(TAU * i / 10), 0.0, sin(TAU * i / 10))
			var q: Vector3 = Vector3(cos(TAU * (i + 1) / 10), 0.0, sin(TAU * (i + 1) / 10))
			_quad(_trim, at + p * (r * cos(a0)) + Vector3.UP * (tall * sin(a0)), at + q * (r * cos(a0)) + Vector3.UP * (tall * sin(a0)),
				at + q * (r * cos(a1)) + Vector3.UP * (tall * sin(a1)), at + p * (r * cos(a1)) + Vector3.UP * (tall * sin(a1)), col)

func _pyramid(at: Vector3, rx: Vector3, rz: Vector3, tall: float, col: Color) -> void:
	var ring: Array[Vector3] = [at + rx + rz, at + rx - rz, at - rx - rz, at - rx + rz]
	var tip: Vector3 = at + Vector3.UP * tall
	for i: int in 4:
		for v: Vector3 in [ring[i], ring[(i + 1) % 4], tip]:
			_trim.set_color(col.darkened(0.08 * (i % 2)))
			_trim.add_vertex(v)

## Name board `i` of usman_signs.png, 4 : 1, centred on `mid` with its bottom at y.
func _sign(mid: Vector3, right: Vector3, width: float, y: float, i: int) -> void:
	var half: Vector3 = right * (width * 0.5)
	var at: Vector3 = Vector3(mid.x, y, mid.z)
	var tall: Vector3 = Vector3.UP * (width * 0.25)
	_sign_uv(at - half + tall, at - half, at + half, at + half + tall, i, true)

## Corners: the picture's (top-left, bottom-left, bottom-right, top-right).
func _sign_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, i: int, flat_board: bool = false) -> void:
	var u0: float = float(i % 2) * 0.5
	var v0: float = float(i / 2) * 0.125
	var uv: Array[Vector2] = [Vector2(u0, v0), Vector2(u0, v0 + 0.125), Vector2(u0 + 0.5, v0 + 0.125), Vector2(u0 + 0.5, v0)]
	if not flat_board: # a tall blade: the same board read downwards
		uv = [Vector2(u0, v0), Vector2(u0 + 0.5, v0), Vector2(u0 + 0.5, v0 + 0.125), Vector2(u0, v0 + 0.125)]
	var v: Array[Vector3] = [a, b, c, d]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_signs.set_color(Color.WHITE)
		_signs.set_uv(uv[k])
		_signs.add_vertex(v[k])

## One façade cell from a (left) to b (right) between heights y0 and y1.
func _cell(st: SurfaceTool, a: Vector3, b: Vector3, y0: float, y1: float, cell: int, col: Color) -> void:
	var inset: float = 1.0 / 1024.0
	var u0: float = float(cell % 4) * 0.25 + inset
	var v0: float = float(cell / 4) * 0.25 + inset
	var u1: float = u0 + 0.25 - inset * 2.0
	var v1: float = v0 + 0.25 - inset * 2.0
	var v: Array[Vector3] = [a + Vector3.UP * y1, b + Vector3.UP * y1, b + Vector3.UP * y0, a + Vector3.UP * y0]
	var uv: Array[Vector2] = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uv[k])
		st.add_vertex(v[k])

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.add_vertex(v)

func _box(st: SurfaceTool, c: Vector3, rx: Vector3, rz: Vector3, y0: float, y1: float, col: Color, capped: bool = true) -> void:
	var ring: Array[Vector3] = [c + rx + rz, c + rx - rz, c - rx - rz, c - rx + rz]
	for i: int in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		_quad(st, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1, col)
	if capped:
		_flat(st, [ring[0], ring[1], ring[2], ring[3]], y1, col.darkened(0.15))

func _flat(st: SurfaceTool, ring: Array, y: float, col: Color) -> void:
	var v: Array[Vector3] = []
	for p: Vector3 in ring:
		v.append(Vector3(p.x, y, p.z))
	_quad(st, v[0], v[1], v[2], v[3], col)
