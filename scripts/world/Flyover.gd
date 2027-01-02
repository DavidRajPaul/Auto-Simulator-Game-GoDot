class_name Flyover
extends Node3D
## Raised flyover decks from data/world/flyovers.json (tools/osm/build_flyover.py): road surface,
## lane paint, slotted parapets, ramp walls, columns and collision, and the junction's scenery:
## high masts, rooftop hoardings, chevrons, the loop's lawn and two landmark blocks. Side-by-side
## carriageways are one deck, divided by flexible posts (owner's notes, 31 Dec).

const DRAW_LIFT: float = 0.075 ## Drawn surface above the collision deck (ground asphalt is 0.06).
const SLAB_M: float = 0.7
const PARAPET_H: float = 0.9
const PARAPET_W: float = 0.3
const SOLID_BELOW_M: float = 3.0 ## Ramps lower than this are walled down to the ground.
const PIER_EVERY_M: float = 24.0
const ASPHALT: Color = Color(0.31, 0.31, 0.32)
const PAINT: Color = Color(0.88, 0.88, 0.86)
const CONCRETE: Color = Color(0.66, 0.64, 0.6)
const MERGE_WITHIN_M: float = 13.0 ## Opposite carriageways closer than this share one deck.
const POST_EVERY_M: float = 2.0
const WALL_TILE_M: float = 4.0
const COLUMN: Color = Color(0.58, 0.57, 0.54)
const POST: Color = Color(0.2, 0.13, 0.11)
const POST_RED: Color = Color(0.72, 0.28, 0.12)
const ARCH_WALL: Color = Color(0.8, 0.68, 0.47)
const GLASS: Color = Color(0.2, 0.24, 0.3)
const DARK: Color = Color(0.16, 0.16, 0.17)
const USMAN: String = "Usman Road Flyover"
## Two-way city bridges built with the T. Nagar kit (divider, heritage posts, railed underside).
const CITY: Array[String] = [USMAN, "Mahalingapuram Flyover", "Kodambakkam Railway Flyover", BAZULLA, GOPATHI, SATHYAM, ROYAPETTAH, MUSIC, ALWARPET, MOOPANAR]
const KODAMBAKKAM: String = "Kodambakkam Railway Flyover"
const MAHALINGAPURAM: String = "Mahalingapuram Flyover"
const BAZULLA: String = "Bazulla Flyover"
const GOPATHI: String = "Gopathi Narayana Flyover"
const SATHYAM: String = "Sathyam Flyover"
const ROYAPETTAH: String = "Royapettah Flyover"
const MUSIC: String = "Music Academy Flyover"
const ALWARPET: String = "Alwarpet Flyover"
const MOOPANAR: String = "G.K. Moopanar Flyover"
const BAZULLA_TAIL: String = "Bazulla Flyover south-west landing" ## Scenery past the map edge.
const BAZULLA_HALF: float = 2.5
const TURN_GAP: Vector2 = Vector2(-3076.0, -3060.0) ## x range left open in Bazulla's fence.
const FOOTPATH_M: float = 1.15
const WALL_H: float = 2.1 ## The railway compound wall.
const CRASH_H: float = 0.8
const ORANGE_POST: Color = Color(0.93, 0.36, 0.08)
const MURAL: Array[Color] = [Color(0.86, 0.2, 0.24), Color(0.96, 0.7, 0.12), Color(0.12, 0.55, 0.62), Color(0.45, 0.24, 0.6),
	Color(0.2, 0.6, 0.3), Color(0.93, 0.44, 0.1)]
const STEEL: Color = Color(0.36, 0.46, 0.56)
const IRON: Color = Color(0.09, 0.09, 0.1)
const BARRICADE: Color = Color(0.93, 0.42, 0.06)
const LAMP_EVERY_M: float = 18.0
const DIVIDER_H: float = 0.7
const BLUE_STEEL: Color = Color(0.34, 0.56, 0.76)
const PIPE: Color = Color(0.66, 0.74, 0.68)
const PIER_GREEN: Color = Color(0.42, 0.62, 0.4)
const CREEPER: Color = Color(0.13, 0.27, 0.11)
const PAVERS: Color = Color(0.6, 0.45, 0.4)
const BALLAST: Color = Color(0.47, 0.41, 0.34)
const SLEEPER: Color = Color(0.52, 0.5, 0.47)
const RAIL: Color = Color(0.64, 0.68, 0.72)
const UNDER_FLOOR_Y: float = 0.13 ## Over the lane paint of the mapped road the bridge follows.
const KERB_YELLOW: Color = Color(0.93, 0.74, 0.08)
const CANOPY: Array[Color] = [Color(0.85, 0.16, 0.14), Color(0.95, 0.78, 0.2), Color(0.34, 0.36, 0.72), Color(0.9, 0.9, 0.86)]
## Along the Usman deck, north to south (game z): orange police barricades, then low black and
## white blocks, then flexible bollards (owner's photos).
const BARRICADE_Z: Vector2 = Vector2(545.0, 800.0)
const BOLLARD_FROM_Z: float = 1350.0

var arcot: ArcotKit
var bazulla: BazullaKit
var _rail_mat: StandardMaterial3D
var gopathi: GopathiKit
var sathyam: SathyamKit
var royapettah: RoyapettahKit
var music: MusicAcademyKit
var alwarpet: AlwarpetKit
var moopanar: MoopanarKit
var thiruvika: ThiruVikaKit
var _bridge: SurfaceTool ## Surfaces drawn with the procedural bridge shader.
var _bridge_mat: ShaderMaterial
var _usman: bool = false
var _lamp_glow: StandardMaterial3D
var _pool_glow: StandardMaterial3D
var _lantern: SurfaceTool
var _pools: SurfaceTool
var showrooms: ShowroomKit
var lamp_count: int = 0

var _decks: Array[Dictionary] = [] # {pts: PackedVector3Array, half: float}
var _graph: RoadGraph
var _faces: PackedVector3Array = PackedVector3Array()
var pier_count: int = 0
var _tracks: Array = [] ## Rail pieces [x1, z1, x2, z2]: no pier may stand on one.
var _rail_x: Vector2 = Vector2.ZERO ## The railway strip (x), where no pier may stand.
var _rail_z: Vector2 = Vector2.ZERO
var post_count: int = 0
var _walls: SurfaceTool
var _ads: SurfaceTool
var _lamps: SurfaceTool
var _ad_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _wait: float = 0.0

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
		out.append({"flyover": str(d["flyover"]), "edge": int(d["edge"]), "w": float(d["w"]), "pts": pts})
	return out

## Edges the flyover file closes to traffic.
static func closed_edges(path: String) -> PackedInt32Array:
	var out: PackedInt32Array = PackedInt32Array()
	if FileAccess.file_exists(path):
		for i: float in (JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary).get("closed", []):
			out.append(int(i))
	return out

## One set of meshes per flyover, so the far one is culled.
func build(path: String, graph: RoadGraph, road_material: Material) -> void:
	_graph = graph
	var all: Array[Dictionary] = read(path)
	if all.is_empty():
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
	for usman: bool in [false, true]:
		_decks.clear()
		for d: Dictionary in all:
			if CITY.has(str(d["flyover"])) == usman:
				_decks.append({"pts": d["pts"], "half": float(d["w"]) * 0.5, "name": str(d["flyover"])})
		var tail: Array = (data.get("bazulla", {}) as Dictionary).get("tail", []) as Array
		if usman and not tail.is_empty():
			var pts: PackedVector3Array = PackedVector3Array()
			for p: Array in tail:
				pts.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
			_decks.append({"pts": pts, "half": BAZULLA_HALF, "name": BAZULLA_TAIL})
		if not _decks.is_empty():
			_build_one(data, road_material, usman)
	var holder: StaticBody3D = StaticBody3D.new()
	var shape: ConcavePolygonShape3D = ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_faces)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	holder.add_child(col)
	add_child(holder)
	_drop_builders(self)

## Frees the mesh builders the kits keep in member variables. Each one holds a CPU copy of every
## vertex it committed (4 million across the flyovers, ~750 MB), which the mesh no longer needs.
## SurfaceTool.clear() keeps that buffer, so the reference itself has to go.
static func _drop_builders(node: Node) -> void:
	for p: Dictionary in node.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and node.get(str(p["name"])) is SurfaceTool:
			node.set(str(p["name"]), null)
	for child: Node in node.get_children():
		_drop_builders(child)

