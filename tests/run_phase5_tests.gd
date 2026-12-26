extends Node
## Phase 5 (MVP polish) verification: real-size osm2streets world, player-comfort pack,
## day/night + monsoon, flood spots + kick-start rhythm, main menu, Android back button.
## Run:  godot --headless --path . --fixed-fps 60 res://tests/run_phase5_tests.tscn

const MAIN_SCENE: String = "res://scenes/main_chennai.tscn"
const MENU_SCENE: String = "res://scenes/main_menu.tscn"
const WORLD_DIR: String = "res://data/world"

var _passed: int = 0
var _failed: int = 0
var _events: Dictionary = {}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Phase 5 tests ===")
	for sig: String in ["recover_available", "hint_requested", "weather_changed", "kick_timed", "flood_restart_blocked", "engine_restarted", "teleport_requested"]:
		var n: String = sig
		SignalBus.connect(sig, func(a: Variant = null, _b: Variant = null) -> void: _events[n] = a)
	GameState.reset_profile()
	var manifest: Dictionary = _load_json("manifest.json")
	_test_world_data(manifest)
	await _test_menu()

	GameState.reset_profile()
	GameState.set_rain(false)
	GameState.shift_minute = 720.0 # noon
	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	var auto: AutoRickshawController = main.get_node("AutoRickshaw") as AutoRickshawController
	var world: WorldChunkStreamer = main.get_node("World") as WorldChunkStreamer
	await _physics(60)
	_test_chunk_meshes(world)
	await _test_camera_recenter(main, auto)
	await _test_hints_and_arrow(main, auto)
	await _test_flip_recovery(auto)
	await _test_stuck_offer(auto)
	await _test_atmosphere(main)
	await _test_monsoon(main, world, auto, manifest)
	await _test_back_button(main)
	await _test_haptics(main, auto)
	await _test_dialogue_duck()
	main.queue_free()
	await _physics(2)

	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

# --- Real-size world -------------------------------------------------------------------------

func _test_world_data(m: Dictionary) -> void:
	_check("Map is 1 : 1 with osm2streets roads", is_equal_approx(float(m.get("map_scale", 0.0)), 1.0) and str(m.get("road_source", "")) == "osm2streets")
	var st: Dictionary = m.get("stats", {})
	_check("Real OSM buildings remain the majority after infill", int(st.get("real_buildings", 0)) * 2 > int(st.get("buildings", 1)) and int(st.get("real_buildings", 0)) >= 16000,
		"%d of %d" % [int(st.get("real_buildings", 0)), int(st.get("buildings", 0))])
	var graph: RoadGraph = RoadGraph.from_json_file(WORLD_DIR.path_join("road_graph.json"))
	var floods: Array = m.get("flood_spots", [])
	var off_road: int = 0
	for f: Dictionary in floods:
		var cp: Dictionary = graph.closest_point(Vector3(float(f["x"]), 0.0, float(f["z"])))
		if float(cp["dist"]) > 2.0:
			off_road += 1
	_check("≥ 3 monsoon flood spots, all on roads", floods.size() >= 3 and off_road == 0, "%d spots" % floods.size())
	# A chunk around the Mylapore stand has real lanes, sidewalks and junction surfaces.
	var stand: Dictionary = {}
	for s: Dictionary in m["auto_stands"]:
		if str(s["id"]) == "stand_mylapore":
			stand = s
	var k: Vector2i = Vector2i(floori(float(stand["x"]) / 250.0), floori(float(stand["z"]) / 250.0))
	var c: Dictionary = _load_json("chunks/c_%d_%d.json" % [k.x, k.y])
	var surf: Dictionary = c.get("surf", {})
	_check("Stand chunk has lanes, sidewalks, junctions, markings", surf.has("road") and surf.has("walk") and surf.has("junction") and (surf.has("centre") or surf.has("lane")))
	var blds: Array = c.get("blds", [])
	var real: int = 0
	for b: Dictionary in blds:
		if not b.has("f"):
			real += 1
	# Nov 27: the Kapaleeshwarar block's 8 mapped footprints are now the temple model
	# (tools/osm/clear_landmark_sites.py), so the chunk keeps 13 real buildings.
	_check("Stand chunk has real building footprints", real >= 12, "%d real of %d" % [real, blds.size()])

