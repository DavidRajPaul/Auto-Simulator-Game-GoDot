extends Node
## The elevated MRTS line: built, clear of buildings and roads, and its trains keep to it.

var _failed: int = 0
var _passed: int = 0

func _ready() -> void:
	_run.call_deferred()

func _check(label: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: %s %s" % [label, detail])

func _at_station(line: Viaduct, p: Vector2) -> bool:
	for st: Dictionary in line.data["stations"]:
		var at: Vector3 = line.sample(float(st["s"]))[0]
		if Vector2(at.x, at.z).distance_to(p) < float(line.data["station_len"]) * 0.5 + 6.0:
			return true
	return false

func _run() -> void:
	var line: Viaduct = Viaduct.new()
	add_child(line)
	_check("The line is loaded", line.length > 2500.0 and line.trains.size() == 2, "%.0f m" % line.length)
	_check("Three stations", (line.data["stations"] as Array).size() == 3)
	var graph: RoadGraph = RoadGraph.from_json_file("res://data/world/road_graph.json")
	var piers: Array = line.data["piers"]
	var on_road: int = 0
	for p: Array in piers:
		var at: Vector2 = Vector2(float(p[0]), float(p[1]))
		for e: int in graph.edges.size():
			var pts: PackedVector3Array = graph.edges[e].points
			var half: float = graph.edges[e].width * 0.5
			for i: int in pts.size() - 1:
				var a: Vector2 = Vector2(pts[i].x, pts[i].z)
				var b: Vector2 = Vector2(pts[i + 1].x, pts[i + 1].z)
				if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < half + 0.75:
					on_road += 1
	_check("No pier stands on a road", on_road == 0, str(on_road))
	var hit: int = 0
	var tall: int = 0
	var dir: DirAccess = DirAccess.open("res://data/world/chunks")
	for file: String in dir.get_files():
		var chunk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/chunks/" + file)) as Dictionary
		for b: Dictionary in chunk.get("blds", []):
			var flat: Array = b["p"]
			var poly: PackedVector2Array = PackedVector2Array()
			for i: int in range(0, flat.size(), 2):
				poly.append(Vector2(float(flat[i]), float(flat[i + 1])))
			if poly[0].x < -100.0 or poly[0].x > 2200.0 or poly[0].y < 300.0 or poly[0].y > 2600.0:
				continue
			for p: Array in piers:
				if not _at_station(line, Vector2(float(p[0]), float(p[1]))) and Geometry2D.is_point_in_polygon(Vector2(float(p[0]), float(p[1])), poly):
					hit += 1
			if float(b["h"]) > float(line.data["soffit"]) - 2.0:
				for u: int in int(line.length / 3.0):
					var at: Vector3 = line.sample(u * 3.0)[0]
					if Geometry2D.is_point_in_polygon(Vector2(at.x, at.z), poly):
						tall += 1
						break
	_check("No pier goes through a building (station buildings aside)", hit == 0, str(hit))
	_check("No building reaches into the deck", tall == 0, str(tall))
	# Ten minutes of running: trains stay on the line, on their own tracks, and stop at stations.
	var apart: float = 1e9
	var off: float = 0.0
	var stops: int = 0
	for tick: int in 6000:
		for t: Dictionary in line.trains:
			var was: float = float(t["wait"])
			line.step(t, 0.1)
			if was <= 0.0 and float(t["wait"]) > 0.0:
				stops += 1
			off = maxf(off, maxf(-float(t["s"]) + Viaduct.train_length() * 0.5, float(t["s"]) + Viaduct.train_length() * 0.5 - line.length))
		if tick % 10 == 0:
			for a: Transform3D in line.car_transforms(line.trains[0]):
				for b: Transform3D in line.car_transforms(line.trains[1]):
					apart = minf(apart, a.origin.distance_to(b.origin))
	_check("Trains never run off the line", off < 0.6, "%.2f m" % off)
	_check("The two trains never touch", apart > 3.0, "%.2f m" % apart)
	_check("Trains stop at stations and turn back", stops >= 10, str(stops))
	print("=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
