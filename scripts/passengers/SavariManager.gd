class_name SavariManager
extends Node3D
## "Savari Mode" — the passenger pick-and-drop loop (GDD §1, Phase 3).
##
##   CRUISING ──(stop next to a hail)──▶ HAGGLING ──accept──▶ RIDING ──(stop at destination)──▶ PAYOUT
##        ▲                                   │ reject / 5 s timeout                                 │
##        └──────────────── 10 s cooldown ◀───┘◀─────────────────────────────────────────────────────┘
##
## Talks to everything else only through SignalBus. Hails are pooled (no runtime instantiate).

enum State { CRUISING, HAGGLING, RIDING, PAYOUT, COOLDOWN }

const MAX_HAILS: int = 3
const HAIL_MIN_AHEAD_M: float = 50.0
const HAIL_MAX_AHEAD_M: float = 170.0
const HAIL_DESPAWN_M: float = 260.0
const HAIL_LIFETIME_S: float = 120.0
const STAND_HAIL_RADIUS_M: float = 220.0
const PICKUP_RADIUS_M: float = 7.5
const DROPOFF_RADIUS_M: float = 14.0
const STOPPED_KMH: float = 6.0
const HAGGLE_SECONDS: float = 9.0 # Per round: time to read the rider, not a reaction test.
const REJECT_COOLDOWN_S: float = 10.0
const NIGHT_FROM_MIN: float = 1200.0 # 8 PM: fewer autos about.
## What a driver may notice about each kind of rider: [clue, chance].
const CLUE_ODDS: Dictionary = {
	"it_commuter": [["late", 0.55], ["app", 0.4]],
	"college_student": [["broke", 0.65], ["late", 0.4], ["bus", 0.3]],
	"tnagar_shopper": [["bags", 0.8], ["bus", 0.25], ["family", 0.2]],
	"tourist": [["new", 0.8], ["family", 0.35], ["app", 0.25]],
	"monsoon_rider": [["late", 0.4], ["family", 0.3]],
}
const PAYOUT_SECONDS: float = 3.0
## Scripted (tutorial / mission) riders: plenty of time to read the card, and they always agree.
const SCRIPTED_HAGGLE_SECONDS: float = 60.0
## Straight-line trip length (real metres, the map is 1 : 1). Raised Dec 23 (testers: "fares are low"): most
## rides sat inside the ₹50 minimum. The meter itself is the real one and stays.
const MIN_TRIP_M: float = 800.0
const MAX_TRIP_M: float = 2600.0
const SCRIPTED_OPEN_RATIO: float = 0.8
const REROUTE_OFF_ROUTE_M: float = 30.0
const RIDE_UPDATE_INTERVAL_S: float = 0.2
## Which low-poly person each passenger archetype looks like (PersonMesh.Style).
const ARCHETYPE_STYLE: Dictionary = {
	"it_commuter": PersonMesh.Style.SHIRT_TROUSERS,
	"tnagar_shopper": PersonMesh.Style.SAREE,
	"tourist": PersonMesh.Style.TOURIST,
	"monsoon_rider": PersonMesh.Style.VESHTI,
	"college_student": PersonMesh.Style.TSHIRT_JEANS,
}
## The textured, animated character each archetype is played by (assets/models/people). They
## stand in their idle with a WaveModifier raising the arm. Archetypes not listed (tourist)
## keep the low-poly PersonMesh.
const ARCHETYPE_PEOPLE: Dictionary = {
	"it_commuter": ["young_man", "young_man_2", "young_man_3",
		"man_casual", "man_casual_2", "man_casual_3", "woman_coat", "woman_coat_2", "woman_coat_3"],
	"tnagar_shopper": ["woman_saree_mustard", "woman_saree_teal", "woman_saree_rose", "woman_saree_violet_check",
		"woman_saree_blue_check", "woman_saree_red_check"],
	"monsoon_rider": ["old_man_veshti", "old_man_veshti_2", "old_man_veshti_3", "man_lungi", "man_lungi_2", "man_lungi_3"],
	"college_student": ["girl_churidar", "girl_churidar_2", "girl_churidar_3"],
	"tourist": ["young_man_3", "woman_coat_3"], # was a plain procedural figure that can't sit down
}
const PEOPLE_DIR: String = "res://assets/models/people/"
## The auto catches fire mid-ride: the rider gets out on the kerb side (left: India drives on the
## left) and runs off on the frightened run ("flee", plain "run" if a model lacks it), away from
## the rear engine, then is gone. A rider with no animated character (tourist) uses this one.
const FLEER_FALLBACK: String = "man_casual"
const FLEER_SECONDS: float = 8.0
const FLEER_START_M: float = 1.1

@export var world_dir: String = "res://data/world"
@export var archetypes: Array[PassengerArchetype] = []
@export var rng_seed: int = 600005

var state: State = State.CRUISING
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var graph: RoadGraph
var hails: Array[Dictionary] = [] # {id, pos, archetype, age, node, at_stand}
var destinations: Array[Dictionary] = [] # {name, pos, kind}
var zones: Array[Dictionary] = []

# Ride state.
var rider: PassengerArchetype
var destination: Dictionary = {}
var route: Dictionary = {}
var agreed_offer: int = 0
var agreed_fare: int = 0
## Comfort lives in RideComfort (what costs it, what refills it, what the passenger says).
var feel: RideComfort = RideComfort.new()
var comfort: float:
	get:
		return feel.value
	set(v):
		feel.reset()
		feel.value = clampf(v, 0.0, 1.0)
## Warnings when the driver goes rogue, then out (RidePatience).
var patience: RidePatience = RidePatience.new()
const LEAVE_STOPPED_S: float = 1.2
## After the police call they jump out as soon as it is safe to.
const JUMP_OUT_KMH: float = 12.0
const COMPLAINT_FINE_INR: int = 200
const WALK_OUT_STARS: float = 2.0
const POLICE_STARS: float = 1.0
const WALK_OUT_RESPECT: int = -5
const POLICE_RESPECT: int = -10
var _stopped_s: float = 0.0
var _last_left_m: float = -1.0
var _last_drive_pos: Vector3 = Vector3.ZERO
const REACTION_LINES: int = 3
const BEHIND_AGAIN_S: float = 15.0
var _react_last: Dictionary = {}
var _route_behind: bool = false
var _behind_said_s: float = 0.0
var time_left_s: float = 0.0
var near_misses: int = 0
var _haggle_timer: float = 0.0
var _haggle_hail: Dictionary = {}
var _haggle_meter: int = 0
var _haggle_limit: int = 0
var _haggle_offer: int = 0
var _haggle_patience: int = 0
var _haggle_asks: Array[int] = []
var _haggle_clues: PackedStringArray = PackedStringArray()
var _haggle_refused: bool = false
var _haggle_trip_km: float = 0.0
var _state_timer: float = 0.0
var _ride_update_timer: float = 0.0
var _reroute_timer: float = 0.0
var _next_hail_id: int = 1

