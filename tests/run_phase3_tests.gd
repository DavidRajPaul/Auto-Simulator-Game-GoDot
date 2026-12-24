extends Node
## Phase 3 verification: fares, haggling odds, GPS routing, and full rides end-to-end.
## Run:  godot --headless --path . --fixed-fps 60 res://tests/run_phase3_tests.tscn

const MAIN_SCENE: String = "res://scenes/main_chennai.tscn"
const ARCHETYPE_IDS: PackedStringArray = ["it_commuter", "tnagar_shopper", "tourist", "monsoon_rider", "college_student"]

var _passed: int = 0
var _failed: int = 0
var _events: Dictionary = {}

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Phase 3 tests ===")
	_test_archetypes()
	_test_fares()
	_test_odds()
	_test_settlement()
	_test_routing()

	var main: Node = (load(MAIN_SCENE) as PackedScene).instantiate()
	add_child(main)
	var auto: AutoRickshawController = main.get_node("AutoRickshaw") as AutoRickshawController
	var savari: SavariManager = main.get_node("SavariManager") as SavariManager
	var traffic: ChennaiTrafficManager = main.get_node("ChennaiTrafficManager") as ChennaiTrafficManager
	for sig: String in ["haggle_started", "haggle_resolved", "ride_completed", "route_updated", "near_miss", "hails_updated"]:
		var name_copy: String = sig
		SignalBus.connect(sig, func(a: Variant = null, _b: Variant = null) -> void: _events[name_copy] = a)
	await _physics(90)

	_check("Road graph published to SignalBus", SignalBus.current_road_graph != null and savari.graph != null)
	_check("Hails appear around the player", savari.hails.size() >= 1, "%d hails" % savari.hails.size())
	# Nov 27 audit: landmark / zone destinations stand up to ~110 m off the road; their drop-off
	# is the nearest kerb, so every destination can actually be finished.
	var far: Array[String] = []
	for d: Dictionary in savari.destinations:
		var drop: Vector3 = savari.drop_point_for(d)["pos"]
		var cp: Dictionary = savari.graph.closest_point(drop)
		if float(cp["dist"]) > SavariManager.DROPOFF_RADIUS_M * 0.6:
			far.append("%s %.0f m" % [d["name"], float(cp["dist"])])
	_check("Every Savari destination has a drop-off the auto can reach", far.is_empty(), ", ".join(far))
	var mm: MiniMap = main.get_node("PassengerHUD").minimap
	_check("Mini-map built its road grid", mm != null and not mm._grid.is_empty())
	await _test_haggle_timeout(savari, auto)
	_test_ride_comfort()
	await _test_passenger(savari, auto)
	_test_patience_rules()
	await _test_walk_out(savari, auto)
	await _test_full_ride(savari, auto, main)
	await _test_comfort_and_near_miss(savari, auto)
	await _test_near_miss_detector(traffic, auto)
	await _test_alert_sounds() # waits 8 s, in which the parked auto may take a new rider: last

	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

# --- Unit ---------------------------------------------------------------------

func _rider(id: String) -> PassengerArchetype:
	return load("res://data/passengers/%s.tres" % id) as PassengerArchetype

func _test_archetypes() -> void:
	var ok: bool = true
	for id: String in ARCHETYPE_IDS:
		var a: PassengerArchetype = _rider(id)
		if a == null or a.haggle_ceiling < 1.0 or a.haggle_ceiling > 1.5 or a.haggle_patience < 1 or a.haggle_open_ratio > 1.0:
			ok = false
	_check("5 archetypes load with sane bargaining values", ok)
	_check("T. Nagar shopper carries +45 kg luggage", is_equal_approx(_rider("tnagar_shopper").luggage_kg, 45.0))
	_check("Monsoon rider pays 1.5× surge", _rider("monsoon_rider").surge_multiplier >= 1.5)

func _test_fares() -> void:
	var it: PassengerArchetype = _rider("it_commuter")
	_check("Meter: 1 km (inside the 1.8 km base) = ₹50", FareCalculator.meter_fare(1.0) == 50)
	_check("Meter: 5 km = ₹130", FareCalculator.meter_fare(5.0) == 130)

