class_name Flyover
extends Node3D
## Raised flyover decks from data/world/flyovers.json (tools/osm/build_flyover.py): road surface,
## lane paint, parapets, ramp walls, piers and collision. Two meshes, always loaded.

const DRAW_LIFT: float = 0.075 ## Drawn surface above the collision deck (ground asphalt is 0.06).
const SLAB_M: float = 0.7
const PARAPET_H: float = 0.9
const PARAPET_W: float = 0.3
const SOLID_BELOW_M: float = 3.0 ## Ramps lower than this are walled down to the ground.
const PIER_EVERY_M: float = 24.0
const ASPHALT: Color = Color(0.31, 0.31, 0.32)
const PAINT: Color = Color(0.88, 0.88, 0.86)
const CONCRETE: Color = Color(0.66, 0.64, 0.6)
const BAND: Color = Color(0.85, 0.68, 0.18)
const DARK: Color = Color(0.16, 0.16, 0.17)

var _decks: Array[Dictionary] = [] # {pts: PackedVector3Array, half: float}
var _graph: RoadGraph
var _faces: PackedVector3Array = PackedVector3Array()
var pier_count: int = 0

## Decks as {edge, w, pts}; empty when the world has no flyover file.
static func read(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(path):
		return out
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	for d: Dictionary in data["decks"]:
		var pts: PackedVector3Array = PackedVector3Array()
		for p: Array in d["pts"]:
			pts.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
		out.append({"edge": int(d["edge"]), "w": float(d["w"]), "pts": pts})
	return out

func build(path: String, graph: RoadGraph, road_material: Material) -> void:
	_graph = graph
	for d: Dictionary in read(path):
		_decks.append({"pts": d["pts"], "half": float(d["w"]) * 0.5})
	if _decks.is_empty():
		return
	var road: SurfaceTool = SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: SurfaceTool = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _decks.size():
		_deck(i, road, body)
	_add_mesh("Deck", road, road_material)
	var concrete: StandardMaterial3D = StandardMaterial3D.new()
	concrete.vertex_color_use_as_albedo = true
	concrete.roughness = 0.9
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Structure", body, concrete)
	var holder: StaticBody3D = StaticBody3D.new()
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_faces)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	holder.add_child(col)
	add_child(holder)

func _add_mesh(mesh_name: String, st: SurfaceTool, material: Material) -> void:
	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = st.commit()
	mi.material_override = material
	add_child(mi)

func _deck(index: int, road: SurfaceTool, body: SurfaceTool) -> void:
	var pts: PackedVector3Array = _decks[index]["pts"]
	var half: float = _decks[index]["half"]
	var lift: Vector3 = Vector3.UP * (DRAW_LIFT + 0.004 * float(index % 4)) # no z-fight where arms merge
	var run: float = 0.0
	var since_pier: float = PIER_EVERY_M * 0.5
	for k: int in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]
		var b: Vector3 = pts[k]
		var la: Vector3 = _left(pts, k - 1)
		var lb: Vector3 = _left(pts, k)
		var seg: float = Vector2(b.x - a.x, b.z - a.z).length()
		_quad(road, a + la * half + lift, b + lb * half + lift, b - lb * half + lift, a - la * half + lift, ASPHALT, 0.0)
		_face_quad(a + la * half, b + lb * half, b - lb * half, a - la * half)
		var paint_lift: Vector3 = lift + Vector3.UP * 0.012
		for side: float in [-1.0, 1.0]:
			_strip(road, a, b, la, lb, side * (half - 0.25), 0.12, paint_lift)
		if fposmod(run, 8.0) < 4.0:
			_strip(road, a, b, la, lb, 0.0, 0.12, paint_lift)
		run += seg
		for side: float in [-1.0, 1.0]:
			var ea: Vector3 = a + la * (side * half)
			var eb: Vector3 = b + lb * (side * half)
			var oa: Vector3 = a + la * (side * (half + PARAPET_W))
			var ob: Vector3 = b + lb * (side * (half + PARAPET_W))
			# No wall across the other carriageway where two arms of the flyover meet.
			if maxf(a.y, b.y) < 0.25 or _on_other_deck(index, (ea + eb) * 0.5):
				continue
			var up: Vector3 = Vector3.UP * PARAPET_H
			var band: Vector3 = Vector3.UP * 0.18
			_quad(body, ea, eb, eb + up, ea + up, CONCRETE)
			_quad(body, oa, ob, ob + up - band, oa + up - band, CONCRETE)
			_quad(body, oa + up - band, ob + up - band, ob + up, oa + up, BAND if k % 2 == 0 else DARK)
			_quad(body, ea + up, eb + up, ob + up, oa + up, CONCRETE)
			_face_quad(ea, eb, eb + up, ea + up)
			var down_a: float = a.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
			var down_b: float = b.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
			_quad(body, oa - Vector3.UP * down_a, ob - Vector3.UP * down_b, ob, oa, CONCRETE.darkened(0.12))
			if minf(a.y, b.y) < SOLID_BELOW_M:
				_face_quad(oa - Vector3.UP * down_a, ob - Vector3.UP * down_b, ob, oa)
		if minf(a.y, b.y) >= SOLID_BELOW_M:
			var drop: Vector3 = Vector3.UP * SLAB_M
			_quad(body, a + la * (half + PARAPET_W) - drop, b + lb * (half + PARAPET_W) - drop,
				b - lb * (half + PARAPET_W) - drop, a - la * (half + PARAPET_W) - drop, CONCRETE.darkened(0.3))
		since_pier += seg
		if since_pier >= PIER_EVERY_M and b.y > 3.5 and pier_clear(Vector2(b.x, b.z)):
			since_pier = 0.0
			_pier(body, b, lb, b.y - SLAB_M)

