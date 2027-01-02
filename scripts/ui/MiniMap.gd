class_name MiniMap
extends Control
## Circular heading-up mini-map (GDD HUD: top-left). Roads come from the published
## RoadGraph via a segment grid; everything else via SignalBus. Roads draw with one
## draw_multiline call, redrawn at ~15 Hz.

const RANGE_M: float = 300.0
const CELL_M: float = 100.0
const REDRAW_INTERVAL_S: float = 1.0 / 15.0

var _grid: Dictionary = {} # Vector2i -> PackedVector2Array (pairs of segment endpoints)
var _player: Vector3 = Vector3.ZERO
var _heading: Vector3 = Vector3.FORWARD
var _route: PackedVector3Array = PackedVector3Array()
var _hails: Array = []
var _behind: bool = false # the route starts behind the auto (RouteLine)
var _services: Array[Dictionary] = []
var _quests: Array[Dictionary] = []
var _timer: float = 0.0
## A story quest's search circle (QuestStory "spot" stages): centre and radius, 0 = none.
var _search_at: Vector2 = Vector2.ZERO
var _search_r: float = 0.0
const SEARCH_FILL: Color = Color(1.0, 0.82, 0.2, 0.22)
const SEARCH_RIM: Color = Color(1.0, 0.82, 0.2, 0.8)

## Painted ring and pins (TouchHUD.HUD_ATLAS). The ring turns with north, so its "N" stays true.
var _hud_tex: Texture2D

var _pin_points: PackedVector2Array = PackedVector2Array()
var _pin_colours: PackedColorArray = PackedColorArray()
var _pin_indices: PackedInt32Array = PackedInt32Array()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(TouchHUD.HUD_ATLAS):
		_hud_tex = load(TouchHUD.HUD_ATLAS) as Texture2D
	_load_services()
	SignalBus.road_graph_ready.connect(_build_grid)
	if SignalBus.current_road_graph != null:
		_build_grid(SignalBus.current_road_graph)
	SignalBus.player_pose_updated.connect(func(p: Vector3, f: Vector3) -> void:
		_player = p
		_heading = f)
	SignalBus.route_updated.connect(func(pts: PackedVector3Array) -> void: _route = pts)
	SignalBus.route_behind_changed.connect(func(on: bool) -> void: _behind = on)
	SignalBus.hails_updated.connect(func(h: Array) -> void: _hails = h)
	SignalBus.quest_search_area_changed.connect(func(c: Vector3, radius: float) -> void:
		_search_at = Vector2(c.x, c.z)
		_search_r = radius
		queue_redraw())
	SignalBus.quest_catalogue_changed.connect(_refresh_quests)
	SignalBus.quest_tracking_changed.connect(func(_id: String) -> void: _refresh_quests())
	SignalBus.mission_finished.connect(func(_id: String, _status: String, _reason: String) -> void: _refresh_quests())
	_refresh_quests()

func _refresh_quests() -> void:
	_quests.clear()
	if SignalBus.quest_discovery_provider.is_valid():
		var rows: Array = SignalBus.quest_discovery_provider.call()
		for row: Dictionary in rows:
			_quests.append(row)
	queue_redraw()

## Tap the mini-map to choose a destination on the interactive full map.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			SignalBus.full_map_requested.emit(true)
			accept_event()
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			SignalBus.full_map_requested.emit(true)
			accept_event()

func _load_services() -> void:
	var f: FileAccess = FileAccess.open("res://data/world/manifest.json", FileAccess.READ)
	if f == null:
		return
	var manifest: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for service: Dictionary in manifest.get("services", []):
		_services.append({"pos": Vector2(float(service["x"]), float(service["z"])), "kind": str(service["kind"])})

func _build_grid(graph: RoadGraph) -> void:
	_grid.clear()
	for e: RoadGraph.Edge in graph.edges:
		for i: int in range(1, e.points.size()):
			var a: Vector3 = e.points[i - 1]
			var b: Vector3 = e.points[i]
			var key: Vector2i = Vector2i(floori((a.x + b.x) * 0.5 / CELL_M), floori((a.z + b.z) * 0.5 / CELL_M))
			if not _grid.has(key):
				_grid[key] = PackedVector2Array()
			var arr: PackedVector2Array = _grid[key]
			arr.append(Vector2(a.x, a.z))
			arr.append(Vector2(b.x, b.z))
			_grid[key] = arr