func _test_odds() -> void:
	var it: PassengerArchetype = _rider("it_commuter")
	var shopper: PassengerArchetype = _rider("tnagar_shopper")
	GameState.shift_minute = 1330.0
	var late: bool = GameState.night_fare_now()
	GameState.shift_minute = 700.0
	_check("Night fare applies from 10 PM, not by day", late and not GameState.night_fare_now())
	_check("Honest meter is always within the limit", FareCalculator.rider_limit(100, shopper, PackedStringArray(["broke", "app", "bus"]), 0.0, 0.0, 1.0, 5, -0.06) == 100)
	var plain: int = FareCalculator.rider_limit(200, it, PackedStringArray())
	_check("A hurried rider pays more", FareCalculator.rider_limit(200, it, PackedStringArray(["late"])) > plain)
	_check("Rain raises the limit", FareCalculator.rider_limit(200, it, PackedStringArray(["rain"])) > plain)
	_check("A cab app lowers the limit", FareCalculator.rider_limit(200, it, PackedStringArray(["app"])) < plain)
	_check("Greed at the stand lowers the limit", FareCalculator.rider_limit(200, it, PackedStringArray(), 0.0, 0.5, 4.5, 5) < plain)
	_check("Low rating lowers the limit", FareCalculator.rider_limit(200, it, PackedStringArray(), 0.0, 0.5, 2.0) < plain)
	_check("Rush hour raises the limit", FareCalculator.rider_limit(200, it, PackedStringArray(), 0.0, 1.0) > plain)
	_check("Shoppers open below the meter", FareCalculator.opening_offer(200, shopper, PackedStringArray()) < 200)
	var asks: Array[int] = FareCalculator.next_asks(160, 200)
	_check("First ask is the meter, the second a gamble", asks[0] == 200 and asks[1] >= 250)
	_check("Ask above the offer even past the meter", FareCalculator.next_asks(220, 200)[0] == 230)
	var fair: Dictionary = FareCalculator.respond(200, 220, 160, 2)
	_check("An ask within the limit closes the deal", bool(fair["accepted"]) and int(fair["patience"]) == 2)
	var push: Dictionary = FareCalculator.respond(230, 220, 160, 2)
	_check("A small overreach costs one patience and gets a counter", not bool(push["accepted"]) and not bool(push["walked"]) and int(push["patience"]) == 1 and int(push["offer"]) > 160 and int(push["offer"]) <= 220)
	var insult: Dictionary = FareCalculator.respond(300, 220, 160, 2)
	_check("A greedy ask costs double and ends the talk", bool(insult["insulted"]) and bool(insult["walked"]))
	var limit: int = 220
	var offer: int = 160
	var patience: int = 3
	for round_no: int in 2:
		var r: Dictionary = FareCalculator.respond(limit + 10, limit, offer, patience)
		_check("Counters climb but never pass the limit (%d)" % round_no, int(r["offer"]) > offer and int(r["offer"]) <= limit)
		offer = int(r["offer"])
		patience = int(r["patience"])
	var greedy_tip: Dictionary = FareCalculator.settle(300, it, 1.0, true, 0, 0.0, 200)
	var fair_tip: Dictionary = FareCalculator.settle(200, it, 1.0, true, 0, 0.0, 200)
	_check("Overcharged riders tip half", int(greedy_tip["comfort_tip"]) == int(fair_tip["comfort_tip"]) / 2)
	_check("Fair deals in a row pay a bonus", int(FareCalculator.settle(200, it, 1.0, true, 0, 0.0, 200, 3)["streak_bonus"]) == 15)

func _test_settlement() -> void:
	var it: PassengerArchetype = _rider("it_commuter")
	var college: PassengerArchetype = _rider("college_student")
	var smooth: Dictionary = FareCalculator.settle(100, it, 1.0, true, 0)
	_check("Smooth on-time ride earns full comfort tip", int(smooth["comfort_tip"]) == it.max_tip_inr and int(smooth["total"]) == 100 + it.max_tip_inr)
	var late: Dictionary = FareCalculator.settle(100, it, 1.0, false, 0)
	_check("Late ride: no tip, a star lost", int(late["comfort_tip"]) == 0 and float(late["stars"]) < float(smooth["stars"]))
	var gethu: Dictionary = FareCalculator.settle(80, college, 0.8, true, 3)
	_check("College student pays Gap-la Gethu bonus", int(gethu["gethu_bonus"]) == 3 * (FareCalculator.NEAR_MISS_BONUS_INR + college.near_miss_tip_inr))
	_check("Other riders don't pay for near misses", int(FareCalculator.settle(80, it, 0.8, true, 3)["gethu_bonus"]) == 0)

func _test_routing() -> void:
	var g: RoadGraph = RoadGraph.from_json_file("res://data/world/road_graph.json")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var ok_count: int = 0
	var legal: bool = true
	var continuous: bool = true
	var ends_ok: bool = true
	var tries: int = 25
	for t: int in tries:
		var a: Vector3 = g.nodes[rng.randi() % g.nodes.size()]
		var b: Vector3 = g.nodes[rng.randi() % g.nodes.size()]
		var r: Dictionary = g.find_route(a, b)
		if not bool(r.get("ok", false)):
			continue
		ok_count += 1
		var steps: Array = r["steps"]
		for i: int in steps.size():
			var e: RoadGraph.Edge = g.edges[int(steps[i][0])]
			var d: int = int(steps[i][1])
			if (d > 0 and e.lanes_fwd == 0) or (d < 0 and e.lanes_back == 0):
				legal = false
			if i > 0:
				var pe: RoadGraph.Edge = g.edges[int(steps[i - 1][0])]
				var pd: int = int(steps[i - 1][1])
				var exit_node: int = pe.b if pd > 0 else pe.a
				var entry_node: int = e.a if d > 0 else e.b
				if exit_node != entry_node:
					continuous = false
		var pts: PackedVector3Array = r["points"]
		if pts.size() < 2 or pts[0].distance_to(a) > 2.0 or pts[pts.size() - 1].distance_to(b) > 2.0:
			ends_ok = false
		if float(r["length"]) + 1.0 < Vector2(a.x - b.x, a.z - b.z).length():
			ends_ok = false
	_check("GPS finds routes between random junctions", ok_count >= tries - 2, "%d/%d" % [ok_count, tries])
	_check("Routes never drive the wrong way down a one-way", legal)
	_check("Route steps connect end to end", continuous)
	_check("Route polyline starts/ends at the requested points", ends_ok)

