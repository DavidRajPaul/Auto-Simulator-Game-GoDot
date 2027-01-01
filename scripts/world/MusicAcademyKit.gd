class_name MusicAcademyKit
extends SathyamKit
## Music Academy flyover (flyovers.json "music") on Cathedral Road: twin one-way decks with a red
## patterned facia, two grey rails, a black-and-white median and painted columns, and the buildings
## along both sides in street order. All names and art are our own.

const FACIA_RED: Color = Color(0.62, 0.24, 0.18)
const STUCCO: Color = Color(0.86, 0.82, 0.72)
const POST_GREY: Color = Color(0.68, 0.68, 0.66)
const COLUMN: Color = Color(0.17, 0.33, 0.27)
const FRAME_IRON: Color = Color(0.24, 0.25, 0.27)
const GLASS_BLUE: Color = Color(0.12, 0.3, 0.52)
const NET: Color = Color(0.12, 0.46, 0.36)
## Mark kind to sign cell (tools/art/make_music_art.py).
const BOARDS_AT: Dictionary = {"grace": 16, "commerce": 17, "tyres": 18, "academy": 19, "hotel": 20, "lodge": 21,
	"bank": 22, "school": 23, "diner": 24, "glasstower": 25, "samson": 26}
const QUOTE_CELL: int = 27 ## cells 27-29: the painted boards along the school wall

func begin() -> void:
	super.begin()
	prefix = "MusicAcademy"
	sheet = "res://assets/textures/music_signs.png"
	twin = true

## One outer side of a deck: kerb, patterned facia, posts and rails; walled to the ground on ramps.
func edge(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, run: float, seg: float, solid_below: float) -> void:
	var ia: Vector3 = a + la * half
	var ib: Vector3 = b + lb * half
	var oa: Vector3 = a + la * (half + 0.3)
	var ob: Vector3 = b + lb * (half + 0.3)
	var curb: Vector3 = Vector3.UP * 0.24
	var tone: Color = Color(0.14, 0.14, 0.15) if int(run / 1.5) % 2 == 0 else ARCH_WHITE
	_quad(_trim, ia + curb, ib + curb, ib, ia, tone)
	_quad(_trim, ia + curb, ib + curb, ob + curb, oa + curb, tone)
	# The red facia, in two shades to read as a pattern, with a cream stripe every three metres.
	var drop: Vector3 = Vector3.UP * 0.9
	var low: bool = minf(a.y, b.y) < solid_below
	var shade: Color = FACIA_RED if int(run / 0.75) % 2 == 0 else FACIA_RED.darkened(0.18)
	_quad(_trim, oa - drop, ob - drop, ob + curb, oa + curb, shade)
	var fwd: Vector3 = (b - a).normalized()
	var along: float = 3.0 - fposmod(run, 3.0)
	while along <= seg:
		var p: Vector3 = oa.lerp(ob, along / maxf(seg, 0.01)) + la * 0.02
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.1, la * 0.03, maxf(p.y - 0.9, 0.0), p.y + 0.24, STUCCO, false)
		along += 3.0
	if low:
		var da: Vector3 = Vector3(oa.x, maxf(a.y - 0.9, 0.0), oa.z)
		var db: Vector3 = Vector3(ob.x, maxf(b.y - 0.9, 0.0), ob.z)
		_quad(_trim, Vector3(oa.x, 0.0, oa.z), Vector3(ob.x, 0.0, ob.z), db, da, BLOCK.darkened(0.12))
		faces.append_array(PackedVector3Array([oa - Vector3.UP * a.y, ob - Vector3.UP * b.y, ob, oa - Vector3.UP * a.y, ob, oa]))
	else:
		_quad(_trim, a + la * (half * 0.8) - drop, b + lb * (half * 0.8) - drop, ob - drop, oa - drop, STUCCO.darkened(0.3))
	for y: float in [0.72, 1.06]:
		_beam(ia + la * 0.16 + Vector3.UP * y, ib + lb * 0.16 + Vector3.UP * y, 0.05, POST_GREY)
	along = POST_M - fposmod(run, POST_M)
	while along <= seg:
		var p: Vector3 = ia.lerp(ib, along / maxf(seg, 0.01)) + la * 0.16
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.13, la * 0.13, p.y, p.y + 1.2, POST_GREY.lightened(0.08), false)
		along += POST_M
	faces.append_array(PackedVector3Array([ia, ib, ib + Vector3.UP * RAIL_H, ia, ib + Vector3.UP * RAIL_H, ia + Vector3.UP * RAIL_H]))

