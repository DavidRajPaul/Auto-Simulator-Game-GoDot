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
	var total: int = 0
	for t: Vector2i in StreetFront.TRADE_BOARDS:
		total += t.y
	_check("One trade per shop cell, filling the board atlas", StreetFront.TRADE_BOARDS.size() == BuildingStyles.SHOPS.size()
		and total == StreetFront.SIGN_COLS * StreetFront.SIGN_ROWS)
	var worst: float = 100.0
	var tris: int = 0
	var meshes: int = 0
	for mi: MeshInstance3D in front.get_children():
		meshes += 1
		var v: PackedVector3Array = (mi.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		tris += v.size() / 3
		for p: Vector3 in v:
			if p.y < 2.2:
				worst = minf(worst, front.clearance(Vector2(p.x, p.z)))
	_check("Nothing below head height stands on a carriageway", worst > 0.0, "%.2f m" % worst)
	_check("Triangle budget (under 90k in the whole area)", tris < 90000, str(tris))
	_check("Few meshes, so few draw calls", meshes <= 60, str(meshes))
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