func _build_one(data: Dictionary, road_material: Material, usman: bool) -> void:
	var tag: String = "Usman" if usman else ""
	_usman = usman
	var road: SurfaceTool = SurfaceTool.new()
	road.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body: SurfaceTool = SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_walls = SurfaceTool.new()
	_walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ads = SurfaceTool.new()
	_ads.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lamps = SurfaceTool.new()
	_lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	_bridge = SurfaceTool.new()
	_bridge.begin(Mesh.PRIMITIVE_TRIANGLES)
	if data.has("rail"):
		var rail: Dictionary = data["rail"] as Dictionary
		_rail_x = Vector2(float(rail["x"][0]), float(rail["x"][1]))
		_rail_z = Vector2(float(rail["z"][0]), float(rail["z"][1]))
		_tracks = rail["tracks"] as Array
		if usman:
			_railway(body, rail["tracks"] as Array)
			_railway_walls(body, rail)
	if usman:
		bazulla = BazullaKit.new()
		bazulla.name = "Bazulla"
		add_child(bazulla)
		bazulla.begin()
		gopathi = GopathiKit.new()
		gopathi.name = "Gopathi"
		add_child(gopathi)
		gopathi.begin()
		sathyam = SathyamKit.new()
		sathyam.name = "Sathyam"
		add_child(sathyam)
		sathyam.begin()
		royapettah = RoyapettahKit.new()
		royapettah.name = "Royapettah"
		add_child(royapettah)
		royapettah.begin()
		music = MusicAcademyKit.new()
		music.name = "MusicAcademy"
		add_child(music)
		music.begin()
		alwarpet = AlwarpetKit.new()
		alwarpet.name = "Alwarpet"
		add_child(alwarpet)
		alwarpet.begin()
		moopanar = MoopanarKit.new()
		moopanar.name = "Moopanar"
		add_child(moopanar)
		moopanar.begin()
		thiruvika = ThiruVikaKit.new()
		thiruvika.name = "ThiruVika"
		add_child(thiruvika)
		thiruvika.begin()
	for i: int in _decks.size():
		_deck(i, road, body)
	if usman:
		_usman_furniture(body)
		_chevrons(body)
		var extra: Dictionary = data.get("usman", {}) as Dictionary
		_under_bridge(body, extra.get("under", []) as Array, extra.get("umbrellas", []) as Array)
	else:
		_scenery(data, body)
	_add_mesh("Deck" + tag, road, road_material)
	var concrete: StandardMaterial3D = StandardMaterial3D.new()
	concrete.vertex_color_use_as_albedo = true
	concrete.vertex_color_is_srgb = true
	concrete.roughness = 0.9
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Structure" + tag, body, concrete)
	var wall: StandardMaterial3D = StandardMaterial3D.new()
	wall.albedo_texture = load("res://assets/textures/usman_wall.png" if usman else "res://assets/textures/flyover_wall.png") as Texture2D
	wall.roughness = 0.9
	wall.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Parapets" + tag, _walls, wall)
	if usman:
		_bridge_mat = ShaderMaterial.new()
		_bridge_mat.shader = load("res://assets/shaders/bridge_pbr.gdshader") as Shader
		_add_mesh("BridgeKodambakkam", _bridge, _bridge_mat)
		arcot = ArcotKit.new()
		arcot.name = "Arcot"
		add_child(arcot)
		arcot.build_arcot(data.get("arcot", {}) as Dictionary)
		_faces.append_array(arcot.faces)
		_drop_builders(arcot)
		_bazulla_extras(data.get("bazulla", {}) as Dictionary)
		gopathi.finish(data.get("gopathi", {}) as Dictionary)
		_faces.append_array(gopathi.faces)
		_drop_builders(gopathi)
		sathyam.finish(data.get("sathyam", {}) as Dictionary)
		_faces.append_array(sathyam.faces)
		_drop_builders(sathyam)
		royapettah.finish(data.get("royapettah", {}) as Dictionary)
		_faces.append_array(royapettah.faces)
		_drop_builders(royapettah)
		music.finish(data.get("music", {}) as Dictionary)
		_faces.append_array(music.faces)
		_drop_builders(music)
		alwarpet.finish(data.get("alwarpet", {}) as Dictionary)
		_faces.append_array(alwarpet.faces)
		_drop_builders(alwarpet)
		moopanar.finish(data.get("moopanar", {}) as Dictionary)
		_faces.append_array(moopanar.faces)
		_drop_builders(moopanar)
		thiruvika.finish(data.get("thiruvika", {}) as Dictionary)
		_faces.append_array(thiruvika.faces)
		_drop_builders(thiruvika)
		_finish_usman(data.get("usman", {}) as Dictionary)
		return
	_ad_mat = StandardMaterial3D.new()
	_ad_mat.albedo_texture = load("res://assets/textures/hoardings.png") as Texture2D
	SignGlow.material(_ad_mat, _ad_mat.albedo_texture)
	_add_mesh("Hoardings", _ads, _ad_mat)
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = Color(0.92, 0.9, 0.82)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = Color(1.0, 0.9, 0.68)
	_lamp_mat.emission_energy_multiplier = 0.0
	_add_mesh("MastLamps", _lamps, _lamp_mat)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0
		_update_usman()
	else:
		return
	if _ad_mat != null:
		_ad_mat.emission_energy_multiplier = SignGlow.energy(GameState.shift_minute, GameState.is_raining)
		_lamp_mat.emission_energy_multiplier = 2.2 * SignGlow.amount(GameState.shift_minute, GameState.is_raining)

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
		# Where the other direction runs alongside, the deck reaches to the line between them.
		var ma: float = _median(index, k - 1)
		var mb: float = _median(index, k)
		var al: float = absf(ma) * 0.5 if ma > 0.0 and mb > 0.0 else half
		var bl: float = absf(mb) * 0.5 if ma > 0.0 and mb > 0.0 else half
		var ar: float = absf(ma) * 0.5 if ma < 0.0 and mb < 0.0 else half
		var br: float = absf(mb) * 0.5 if ma < 0.0 and mb < 0.0 else half
		_quad(road, a + la * al + lift, b + lb * bl + lift, b - lb * br + lift, a - la * ar + lift, ASPHALT, 0.0)
		_face_quad(a + la * al, b + lb * bl, b - lb * br, a - la * ar)
		var paint_lift: Vector3 = lift + Vector3.UP * 0.012
		var divided: float = signf(ma) if signf(ma) == signf(mb) else 0.0
		for side: float in [-1.0, 1.0]:
			if side != divided:
				_strip(road, a, b, la, lb, side * (half - 0.25), 0.12, paint_lift)
		if divided != 0.0:
			# A double white line each side of the posts (this carriageway paints its own).
			for gap: float in [0.3, 0.55]:
				_strip(road, a, b, la, lb, divided * (absf(ma + mb) * 0.25 - gap), 0.1, paint_lift)
		var walked: bool = str(_decks[index].get("name", "")) == KODAMBAKKAM
		var y_shaped: bool = str(_decks[index].get("name", "")).begins_with(BAZULLA)
		var painted: bool = str(_decks[index].get("name", "")) == GOPATHI
		var railed: SathyamKit = _railed(str(_decks[index].get("name", "")))
		var fa: float = _footpath(a.y) if walked else 0.0
		var fb: float = _footpath(b.y) if walked else 0.0
		if _usman:
			if walked or (railed != null and not railed.twin and not railed.oneway):
				_delineators(a, b, lift)
			elif not y_shaped and not painted and railed == null: # one-way decks: the fence between the arms is drawn below
				_divider(body, a, b, lift)
			if railed == null or railed != moopanar: # Moopanar paints its own girders
				_girders(body, a, b, la, lb, half + (fa + fb) * 0.5)
		elif fposmod(run, 8.0) < 4.0:
			_strip(road, a, b, la, lb, 0.0, 0.12, paint_lift)
		var lower: int = _median_partner(index, k)
		if painted and divided != 0.0 and lower > index:
			var ga: Vector3 = a + la * (divided * absf(ma) * 0.5)
			var gb: Vector3 = b + lb * (divided * absf(mb) * 0.5)
			_face_quad(ga, gb, gb + Vector3.UP * DIVIDER_H, ga + Vector3.UP * DIVIDER_H)
			gopathi.divide(ga + lift, gb + lift)
		elif railed != null and divided != 0.0 and lower > index:
			var ra: Vector3 = a + la * (divided * absf(ma) * 0.5)
			var rb: Vector3 = b + lb * (divided * absf(mb) * 0.5)
			_face_quad(ra, rb, rb + Vector3.UP * DIVIDER_H, ra + Vector3.UP * DIVIDER_H)
			railed.median(ra + lift, rb + lift, run)
		elif y_shaped and divided != 0.0 and lower > index:
			_bazulla_median(a, b, la * (divided * absf(ma) * 0.5), lb * (divided * absf(mb) * 0.5), lift)
		elif divided != 0.0 and lower > index:
			var along: float = POST_EVERY_M - fposmod(run, POST_EVERY_M)
			while along <= seg:
				var t: float = along / maxf(seg, 0.01)
				var off: Vector3 = la.lerp(lb, t) * (divided * absf(lerpf(ma, mb, t)) * 0.5)
				_post(body, a.lerp(b, t) + off + lift)
				along += POST_EVERY_M
		for side: float in [-1.0, 1.0]:
			if side == divided:
				continue
			var ea: Vector3 = a + la * (side * half)
			var eb: Vector3 = b + lb * (side * half)
			var oa: Vector3 = a + la * (side * (half + PARAPET_W))
			var ob: Vector3 = b + lb * (side * (half + PARAPET_W))
			# No wall across the other carriageway where two arms of the flyover meet.
			if maxf(a.y, b.y) < 0.25 or _on_other_deck(index, (ea + eb) * 0.5):
				continue
			if walked:
				_bridge_side(body, a, b, la * side, lb * side, half, fa, fb, run, seg)
				continue
			if railed != null:
				railed.edge(a, b, la * side, lb * side, half, run, seg, SOLID_BELOW_M)
				continue
			if painted:
				gopathi.parapet(a, b, la * side, lb * side, half, run, seg, SOLID_BELOW_M)
				continue
			if y_shaped:
				_white_wall(a, b, la * side, lb * side, half, run, seg)
				continue
			var up: Vector3 = Vector3.UP * PARAPET_H
			var u0: float = run / WALL_TILE_M
			var u1: float = (run + seg) / WALL_TILE_M
			_textured(_walls, ea + up, eb + up, eb, ea, u0, u1, 0.0, 0.7)
			_textured(_walls, oa + up, ob + up, ob, oa, u0, u1, 0.0, 0.7)
			_textured(_walls, ea + up, eb + up, ob + up, oa + up, u0, u1, 0.02, 0.04)
			# The black-and-white kerb at its foot.
			var ka: Vector3 = a + la * (side * (half - 0.22))
			var kb: Vector3 = b + lb * (side * (half - 0.22))
			var ky: Vector3 = Vector3.UP * (DRAW_LIFT + 0.2)
			_textured(_walls, ka + ky, kb + ky, kb, ka, u0, u1, 0.72, 0.99)
			_textured(_walls, ka + ky, kb + ky, eb + ky, ea + ky, u0, u1, 0.72, 0.99)
			_face_quad(ea, eb, eb + up, ea + up)
			if _usman and minf(a.y, b.y) < SOLID_BELOW_M and maxf(a.y, b.y) > 0.6:
				_pillar_cap(body, ob, lb)
			var down_a: float = a.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
			var down_b: float = b.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
			_quad(body, oa - Vector3.UP * down_a, ob - Vector3.UP * down_b, ob, oa, CONCRETE.darkened(0.12))
			if minf(a.y, b.y) < SOLID_BELOW_M:
				_face_quad(oa - Vector3.UP * down_a, ob - Vector3.UP * down_b, ob, oa)
				_poster(oa, ob, b.y, lb * side, k)
		if minf(a.y, b.y) >= SOLID_BELOW_M:
			var drop: Vector3 = Vector3.UP * SLAB_M
			_quad(body, a + la * (al + PARAPET_W + fa) - drop, b + lb * (bl + PARAPET_W + fb) - drop,
				b - lb * (br + PARAPET_W + fb) - drop, a - la * (ar + PARAPET_W + fa) - drop, CONCRETE.darkened(0.3))
		run += seg
		since_pier += seg
		# Where Bazulla's arms run side by side, one column between them carries both.
		var second: bool = (y_shaped or painted) and divided != 0.0 and lower >= 0 and lower < index
		if since_pier >= PIER_EVERY_M and b.y > 3.5 and not second and pier_clear(Vector2(b.x, b.z)):
			since_pier = 0.0
			if painted:
				pier_count += 1
				gopathi.pier(b + (lb * (divided * absf(mb) * 0.5) if divided != 0.0 else Vector3.ZERO), lb,
					b.y - SLAB_M, half + (absf(mb) * 0.5 if divided != 0.0 else 0.0))
			elif railed != null:
				pier_count += 1
				railed.flared_pier(b, lb, b.y - SLAB_M, half)
			elif y_shaped:
				_fan_pier(b + (lb * (divided * absf(mb) * 0.5) if divided != 0.0 else Vector3.ZERO), lb,
					b.y - SLAB_M, half + (absf(mb) * 0.5 if divided != 0.0 else 0.0))
			else:
				_pier(body, b, lb, b.y - SLAB_M)
			if str(_decks[index].get("name", "")) == MAHALINGAPURAM:
				_mural(body, b, lb, b.y - SLAB_M)

