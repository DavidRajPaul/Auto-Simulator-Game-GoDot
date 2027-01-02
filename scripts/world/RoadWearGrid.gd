class_name RoadWearGrid
extends RefCounted
## One chunk's road condition as the shader draws it (interpolated across each triangle), on a
## 2 m raster over the chunk's road triangles, which may reach past the chunk's own square.

const CELL_M: float = 2.0
const NONE: int = 255

var _origin: Vector2 = Vector2.ZERO
var _size: Vector2i = Vector2i.ZERO
var _cells: PackedByteArray = PackedByteArray()

## From a street mesh's own arrays (kind in UV.x, condition in UV.y). Pure data, so safe on a
## worker thread: reading the arrays back from the Mesh there can deadlock with the main thread.
static func from_arrays(verts: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array) -> RoadWearGrid:
	var out: RoadWearGrid = RoadWearGrid.new()
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in verts.size():
		if uvs[i].x < 0.5:
			lo = lo.min(Vector2(verts[i].x, verts[i].z))
			hi = hi.max(Vector2(verts[i].x, verts[i].z))
	if lo.x > hi.x:
		return out
	out._origin = lo
	out._size = Vector2i(ceili((hi.x - lo.x) / CELL_M) + 1, ceili((hi.y - lo.y) / CELL_M) + 1)
	out._cells.resize(out._size.x * out._size.y)
	out._cells.fill(NONE)
	for t: int in range(0, idx.size() - 2, 3):
		if uvs[idx[t]].x < 0.5:
			out._raster(verts, uvs, idx[t], idx[t + 1], idx[t + 2])
	return out

func _raster(verts: PackedVector3Array, uvs: PackedVector2Array, ia: int, ib: int, ic: int) -> void:
	var a: Vector2 = Vector2(verts[ia].x, verts[ia].z) - _origin
	var b: Vector2 = Vector2(verts[ib].x, verts[ib].z) - _origin
	var c: Vector2 = Vector2(verts[ic].x, verts[ic].z) - _origin
	var area: float = (b - a).cross(c - a)
	if absf(area) < 1e-6:
		return
	var lo: Vector2 = a.min(b).min(c) / CELL_M
	var hi: Vector2 = a.max(b).max(c) / CELL_M
	for j: int in range(maxi(0, floori(lo.y)), mini(_size.y - 1, floori(hi.y)) + 1):
		for i: int in range(maxi(0, floori(lo.x)), mini(_size.x - 1, floori(hi.x)) + 1):
			var p: Vector2 = Vector2(float(i) + 0.5, float(j) + 0.5) * CELL_M
			var wa: float = (b - p).cross(c - p) / area
			var wb: float = (c - p).cross(a - p) / area
			if wa < -0.02 or wb < -0.02 or wa + wb > 1.02:
				continue
			var value: float = uvs[ia].y * wa + uvs[ib].y * wb + uvs[ic].y * (1.0 - wa - wb)
			_cells[j * _size.x + i] = clampi(roundi(value * 254.0), 0, 254)

## Condition at (x, z), or -1 where this chunk draws no road.
func condition(x: float, z: float) -> float:
	var i: int = floori((x - _origin.x) / CELL_M)
	var j: int = floori((z - _origin.y) / CELL_M)
	if i < 0 or j < 0 or i >= _size.x or j >= _size.y:
		return -1.0
	var v: int = _cells[j * _size.x + i]
	return -1.0 if v == NONE else float(v) / 254.0
