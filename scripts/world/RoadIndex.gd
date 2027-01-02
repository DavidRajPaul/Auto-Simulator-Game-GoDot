class_name RoadIndex
extends RefCounted
## Which road a point of the drawn carriageway belongs to (data/world/road_graph.json), for the
## street shader: arterials are better kept, and tyre tracks, paving joints, kerb dust and trench
## scars follow the road. Built once before the first chunk; read-only afterwards, so chunk
## builds on worker threads can share it. See docs/CHENNAI_ROADS.md.

const CELL_M: float = 64.0
## Arterials are resurfaced more often. A factor on the road condition, never above 1, so it can
## only take potholes away from a road, never add one.
const CLASS_CARE: Dictionary = {"trunk": 0.62, "motorway": 0.62, "primary": 0.62, "secondary": 0.78, "tertiary": 0.9}
## A point further than this beyond a road's half width belongs to no road.
const REACH_M: float = 6.0

var _a: PackedVector2Array = PackedVector2Array()
var _b: PackedVector2Array = PackedVector2Array()
var _width: PackedFloat32Array = PackedFloat32Array()
var _lanes: PackedInt32Array = PackedInt32Array()
var _care: PackedFloat32Array = PackedFloat32Array()
var _cells: Dictionary = {}

## Missing or unreadable graph → an empty index: roads then draw without direction or class.
static func load_graph(path: String) -> RoadIndex:
	var out: RoadIndex = RoadIndex.new()
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var data: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for e: Dictionary in data.get("edges", []):
		var pts: Array = e["pts"]
		for i: int in pts.size() - 1:
			out.add(Vector2(float(pts[i][0]), float(pts[i][1])), Vector2(float(pts[i + 1][0]), float(pts[i + 1][1])),
				float(e["w"]), int(e["lf"]) + int(e["lb"]), str(e["c"]))
	return out

func add(a: Vector2, b: Vector2, width: float, lanes: int, road_class: String) -> void:
	if a.distance_squared_to(b) < 0.01:
		return
	var id: int = _a.size()
	_a.append(a)
	_b.append(b)
	_width.append(width)
	_lanes.append(clampi(lanes, 1, 8))
	_care.append(float(CLASS_CARE.get(road_class, 1.0)))
	var pad: float = width * 0.5 + REACH_M
	var lo: Vector2 = a.min(b) - Vector2(pad, pad)
	var hi: Vector2 = a.max(b) + Vector2(pad, pad)
	for i: int in range(floori(lo.x / CELL_M), floori(hi.x / CELL_M) + 1):
		for j: int in range(floori(lo.y / CELL_M), floori(hi.y / CELL_M) + 1):
			var key: Vector2i = Vector2i(i, j)
			var list: PackedInt32Array = _cells.get(key, PackedInt32Array())
			list.append(id)
			_cells[key] = list

## The segment whose carriageway is nearest `p`, or -1.
func nearest(p: Vector2) -> int:
	var best: int = -1
	var best_d: float = REACH_M
	for id: int in _cells.get(Vector2i(floori(p.x / CELL_M), floori(p.y / CELL_M)), PackedInt32Array()):
		var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, _a[id], _b[id])) - _width[id] * 0.5
		if d < best_d:
			best_d = d
			best = id
	return best

## Condition factor for the road at `p` (1 off any road).
func care(p: Vector2) -> float:
	var id: int = nearest(p)
	return 1.0 if id < 0 else _care[id]

func half_lanes(id: int) -> float:
	return float(_lanes[id]) * 0.5

## (metres along the road, lanes left / right of its centre line) of `p` against segment `id`.
func lane_coords(id: int, p: Vector2) -> Vector2:
	var dir: Vector2 = (_b[id] - _a[id]).normalized()
	var lane_w: float = _width[id] / float(_lanes[id])
	return Vector2(p.dot(dir), (p - _a[id]).dot(dir.orthogonal()) / lane_w)