## The fence between Bazulla's arms; a gap near the split lets an auto turn round.
func _bazulla_median(a: Vector3, b: Vector3, ma: Vector3, mb: Vector3, lift: Vector3) -> void:
	var p: Vector3 = a + ma
	var q: Vector3 = b + mb
	if p.x < TURN_GAP.y and p.x > TURN_GAP.x:
		return
	var rail: Vector3 = Vector3.UP * DIVIDER_H
	_face_quad(p, q, q + rail, p + rail)
	bazulla.fence(p + lift, q + lift)

## The white crash wall with its sloped foot; low ramps are walled to the ground with a ribbed
## brown base.
func _white_wall(a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, run: float, seg: float) -> void:
	var up: Vector3 = Vector3.UP * PARAPET_H
	var foot: Vector3 = Vector3.UP * 0.25
	var ia: Vector3 = a + la * (half - 0.18)
	var ib: Vector3 = b + lb * (half - 0.18)
	var ka: Vector3 = a + la * half
	var kb: Vector3 = b + lb * half
	var oa: Vector3 = a + la * (half + PARAPET_W)
	var ob: Vector3 = b + lb * (half + PARAPET_W)
	var white: Color = Color(0.86, 0.85, 0.8)
	_finish(ka + foot, kb + foot, ib, ia, white.darkened(0.22), 0.0, run, run + seg, 0.0, 0.3)
	_finish(ka + up, kb + up, kb + foot, ka + foot, white, 0.0, run, run + seg, 0.0, 0.65)
	_finish(ka + up, kb + up, ob + up, oa + up, white.darkened(0.05), 0.0, run, run + seg, 0.0, PARAPET_W)
	_face_quad(ka, kb, kb + up, ka + up)
	var low: bool = minf(a.y, b.y) < SOLID_BELOW_M
	var down_a: float = a.y if low else SLAB_M
	var down_b: float = b.y if low else SLAB_M
	_finish(oa + up, ob + up, ob - Vector3.UP * down_b, oa - Vector3.UP * down_a, white.darkened(0.14), 0.0,
		run, run + seg, 0.0, PARAPET_H + down_a)
	if low:
		_face_quad(oa - Vector3.UP * down_a, ob - Vector3.UP * down_b, ob, oa)
		var out_a: Vector3 = oa + la * 0.03
		var out_b: Vector3 = ob + lb * 0.03
		var tall: float = minf(1.3, minf(a.y, b.y))
		if tall > 0.2:
			var ya: Vector3 = Vector3(out_a.x, tall, out_a.z)
			var yb: Vector3 = Vector3(out_b.x, tall, out_b.z)
			_finish(ya, yb, Vector3(out_b.x, 0.0, out_b.z), Vector3(out_a.x, 0.0, out_a.z), Color(0.42, 0.33, 0.27), 1.0,
				run, run + seg, 0.0, tall)

## A round column that fans out into a wide head, in a low ring of planter wall.
func _fan_pier(at: Vector3, left: Vector3, top: float, reach: float) -> void:
	pier_count += 1
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var cream: Color = Color(0.74, 0.7, 0.6)
	var neck: Vector3 = base + Vector3.UP * maxf(top - 2.2, 1.0)
	var head: Vector3 = base + Vector3.UP * top
	var wide: Vector3 = left * (reach * 0.85)
	var thin: Vector3 = left * 0.8
	var deep: Vector3 = fwd * 0.7
	for face: float in [-1.0, 1.0]:
		_finish(head - wide + deep * face, head + wide + deep * face, neck + thin + deep * face, neck - thin + deep * face,
			cream, 0.0, 0.0, reach * 2.0, 0.0, 2.2)
	for way: float in [-1.0, 1.0]:
		_finish(head + wide * way - deep, head + wide * way + deep, neck + thin * way + deep, neck + thin * way - deep,
			cream.darkened(0.12), 0.0, 0.0, 1.4, 0.0, 2.2)
	var low: Vector3 = Vector3.UP * neck.y
	for i: int in 4:
		var x: Array[Vector3] = [thin + deep, -thin + deep, -thin - deep, thin - deep]
		_finish(base + x[i] + low, base + x[(i + 1) % 4] + low, base + x[(i + 1) % 4], base + x[i], cream.darkened(0.05), 0.0,
			0.0, 1.6, 0.0, neck.y)
	for i: int in 12:
		var t0: float = TAU * i / 12.0
		var t1: float = TAU * (i + 1) / 12.0
		var p: Vector3 = base + left * (cos(t0) * 1.9) + fwd * (sin(t0) * 2.4)
		var q: Vector3 = base + left * (cos(t1) * 1.9) + fwd * (sin(t1) * 2.4)
		var h: Vector3 = Vector3.UP * 0.5
		_finish(p + h, q + h, q, p, Color(0.6, 0.58, 0.53), 0.0, 0.0, 1.0, 0.0, 0.5)

## White arches where the two arms cross the railway, and the barrier at the map's edge.
func _bazulla_extras(info: Dictionary) -> void:
	for d: Dictionary in _decks:
		if str(d.get("name", "")) != BAZULLA:
			continue
		var pts: PackedVector3Array = d["pts"]
		var half: float = d["half"]
		var over: PackedInt32Array = PackedInt32Array()
		for k: int in pts.size():
			var p: Vector3 = pts[k]
			if p.x < -3094.0 and p.y > 3.5 and p.z > 70.0 and p.z < 190.0:
				over.append(k)
		if over.size() > 3:
			for side: float in [-1.0, 1.0]:
				var edge: PackedVector3Array = PackedVector3Array()
				for k: int in over:
					edge.append(pts[k] + _left(pts, k) * (side * (half + 0.6)))
				bazulla.arch(edge, 6.0)
		var end: Vector3 = pts[pts.size() - 1]
		if end.x < -3155.0 and end.z > 190.0:
			var out: Vector3 = (end - pts[pts.size() - 2]).normalized()
			bazulla.barrier(end - out * 0.4, out, half)
	bazulla.lane(info.get("tail", []) as Array)
	bazulla.finish(info)
	_faces.append_array(bazulla.faces)
	_drop_builders(bazulla)

## Signed distance (+ = left) to a carriageway running the other way alongside point k, or 0.
func _median(index: int, k: int) -> float:
	return float(_alongside(index, k)[0])

func _median_partner(index: int, k: int) -> int:
	return int(_alongside(index, k)[1])

func _alongside(index: int, k: int) -> Array:
	var pts: PackedVector3Array = _decks[index]["pts"]
	var half: float = _decks[index]["half"]
	var p: Vector3 = pts[k]
	var left: Vector3 = _left(pts, k)
	var best: Array = [0.0, -1]
	for j: int in _decks.size():
		if j == index:
			continue
		var other: PackedVector3Array = _decks[j]["pts"]
		for m: int in range(1, other.size()):
			var q: Vector3 = Geometry3D.get_closest_point_to_segment(p, other[m - 1], other[m])
			var across: Vector3 = Vector3(q.x - p.x, 0.0, q.z - p.z)
			var d: float = across.length()
			if d < half + float(_decks[j]["half"]) - 0.5 or d > MERGE_WITHIN_M or absf(q.y - p.y) > 0.6:
				continue
			if absf(across.dot(left)) < d * 0.95:
				continue
			if int(best[1]) < 0 or d < absf(float(best[0])):
				best = [d * signf(across.dot(left)), j]
	return best

