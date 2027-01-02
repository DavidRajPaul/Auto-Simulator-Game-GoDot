class_name QuestPlaces
extends Node3D
## The named places of the side quests, standing in the city all the time, not only during a job.
## One shared mesh per kind, each instance drawn only nearby, and the two nearest get their name
## painted on the board (Label3D draw calls are pooled, like BusStops).
const VISIBLE_M: float = 120.0
const NAME_M: float = 60.0
const NAME_SLOTS: int = 2
const REFRESH_S: float = 0.5
const BOARD_Z: float = -0.27 # Just in front of a shop's painted board.
const BOARD_Z_BY_KIND: Dictionary = {"hall": 0.07, "school": -0.43}
## Which model stands for each named place.
const KINDS: Dictionary = {
	"SQ01_P_DESK": "tent", "SQ01_P_FLOWER": "stall", "SQ01_P_HALL": "hall",
	"SQ02_P_BOOKS": "bookhouse", "SQ02_P_COFFEE": "coffee_bar", "SQ02_P_TAILOR": "tailors", "SQ02_P_TEA": "tea_kadai",
	"SQ03_P_BACK": "gate", "SQ03_P_HALL": "hall", "SQ03_P_NOTICE": "notice", "SQ03_P_SHOP": "music",
	"SQ04_P_HOME": "house", "SQ04_P_STALL": "flowers", "SQ04_P_TANK": "stall", "SQ04_P_TEMPLE": "none",
	"SQ05_P_OUTER": "notice", "SQ05_P_SHOP": "lamps", "SQ05_P_SIGN": "closed", "SQ05_P_STORE": "store",
	"SQ06_P_SPOT1": "photo", "SQ06_P_SPOT2": "photo",
	"SQ07_P_TEA": "tea", "SQ07_P_HOME": "house",
	# Search areas and the spot under the kite are not buildings: nothing stands there.
	"SQ07_P_CHURCH": "none", "SQ07_P_BEACH": "none", "SQ07_P_KITE": "none",
	"SQ08_P_BOXES": "stall", "SQ08_P_PAPER": "stall", "SQ08_P_SHELTER": "tent",
	"SQ09_P_CLINIC": "clinic", "SQ09_P_CORNER": "notice",
	"SQ10_P_NORTH": "notice", "SQ10_P_SORT": "tent", "SQ10_P_SOUTH": "notice", "SQ10_P_WEST": "notice",
	"SQ12_P_DESK": "office", "SQ12_P_GATE": "gate", "SQ12_P_SHOP": "sports",
	"SQ14_P_GATE": "school", "SQ14_P_PRINT": "print", "SQ14_P_SCHOOL": "notice",
	"SQ15_P_CLINIC": "clinic", "SQ15_P_LIBRARY": "books", "SQ15_P_STOP": "notice",
	"SQ16_P_A": "notice", "SQ16_P_B": "notice", "SQ16_P_C": "notice",
	"SQ17_P_DESK": "tent", "SQ17_P_SHELTER": "tent", "SQ17_P_SIGN": "warning", "SQ17_P_STORE": "store",
	"SQ18_P_CHARGER": "phones", "SQ18_P_HOME1": "house", "SQ18_P_HOME2": "house", "SQ18_P_SHOP": "store",
	"SQ19_P_OFFICE": "office", "SQ19_P_PRINTER": "print", "SQ19_P_TAILOR": "tailor",
	"SQ20_P_BOX": "power", "SQ20_P_MARKET": "stall", "SQ20_P_ROAD": "notice", "SQ20_P_SIGN": "warning",
	"SQ21_P_HOME": "house", "SQ21_P_OFFICE": "office", "SQ21_P_PRINT": "print",
	"SQ23_P_OFFICE": "office", "SQ23_P_ROAD": "notice", "SQ23_P_SHOP": "glass", "SQ23_P_SIGN": "warning",
	"SQ24_P_AUTO": "auto", "SQ24_P_BOARD": "notice", "SQ24_P_SHOP": "store",
	"SQ25_P_CLOCK": "notice", "SQ25_P_STONE": "notice", "SQ25_P_VIEW": "photo", "SQ25_P_WALL": "notice",
	"SQ26_P_HALL": "hall", "SQ26_P_JASMINE": "flowers", "SQ26_P_ROSE": "flowers",
	"SQ27_P_HOUSE": "house", "SQ27_P_LANE": "notice", "SQ27_P_ROAD": "notice",
}
## Places with their own painted name board (tools/art/make_quest_signs.py): row in the atlas.
## These boards are always painted, so they take no Label3D name slot.
const SIGN_ATLAS: String = "res://assets/textures/quest_signs.png"
const SIGN_ROWS: Dictionary = {"SQ02_P_COFFEE": 0, "SQ02_P_TAILOR": 1, "SQ02_P_BOOKS": 2, "SQ02_P_TEA": 3}
const SIGN_ROW_COUNT: int = 4
## Each row is 1920 x 256 px of the 2048 x 1024 atlas.
const SIGN_U: float = 1920.0 / 2048.0
const SIGN_W: float = 6.9
const SIGN_H: float = 0.92
@export var pack: MissionPack = preload("res://data/missions/career_quests.tres")
var places: Array[Dictionary] = [] # {key, kind, node}
var _names: Array[Label3D] = []
var _player: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _sign_material: StandardMaterial3D
var _sign_meshes: Dictionary = {} # row -> QuadMesh-like ArrayMesh