## The kerb between the two directions, in black and white blocks.
func median(a: Vector3, b: Vector3, run: float) -> void:
	var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
	var fwd: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	for i: int in int(seg / 1.2) + 1:
		var t: float = (i * 1.2 + fposmod(-run, 1.2)) / maxf(seg, 0.01)
		if t > 1.0:
			continue
		var p: Vector3 = a.lerp(b, t)
		var tone: Color = Color(0.12, 0.12, 0.13) if int((run + i * 1.2) / 1.2) % 2 == 0 else ARCH_WHITE
		_box(_trim, Vector3(p.x, 0.0, p.z), fwd * 0.6, side * 0.18, p.y, p.y + 0.3, tone, false)

## A fat round column painted dark green, under a cross head.
func flared_pier(at: Vector3, left: Vector3, top: float, half: float) -> void:
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var head: float = maxf(top - 1.3, 0.5)
	_prism8(base, 1.15, 0.0, head, COLUMN)
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	_box(_trim, base, left * (half * 0.85), fwd * 0.9, head, top - 0.6, STUCCO.darkened(0.22))

func _board_of(kind: String, c: Vector3, right: Vector3, out: Vector3, w: float, y: float, off: float) -> void:
	_board(c + out * off + Vector3.UP * y, right * minf(w * 0.4, 5.6), minf(w * 0.1, 1.4), int(BOARDS_AT[kind]))

func _painted(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float, floors: int, paint: Color) -> void:
	_body(c, right, out, w, d, h, paint)
	_windows(c, right, out, w, floors, 3.2, 0.3)

func _slab(c: Vector3, right: Vector3, out: Vector3, w: float, y: float, reach: float, col: Color) -> void:
	_box(_trim, c + out * reach, right * (w * 0.5), out * reach, y, y + 0.25, col)

## A glass block: dark blue wall with pale floor bands and mullions.
func _curtain(c: Vector3, right: Vector3, out: Vector3, w: float, d: float, h: float) -> void:
	_body(c, right, out, w, d, h, Color(0.74, 0.76, 0.76))
	_glazing(c, right * (w * 0.47), out, 3.8, h - 0.6, maxi(2, int((h - 4.0) / 3.4)), GLASS_BLUE)
	for i: int in maxi(3, int(w / 3.0)) + 1:
		_box(_trim, c + right * (w / maxi(3, int(w / 3.0)) * i - w * 0.5) + out * 0.16, right * 0.08, out * 0.06, 3.6, h,
			Color(0.78, 0.8, 0.82), false)

## A low wall with pillars; `paint` for the wall and `cap` for the pillars.
func _wall(c: Vector3, right: Vector3, out: Vector3, w: float, h: float, paint: Color, cap: Color) -> void:
	_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, h, paint)
	for i: int in int(w / 4.0) + 1:
		_box(_trim, c + right * (i * 4.0 - w * 0.5) - out * 0.2, right * 0.24, out * 0.32, 0.0, h + 0.35, cap)

func _gate(c: Vector3, right: Vector3, out: Vector3) -> void:
	_box(_trim, c + out * 0.04, right * 2.0, out * 0.05, 0.1, 2.9, FRAME_IRON, false)
	for i: int in 9:
		_box(_trim, c + right * (i * 0.46 - 1.84) + out * 0.12, right * 0.04, out * 0.03, 2.9, 3.25, FRAME_IRON, false)

