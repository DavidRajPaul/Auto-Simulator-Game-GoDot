extends Node
## Dev probe: how far the auto slides when the player steers hard at speed (Dec 23 tester report:
## "it skids and spins around"). Prints slip angle (heading vs travel), total turn and speed kept.
## Run: godot --headless --path . --fixed-fps 60 res://tests/probe_skid.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = (load("res://scenes/main_phase1_greybox.tscn") as PackedScene).instantiate()
	add_child(main)
	var auto: AutoRickshawController = main.get_node("AutoRickshaw") as AutoRickshawController
	(main.get_node("ChennaiTrafficManager") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	await _physics(60)
	for vid: String in GameState.VEHICLE_ORDER:
		for lvl: int in [0, 3]:
			GameState.reset_profile()
			GameState.active_vehicle = vid
			GameState.upgrades = {vid: {"tyres": lvl}}
			auto.stats = GameState.effective_stats(vid)
			for kmh: float in [20.0, 30.0, 40.0, 50.0, 56.0]:
				for pedal: String in ["accelerate", "", "brake"]:
					await _case(auto, vid, lvl, kmh, pedal)
	get_tree().quit()

func _case(auto: AutoRickshawController, vid: String, lvl: int, kmh: float, pedal: String) -> void:
	SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0)))
	await _physics(80)
	auto.linear_velocity = Vector3.ZERO
	auto.current_speed_kmh = 0.0
	auto.set_gear(AutoRickshawController.GEAR_DRIVE)
	auto.linear_velocity = Vector3(0, 0, -kmh / 3.6)
	await _physics(6)
	if pedal != "":
		Input.action_press(pedal)
	var v0: float = auto.current_speed_kmh
	Input.action_press("steer_left")
	var slip: float = 0.0
	var turn: float = 0.0
	var roll: float = 0.0
	var yaw: float = auto.global_rotation.y
	var turn1: float = 0.0
	for i: int in 120:
		await _physics(1)
		turn += angle_difference(yaw, auto.global_rotation.y)
		yaw = auto.global_rotation.y
		roll = maxf(roll, auto.current_roll_deg)
		var v: Vector3 = Vector3(auto.linear_velocity.x, 0, auto.linear_velocity.z)
		var f: Vector3 = -auto.global_transform.basis.z
		f.y = 0.0
		if v.length() > 2.0:
			slip = maxf(slip, rad_to_deg(f.angle_to(v)))
		if i == 59:
			turn1 = turn
	Input.action_release("steer_left")
	if pedal != "":
		Input.action_release(pedal)
	print("%s tyres%d %-10s in %.0f km/h  slip %.0f deg  turn 1s %.0f  2s %.0f deg  roll %.0f  out %.0f km/h" % [vid, lvl, pedal, v0, slip, rad_to_deg(turn1), rad_to_deg(turn), roll, Vector2(auto.linear_velocity.x, auto.linear_velocity.z).length() * 3.6])

func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