# --- Integration ----------------------------------------------------------------

func _kerb_ahead(savari: SavariManager, auto: AutoRickshawController, ahead_m: float) -> Vector3:
	var fwd: Vector3 = -auto.global_transform.basis.z
	var p: Vector3 = auto.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * ahead_m
	return Vector3(p.x, 0.0, p.z)

func _stop(auto: AutoRickshawController) -> void:
	auto.linear_velocity = Vector3.ZERO
	auto.angular_velocity = Vector3.ZERO

## Dec 23 tester report: "accepted the ride but did not know what to do … there was no passenger".
func _test_passenger(savari: SavariManager, auto: AutoRickshawController) -> void:
	var said: Array[String] = []
	var on_hint: Callable = func(t: String, _s: float) -> void: said.append(t)
	SignalBus.hint_requested.connect(on_hint)
	var p: RidePassenger = savari.passenger
	var seen: Array[String] = []
	for id: String in ["it_commuter", "tnagar_shopper", "tourist", "monsoon_rider", "college_student"]:
		_stop(auto)
		savari.state = SavariManager.State.CRUISING
		savari._clear_unscripted_hails()
		var h: Dictionary = savari.spawn_hail_at(_kerb_ahead(savari, auto, 4.0), _rider(id))
		savari.start_haggle(h)
		if savari.state != SavariManager.State.HAGGLING:
			continue
		said.clear()
		SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ACCEPT)
		var walked: bool = p.state == RidePassenger.State.WALKING
		var started: bool = savari.state == SavariManager.State.RIDING # never waits for the passenger
		for i: int in 480:
			_stop(auto)
			await _physics(1)
			if p.is_seated():
				break
		await _physics(3)
		var model: Node3D = auto.get_node("Model") as Node3D
		var hip: Vector3 = Vector3.INF
		if p.is_seated():
			var sk: Skeleton3D = p._skeleton
			hip = (model.global_transform.affine_inverse() * sk.global_transform) * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
		if walked and started and p.is_seated() and p.body.is_visible_in_tree() and hip.distance_to(RidePassenger.SEAT_HIP) < 0.15 and is_equal_approx(p._pose.influence, 1.0):
			seen.append(id)
		if id == "it_commuter":
			_check("Once the passenger is in, the game says what to do", said.has(tr("RIDE_GUIDE_GO") % str(savari.destination["name"])), str(said))
			var ch: Node3D = p.body
			said.clear()
			savari._tick_guide(0.1, 50.0)
			savari._tick_guide(0.1, 40.0)
			_check("Near the drop-off it says how to finish, once", said == [tr("RIDE_GUIDE_STOP")], str(said))
			savari.complete_ride()
			_check("At the drop-off the passenger gets out and walks off", p.state == RidePassenger.State.GETTING_OUT and ch.get_parent() == p)
			await _physics(int(RidePassenger.LEAVE_MAX_S * 60.0) + 60)
			_check("Then goes back to the pool, ready to wait on a kerb again", p.state == RidePassenger.State.NONE and ch.get_parent() == null
				and (savari._character_pool[str(ch.get_meta("person_id"))] as Array).has(ch) and ch.position == Vector3.ZERO)
		else:
			savari.abandon_ride()
			_check("Fire: %s is gone from the seat at once" % id, p.state == RidePassenger.State.NONE and p.body == null)
	_check("Every kind of rider walks up and sits on the back seat", seen.size() == 5, str(seen))
	await _test_boarding_smooth(savari, auto)
	# Driving off before they arrive: seated at once, never left behind or dragged.
	_stop(auto)
	savari.state = SavariManager.State.CRUISING
	savari.start_haggle(savari.spawn_hail_at(_kerb_ahead(savari, auto, 6.0), _rider("it_commuter")))
	SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ACCEPT)
	auto.linear_velocity = -auto.global_transform.basis.z * 6.0
	await _physics(8)
	_check("Driving off early seats the passenger at once", p.is_seated() or p.state == RidePassenger.State.CLIMBING, str(p.state))
	savari.abandon_ride()
	_stop(auto)
	savari.state = SavariManager.State.CRUISING
	savari._clear_unscripted_hails()
	SignalBus.hint_requested.disconnect(on_hint)

