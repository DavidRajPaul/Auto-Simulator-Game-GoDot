extends Node
## Dev probe: does RidePatience ever warn a player who does it right? Follows 150 real GPS routes
## (missed turns and rerouting included), then drives off the wrong way on purpose.
## Run: godot --headless --path . --fixed-fps 60 res://tests/probe_patience.tscn
var s: SavariManager
var g: RoadGraph

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.reset_profile()
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 60:
		await get_tree().physics_frame
	s = city.get_node("SavariManager") as SavariManager
	s.set_physics_process(false)
	(city.get_node("AutoRickshaw") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	g = s.graph
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for kind: String in ["follows the route", "misses turns, 120 m each", "starts wrong way 200 m, turns back", "never turns back"]:
		var warned: int = 0
		var worst: float = 0.0
		var first_at: Array[float] = []
		var n: int = 0
		while n < (150 if kind != "never turns back" else 60):
			var a: Vector3 = g.nodes[rng.randi() % g.nodes.size()]
			var d: Vector3 = g.nodes[rng.randi() % g.nodes.size()]
			if a.distance_to(d) < 800.0 or a.distance_to(d) > 2600.0:
				continue
			var r: Dictionary = g.find_route(a, d)
			if not bool(r.get("ok", false)):
				continue
			n += 1
			s.patience.reset()
			s._last_left_m = -1.0
			s.destination = {"name": "x", "pos": d}
			s.route = r
			s._player_pos = a
			s._last_drive_pos = a
			var driven: float = 0.0
			var top: float = 0.0
			var hit: float = -1.0
			var away: float = 200.0 if kind.begins_with("starts") else (INF if kind.begins_with("never") else 0.0)
			var miss_in: float = 300.0
			var fwd: Vector3 = Vector3.ZERO
			var steps: int = 0
			var on_route: Dictionary = {}
			var at: int = 1
			while steps < 4000 and s._player_pos.distance_to(d) > 14.0 and driven < 3000.0:
				steps += 1
				# Works along the route by index, so a route that doubles back is followed properly.
				var pts: PackedVector3Array = s.route["points"]
				if s.route != on_route:
					on_route = s.route
					at = 1
				while at < pts.size() - 1 and Vector2(pts[at].x - s._player_pos.x, pts[at].z - s._player_pos.z).length() < 2.5:
					at += 1
				var go: Vector3 = pts[at] - s._player_pos
				go.y = 0.0
				if fwd == Vector3.ZERO:
					fwd = go.normalized()
				if away > 0.0:
					fwd = (s._player_pos - d).normalized() # straight away from the destination
					fwd.y = 0.0
					away -= 2.0
				elif go.length() > 0.1:
					if kind.begins_with("misses") and miss_in <= 0.0 and fwd.dot(go.normalized()) < 0.8:
						miss_in = 420.0
					if miss_in > 300.0:
						pass # carries straight on past the turn
					else:
						fwd = go.normalized()
				miss_in -= 2.0
				s._player_pos += fwd * 2.0
				s._player_fwd = fwd
				driven += 2.0
				if steps % 10 == 0 and s._distance_to_route() > SavariManager.REROUTE_OFF_ROUTE_M:
					var r2: Dictionary = g.find_route(s._player_pos, d, fwd)
					if bool(r2.get("ok", false)):
						s.route = r2
						s._last_left_m = -1.0
				s._measure_progress(s._remaining_route_m())
				s.patience.step(0.2, 36.0)
				top = maxf(top, s.patience.anger())
				if hit < 0.0 and s.patience.level > RidePatience.Level.CALM:
					hit = driven
			worst = maxf(worst, top)
			if hit >= 0.0:
				warned += 1
				first_at.append(hit)
		first_at.sort()
		print("RIDES %s: %d of %d warned, highest anger %.2f, first warning at %s m" % [kind, warned, n, worst, ("%.0f-%.0f" % [first_at[0], first_at[-1]]) if not first_at.is_empty() else "-"])
	get_tree().quit()
