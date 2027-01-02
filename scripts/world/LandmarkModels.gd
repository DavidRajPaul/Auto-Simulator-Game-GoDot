class_name LandmarkModels
extends RefCounted
## Procedural heritage landmarks baked by tools/art/make_landmarks.py (San Thome Basilica, the
## Kapaleeshwarar temple and its tank mandapam): one vertex-coloured mesh each (one draw call),
## placed from data/world/landmark_models.json with oriented box colliders. Built once while the
## world loads (WorldChunkStreamer._build_landmarks), never during play. An entry with "textured"
## keeps its GLB material (the Parthasarathy gopurams, tools/art/process_gopuram.py); "scale" is a
## uniform size for reusing one model; "view" shortens the draw distance; "labels" are name boards
## [x, y, z, yaw, text, line height m, colour] in model space, glowing like every sign.

const VISIBLE_M: float = 650.0

static var _material: StandardMaterial3D

## glTF vertex colours are linear (the generator converts), so not vertex_color_is_srgb.
static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.roughness = 0.88
	return _material

## Adds every model under `parent` and its colliders to `body`. Returns the number placed.
static func build(json_path: String, parent: Node3D, body: StaticBody3D) -> int:
	var f: FileAccess = FileAccess.open(json_path, FileAccess.READ)
	if f == null:
		return 0
	var data: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	var placed: int = 0
	for entry: Dictionary in data.get("models", []):
		var path: String = str(entry.get("glb", ""))
		if not ResourceLoader.exists(path):
			push_warning("LandmarkModels: missing " + path)
			continue
		var scene: PackedScene = load(path) as PackedScene
		if scene == null:
			continue
		var node: Node3D = scene.instantiate() as Node3D
		node.name = str(entry.get("id", "landmark"))
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(entry.get("yaw", 0.0))),
			Vector3(float(entry.get("x", 0.0)), 0.0, float(entry.get("z", 0.0))))
		var size: float = float(entry.get("scale", 1.0))
		node.transform = xf.scaled_local(Vector3.ONE * size)
		parent.add_child(node)
		var view_m: float = float(entry.get("view", VISIBLE_M))
		for mi: Node in node.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi as MeshInstance3D
			if not bool(entry.get("textured", false)):
				m.material_override = material()
			m.visibility_range_end = view_m
			m.visibility_range_end_margin = ViewRange.margin(view_m)
		for l: Array in entry.get("labels", []):
			node.add_child(_label(l))
		for b: Array in entry.get("boxes", []):
			var shape: CollisionShape3D = CollisionShape3D.new()
			var box: BoxShape3D = BoxShape3D.new()
			box.size = Vector3(float(b[3]), float(b[4]), float(b[5])) * size
			shape.shape = box
			shape.transform = xf * Transform3D(Basis(Vector3.UP, float(b[6])), Vector3(float(b[0]), float(b[1]), float(b[2])) * size)
			body.add_child(shape)
		placed += 1
	return placed

const LABEL_VISIBLE_M: float = 130.0

static func _label(l: Array) -> Label3D:
	var sign_text: Label3D = Label3D.new()
	sign_text.position = Vector3(float(l[0]), float(l[1]), float(l[2]))
	sign_text.rotation.y = float(l[3])
	sign_text.text = str(l[4])
	sign_text.font_size = 64
	sign_text.pixel_size = float(l[5]) / 64.0
	sign_text.modulate = Color.html(str(l[6]))
	sign_text.outline_size = 10
	sign_text.outline_modulate = Color(0.08, 0.05, 0.04)
	sign_text.double_sided = false
	sign_text.visibility_range_end = LABEL_VISIBLE_M
	sign_text.visibility_range_end_margin = ViewRange.margin(LABEL_VISIBLE_M)
	SignGlow.label(sign_text)
	return sign_text