## "Make sure there is no glitches": every frame of boarding and getting out, from eight sides. No
## jumps, never through the auto's body, never under the ground, and it always ends seated.
func _test_boarding_smooth(savari: SavariManager, auto: AutoRickshawController) -> void:
	var p: RidePassenger = savari.passenger
	var worst: float = 0.0
	var where: String = ""
	var worst_drop: float = 0.0
	var through: int = 0
	var seated: int = 0
	var slowest: float = 0.0
	for k: int in 8:
		_stop(auto)
		var ang: float = TAU * float(k) / 8.0
		var from: Vector3 = auto.global_position + Vector3(sin(ang), 0.0, cos(ang)) * 5.5
		var ch: Node3D = savari._take_character(["young_man", "woman_saree_green"][k % 2])
		savari.add_child(ch)
		ch.global_position = Vector3(from.x, SignalBus.surface_height(from.x, from.z, 0.0), from.z)
		p.board(ch)
		var last: Vector3 = ch.global_position
		var frames: int = 0
		while not p.is_seated() and frames < 600:
			_stop(auto)
			await get_tree().process_frame
			frames += 1
			if p.state == RidePassenger.State.WALKING:
				var at: Vector3 = auto.global_transform.affine_inverse() * ch.global_position
				if absf(at.x) < 0.7 and absf(at.z) < 1.3:
					through += 1
			var step: float = ch.global_position.distance_to(last)
			if step > worst:
				worst = step
				where = "side %d state %d y %.2f -> %.2f" % [k, p.state, last.y, ch.global_position.y]
			worst_drop = worst_drop if p.state != RidePassenger.State.WALKING else maxf(worst_drop, SignalBus.surface_height(ch.global_position.x, ch.global_position.z, 0.0) - ch.global_position.y)
			last = ch.global_position
		slowest = maxf(slowest, frames / 60.0)
		seated += 1 if p.is_seated() else 0
		p.alight()
		for i: int in 150:
			_stop(auto)
			await get_tree().process_frame
			if ch.global_position.distance_to(last) > worst:
				worst = ch.global_position.distance_to(last)
				where = "side %d getting out %d y %.2f -> %.2f" % [k, i, last.y, ch.global_position.y]
			last = ch.global_position
		p.release()
	_check("Boarding from all 8 sides ends seated, within 6 s", seated == 8 and slowest < 6.0, "%d seated, slowest %.1f s" % [seated, slowest])
	_check("No jump in any frame of getting in or out", worst < 0.12, "biggest step %.3f m, %s" % [worst, where])
	_check("Nobody walks through the auto", through == 0, "%d frames" % through)
	_check("Feet never sink into the ground (a kerb takes a stride)", worst_drop < 0.24, "%.3f m" % worst_drop)

func _test_haggle_timeout(savari: SavariManager, auto: AutoRickshawController) -> void:
	_events.clear()
	var respect_before: int = GameState.stand_respect_xp
	var wallet_before: int = GameState.wallet_inr
	_clear_hails(savari)
	savari.spawn_hail_at(_kerb_ahead(savari, auto, 3.0), _rider("tourist"))
	await _physics(10)
	_check("Stopping beside a hail opens the bargain card", _events.has("haggle_started") and savari.state == SavariManager.State.HAGGLING)
	if _events.has("haggle_started"):
		var info: Dictionary = _events["haggle_started"]
		var q: Array = info["asks"]
		_check("Offer ≤ meter ≤ asks", int(info["offer"]) <= int(info["meter"]) and int(info["meter"]) <= int(q[0]) and int(q[0]) < int(q[1]), str(q))
		_check("Haggle card names a destination", str(info["destination"]) != "", str(info["destination"]))
		# Nov 20: the rider names the place, then makes an offer, in their own voice (SavariVoice).
		var said: Array[Dictionary] = savari.voice.last_said
		_check("Rider names the place, then makes an offer", said.size() == 2 and str(said[0]["id"]).begins_with("sav_dest_")
			and str(said[1]["id"]).begins_with("sav_open_") and str(info["line"]) == "%s %s" % [said[0]["text"], said[1]["text"]],
			str(said.map(func(l: Dictionary) -> String: return str(l["id"]))))
	# The round's clock starts after the rider has spoken: wait it out with no tap.
	await _physics(int(ceil(savari._haggle_timer * 60.0)) + 30)
	_check("No answer → rider walks off", _events.has("haggle_resolved") and not bool((_events["haggle_resolved"] as Dictionary)["accepted"]))
	_check("…saying so", not savari.voice.last_said.is_empty() and str(savari.voice.last_said[0]["id"]).begins_with("sav_walk_"))
	_check("Walk-off costs Respect, not money", GameState.stand_respect_xp == respect_before + FareCalculator.RESPECT_XP_REJECTED and GameState.wallet_inr == wallet_before)
	_check("10 s cooldown after a rejection", savari.state == SavariManager.State.COOLDOWN)
	savari._state_timer = 0.0
	await _physics(2)