func _process(delta: float) -> void:
	_timer += delta
	if _timer >= REDRAW_INTERVAL_S:
		_timer = 0.0
		queue_redraw()

## World (x, z) → minimap pixels, rotated so the player's heading points up.
func _to_map(p: Vector2, centre: Vector2, scale_px: float, rot: float) -> Vector2:
	return centre + (p - Vector2(_player.x, _player.z)).rotated(rot) * scale_px

func _draw() -> void:
	var r: float = size.x * 0.5
	var centre: Vector2 = Vector2(r, r)
	var scale_px: float = r / RANGE_M
	var rot: float = -atan2(_heading.x, -_heading.z)
	draw_circle(centre, r, Color(0.08, 0.09, 0.1, 0.78))
	# Roads.
	var lines: PackedVector2Array = PackedVector2Array()
	var c: Vector2i = Vector2i(floori(_player.x / CELL_M), floori(_player.z / CELL_M))
	var n: int = ceili(RANGE_M / CELL_M) + 1
	for dx: int in range(-n, n + 1):
		for dz: int in range(-n, n + 1):
			var seg: Variant = _grid.get(c + Vector2i(dx, dz))
			if seg == null:
				continue
			var arr: PackedVector2Array = seg
			for i: int in range(0, arr.size(), 2):
				var a: Vector2 = _to_map(arr[i], centre, scale_px, rot)
				var b: Vector2 = _to_map(arr[i + 1], centre, scale_px, rot)
				var clipped: PackedVector2Array = _clip(a, b, centre, r - 3.0)
				if clipped.size() == 2:
					lines.append_array(clipped)
	if not lines.is_empty():
		draw_multiline(lines, Color(0.75, 0.75, 0.72, 0.9), 2.0)
	_draw_edge(centre, scale_px, rot, r)
	# Route.
	if _route.size() >= 2:
		var route_lines: PackedVector2Array = PackedVector2Array()
		for i: int in range(1, _route.size()):
			var a: Vector2 = _to_map(Vector2(_route[i - 1].x, _route[i - 1].z), centre, scale_px, rot)
			var b: Vector2 = _to_map(Vector2(_route[i].x, _route[i].z), centre, scale_px, rot)
			var clipped: PackedVector2Array = _clip(a, b, centre, r - 3.0)
			if clipped.size() == 2:
				route_lines.append_array(clipped)
		if not route_lines.is_empty():
			draw_multiline(route_lines, Color(1, 1, 1, 0.9), 6.0) # casing, like a sat-nav
			draw_multiline(route_lines, Color(0.16, 0.55, 1.0), 4.0)
		var dest: Vector2 = _to_map(Vector2(_route[_route.size() - 1].x, _route[_route.size() - 1].z), centre, scale_px, rot)
		draw_circle(_clamp_to(dest, centre, r - 7.0), 6.0, Color(0.25, 1.0, 0.45))
	# Hails.
	# LPG/EV stops are shown from the same manifest the service interactions use.
	for service: Dictionary in _services:
		var p: Vector2 = service["pos"]
		if p.distance_to(Vector2(_player.x, _player.z)) > RANGE_M:
			continue
		var marker: Vector2 = _to_map(p, centre, scale_px, rot)
		if marker.distance_to(centre) > r - 7.0:
			continue
		var kind: String = str(service["kind"])
		var colour: Color = Color("ffb84a") if kind == "lpg" else (Color("64e6a1") if kind == "ev" else Color("c5a4ff"))
		if kind == "garage":
			_pin_disc(marker, 8.0, Color(0, 0, 0, 0.85))
			_pin_disc(marker, 6.0, colour)
			_pin_box(Rect2(marker + Vector2(-3.0, -1.0), Vector2(6.0, 2.0)), Color.BLACK)
		else:
			_pin_disc(marker, 5.0, colour, 4)
	# Quest pins go before the hails so the textured pins, arrow and frame batch together.
	_draw_search(centre, scale_px, rot, r)
	_draw_quest_pins(centre, scale_px, rot, r)
	_draw_behind_arrow(centre, scale_px, rot, r)
	_flush_pins()
	# Hails.
	for h: Dictionary in _hails:
		var p: Vector3 = h["position"]
		var m: Vector2 = _to_map(Vector2(p.x, p.z), centre, scale_px, rot)
		var hp: Vector2 = _clamp_to(m, centre, r - 6.0)
		if _hud_tex != null:
			# Pin tip on the rider's spot.
			draw_texture_rect_region(_hud_tex, Rect2(hp - Vector2(11, 26), Vector2(22, 26)), TouchHUD.HUD_REGIONS["pin_rider"] as Rect2)
		else:
			draw_circle(hp, 5.0, Color(1.0, 0.82, 0.1))
	# Player arrow + north tick + rim.
	if _hud_tex != null:
		draw_texture_rect_region(_hud_tex, Rect2(centre - Vector2(13, 15), Vector2(26, 30)), TouchHUD.HUD_REGIONS["pin_player"] as Rect2)
		var ring: float = r * 2.0 / 0.84
		draw_set_transform(centre, rot, Vector2.ONE)
		draw_texture_rect_region(_hud_tex, Rect2(-Vector2(ring, ring) * 0.5, Vector2(ring, ring)), TouchHUD.HUD_REGIONS["map_frame"] as Rect2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_colored_polygon(PackedVector2Array([centre + Vector2(0, -9), centre + Vector2(6, 7), centre + Vector2(-6, 7)]), Color(1.0, 0.85, 0.0))
	var north: Vector2 = centre + Vector2(0, -1).rotated(rot) * (r - 9.0)
	draw_string(ThemeDB.fallback_font, north - Vector2(5, -6), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 0.4, 0.35))
	draw_arc(centre, r - 1.0, 0.0, TAU, 48, Color(1, 1, 1, 0.5), 2.0)

