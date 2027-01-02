class_name BazullaKit
extends ArcotKit
## Bazulla flyover (flyovers.json "bazulla"): the black corner showroom, three buildings from the
## owner's views, houses along both sides, the median fence with its banners, white arches over
## the railway and the barrier where the outbound arm leaves the map.

const BANNER_CELL: int = 24
const NAME_CELL: int = 28
const LANE_OFF: float = 6.0 ## usman_road.SERVICE_OFF
const ONWARD_M: float = 45.0
const TAR: Color = Color(0.43, 0.43, 0.45)
const BLACK: Color = Color(0.09, 0.095, 0.11)
const YELLOW: Color = Color(0.93, 0.68, 0.08)
const ARCH_WHITE: Color = Color(0.92, 0.91, 0.87)

var banners: int = 0
var arches: int = 0
var _lace: SurfaceTool
var _fence_run: float = 0.0

## Call first, then the fence, arches and barrier, then finish().
func begin() -> void:
	_trim = _begin()
	_panes = _begin()
	_lamps = _begin()
	_boards = _begin()
	_hoards = _begin()
	_lace = _begin()
	_rng.seed = 2701

## One piece of the yellow steel fence from a to b, with a banner on both faces now and then.
func fence(a: Vector3, b: Vector3) -> void:
	var fwd: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x).normalized()
	var length: float = a.distance_to(b)
	for y: float in [0.35, 1.15]:
		_beam(a + Vector3.UP * y, b + Vector3.UP * y, 0.035, YELLOW)
	for i: int in maxi(1, roundi(length / 1.0)):
		var p: Vector3 = a.lerp(b, (i + 0.5) / maxi(1, roundi(length / 1.0)))
		_beam(p, p + Vector3.UP * 1.2, 0.035, YELLOW)
		_beam(p - side * 0.3 + Vector3.UP * 0.05, p + side * 0.3 + Vector3.UP * 0.05, 0.05, BLACK)
	_fence_run += length
	if _fence_run >= 9.0 and length > 2.0:
		_fence_run = 0.0
		banners += 1
		var mid: Vector3 = (a + b) * 0.5
		var half: Vector3 = (b - a) * minf(1.1 / length, 0.5)
		for way: float in [-1.0, 1.0]:
			var at: Vector3 = mid + side * (0.05 * way) + Vector3.UP * 0.5
			_board(at, half * -way, 0.6, BANNER_CELL + banners % 4)

## A bowstring arch with hangers over one deck edge; `edge` follows the deck, so a bend is safe.
func arch(edge: PackedVector3Array, rise: float) -> void:
	arches += 1
	var last: Vector3 = edge[0]
	for i: int in range(1, edge.size()):
		var t: float = float(i) / (edge.size() - 1)
		var next: Vector3 = edge[i] + Vector3.UP * (rise * 4.0 * t * (1.0 - t))
		_beam(last, next, 0.28, ARCH_WHITE)
		if i < edge.size() - 1 and i % 2 == 0:
			_beam(edge[i], next, 0.07, ARCH_WHITE.darkened(0.1))
		last = next

## Concrete blocks across the end of a deck; `out` points off the end.
func barrier(at: Vector3, out: Vector3, half: float) -> void:
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	for i: int in 5:
		var p: Vector3 = at + right * ((i - 2.0) * half * 0.42)
		_box(_trim, p, right * (half * 0.18), out * 0.3, at.y, at.y + 0.75, YELLOW if i % 2 == 0 else BLACK)
	_box(_trim, at, right * half, out * 0.06, at.y + 1.0, at.y + 1.6, ARCH_WHITE)
	_board(at - out * 0.08 + Vector3.UP * 1.05, right * -(half * 0.6), 0.5, BANNER_CELL + 3)
	var l: Vector3 = at + right * half
	var r: Vector3 = at - right * half
	faces.append_array(PackedVector3Array([l, r, r + Vector3.UP * 2.0, l, r + Vector3.UP * 2.0, l + Vector3.UP * 2.0]))