var _player_pos: Vector3 = Vector3.ZERO
var _player_fwd: Vector3 = Vector3.FORWARD
var _speed_kmh: float = 0.0
var _hail_pool: Array[Node3D] = []
var _dest_marker: Node3D
var _comfort_damping: float = 1.0
## Haggling context: rider demand from the traffic model, and how greedy we've been lately.
var demand: float = 0.5
var greed_streak: int = 0
var deal_streak: int = 0 # Fair deals in a row: pays a small bonus, and walking away ends it.
var _rider_person: String = "" # the people/*.glb id the current rider is played by
## Savari dialogue + voices (SavariVoice): the rider's voice for the ride under way.
var voice: SavariVoice
var _rider_voice: String = "man"
## The passenger you see: walks up, sits on the rear bench, gets out (RidePassenger).
var passenger: RidePassenger
## What to do now, in words (Dec 23 tester: "accepted the ride but did not know what to do").
const GUIDE_SHOW_S: float = 6.0
const GUIDE_IDLE_S: float = 12.0
const GUIDE_STOP_M: float = 70.0
var _guide_idle_s: float = 0.0
var _guide_stop_told: bool = false
## A rider shouts for the auto once it is this close (and still further than the pickup).
const CALL_M: float = 38.0
const CALL_SHOW_S: float = 2.6
var _fleer: Node3D
var _fleer_chars: Dictionary = {} # person id -> its character under _fleer (made once each)
var _fleer_dir: Vector3 = Vector3.ZERO
var _fleer_t: float = 0.0
var _fleer_speed: float = 1.5
var _flee_speeds: Dictionary = {} # person id -> people.json flee_speed (the clip's true pace)

func _ready() -> void:
	SignalBus.savari_busy_provider = func() -> bool: return state != State.CRUISING and state != State.COOLDOWN
	_prewarm_characters()
	rng.seed = rng_seed
	if archetypes.is_empty():
		for id: String in ["it_commuter", "tnagar_shopper", "tourist", "monsoon_rider", "college_student"]:
			var a: PassengerArchetype = load("res://data/passengers/%s.tres" % id) as PassengerArchetype
			if a != null:
				archetypes.append(a)
	_load_manifest()
	_build_parked_stand_autos()
	_build_pools()
	voice = SavariVoice.new()
	voice.name = "SavariVoice"
	add_child(voice)
	passenger = RidePassenger.new()
	passenger.name = "RidePassenger"
	passenger.give_back = func(ch: Node3D) -> void: _park_character(ch.get_parent(), ch)
	passenger.seated.connect(_guide_go)
	add_child(passenger)
	SignalBus.player_pose_updated.connect(_on_pose)
	SignalBus.speed_updated.connect(func(kmh: float) -> void: _speed_kmh = kmh)
	SignalBus.haggle_choice_made.connect(_on_haggle_choice)
	SignalBus.traffic_density_changed.connect(func(d: float, _zone: String, _peak: bool) -> void:
		demand = TrafficDensity.rider_demand(d, GameState.is_raining))
	SignalBus.vehicle_dynamics.connect(_on_dynamics)
	SignalBus.player_collision.connect(_on_collision)
	SignalBus.near_miss.connect(_on_near_miss)
	SignalBus.route_behind_changed.connect(_on_route_behind)
	SignalBus.road_graph_ready.connect(func(g: RoadGraph) -> void: graph = g)
	SignalBus.scripted_hail_requested.connect(spawn_scripted_hail)
	SignalBus.vehicle_wrecked.connect(_on_wrecked)
	# Flames are enough: nobody stays in (or gets into) a burning auto, wrecked or not.
	SignalBus.vehicle_burning.connect(_on_wrecked)
	_load_flee_speeds()
	graph = SignalBus.current_road_graph
	_comfort_damping = GameState.active_stats().comfort_damping
	SignalBus.vehicle_loadout_changed.connect(func(s: VehicleStats) -> void: _comfort_damping = s.comfort_damping)

func _load_manifest() -> void:
	var f: FileAccess = FileAccess.open(world_dir.path_join("manifest.json"), FileAccess.READ)
	if f == null:
		return
	var m: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	for l: Dictionary in m.get("landmarks", []):
		destinations.append({"name": str(l["name"]), "pos": Vector3(float(l["x"]), 0.0, float(l["z"])), "kind": "landmark"})
	for s: Dictionary in m.get("auto_stands", []):
		destinations.append({"name": str(s["name"]), "pos": Vector3(float(s["x"]), 0.0, float(s["z"])), "kind": "stand"})
	for z: Dictionary in m.get("zones", []):
		zones.append({"id": str(z["id"]), "name": str(z["name"]), "pos": Vector3(float(z["x"]), 0.0, float(z["z"])), "r": float(z["r"])})
		destinations.append({"name": str(z["name"]), "pos": Vector3(float(z["x"]), 0.0, float(z["z"])), "kind": "zone"})

## Auto stands are visibly occupied when no player-generated hail is present.
## These are static art instances built once at scene start and have no physics bodies.
func _build_parked_stand_autos() -> void:
	var f: FileAccess = FileAccess.open(world_dir.path_join("manifest.json"), FileAccess.READ)
	if f == null:
		return
	var manifest: Dictionary = JSON.parse_string(f.get_as_text()) as Dictionary
	# [file, real footprint (w, h, l)] fitted uniformly by length, then stood on the drawn ground.
	var files: Array = [
		["res://assets/models/traffic/share_auto.glb", Vector3(1.5, 1.8, 2.9)],
		["res://assets/models/traffic/share_auto.glb", Vector3(1.5, 1.8, 2.9)],
		["res://assets/models/traffic/cars/sedan_white.glb", Vector3(1.8, 1.5, 3.9)],
		["res://assets/models/traffic/two_wheeler_pack/scooter_parked.glb", Vector3(0.8, 1.2, 1.83)],
	]
	for stand: Dictionary in manifest.get("auto_stands", []):
		var base: Vector3 = Vector3(float(stand["x"]), 0.0, float(stand["z"]))
		var yaw: float = float(stand.get("yaw", 0.0))
		var fwd: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
		var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
		# Nose-to-tail with a 0.7 m gap by real lengths (a fixed 3.1 m pitch put the 3.8 m car
		# into its neighbours), centred on the stand.
		var total: float = 0.0
		for f2: Array in files:
			total += (f2[1] as Vector3).z + 0.7
		var along: float = -total * 0.5
		for i: int in files.size():
			var length: float = (files[i][1] as Vector3).z
			along += length * 0.5
			var offset: float = along
			along += length * 0.5 + 0.7
			var path: String = str(files[i][0])
			if not ResourceLoader.exists(path):
				continue
			var parked: Node3D = Node3D.new()
			parked.name = "%s_Parked_%d" % [str(stand["id"]), i]
			parked.position = base + fwd * offset + side * 4.2
			parked.rotation.y = yaw # nose out toward the street (fitted models face -Z)
			add_child(parked)
			if not TrafficModelFit.attach(parked, path, files[i][1] as Vector3, true, true):
				parked.queue_free()
				continue
			# Stand vehicles cast no shadow (2 surfaces each, drawn again in the shadow pass).
			for g: Node in parked.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Colour variety: some stand autos are electric (blue / teal), scooters vary.
			var pk: String = PaintSwap.key_of(path)
			if PaintSwap.prepare(parked, pk) > 0:
				var h: int = absi(hash(str(stand["id"]) + str(i)))
				var paint: Color = PaintSwap.NO_PAINT
				if pk == "share_auto":
					paint = PaintSwap.AUTO_ELECTRIC[h % 2] if h % 3 == 0 else PaintSwap.NO_PAINT
				else:
					paint = PaintSwap.TWO_WHEELER_PAINTS[h % PaintSwap.TWO_WHEELER_PAINTS.size()]
				PaintSwap.set_paint(parked, paint)
			# Was raw GLBs at scale 1 and y 0.05: the traffic scooter (a 1 m box centred on its
			# origin) sat half buried. Stand every parked vehicle on the drawn ground.
			SignalBus.ground_snap_requested.emit(parked)

