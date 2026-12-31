extends Node
## The shop-front layer round Parthasarathy Temple (scripts/world/StreetFront.gd): it builds, it
## stays off the carriageway, its boards match the trade table and it stays cheap.
## Run: godot --headless --path . res://tests/run_street_front_tests.tscn

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	print("\n=== Namma Auto — street front tests ===")
	_run.call_deferred()

func _run() -> void:
	var front: StreetFront = StreetFront.new()
	add_child(front)
	_check("Shop bays are dressed round the temple", front.shop_bays >= 60, str(front.shop_bays))
	_check("Many different invented names are in use", front.names_used.size() >= 18, str(front.names_used.size()))
	_check("Extra overhead cables are strung", front.cables >= 40, str(front.cables))
	var inner: float = 100.0
	var vehicles: int = 0
	for key: String in ["7_-3", "8_-3", "7_-2", "8_-2"]:
		var f: FileAccess = FileAccess.open("res://data/world/dress/c_%s.json" % key, FileAccess.READ)
		if f == null:
			continue
		for p: Array in (JSON.parse_string(f.get_as_text()) as Dictionary).get("parking", []):
			if p.size() < 5 or int(p[3]) == 0:
				continue
			vehicles += 1
			var half: Vector2 = Vector2(1.9, 0.85) if int(p[3]) == 1 else Vector2(1.45, 0.7)
			var u: Vector2 = Vector2(sin(float(p[2])), cos(float(p[2])))
			for sx: float in [-1.0, 0.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var q: Vector2 = Vector2(float(p[0]), float(p[1])) + u * sx * half.x + u.orthogonal() * sz * half.y
					# clearance() is measured from the kerb; add the 3 m half width back.
					inner = minf(inner, front.clearance(q) + 3.0)
	_check("Cars and autos are parked round the temple", vehicles >= 15, str(vehicles))
	_check("Parked cars and autos leave the traffic lanes open", inner >= 2.3, "%.2f m from a centre line" % inner)
	var total: int = 0
	for t: Vector2i in StreetFront.TRADE_BOARDS:
		total += t.y
	_check("One trade per shop cell, filling the board atlas", StreetFront.TRADE_BOARDS.size() == BuildingStyles.SHOPS.size()
		and total == StreetFront.SIGN_COLS * StreetFront.SIGN_ROWS)
	var worst: float = 100.0
	var tris: int = 0
	var meshes: int = 0
	var far_meshes: int = 0 # awnings over named shops elsewhere (Mylapore, Triplicane High Road)
	_check("Real shop names stand at their places", front.real_boards.size() >= 8, str(front.real_boards.size()))
	for mi: MeshInstance3D in front.get_children():
		if mi in front.real_boards:
			continue
		var mid: Vector3 = mi.mesh.get_aabb().get_center()
		if StreetFront.REGION.grow(StreetFront.CELL_M).has_point(Vector2(mid.x, mid.z)):
			meshes += 1
		else:
			far_meshes += 1
		var v: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		tris += v.size() / 3
		for p: Vector3 in v:
			if p.y < 2.2:
				worst = minf(worst, front.clearance(Vector2(p.x, p.z)))
	_check("Nothing below head height stands on a carriageway", worst > 0.0, "%.2f m" % worst)
	_check("Triangle budget (under 90k in the whole area)", tris < 90000, str(tris))
	_check("Few meshes, so few draw calls", meshes <= 60, str(meshes))
	_check("Named shops elsewhere add few meshes", far_meshes <= 40, str(far_meshes))
	for s: Vector3 in StreetFront.STALLS:
		_check("Stall at %d, %d is off the road" % [int(s.x), int(s.y)], front.clearance(Vector2(s.x, s.y)) > 1.1,
			"%.2f" % front.clearance(Vector2(s.x, s.y)))
	for c: Vector2 in [StreetFront.PANDAL.position, StreetFront.PANDAL.end, Vector2(StreetFront.PANDAL.end.x, StreetFront.PANDAL.position.y),
			Vector2(StreetFront.PANDAL.position.x, StreetFront.PANDAL.end.y)]:
		_check("Pandal pole at %d, %d is off the road" % [int(c.x), int(c.y)], front.clearance(c) > 0.3, "%.2f" % front.clearance(c))
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

func _check(what: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", what, "  ", detail)
	else:
		_failed += 1
		print("  FAIL  ", what, "  ", detail)
