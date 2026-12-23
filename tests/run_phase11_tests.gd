extends Node
## Phase 11 (Plan Phase 2 — first-ride tutorial): a headless bot plays Murugan Anna's guided
## ride end to end through Input actions, then checks skip, replay, resume after reload, the
## scripted world (no ads, no fuel burn, thin traffic, crash floor) and the save migration.
## Run: godot --headless --path . --fixed-fps 60 res://tests/run_phase11_tests.tscn

const CITY: String = "res://scenes/main_chennai.tscn"
const SCRIPT_PATH: String = "res://data/tutorial/first_ride.tres"
const VALID_COMPLETE_ON: Array[String] = ["engine_restarted", "speed", "stop_marker", "signalled_turn", "horn",
	"haggle_started", "haggle_accepted", "near_destination", "ride_completed", "timer"]

var _passed: int = 0
var _failed: int = 0
var _completed: Array[String] = []
var _finished: Array[bool] = []
var _hints: int = 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Phase 11 tests (first-ride tutorial) ===")
	_test_data()
	_test_save_migration()
	GameState.reset_profile()
	SignalBus.tutorial_step_completed.connect(func(id: String, _s: float) -> void: _completed.append(id))
	SignalBus.tutorial_finished.connect(func(skipped: bool) -> void: _finished.append(skipped))
	SignalBus.tutorial_hint.connect(func(_t: String) -> void: _hints += 1)
	var city: Node = (load(CITY) as PackedScene).instantiate()
	add_child(city)
	await _physics(90)
	var dir: TutorialDirector = city.get_node("TutorialDirector") as TutorialDirector
	_check("Director never auto-starts in test runs", not dir.is_running())
	await _test_offer(dir)
	await _test_full_ride(city, dir)
	await _test_tips(dir)
	await _test_replay_and_skip(dir)
	await _test_resume(dir)
	city.queue_free()
	await _physics(2)
	GameState.tutorial_active = false
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

# --- Data ------------------------------------------------------------------------------------------

func _test_data() -> void:
	var data: TutorialScript = load(SCRIPT_PATH) as TutorialScript
	_check("first_ride.tres loads as TutorialScript", data != null)
	if data == null:
		return
	var ids: Array[String] = []
	for st: TutorialStep in data.steps:
		ids.append(st.id)
	_check("Four short steps: drive, pick up, bargain, drop off", ids == ["pull_out", "pick_up", "haggle", "drop_off"], str(ids))
	for k: String in ["TUT_LABEL", "TUT_OFFER_TITLE", "TUT_OFFER_BODY", "TUT_OFFER_YES", "TUT_OFFER_NO", "TIP_HORN", "TIP_INDICATOR", "TIP_COMFORT"]:
		for loc: String in ["en", "ta"]:
			TranslationServer.set_locale(loc)
			_check("%s has %s text" % [k, loc], tr(k) != k)
	var bad_on: Array[String] = []
	var missing: Array[String] = []
	TranslationServer.set_locale("en")
	for s: TutorialStep in data.steps:
		if not VALID_COMPLETE_ON.has(s.complete_on):
			bad_on.append(s.id)
		for k: String in [s.line_key, s.hint_key]:
			if k != "" and tr(k) == k:
				missing.append(k)
	_check("Every step completes on a known condition", bad_on.is_empty(), str(bad_on))
	TranslationServer.set_locale("ta")
	for s: TutorialStep in data.steps:
		if tr(s.line_key) == s.line_key:
			missing.append("ta:" + s.line_key)
	TranslationServer.set_locale("en")
	_check("Every line and nudge has English and Tamil text", missing.is_empty(), str(missing))
	_check("Ride steps resume at the pick-up", data.steps[2].resume_to == 1 and data.steps[3].resume_to == 1)

