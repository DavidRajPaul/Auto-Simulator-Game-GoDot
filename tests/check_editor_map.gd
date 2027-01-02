@tool
extends Node3D
## CI check that the Chennai map preview works INSIDE the editor (static vars of non-tool scripts are
## not initialised there and autoloads are inactive, which the game-mode suites cannot see).
## Run: EDITOR_MAP_CHECK=1 godot --headless -e --path . res://tests/check_editor_map.tscn
## Prints "EDITOR MAP CHECK: OK ..." and quits the editor; CI fails on any SCRIPT ERROR in the log.

var _preview: Node3D = null

func _ready() -> void:
	if not Engine.is_editor_hint() or OS.get_environment("EDITOR_MAP_CHECK") != "1":
		return
	_preview = (load("res://addons/namma_map_preview/city_map_preview.gd") as Script).new() as Node3D
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
	_preview.connect("finished", _done)
	if not bool(_preview.call("show_area", Vector2(1067.93, 1606.08), 1)):
		print("EDITOR MAP CHECK: FAIL (no map data)")
		get_tree().quit(1)

func _done(chunks: int) -> void:
	var meshes: int = _preview.find_children("*", "MeshInstance3D", true, false).size()
	var owned: int = 0
	var scripted: int = 0
	for n: Node in _preview.find_children("*", "", true, false):
		if n.owner == self:
			owned += 1
		if n.get_script() != null:
			scripted += 1
	var ok: bool = chunks == 9 and meshes > 100 and owned == 0 and scripted == 0
	print("EDITOR MAP CHECK: %s chunks=%d meshes=%d owned=%d scripted=%d" % ["OK" if ok else "FAIL", chunks, meshes, owned, scripted])
	_preview.call("clear")
	get_tree().quit(0 if ok else 1)