func _side(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var kind: String = str(s["kind"])
	match kind:
		"gatewall":
			_wall(c, right, out, w, 3.0, Color(0.76, 0.7, 0.6), Color(0.86, 0.42, 0.24))
			_gate(c, right, out)
		"grace":
			_curtain(c, right, out, w, d, 19.0)
			_box(_trim, c + out * 0.2, right * (w * 0.5), out * 0.2, 16.4, 19.2, Color(0.34, 0.12, 0.14))
			_board_of(kind, c, right, out, w, 17.6, 0.5)
		"siteframe":
			# Steel going up behind corrugated sheets.
			for i: int in int(w / 1.2):
				_box(_trim, c + right * (i * 1.2 - w * 0.5 + 0.6), right * 0.58, out * 0.05, 0.0, 3.0,
					Color(0.38, 0.2, 0.18).lightened(0.06 * (i % 2)), false)
			for i: int in 5:
				var x: float = w * (i / 4.0 - 0.5) * 0.9
				for z: float in [1.4, d * 0.8]:
					_box(_trim, c + right * x - out * z, right * 0.1, out * 0.1, 0.0, 16.0, FRAME_IRON, false)
			for y: float in [4.2, 8.0, 11.8, 15.6]:
				for z: float in [1.4, d * 0.8]:
					_beam(c - right * (w * 0.45) - out * z + Vector3.UP * y, c + right * (w * 0.45) - out * z + Vector3.UP * y, 0.08, FRAME_IRON)
		"commerce":
			_painted(c, right, out, w, d, 13.5, 3, Color(0.88, 0.8, 0.66))
			_box(_trim, c + out * 0.2 - right * (w * 0.28), right * (w * 0.2), out * 0.2, 3.6, 9.6, Color(0.7, 0.14, 0.12))
			_glazing(c + right * (w * 0.18), right * (w * 0.14), out, 4.0, 12.6, 3, GLASS_BLUE)
			_board_of(kind, c, right, out, w, 12.2, 0.4)
		"tyres":
			_painted(c, right, out, w, d, 14.0, 3, ARCH_WHITE)
			_slab(c, right, out, w, 7.6, 0.6, Color(0.7, 0.16, 0.14))
			_glazing(c, right * (w * 0.42), out, 3.6, 7.0, 1, PANE)
			_board_of(kind, c, right, out, w, 9.0, 0.5)
			# The tall red-and-white price pillar by the kerb.
			_box(_trim, c + right * (w * 0.42) + out * 1.2, right * 0.7, out * 0.18, 0.0, 6.2, Color(0.76, 0.14, 0.12))
			_board(c + right * (w * 0.42) + out * 1.42 + Vector3.UP * 4.6, right * 0.65, 0.55, int(BOARDS_AT[kind]))
		"netted":
			_painted(c, right, out, w, d, 15.5, 4, Color(0.7, 0.68, 0.62))
			_quad(_trim, c + out * 0.5 - right * (w * 0.48) + Vector3.UP * 16.0, c + out * 0.5 + right * (w * 0.1) + Vector3.UP * 16.0,
				c + out * 0.5 + right * (w * 0.1) + Vector3.UP * 3.6, c + out * 0.5 - right * (w * 0.48) + Vector3.UP * 3.6, NET)
		"oldflats":
			_painted(c, right, out, w, d, 12.0, 3, Color(0.72, 0.68, 0.56))
			for f: int in 3:
				_slab(c, right, out, w, 3.6 + f * 3.2, 0.5, Color(0.5, 0.46, 0.4))
		"academy":
			# The concert hall: a white front with a deep canopy on columns, its name across it,
			# and the stone lattice compound wall.
			var back: Vector3 = c - out * 3.5
			_body(back, right, out, w * 0.9, d - 3.5, 13.0, ARCH_WHITE)
			for i: int in 9:
				_prism8(c + right * (w * (i / 8.0 - 0.5) * 0.82) - out * 1.6, 0.3, 0.0, 9.4, ARCH_WHITE)
			_box(_trim, c - out * 2.6, right * (w * 0.46), out * 1.6, 9.4, 10.4, ARCH_WHITE)
			_box(_trim, c - out * 2.5, right * (w * 0.46), out * 1.5, 10.4, 10.7, Color(0.2, 0.3, 0.56))
			_glazing(back, right * (w * 0.38), out, 3.6, 8.6, 2, PANE)
			_board(c - out * 0.95 + Vector3.UP * 9.9, right * 7.0, 0.75, int(BOARDS_AT[kind]))
			var stone: Color = Color(0.66, 0.65, 0.6)
			_box(_trim, c, right * (w * 0.5), out * 0.22, 0.0, 0.7, stone)
			_box(_trim, c, right * (w * 0.5), out * 0.22, 2.2, 2.45, stone)
			for i: int in int(w / 0.8) + 1:
				var wide: float = 0.3 if i % 4 == 0 else 0.08
				_box(_trim, c + right * (i * 0.8 - w * 0.5), right * wide, out * 0.16, 0.7, 2.2, stone, false)
		"tower":
			# The tall glass office tower beyond TTK Road.
			_curtain(c, right, out, w, d, 44.0)
			_box(_trim, c - out * (d * 0.5), right * (w * 0.2), out * (d * 0.3), 44.0, 48.0, Color(0.76, 0.78, 0.8))
			_box(_trim, c + out * 0.3 + right * (w * 0.5), right * 0.5, out * 0.5, 0.0, 45.0, Color(0.6, 0.26, 0.2))
		"mural":
			# A painted compound wall: blocks of bright colour.
			var paints: Array[Color] = [Color(0.12, 0.6, 0.78), Color(0.92, 0.5, 0.16), Color(0.7, 0.2, 0.5),
				Color(0.95, 0.78, 0.18), Color(0.2, 0.62, 0.36)]
			_box(_trim, c - out * 0.25, right * (w * 0.5), out * 0.25, 0.0, 3.0, paints[0])
			for i: int in int(w / 1.6):
				var at: Vector3 = c + right * (i * 1.6 - w * 0.5 + 0.8) + out * 0.03
				var tall: float = 0.9 + 0.5 * ((i * 7) % 4)
				for v: Vector3 in [at - right * 0.8, at + right * 0.8, at + Vector3.UP * tall]:
					_trim.set_color(paints[1 + i % 4])
					_trim.add_vertex(v)
		"hotel":
			# The hotel stands back behind its slatted gate: a tall white block.
			var back: Vector3 = c - out * 6.0
			_painted(back, right, out, w * 0.7, d - 6.0, 31.0, 8, ARCH_WHITE)
			for f: int in 8:
				_slab(back, right, out, w * 0.7, 3.8 + f * 3.2, 0.3, Color(0.8, 0.8, 0.78))
			for k: int in 6:
				_box(_trim, c - right * (w * 0.3), right * (w * 0.2), out * 0.05, 0.3 + k * 0.4, 0.5 + k * 0.4, ARCH_WHITE, false)
				_box(_trim, c + right * (w * 0.32), right * (w * 0.18), out * 0.05, 0.3 + k * 0.4, 0.5 + k * 0.4, ARCH_WHITE, false)
			_box(_trim, c + right * (w * 0.08), right * 0.2, out * 0.2, 0.0, 4.4, FRAME_IRON)
			_board(c + right * (w * 0.08) + out * 0.24 + Vector3.UP * 5.2, right * 3.2, 0.9, int(BOARDS_AT[kind]))
		"lodge":
			var back: Vector3 = c - out * 3.0
			_painted(back, right, out, w, d - 3.0, 14.0, 3, Color(0.86, 0.76, 0.56))
			_slab(back, right, out, w, 13.8, 0.7, Color(0.62, 0.28, 0.2))
			_wall(c, right, out, w, 1.6, STUCCO, Color(0.62, 0.28, 0.2))
			_board_of(kind, c, right, out, w * 0.8, 2.4, 0.3)
		"samson":
			_painted(c, right, out, w, d, 14.0, 3, Color(0.5, 0.52, 0.56))
			_glazing(c, right * (w * 0.4), out, 0.4, 3.4, 1, PANE)
			_board_of(kind, c, right, out, w, 4.2, 0.5)
		"bank":
			_painted(c, right, out, w, d, 16.0, 4, ARCH_WHITE)
			_board_of(kind, c, right, out, w, 4.1, 0.5)
		"bamboo":
			# A white compound wall, a guarded gate and a stand of bamboo.
			_wall(c, right, out, w, 2.6, ARCH_WHITE, ARCH_WHITE)
			_gate(c + right * (w * 0.2), right, out)
			_box(_trim, c + right * (w * 0.36) - out * 1.6, right * 1.1, out * 1.1, 0.0, 2.6, Color(0.2, 0.4, 0.3))
			for i: int in 22:
				var at: Vector3 = c - right * (w * 0.45 - i * 0.42) - out * (0.9 + 0.35 * ((i * 5) % 3))
				var top: Vector3 = at + Vector3.UP * (5.0 + 0.5 * ((i * 3) % 4)) + right * (0.2 * ((i % 3) - 1))
				_beam(at, top, 0.06, Color(0.42, 0.52, 0.2))
				_pyramid(top - Vector3.UP * 2.2, right * 0.7, out * 0.7, 2.8, Color(0.24, 0.46, 0.18))
		"school":
			_painted(c, right, out, w, d, 22.0, 6, ARCH_WHITE)
			for f: int in 6:
				_slab(c, right, out, w, 3.6 + f * 3.2, 0.4, STUCCO)
			var red: Color = Color(0.6, 0.14, 0.12)
			_box(_trim, c - out * 0.5, right * 0.14, out * 0.12, 22.0, 25.0, red)
			_box(_trim, c - out * 0.5, right * 0.8, out * 0.1, 23.7, 24.0, red)
			_board_of(kind, c, right, out, w, 3.3, 0.6)
		"diner":
			# A restaurant behind its railing and forecourt.
			var back: Vector3 = c - out * 5.0
			_painted(back, right, out, w * 0.8, d - 5.0, 8.4, 1, Color(0.84, 0.8, 0.72))
			_slab(back, right, out, w * 0.8, 8.2, 0.8, Color(0.66, 0.16, 0.12))
			_board_of(kind, back, right, out, w, 7.0, 0.9)
			_box(_trim, c, right * (w * 0.5), out * 0.05, 1.0, 1.1, FRAME_IRON, false)
			for i: int in int(w / 0.5) + 1:
				_box(_trim, c + right * (i * 0.5 - w * 0.5), right * 0.025, out * 0.025, 0.0, 1.4, FRAME_IRON, false)
		"quotes":
			# The school's long white wall with its painted boards; a gabled chapel behind the
			# deeper stretch.
			_wall(c, right, out, w, 2.5, ARCH_WHITE, STUCCO)
			for i: int in int(w / 8.0):
				var x: float = i * 8.0 - w * 0.5 + 6.0
				_board(c + right * x + out * 0.1 + Vector3.UP * 1.35, right * 2.5, 0.62, QUOTE_CELL + i % 3)
			for i: int in int(w / 1.4):
				_box(_trim, c + right * (i * 1.4 - w * 0.5 + 0.7) - out * 0.25, right * 0.03, out * 0.03, 2.5, 3.5, FRAME_IRON, false)
			if d > 12.0:
				var hall: Vector3 = c - out * (d * 0.65)
				var stone: Color = Color(0.86, 0.8, 0.68)
				_box(_trim, hall, right * 7.0, out * 5.0, 0.0, 8.5, stone)
				_pyramid(hall + Vector3.UP * 8.5, right * 7.4, out * 5.4, 5.0, Color(0.62, 0.26, 0.18))
				_box(_trim, hall + right * 8.4, right * 1.5, out * 1.5, 0.0, 15.0, stone)
				_pyramid(hall + right * 8.4 + Vector3.UP * 15.0, right * 1.7, out * 1.7, 4.0, Color(0.62, 0.26, 0.18))
		"glasstower":
			_curtain(c, right, out, w, d, 27.0)
			_box(_trim, c + out * 0.5, right * (w * 0.5), out * 0.5, 3.4, 5.0, STUCCO)
			_board_of(kind, c, right, out, w, 4.2, 1.05)
	faces.append_array(_front_faces(c, right, out, w, d))