func _post(st: SurfaceTool, at: Vector3) -> void:
	post_count += 1
	var col: Color = POST_RED if post_count % 9 == 0 else POST
	var rx: Vector3 = Vector3(0.05, 0.0, 0.0)
	var rz: Vector3 = Vector3(0.0, 0.0, 0.05)
	var ring: Array[Vector3] = [at + rx, at + rz, at - rx, at - rz]
	for i: int in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		_quad(st, p, q, q + Vector3.UP * 0.75, p + Vector3.UP * 0.75, col)

## A film-poster patch on an outer ramp wall, one bay in five.
func _poster(oa: Vector3, ob: Vector3, height: float, out: Vector3, k: int) -> void:
	if k % 5 != 0 or height < 1.8:
		return
	var push: Vector3 = out * 0.03
	var up: Vector3 = Vector3.UP
	var base: Vector3 = Vector3.UP * (height - 1.5)
	_ad(oa - Vector3.UP * oa.y + base + up * 1.1 + push, ob - Vector3.UP * ob.y + base + up * 1.1 + push,
		ob - Vector3.UP * ob.y + base + push, oa - Vector3.UP * oa.y + base + push, k / 5 % 8) if (ob - oa).dot(up.cross(out)) > 0.0 else \
		_ad(ob - Vector3.UP * ob.y + base + up * 1.1 + push, oa - Vector3.UP * oa.y + base + up * 1.1 + push,
		oa - Vector3.UP * oa.y + base + push, ob - Vector3.UP * ob.y + base + push, k / 5 % 8)

## Piers stay off every road that runs on the ground.
func pier_clear(p: Vector2) -> bool:
	for t: Array in _tracks:
		var from: Vector2 = Vector2(float(t[0]), float(t[1]))
		if p.distance_squared_to(from) < 400.0 and Geometry2D.get_closest_point_to_segment(
				p, from, Vector2(float(t[2]), float(t[3]))).distance_to(p) < 2.6:
			return false
	if p.x > _rail_x.x - 1.5 and p.x < _rail_x.y + 1.5 and p.y > _rail_z.x and p.y < _rail_z.y:
		return false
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

## A round column with a wider cap; between two carriageways it stands under the divider.
func _pier(st: SurfaceTool, at: Vector3, left: Vector3, top: float) -> void:
	pier_count += 1
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var steel: bool = _usman and at.z > 1000.0
	if _usman:
		_usman_pier(st, base, left, fwd, top, steel)
		return
	_round(st, base, 0.75, 0.0, top - 0.55, STEEL if steel else COLUMN)
	_box(st, base, left * 2.6, fwd * 0.6, top - 0.55, top, STEEL.darkened(0.2) if steel else CONCRETE)
	_round(st, base, 0.78, 0.0, 0.35, DARK)
	_round(st, base, 0.78, 0.35, 0.7, PAINT)

## A column under a flared hammerhead: green concrete (some wrapped in creeper) or blue steel.
func _usman_pier(st: SurfaceTool, base: Vector3, left: Vector3, fwd: Vector3, top: float, steel: bool) -> void:
	var paint: Color = BLUE_STEEL.darkened(0.15) if steel else PIER_GREEN
	_round(st, base, 0.65, 0.0, top - 1.3, paint)
	if not steel and pier_count % 2 == 0:
		for k: int in 6:
			_round(st, base, 0.72 + 0.1 * float(k % 2), 0.4 + k * 0.45, 0.85 + k * 0.45, CREEPER.lightened(0.12 * float(k % 3)), 7)
	var wide: Vector3 = left * 3.4
	var thin: Vector3 = left * 0.7
	var deep: Vector3 = fwd * 0.55
	var low: Vector3 = base + Vector3.UP * (top - 1.6)
	var mid: Vector3 = base + Vector3.UP * (top - 0.75)
	var high: Vector3 = base + Vector3.UP * (top - 0.35)
	for face: float in [-1.0, 1.0]:
		_quad(st, low - thin + deep * face, low + thin + deep * face, mid + wide + deep * face, mid - wide + deep * face, paint)
		_quad(st, mid - wide + deep * face, mid + wide + deep * face, high + wide + deep * face, high - wide + deep * face, paint.lightened(0.08))
		_quad(st, low + thin * face - deep, low + thin * face + deep, mid + wide * face + deep, mid + wide * face - deep, paint.darkened(0.2))
		_quad(st, mid + wide * face - deep, mid + wide * face + deep, high + wide * face + deep, high + wide * face - deep, paint.darkened(0.1))
	_round(st, base, 0.68, 0.0, 0.35, IRON)
	_round(st, base, 0.68, 0.35, 0.7, KERB_YELLOW)

func _round(st: SurfaceTool, c: Vector3, r: float, y0: float, y1: float, col: Color, sides: int = 8) -> void:
	for i: int in sides:
		var p: Vector3 = c + Vector3(cos(TAU * i / sides), 0.0, sin(TAU * i / sides)) * r
		var q: Vector3 = c + Vector3(cos(TAU * (i + 1) / sides), 0.0, sin(TAU * (i + 1) / sides)) * r
		_quad(st, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1, col)
		_face_quad(p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1)

func _textured(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float, u1: float, v0: float, v1: float) -> void:
	var uv: Array[Vector2] = [Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]
	var v: Array[Vector3] = [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color.WHITE) # the lantern mesh mixes these with coloured quads
		st.set_uv(uv[i])
		st.add_vertex(v[i])

## Advertisement `cell` of hoardings.png on a quad given top-left, top-right, bottom-right, bottom-left.
func _ad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, cell: int) -> void:
	var u0: float = float(cell % 2) * 0.5
	var v0: float = float(cell / 2) * 0.25
	_textured(_ads, a, b, c, d, u0, u0 + 0.5, v0, v0 + 0.25)

func _scenery(data: Dictionary, body: SurfaceTool) -> void:
	for m: Array in data.get("masts", []):
		_mast(body, Vector3(float(m[0]), 0.0, float(m[1])))
	for h: Array in data.get("hoardings", []):
		_hoarding(body, h)
	_chevrons(body)
	_lawn(body)
	if data.get("arched") != null:
		_arched_block(body, data["arched"] as Dictionary)
	if data.get("crown") != null:
		_crown(body, data["crown"] as Dictionary)

## A high mast: a 30 m tapering pole with a ring of floodlights.
func _mast(st: SurfaceTool, base: Vector3) -> void:
	_round(st, base, 0.32, 0.0, 12.0, COLUMN.lightened(0.15), 6)
	_round(st, base, 0.24, 12.0, 30.0, COLUMN.lightened(0.15), 6)
	_round(st, base, 1.3, 29.6, 29.85, DARK)
	for i: int in 8:
		var out: Vector3 = Vector3(cos(TAU * i / 8), 0.0, sin(TAU * i / 8))
		var side: Vector3 = Vector3(-out.z, 0.0, out.x) * 0.28
		var c: Vector3 = base + out * 1.45
		_textured(_lamps, c - side + Vector3.UP * 29.9, c + side + Vector3.UP * 29.9,
			c + side + out * 0.2 + Vector3.UP * 29.35, c - side + out * 0.2 + Vector3.UP * 29.35, 0.0, 1.0, 0.0, 1.0)

## [x, bottom, z, yaw, width, height, advertisement, roof height]: a board on a steel frame.
func _hoarding(st: SurfaceTool, h: Array) -> void:
	var yaw: float = float(h[3])
	var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var c: Vector3 = Vector3(float(h[0]), 0.0, float(h[2]))
	var half: Vector3 = right * (float(h[4]) * 0.6) # as large as the real ones
	var bottom: float = float(h[1])
	var tall: float = float(h[5]) * 1.4
	var stacked: bool = int(h[6]) % 3 == 0
	var top: float = bottom + tall * (2.1 if stacked else 1.0)
	for x: float in [-0.8, 0.0, 0.8]:
		_box(st, c + half * x, right * 0.12, fwd * 0.12, float(h[7]), top, DARK)
	for tier: int in (2 if stacked else 1):
		var y: Vector3 = Vector3.UP * (bottom + tall * 1.1 * tier)
		var face: Vector3 = c + fwd * 0.14 + y
		# Seen from the deck (fwd), the picture's left edge is on the viewer's left.
		var back: Vector3 = face - fwd * 0.04 # a plain sheet behind: no mirrored lettering
		_quad(st, back - half, back + half, back + half + Vector3.UP * tall, back - half + Vector3.UP * tall, COLUMN.darkened(0.2))
		_ad(face - half + Vector3.UP * tall, face + half + Vector3.UP * tall, face + half, face - half,
			(int(h[6]) + tier * 3) % 8)
	for x: float in [-0.6, 0.0, 0.6]:
		var at: Vector3 = c + half * x + fwd * 0.5 + Vector3.UP * (top + 0.25)
		_textured(_lamps, at - right * 0.2, at + right * 0.2, at + right * 0.2 - Vector3.UP * 0.18,
			at - right * 0.2 - Vector3.UP * 0.18, 0.0, 1.0, 0.0, 1.0)