func _physics_process(delta: float) -> void:
	_tick_fleer(delta)
	if GameState.mission_active:
		_clear_unscripted_hails()
		return
	if graph == null:
		graph = SignalBus.current_road_graph
		if graph == null:
			return
	_age_hails(delta)
	_animate_hails()
	match state:
		State.CRUISING:
			if GameState.is_on_fire():
				_clear_unscripted_hails() # nobody waits for, or gets into, a burning auto
			elif not GameState.tutorial_active:
				_maintain_hails()
				_check_pickup()
			else:
				_clear_unscripted_hails() # the guided first ride places its one rider itself
				_check_pickup()
		State.HAGGLING:
			_haggle_timer -= delta
			if _haggle_timer <= 0.0:
				_rider_leaves(FareCalculator.RESPECT_XP_REJECTED, _walk_line()) # Got bored and walked off.
		State.RIDING:
			_tick_ride(delta)
		State.PAYOUT, State.COOLDOWN:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.CRUISING

# --- Hails -------------------------------------------------------------------

func zone_at(p: Vector3) -> String:
	for z: Dictionary in zones:
		if Vector2(p.x - (z["pos"] as Vector3).x, p.z - (z["pos"] as Vector3).z).length() <= float(z["r"]):
			return str(z["id"])
	return ""

func pick_archetype(zone_id: String) -> PassengerArchetype:
	var total: float = 0.0
	var weights: Array[float] = []
	for a: PassengerArchetype in archetypes:
		var w: float = a.spawn_weight * (2.0 if zone_id != "" and a.home_zones.has(zone_id) else 1.0)
		if a.surge_multiplier > 1.0 and not GameState.is_raining and not GameState.is_night():
			w *= 0.15 # monsoon / late-night riders are rare on dry days
		elif a.surge_multiplier > 1.0:
			w *= 2.5
		weights.append(w)
		total += w
	var roll: float = rng.randf() * total
	for i: int in archetypes.size():
		roll -= weights[i]
		if roll <= 0.0:
			return archetypes[i]
	return archetypes[archetypes.size() - 1]

## Tutorial / mission rider (SignalBus.scripted_hail_requested). info: {near, archetype,
## trip_min_m, trip_max_m}. Placed on the kerb nearest `near`, with a destination whose route
## length falls in the trip window. Clears other waiting riders so this one is unmistakable.
func spawn_scripted_hail(info: Dictionary) -> Dictionary:
	if graph == null:
		graph = SignalBus.current_road_graph
		if graph == null:
			return {}
	var arch_id: String = str(info.get("archetype", "it_commuter"))
	var a: PassengerArchetype = null
	for x: PassengerArchetype in archetypes:
		if x.id == arch_id:
			a = x
	if a == null and not archetypes.is_empty():
		a = archetypes[0]
	for old: Dictionary in hails.duplicate():
		if old != _haggle_hail:
			_remove_hail(old)
	var pos: Vector3 = _kerb_point(info.get("near", _player_pos) as Vector3)
	var dest: Dictionary = _scripted_destination(pos, float(info.get("trip_min_m", 500.0)), float(info.get("trip_max_m", 750.0)))
	var h: Dictionary = spawn_hail_at(pos, a, false)
	if h.is_empty():
		return {}
	h["scripted"] = true
	h["destination"] = dest
	return h

## A road point whose driving route from `from` is within [min_m, max_m] (best effort).
func _scripted_destination(from: Vector3, min_m: float, max_m: float) -> Dictionary:
	var cands: Array[Dictionary] = graph.spawn_candidates(from, _player_fwd, min_m * 0.55, max_m * 0.85)
	var best: Dictionary = {}
	var best_err: float = INF
	for i: int in mini(cands.size(), 10):
		var c: Dictionary = cands[(i * 7919) % cands.size()] # deterministic spread, not rng (tests replay it)
		var p: Vector3 = graph.sample(int(c["edge"]), float(c["s"]), 1)[0]
		if graph.edges[int(c["edge"])].raised or not MapBoundaryGuard.inside(p):
			continue
		var r: Dictionary = graph.find_route(from, p)
		if not bool(r.get("ok", false)):
			continue
		var length: float = float(r["length"])
		var err: float = 0.0 if length >= min_m and length <= max_m else minf(absf(length - min_m), absf(length - max_m))
		if err < best_err:
			best_err = err
			var nm: String = graph.edges[int(c["edge"])].road_name
			best = {"name": nm if nm != "" else "Mylapore", "pos": p, "kind": "street"}
			if err == 0.0:
				break
	if best.is_empty():
		best = {"name": "Mylapore", "pos": from + _player_fwd * min_m, "kind": "street"}
	return best

## Public so tests (and later, scripted missions) can place a hail exactly.
func spawn_hail_at(pos: Vector3, archetype: PassengerArchetype, at_stand: bool = false) -> Dictionary:
	var node: Node3D = null
	for n: Node3D in _hail_pool:
		if not n.visible:
			node = n
			break
	if node == null:
		return {}
	var h: Dictionary = {"id": _next_hail_id, "pos": pos, "archetype": archetype, "age": 0.0, "node": node, "at_stand": at_stand}
	_next_hail_id += 1
	# Visual only: stand the rider on the drawn ground (sidewalk, road edge or bare ground).
	node.global_position = Vector3(pos.x, SignalBus.surface_height(pos.x, pos.z, pos.y), pos.z)
	var body: MeshInstance3D = node.get_node("Body") as MeshInstance3D
	var style: PersonMesh.Style = ARCHETYPE_STYLE.get(archetype.id, PersonMesh.Style.SHIRT_TROUSERS) as PersonMesh.Style
	var variant: int = rng.randi() % 12
	body.mesh = PersonMesh.standing(style, variant, true)
	(node.get_node("WaveArm") as MeshInstance3D).mesh = PersonMesh.wave_arm(style, variant)
	var animated: bool = _set_character(node, archetype.id, variant)
	var ch: Node3D = node.get_node_or_null("Character") as Node3D
	h["voice"] = SavariVoice.voice_of(str(ch.get_meta("person_id", "")) if animated and ch != null else "")
	h["called"] = false
	h["call_t"] = 0.0
	body.visible = not animated
	(node.get_node("WaveArm") as Node3D).visible = not animated
	# Face the road / the approaching auto.
	var to_player: Vector3 = _player_pos - pos
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		node.global_basis = Basis.looking_at(to_player.normalized(), Vector3.UP)
	(node.get_node("Label") as Label3D).text = tr("RIDER_%s_NAME" % archetype.id.to_upper())
	node.visible = true
	hails.append(h)
	_publish_hails()
	return h