## The lane west of the arm's landing run (scenery past the map's edge, not on the road graph).
func lane(tail: Array) -> void:
	for i: int in range(1, tail.size()):
		var a: Vector3 = Vector3(float(tail[i - 1][0]), 0.05, float(tail[i - 1][2]))
		var b: Vector3 = Vector3(float(tail[i][0]), 0.05, float(tail[i][2]))
		var fwd: Vector3 = (b - a).normalized()
		var west: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
		_box(_trim, (a + b) * 0.5 + west * LANE_OFF, west * 2.5, fwd * (a.distance_to(b) * 0.5), 0.0, 0.08, TAR)
		if i == tail.size() - 1: # the road carries on south of the landing
			var on: Vector3 = fwd * (ONWARD_M * 0.5)
			_box(_trim, b + on, west * 2.5, on, 0.0, 0.08, TAR)
			_box(_trim, b + on + west * LANE_OFF, west * 2.5, on, 0.0, 0.08, TAR)

func finish(info: Dictionary) -> void:
	for s: Dictionary in info.get("shops", []) as Array:
		_house(s)
		frontages += 1
	if info.has("showroom"):
		_showroom(info["showroom"] as Dictionary)
	if info.has("apartment"):
		_block(info["apartment"] as Dictionary, 6, Color(0.66, 0.63, 0.6), NAME_CELL + 1, false)
	if info.has("glass"):
		_block(info["glass"] as Dictionary, 7, Color(0.78, 0.8, 0.8), NAME_CELL + 2, true)
	if info.has("inn"):
		_block(info["inn"] as Dictionary, 4, Color(0.34, 0.27, 0.22), NAME_CELL + 3, false)
	_plaster = ShaderMaterial.new()
	_plaster.shader = load("res://assets/shaders/bridge_pbr.gdshader") as Shader
	_commit("BazullaWalls", _trim, _plaster)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.vertex_color_use_as_albedo = true
	glass.vertex_color_is_srgb = true
	glass.roughness = 0.12
	glass.metallic = 0.5
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("BazullaGlass", _panes, glass)
	var lit: StandardMaterial3D = StandardMaterial3D.new()
	lit.albedo_color = Color(0.34, 0.3, 0.24)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.76, 0.45)
	lit.emission_energy_multiplier = 0.0
	lit.cull_mode = BaseMaterial3D.CULL_DISABLED
	_commit("BazullaLit", _lamps, lit)
	_lit.append(lit)
	for entry: Array in [["BazullaSigns", _boards, "res://assets/textures/bazulla_signs.png"],
			["BazullaHoardings", _hoards, "res://assets/textures/arcot_billboards.png"],
			["BazullaLattice", _lace, "res://assets/textures/bazulla_lattice.png"]]:
		var picture: Texture2D = load(entry[2]) as Texture2D
		_commit(entry[0], entry[1], _material(picture, picture, 0.6, 0.0))

## The black cube: lit shop floor, glazed first floor, a band of white line-work and roof plant.
func _showroom(s: Dictionary) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var mid: Vector3 = c - out * (d * 0.5)
	_box(_trim, mid, right * (w * 0.5), out * (d * 0.5), 0.0, 17.0, BLACK)
	_box(_trim, mid, right * (w * 0.5 + 0.25), out * (d * 0.5 + 0.25), 17.0, 17.5, BLACK.lightened(0.08))
	_box(_trim, mid + right * (w * 0.2), right * 3.0, out * 3.0, 17.5, 19.6, Color(0.45, 0.46, 0.47))
	for face: Array in [[c, out, right, w], [mid + right * (w * 0.5), right, -out, d], [mid - right * (w * 0.5), -right, out, d]]:
		var o: Vector3 = face[1]
		var r: Vector3 = face[2]
		var span: float = face[3]
		var at: Vector3 = (face[0] as Vector3) + o * 0.05
		var bays: int = maxi(1, int(span / 3.0))
		for b: int in bays:
			var p: Vector3 = at + r * (span / bays * (b + 0.5) - span * 0.5)
			_pane(_lamps, p, r * (span / bays * 0.45), 0.2, 3.1)
			_pane(_lamps if b % 3 != 1 else _panes, p, r * (span / bays * 0.47), 4.9, 7.8)
			_box(_trim, p + r * (span / bays * 0.5), r * 0.05, o * 0.05, 0.0, 8.0, ARCH_WHITE, false)
		var half: Vector3 = r * (span * 0.5)
		var lace_u: float = span / 20.0
		_uv_quad(_lace, [at + o * 0.05 - half + Vector3.UP * 13.6, at + o * 0.05 + half + Vector3.UP * 13.6,
			at + o * 0.05 + half + Vector3.UP * 8.6, at + o * 0.05 - half + Vector3.UP * 8.6], Rect2(0.0, 0.0, lace_u, 1.0), false)
		_board(at + o * 0.35 + Vector3.UP * 3.25, r * minf(span * 0.22, 3.2), 1.5, NAME_CELL)
		_box(_trim, at, r * (span * 0.5), o * 0.3, 3.1, 3.25, BLACK.lightened(0.15))
	faces.append_array(_front_faces(c, right, out, w, d))