## Orange chevron boards on the outer wall wherever a deck turns sharply.
func _chevrons(st: SurfaceTool) -> void:
	for d: Dictionary in _decks:
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(2, pts.size() - 2, 3):
			var before: Vector2 = Vector2(pts[k].x - pts[k - 2].x, pts[k].z - pts[k - 2].z)
			var after: Vector2 = Vector2(pts[k + 2].x - pts[k].x, pts[k + 2].z - pts[k].z)
			var turn: float = before.angle_to(after)
			if absf(turn) < 0.22 or pts[k].y < 0.6:
				continue
			var left: Vector3 = _left(pts, k)
			# Turning right in x/z (a positive angle) puts the outside on the left.
			var at: Vector3 = pts[k] + left * (signf(turn) * (float(d["half"]) + 0.05)) + Vector3.UP * (PARAPET_H + 0.55)
			var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
			var w: Vector3 = fwd * 0.35
			var tall: Vector3 = Vector3.UP * 0.45
			_quad(st, at - w - tall, at + w - tall, at + w + tall, at - w + tall, Color(0.95, 0.55, 0.05))
			var tip: Vector3 = at + fwd * (signf(turn) * -0.18) - left * (signf(turn) * 0.02)
			var back: Vector3 = at + fwd * (signf(turn) * 0.14) - left * (signf(turn) * 0.02)
			_quad(st, back + tall * 0.75, tip, back - tall * 0.75, tip + fwd * (signf(turn) * 0.16), DARK)

## Grass inside the loop ramp (the last deck edge); build_flyover.py plants it with StreetTrees.
func _lawn(st: SurfaceTool) -> void:
	var loop: PackedVector3Array = _decks[_decks.size() - 1]["pts"]
	var ring: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in loop:
		ring.append(Vector2(p.x, p.z))
	_flat(st, ring, 0.045, Color(0.3, 0.46, 0.2))

static func _ring(p: Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for i: int in range(0, p.size(), 2):
		out.append(Vector2(float(p[i]), float(p[i + 1])))
	return out

func _prism(st: SurfaceTool, ring: PackedVector2Array, y0: float, y1: float, col: Color) -> void:
	for i: int in ring.size():
		var p: Vector2 = ring[i]
		var q: Vector2 = ring[(i + 1) % ring.size()]
		var a: Vector3 = Vector3(p.x, y0, p.y)
		var b: Vector3 = Vector3(q.x, y0, q.y)
		var up: Vector3 = Vector3.UP * (y1 - y0)
		_quad(st, a, b, b + up, a + up, col.darkened(0.1 * float(i % 2)))
		_face_quad(a, b, b + up, a + up)
	_flat(st, ring, y1, col.darkened(0.25))

## A level polygon that faces up (clockwise from above is the front face).
func _flat(st: SurfaceTool, ring: PackedVector2Array, y: float, col: Color) -> void:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(ring)
	for i: int in range(0, tris.size(), 3):
		var a: Vector2 = ring[tris[i]]
		var b: Vector2 = ring[tris[i + 1]]
		var c: Vector2 = ring[tris[i + 2]]
		for p: Vector2 in ([a, b, c] if (b - a).cross(c - a) > 0.0 else [a, c, b]):
			st.set_color(col)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(Vector3(p.x, y, p.y))

## The beige office block at the junction: eight floors, deep piers and arched top windows.
func _arched_block(st: SurfaceTool, info: Dictionary) -> void:
	var ring: PackedVector2Array = _ring(info["p"] as Array)
	var h: float = float(info["h"])
	_prism(st, ring, 0.0, h, ARCH_WALL)
	var floor_h: float = (h - 4.5) / 7.0
	var clockwise: bool = Geometry2D.is_polygon_clockwise(ring)
	for i: int in ring.size():
		var p: Vector3 = Vector3(ring[i].x, 0.0, ring[i].y)
		var q: Vector3 = Vector3(ring[(i + 1) % ring.size()].x, 0.0, ring[(i + 1) % ring.size()].y)
		var length: float = p.distance_to(q)
		if length < 3.0:
			continue
		var along: Vector3 = (q - p) / length
		var out: Vector3 = Vector3(along.z, 0.0, -along.x) * (-1.0 if clockwise else 1.0)
		var bays: int = maxi(1, int(length / 3.4))
		var bay: float = length / bays
		for b: int in bays:
			var mid: Vector3 = p + along * (bay * (b + 0.5)) + out * 0.04
			var w: Vector3 = along * (bay * 0.32)
			for level: int in 7:
				var y: Vector3 = Vector3.UP * (4.8 + floor_h * level)
				var top: Vector3 = Vector3.UP * (floor_h * 0.62)
				_quad(st, mid - w + y, mid + w + y, mid + w + y + top, mid - w + y + top, GLASS)
				if level == 6: # the arched heads
					var springing: Vector3 = mid + y + top
					for n: int in 6:
						var a0: float = PI * n / 6.0
						var a1: float = PI * (n + 1) / 6.0
						_quad(st, springing, springing - w * cos(a0) + Vector3.UP * (w.length() * sin(a0)),
							springing - w * cos(a1) + Vector3.UP * (w.length() * sin(a1)), springing, GLASS)
			var fin: Vector3 = p + along * (bay * b) + out * 0.3
			_box(st, fin, along * 0.18, out * 0.3, 4.2, h + 0.4, ARCH_WALL.lightened(0.12))
		_quad(st, p + out * 1.1 + Vector3.UP * 3.9, q + out * 1.1 + Vector3.UP * 3.9, q + Vector3.UP * 4.3, p + Vector3.UP * 4.3, ARCH_WALL.lightened(0.18))
		_quad(st, p + out * 0.05 + Vector3.UP * 0.3, q + out * 0.05 + Vector3.UP * 0.3, q + out * 0.05 + Vector3.UP * 3.6, p + out * 0.05 + Vector3.UP * 3.6, GLASS.darkened(0.3))

## A white tower top with a sloped crown.
func _crown(st: SurfaceTool, info: Dictionary) -> void:
	var ring: PackedVector2Array = _ring(info["p"] as Array)
	var h: float = float(info["h"])
	var mid: Vector2 = Vector2.ZERO
	for p: Vector2 in ring:
		mid += p / ring.size()
	for step: int in 4:
		var shrink: float = 0.8 - 0.14 * step
		var tier: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in ring:
			tier.append(mid + (p - mid) * shrink + Vector2(1.2 * step, 0.0))
		_prism(st, tier, h + 2.8 * step, h + 2.8 * (step + 1), Color(0.9, 0.91, 0.92))

func _box(st: SurfaceTool, c: Vector3, rx: Vector3, rz: Vector3, y0: float, y1: float, col: Color,
		solid: bool = true) -> void:
	var ring: Array[Vector3] = [c + rx + rz, c + rx - rz, c - rx - rz, c - rx + rz]
	for i: int in 4:
		var p: Vector3 = ring[i]
		var q: Vector3 = ring[(i + 1) % 4]
		_quad(st, p + Vector3.UP * y0, q + Vector3.UP * y0, q + Vector3.UP * y1, p + Vector3.UP * y1, col)
		if solid:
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

# --- T. Nagar (Usman Road) ----------------------------------------------------

## Barricades, kerb blocks or bollards down the middle, by where the piece lies.
func _divider(st: SurfaceTool, a: Vector3, b: Vector3, lift: Vector3) -> void:
	var fwd: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x).normalized()
	var length: float = a.distance_to(b)
	var z: float = (a.z + b.z) * 0.5
	var step: float = 2.0 if z >= BARRICADE_Z.x and z < BARRICADE_Z.y else (1.0 if z < BOLLARD_FROM_Z else 2.0)
	var count: int = maxi(1, roundi(length / step))
	# One unbroken sheet down the middle: nothing for a wheel to wedge in between the pieces.
	var rail: Vector3 = Vector3.UP * DIVIDER_H
	_face_quad(a, b, b + rail, a + rail)
	for i: int in count:
		var p: Vector3 = a.lerp(b, (i + 0.5) / count) + lift
		var half: Vector3 = fwd * (length / count * 0.5)
		if z >= BARRICADE_Z.x and z < BARRICADE_Z.y:
			_box(st, p, side * 0.28, fwd * 0.18, 0.0, 0.14, IRON, false)
			for end: float in [-0.85, 0.85]:
				_box(st, p + fwd * end, side * 0.035, fwd * 0.035, 0.0, 1.05, BARRICADE, false)
			_box(st, p, side * 0.03, fwd * 0.9, 0.95, 1.05, BARRICADE, false)
			_box(st, p, side * 0.03, fwd * 0.9, 0.62, 0.82, BARRICADE, false)
			_box(st, p, side * 0.034, fwd * 0.7, 0.68, 0.76, PAINT, false)
		elif z < BOLLARD_FROM_Z or z < BARRICADE_Z.x:
			var white: bool = posmod(floori((p.z + p.x) / 1.0), 2) == 0
			_box(st, p, side * 0.2, half, 0.0, 0.28, PAINT if white else IRON, false)
		else:
			for row: float in [-0.35, 0.35]:
				post_count += 1
				var q: Vector3 = p + side * row
				_box(st, q, side * 0.05, fwd * 0.05, 0.0, 0.8, BARRICADE.darkened(0.08), false)
				for band: float in [0.45, 0.63]:
					_box(st, q, side * 0.056, fwd * 0.056, band, band + 0.08, PAINT, false)