func _test_save_migration() -> void:
	GameState.reset_profile()
	GameState.from_dict({"rides": 4, "settings": {"tutorial_step": 5, "language": "en"}})
	_check("Old save with rides skips the tutorial", bool(GameState.settings["first_ride_done"]) and not GameState.settings.has("tutorial_step"))
	GameState.from_dict({"rides": 0, "settings": {"language": "en"}})
	_check("Old save with no rides gets the tutorial", not bool(GameState.settings["first_ride_done"]))
	GameState.settings["first_ride_step"] = 2
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict())) as Dictionary
	GameState.settings["first_ride_step"] = 0
	GameState.from_dict(d)
	_check("Tutorial step survives save/load", int(GameState.settings["first_ride_step"]) == 2)
	GameState.new_career()
	_check("New career queues the tutorial again", not bool(GameState.settings["first_ride_done"]) and int(GameState.settings["first_ride_step"]) == 0)

# --- "New to driving an auto?" ------------------------------------------------------------------

func _test_offer(dir: TutorialDirector) -> void:
	var modals: Array[bool] = []
	var on_modal: Callable = func(open: bool) -> void: modals.append(open)
	SignalBus.ui_modal_changed.connect(on_modal)
	GameState.settings["first_ride_step"] = 0
	GameState.settings["first_ride_done"] = false
	dir._pending_start = -1 # what _ready does for a new driver
	await _physics(3)
	_check("First launch asks before teaching", dir.offer != null and not dir.is_running())
	_check("The game waits for the answer", get_tree().paused and modals == [true])
	SignalBus.back_requested.emit()
	var garage: GarageUI = dir.get_parent().get_node("GarageUI") as GarageUI
	_check("Back does not open Pause under the card", not garage.is_open() and get_tree().paused)
	dir.offer.no_button.pressed.emit()
	await _physics(3)
	_check("Skip starts free driving at once", dir.offer == null and not dir.is_running() and not get_tree().paused and modals == [true, false] and bool(GameState.settings["first_ride_done"]) and _finished == [true])
	GameState.settings["first_ride_done"] = false
	dir._pending_start = -1
	await _physics(3)
	dir.offer.yes_button.pressed.emit()
	await _physics(3)
	_check("Teach me starts step 1", dir.offer == null and dir.current_step_id() == "pull_out" and not get_tree().paused)
	dir.skip()
	await _physics(2)
	SignalBus.ui_modal_changed.disconnect(on_modal)
	_finished.clear()
	_completed.clear()

# --- One-time tips ------------------------------------------------------------------------------

func _test_tips(dir: TutorialDirector) -> void:
	var tips: DrivingTips = dir.get_node("DrivingTips") as DrivingTips
	var said: Array[String] = []
	var on_hint: Callable = func(t: String, _s: float) -> void: said.append(t)
	SignalBus.hint_requested.connect(on_hint)
	SignalBus.traffic_bumped.emit(null, 1.0)
	_check("Tips are off in test runs unless asked for", said.is_empty())
	tips.enabled = true
	GameState.tutorial_active = true
	SignalBus.traffic_bumped.emit(null, 1.0)
	_check("No tips during the tutorial", said.is_empty())
	GameState.tutorial_active = false
	SignalBus.traffic_bumped.emit(null, 1.0)
	SignalBus.traffic_bumped.emit(null, 1.0)
	_check("First traffic bump teaches the horn, once", said == [tr("TIP_HORN")], str(said))
	tips._wait_s = 0.0
	SignalBus.ride_updated.emit({"comfort": 0.5, "remaining_m": 900.0, "time_left_s": 60.0, "destination": "x", "fare": 50, "near_misses": 0, "archetype": "x"})
	_check("An uncomfortable rider teaches smooth driving", said.back() == tr("TIP_COMFORT") and said.size() == 2, str(said))
	tips._wait_s = 0.0
	var gps: GpsRoute = GpsRoute.new()
	gps.length = 500.0
	gps.maneuvers = [{"s": 200.0, "turn": GpsRoute.Turn.LEFT, "road": "", "road_ta": ""}]
	tips._gps = gps
	var info: Dictionary = {"comfort": 1.0, "remaining_m": 450.0, "time_left_s": 60.0, "destination": "x", "fare": 50, "near_misses": 0, "archetype": "x"}
	SignalBus.ride_updated.emit(info)
	_check("No indicator tip far from the turn", said.size() == 2)
	info["remaining_m"] = 350.0
	SignalBus.ride_updated.emit(info)
	_check("A turn 50 m ahead teaches the indicator", said.back() == tr("TIP_INDICATOR") and said.size() == 3, str(said))
	tips.enabled = false
	tips._gps = null
	SignalBus.hint_requested.disconnect(on_hint)

