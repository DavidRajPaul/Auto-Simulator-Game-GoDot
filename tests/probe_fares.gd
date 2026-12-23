extends Node
## Dev probe: what an average ride pays (2,000 rides from random spots, day, comfort 0.8, on time).
## Run: godot --headless --path . --fixed-fps 60 res://tests/probe_fares.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 60:
		await get_tree().physics_frame
	var s: SavariManager = city.get_node("SavariManager") as SavariManager
	s.set_physics_process(false)
	GameState.is_raining = false
	GameState.shift_minute = 700.0
	s.rng.seed = 11
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var first: float = 0.0
	var skilled: float = 0.0
	var km: float = 0.0
	var secs: float = 0.0
	var n: int = 0
	while n < 2000:
		s._player_pos = s.graph.nodes[rng.randi() % s.graph.nodes.size()]
		var a: PassengerArchetype = s.pick_archetype(s.zone_at(s._player_pos))
		var d: Dictionary = s._choose_destination(a)
		var r: Dictionary = s.graph.find_route(s._player_pos, d["pos"])
		if not bool(r.get("ok", false)):
			continue
		n += 1
		var k: float = float(r["length"]) / 1000.0
		var meter: int = FareCalculator.meter_fare(k, a.surge_multiplier)
		var clues: PackedStringArray = s._read_rider(a)
		var limit: int = FareCalculator.rider_limit(meter, a, clues, 0.0, 0.5, 4.5, 0, rng.randf_range(-0.06, 0.06))
		km += k
		secs += k * 1000.0 / 7.0
		first += float(FareCalculator.settle(FareCalculator.opening_offer(meter, a, clues), a, 0.8, true, 0, 0.0, meter)["total"])
		skilled += float(FareCalculator.settle(limit, a, 0.8, true, 0, 0.0, meter)["total"])
	print("RIDES n=%d avg %.2f km  accept first offer Rs %.1f  best bargain Rs %.0f  Rs/min %.1f" % [n, km / n, first / n, skilled / n, first / (secs / 60.0)])
	get_tree().quit()