## The edge of the play area, as a gold line.
func _draw_edge(centre: Vector2, scale_px: float, rot: float, r: float) -> void:
	var box: Rect2 = MapBoundaryGuard.BOX
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i: int in 4:
		var line: PackedVector2Array = _clip(_to_map(corners[i], centre, scale_px, rot),
			_to_map(corners[(i + 1) % 4], centre, scale_px, rot), centre, r - 3.0)
		if line.size() == 2:
			draw_line(line[0], line[1], Color(1.0, 0.72, 0.15), 3.5)

func _clamp_to(p: Vector2, centre: Vector2, radius: float) -> Vector2:
	var d: Vector2 = p - centre
	return centre + d.limit_length(radius)

## Clip segment ab to a circle; returns [] when fully outside.
func _clip(a: Vector2, b: Vector2, centre: Vector2, radius: float) -> PackedVector2Array:
	var ain: bool = a.distance_to(centre) <= radius
	var bin: bool = b.distance_to(centre) <= radius
	if ain and bin:
		return PackedVector2Array([a, b])
	var d: Vector2 = b - a
	var f: Vector2 = a - centre
	var qa: float = d.dot(d)
	if qa < 0.0001:
		return PackedVector2Array()
	var qb: float = 2.0 * f.dot(d)
	var qc: float = f.dot(f) - radius * radius
	var disc: float = qb * qb - 4.0 * qa * qc
	if disc < 0.0:
		return PackedVector2Array()
	var sq: float = sqrt(disc)
	var t1: float = clampf((-qb - sq) / (2.0 * qa), 0.0, 1.0)
	var t2: float = clampf((-qb + sq) / (2.0 * qa), 0.0, 1.0)
	if t2 - t1 < 0.0001:
		return PackedVector2Array()
	return PackedVector2Array([a + d * t1, a + d * t2])

## Draw local quests above service pins. When the tracked quest is
## outside the map, keep its badge inside the rim as a direction indicator.
func _draw_quest_pins(centre: Vector2, scale_px: float, rot: float, r: float) -> void:
	for quest: Dictionary in _quests:
		if bool(quest["completed"]) or not bool(quest["unlocked"]):
			continue
		var anchor: Vector3 = quest["position"]
		var badge: Vector2 = _to_map(Vector2(anchor.x, anchor.z), centre, scale_px, rot)
		if badge.distance_to(centre) > r - 16.0:
			if not bool(quest["tracked"]) and badge.distance_to(centre) > r:
				continue
			badge = _clamp_to(badge, centre, r - 16.0)
		_pin_disc(badge, 11.0, Color("201b12"))
		_pin_disc(badge, 9.0, Color("ffcf58"))
		_pin_box(Rect2(badge + Vector2(-1.5, -6.0), Vector2(3.0, 8.0)), Color.BLACK)
		_pin_box(Rect2(badge + Vector2(-1.5, 3.5), Vector2(3.0, 3.0)), Color.BLACK)

