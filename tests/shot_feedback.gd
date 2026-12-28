extends Node
## Dev-only: every screen of the first ride (offer card, 4 steps, both bargain cards).
## SHOT_OUT=/tmp/prefix SHOT_LANG=en xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/shot_feedback.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().size = Vector2i(1600, 720)
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.set_setting("language", OS.get_environment("SHOT_LANG") if OS.has_environment("SHOT_LANG") else "en")
	var out: String = OS.get_environment("SHOT_OUT")
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	city.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(city)
	await _frames(80)
	var dir: TutorialDirector = city.get_node("TutorialDirector") as TutorialDirector
	var auto: AutoRickshawController = city.get_node("AutoRickshaw") as AutoRickshawController
	var savari: SavariManager = city.get_node("SavariManager") as SavariManager
	if dir.has_method("show_offer"):
		dir.call("show_offer")
		await _frames(30)
		await _save(out + "_1_offer.png")
		(dir.get("offer") as Node).call("_answer", true)
	else:
		dir.start(0)
	await _frames(50)
	await _save(out + "_2_drive.png")
	dir.start(dir._index_of("haggle_started", 0))
	await _frames(30)
	var hail: Dictionary = savari.hails.filter(func(h: Dictionary) -> bool: return bool(h.get("scripted", false)))[0]
	var g: RoadGraph = SignalBus.current_road_graph
	var cp: Dictionary = g.closest_point(hail["pos"] as Vector3)
	var pd: Array[Vector3] = g.sample(int(cp["edge"]), float(cp["s"]), 1)
	var f: Vector3 = pd[1] if pd[1].dot(-auto.global_transform.basis.z) > 0.0 else -pd[1]
	var side: Vector3 = ((hail["pos"] as Vector3) - pd[0]).normalized()
	var at: Vector3 = (hail["pos"] as Vector3) - side * 3.0
	SignalBus.teleport_requested.emit(Transform3D(Basis.looking_at(f, Vector3.UP), at - f * 18.0 + Vector3(0, 0.8, 0)))
	await _frames(70)
	await _save(out + "_3_pickup.png")
	SignalBus.teleport_requested.emit(Transform3D(Basis.looking_at(f, Vector3.UP), at + Vector3(0, 0.8, 0)))
	await _frames(110)
	await _save(out + "_4_bargain.png")
	SignalBus.haggle_choice_made.emit(0)
	await _frames(60)
	await _save(out + "_5_dropoff.png")
	dir.skip()
	get_tree().quit()

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("saved ", path)

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
