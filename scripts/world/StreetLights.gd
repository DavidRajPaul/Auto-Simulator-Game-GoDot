class_name StreetLights
extends Node3D
## Chennai's street lights at night (Nov 15 owner report: "there does not seem to be street light
## posts … the light from the street lights must be very photo realistic").
##
## The poles are part of each chunk's mesh (WorldChunkStreamer._lamps). The light is two
## MultiMeshes, so the whole city costs 2 draw calls and nothing by day:
##   * POOLS: one ground quad per lamp near the camera, drawn additively by
##     shaders/street_light_pool.gdshader. The pool follows real photometry: illuminance from a
##     point source at height h is I·cos θ / r² = I·h / r³, stretched along the road like a
##     road-lighting (type II) optic, white-balanced per fitting (cool LED on the main roads,
##     neutral on EB-pole brackets), with a wet-road reflection streak towards the camera in rain.
##   * LENSES: one camera-facing card per lamp out to LENS_M: the bright LED lens plus a soft
##     atmospheric halo (bigger in rain and haze), kept at least a few pixels wide so distant rows
##     of lamps read as a line of lights down the road, like the reference photos.
## Nov 29 device report ("a lot of street lights flashing … it is trying to load the distant street
## lights"): lamps used to come only from STREAMED chunks (3 × 3 of 250 m), so the line of lights
## ended 250-500 m ahead and a whole new row faded in at every chunk border, in view. Like GTA V's
## "LOD lights" (the distant lights of the whole map, kept apart from streaming), every lamp in the
## city is now loaded once from data/world/lamp_index.json (tools/osm/build_lamp_index.py). Streaming
## only corrects the ground height under a chunk's lamps (the near pools, always inside loaded
## chunks), and lenses fade out smoothly towards LENS_M instead of ending at a hard edge.
## Real light sources are not used: on the GL Compatibility renderer every light adds a pass per
## lit object, and the city would blow the 150 draw-call budget.

const REC: int = 7 # x, y, z, road dir x, road dir z, kind, ground y
const HEIGHT: PackedFloat32Array = [9.0, 10.0, 6.5] # kerb, median, EB bracket (fitting height)
const INTENSITY: PackedFloat32Array = [1.0, 1.15, 0.6]
## Fitting colour (linear): warm-white LED on the main roads, amber brackets on side streets.
const TINT: Array[Color] = [Color(1.0, 0.87, 0.68), Color(1.0, 0.85, 0.65), Color(1.0, 0.72, 0.45)]
const POOL_M: float = 170.0
const LENS_M: float = 520.0
const MAX_POOLS: int = 220
const MAX_LENSES: int = 900
## Rain lights up the air under the nearest lamps (a billboard cone each, one draw call).
const MAX_SHAFTS: int = 24
const SHAFT_M: float = 90.0
const RAIN_ON: float = 0.6 # lamps come on under monsoon cloud, even by day
const REFILL_M: float = 8.0
## refill() packs (chunk slot, record offset) as slot * SLOT + offset into a 32-bit float: it must
## stay below 2^24 to be exact. 1,000,000 per slot overflowed once 25 chunks were in range.
const SLOT: int = 65536
## Lenses fade from LENS_FADE_FROM × LENS_M to nothing at LENS_M (street_light_lens.gdshader fade_m).
const LENS_FADE_FROM: float = 0.8
## Ground under a lamp before its chunk streams in (the drawn road height).
const GROUND_DEFAULT: float = 0.06
## The pools and halos are added on top of the lit scene. GL Compatibility blends them far more
## weakly than the Mobile renderer the phones use (Nov 28 device video: at night the whole road
## turned white and pools popping in and out read as a glitch). The look was signed off on GL
## Compatibility renders, so the Mobile / Forward+ renderers scale the light down to match
## (measured: same frame, ground under the lamps within ~10 % of the GL Compatibility render).
const ADD_GAIN_POOL: float = 0.16
const ADD_GAIN_LENS: float = 0.5

