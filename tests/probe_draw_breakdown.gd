extends Node
## Dev-only: which systems the draw calls come from. Loads the city at PROBE_AT="x,z" (PROBE_MINUTE
## optional), waits for streaming, then lists every visible mesh / MultiMesh inside the camera's
## frustum by the system that owns it, with its surface count (≈ draw calls in the colour pass) and
## how many of those also cast shadows (drawn again in the shadow pass while the sun casts).
## Compare the sum with the renderer's own count printed at the end.
##   VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json xvfb-run -a godot --path . \
##     --rendering-method mobile res://tests/probe_draw_breakdown.tscn

func _ready() -> void:
	_run.call_deferred()

func _owner_label(n: Node, main: Node) -> String:
	var path: Array[String] = []
	var cur: Node = n
	while cur != null and cur != main:
		path.push_front(String(cur.name))
		cur = cur.get_parent()
	if path.is_empty():
		return "?"
	var top: String = path[0]
	if top == "World" and path.size() > 1:
		var second: String = path[1]
		if second.begins_with("Chunk_") and path.size() > 2:
			return "World/Chunk/" + path[2]
		return "World/" + second.rstrip("0123456789_")
	return top.rstrip("0123456789_")

func _run() -> void:
	if OS.has_environment("PROBE_MINUTE"):
		GameState.shift_minute = float(OS.get_environment("PROBE_MINUTE"))
	var main: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(main)
	for i: int in 60:
		await get_tree().process_frame
	if OS.has_environment("PROBE_AT"):
		var a: PackedStringArray = OS.get_environment("PROBE_AT").split(",")
		var at: Vector3 = Vector3(float(a[0]), 0.6, float(a[1]))
		var road: Dictionary = SignalBus.current_road_graph.closest_point(at)
		var pd: Array[Vector3] = SignalBus.current_road_graph.sample(int(road["edge"]), float(road["s"]), 1)
		SignalBus.teleport_requested.emit(Transform3D(Basis(Vector3.UP, atan2(-pd[1].x, -pd[1].z)), pd[0] + Vector3.UP * 0.6))
	for i: int in 240:
		await get_tree().process_frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum()
	var sun: DirectionalLight3D = main.get_node_or_null("Sun") as DirectionalLight3D
	var shadow_on: bool = sun != null and sun.visible and sun.shadow_enabled
	var shadow_m: float = sun.directional_shadow_max_distance if sun != null else 0.0
	var rows: Dictionary = {} # label -> [instances, surfaces, shadow surfaces]
	for n: Node in main.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).custom_aabb.size != Vector3.ZERO:
			bb = (g as MultiMeshInstance3D).custom_aabb
		var inside: bool = true
		for p: Plane in planes:
			# Outside if the whole box is on the positive side of any plane.
			var c: Vector3 = bb.get_center()
			var e: Vector3 = bb.size * 0.5
			var r: float = absf(p.normal.x) * e.x + absf(p.normal.y) * e.y + absf(p.normal.z) * e.z
			if p.distance_to(c) > r:
				inside = false
				break
		var d: float = cam.global_position.distance_to(bb.get_center()) - bb.size.length() * 0.5
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end:
			inside = false
		var surfaces: int = 1
		if g is MeshInstance3D and (g as MeshInstance3D).mesh != null:
			surfaces = (g as MeshInstance3D).mesh.get_surface_count()
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null and (g as MultiMeshInstance3D).multimesh.mesh != null:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			if mm.visible_instance_count == 0 or mm.instance_count == 0:
				continue
			surfaces = mm.mesh.get_surface_count()
		var casts: bool = shadow_on and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and d < shadow_m
		if not inside and not casts:
			continue
		var label: String = _owner_label(g, main) + " [" + g.get_class().replace("Instance3D", "") + "]"
		if OS.has_environment("PROBE_LIST") and label.begins_with(OS.get_environment("PROBE_LIST")):
			print("    %s view %s shadow %s surf %d" % [g.get_path(), inside, casts, surfaces])
		var row: Array = rows.get(label, [0, 0, 0])
		row[0] = int(row[0]) + 1
		if inside:
			row[1] = int(row[1]) + surfaces
		if casts:
			row[2] = int(row[2]) + surfaces
		rows[label] = row
	var keys: Array = rows.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(rows[a][1]) + int(rows[a][2]) > int(rows[b][1]) + int(rows[b][2]))
	var tot_v: int = 0
	var tot_s: int = 0
	print("BREAKDOWN %s (shadows %s, %.0f m)" % [RenderingServer.get_current_rendering_method(), shadow_on, shadow_m])
	for k: String in keys:
		var r: Array = rows[k]
		tot_v += int(r[1])
		tot_s += int(r[2])
		print("  %-58s inst %4d  view %4d  shadow %4d" % [k, int(r[0]), int(r[1]), int(r[2])])
	print("  estimated view %d + shadow %d = %d; renderer says %d" % [tot_v, tot_s, tot_v + tot_s, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	# Each 2D layer's share (hide one at a time).
	if OS.has_environment("PROBE_UI"):
		var layers: Array[Node] = get_tree().root.find_children("*", "CanvasLayer", true, false)
		for n: Node in layers:
			var cl: CanvasLayer = n as CanvasLayer
			if not cl.visible:
				continue
			var base: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			cl.visible = false
			for i: int in 3:
				await get_tree().process_frame
			var off: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			cl.visible = true
			for i: int in 3:
				await get_tree().process_frame
			if base - off != 0:
				print("  UI %-40s %d" % [cl.get_path(), base - off])
			for c: Node in cl.get_children():
				if c is CanvasItem and (c as CanvasItem).visible:
					var b2: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					(c as CanvasItem).visible = false
					for i: int in 3:
						await get_tree().process_frame
					var o2: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					(c as CanvasItem).visible = true
					for i: int in 3:
						await get_tree().process_frame
					if b2 - o2 != 0:
						print("      %-38s %d" % [c.name, b2 - o2])
	# The HUD's share: hide every CanvasLayer for a few frames and look again.
	var with_ui: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	for i: int in 4:
		await get_tree().process_frame
	print("  without the HUD: %d (HUD ~%d)" % [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), with_ui - int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	get_tree().quit()