func _test_full_ride(savari: SavariManager, auto: AutoRickshawController, main: Node) -> void:
	_events.clear()
	_clear_hails(savari)
	var wallet_before: int = GameState.wallet_inr
	var rides_before: int = GameState.completed_savaris
	savari.spawn_hail_at(_kerb_ahead(savari, auto, 3.0), _rider("it_commuter"))
	await _physics(10)
	SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ACCEPT)
	await _physics(3)
	_check("Correct Meter accepted → ride starts", savari.state == SavariManager.State.RIDING)
	_check("Rider agrees out loud after the driver's yes", not savari.voice.last_said.is_empty() and str(savari.voice.last_said[0]["id"]).begins_with("sav_deal_"))
	_check("Passengers add mass to the auto", auto.mass > auto.stats.base_mass_kg)
	_check("GPS route published and drawn on the road", _events.has("route_updated") and (main.get_node("RouteLine") as MeshInstance3D).mesh != null)
	var dest: Vector3 = savari.destination["pos"]
	var bonus: Array[int] = [0]
	SignalBus.reward_granted.connect(func(_src: String, inr: int, _xp: int) -> void: bonus[0] += inr)
	SignalBus.driver_level_up.connect(func(_l: int, _t: String, inr: int, _u: String) -> void: bonus[0] += inr)
	# Teleport next to the destination (skips the drive) and stop.
	auto.global_transform = Transform3D(Basis.IDENTITY, dest + Vector3(0.0, 1.0, 0.0))
	_stop(auto)
	savari.comfort = 1.0 # teleporting registers as a crash; this test is about payout
	await _physics(30)
	_check("Stopping at the destination completes the ride", _events.has("ride_completed") and savari.state == SavariManager.State.PAYOUT)
	if _events.has("ride_completed"):
		var b: Dictionary = _events["ride_completed"]
		_check("Wallet credited with fare + tips", GameState.wallet_inr - bonus[0] == wallet_before + int(b["total"]) and int(b["total"]) >= int(b["fare"]), "₹%d" % int(b["total"]))
	_check("Ride counted for the stand rating", GameState.completed_savaris == rides_before + 1)
	_check("Passengers alight (mass restored)", is_equal_approx(auto.mass, auto.stats.base_mass_kg))
	savari._state_timer = 0.0
	await _physics(2)

func _test_comfort_and_near_miss(savari: SavariManager, auto: AutoRickshawController) -> void:
	_clear_hails(savari)
	savari.spawn_hail_at(_kerb_ahead(savari, auto, 3.0), _rider("tnagar_shopper"))
	await _physics(10)
	SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ACCEPT)
	await _physics(3)
	if savari.state != SavariManager.State.RIDING:
		_check("Second ride starts", false)
		return
	savari.comfort = 1.0
	savari._speed_kmh = 50.0
	for i: int in 120:
		SignalBus.vehicle_dynamics.emit(1.1, 0.0, 0.0) # hard cornering at 1.1 g, 50 km/h
	_check("Hard cornering at speed costs comfort", savari.comfort < 0.8, "comfort %.2f" % savari.comfort)
	var c: float = savari.comfort
	SignalBus.vehicle_dynamics.emit(0.0, 0.0, 2.0) # speed breaker at speed
	_check("Speed breaker jolt costs more", savari.comfort < c)
	SignalBus.near_miss.emit(0.3)
	_check("Near misses are counted on the ride", savari.near_misses == 1)
	savari.complete_ride()
	savari._state_timer = 0.0
	await _physics(2)