func _ready() -> void:
	var seen: Dictionary = {}
	for quest: MissionDef in pack.missions:
		for stage: MissionStage in quest.stages:
			if stage.place_key != "" and stage.place_options.is_empty():
				_add(seen, stage.place_key, stage.place_pos, stage.target)
			for option: String in stage.place_options:
				_add(seen, str(stage.place_options[option]), stage.place_pos_options[option] as Vector3, stage.target_options[option] as Vector3)
	for i: int in NAME_SLOTS:
		var label: Label3D = Label3D.new()
		SignGlow.label(label)
		label.font = UIKit.title_font()
		label.font_size = 40
		label.pixel_size = 0.0075
		label.outline_size = 0
		label.modulate = Color(1.0, 0.92, 0.6)
		label.double_sided = false
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		label.visible = false
		add_child(label)
		_names.append(label)
	SignalBus.player_pose_updated.connect(func(p: Vector3, _f: Vector3) -> void: _player = p)

func _add(seen: Dictionary, key: String, at: Vector3, road: Vector3) -> void:
	if seen.has(key) or at == Vector3.ZERO:
		return
	seen[key] = true
	var kind: String = str(KINDS.get(key, "notice"))
	if kind == "none":
		return
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = QuestPlaceKit.mesh(kind)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = VISIBLE_M
	node.visibility_range_end_margin = ViewRange.margin(VISIBLE_M)
	var yaw: float = atan2(road.x - at.x, road.z - at.z)
	add_child(node)
	node.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0.0, at.z))
	if SIGN_ROWS.has(key):
		var board: MeshInstance3D = MeshInstance3D.new()
		board.name = "Board"
		board.mesh = _sign_mesh(int(SIGN_ROWS[key]))
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board.visibility_range_end = VISIBLE_M
		board.visibility_range_end_margin = ViewRange.margin(VISIBLE_M)
		node.add_child(board)
		board.position = Vector3(0.0, QuestPlaceKit.SIGN_Y, float(BOARD_Z_BY_KIND.get(kind, BOARD_Z)) - 0.025)
	SignalBus.ground_snap_requested.emit(node)
	places.append({"key": key, "kind": kind, "node": node})

## One quad per painted board, its UVs on that board's row of the shared atlas (one material).
func _sign_mesh(row: int) -> ArrayMesh:
	if _sign_meshes.has(row):
		return _sign_meshes[row]
	if _sign_material == null:
		_sign_material = StandardMaterial3D.new()
		_sign_material.albedo_texture = load(SIGN_ATLAS) as Texture2D
		SignGlow.material(_sign_material, _sign_material.albedo_texture)
		_sign_material.roughness = 0.8
		_sign_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var v0: float = float(row) / SIGN_ROW_COUNT
	var v1: float = float(row + 1) / SIGN_ROW_COUNT
	var hw: float = SIGN_W * 0.5
	var hh: float = SIGN_H * 0.5
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	var corners: Array[Vector3] = [Vector3(-hw, -hh, 0), Vector3(hw, -hh, 0), Vector3(hw, hh, 0), Vector3(-hw, hh, 0)]
	var uvs: Array[Vector2] = [Vector2(0.0, v1), Vector2(SIGN_U, v1), Vector2(SIGN_U, v0), Vector2(0.0, v0)]
	for i: int in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uvs[i])
		st.add_vertex(corners[i])
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_material(0, _sign_material)
	_sign_meshes[row] = mesh
	return mesh

func _process(delta: float) -> void:
	if _sign_material != null:
		_sign_material.emission_energy_multiplier = SignGlow.energy(GameState.shift_minute, GameState.is_raining)
	_elapsed += delta
	if _elapsed < REFRESH_S:
		return
	_elapsed = 0.0
	var near: Array[Dictionary] = []
	for place: Dictionary in places:
		if QuestPlaceKit.has_board(str(place["kind"])) and not SIGN_ROWS.has(str(place["key"])):
			var d: float = (place["node"] as Node3D).global_position.distance_to(_player)
			if d <= NAME_M:
				near.append({"d": d, "place": place})
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
	for i: int in NAME_SLOTS:
		_names[i].visible = i < near.size()
		if i < near.size():
			var place: Dictionary = near[i]["place"]
			var node: Node3D = place["node"]
			_names[i].text = tr(str(place["key"]))
			_names[i].global_transform = node.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, QuestPlaceKit.SIGN_Y, float(BOARD_Z_BY_KIND.get(place["kind"], BOARD_Z))))