## Puts the archetype's animated character on a hail node (reusing it when it already is one).
func _set_character(node: Node3D, archetype_id: String, variant: int) -> bool:
	var ids: Array = ARCHETYPE_PEOPLE.get(archetype_id, [])
	var old: Node3D = node.get_node_or_null("Character") as Node3D
	if ids.is_empty():
		if old != null:
			old.visible = false
		return false
	var id: String = str(ids[variant % ids.size()])
	if old != null and str(old.get_meta("person_id", "")) == id:
		old.visible = true
		return true
	if old != null:
		_park_character(node, old)
	var ch: Node3D = _take_character(id)
	if ch == null:
		return false
	ch.name = "Character"
	ch.visible = true
	node.add_child(ch)
	var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("idle"):
		ap.play("idle")
		ap.seek(rng.randf() * ap.get_animation("idle").length, true)
	return true

## Hail characters are pooled (Nov 28 perf pass): every new hail used to load() and instantiate a
## skinned character while driving, a hitch each time. One of every rider model is built while the
## city loads (_prewarm_characters); a hail takes one from the pool and gives it back after.
var _character_pool: Dictionary = {} # person id -> Array of detached characters

func _make_character(id: String) -> Node3D:
	var path: String = PEOPLE_DIR + id + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var ch: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	ch.set_meta("person_id", id)
	ch.rotation.y = PI # characters face +Z; the hail node looks down -Z at the auto
	var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null and ap.has_animation("idle"):
		ap.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	for sk: Node in ch.find_children("*", "Skeleton3D", true, false):
		var wave: WaveModifier = WaveModifier.new()
		wave.name = "Wave"
		sk.add_child(wave)
	# Hail riders cast no shadow: the pedestrians' 2 nearest shadows already ground the kerb.
	for g: Node in ch.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ch

func _take_character(id: String) -> Node3D:
	var free: Array = _character_pool.get(id, [])
	if not free.is_empty():
		return free.pop_back() as Node3D
	return _make_character(id)

func _park_character(node: Node3D, ch: Node3D) -> void:
	node.remove_child(ch)
	var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap != null:
		ap.stop()
	var id: String = str(ch.get_meta("person_id", ""))
	if id == "":
		ch.queue_free()
		return
	if not _character_pool.has(id):
		_character_pool[id] = []
	(_character_pool[id] as Array).append(ch)

func _prewarm_characters() -> void:
	var seen: Dictionary = {}
	for ids: Array in ARCHETYPE_PEOPLE.values():
		for id: Variant in ids:
			if seen.has(id):
				continue
			seen[id] = true
			var ch: Node3D = _make_character(str(id))
			if ch != null:
				_character_pool[str(id)] = [ch]

func _exit_tree() -> void:
	for list: Array in _character_pool.values():
		for ch: Variant in list:
			if is_instance_valid(ch) and (ch as Node).get_parent() == null:
				(ch as Node).free()
	_character_pool.clear()

func _maintain_hails() -> void:
	if hails.size() >= MAX_HAILS:
		return
	# Auto stands nearby always have a rider waiting.
	for d: Dictionary in destinations:
		if str(d["kind"]) != "stand":
			continue
		var p: Vector3 = d["pos"]
		if MapBoundaryGuard.inside(p) and p.distance_to(_player_pos) < STAND_HAIL_RADIUS_M and p.distance_to(_player_pos) > 25.0 and not _hail_near(p, 20.0):
			spawn_hail_at(_kerb_point(p), pick_archetype(zone_at(p)), true)
			return
	var cands: Array[Dictionary] = graph.spawn_candidates(_player_pos, _player_fwd, HAIL_MIN_AHEAD_M, HAIL_MAX_AHEAD_M)
	if cands.is_empty():
		return
	var c: Dictionary = cands[rng.randi() % cands.size()]
	if graph.edges[int(c["edge"])].raised:
		return
	var pd: Array[Vector3] = graph.sample(int(c["edge"]), float(c["s"]), int(c["dir"]))
	var left: Vector3 = Vector3(pd[1].z, 0.0, -pd[1].x)
	var pos: Vector3 = pd[0] + left * (graph.edges[int(c["edge"])].width * 0.5 + 0.9)
	if MapBoundaryGuard.inside(pos) and not _hail_near(pos, 40.0):
		spawn_hail_at(pos, pick_archetype(zone_at(pos)))

func _clear_unscripted_hails() -> void:
	var changed: bool = false
	for i: int in range(hails.size() - 1, -1, -1):
		if not bool(hails[i].get("scripted", false)):
			_remove_hail(hails[i])
			changed = true
	if changed:
		_publish_hails()

func _kerb_point(p: Vector3) -> Vector3:
	var cp: Dictionary = graph.closest_point(p)
	if int(cp["edge"]) < 0:
		return p
	var pd: Array[Vector3] = graph.sample(int(cp["edge"]), float(cp["s"]), 1)
	var left: Vector3 = Vector3(pd[1].z, 0.0, -pd[1].x)
	var side: float = signf((p - pd[0]).dot(left))
	return pd[0] + left * (side if side != 0.0 else 1.0) * (graph.edges[int(cp["edge"])].width * 0.5 + 0.9)

func _hail_near(p: Vector3, r: float) -> bool:
	for h: Dictionary in hails:
		if (h["pos"] as Vector3).distance_to(p) < r:
			return true
	return false

func _age_hails(delta: float) -> void:
	var changed: bool = false
	for i: int in range(hails.size() - 1, -1, -1):
		var h: Dictionary = hails[i]
		h["age"] = float(h["age"]) + delta
		if h == _haggle_hail or bool(h.get("scripted", false)):
			continue
		var far: bool = (h["pos"] as Vector3).distance_to(_player_pos) > HAIL_DESPAWN_M
		if far or float(h["age"]) > HAIL_LIFETIME_S:
			_remove_hail(h)
			changed = true
	if changed:
		_publish_hails()

func _remove_hail(h: Dictionary) -> void:
	(h["node"] as Node3D).visible = false
	hails.erase(h)

func _publish_hails() -> void:
	var out: Array = []
	for h: Dictionary in hails:
		out.append({"id": h["id"], "position": h["pos"], "archetype": (h["archetype"] as PassengerArchetype).id})
	SignalBus.hails_updated.emit(out)

func _check_pickup() -> void:
	if _speed_kmh > STOPPED_KMH:
		return
	for h: Dictionary in hails:
		if Vector2((h["pos"] as Vector3).x - _player_pos.x, (h["pos"] as Vector3).z - _player_pos.z).length() <= PICKUP_RADIUS_M:
			start_haggle(h)
			return

# --- Haggling -----------------------------------------------------------------