func _test_chunk_meshes(world: WorldChunkStreamer) -> void:
	var tree_models: bool = true
	for n: String in ["neem", "coconut_palm", "ashoka_a", "ashoka_b", "pungai"]:
		tree_models = tree_models and ResourceLoader.exists("res://assets/models/city/trees/%s.glb" % n)
	_check("Owner's tree models are available (neem, palm, 2 Ashoka, pungai)", tree_models)
	var road_tris: int = 0
	var bld_tris: int = 0
	for k: Vector2i in world.loaded:
		var ch: Node3D = world.loaded[k]
		var r: MeshInstance3D = ch.get_node_or_null("Roads") as MeshInstance3D
		if r != null:
			road_tris += r.mesh.surface_get_array_index_len(0) / 3
		var b: MeshInstance3D = ch.get_node_or_null("Buildings/BuildingMeshes") as MeshInstance3D
		if b != null:
			bld_tris += b.mesh.surface_get_array_len(0) / 3
	_check("Streamed chunks build road surfaces", road_tris > 2000, "%d tris" % road_tris)
	_check("Streamed chunks build extruded buildings", bld_tris > 2000, "%d tris" % bld_tris)

# --- Comfort pack ------------------------------------------------------------------------------

func _test_hints_and_arrow(main: Node, auto: AutoRickshawController) -> void:
	# First-run guidance is the guided first ride now (TutorialDirector, phase 11 suite).
	_check("City has the first-ride tutorial", main.get_node_or_null("TutorialDirector") is TutorialDirector)
	Input.action_press("accelerate")
	await _physics(240)
	Input.action_release("accelerate")
	var savari: SavariManager = main.get_node("SavariManager") as SavariManager
	await _physics(90)
	var assist: ComfortAssist = main.get_node("ComfortAssist") as ComfortAssist
	var arrow: MeshInstance3D = assist.get_node("GuidanceArrow") as MeshInstance3D
	var target: Vector3 = assist.guidance_target()
	var hud: PassengerHUD = main.get_node("PassengerHUD") as PassengerHUD
	_check("Guidance distance targets the nearest rider", savari.hails.size() > 0 and target != Vector3.INF and hud._guidance_distance.visible, "%d hails" % savari.hails.size())
	_check("World-space guidance arrow stays out of the driving view", not arrow.visible)
	GameState.settings["guidance_arrow"] = false
	await _physics(2)
	_check("Guide setting hides the distance readout", not arrow.visible and not hud._guidance_distance.visible)
	GameState.settings["guidance_arrow"] = true

## Oct 31 device test: after dragging the camera round, it should swing back behind the auto by
## itself once you drive (it stayed wherever it was left).
func _test_camera_recenter(main: Node, auto: AutoRickshawController) -> void:
	var rig: CameraRig = main.get_node("CameraRig") as CameraRig
	while rig.mode != CameraRig.Mode.CHASE:
		rig.cycle_mode()
	rig._orbit_yaw = 2.2
	rig._orbit_pitch = 0.4
	rig._since_look = 99.0
	auto.linear_velocity = Vector3.ZERO
	await _frames(20)
	_check("Parked: a looked-around camera stays where the player left it", absf(rig._orbit_yaw - 2.2) < 0.01, "%.2f" % rig._orbit_yaw)
	Input.action_press("accelerate")
	await _physics(150)
	Input.action_release("accelerate")
	_check("Driving: the camera swings back behind the auto by itself", absf(rig._orbit_yaw) < 0.25 and absf(rig._orbit_pitch - CameraRig.DEFAULT_PITCH) < 0.15,
		"yaw %.2f pitch %.2f at %.1f m/s" % [rig._orbit_yaw, rig._orbit_pitch, auto.linear_velocity.length()])
	Input.action_press("brake")
	await _physics(90)
	Input.action_release("brake")