# --- The bot plays the whole ride --------------------------------------------------------------

func _test_full_ride(city: Node, dir: TutorialDirector) -> void:
	var auto: AutoRickshawController = city.get_node("AutoRickshaw") as AutoRickshawController
	var savari: SavariManager = city.get_node("SavariManager") as SavariManager
	var traffic: ChennaiTrafficManager = city.get_node("ChennaiTrafficManager") as ChennaiTrafficManager
	var hud: TouchHUD = city.get_node("TouchHUD") as TouchHUD
	var overlay: TutorialOverlay = city.get_node("TutorialOverlay") as TutorialOverlay
	var wallet0: int = GameState.wallet_inr
	dir.start(0)
	await _physics(4)
	_check("Tutorial starts at driving, engine already running", dir.is_running() and dir.current_step_id() == "pull_out" and GameState.tutorial_active and not auto.is_engine_stalled)
	_check("Mentor card shows the line", overlay.card.visible and overlay.line_label.text.contains("ACCEL"), overlay.line_label.text)
	_check("The strip says it is a tutorial and how long it is", overlay.step_label.text == "%s 1 / 4" % tr("TUT_LABEL"), overlay.step_label.text)
	_check("Spotlight is on ACCEL and says HOLD", overlay.is_spotlight_on() and overlay._chip.text == tr("TUT_HOLD"), overlay._chip.text)
	# Coach mode (Oct 31 playtest: "I barely could see the game because of the overlay").
	var vp: Vector2 = overlay.get_viewport().get_visible_rect().size
	_check("No screen dimming: the overlay covers < 15 % of the screen", overlay.covered_fraction() < 0.15, "%.1f %%" % (overlay.covered_fraction() * 100.0))
	var road_band: Rect2 = Rect2(vp.x * 0.35, vp.y * 0.12, vp.x * 0.3, vp.y * 0.6) # road + vanishing point
	_check("Coach strip and bubble stay off the road ahead", not overlay.card.get_rect().intersects(road_band) and not overlay.bubble.get_rect().intersects(road_band),
		"vp %s band %s strip %s bubble %s" % [vp, road_band, overlay.card.get_rect(), overlay.bubble.get_rect()])
	_check("Coach strip shows the short task", overlay.task_label.text == tr("TUT_PULL_OUT_TASK"), overlay.task_label.text)
	_check("Tutorial teaches in daylight (clock >= 7:00)", GameState.shift_minute >= TutorialDirector.TUTORIAL_MIN_MINUTE, "%.0f" % GameState.shift_minute)
	_check("The big status ribbon is suppressed during the tutorial", not hud._banner.visible and not hud._status_label.visible)
	_check("Skip is on the strip, big enough to hit", overlay.skip_button.visible and overlay.skip_button.size.x >= 100.0 and overlay.skip_button.size.y >= 48.0, str(overlay.skip_button.size))
	AdMonetizationManager.debug_advance(2000.0) # well past the first-session grace
	_check("No interstitial can fire during the tutorial", AdMonetizationManager.interstitial_block_reason("after_fare_summary") == "tutorial"
		and not AdMonetizationManager.maybe_show_interstitial("after_fare_summary"))
	traffic._update_density()
	_check("Traffic is thinned while it runs", traffic.target_active <= dir.data.max_traffic, "%d" % traffic.target_active)
	_check("No random riders while it runs", savari.hails.is_empty(), "%d hails" % savari.hails.size())

	# 1. Pull out to 15 km/h. No LPG burnt on the way.
	var fuel0: float = auto.fuel_level
	Input.action_press("accelerate")
	var frames: int = 0
	while dir.current_step_id() == "pull_out" and frames < 600:
		await _physics(1)
		frames += 1
	Input.action_release("accelerate")
	_check("Reaching 15 km/h advances to the pick-up", dir.current_step_id() == "pick_up", "%s after %d frames" % [dir.current_step_id(), frames])
	_check("No fuel burn during the tutorial", is_equal_approx(auto.fuel_level, fuel0), "%.3f -> %.3f" % [fuel0, auto.fuel_level])

	# 2. Pick-up: one scripted rider, waiting on the kerb.
	await _physics(3)
	var hail: Dictionary = {}
	for h: Dictionary in savari.hails:
		if bool(h.get("scripted", false)):
			hail = h
	_check("A scripted IT commuter waits ahead (and only her)", not hail.is_empty() and savari.hails.size() == 1
		and (hail["archetype"] as PassengerArchetype).id == "it_commuter")
	if hail.is_empty():
		return
	await _park(_road_side_of(hail["pos"] as Vector3), -auto.global_transform.basis.z)
	_check("Stopping beside her opens the haggle", dir.current_step_id() == "haggle" and savari.state == SavariManager.State.HAGGLING, dir.current_step_id())

	# 3. Bargain: a real choice of two, both of which she accepts, with no clock on a new player.
	await _physics(330) # longer than a normal 5 s haggle
	_check("Scripted haggle does not time out after 5 s", savari.state == SavariManager.State.HAGGLING)
	var phud: PassengerHUD = city.get_node("PassengerHUD") as PassengerHUD
	_check("Two prices to choose from: her offer and the meter", phud._haggle_buttons[0].visible and phud._haggle_buttons[1].visible and not phud._haggle_buttons[2].visible
		and savari._haggle_offer < savari._haggle_meter and savari._haggle_asks == [savari._haggle_meter], "%d / %s" % [savari._haggle_offer, savari._haggle_asks])
	_check("The explanation is on the card, not over the rider's words", phud._haggle_coach.visible and not overlay.is_bubble_open())
	_check("The price buttons are not stretched", phud._haggle_buttons[0].size.y <= 100.0 and phud._haggle_buttons[1].size.y <= 100.0, "%.0f / %.0f px" % [phud._haggle_buttons[0].size.y, phud._haggle_buttons[1].size.y])
	SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ASK_LOW)
	await _physics(2)
	var trip: float = float(savari.route.get("length", 0.0))
	_check("Asking for the meter is accepted; the GPS ride starts", dir.current_step_id() == "drop_off" and savari.state == SavariManager.State.RIDING and savari.agreed_fare == savari._haggle_meter, dir.current_step_id())
	_check("The scripted trip is a short Mylapore ride", trip > 300.0 and trip < 1200.0, "%.0f m" % trip)
	_check("No control is marked TAP while following the route", not overlay.is_spotlight_on())

	# 4. Drive to the drop-off and stop inside the ring: the tutorial ends there.
	var dest: Vector3 = savari.destination["pos"]
	await _park(dest, -auto.global_transform.basis.z)
	await _physics(5)
	_check("Dropping her off ends the tutorial", not dir.is_running() and _finished.size() == 1 and not _finished[0], str(_finished))
	_check("First savari bonus is paid once", GameState.rewards.granted_ids.has("first_savari") and GameState.wallet_inr >= wallet0 + 100,
		"wallet %d -> %d" % [wallet0, GameState.wallet_inr])
	_check("World is back to normal", not GameState.tutorial_active and bool(GameState.settings["first_ride_done"]))
	_check("Analytics saw all 4 steps in order", _completed == ["pull_out", "pick_up", "haggle", "drop_off"], str(_completed))
	_check("Spotlight cleared at the end", not overlay.is_spotlight_on())
	await _physics(480)
	_check("Random riders come back after the tutorial", savari.hails.size() > 0, "%d hails" % savari.hails.size())

	# Crash floor (checked here so the auto is idle).
	GameState.tutorial_active = true
	GameState.tutorial_min_condition = 80.0
	GameState.condition = 100.0
	for i: int in 6:
		SignalBus.player_collision.emit(14.0)
	_check("Crashes during the tutorial never wear the auto below 80 %", GameState.condition >= 80.0, "%.1f" % GameState.condition)
	GameState.tutorial_active = false
	GameState.tutorial_min_condition = 0.0