func start_haggle(h: Dictionary) -> void:
	if GameState.mission_active:
		return
	var a: PassengerArchetype = h["archetype"]
	var scripted: bool = bool(h.get("scripted", false))
	destination = h["destination"] if scripted else _choose_destination(a)
	route = graph.find_route(_player_pos, destination["pos"], _player_fwd)
	if not bool(route.get("ok", false)):
		_remove_hail(h)
		_publish_hails()
		return
	state = State.HAGGLING
	_haggle_hail = h
	_haggle_timer = SCRIPTED_HAGGLE_SECONDS if scripted else HAGGLE_SECONDS
	_haggle_trip_km = float(route["length"]) / 1000.0
	_haggle_meter = FareCalculator.meter_fare(_haggle_trip_km, a.surge_multiplier * (GameState.SURGE_MULTIPLIER if GameState.night_fare_now() else 1.0))
	_haggle_refused = false
	if scripted:
		_haggle_clues = PackedStringArray()
		_haggle_limit = _haggle_meter
		# A real but safe first bargain: she opens a little low, and both answers close the deal.
		# (It used to be one "Accept" button, which stretched over the whole card.)
		_haggle_offer = maxi(5, FareCalculator.round5(float(_haggle_meter) * SCRIPTED_OPEN_RATIO))
		_haggle_patience = 1
		_haggle_asks = [_haggle_meter]
	else:
		_haggle_clues = _read_rider(a)
		_haggle_limit = FareCalculator.rider_limit(_haggle_meter, a, _haggle_clues, GameState.prestige(), demand,
			GameState.star_rating, greed_streak, rng.randf_range(-0.06, 0.06))
		_haggle_offer = FareCalculator.opening_offer(_haggle_meter, a, _haggle_clues)
		_haggle_patience = a.haggle_patience
		_haggle_asks = FareCalculator.next_asks(_haggle_offer, _haggle_meter)
	# The rider names the place and makes an offer; the round's clock starts after they speak.
	var hv: String = str(h.get("voice", "man"))
	var dest_l: Dictionary = voice.dest_line(SavariVoice.place_of(str(destination["name"])), hv)
	var open_l: Dictionary = voice.rider_line("open", hv)
	_haggle_timer += voice.say([dest_l, open_l], true)
	SignalBus.haggle_started.emit(_haggle_info("%s %s" % [dest_l["text"], open_l["text"]]), _haggle_timer)

## What the driver can see about this rider. Each clue moves the hidden top price.
func _read_rider(a: PassengerArchetype) -> PackedStringArray:
	var clues: PackedStringArray = PackedStringArray()
	if GameState.is_raining:
		clues.append("rain")
	if GameState.shift_minute >= NIGHT_FROM_MIN:
		clues.append("night")
	for option: Array in CLUE_ODDS.get(a.id, []):
		if clues.size() < 3 and rng.randf() < float(option[1]):
			clues.append(str(option[0]))
	return clues

func _haggle_info(line: String) -> Dictionary:
	var a: PassengerArchetype = _haggle_hail["archetype"]
	return {"archetype": a.id, "name": tr("RIDER_%s_NAME" % a.id.to_upper()), "line": line,
		"destination": destination["name"], "distance_km": _haggle_trip_km * FareCalculator.REAL_KM_PER_GAME_KM,
		"meter": _haggle_meter, "offer": _haggle_offer, "asks": _haggle_asks.duplicate(), "clues": _haggle_clues,
		"patience": _haggle_patience, "patience_max": a.haggle_patience, "stars": GameState.star_rating, "scripted": bool(_haggle_hail.get("scripted", false))}

func _choose_destination(a: PassengerArchetype) -> Dictionary:
	var options: Array[Dictionary] = []
	for d: Dictionary in destinations:
		var dist: float = (d["pos"] as Vector3).distance_to(_player_pos)
		if dist >= MIN_TRIP_M and dist <= MAX_TRIP_M and MapBoundaryGuard.inside(d["pos"] as Vector3):
			options.append(d)
			if a.id == "tourist" and str(d["kind"]) == "landmark":
				options.append(d) # tourists love landmarks
	if options.is_empty():
		# Fallback: any road point at a sensible distance.
		var cands: Array[Dictionary] = graph.spawn_candidates(_player_pos, Vector3.ZERO, MIN_TRIP_M, 1500.0)
		cands = cands.filter(func(k: Dictionary) -> bool: return not graph.edges[int(k["edge"])].raised \
			and MapBoundaryGuard.inside(graph.sample(int(k["edge"]), float(k["s"]), 1)[0]))
		if not cands.is_empty():
			var c: Dictionary = cands[rng.randi() % cands.size()]
			var p: Vector3 = graph.sample(int(c["edge"]), float(c["s"]), 1)[0]
			var nm: String = graph.edges[int(c["edge"])].road_name
			return {"name": nm if nm != "" else "Nearby street", "pos": p, "kind": "street"}
		return {"name": "Nearby street", "pos": _player_pos + _player_fwd * 400.0, "kind": "street"}
	return drop_point_for(options[rng.randi() % options.size()])

## Landmarks, the tank and zone centres stand up to ~110 m from the nearest road (Nov 27 audit:
## the Lighthouse 60 m, the Mylapore tank 77 m, Panagal Park 74 m, the Anna Salai zone 108 m),
## and a ride only ends within DROPOFF_RADIUS_M of its destination, so those rides could never be
## finished. The drop-off is the kerb of the nearest open road; the name stays the place's.
func drop_point_for(d: Dictionary) -> Dictionary:
	if graph == null or str(d.get("kind", "")) == "street":
		return d
	var out: Dictionary = d.duplicate()
	out["place_pos"] = d["pos"]
	out["pos"] = _kerb_point(d["pos"] as Vector3)
	return out

func _on_haggle_choice(choice: int) -> void:
	if state != State.HAGGLING:
		return
	# The hero says his side first (same words as the button: meter / a bit more / high), then
	# the rider answers.
	match choice:
		FareCalculator.Choice.ACCEPT:
			voice.say([voice.driver_line("accept")], true)
			_close_deal(_haggle_offer)
		FareCalculator.Choice.ASK_LOW, FareCalculator.Choice.ASK_HIGH:
			var index: int = choice - FareCalculator.Choice.ASK_LOW
			if index < _haggle_asks.size():
				var ask: int = _haggle_asks[index]
				var cat: String = "meter" if ask == _haggle_meter else ("more" if index == 0 else "high")
				_haggle_timer += voice.say([voice.driver_line(cat)], true)
				_ask(ask)
		FareCalculator.Choice.LET_GO:
			voice.say([voice.driver_line("letgo")], true)
			_rider_leaves(0, _walk_line())

func _ask(ask: int) -> void:
	var a: PassengerArchetype = _haggle_hail["archetype"]
	var r: Dictionary = FareCalculator.respond(ask, _haggle_limit, _haggle_offer, _haggle_patience)
	if bool(r["accepted"]):
		_close_deal(ask)
		return
	_haggle_refused = true
	greed_streak = mini(greed_streak + 1, FareCalculator.MAX_GREED_STREAK)
	if bool(r["walked"]):
		_rider_leaves(FareCalculator.RESPECT_XP_INSULTED if bool(r["insulted"]) else FareCalculator.RESPECT_XP_REJECTED,
			_walk_line())
		return
	_haggle_offer = int(r["offer"])
	_haggle_patience = int(r["patience"])
	_haggle_asks = FareCalculator.next_asks(_haggle_offer, _haggle_meter)
	var said: Dictionary = voice.rider_line("angry" if bool(r["insulted"]) else "counter", str(_haggle_hail.get("voice", "man")))
	_haggle_timer = HAGGLE_SECONDS + voice.say([said])
	var line: String = "%s  ₹%d" % [said["text"], _haggle_offer]
	SignalBus.haggle_updated.emit(_haggle_info(line), _haggle_timer)

func _rider_leaves(respect: int, line: String) -> void:
	var a_hail: Dictionary = _haggle_hail
	if respect != 0:
		GameState.add_respect(respect)
		greed_streak = mini(greed_streak + 1, FareCalculator.MAX_GREED_STREAK)
		deal_streak = 0
	_remove_hail(a_hail)
	_haggle_hail = {}
	_publish_hails()
	SignalBus.haggle_resolved.emit({"accepted": false, "offer": -1, "fare": 0, "line": line})
	state = State.COOLDOWN
	_state_timer = REJECT_COOLDOWN_S