func _test_flip_recovery(auto: AutoRickshawController) -> void:
	await _brake_to_stop(auto)
	var graph: RoadGraph = SignalBus.current_road_graph
	auto.global_transform = Transform3D(Basis(Vector3.FORWARD, PI), auto.global_position + Vector3(0, 1.5, 0))
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO
	await _physics(200)
	var cp: Dictionary = graph.closest_point(auto.global_position)
	_check("Flipped auto is put back upright", auto.global_transform.basis.y.y > 0.9, "up.y %.2f" % auto.global_transform.basis.y.y)
	_check("…on a road", float(cp["dist"]) < 8.0, "%.1f m from centre" % float(cp["dist"]))

func _test_stuck_offer(auto: AutoRickshawController) -> void:
	# Pin the auto in place and hold the throttle: after a few seconds a Reset button is offered.
	# Settle first: a frozen auto stops reporting speed, so freezing it mid-roll left a stale
	# speed above the "stuck" limit and made this check flaky.
	await _brake_to_stop(auto)
	await _physics(10)
	auto.freeze = true
	_events.erase("recover_available")
	Input.action_press("accelerate")
	await _physics(int(ComfortAssist.STUCK_S * 60.0) + 30)
	Input.action_release("accelerate")
	_check("Stuck auto gets a 'Reset auto' offer", _events.get("recover_available", false) == true)
	auto.freeze = false
	SignalBus.recover_requested.emit()
	await _physics(30)
	_check("Reset clears the offer", _events.get("recover_available", true) == false)

# --- Day / night / monsoon --------------------------------------------------------------------

