@tool
extends EditorPlugin
## EDITOR ONLY (excluded from export): a "Chennai map" menu in the 3D view's toolbar that draws
## the city round the 3D view (city_map_preview.gd) and opens the hand-placed buildings scene.
## See docs/EDITOR_MAP.md.

const Preview: Script = preload("res://addons/namma_map_preview/city_map_preview.gd")
const LAYER_SCENE: String = "res://scenes/world/hand_placed_buildings.tscn"
const PREVIEW_NAME: String = "ChennaiMapPreview"

enum Item { OPEN_LAYER, SMALL, MEDIUM, LARGE, WHOLE, HIDE }
## Radius in chunks (250 m) for each size: 1 = 750 m square, 3 = 1.75 km, 6 = 3.25 km, -1 = all.
const RADIUS: Dictionary = {Item.SMALL: 1, Item.MEDIUM: 3, Item.LARGE: 6, Item.WHOLE: -1}

var _menu: MenuButton = null
var _preview: Node3D = null

func _enter_tree() -> void:
	_menu = MenuButton.new()
	_menu.text = "Chennai map"
	_menu.tooltip_text = "Draw the game's Chennai map in this 3D view (editor only, never saved)."
	var pop: PopupMenu = _menu.get_popup()
	pop.add_item("Open hand-placed buildings scene", Item.OPEN_LAYER)
	pop.add_separator()
	pop.add_item("Show 750 m round the view", Item.SMALL)
	pop.add_item("Show 1.75 km round the view", Item.MEDIUM)
	pop.add_item("Show 3.25 km round the view", Item.LARGE)
	pop.add_item("Show the whole city (slow)", Item.WHOLE)
	pop.add_separator()
	pop.add_item("Hide the map", Item.HIDE)
	pop.id_pressed.connect(_on_item)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, _menu)

func _exit_tree() -> void:
	_drop_preview()
	if _menu != null:
		remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, _menu)
		_menu.queue_free()
		_menu = null

func _on_item(id: int) -> void:
	match id:
		Item.OPEN_LAYER:
			EditorInterface.open_scene_from_path(LAYER_SCENE)
			EditorInterface.set_main_screen_editor("3D")
		Item.HIDE:
			_drop_preview()
		_:
			_show(int(RADIUS.get(id, 3)))

func _show(radius: int) -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null or not root is Node3D:
		# No 3D scene open: open the layer scene, then draw round the origin of the city.
		EditorInterface.open_scene_from_path(LAYER_SCENE)
		root = EditorInterface.get_edited_scene_root()
		if root == null or not root is Node3D:
			push_warning("Chennai map: open a 3D scene first (for example %s)." % LAYER_SCENE)
			return
	_drop_preview()
	_preview = Preview.new() as Node3D
	_preview.name = PREVIEW_NAME
	# No owner: Godot never saves it into the scene, and the Scene dock never lists it.
	root.add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	var at: Vector2 = _view_centre()
	print("Chennai map preview: drawing %s round (%.0f, %.0f) ..." % ["the whole city" if radius < 0 else "%d m" % ((radius * 2 + 1) * 250), at.x, at.y])
	_preview.call("show_area", at, radius)

## Where the 3D view is looking: the point on the ground in the middle of the view.
func _view_centre() -> Vector2:
	var vp: SubViewport = EditorInterface.get_editor_viewport_3d(0)
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return Vector2.ZERO
	var o: Vector3 = cam.global_position
	var d: Vector3 = -cam.global_transform.basis.z
	if d.y < -0.05:
		var t: float = -o.y / d.y
		var hit: Vector3 = o + d * minf(t, 4000.0)
		return Vector2(hit.x, hit.z)
	return Vector2(o.x, o.z)

func _drop_preview() -> void:
	if _preview != null and is_instance_valid(_preview):
		_preview.call("clear")
		_preview.get_parent().remove_child(_preview)
		_preview.queue_free()
	_preview = null
