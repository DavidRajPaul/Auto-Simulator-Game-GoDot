class_name WaterOceanMesh
extends RefCounted
## Exact clipped ocean polygon grid. One surface, shared border positions and world-space
## wave phases across cells. Keep the whole Bay as background scenery, not physics.
const GRID_M: float = 32.0
const MAX_CELLS: int = 16000

static func build(poly: PackedVector2Array, y: float, subdivide: bool = true) -> ArrayMesh:
	if poly.size() < 3:
		return null
	var low: Vector2 = poly[0]
	var high: Vector2 = poly[0]
	for p: Vector2 in poly:
		low = low.min(p)
		high = high.max(p)
	var lo: Vector2i = Vector2i((low / GRID_M).floor())
	var hi: Vector2i = Vector2i((high / GRID_M).ceil())
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shore_cache: Dictionary = {}
	if not subdivide or (hi.x - lo.x) * (hi.y - lo.y) > MAX_CELLS:
		_emit(st, poly, poly, y, shore_cache)
	else:
		for z: int in range(lo.y, hi.y):
			for x: int in range(lo.x, hi.x):
				var a: Vector2 = Vector2(x, z) * GRID_M
				var cell: PackedVector2Array = PackedVector2Array([a, a + Vector2(GRID_M, 0), a + Vector2(GRID_M, GRID_M), a + Vector2(0, GRID_M)])
				for part: PackedVector2Array in Geometry2D.intersect_polygons(poly, cell):
					_emit(st, part, poly, y, shore_cache)
	st.index()
	return st.commit()

static func _emit(st: SurfaceTool, part: PackedVector2Array, coast: PackedVector2Array, y: float, shore_cache: Dictionary) -> void:
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(part)
	for i: int in range(0, indices.size(), 3):
		var a: Vector2 = part[indices[i]]
		var b: Vector2 = part[indices[i + 1]]
		var c: Vector2 = part[indices[i + 2]]
		if (b - a).cross(c - a) > 0.0:
			var swap: Vector2 = b
			b = c
			c = swap
		for p: Vector2 in [a, b, c]:
			# Pin all polygon edges, including far map boundary. No water moves onto land.
			var shore: float = float(shore_cache.get(p, -1.0))
			if shore < 0.0:
				shore = INF
				for k: int in coast.size():
					var closest: Vector2 = Geometry2D.get_closest_point_to_segment(p, coast[k], coast[(k + 1) % coast.size()])
					shore = minf(shore, p.distance_to(closest))
				shore_cache[p] = shore
			st.set_uv(Vector2(shore, 4.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, y, p.y))