func _test_replay_and_skip(dir: TutorialDirector) -> void:
	var wallet0: int = GameState.wallet_inr
	SignalBus.tutorial_replay_requested.emit()
	await _physics(3)
	_check("Replay from Settings restarts at step 1", dir.is_running() and dir.current_step_id() == "pull_out" and dir.offer == null)
	SignalBus.tutorial_skip_requested.emit()
	await _physics(2)
	_check("Skip from the pause menu ends it", not dir.is_running() and _finished.back() == true and not GameState.tutorial_active)
	_check("Skipping marks it done (no replay next launch)", bool(GameState.settings["first_ride_done"]))
	_check("Replaying never pays the bonus twice", GameState.wallet_inr == wallet0)

func _test_resume(dir: TutorialDirector) -> void:
	_check("Mid-ride save resumes at the pick-up", dir.resume_index(2) == 1 and dir.resume_index(3) == 1)
	_check("Early steps resume where they were", dir.resume_index(1) == 1 and dir.resume_index(0) == 0)
	_check("A step saved by the old ten-step tutorial still resumes", dir.resume_index(9) == 1 and dir.resume_index(7) == 1)
	GameState.settings["first_ride_step"] = 1
	GameState.settings["first_ride_done"] = false
	dir.start(-1)
	await _physics(3)
	_check("Reload resumes at the saved step without asking again", dir.is_running() and dir.current_step_id() == "pick_up" and dir.offer == null, dir.current_step_id())
	dir.skip()
	await _physics(2)