## A tall building: window grid (or curtain glass), balconies, a name over the entrance.
func _block(s: Dictionary, floors: int, paint: Color, cell: int, glazed: bool) -> void:
	var out: Vector3 = Vector3(float(s["ox"]), 0.0, float(s["oz"])).normalized()
	var right: Vector3 = Vector3(out.z, 0.0, -out.x)
	var c: Vector3 = Vector3(float(s["x"]), 0.0, float(s["z"]))
	var w: float = float(s["w"])
	var d: float = float(s["d"])
	var h: float = SHOP_H + FLOOR_H * (floors - 1)
	_box(_trim, c - out * (d * 0.5), right * (w * 0.5), out * (d * 0.5), 0.0, h, paint)
	_box(_trim, c - out * (d * 0.5), right * (w * 0.2), out * (d * 0.2), h, h + 2.4, paint.darkened(0.1))
	var bays: int = maxi(2, int(w / 2.8))
	var bay: float = w / bays
	for f: int in floors:
		var y: float = 0.2 if f == 0 else SHOP_H + FLOOR_H * (f - 1)
		_box(_trim, c + out * 0.1, right * (w * 0.5), out * 0.1, y + FLOOR_H - 0.16, y + FLOOR_H, paint.darkened(0.25))
		for b: int in bays:
			var at: Vector3 = c + right * (bay * (b + 0.5) - w * 0.5) + out * 0.04
			if glazed:
				_pane(_lamps if _rng.randf() < 0.18 else _panes, at, right * (bay * 0.47), y + 0.15, y + FLOOR_H - 0.25)
				_box(_trim, at - right * (bay * 0.5), right * 0.05, out * 0.06, y, y + FLOOR_H, Color(0.25, 0.42, 0.72), false)
			else:
				_pane(_lamps if _rng.randf() < 0.22 else _panes, at, right * (bay * 0.26), y + 0.9, y + 2.4)
				_box(_trim, at + out * 0.22, right * (bay * 0.36), out * 0.25, y + 2.45, y + 2.55, SHADE)
				if f > 0 and b % 3 == 1:
					_box(_trim, at + out * 0.45, right * (bay * 0.45), out * 0.45, y + 0.05, y + 0.95, paint.lightened(0.18))
	_board(c + out * 0.5 + Vector3.UP * 3.15, right * minf(w * 0.32, 3.6), 1.25, cell)
	for i: int in int(w / 1.4) + 1:
		_box(_trim, c + out * 1.3 + right * (i * 1.4 - w * 0.5), right * 0.05, out * 0.05, 0.0, 1.7, FRAME, false)
	faces.append_array(_front_faces(c, right, out, w, d))

## A square bar from a to b (any direction).
func _beam(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var dir: Vector3 = (b - a).normalized()
	var s: Vector3 = dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized() * r
	var t: Vector3 = dir.cross(s).normalized() * r
	var ring: Array[Vector3] = [s + t, -s + t, -s - t, s - t]
	for i: int in 4:
		_quad(_trim, a + ring[i], b + ring[i], b + ring[(i + 1) % 4], a + ring[(i + 1) % 4], col)
