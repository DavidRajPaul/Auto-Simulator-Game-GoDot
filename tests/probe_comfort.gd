extends Node
## Dev probe: what empties the comfort bar on a straight road (Dec 23 tester question).
## Run: godot --headless --path . --fixed-fps 60 res://tests/probe_comfort.tscn
var auto: AutoRickshawController
var s: SavariManager
var _acc: float = 0.0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.reset_profile()
	var main: Node = (load("res://scenes/main_phase1_greybox.tscn") as PackedScene).instantiate()
	add_child(main)
	auto = main.get_node("AutoRickshaw") as AutoRickshawController
	(main.get_node("ChennaiTrafficManager") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	s = SavariManager.new()
	add_child(s)
	s.set_physics_process(false)
	await _physics(60)
	for id: String in ["tnagar_shopper", "it_commuter", "college_student"]:
		s.rider = load("res://data/passengers/%s.tres" % id) as PassengerArchetype
		print("%s: 8 s straight %d%% | lane-keeping taps 8 s %d%% | one stop from 50 %d%% | one 90 deg corner at 25 %d%% | close pass %d%%" % [id,
			await _case("straight"), await _case("taps"), await _case("stop"), await _case("corner"), await _case("pass")])
	get_tree().quit()

func _case(kind: String) -> int:
	SignalBus.teleport_requested.emit(Transform3D(Basis.IDENTITY, Vector3(0, 0.8, 0)))
	await _physics(80)
	auto.linear_velocity = Vector3.ZERO
	auto.current_speed_kmh = 0.0
	auto.set_gear(AutoRickshawController.GEAR_DRIVE)
	auto.linear_velocity = Vector3(0, 0, -(25.0 if kind == "corner" else 50.0) / 3.6)
	await _physics(4)
	s.state = SavariManager.State.RIDING
	s.comfort = 1.0
	match kind:
		"straight":
			Input.action_press("accelerate")
			await _physics(480)
		"taps":
			Input.action_press("accelerate")
			for i: int in 8:
				var a: String = "steer_left" if i % 2 == 0 else "steer_right"
				Input.action_press(a)
				await _physics(9)
				Input.action_release(a)
				await _physics(51)
		"stop":
			Input.action_press("brake")
			while auto.current_speed_kmh > 2.0:
				await _physics(1)
		"corner":
			Input.action_press("steer_left")
			var y: float = auto.global_rotation.y
			var n: int = 0
			while absf(angle_difference(y, auto.global_rotation.y)) < 1.5 and n < 300:
				await _physics(1)
				n += 1
		"pass":
			SignalBus.near_miss.emit(0.4)
	for act: String in ["accelerate", "brake", "steer_left", "steer_right"]:
		Input.action_release(act)
	s.state = SavariManager.State.CRUISING
	return roundi((1.0 - s.comfort) * 100.0)

func _physics(n: int) -> void:
	for i: int in n:
		await get_tree().physics_frame