# --- Helpers ---------------------------------------------------------------------------------------

## Put the auto, stopped, at `pos` facing `fwd`, and let it settle on its wheels.
func _park(pos: Vector3, fwd: Vector3) -> void:
	var f: Vector3 = Vector3(fwd.x, 0.0, fwd.z).normalized()
	var g: RoadGraph = SignalBus.current_road_graph
	var y: float = pos.y
	if g != null:
		var cp: Dictionary = g.closest_point(pos)
		if int(cp["edge"]) >= 0:
			y = g.sample(int(cp["edge"]), float(cp["s"]), 1)[0].y
	SignalBus.teleport_requested.emit(Transform3D(Basis.looking_at(f, Vector3.UP), Vector3(pos.x, y + 0.8, pos.z)))
	await _physics(80)

## A point on the carriageway next to a kerb-side rider (inside the pick-up radius).
func _road_side_of(hail_pos: Vector3) -> Vector3:
	var g: RoadGraph = SignalBus.current_road_graph
	var cp: Dictionary = g.closest_point(hail_pos)
	var centre: Vector3 = g.sample(int(cp["edge"]), float(cp["s"]), 1)[0]
	var to_c: Vector3 = Vector3(centre.x - hail_pos.x, 0.0, centre.z - hail_pos.z)
	return hail_pos + to_c.normalized() * minf(3.0, to_c.length())

func _tap(action: String) -> void:
	Input.action_press(action)
	await _physics(2)
	Input.action_release(action)
	await _physics(1)

func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame

func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", name)
	else:
		_failed += 1
		print("  FAIL  ", name, ("  (" + detail + ")") if detail != "" else "")