func _close_deal(fare: int) -> void:
	var a: PassengerArchetype = _haggle_hail["archetype"]
	var offer: int = 1 if fare > _haggle_meter else 0
	# A deal at or above the meter with no refused ask means the driver read the rider well.
	if not bool(_haggle_hail.get("scripted", false)):
		if fare >= _haggle_meter and not _haggle_refused:
			deal_streak = mini(deal_streak + 1, FareCalculator.MAX_STREAK)
		elif _haggle_refused:
			deal_streak = 0
		greed_streak = maxi(0, greed_streak - 1)
		GameState.add_respect(FareCalculator.RESPECT_XP_DEAL if fare <= _haggle_meter else FareCalculator.RESPECT_XP_DEAL / 2)
	var ch: Node3D = (_haggle_hail["node"] as Node3D).get_node_or_null("Character") as Node3D
	_rider_person = str(ch.get_meta("person_id", "")) if ch != null and ch.visible else ""
	_rider_voice = str(_haggle_hail.get("voice", "man"))
	var deal_l: Dictionary = voice.rider_line("deal", _rider_voice)
	voice.say([deal_l])
	var boards: bool = _rider_person != ""
	if boards:
		passenger.board(ch)
	_remove_hail(_haggle_hail)
	_haggle_hail = {}
	_publish_hails()
	rider = a
	_guide_idle_s = 0.0
	_guide_stop_told = false
	_behind_said_s = 0.0
	agreed_offer = offer
	agreed_fare = fare
	comfort = 1.0
	patience.reset()
	_stopped_s = 0.0
	_last_left_m = -1.0
	near_misses = 0
	time_left_s = FareCalculator.ride_time_limit_s(float(route["length"]), a)
	state = State.RIDING
	SignalBus.haggle_resolved.emit({"accepted": true, "offer": offer, "fare": agreed_fare, "streak": deal_streak, "line": str(deal_l["text"])})
	SignalBus.passenger_boarded.emit(a.party_size, a.luggage_kg)
	_publish_route(route)
	_dest_marker.global_position = destination["pos"]
	_dest_marker.visible = true
	if not boards:
		_guide_go()

# --- Riding --------------------------------------------------------------------

func _tick_ride(delta: float) -> void:
	time_left_s -= delta
	if _tick_patience(delta):
		return
	var dest: Vector3 = destination["pos"]
	var flat_dist: float = Vector2(dest.x - _player_pos.x, dest.z - _player_pos.z).length()
	if flat_dist <= DROPOFF_RADIUS_M and _speed_kmh <= STOPPED_KMH:
		complete_ride()
		return
	_tick_guide(delta, flat_dist)
	_reroute_timer -= delta
	if _reroute_timer <= 0.0:
		_reroute_timer = 2.0
		if _distance_to_route() > REROUTE_OFF_ROUTE_M:
			var r: Dictionary = graph.find_route(_player_pos, dest, _player_fwd)
			if bool(r.get("ok", false)):
				route = r
				_last_left_m = -1.0 # a new route: its length says nothing about the last metres
				_publish_route(route)
	_ride_update_timer -= delta
	if _ride_update_timer <= 0.0:
		_ride_update_timer = RIDE_UPDATE_INTERVAL_S
		_measure_progress(_remaining_route_m())
		SignalBus.ride_updated.emit({
			"destination": destination["name"], "remaining_m": _remaining_route_m(),
			"time_left_s": time_left_s, "comfort": comfort, "fare": agreed_fare,
			"patience": patience.level, "near_misses": near_misses, "archetype": tr("RIDER_%s_NAME" % rider.id.to_upper()),
		})

func _guide_go() -> void:
	if state == State.RIDING and not GameState.tutorial_active:
		SignalBus.hint_requested.emit(tr("RIDE_GUIDE_BACK" if _route_behind else "RIDE_GUIDE_GO") % str(destination["name"]), GUIDE_SHOW_S)

## Says it again to a player who just sits there, and says how a ride ends once they get close.
func _tick_guide(delta: float, dest_m: float) -> void:
	_behind_said_s = maxf(0.0, _behind_said_s - delta)
	if GameState.tutorial_active:
		return
	if dest_m < GUIDE_STOP_M:
		if not _guide_stop_told:
			_guide_stop_told = true
			SignalBus.hint_requested.emit(tr("RIDE_GUIDE_STOP"), GUIDE_SHOW_S)
		return
	_guide_idle_s = _guide_idle_s + delta if _speed_kmh < STOPPED_KMH else 0.0
	if _guide_idle_s >= GUIDE_IDLE_S:
		_guide_idle_s = 0.0
		_guide_go()

## Sat-nav: the lane-offset, corner-rounded guide line + turn-by-turn for the GPS (RouteLine),
## the mini-map and the full map. An empty route clears them.
func _publish_route(r: Dictionary) -> void:
	if r.is_empty():
		SignalBus.route_updated.emit(PackedVector3Array())
		SignalBus.gps_route_changed.emit(null)
		return
	var gps: GpsRoute = GpsRoute.build(graph, r)
	SignalBus.route_updated.emit(gps.path)
	SignalBus.gps_route_changed.emit(gps)

func complete_ride() -> void:
	var on_time: bool = time_left_s >= 0.0
	var vs: VehicleStats = GameState.active_stats()
	var green: float = vs.green_tip_bonus if rider.id == "it_commuter" else 0.0
	var b: Dictionary = FareCalculator.settle(agreed_fare, rider, comfort, on_time, near_misses, green, _haggle_meter, deal_streak)
	b["destination"] = destination["name"]
	b["archetype_name"] = tr("RIDER_%s_NAME" % rider.id.to_upper())
	b["archetype"] = rider.id
	b["distance_km"] = _haggle_trip_km * FareCalculator.REAL_KM_PER_GAME_KM
	var end_l: Dictionary = voice.rider_line("happy" if comfort >= 0.5 and on_time else "upset", _rider_voice)
	voice.say([end_l], true)
	b["line"] = str(end_l["text"])
	b["offer"] = agreed_offer
	b["comfort"] = comfort
	b["near_misses"] = near_misses
	# Unique per ride: rewarded "2× fare" can be claimed once for this ride only.
	b["ride_id"] = "d%d-r%d-%d" % [GameState.day, GameState.completed_savaris + 1, Time.get_ticks_msec()]
	var festival: String = GameState.festival()
	b["festival_bonus"] = roundi(float(b["total"]) * FestivalCalendar.FARE_BONUS) if festival != "" else 0
	b["total"] = int(b["total"]) + int(b["festival_bonus"])
	GameState.add_inr(int(b["total"]))
	GameState.record_ride_rating(float(b["stars"]))
	SignalBus.passenger_alighted.emit()
	passenger.alight()
	_publish_route({})
	SignalBus.ride_completed.emit(b)
	_dest_marker.visible = false
	rider = null
	state = State.PAYOUT
	_state_timer = PAYOUT_SECONDS

# --- Fire mid-ride ---------------------------------------------------------------

func _on_wrecked(wrecked: bool) -> void:
	if not wrecked:
		return
	match state:
		State.RIDING:
			abandon_ride()
		State.HAGGLING:
			# Not on board yet: they simply walk off, with no respect lost on either side.
			_rider_leaves(0, _walk_line())