## Girders under the deck: blue painted steel on the new southern half, with stiffeners and a
## drain pipe along each side; old concrete beams and a pale pipe in the north.
func _girders(st: SurfaceTool, a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float) -> void:
	if minf(a.y, b.y) < SOLID_BELOW_M:
		return
	var steel: bool = a.z >= 1000.0
	var paint: Color = BLUE_STEEL if steel else CONCRETE.darkened(0.08)
	var deep: Vector3 = Vector3.UP * (0.75 if steel else 0.45)
	for off: float in [-2.6, 0.0, 2.6]:
		var p: Vector3 = a + la * off - Vector3.UP * SLAB_M
		var q: Vector3 = b + lb * off - Vector3.UP * SLAB_M
		_quad(st, p - deep, q - deep, q, p, paint.darkened(0.3))
		_quad(st, p - deep + la * 0.3, q - deep + lb * 0.3, q - deep - lb * 0.3, p - deep - la * 0.3, paint.darkened(0.45))
	for side: float in [-1.0, 1.0]:
		var out: float = side * (half + PARAPET_W + 0.02)
		var p: Vector3 = a + la * out
		var q: Vector3 = b + lb * out
		var slab: Vector3 = Vector3.UP * SLAB_M
		_quad(st, p - slab - deep * 0.6, q - slab - deep * 0.6, q - Vector3.UP * 0.02, p - Vector3.UP * 0.02, paint)
		var high: Vector3 = Vector3.UP * (SLAB_M - 0.1)
		var proud: Vector3 = la * (side * 0.12)
		_quad(st, p - high + proud - Vector3.UP * 0.18, q - high + proud - Vector3.UP * 0.18, q - high + proud, p - high + proud, PIPE)
		_quad(st, p - high, q - high, q - high + proud, p - high + proud, PIPE.lightened(0.15))
		if steel:
			var count: int = maxi(1, int(a.distance_to(b) / 2.0))
			for i: int in count:
				var at: Vector3 = p.lerp(q, (i + 0.5) / count)
				_box(st, Vector3(at.x, 0.0, at.z), (b - a).normalized() * 0.06, la * 0.05, at.y - SLAB_M - deep.y * 0.6,
					at.y - 0.1, paint.darkened(0.22), false)

## Under the bridge: paver floor, a railing each side on a yellow-and-black kerb (with gaps where
## roads cross), and the street sellers' umbrellas out front.
func _under_bridge(st: SurfaceTool, rails: Array, umbrellas: Array) -> void:
	for k: int in range(1, rails.size()):
		var a: Array = rails[k - 1]
		var b: Array = rails[k]
		var pa: Vector3 = Vector3(float(a[0]), 0.0, float(a[1]))
		var pb: Vector3 = Vector3(float(b[0]), 0.0, float(b[1]))
		var la: Vector3 = Vector3(float(a[3]), 0.0, -float(a[2]))
		var lb: Vector3 = Vector3(float(b[3]), 0.0, -float(b[2]))
		if pa.distance_to(pb) > 3.5 or la.dot(lb) < 0.5:
			continue
		var up: Vector3 = Vector3.UP
		for side: int in 2:
			var sign_: float = 1.0 if side == 0 else -1.0
			var wa: float = float(a[4 + side])
			var wb: float = float(b[4 + side])
			if wa <= 0.0 or wb <= 0.0:
				continue
			var ea: Vector3 = pa + la * (sign_ * wa)
			var eb: Vector3 = pb + lb * (sign_ * wb)
			var floor_y: Vector3 = up * UNDER_FLOOR_Y
			_quad(st, pa + floor_y, pb + floor_y, eb + floor_y, ea + floor_y, PAVERS.darkened(0.08 * float(k % 2)))
			var along: Vector3 = (eb - ea) * 0.5
			var across: Vector3 = la * 0.09
			_box(st, (ea + eb) * 0.5, along, across, 0.0, 0.28, KERB_YELLOW if k % 2 == 0 else IRON, false)
			_face_quad(ea, eb, eb + up * 1.15, ea + up * 1.15)
			_box(st, ea, along.normalized() * 0.04, la * 0.04, 0.28, 1.2, RAIL, false)
			for h: float in [0.5, 1.12]:
				_quad(st, ea + up * h, eb + up * h, eb + up * (h + 0.07), ea + up * (h + 0.07), RAIL)
			for p: int in 4:
				var q: Vector3 = ea.lerp(eb, (p + 1) / 5.0)
				var t: Vector3 = along.normalized() * 0.018
				_quad(st, q - t + up * 0.3, q + t + up * 0.3, q + t + up * 1.15, q - t + up * 1.15, RAIL.darkened(0.12))
	for i: int in umbrellas.size():
		var at: Vector3 = Vector3(float(umbrellas[i][0]), 0.0, float(umbrellas[i][1]))
		_box(st, at, Vector3(0.03, 0.0, 0.0), Vector3(0.0, 0.0, 0.03), 0.0, 2.45, RAIL, false)
		for k: int in 8:
			var a0: Vector3 = Vector3(cos(TAU * k / 8.0), 0.0, sin(TAU * k / 8.0)) * 1.15
			var a1: Vector3 = Vector3(cos(TAU * (k + 1) / 8.0), 0.0, sin(TAU * (k + 1) / 8.0)) * 1.15
			var tip: Vector3 = at + Vector3.UP * 2.6
			var col: Color = CANOPY[(i + k % 2 * 2) % CANOPY.size()]
			_quad(st, at + a0 + Vector3.UP * 2.15, at + a1 + Vector3.UP * 2.15, tip, tip, col)

## The suburban tracks under the Kodambakkam bridge: ballast, sleepers, two steel rails each.
func _railway(st: SurfaceTool, tracks: Array) -> void:
	for t: Array in tracks:
		var a: Vector3 = Vector3(float(t[0]), 0.0, float(t[1]))
		var b: Vector3 = Vector3(float(t[2]), 0.0, float(t[3]))
		var fwd: Vector3 = (b - a).normalized()
		var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
		var bed: Vector3 = Vector3.UP * UNDER_FLOOR_Y
		_quad(st, a + side * 1.9 + bed, b + side * 1.9 + bed, b - side * 1.9 + bed, a - side * 1.9 + bed, BALLAST)
		var length: float = a.distance_to(b)
		var top: Vector3 = bed + Vector3.UP * 0.05
		var at: float = 0.3
		while at < length:
			var p: Vector3 = a + fwd * at + top
			var long: Vector3 = side * 1.3
			var thick: Vector3 = fwd * 0.13
			_quad(st, p - long + thick, p + long + thick, p + long - thick, p - long - thick, SLEEPER)
			at += 0.7
		for gauge: float in [-0.84, 0.84]:
			_box(st, (a + b) * 0.5 + side * gauge, fwd * (length * 0.5), side * 0.04, UNDER_FLOOR_Y + 0.05,
				UNDER_FLOOR_Y + 0.19, STEEL.lightened(0.25), false)

## A compound wall down both sides of the line and the steel portals that carry the wires.
func _railway_walls(st: SurfaceTool, rail: Dictionary) -> void:
	var paint: SurfaceTool = SurfaceTool.new()
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	var high: Vector3 = Vector3.UP * WALL_H
	for w: Array in rail.get("walls", []) as Array:
		var a: Vector3 = Vector3(float(w[0]), 0.0, float(w[1]))
		var b: Vector3 = Vector3(float(w[2]), 0.0, float(w[3]))
		var length: float = a.distance_to(b)
		var side: Vector3 = Vector3((b - a).z, 0.0, -(b - a).x).normalized() * 0.14
		for way: float in [-1.0, 1.0]:
			# Each face runs left to right for whoever is looking at it, so the lettering reads.
			var forward: bool = (-side * way).cross(Vector3.UP).dot(b - a) > 0.0
			var left: Vector3 = (a if forward else b) + side * way
			var right: Vector3 = (b if forward else a) + side * way
			_textured(paint, left + high, right + high, right, left,
				run / 16.0, (run + length) / 16.0, 0.0, 1.0)
		_quad(st, a + side + high, b + side + high, b - side + high, a - side + high, CONCRETE.darkened(0.35))
		_face_quad(a, b, b + high, a + high)
		run += length
	var steel: Color = Color(0.46, 0.48, 0.5)
	var masts: Array = rail.get("masts", []) as Array
	for m: Array in masts:
		var l: Vector3 = Vector3(float(m[0]), 0.0, float(m[2]))
		var r: Vector3 = Vector3(float(m[1]), 0.0, float(m[2]))
		for foot: Vector3 in [l, r]:
			_box(st, foot, Vector3(0.11, 0.0, 0.0), Vector3(0.0, 0.0, 0.11), 0.0, 7.4, steel, false)
		for y: float in [6.9, 7.35]:
			_box(st, (l + r) * 0.5, (r - l) * 0.5, Vector3(0.0, 0.0, 0.05), y, y + 0.07, steel, false)
	# Contact wires between neighbouring portals.
	for i: int in range(1, masts.size()):
		var gap: float = float(masts[i][2]) - float(masts[i - 1][2])
		if gap <= 0.0 or gap > 55.0:
			continue
		for f: float in [0.28, 0.72]:
			var p: Vector3 = Vector3(lerpf(float(masts[i - 1][0]), float(masts[i - 1][1]), f), 0.0, float(masts[i - 1][2]))
			var q: Vector3 = Vector3(lerpf(float(masts[i][0]), float(masts[i][1]), f), 0.0, float(masts[i][2]))
			for y: float in [5.6, 6.4]:
				_quad(st, p + Vector3.UP * y, q + Vector3.UP * y, q + Vector3.UP * (y + 0.035), p + Vector3.UP * (y + 0.035), DARK)
	if run > 0.0:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_texture = load("res://assets/textures/railway_wall.png") as Texture2D
		mat.roughness = 0.95
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		SignGlow.material(mat, load("res://assets/textures/railway_wall_lit.png") as Texture2D)
		_rail_mat = mat
		_add_mesh("RailWall", paint, mat)

# --- Kodambakkam bridge ------------------------------------------------------

## The footpath widens as the ramp climbs: none where the deck is low, so no road is narrowed.
func _footpath(height: float) -> float:
	return FOOTPATH_M * clampf((height - 2.4) / 2.0, 0.0, 1.0)