## RideComfort on its own (Dec 24): what costs, what doesn't, what comes back, what is said.
func _test_ride_comfort() -> void:
	var strict: PassengerArchetype = _rider("tnagar_shopper")
	var dt: float = 1.0 / 60.0
	var f: RideComfort = RideComfort.new()
	for i: int in 480: # a 0.15 s steering tap every second
		f.step(dt, 0.7 * (1.0 if (i / 60) % 2 == 0 else -1.0) if i % 60 < 9 else 0.0, 0.0, 0.0, 50.0, strict, 1.0)
	_check("Small steering taps at 50 km/h are free", f.value > 0.98, "%.3f" % f.value)
	f.reset()
	var v: float = 50.0
	while v > 0.0:
		f.step(dt, 0.0, -1.1, 0.0, v, strict, 1.0)
		v -= 1.1 * 9.8 * 3.6 * dt
	_check("One stop from 50 km/h costs almost nothing", f.value > 0.93, "%.3f" % f.value)
	f.reset()
	for i: int in 150:
		f.step(dt, 0.65, 0.0, 0.0, 22.0, strict, 1.0)
	_check("A slow corner costs almost nothing", f.value > 0.93, "%.3f" % f.value)
	f.reset()
	for i: int in 240:
		f.step(dt, 0.7, 0.0, 0.0, 55.0, strict, 1.0)
	_check("Throwing it round fast corners does cost", f.value < 0.6, "%.3f" % f.value)
	_check("The passenger says it is the turns", f.reaction() == "turn")
	_check("…and does not nag", f.reaction() == "")
	var low: float = f.value
	for i: int in 60 * 60:
		f.step(dt, 0.0, 0.0, 0.0, 40.0, strict, 1.0)
	_check("A minute of smooth driving wins most of it back, not all", f.value > low + 0.15 and f.value < 0.95 and is_equal_approx(f.value, f.cap), "%.2f -> %.2f" % [low, f.value])
	f.reset()
	f.lose("crash", 0.3)
	_check("A crash is named", f.reaction() == "crash")
	var said: String = ""
	for i: int in 60 * 40:
		f.step(dt, 0.0, 0.0, 0.0, 40.0, strict, 1.0)
		var r: String = f.reaction()
		said = r if r != "" else said
	_check("A calmed passenger says so", said == "smooth", said)
	var before: float = f.value
	for i: int in 600:
		f.step(dt, 0.0, 0.0, 0.0, 0.0, strict, 1.0)
	_check("Standing still refills nothing", is_equal_approx(f.value, before))
	for reason: String in ["BRAKE", "TURN", "CLOSE", "BUMP", "CRASH", "SMOOTH", "BEHIND"]:
		for n: int in SavariManager.REACTION_LINES:
			for loc: String in ["en", "ta"]:
				TranslationServer.set_locale(loc)
				if tr("REACT_%s_%d" % [reason, n + 1]).begins_with("REACT_"):
					_check("Line REACT_%s_%d in %s" % [reason, n + 1, loc], false)
	TranslationServer.set_locale("en")
	var it: PassengerArchetype = _rider("it_commuter")
	_check("Five stars earn a visibly better price than three", FareCalculator.rider_limit(100, it, PackedStringArray(), 0.0, 0.5, 5.0) >= FareCalculator.rider_limit(100, it, PackedStringArray(), 0.0, 0.5, 3.0) + 20)

## RidePatience on its own (Dec 24): who gets warned, who doesn't, and how it ends.
func _test_patience_rules() -> void:
	var r: PassengerArchetype = _rider("it_commuter")
	var p: RidePatience = RidePatience.new()
	for i: int in 60 * 300:
		p.step(1.0 / 60.0, 0.0)
	_check("Five minutes stuck in traffic: no warning", p.level == RidePatience.Level.CALM)
	for i: int in 100:
		p.drove(3.0, -3.0)
		p.step(0.2, 30.0)
	_check("300 m the wrong way (a lost player): still no warning", p.level == RidePatience.Level.CALM)
	for i: int in 200:
		p.drove(3.0, 3.0)
		p.step(0.2, 30.0)
	_check("Turning round wipes it out", p.stray_m == 0.0)
	var ups: Array[float] = []
	var driven: float = 0.0
	for i: int in 700:
		p.drove(2.0, -2.0)
		driven += 2.0
		if p.step(0.2, 36.0) > 0:
			ups.append(driven)
	_check("Driving on regardless: three warnings, then the police", ups.size() == 4 and p.level == RidePatience.Level.POLICE and ups[0] >= 340.0 and p.cause == "stray", str(ups))
	p.reset()
	var gaps: Array[int] = []
	for i: int in 60 * 60:
		if i % 20 == 0:
			p.crash(12.0, r)
		if p.step(1.0 / 60.0, 30.0) > 0:
			gaps.append(i)
	var ok: bool = gaps.size() == 4
	for i: int in range(1, gaps.size()):
		ok = ok and gaps[i] - gaps[i - 1] >= int(RidePatience.STEP_GAP_S * 60.0) - 2
	_check("However wild, each warning leaves time to react", ok and p.cause == "crash", str(gaps))
	p.reset()
	p.crash(3.0, r)
	_check("Small bumps never count", p.crash_anger == 0.0)
	p.crash(12.0, r)
	p.step(0.1, 30.0)
	_check("One bad crash alone is not a warning", p.level == RidePatience.Level.CALM)
	p.crash(12.0, r)
	p.step(0.1, 30.0)
	var warned: bool = p.level == RidePatience.Level.WORRIED
	var calmed: bool = false
	for i: int in 60 * 60:
		calmed = p.step(1.0 / 60.0, 35.0) < 0 or calmed
	_check("Careful driving calms them down again", warned and calmed and p.level == RidePatience.Level.CALM)
	for key: String in ["WARN_STRAY_1", "WARN_CRASH_1", "WARN_2", "WARN_3", "WARN_4", "WARN_CALM", "WARN_HINT_1", "WARN_HINT_2", "WARN_HINT_3", "WARN_HINT_4", "SCOLD_1", "SCOLD_2", "SCOLD_3", "WALK_OUT_NOTE", "FINE_REASON_COMPLAINT", "FINE_TIP_COMPLAINT"]:
		for loc: String in ["en", "ta"]:
			TranslationServer.set_locale(loc)
			if tr(key) == key:
				_check("%s has %s text" % [key, loc], false)
	TranslationServer.set_locale("en")