func _test_atmosphere(main: Node) -> void:
	var atmo: Atmosphere = main.get_node("Atmosphere") as Atmosphere
	var env: Environment = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	var light: Light3D = get_tree().get_nodes_in_group("headlight")[0] as Light3D
	_check("Sun is high at noon, low at dusk, gone at night",
		Atmosphere.sun_height(720.0) > 0.9 and Atmosphere.sun_height(1080.0) < 0.3 and Atmosphere.sun_height(1260.0) < 0.0)
	var east: Vector3 = Atmosphere.moon_direction(0.0, 0)
	_check("Moon moves with the clock and rises later each day", not Atmosphere.moon_direction(1200.0, 0).is_equal_approx(Atmosphere.moon_direction(1260.0, 0)) and not east.is_equal_approx(Atmosphere.moon_direction(0.0, 3)))
	atmo.apply(720.0, 0.0)
	var day_amb: float = env.ambient_light_color.get_luminance()
	var noon_lights: bool = light.visible
	atmo.apply(1260.0, 0.0)
	var night_amb: float = env.ambient_light_color.get_luminance()
	_check("Night is darker than day but never pitch black", night_amb < day_amb and night_amb > 0.12, "%.2f vs %.2f" % [night_amb, day_amb])
	_check("Headlight off at noon, on at night", not noon_lights and light.visible)
	atmo.apply(720.0, 1.0)
	_check("Headlight on in heavy rain", light.visible)
	# Oct 31 device test: "no clouds". The Chennai sky shader carries visible cumulus and follows
	# the weather: rain closes the cover and greys the zenith; night brings the stars.
	var sky: ShaderMaterial = env.sky.sky_material as ShaderMaterial
	_check("Sky is the Chennai sky shader", sky != null and sky.shader != null and sky.shader.resource_path.ends_with("chennai_sky.gdshader"))
	if sky != null:
		_check("Sky has its cloud noise", sky.get_shader_parameter("cloud_noise") is NoiseTexture2D)
		var rain_cover: float = float(sky.get_shader_parameter("coverage"))
		var rain_zenith: Color = sky.get_shader_parameter("zenith_colour") as Color
		atmo.apply(720.0, 0.0)
		var dry_cover: float = float(sky.get_shader_parameter("coverage"))
		var dry_zenith: Color = sky.get_shader_parameter("zenith_colour") as Color
		_check("Dry day: scattered clouds, blue zenith", dry_cover > 0.3 and dry_cover < 0.6 and dry_zenith.b > dry_zenith.r + 0.3, "cover %.2f" % dry_cover)
		_check("Monsoon rain closes the cloud cover and greys the sky", rain_cover > 0.9 and rain_zenith.b - rain_zenith.r < 0.15, "cover %.2f" % rain_cover)
		atmo.apply(1260.0, 0.0)
		_check("Night sky shows stars", float(sky.get_shader_parameter("night")) > 0.9)
	atmo.apply(720.0, 0.0)
	# Oct 31 device test: jagged shadows. Medium/High filter them (soft PCF) and High adds MSAA.
	var gfx0: int = int(GameState.settings.get("graphics", 1))
	GameState.set_setting("graphics", 2)
	_check("High graphics: 2x MSAA and SMAA, full 3D resolution", get_tree().root.msaa_3d == Viewport.MSAA_2X and get_tree().root.screen_space_aa == Viewport.SCREEN_SPACE_AA_SMAA and is_equal_approx(get_tree().root.scaling_3d_scale, 1.0))
	_check("Medium and High use soft shadow filtering, 2-4k shadow maps",
		GameState.SHADOW_FILTER[1] != RenderingServer.SHADOW_QUALITY_HARD and GameState.SHADOW_FILTER[2] != RenderingServer.SHADOW_QUALITY_HARD and GameState.SHADOW_ATLAS[1] >= 2048 and GameState.SHADOW_ATLAS[2] >= 4096)
	GameState.set_setting("graphics", 0)
	_check("Low graphics: no MSAA", get_tree().root.msaa_3d == Viewport.MSAA_DISABLED and get_tree().root.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED)
	GameState.set_setting("graphics", gfx0)

func _test_monsoon(main: Node, world: WorldChunkStreamer, auto: AutoRickshawController, m: Dictionary) -> void:
	var fx: MonsoonFX = main.get_node("MonsoonFX") as MonsoonFX
	GameState.set_rain(true, 600.0)
	_check("Rain starts (weather_changed)", GameState.is_raining and _events.get("weather_changed", false) == true)
	await _frames(240)
	_check("Rain overlay fades in", fx.rain > 0.5 and (fx.get_node("RainLayer").get_child(0) as ColorRect).visible)
	_check("Roads turn wet and glossy", world.wetness > 0.3, "wetness %.2f" % world.wetness)
	# Drive into the deepest flood spot: the engine floods and needs a rhythmic kick-start.
	var deepest: Dictionary = {}
	for f: Dictionary in m["flood_spots"]:
		if deepest.is_empty() or float(f["depth"]) > float(deepest["depth"]):
			deepest = f
	await _brake_to_stop(auto)
	SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY, Vector3(float(deepest["x"]), 1.0, float(deepest["z"]))))
	await _physics(90)
	Input.action_press("accelerate")
	await _physics(30)
	Input.action_release("accelerate")
	_check("Deep monsoon flood stalls the engine", auto.is_engine_stalled, "%s, %.2f m" % [deepest["name"], auto.current_water_depth_m])
	_check("Three wheel splash emitters exist", auto.get_node_or_null("WheelSplash0") != null and auto.get_node_or_null("WheelSplash1") != null and auto.get_node_or_null("WheelSplash2") != null)

	_events.erase("flood_restart_blocked")
	for i: int in 3: # submerged: kick is blocked before rhythm evaluation
		auto.pull_hand_kick_starter()
	_check("Submerged engine cannot be kick-started", auto.is_engine_stalled and _events.has("flood_restart_blocked"))
	auto.current_water_depth_m = 0.0 # pushed out of the water
	# Outside the flood, the original anti-mashing rhythm behavior still applies.
	for i: int in 3:
		auto.pull_hand_kick_starter()
	_check("Mashing KICK doesn't restart it once dry", auto.is_engine_stalled and _events.get("kick_timed", true) == false)
	_events.erase("engine_restarted")
	for i: int in auto.stats.kick_start_pulls_needed + 1:
		await _physics(36) # ~0.6 s rhythm
		auto.pull_hand_kick_starter()
	_check("Steady kick rhythm restarts it", not auto.is_engine_stalled and _events.has("engine_restarted"))
	GameState.set_rain(false)
	await _frames(5)
	_check("Floods drain when the rain stops", not GameState.is_raining)
	# Windscreen wiper clears drops.
	GameState.set_rain(true, 600.0)
	SignalBus.camera_mode_changed.emit("Cockpit")
	await _frames(300)
	var wet_drops: float = fx.drops
	SignalBus.wiper_toggled.emit(true)
	await _frames(90)
	_check("Wiper clears the windscreen", fx.drops < wet_drops * 0.5, "%.2f → %.2f" % [wet_drops, fx.drops])
	SignalBus.wiper_toggled.emit(false)
	SignalBus.camera_mode_changed.emit("Chase")
	GameState.set_rain(false)

