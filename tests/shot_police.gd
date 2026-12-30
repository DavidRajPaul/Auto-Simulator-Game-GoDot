extends Node
## Dev-only: the traffic constable at a checkpost in the real city, and the three everyday men made
## from the same body standing on the same kerb (posed for the photo).
## SHOT_DIR=/tmp/police [SHOT_BOOTH=0] xvfb-run godot --path . --rendering-driver opengl3 res://tests/shot_police.tscn
const CIVILIANS: PackedStringArray = ["man_check_blue", "man_elder_green", "man_clean_maroon"]

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

func _save(name: String) -> void:
	await _frames(8)
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(name + ".png"))

func _run() -> void:
	GameState.reset_profile()
	GameState.shift_minute = 630.0
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 30:
		await get_tree().physics_frame
	var tp: TrafficPolice = city.get_node("TrafficPolice") as TrafficPolice
	var booth: int = int(OS.get_environment("SHOT_BOOTH"))
	var b: Vector3 = tp.booth_pos(booth)
	SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY, b + tp.booth_front(booth) * 14.0 + Vector3(0.0, 1.0, 0.0)))
	SignalBus.player_pose_updated.emit(Vector3(b.x, 0, b.z), Vector3.FORWARD)
	for i: int in 150:
		await get_tree().physics_frame
	tp.refresh()
	var post: Node3D = null
	for p: Node3D in tp._posts:
		if p.visible and int(tp._post_booth[p]) == booth:
			post = p
	var officer: Node3D = post.get_node("Officer") as Node3D
	var rig: CameraRig = city.get_node("CameraRig") as CameraRig
	rig.set_process(false)
	var cam: Camera3D = rig.get_node("Camera") as Camera3D
	for layer: Node in city.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	(city.get_node("AutoRickshaw") as Node3D).visible = false
	var at: Vector3 = post.global_position
	var front: Vector3 = tp.booth_front(booth)
	var side: Vector3 = Vector3(front.z, 0.0, -front.x)
	# Hold him facing out from the booth for the photo.
	tp.set_process(false)
	officer.rotation.y = atan2(front.x, front.z)
	var ap: AnimationPlayer = tp._anims[post] as AnimationPlayer
	cam.fov = 40.0
	cam.global_position = at + front * 3.6 + side * 1.6 + Vector3(0, 1.55, 0)
	cam.look_at(at - front * 0.3 + Vector3(0, 1.15, 0))
	ap.play("idle")
	ap.seek(0.5, true)
	await _save("police_idle")
	ap.play("signal")
	ap.seek(1.0, true)
	ap.pause()
	await _save("police_signal")
	cam.global_position = at + front * 1.5 + side * 0.45 + Vector3(0, 1.65, 0)
	cam.look_at(at + Vector3(0, 1.45, 0))
	ap.play("idle")
	ap.seek(0.5, true)
	ap.pause()
	await _save("police_close")
	ap.play("idle")
	# The civilians: same body, on the pavement beside him.
	var men: Array[Node3D] = []
	for k: int in CIVILIANS.size():
		var man: Node3D = (load("res://assets/models/people/%s.glb" % CIVILIANS[k]) as PackedScene).instantiate() as Node3D
		add_child(man)
		var spot: Vector3 = at + side * (-1.1 * float(k + 1)) + front * 0.1 * float(k % 2)
		spot.y = SignalBus.surface_height(spot.x, spot.z, 0.08)
		man.global_position = spot
		man.rotation.y = atan2(front.x, front.z) + 0.15 * float(k - 1)
		var a: AnimationPlayer = man.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		a.play(["idle", "talk", "idle"][k])
		a.seek(0.4 + float(k), true)
		a.pause()
		men.append(man)
	cam.global_position = at + front * 5.0 - side * 1.6 + Vector3(0, 1.6, 0)
	cam.look_at(at - side * 1.65 + Vector3(0, 1.0, 0))
	await _save("police_and_civilians")
	cam.fov = 30.0
	cam.global_position = at + front * 2.6 - side * 2.2 + Vector3(0, 1.65, 0)
	cam.look_at(at - side * 2.2 + Vector3(0, 1.4, 0))
	await _save("civilians_close")
	get_tree().quit()