## Dec 24: a lower rating is heard, and the police siren is not the ambulance's.
func _test_alert_sounds() -> void:
	var sfx: UISfx = UISfx.new()
	add_child(sfx)
	await get_tree().process_frame
	var drops: Array[Vector2] = []
	var on_drop: Callable = func(a: float, b: float) -> void: drops.append(Vector2(a, b))
	SignalBus.rating_dropped.connect(on_drop)
	var stars0: float = GameState.star_rating
	var rides0: int = GameState.completed_savaris
	GameState.star_rating = 4.5
	GameState.record_ride_rating(5.0)
	GameState.star_rating = 4.5
	GameState.record_ride_rating(4.4)
	_check("A better ride, or a change too small to see, is silent", drops.is_empty(), str(drops))
	GameState.star_rating = 4.5
	GameState.record_ride_rating(2.0)
	_check("A visible drop is announced once", drops.size() == 1 and drops[0].y < drops[0].x, str(drops))
	sfx.last_played = ""
	await _physics(int(UISfx.RATING_DROP_AFTER_S * 60.0) + 20)
	_check("The rating alert plays", sfx.last_played == "rating_drop", sfx.last_played)
	SignalBus.police_called.emit()
	await _physics(30)
	_check("Calling the police brings the siren", sfx.siren.playing and (sfx.siren.stream as AudioStreamOggVorbis).loop)
	_check("It has its own sound, not the ambulance's", sfx.siren.stream != TrafficVehicleAI._siren_stream and sfx.siren.stream.get_length() < 2.1)
	await _physics(int((UISfx.SIREN_IN_S + UISfx.SIREN_HOLD_S + UISfx.SIREN_OUT_S) * 60.0) + 30)
	_check("And it fades away by itself", not sfx.siren.playing)
	SignalBus.rating_dropped.disconnect(on_drop)
	GameState.star_rating = stars0
	GameState.completed_savaris = rides0
	sfx.queue_free()

func _start_ride(savari: SavariManager, auto: AutoRickshawController, id: String) -> void:
	_stop(auto)
	savari.passenger.release()
	savari.state = SavariManager.State.CRUISING
	savari._clear_unscripted_hails()
	savari.start_haggle(savari.spawn_hail_at(_kerb_ahead(savari, auto, 4.0), _rider(id)))
	SignalBus.haggle_choice_made.emit(FareCalculator.Choice.ACCEPT)
	for i: int in 480:
		_stop(auto)
		await _physics(1)
		if savari.passenger.is_seated():
			break
	savari.set_physics_process(false) # driven by hand from here