## Piers stay off every road that runs on the ground.
func pier_clear(p: Vector2) -> bool:
	if _graph == null:
		return true
	for e: RoadGraph.Edge in _graph.edges:
		for i: int in range(1, e.points.size()):
			var a: Vector3 = e.points[i - 1]
			var b: Vector3 = e.points[i]
			if maxf(a.y, b.y) > 1.0 or absf(a.x - p.x) > 80.0 or absf(a.z - p.y) > 80.0:
				continue
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, Vector2(a.x, a.z), Vector2(b.x, b.z))
			if q.distance_to(p) < e.width * 0.5 + 1.2:
				return false
	return true

func _pier(st: SurfaceTool, at: Vector3, left: Vector3, top: float) -> void:
	pier_count += 1
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	_box(st, base, left * 0.7, fwd * 0.55, 0.0, top - 0.6, CONCRETE.darkened(0.08))
	_box(st, base, left * 2.4, fwd * 0.65, top - 0.6, top, CONCRETE)
	_box(st, base, left * 0.73, fwd * 0.58, 0.0, 0.9, BAND)

func _box(st: SurfaceTool, c: Vector3, rx: Vector3, rz: Vector3, y0: float, y1: float, col: Color) -> void:
	var ring: Array[Vector3] = [c + rx + rz, c + rx - rz, c - rx - rz, c - rx + rz]
	for i: int in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		_quad(st, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1, col)
		_face_quad(p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1)

func _on_other_deck(index: int, p: Vector3) -> bool:
	for j: int in _decks.size():
		if j == index:
			continue
		var pts: PackedVector3Array = _decks[j]["pts"]
		var half: float = _decks[j]["half"]
		for k: int in range(1, pts.size()):
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, pts[k - 1], pts[k])
			if absf(q.y - p.y) < 1.2 and Vector2(q.x - p.x, q.z - p.z).length() < half - 0.1:
				return true
	return false

static func _left(pts: PackedVector3Array, k: int) -> Vector3:
	var d: Vector3 = pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
	d.y = 0.0
	d = d.normalized()
	return Vector3(d.z, 0.0, -d.x)

func _strip(st: SurfaceTool, a: Vector3, b: Vector3, la: Vector3, lb: Vector3, off: float, w: float, lift: Vector3) -> void:
	_quad(st, a + la * (off + w * 0.5) + lift, b + lb * (off + w * 0.5) + lift,
		b + lb * (off - w * 0.5) + lift, a + la * (off - w * 0.5) + lift, PAINT, 2.0)

func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind: float = 0.0) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_color(col)
		st.set_uv(Vector2(kind, 0.0))
		st.add_vertex(v)

func _face_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_faces.append_array(PackedVector3Array([a, b, c, a, c, d]))