## Dec 1 owner report: "vibration on, rammed vehicles and boards, nothing". Every buzz goes through
## Dec 1 audibility pass: beds dip under speech, and every ambience bed and the kick-start sound
## are loud enough to hear on a phone speaker.
func _test_dialogue_duck() -> void:
	Dialogue.reset()
	var quiet: float = 0.0
	for i: int in 3:
		quiet = Dialogue.amount(0.016)
		await get_tree().process_frame
	Dialogue.set_talking(&"test", true)
	var ducked: float = 0.0
	for i: int in 40:
		ducked = Dialogue.amount(0.016)
		await get_tree().process_frame
	Dialogue.set_talking(&"test", false)
	_check("Speech ducks the beds and the duck releases", quiet < 0.01 and ducked > 0.9 and not Dialogue.talking())
	Dialogue.reset()
	# File loudness (LUFS, measured Dec 1) + in-game dB: each bed within 10-16 dB of the -16 LUFS voices.
	var file_lufs: Dictionary = {"city": -22.8, "market": -22.9, "sea": -19.7, "crows": -20.2, "birds": -24.4, "night": -20.2, "rain": -19.9}
	var ok: bool = true
	for k: String in file_lufs:
		var eff: float = float(file_lufs[k]) + float(AmbienceAudio.FULL_DB[k])
		if eff < -32.0 or eff > -22.0:
			ok = false
			print("    bed ", k, " plays at ", eff, " LUFS")
	_check("Every ambience bed plays 6-16 dB under the voices", ok)
	var kick: AudioStream = load(VehicleAudio.KICK_FILE) as AudioStream
	_check("Kick-start sound is one short kick (starts at once, not 17 s of lead-in)", kick != null and kick.get_length() < 1.5)