func _test_walk_out(savari: SavariManager, auto: AutoRickshawController) -> void:
	var said: Array[String] = []
	var ended: Array[String] = []
	var fines: Array[Dictionary] = []
	var on_said: Callable = func(why: String, t: String) -> void: said.append("%s:%s" % [why, t])
	var on_end: Callable = func(t: String) -> void: ended.append(t)
	var on_fine: Callable = func(i: Dictionary) -> void: fines.append(i)
	SignalBus.passenger_reacted.connect(on_said)
	SignalBus.ride_abandoned.connect(on_end)
	SignalBus.traffic_fine_issued.connect(on_fine)
	var fines_mode: Variant = GameState.settings.get("traffic_fines", 0)
	var stars0: float = GameState.star_rating
	var due0: int = GameState.fine_due_inr
	GameState.settings["traffic_fines"] = GameState.FINES_ON

	# Worried only: a stop is just a stop.
	await _start_ride(savari, auto, "it_commuter")
	var rides: int = GameState.completed_savaris
	var money: int = GameState.wallet_inr
	savari.patience.stray_m = 360.0
	savari._speed_kmh = 30.0
	savari._tick_patience(0.1)
	savari._speed_kmh = 0.0
	for i: int in 50:
		savari._tick_patience(0.1)
	_check("Warning 1: stopping at a signal keeps the ride", savari.state == SavariManager.State.RIDING and said.size() == 1 and said[0].contains("Anna"), str(said))
	# Angry: a stop is where they get out.
	savari.patience.stray_m = 600.0
	savari._speed_kmh = 30.0
	for i: int in 100:
		savari._tick_patience(0.1)
	_check("Warning 2 asks to stop", savari.patience.level == RidePatience.Level.ANGRY and savari.state == SavariManager.State.RIDING)
	savari._speed_kmh = 0.0
	for i: int in 15:
		if savari.state == SavariManager.State.RIDING:
			savari._tick_patience(0.1)
	_check("Stopping then lets them out, with a scolding", savari.state == SavariManager.State.COOLDOWN and ended.size() == 1 and savari.passenger.state == RidePassenger.State.GETTING_OUT)
	_check("No fare, no ride counted, a lower rating, no fine", GameState.wallet_inr == money and GameState.completed_savaris == rides and GameState.star_rating < stars0 and fines.is_empty())
	var ch: Node3D = savari.passenger.body
	var from: Vector3 = ch.global_position
	for i: int in 150:
		await get_tree().process_frame
	_check("They hurry off on foot", savari.passenger.state == RidePassenger.State.LEAVING and (ch.global_position.distance_to(from) > 2.0 or savari.passenger._halted))

	# Ignored to the end: one fine, and out at the first slow moment.
	await _start_ride(savari, auto, "tnagar_shopper")
	money = GameState.wallet_inr
	savari.patience.stray_m = 1200.0
	savari._speed_kmh = 45.0
	for i: int in 600:
		savari._tick_patience(0.1)
	_check("Three ignored warnings: the police fine, once", fines.size() == 1 and str(fines[0]["reason"]) == "complaint" and savari.state == SavariManager.State.RIDING, "%d fines" % fines.size())
	_check("They stay seated while the auto is fast", savari.passenger.is_seated())
	savari._speed_kmh = 10.0
	savari._tick_patience(0.1)
	_check("They jump out when it slows down", savari.state == SavariManager.State.COOLDOWN and ended.size() == 2)

	# Fines switched off in Settings: still no fine.
	GameState.settings["traffic_fines"] = GameState.FINES_OFF
	savari.patience.level = RidePatience.Level.POLICE
	savari._report_to_police()
	_check("Settings > fines off is respected", fines.size() == 1)

	# At the destination the ride simply ends well, whatever was said on the way.
	await _start_ride(savari, auto, "it_commuter")
	savari.patience.stray_m = 600.0
	savari.patience.level = RidePatience.Level.ANGRY
	savari.destination["pos"] = savari._player_pos
	savari._speed_kmh = 0.0
	for i: int in 30:
		if savari.state == SavariManager.State.RIDING:
			savari._tick_ride(0.1)
	_check("Reaching the destination still pays", savari.state == SavariManager.State.PAYOUT)
	# Tutorial: never.
	await _start_ride(savari, auto, "it_commuter")
	GameState.tutorial_active = true
	savari.patience.stray_m = 5000.0
	savari._speed_kmh = 30.0
	for i: int in 300:
		savari._tick_patience(0.1)
	_check("Never in the tutorial", savari.patience.level == RidePatience.Level.CALM and savari.state == SavariManager.State.RIDING)
	GameState.tutorial_active = false
	savari.patience.reset()
	savari.abandon_ride()

	savari.set_physics_process(true)
	savari.state = SavariManager.State.CRUISING
	savari._clear_unscripted_hails()
	savari.passenger.release()
	GameState.settings["traffic_fines"] = fines_mode
	GameState.star_rating = stars0
	GameState.fine_due_inr = due0
	SignalBus.passenger_reacted.disconnect(on_said)
	SignalBus.ride_abandoned.disconnect(on_end)
	SignalBus.traffic_fine_issued.disconnect(on_fine)

func _test_near_miss_detector(traffic: ChennaiTrafficManager, auto: AutoRickshawController) -> void:
	_events.erase("near_miss")
	var v: TrafficVehicleAI = traffic.pool[0]
	# Only the test vehicle: random traffic passing nearby made the 1.8 m case flaky on CI.
	for other: TrafficVehicleAI in traffic.pool:
		if other != v and other.active:
			other.deactivate()
	if not v.active:
		traffic.place_vehicle(v, 0, traffic.graph.edges[0].length * 0.5, 1, 0)
	v.current_speed_mps = 10.0
	var fwd: Vector3 = -v.global_transform.basis.z
	var left: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	auto.global_transform = Transform3D(v.global_transform.basis, v.global_position + left * (v.half_width() + ChennaiTrafficManager.PLAYER_HALF_WIDTH_M + 0.35) + Vector3(0, 1.0, 0))
	auto.linear_velocity = fwd * 12.0 # 43 km/h
	traffic._near_miss_cooldown.clear()
	traffic._detect_near_misses(0.016)
	_check("Passing 0.35 m from a moving vehicle at 43 km/h = Gap-la Gethu", _events.has("near_miss"))
	_events.erase("near_miss")
	traffic._near_miss_cooldown.clear()
	auto.global_position += left * 1.5
	traffic._detect_near_misses(0.016)
	_check("Passing with 1.8 m to spare is not a near miss", not _events.has("near_miss"))
	_stop(auto)

func _clear_hails(savari: SavariManager) -> void:
	for h: Dictionary in savari.hails.duplicate():
		savari._remove_hail(h)

# --- Helpers ----------------------------------------------------------------------

func _physics(frames: int) -> void:
	for i: int in frames:
		await get_tree().physics_frame

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", test_name, ("  (" + detail + ")") if detail != "" else "")
	else:
		_failed += 1
		printerr("  FAIL  ", test_name, ("  (" + detail + ")") if detail != "" else "")