## A quad for the bridge shader: UV in metres, `kind` picking the finish.
func _finish(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, kind: float, u0: float, u1: float,
		v0: float, v1: float) -> void:
	var uv: Array[Vector2] = [Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0)]
	var p: Array[Vector3] = [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_bridge.set_color(col)
		_bridge.set_uv(uv[i])
		_bridge.set_uv2(Vector2(kind, 0.0))
		_bridge.add_vertex(p[i])

## One side of the bridge: chevron crash wall with a hand rail, the footpath, and the outer parapet
## of speckled panels between square posts. `la`, `lb` point outward.
func _bridge_side(body: SurfaceTool, a: Vector3, b: Vector3, la: Vector3, lb: Vector3, half: float, fa: float,
		fb: float, run: float, seg: float) -> void:
	var up: Vector3 = Vector3.UP * CRASH_H
	var ia: Vector3 = a + la * half
	var ib: Vector3 = b + lb * half
	var wa: Vector3 = a + la * (half + PARAPET_W)
	var wb: Vector3 = b + lb * (half + PARAPET_W)
	var pale: Color = Color(0.62, 0.62, 0.6)
	_finish(ia + up, ib + up, ib, ia, pale, 1.0, run, run + seg, 0.0, CRASH_H)
	_finish(ia + up, ib + up, wb + up, wa + up, pale.darkened(0.12), 0.0, run, run + seg, 0.0, PARAPET_W)
	_finish(wa + up, wb + up, wb, wa, pale, 0.0, run, run + seg, 0.0, CRASH_H)
	_face_quad(ia, ib, ib + up, ia + up)
	_quad(body, ia + la * 0.12 + Vector3.UP * 1.08, ib + lb * 0.12 + Vector3.UP * 1.08,
		ib + lb * 0.12 + Vector3.UP * 1.16, ia + la * 0.12 + Vector3.UP * 1.16, RAIL)
	var step: float = Vector3.UP.y * 0.2
	var oa: Vector3 = wa + la * fa
	var ob: Vector3 = wb + lb * fb
	if fa > 0.05 or fb > 0.05:
		_finish(wa + Vector3.UP * step, wb + Vector3.UP * step, ob + Vector3.UP * step, oa + Vector3.UP * step,
			Color(0.6, 0.52, 0.45), 3.0, run, run + seg, 0.0, FOOTPATH_M)
	# Outer parapet.
	var low: Vector3 = Vector3.UP * 0.78
	var grey: Color = Color(0.5, 0.5, 0.5)
	_finish(oa + low, ob + low, ob, oa, grey, 2.0, run, run + seg, 0.0, 0.78)
	_finish(oa + la * 0.16 + low, ob + lb * 0.16 + low, ob + lb * 0.16, oa + la * 0.16, grey, 2.0, run, run + seg, 0.0, 0.78)
	_finish(oa + low, ob + low, ob + lb * 0.16 + low, oa + la * 0.16 + low, Color(0.78, 0.77, 0.73), 0.0, run, run + seg, 0.0, 0.16)
	_quad(body, oa + Vector3.UP * 1.06, ob + Vector3.UP * 1.06, ob + Vector3.UP * 1.14, oa + Vector3.UP * 1.14, RAIL)
	var along: float = 2.5 - fposmod(run, 2.5)
	while along <= seg:
		var t: float = along / maxf(seg, 0.01)
		var at: Vector3 = oa.lerp(ob, t) + la * 0.08
		var base: Vector3 = Vector3(at.x, 0.0, at.z)
		var fwd: Vector3 = (b - a).normalized()
		_box(body, base, la * 0.14, fwd * 0.14, at.y, at.y + 1.12, Color(0.7, 0.68, 0.64), false)
		_box(body, base, la * 0.18, fwd * 0.18, at.y + 1.12, at.y + 1.24, PAINT, false)
		along += 2.5
	# Below: ramp walls to the ground where low, otherwise the slab's edge.
	var down_a: float = a.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
	var down_b: float = b.y if minf(a.y, b.y) < SOLID_BELOW_M else SLAB_M
	var ea: Vector3 = oa + la * 0.16
	var eb: Vector3 = ob + lb * 0.16
	_finish(ea, eb, eb - Vector3.UP * down_b, ea - Vector3.UP * down_a, CONCRETE.darkened(0.08), 0.0, run, run + seg, 0.0, down_a)
	if minf(a.y, b.y) < SOLID_BELOW_M:
		_face_quad(ea - Vector3.UP * down_a, eb - Vector3.UP * down_b, eb, ea)

## The median: a row of orange flexible posts with two reflective bands; police barricades where
## each ramp starts.
func _delineators(a: Vector3, b: Vector3, lift: Vector3) -> void:
	var fwd: Vector3 = (b - a).normalized()
	var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x).normalized()
	var length: float = a.distance_to(b)
	var rail: Vector3 = Vector3.UP * DIVIDER_H
	_face_quad(a, b, b + rail, a + rail) # one unbroken sheet, so wheels cannot wedge between posts
	var count: int = maxi(1, roundi(length / 1.3))
	for i: int in count:
		var p: Vector3 = a.lerp(b, (i + 0.5) / count) + lift
		var base: Vector3 = Vector3(p.x, 0.0, p.z)
		if p.y < 1.6:
			for end: float in [-0.5, 0.5]:
				_peg(base + fwd * end, p.y, 0.045, 1.0, KERB_YELLOW, 0.0)
			for bar: float in [0.5, 0.85]:
				_finish(base - fwd * 0.55 + Vector3.UP * (p.y + bar + 0.14), base + fwd * 0.55 + Vector3.UP * (p.y + bar + 0.14),
					base + fwd * 0.55 + Vector3.UP * (p.y + bar), base - fwd * 0.55 + Vector3.UP * (p.y + bar), KERB_YELLOW, 4.0,
					0.0, 1.1, 0.0, 0.14)
			continue
		_peg(base, p.y, 0.045, 0.82, ORANGE_POST, 0.0)
		for band: float in [0.48, 0.66]:
			_peg(base, p.y + band, 0.052, 0.07, PAINT, 4.0)

## A thin square post on the bridge shader's mesh.
func _peg(base: Vector3, y: float, r: float, tall: float, col: Color, kind: float) -> void:
	var ring: Array[Vector3] = [base + Vector3(r, y, 0.0), base + Vector3(0.0, y, r), base + Vector3(-r, y, 0.0),
		base + Vector3(0.0, y, -r)]
	var up: Vector3 = Vector3.UP * tall
	for i: int in 4:
		_finish(ring[i] + up, ring[(i + 1) % 4] + up, ring[(i + 1) % 4], ring[i], col, kind, 0.0, r, 0.0, tall)

## Curved-arm LED street lamps on both footpaths, facing each other.
func _led_lamps(body: SurfaceTool) -> void:
	var run: float = 14.0
	for d: Dictionary in _decks:
		if not str(d.get("name", "")) in [KODAMBAKKAM, BAZULLA, GOPATHI]:
			continue
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(1, pts.size()):
			run += pts[k].distance_to(pts[k - 1])
			var at: Vector3 = pts[k]
			if run < 27.0 or at.y < 0.6:
				continue
			run = 0.0
			var left: Vector3 = _left(pts, k)
			for side: float in [-1.0, 1.0]:
				lamp_count += 1
				var inward: Vector3 = left * -side
				var walk: float = _footpath(at.y) if str(d["name"]) == KODAMBAKKAM else 0.0
				if walk == 0.0 and str(d["name"]) in [BAZULLA, GOPATHI]:
					var median: float = _median(_decks.find(d), k)
					if signf(side) == signf(median) or (median == 0.0 and side < 0.0):
						continue # one row on the outer wall of each one-way arm
				var base: Vector3 = at + left * (side * (float(d["half"]) + PARAPET_W * 0.5 + walk * 0.75))
				var foot: Vector3 = Vector3(base.x, 0.0, base.z)
				_round(body, foot, 0.09, at.y, at.y + 7.0, Color(0.55, 0.57, 0.58), 6)
				var last: Vector3 = base + Vector3.UP * 7.0
				for i: int in range(1, 5):
					var t: float = i / 4.0
					var next: Vector3 = base + Vector3.UP * (7.0 + sin(t * PI * 0.5) * 0.8) + inward * (1.7 * t)
					_bar(body, last, next, 0.05)
					last = next
				var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
				_box(body, Vector3(last.x, 0.0, last.z) + inward * 0.25, inward * 0.34, fwd * 0.17, last.y - 0.06, last.y + 0.1, DARK, false)
				var head: Vector3 = last + inward * 0.25 - Vector3.UP * 0.07
				_textured(_lantern, head - inward * 0.3 - fwd * 0.14, head + inward * 0.3 - fwd * 0.14,
					head + inward * 0.3 + fwd * 0.14, head - inward * 0.3 + fwd * 0.14, 0.0, 1.0, 0.0, 1.0)
				for flat: Vector3 in [Vector3(0.7, 0.0, 0.0), Vector3(0.0, 0.0, 0.7)]:
					var rise: Vector3 = Vector3.UP * 0.7
					_textured(_pools, head - flat + rise, head + flat + rise, head + flat - rise, head - flat - rise, 0.0, 1.0, 0.0, 1.0)
				_pool(Vector3(head.x, at.y + DRAW_LIFT + 0.04, head.z), 4.6)

## Bands of painted triangles round a Mahalingapuram pier cap.
func _mural(st: SurfaceTool, at: Vector3, left: Vector3, top: float) -> void:
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	for face: float in [-1.0, 1.0]:
		var push: Vector3 = fwd * (0.57 * face)
		for i: int in 14:
			var x0: float = -3.3 + i * 0.47
			var flip: bool = i % 2 == 0
			var p: Vector3 = base + push + left * x0 + Vector3.UP * (top - (0.75 if flip else 0.35))
			var q: Vector3 = base + push + left * (x0 + 0.94) + Vector3.UP * (top - (0.75 if flip else 0.35))
			var tip: Vector3 = base + push + left * (x0 + 0.47) + Vector3.UP * (top - (0.35 if flip else 0.75))
			if x0 + 0.94 <= 3.35:
				_quad(st, p, q, tip, tip, MURAL[(i + pier_count) % MURAL.size()])