var _chunks: Dictionary = {} # Vector2i -> PackedFloat32Array: every lamp head we know, per chunk
var _index: Dictionary = {}  # Vector2i -> PackedFloat32Array: the citywide index (ground estimated)
var _chunk_size: float = 250.0
var _pools: MultiMeshInstance3D
var _lenses: MultiMeshInstance3D
var _shafts: MultiMeshInstance3D
var _shaft_mat: ShaderMaterial
var _pool_mat: ShaderMaterial
var _lens_mat: ShaderMaterial
var _filled_at: Vector3 = Vector3(INF, INF, INF)
var _dirty: bool = true
var on: float = 0.0

## Lamp head records from dress "lamps" ([x, z, yaw, type, reach]): where each fitting's lens is.
static func heads(lamps: Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for l: Array in lamps:
		var base: Vector3 = Vector3(float(l[0]), 0.0, float(l[1]))
		var yaw: float = float(l[2])
		var kind: int = clampi(int(l[3]), 0, 2)
		var reach: float = float(l[4])
		var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
		var h: float = HEIGHT[kind]
		if kind == 2:
			_head(out, base + dir * reach + Vector3(0.0, h - 0.08, 0.0), Vector3(dir.z, 0.0, -dir.x), kind)
		elif kind == 0:
			_head(out, base + dir * (reach + 0.3) + Vector3(0.0, h + 0.02, 0.0), Vector3(dir.z, 0.0, -dir.x), kind)
		else:
			for side: float in [-1.0, 1.0]:
				var a: Vector3 = Vector3(dir.z, 0.0, -dir.x) * side
				_head(out, base + a * (reach + 0.3) + Vector3(0.0, h + 0.02, 0.0), dir, kind)
	return out

static func _head(out: PackedFloat32Array, p: Vector3, road: Vector3, kind: int) -> void:
	out.append_array(PackedFloat32Array([p.x, p.y, p.z, road.x, road.z, float(kind), 0.0]))

## Lamps are on from dusk to dawn (they switch on before the sky is fully dark).
static func lit(minute: float) -> float:
	return 1.0 - smoothstep(-0.04, 0.07, Atmosphere.sun_height(minute))

func _ready() -> void:
	# Refills hand an instance slot to a different lamp. With physics interpolation on, Godot drew
	# that slot part-way between the two lamps for a frame: lights jumped across the night road
	# (Nov 29 "flashing"). The lamps never move, so nothing here is interpolated (as StreetTrees).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://shaders/street_light_pool.gdshader") as Shader
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = load("res://shaders/street_light_lens.gdshader") as Shader
	_pools = _make_multimesh("LightPools", _pool_mat, MAX_POOLS, Vector3(2.0, 0.0, 2.0))
	_lenses = _make_multimesh("LampLenses", _lens_mat, MAX_LENSES, Vector3(1.0, 1.0, 0.0))
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = load("res://shaders/rain_light_shaft.gdshader") as Shader
	_shafts = _make_multimesh("RainShafts", _shaft_mat, MAX_SHAFTS, Vector3(2.0, 2.0, 0.0))
	var g: Vector2 = additive_gain()
	_shaft_mat.set_shader_parameter("gain", g.y)
	_pool_mat.set_shader_parameter("gain", g.x)
	_lens_mat.set_shader_parameter("gain", g.y)
	_pool_mat.set_shader_parameter("fade_m", POOL_M)
	_lens_mat.set_shader_parameter("fade_m", LENS_M)
	_lens_mat.set_shader_parameter("fade_from", LENS_FADE_FROM)

## Every lamp in the city (data/world/lamp_index.json), loaded once behind the loading screen.
## Returns the number of lamp heads. Chunks that stream in later replace their entry with the same
## lamps on the real ground height.
func load_index(path: String) -> int:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("StreetLights: no lamp index at %s; lamps come from streamed chunks only" % path)
		return 0
	var data: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	_chunk_size = float(data.get("chunk_size", 250.0))
	var n: int = 0
	var chunks: Dictionary = data.get("chunks", {}) as Dictionary
	for key: String in chunks:
		var ij: PackedStringArray = key.split(",")
		var k: Vector2i = Vector2i(int(ij[0]), int(ij[1]))
		var recs: PackedFloat32Array = heads(chunks[key] as Array)
		for i: int in range(0, recs.size(), REC):
			recs[i + 6] = GROUND_DEFAULT
		_index[k] = recs
		if not _chunks.has(k):
			_chunks[k] = recs
		n += recs.size() / REC
	_dirty = true
	return n

## (pool, lens) brightness scale for the renderer in use. Public for tests.
static func additive_gain(method: String = "") -> Vector2:
	if method == "":
		method = RenderingServer.get_current_rendering_method()
	return Vector2.ONE if method == "gl_compatibility" else Vector2(ADD_GAIN_POOL, ADD_GAIN_LENS)

func _make_multimesh(nm: String, mat: ShaderMaterial, cap: int, quad: Vector3) -> MultiMeshInstance3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q: QuadMesh = QuadMesh.new()
	q.size = Vector2(quad.x, quad.z if quad.z > 0.0 else quad.y)
	if quad.y == 0.0:
		q.orientation = PlaneMesh.FACE_Y
	mm.mesh = q
	mm.instance_count = cap
	mm.visible_instance_count = 0
	var mi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Placed by world transforms round the camera: never cull by the node's own box.
	mi.custom_aabb = AABB(Vector3(-1e5, -100.0, -1e5), Vector3(2e5, 400.0, 2e5))
	mi.visible = false
	add_child(mi)
	return mi

## A streamed chunk hands over its lamp heads with the real ground height. With the citywide index
## loaded these are the SAME lamps, so nothing appears: only the ground under them is corrected.
func add_chunk(k: Vector2i, recs: PackedFloat32Array) -> void:
	_chunks[k] = recs
	_dirty = true

## An unloaded chunk keeps its lamps (from the index); without an index they go.
func remove_chunk(k: Vector2i) -> void:
	if _index.has(k):
		_chunks[k] = _index[k]
	else:
		_chunks.erase(k)
	_dirty = true

## Tops of the lamp posts within `r` of `at` (birds sit on the arms, BirdFlock.gd).
func heads_near(at: Vector3, r: float) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	for k: Vector2i in _chunks:
		if (Vector2(k) + Vector2(0.5, 0.5)).distance_to(Vector2(at.x, at.z) / _chunk_size) * _chunk_size > r + _chunk_size:
			continue
		var t: PackedFloat32Array = _chunks[k]
		for i: int in range(0, t.size(), REC):
			var p: Vector3 = Vector3(t[i], t[i + 1], t[i + 2])
			if Vector2(p.x - at.x, p.z - at.z).length() <= r:
				out.append(p + Vector3(0.0, 0.08, 0.0))
	return out

func has_index() -> bool:
	return not _index.is_empty()

func lamp_count() -> int:
	var n: int = 0
	for k: Vector2i in _chunks:
		n += (_chunks[k] as PackedFloat32Array).size() / REC
	return n

func _process(_delta: float) -> void:
	on = maxf(lit(GameState.shift_minute), RAIN_ON if GameState.is_raining else 0.0)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var show: bool = on > 0.001 and cam != null
	_pools.visible = show
	_lenses.visible = show
	_shafts.visible = show and GameState.is_raining
	_shaft_mat.set_shader_parameter("on", on)
	if not show:
		return
	var rain: float = 1.0 if GameState.is_raining else 0.0
	for mat: ShaderMaterial in [_pool_mat, _lens_mat]:
		mat.set_shader_parameter("on", on)
		mat.set_shader_parameter("wet", rain)
	var at: Vector3 = cam.global_position
	if _dirty or at.distance_to(_filled_at) > REFILL_M:
		refill(at)

## Fill both MultiMeshes with the lamps round `at` (nearest first). Public for tests.
func refill(at: Vector3) -> void:
	_dirty = false
	_filled_at = at
	var near: Array[Vector2] = [] # (distance², flat index into _all)
	var all: Array[PackedFloat32Array] = []
	# Only the chunks that reach within LENS_M (the index covers the whole city).
	var lo: Vector2i = Vector2i(floori((at.x - LENS_M) / _chunk_size), floori((at.z - LENS_M) / _chunk_size))
	var hi: Vector2i = Vector2i(floori((at.x + LENS_M) / _chunk_size), floori((at.z + LENS_M) / _chunk_size))
	for ki: int in range(lo.x, hi.x + 1):
		for kj: int in range(lo.y, hi.y + 1):
			var k: Vector2i = Vector2i(ki, kj)
			if not _chunks.has(k):
				continue
			var recs: PackedFloat32Array = _chunks[k]
			var ci: int = all.size()
			all.append(recs)
			for i: int in range(0, recs.size(), REC):
				var d2: float = Vector2(recs[i] - at.x, recs[i + 2] - at.z).length_squared()
				if d2 < LENS_M * LENS_M:
					near.append(Vector2(d2, float(ci * SLOT + i)))
	near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var pools: MultiMesh = _pools.multimesh
	var lenses: MultiMesh = _lenses.multimesh
	var np: int = 0
	_shafts.multimesh.visible_instance_count = 0
	var nl: int = 0
	for e: Vector2 in near:
		if nl >= MAX_LENSES:
			break
		var code: int = int(e.y)
		var recs: PackedFloat32Array = all[code / SLOT]
		var i: int = code % SLOT
		var p: Vector3 = Vector3(recs[i], recs[i + 1], recs[i + 2])
		var road: Vector3 = Vector3(recs[i + 3], 0.0, recs[i + 4])
		var kind: int = int(recs[i + 5])
		var ground: float = recs[i + 6]
		var h: float = maxf(2.0, p.y - ground)
		var tint: Color = TINT[kind]
		lenses.set_instance_transform(nl, Transform3D(Basis.IDENTITY, p))
		lenses.set_instance_custom_data(nl, Color(tint.r, tint.g, tint.b, INTENSITY[kind]))
		if nl < MAX_SHAFTS and e.x < SHAFT_M * SHAFT_M:
			_shafts.multimesh.set_instance_transform(nl, Transform3D(Basis.from_scale(Vector3(1.0, h, 1.0)), p))
			_shafts.multimesh.set_instance_custom_data(nl, Color(tint.r, tint.g, tint.b, INTENSITY[kind]))
			_shafts.multimesh.visible_instance_count = nl + 1
		nl += 1
		if np < MAX_POOLS and e.x < POOL_M * POOL_M:
			# The quad spans 2 × 2 units: scale it to the pool's reach (≈ 3 h along the road,
			# 2 h across), turned to the road, laid just above the drawn surface.
			var along: Vector3 = road.normalized() if road.length_squared() > 0.01 else Vector3.FORWARD
			var across: Vector3 = Vector3(along.z, 0.0, -along.x)
			var b: Basis = Basis(across * h * 2.0, Vector3.UP, along * h * 3.0)
			pools.set_instance_transform(np, Transform3D(b, Vector3(p.x, ground + 0.07, p.z)))
			pools.set_instance_custom_data(np, Color(tint.r, tint.g, tint.b, INTENSITY[kind]))
			np += 1
	pools.visible_instance_count = np
	lenses.visible_instance_count = nl

func pool_count() -> int:
	return _pools.multimesh.visible_instance_count

func lens_count() -> int:
	return _lenses.multimesh.visible_instance_count
