@tool
extends Node3D
## EDITOR ONLY (addons/namma_map_preview, excluded from export): draws the Chennai map in the
## editor's 3D view so the owner can place buildings by hand (docs/EDITOR_MAP.md).
##
## It builds the map with the game's own code: a WorldChunkStreamer that is never added to the
## tree runs prepare_builders(), then build_chunk() for each 250 m chunk on worker threads, exactly
## as streaming does in the game. So the preview shows the real roads, footpaths, buildings, walls
## and street dressing, plus the ground, sea, beach, parks, water and the landmarks. Parked
## vehicles, trees, lamps, people and traffic are left out (they are placed while the game runs).
##
## Nothing here is ever saved: the plugin adds this node to the open scene WITHOUT an owner, and
## every node it builds has no owner either, so Godot never writes them into the .tscn.

## Chunk builds in flight at once (the editor stays responsive while the rest wait).
const MAX_IN_FLIGHT: int = 6
## Chunks attached per editor frame.
const ATTACH_PER_FRAME: int = 4
const WORLD_DIR: String = "res://data/world"

signal finished(chunks: int)

## Centre of the area shown (world x, z) and its radius in chunks; -1 = the whole city.
var centre: Vector2 = Vector2.ZERO
var radius_chunks: int = 3
var include_landmarks: bool = true
var include_labels: bool = true
## Chunk colliders (a trimesh per chunk) roughly double the memory and the editor never needs
## them: the ground's collider is kept, so "Snap Object to Floor" (Page Down) still works.
var drop_chunk_colliders: bool = true

var total: int = 0
var attached: int = 0
var _builder: WorldChunkStreamer = null
var _queue: Array[Vector2i] = []
var _tasks: Dictionary = {} # Vector2i -> WorkerThreadPool task id
var _done: Array[Array] = [] # [Vector2i, Node3D], filled by workers
var _mutex: Mutex = Mutex.new()
var _chunks_root: Node3D = null

func _init() -> void:
	set_meta("_edit_lock_", true)
	set_process(false)

## Start drawing the area round `at` (world x, z). radius -1 = all chunks. Threaded unless `blocking`.
func show_area(at: Vector2, radius: int, blocking: bool = false) -> bool:
	clear()
	centre = at
	radius_chunks = radius
	_builder = WorldChunkStreamer.new()
	_builder.world_dir = WORLD_DIR
	if not _builder.prepare_builders():
		_builder.free()
		_builder = null
		return false
	# Built off the tree and stripped of game scripts first, so no game _ready runs in the editor.
	var backdrop: Node3D = Node3D.new()
	backdrop.name = "Backdrop"
	_builder.build_backdrop(backdrop)
	_editor_safe(backdrop)
	add_child(backdrop)
	if include_landmarks:
		var marks: Node3D = Node3D.new()
		marks.name = "Landmarks"
		_builder.build_landmarks_into(marks)
		_editor_safe(marks)
		add_child(marks)
	if include_labels:
		add_child(_labels(_builder.manifest))
	_chunks_root = Node3D.new()
	_chunks_root.name = "Chunks"
	add_child(_chunks_root)
	_queue = chunks_for(_builder.available_chunks(), at, radius, _builder.chunk_size)
	total = _queue.size()
	attached = 0
	if blocking:
		while not _queue.is_empty():
			var k: Vector2i = _queue.pop_front()
			_attach(k, _builder.build_chunk(k))
		_finish()
	else:
		set_process(true)
	return true

## The chunks to draw, nearest to `at` first.
static func chunks_for(all: Array[Vector2i], at: Vector2, radius: int, size: float) -> Array[Vector2i]:
	var c: Vector2i = Vector2i(floori(at.x / size), floori(at.y / size))
	var out: Array[Vector2i] = []
	for k: Vector2i in all:
		if radius < 0 or (absi(k.x - c.x) <= radius and absi(k.y - c.y) <= radius):
			out.append(k)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c).length_squared() < (b - c).length_squared())
	return out

func clear() -> void:
	set_process(false)
	_wait_all()
	_mutex.lock()
	for item: Array in _done:
		(item[1] as Node).free()
	_done.clear()
	_mutex.unlock()
	_queue.clear()
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_chunks_root = null
	if _builder != null:
		_builder.free()
		_builder = null
	total = 0
	attached = 0

func _process(_delta: float) -> void:
	while _tasks.size() < MAX_IN_FLIGHT and not _queue.is_empty():
		var k: Vector2i = _queue.pop_front()
		var b: WorldChunkStreamer = _builder
		_tasks[k] = WorkerThreadPool.add_task(func() -> void: _build_on_worker(b, k), false, "map preview %s" % k)
	_mutex.lock()
	var ready: Array[Array] = []
	while not _done.is_empty() and ready.size() < ATTACH_PER_FRAME:
		ready.append(_done.pop_front())
	_mutex.unlock()
	for item: Array in ready:
		var k: Vector2i = item[0]
		WorkerThreadPool.wait_for_task_completion(int(_tasks[k]))
		_tasks.erase(k)
		_attach(k, item[1] as Node3D)
	if _queue.is_empty() and _tasks.is_empty():
		set_process(false)
		_finish()

func _build_on_worker(b: WorldChunkStreamer, k: Vector2i) -> void:
	var node: Node3D = b.build_chunk(k)
	_mutex.lock()
	_done.append([k, node])
	_mutex.unlock()

func _attach(_k: Vector2i, node: Node3D) -> void:
	attached += 1
	if node == null or _chunks_root == null:
		return
	_editor_safe(node)
	if drop_chunk_colliders:
		_drop_colliders(node)
	_chunks_root.add_child(node)

func _finish() -> void:
	if _builder != null:
		_builder.free()
		_builder = null
	print("Chennai map preview: %d chunks drawn round (%.0f, %.0f)" % [attached, centre.x, centre.y])
	finished.emit(attached)

func _wait_all() -> void:
	for k: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(int(_tasks[k]))
	_tasks.clear()

func _exit_tree() -> void:
	set_process(false)
	_wait_all()

static func _drop_colliders(root: Node) -> void:
	for cs: Node in root.find_children("*", "CollisionShape3D", true, false):
		cs.get_parent().remove_child(cs)
		cs.free()

## Game scripts do not run in the editor (their autoloads are inactive there), so built nodes keep
## their meshes and colliders but lose any game script before they enter the tree.
static func _editor_safe(root: Node) -> void:
	var nodes: Array[Node] = root.find_children("*", "", true, false)
	nodes.append(root)
	for n: Node in nodes:
		var scr: Script = n.get_script() as Script
		if scr != null and not scr.is_tool():
			n.set_script(null)

## Big names over the auto stands and landmarks, to find your way round the map.
static func _labels(manifest: Dictionary) -> Node3D:
	var holder: Node3D = Node3D.new()
	holder.name = "Labels"
	for s: Dictionary in manifest.get("auto_stands", []):
		holder.add_child(_label(str(s.get("name", s.get("id", ""))), Vector3(float(s["x"]), 30.0, float(s["z"])), Color(1.0, 0.85, 0.2)))
	for l: Dictionary in manifest.get("landmarks", []):
		var title: String = str(l.get("name", l.get("id", ""))).replace("_", " ")
		holder.add_child(_label(title, Vector3(float(l["x"]), 45.0, float(l["z"])), Color(0.75, 0.9, 1.0)))
	return holder

static func _label(text: String, at: Vector3, colour: Color) -> Label3D:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = at
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0008
	l.font_size = 28
	l.outline_size = 8
	l.modulate = colour
	l.no_depth_test = true
	return l
