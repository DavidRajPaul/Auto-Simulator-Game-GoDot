class_name MapEdgeWall
extends Node3D
## The visible map edge: a see-through golden kolam wall on the four sides of
## MapBoundaryGuard.BOX, with a glowing board where a road runs into it. It is only a
## marker (no collision); the guard does the warning and the return.

const SHADER: String = "res://shaders/map_edge_wall.gdshader"
const HEIGHT_M: float = 7.0
## A side is only drawn while the camera is this close to it (the shader fades out by 230 m).
const SHOW_M: float = 240.0
const BOARD_SHOW_M: float = 110.0
const BOARDS: int = 2
const CHECK_S: float = 0.25

var _walls: Array[MeshInstance3D] = []
var _boards: Array[Label3D] = []
## Where roads cross the edge, and the way into the city from there.
var crossings: Array[Vector3] = []
var _inward: Array[Vector3] = []
var _elapsed: float = CHECK_S

func _ready() -> void:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	mat.set_shader_parameter("wall_h", HEIGHT_M)
	var box: Rect2 = MapBoundaryGuard.BOX
	var mid: Vector2 = box.get_center()
	# North, south, west, east.
	for side: Array in [[Vector2(mid.x, box.position.y), box.size.x, 0.0], [Vector2(mid.x, box.end.y), box.size.x, 0.0],
			[Vector2(box.position.x, mid.y), box.size.y, PI * 0.5], [Vector2(box.end.x, mid.y), box.size.y, PI * 0.5]]:
		var q: QuadMesh = QuadMesh.new()
		q.size = Vector2(float(side[1]), HEIGHT_M)
		var wall: MeshInstance3D = MeshInstance3D.new()
		wall.mesh = q
		wall.material_override = mat
		wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wall.position = Vector3((side[0] as Vector2).x, HEIGHT_M * 0.5, (side[0] as Vector2).y)
		wall.rotation.y = float(side[2])
		wall.visible = false
		add_child(wall)
		_walls.append(wall)
	for i: int in BOARDS:
		var board: Label3D = Label3D.new()
		board.text = "விளையாட்டு எல்லை\nPLAY AREA ENDS"
		board.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		board.font = UIKit.title_font()
		board.font_size = 128
		board.pixel_size = 0.007
		board.outline_size = 24
		# Drawn after the see-through wall, or the wall paints over the letters.
		board.render_priority = 2
		board.outline_render_priority = 1
		board.outline_modulate = Color(0.16, 0.07, 0.02)
		# Just over 1 so the letters bloom without blurring.
		board.modulate = Color(1.25, 1.08, 0.7)
		SignGlow.label(board)
		board.double_sided = false
		board.visible = false
		add_child(board)
		_boards.append(board)
	SignalBus.road_graph_ready.connect(_find_crossings)
	if SignalBus.current_road_graph != null:
		_find_crossings(SignalBus.current_road_graph)

func _find_crossings(graph: RoadGraph) -> void:
	crossings.clear()
	_inward.clear()
	var box: Rect2 = MapBoundaryGuard.BOX
	for e: RoadGraph.Edge in graph.edges:
		for i: int in range(1, e.points.size()):
			var a: Vector3 = e.points[i - 1]
			var b: Vector3 = e.points[i]
			if MapBoundaryGuard.inside(a) == MapBoundaryGuard.inside(b):
				continue
			var out: Vector3 = b if MapBoundaryGuard.inside(a) else a
			var at: Vector3 = a.lerp(b, 0.5)
			var inward: Vector3 = Vector3.ZERO
			if out.x < box.position.x or out.x > box.end.x:
				var x: float = box.position.x if out.x < box.position.x else box.end.x
				at = a.lerp(b, clampf((x - a.x) / (b.x - a.x), 0.0, 1.0))
				inward = Vector3(signf(mid_x() - x), 0.0, 0.0)
			else:
				var z: float = box.position.y if out.z < box.position.y else box.end.y
				at = a.lerp(b, clampf((z - a.z) / (b.z - a.z), 0.0, 1.0))
				inward = Vector3(0.0, 0.0, signf(box.get_center().y - z))
			if crossings.any(func(c: Vector3) -> bool: return c.distance_to(at) < 20.0):
				continue
			crossings.append(at)
			_inward.append(inward)

static func mid_x() -> float:
	return MapBoundaryGuard.BOX.get_center().x

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < CHECK_S:
		return
	_elapsed = 0.0
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		show_near(cam.global_position)

## Draw the sides near `p`, and move the boards to the nearest road crossings.
func show_near(p: Vector3) -> void:
	var box: Rect2 = MapBoundaryGuard.BOX
	var gaps: Array[float] = [absf(p.z - box.position.y), absf(p.z - box.end.y), absf(p.x - box.position.x), absf(p.x - box.end.x)]
	for i: int in 4:
		_walls[i].visible = gaps[i] < SHOW_M
	var near: Array[int] = []
	for i: int in crossings.size():
		if Vector2(crossings[i].x - p.x, crossings[i].z - p.z).length() < BOARD_SHOW_M:
			near.append(i)
	near.sort_custom(func(a: int, b: int) -> bool: return crossings[a].distance_squared_to(p) < crossings[b].distance_squared_to(p))
	for k: int in BOARDS:
		var board: Label3D = _boards[k]
		board.visible = k < near.size()
		if board.visible:
			var inward: Vector3 = _inward[near[k]]
			board.position = crossings[near[k]] + inward * 0.4 + Vector3.UP * 3.4
			board.rotation.y = atan2(inward.x, inward.z)