## The ramp walls' square posts: pale cap, orange band.
func _pillar_cap(st: SurfaceTool, at: Vector3, left: Vector3) -> void:
	var fwd: Vector3 = Vector3(-left.z, 0.0, left.x)
	var base: Vector3 = Vector3(at.x, 0.0, at.z)
	var top: float = at.y + PARAPET_H
	_box(st, base, left * 0.22, fwd * 0.22, 0.0, top + 0.1, STEEL.lightened(0.2))
	_box(st, base, left * 0.25, fwd * 0.25, top + 0.1, top + 0.26, BARRICADE)
	_box(st, base, left * 0.2, fwd * 0.2, top + 0.26, top + 0.38, STEEL.lightened(0.35))
	_box(st, base, left * 0.1, fwd * 0.1, top + 0.38, top + 0.5, STEEL.lightened(0.35))

## The heritage lamp posts, along both parapets and with two arms where each ramp starts.
func _usman_furniture(body: SurfaceTool) -> void:
	_lantern = SurfaceTool.new()
	_lantern.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pools = SurfaceTool.new()
	_pools.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 10.0
	var side: float = 1.0
	var foot_posts: Array[float] = []
	_led_lamps(body)
	for i: int in _decks.size(): # Curved-arm street lights along the north (twin decks: outer) edge
		var d: Dictionary = _decks[i]
		var kit: SathyamKit = _railed(str(d.get("name", "")))
		if kit == null:
			continue
		var line: PackedVector3Array = d["pts"]
		var since: float = 0.0
		for k: int in range(1, line.size()):
			since += line[k].distance_to(line[k - 1])
			if since >= LAMP_EVERY_M * 1.4 and line[k].y > 1.4:
				since = 0.0
				var inward: Vector3 = _left(line, k)
				if (_median(i, k) < 0.0) if kit.twin else (inward.z < 0.0):
					inward = -inward
				kit.lamp(line[k] - inward * (float(d["half"]) + 0.4), inward)
				var p: Vector3 = line[k]
				_pool(Vector3(p.x, p.y + DRAW_LIFT + 0.04, p.z), 4.2)
	for d: Dictionary in _decks:
		if str(d.get("name", "")) in [KODAMBAKKAM, BAZULLA, GOPATHI, SATHYAM, ROYAPETTAH, MUSIC, ALWARPET, MOOPANAR]:
			continue
		var pts: PackedVector3Array = d["pts"]
		for k: int in range(1, pts.size()):
			run += pts[k].distance_to(pts[k - 1])
			var at: Vector3 = pts[k]
			var left: Vector3 = _left(pts, k)
			if at.y > 0.3 and at.y < 1.4 and foot_posts.all(func(z: float) -> bool: return absf(z - at.z) > 200.0):
				foot_posts.append(at.z)
				_lamp_post(body, at, left, true)
			elif run >= LAMP_EVERY_M and at.y > 1.4:
				run = 0.0
				side = -side
				_lamp_post(body, at + left * (side * (float(d["half"]) + 0.15)) + Vector3.UP * PARAPET_H,
					left * -side, false)

## A black pole with scrolled arm(s) reaching over the road, each carrying a bell lantern.
func _lamp_post(st: SurfaceTool, base: Vector3, inward: Vector3, double_arm: bool) -> void:
	lamp_count += 1
	var tall: float = 5.6 if double_arm else 4.2
	_round(st, base, 0.13, 0.0, 0.7, IRON, 6)
	_round(st, base, 0.065, 0.7, tall, IRON, 6)
	_round(st, base, 0.11, tall * 0.5, tall * 0.5 + 0.12, IRON, 6)
	_box(st, base, Vector3(0.03, 0.0, 0.0), Vector3(0.0, 0.0, 0.03), tall, tall + 0.55, IRON)
	for way: float in ([1.0, -1.0] if double_arm else [1.0]):
		var out: Vector3 = inward * way
		var top: Vector3 = base + Vector3.UP * tall
		# The curved arm, then the scroll that braces it.
		var last: Vector3 = top
		for i: int in range(1, 6):
			var t: float = i / 5.0
			var next: Vector3 = top + out * (1.3 * t) + Vector3.UP * (sin(t * PI) * 0.42)
			_bar(st, last, next, 0.035)
			last = next
		var hub: Vector3 = base + out * 0.34 + Vector3.UP * (tall - 0.35)
		for i: int in 8:
			_bar(st, hub + (out * cos(TAU * i / 8) + Vector3.UP * sin(TAU * i / 8)) * 0.27,
				hub + (out * cos(TAU * (i + 1) / 8) + Vector3.UP * sin(TAU * (i + 1) / 8)) * 0.27, 0.018)
		var head: Vector3 = last - Vector3.UP * 0.1
		_bar(st, last, head, 0.02)
		_cone(st, head - Vector3.UP * 0.34, 0.27, head, 0.05, IRON)
		_cone(_lantern, head - Vector3.UP * 0.66, 0.13, head - Vector3.UP * 0.34, 0.27, Color.WHITE)
		_box(st, head - Vector3.UP * 0.62, Vector3(0.025, 0.0, 0.0), Vector3(0.0, 0.0, 0.025), 0.0, 0.07, IRON)
		var glow: Vector3 = head - Vector3.UP * 0.5
		for flat: Vector3 in [Vector3(0.9, 0.0, 0.0), Vector3(0.0, 0.0, 0.9)]: # its halo in the humid air
			var up: Vector3 = Vector3.UP * 0.9
			_textured(_pools, glow - flat + up, glow + flat + up, glow + flat - up, glow - flat - up, 0.0, 1.0, 0.0, 1.0)
		_pool(Vector3(head.x, base.y - (0.0 if double_arm else PARAPET_H) + DRAW_LIFT + 0.04, head.z), 4.2)

func _bar(st: SurfaceTool, a: Vector3, b: Vector3, r: float) -> void:
	var along: Vector3 = (b - a).normalized()
	var x: Vector3 = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var y: Vector3 = along.cross(x).normalized() * r
	_quad(st, a - x, b - x, b + x, a + x, IRON)
	_quad(st, a - y, b - y, b + y, a + y, IRON)

func _cone(st: SurfaceTool, low: Vector3, r0: float, high: Vector3, r1: float, col: Color) -> void:
	for i: int in 8:
		var a: Vector3 = Vector3(cos(TAU * i / 8), 0.0, sin(TAU * i / 8))
		var b: Vector3 = Vector3(cos(TAU * (i + 1) / 8), 0.0, sin(TAU * (i + 1) / 8))
		_quad(st, low + a * r0, low + b * r0, high + b * r1, high + a * r1, col)

## The warm patch a lamp leaves on the deck (additive, off by day).
func _pool(at: Vector3, r: float) -> void:
	var x: Vector3 = Vector3(r, 0.0, 0.0)
	var z: Vector3 = Vector3(0.0, 0.0, r)
	_textured(_pools, at - x - z, at + x - z, at + x + z, at - x + z, 0.0, 1.0, 0.0, 1.0)

func _finish_usman(info: Dictionary) -> void:
	_lamp_glow = StandardMaterial3D.new()
	_lamp_glow.albedo_color = Color(0.86, 0.78, 0.6)
	_lamp_glow.emission_enabled = true
	_lamp_glow.emission = Color(1.0, 0.76, 0.42)
	_lamp_glow.emission_energy_multiplier = 0.0
	_lamp_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("LanternsUsman", _lantern, _lamp_glow)
	_pool_glow = StandardMaterial3D.new()
	_pool_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pool_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pool_glow.albedo_texture = load("res://assets/textures/light_pool.png") as Texture2D
	_add_mesh("PoolsUsman", _pools, _pool_glow)
	(get_node("PoolsUsman") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	showrooms = ShowroomKit.new()
	showrooms.name = "Showrooms"
	add_child(showrooms)
	showrooms.build(info.get("showrooms", []) as Array)
	_faces.append_array(showrooms.faces)
	_drop_builders(showrooms)
	_update_usman()

func _update_usman() -> void:
	if _lamp_glow == null:
		return
	var night: float = SignGlow.amount(GameState.shift_minute, GameState.is_raining)
	_lamp_glow.emission_energy_multiplier = 3.2 * night
	var gain: float = StreetLights.additive_gain().x
	_pool_glow.albedo_color = Color(1.0, 1.0, 1.0, minf(1.0, 3.0 * night * gain))
	(get_node("PoolsUsman") as MeshInstance3D).visible = night > 0.02
	showrooms.set_night(GameState.shift_minute, GameState.is_raining)
	arcot.set_night(GameState.shift_minute, GameState.is_raining)
	bazulla.set_night(GameState.shift_minute, GameState.is_raining)
	gopathi.set_night(GameState.shift_minute, GameState.is_raining)
	sathyam.set_night(GameState.shift_minute, GameState.is_raining)
	royapettah.set_night(GameState.shift_minute, GameState.is_raining)
	music.set_night(GameState.shift_minute, GameState.is_raining)
	alwarpet.set_night(GameState.shift_minute, GameState.is_raining)
	moopanar.set_night(GameState.shift_minute, GameState.is_raining)
	thiruvika.set_night(GameState.shift_minute, GameState.is_raining)
	if _rail_mat != null:
		_rail_mat.emission_energy_multiplier = SignGlow.energy(GameState.shift_minute, GameState.is_raining)
	_bridge_mat.set_shader_parameter("night", night)

## The railed-deck kit (Peters Road and Cathedral Road), or null.
func _railed(flyover: String) -> SathyamKit:
	if flyover == SATHYAM:
		return sathyam
	if flyover == MOOPANAR:
		return moopanar
	if flyover == ALWARPET:
		return alwarpet
	if flyover == MUSIC:
		return music
	return royapettah if flyover == ROYAPETTAH else null