## Route behind the auto: a big amber arrow from the player towards where the blue line goes.
func _draw_behind_arrow(centre: Vector2, scale_px: float, rot: float, r: float) -> void:
	if not _behind or _route.size() < 2:
		return
	var target: Vector2 = centre + Vector2.DOWN
	for p: Vector3 in _route:
		target = _to_map(Vector2(p.x, p.z), centre, scale_px, rot)
		if target.distance_to(centre) > r * 0.35:
			break
	var dir: Vector2 = (target - centre).normalized()
	var side: Vector2 = dir.orthogonal()
	var push: float = 3.0 + 3.0 * sin(Time.get_ticks_msec() * 0.008)
	var tip: Vector2 = centre + dir * (r * 0.66 + push)
	for k: Array in [[3.0, Color("201b12")], [0.0, Color("ff9a1f")]]:
		var g: float = float(k[0])
		var first: int = _pin_points.size()
		for v: Vector2 in [tip + dir * g * 1.6, tip - dir * (18.0 + g) + side * (15.0 + g), tip - dir * (18.0 + g) - side * (15.0 + g)]:
			_pin_points.append(v)
			_pin_colours.append(k[1] as Color)
		_pin_indices.append_array(PackedInt32Array([first, first + 1, first + 2]))

## The search circle: a soft disc with a rim, clipped to the map (points pulled inside the rim).
## Outside the map it shows as a small disc on the rim pointing the way. Same batch as the pins.
func _draw_search(centre: Vector2, scale_px: float, rot: float, r: float) -> void:
	if _search_r <= 0.0:
		return
	var c: Vector2 = _to_map(_search_at, centre, scale_px, rot)
	var rad: float = _search_r * scale_px
	if c.distance_to(centre) - rad > r - 6.0:
		_pin_disc(_clamp_to(c, centre, r - 10.0), 8.0, SEARCH_RIM, 16)
		return
	var sides: int = 40
	var first: int = _pin_points.size()
	_pin_points.append(_clamp_to(c, centre, r - 3.0))
	_pin_colours.append(SEARCH_FILL)
	for i: int in sides:
		_pin_points.append(_clamp_to(c + Vector2.UP.rotated(TAU * i / sides) * rad, centre, r - 3.0))
		_pin_colours.append(SEARCH_FILL)
		_pin_indices.append_array(PackedInt32Array([first, first + 1 + i, first + 1 + (i + 1) % sides]))
	# Rim: thin quads between consecutive points on the circle.
	for i: int in sides:
		var a: Vector2 = c + Vector2.UP.rotated(TAU * i / sides) * rad
		var b: Vector2 = c + Vector2.UP.rotated(TAU * (i + 1) / sides) * rad
		if a.distance_to(centre) > r - 3.0 or b.distance_to(centre) > r - 3.0:
			continue
		var n: Vector2 = (b - a).orthogonal().normalized() * 1.2
		var k: int = _pin_points.size()
		for v: Vector2 in [a - n, b - n, b + n, a + n]:
			_pin_points.append(v)
			_pin_colours.append(SEARCH_RIM)
		_pin_indices.append_array(PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3]))

## Service and quest pins share one triangle list: draw_circle costs a draw call per circle and
## text breaks the batch, so a few pins used to cost as much as a whole building block.
func _pin_disc(at: Vector2, radius: float, colour: Color, sides: int = 14) -> void:
	var first: int = _pin_points.size()
	_pin_points.append(at)
	_pin_colours.append(colour)
	for i: int in sides:
		_pin_points.append(at + Vector2.UP.rotated(TAU * i / sides) * radius)
		_pin_colours.append(colour)
		_pin_indices.append_array(PackedInt32Array([first, first + 1 + i, first + 1 + (i + 1) % sides]))

func _pin_box(rect: Rect2, colour: Color) -> void:
	var first: int = _pin_points.size()
	for corner: Vector2 in [rect.position, rect.position + Vector2(rect.size.x, 0.0), rect.end, rect.position + Vector2(0.0, rect.size.y)]:
		_pin_points.append(corner)
		_pin_colours.append(colour)
	_pin_indices.append_array(PackedInt32Array([first, first + 1, first + 2, first, first + 2, first + 3]))

func _flush_pins() -> void:
	if not _pin_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _pin_indices, _pin_points, _pin_colours)
	_pin_points = PackedVector2Array()
	_pin_colours = PackedColorArray()
	_pin_indices = PackedInt32Array()