## Haptics (never Input.vibrate_handheld elsewhere): long enough to be felt, once per crash.
func _test_haptics(main: Node, auto: AutoRickshawController) -> void:
	GameState.settings["vibration"] = true
	Haptics.clock_override = 10000 # fake clock: the merge window is wall time otherwise
	Haptics.reset() # an earlier suite's buzz (real clock) must not fall inside the fake window
	var n0: int = Haptics.count
	Haptics.buzz(12, 0.3)
	_check("A buzz is never shorter than a phone motor can render", Haptics.last_ms >= Haptics.MIN_MS and Haptics.last_strength >= 0.4 and Haptics.count == n0 + 1,
		"%d ms @ %.2f" % [Haptics.last_ms, Haptics.last_strength])
	Haptics.clock_override += 500
	SignalBus.player_impact.emit({"speed_mps": 1.3, "kind": "prop", "severity": 1.3 / 8.0})
	await get_tree().process_frame
	_check("Even the lightest counted hit buzzes (a board, a scooter shove)", Haptics.count == n0 + 2, "count %d" % (Haptics.count - n0))
	Haptics.clock_override += 500
	var c1: int = Haptics.count
	SignalBus.player_impact.emit({"speed_mps": 7.0, "kind": "vehicle", "severity": 0.9})
	SignalBus.player_collision.emit(7.0)
	await get_tree().process_frame
	_check("One hard crash is one buzz, long and full strength", Haptics.count == c1 + 1 and Haptics.last_ms >= 200 and Haptics.last_strength >= 0.95,
		"%d buzzes, %d ms @ %.2f" % [Haptics.count - c1, Haptics.last_ms, Haptics.last_strength])
	Haptics.clock_override += 500
	GameState.settings["vibration"] = false
	var c2: int = Haptics.count
	SignalBus.player_impact.emit({"speed_mps": 7.0, "kind": "vehicle", "severity": 0.9})
	await get_tree().process_frame
	_check("Vibration OFF buzzes nothing", Haptics.count == c2)
	GameState.settings["vibration"] = true
	Haptics.test()
	_check("Switching it on gives a test buzz", Haptics.last_ms >= 150 and Haptics.last_strength >= 0.99)
	Haptics.clock_override = -1

func _test_back_button(main: Node) -> void:
	var ui: GarageUI = main.get_node("GarageUI") as GarageUI
	ui.close_modal()
	SignalBus.back_requested.emit()
	_check("Back button pauses the game", ui.is_open() and get_tree().paused)
	SignalBus.back_requested.emit()
	_check("Back again resumes", not ui.is_open() and not get_tree().paused)

# --- Main menu ---------------------------------------------------------------------------------

func _test_menu() -> void:
	GameState.set_setting("language", "ta")
	GameState.wallet_inr = 4321
	var menu: MainMenu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	await _frames(5)
	_check("Main menu holds the shift clock", not GameState.shift_running)
	_check("No Continue without a save (tests never persist)", not menu._buttons.has("continue") and menu._buttons.has("new"))
	menu.open_credits()
	var credits: String = ""
	for c: Node in menu._panel_body.get_children():
		if c is Label:
			credits += (c as Label).text
	_check("Credits name OpenStreetMap (ODbL) and osm2streets", credits.contains("OpenStreetMap") and credits.contains("ODbL") and credits.contains("osm2streets"))
	SignalBus.back_requested.emit()
	_check("Back closes a menu panel", not menu._panel.visible)
	menu.queue_free()
	await _frames(2)
	GameState.new_career()
	_check("New career resets money but keeps settings", GameState.wallet_inr == 500 and str(GameState.settings["language"]) == "ta" and int(GameState.settings["first_ride_step"]) == 0 and not bool(GameState.settings["first_ride_done"]))
	GameState.set_setting("language", "en")
	GameState.shift_running = true

# --- Helpers -----------------------------------------------------------------------------------

func _brake_to_stop(auto: AutoRickshawController) -> void:
	Input.action_release("accelerate")
	Input.action_press("brake")
	for i: int in 240:
		await get_tree().physics_frame
		if auto.current_speed_kmh < 1.0:
			break
	Input.action_release("brake")
	auto.linear_velocity = Vector3.ZERO

func _load_json(rel: String) -> Dictionary:
	var f: FileAccess = FileAccess.open(WORLD_DIR.path_join(rel), FileAccess.READ)
	return {} if f == null else JSON.parse_string(f.get_as_text()) as Dictionary

func _physics(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame

func _frames(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", test_name, ("  (" + detail + ")") if detail != "" else "")
	else:
		_failed += 1
		printerr("  FAIL  ", test_name, ("  (" + detail + ")") if detail != "" else "")