## The auto is on fire with a rider on board: they jump out and run. No fare, and no rating, since
## the driver didn't choose this. The route and destination ring clear, the HUD gets the line.
func abandon_ride() -> void:
	if state != State.RIDING:
		return
	SignalBus.passenger_alighted.emit()
	_publish_route({})
	_dest_marker.visible = false
	SignalBus.ride_abandoned.emit(tr("RIDER_FLED_FIRE"))
	passenger.release() # the runner below is their double
	_start_fleer(_rider_person)
	rider = null
	_rider_person = ""
	state = State.COOLDOWN
	_state_timer = REJECT_COOLDOWN_S

func _load_flee_speeds() -> void:
	var f: FileAccess = FileAccess.open(PedestrianManager.META_FILE, FileAccess.READ)
	if f == null:
		return
	var people: Dictionary = (JSON.parse_string(f.get_as_text()) as Dictionary).get("people", {})
	for id: Variant in people:
		var info: Dictionary = people[id]
		_flee_speeds[str(id)] = maxf(float(info.get("flee_speed", info.get("run_speed", 1.5))), 0.1)

## Puts the rider's character beside the auto and starts the frightened run.
func _start_fleer(person: String) -> void:
	var id: String = person if person != "" else FLEER_FALLBACK
	var ch: Node3D = _fleer_chars.get(id) as Node3D
	if ch == null:
		var path: String = PEOPLE_DIR + id + ".glb"
		if not ResourceLoader.exists(path):
			return
		ch = (load(path) as PackedScene).instantiate() as Node3D
		ch.name = "Runner_" + id
		ch.rotation.y = PI # characters face +Z; the runner node looks down -Z along its path
		_fleer.add_child(ch)
		_fleer_chars[id] = ch
	for c: Node in _fleer.get_children():
		(c as Node3D).visible = c == ch
	var ap: AnimationPlayer = ch.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap == null:
		return
	var clip: String = "flee" if ap.has_animation("flee") else "run"
	if not ap.has_animation(clip):
		return
	ap.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	ap.speed_scale = 1.0
	ap.play(clip)
	_fleer_speed = float(_flee_speeds.get(id, 1.5))
	var fwd: Vector3 = Vector3(_player_fwd.x, 0.0, _player_fwd.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.FORWARD
	var left: Vector3 = Vector3.UP.cross(fwd).normalized()
	var start: Vector3 = _player_pos + left * FLEER_START_M
	_fleer_dir = _flee_direction(start, fwd, left)
	_fleer.global_position = Vector3(start.x, SignalBus.surface_height(start.x, start.z, _player_pos.y), start.z)
	_fleer.global_basis = Basis.looking_at(_fleer_dir, Vector3.UP)
	_fleer_t = FLEER_SECONDS
	_fleer.visible = true

## Away from the fire (the engine is at the back): forward-left, then left, then straight ahead;
## the first whose next 8 m are walkable (not into a building), else forward-left anyway.
func _flee_direction(start: Vector3, fwd: Vector3, left: Vector3) -> Vector3:
	var options: Array[Vector3] = [(left * 0.75 + fwd * 0.66).normalized(), left, fwd]
	for d: Vector3 in options:
		var clear: bool = true
		for m: float in [2.0, 4.0, 6.0, 8.0]:
			var q: Vector3 = start + d * m
			if not SignalBus.walkable(q.x, q.z):
				clear = false
				break
		if clear:
			return d
	return options[0]

func _tick_fleer(delta: float) -> void:
	if _fleer == null or not _fleer.visible:
		return
	_fleer_t -= delta
	if _fleer_t <= 0.0:
		_fleer.visible = false
		for c: Node in _fleer.get_children():
			var ap: AnimationPlayer = c.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if ap != null:
				ap.stop()
		return
	var p: Vector3 = _fleer.global_position + _fleer_dir * _fleer_speed * delta
	p.y = SignalBus.surface_height(p.x, p.z, p.y)
	_fleer.global_position = p

func _distance_to_route() -> float:
	var pts: PackedVector3Array = route.get("points", PackedVector3Array())
	var best: float = INF
	for i: int in range(1, pts.size()):
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(_player_pos, pts[i - 1], pts[i])
		best = minf(best, Vector2(q.x - _player_pos.x, q.z - _player_pos.z).length())
	return best

func _remaining_route_m() -> float:
	var pts: PackedVector3Array = route.get("points", PackedVector3Array())
	if pts.size() < 2:
		return 0.0
	var best_i: int = 1
	var best_d: float = INF
	for i: int in range(1, pts.size()):
		var q: Vector3 = Geometry3D.get_closest_point_to_segment(_player_pos, pts[i - 1], pts[i])
		var d: float = q.distance_to(_player_pos)
		if d < best_d:
			best_d = d
			best_i = i
	var total: float = Vector2(pts[best_i].x - _player_pos.x, pts[best_i].z - _player_pos.z).length()
	for i: int in range(best_i + 1, pts.size()):
		total += pts[i].distance_to(pts[i - 1])
	return total

# --- Comfort (the dashboard tea cup) -------------------------------------------

func _on_dynamics(lateral_g: float, longitudinal_g: float, vertical_jolt: float) -> void:
	if state != State.RIDING:
		return
	feel.step(1.0 / float(Engine.physics_ticks_per_second), lateral_g, longitudinal_g, vertical_jolt, _speed_kmh, rider, _comfort_damping)
	_react(feel.reaction())

func _on_collision(impulse: float) -> void:
	if state == State.RIDING:
		feel.lose("crash", clampf(impulse * 0.04, 0.05, 0.35))
		if not GameState.tutorial_active:
			patience.crash(impulse, rider)

func _on_near_miss(_clearance_m: float) -> void:
	if state != State.RIDING:
		return
	near_misses += 1
	if rider.likes_fast_driving:
		feel.gain(0.05)
	else:
		feel.lose("close", RideComfort.NEAR_MISS_LOSS)

## The passenger says why (three wordings each, never the same one twice running).
func _react(reason: String) -> void:
	if reason == "" or GameState.tutorial_active:
		return
	if reason != "smooth" and patience.level != RidePatience.Level.CALM:
		return # the warnings speak louder than a remark about the brakes
	var n: int = (int(_react_last.get(reason, -1)) + 1) % REACTION_LINES
	_react_last[reason] = n
	SignalBus.passenger_reacted.emit(reason, tr("REACT_%s_%d" % [reason.to_upper(), n + 1]))

# --- Out of patience (Dec 24 tester idea) ------------------------------------------

## Metres driven against metres gained on the route.
func _measure_progress(left_m: float) -> void:
	var moved: float = Vector2(_player_pos.x - _last_drive_pos.x, _player_pos.z - _last_drive_pos.z).length()
	_last_drive_pos = _player_pos
	if _last_left_m >= 0.0 and not GameState.tutorial_active and moved < 20.0: # further = a rescue or a respawn
		patience.drove(moved, _last_left_m - left_m)
	_last_left_m = left_m

## True when the passenger has left.
func _tick_patience(delta: float) -> bool:
	if GameState.tutorial_active or not passenger_is_aboard():
		return false
	var change: int = patience.step(delta, _speed_kmh)
	if change > 0:
		_warn()
	elif change < 0:
		SignalBus.passenger_reacted.emit("smooth", tr("WARN_CALM"))
	if not patience.wants_out():
		_stopped_s = 0.0
		return false
	if patience.level == RidePatience.Level.POLICE:
		if _speed_kmh <= JUMP_OUT_KMH:
			walk_out()
			return true
		return false
	_stopped_s = _stopped_s + delta if _speed_kmh <= STOPPED_KMH else 0.0
	var dest: Vector3 = destination["pos"]
	if _stopped_s >= LEAVE_STOPPED_S and Vector2(dest.x - _player_pos.x, dest.z - _player_pos.z).length() > DROPOFF_RADIUS_M:
		walk_out()
		return true
	return false

## Seated, or a rider with no character to show.
func passenger_is_aboard() -> bool:
	return passenger.is_seated() or passenger.state == RidePassenger.State.NONE

func _warn() -> void:
	var call_him: String = tr("CALL_THAMBI" if _rider_voice == "elder" else "CALL_ANNA")
	var key: String = "WARN_%s_1" % patience.cause.to_upper() if patience.level == RidePatience.Level.WORRIED else "WARN_%d" % patience.level
	SignalBus.passenger_reacted.emit("warning", tr(key) % call_him)
	SignalBus.hint_requested.emit(tr("WARN_HINT_%d" % patience.level), GUIDE_SHOW_S)
	if patience.level == RidePatience.Level.POLICE:
		SignalBus.police_called.emit()
		_report_to_police()

## The complaint follows Settings > Traffic fines like every other fine, but there is no "first one
## is free": the passenger already warned three times.
func _report_to_police() -> void:
	var mode: int = int(GameState.settings.get("traffic_fines", GameState.FINES_ON))
	var place: String = graph.edges[int(graph.closest_point(_player_pos)["edge"])].road_name if graph != null else ""
	if mode == GameState.FINES_ON:
		GameState.issue_fine("complaint", COMPLAINT_FINE_INR, place)
	else:
		GameState.traffic_offence("complaint", COMPLAINT_FINE_INR, place)

## They get out, say what they think and hurry off: no fare, a bad rating.
func walk_out() -> void:
	if state != State.RIDING:
		return
	var police: bool = patience.level == RidePatience.Level.POLICE
	GameState.record_ride_rating(POLICE_STARS if police else WALK_OUT_STARS, false)
	GameState.add_respect(POLICE_RESPECT if police else WALK_OUT_RESPECT)
	deal_streak = 0
	SignalBus.passenger_alighted.emit()
	passenger.alight(true)
	_publish_route({})
	_dest_marker.visible = false
	SignalBus.ride_abandoned.emit("“%s”" % tr("SCOLD_%d" % (rng.randi() % REACTION_LINES + 1)))
	SignalBus.hint_requested.emit(tr("WALK_OUT_NOTE"), GUIDE_SHOW_S)
	rider = null
	_rider_person = ""
	state = State.COOLDOWN
	_state_timer = REJECT_COOLDOWN_S

func _on_route_behind(behind: bool) -> void:
	_route_behind = behind
	if behind and state == State.RIDING and passenger.is_seated() and _behind_said_s <= 0.0:
		_behind_said_s = BEHIND_AGAIN_S
		_react("behind")

func _on_pose(pos: Vector3, fwd: Vector3) -> void:
	_player_pos = pos
	_player_fwd = fwd

# --- Visual pools ----------------------------------------------------------------

## Hailing passengers wave their raised arm ("Auto!") — one rotation per visible hail.
func _animate_hails() -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	var dt: float = 1.0 / float(Engine.physics_ticks_per_second)
	for h: Dictionary in hails:
		var n: Node3D = h["node"]
		_call_for_auto(h, n, dt)
		var arm: Node3D = n.get_node_or_null("WaveArm") as Node3D
		if arm != null:
			arm.rotation.z = -0.35 + sin(t * 7.0 + float(h["id"])) * 0.45

## The rider shouts for the auto when it comes near ("Auto!"): heard from the kerb, and the line
## shows over their head for a moment before their name comes back.
func _call_for_auto(h: Dictionary, n: Node3D, dt: float) -> void:
	var label: Label3D = n.get_node("Label") as Label3D
	if float(h.get("call_t", 0.0)) > 0.0:
		h["call_t"] = float(h["call_t"]) - dt
		if float(h["call_t"]) <= 0.0:
			label.text = tr("RIDER_%s_NAME" % (h["archetype"] as PassengerArchetype).id.to_upper())
	if bool(h.get("called", true)) or state != State.CRUISING:
		return
	var d: float = Vector2((h["pos"] as Vector3).x - _player_pos.x, (h["pos"] as Vector3).z - _player_pos.z).length()
	if d > CALL_M or d < PICKUP_RADIUS_M + 2.0:
		return
	h["called"] = true
	var line: Dictionary = voice.rider_line("call", str(h.get("voice", "man")))
	voice.call_out(line, (h["pos"] as Vector3) + Vector3.UP * 1.5)
	label.text = "“%s”" % str(line["text"])
	h["call_t"] = CALL_SHOW_S

## The rider walks off: their line (spoken) for the HUD.
func _walk_line() -> String:
	var line: Dictionary = voice.rider_line("walk", str(_haggle_hail.get("voice", "man")))
	voice.say([line])
	return str(line["text"])

func _build_pools() -> void:
	var beam: CylinderMesh = CylinderMesh.new()
	beam.top_radius = 0.35
	beam.bottom_radius = 0.35
	beam.height = 9.0
	var beam_mat: StandardMaterial3D = StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(1.0, 0.82, 0.1, 0.35)
	beam.material = beam_mat
	for i: int in MAX_HAILS + 1:
		var n: Node3D = Node3D.new()
		n.name = "Hail_%d" % i
		n.visible = false
		var body: MeshInstance3D = MeshInstance3D.new()
		body.name = "Body"
		body.mesh = PersonMesh.standing(PersonMesh.Style.SHIRT_TROUSERS, i, true)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(body)
		var arm: MeshInstance3D = MeshInstance3D.new()
		arm.name = "WaveArm"
		arm.mesh = PersonMesh.wave_arm(PersonMesh.Style.SHIRT_TROUSERS, i)
		arm.position = Vector3(0.21, 1.38, 0.0)
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(arm)
		var b: MeshInstance3D = MeshInstance3D.new()
		b.mesh = beam
		b.position.y = 4.5
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(b)
		var label: Label3D = Label3D.new()
		label.name = "Label"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = 2.4
		label.font_size = 48
		label.outline_size = 12
		label.no_depth_test = true
		n.add_child(label)
		add_child(n)
		_hail_pool.append(n)
	_fleer = Node3D.new()
	_fleer.name = "FleeingRider"
	_fleer.visible = false
	add_child(_fleer)
	_dest_marker = Node3D.new()
	_dest_marker.name = "DestinationMarker"
	_dest_marker.visible = false
	var ring: CylinderMesh = CylinderMesh.new()
	ring.top_radius = DROPOFF_RADIUS_M * 0.6
	ring.bottom_radius = DROPOFF_RADIUS_M * 0.6
	ring.height = 14.0
	ring.cap_top = false
	ring.cap_bottom = false
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.albedo_color = Color(0.2, 1.0, 0.45, 0.28)
	ring.material = ring_mat
	var rmi: MeshInstance3D = MeshInstance3D.new()
	rmi.mesh = ring
	rmi.position.y = 7.0
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dest_marker.add_child(rmi)
	add_child(_dest_marker)
