class_name AutoRig
extends Node3D
## Drives the player auto's moving parts (handlebar, front wheel, grips, pedal, wheels, needle,
## wiper, lamps) and draws its live text: fare meter, speed, number plates and the owner's own
## lettering. Child of AutoRickshawModel; positions are model space (the auto drives along -Z).

const GROUND_Y: float = -0.745
const WHEEL_RADIUS_M: float = 0.216
## The bar turns less than the tyre's full lock so the driver's arms stay natural.
const MAX_BAR_RAD: float = 0.6
const TWIST_RAD: float = 0.6
const PEDAL_RAD: float = 0.28
const NEEDLE_ZERO: float = -2.2
const NEEDLE_SPAN: float = 4.4
const DIAL_MAX_KMH: float = 80.0
const WIPER_SWEEP: float = 1.25
const WIPER_HZ: float = 0.8
const HUB: Vector3 = Vector3(0.0, GROUND_Y + 0.216, -1.097)
const STEER_AXIS: Vector3 = Vector3(-0.030, 0.898, 0.439)
## On the back of the driver's partition, facing the passengers, as the owner asked (Dec 28).
const METER_POS: Vector3 = Vector3(-0.36, GROUND_Y + 1.085, 0.137)
const DIAL_POS: Vector3 = Vector3(-0.03, GROUND_Y + 1.142, -0.668)
const PLATE_FRONT: Vector3 = Vector3(0.0, GROUND_Y + 0.66, -1.067)
const PLATE_REAR: Vector3 = Vector3(0.0, GROUND_Y + 0.60, 1.277)
const SIGN_REAR: Vector3 = Vector3(0.0, GROUND_Y + 0.84, 1.262)
const SIGN_FRONT: Vector3 = Vector3(0.0, GROUND_Y + 0.99, -1.008)

var parts: ShaderMaterial
var driver_materials: Array[ShaderMaterial] = []
var mirrors: AutoMirrors
var bar_rad: float = 0.0
var needle_rad: float = NEEDLE_ZERO
var wiper_rad: float = 0.0
var brake_lamp: bool = false
var indicator_left: bool = false
var indicator_right: bool = false
var head_lamp: bool = false
var meter_label: Label3D
var speed_label: Label3D
var plate_labels: Array[Label3D] = []
var sign_labels: Array[Label3D] = []

var _dial: Node3D
var _front_spin: float = 0.0
var _rear_spin: float = 0.0
var _twist: float = 0.0
var _pedal: float = 0.0
var _wiper_on: bool = false
var _wiper_t: float = 0.0
var _fare_hold_s: float = 0.0
var _shown_kmh: int = -1

func _ready() -> void:
	meter_label = _text(self, METER_POS, 0.0, 34, Color(1.0, 0.25, 0.15), 0.0009)
	_dial = Node3D.new()
	add_child(_dial)
	speed_label = _text(_dial, DIAL_POS, 0.0, 34, Color.WHITE, 0.0008)
	plate_labels = [_text(self, PLATE_FRONT, PI, 40, Color(0.03, 0.03, 0.03), 0.001),
		_text(self, PLATE_REAR, 0.0, 44, Color(0.03, 0.03, 0.03), 0.001)]
	sign_labels = [_text(self, SIGN_FRONT, PI, 46, Color(0.98, 0.98, 0.95), 0.001),
		_text(self, SIGN_REAR, 0.0, 60, Color(0.98, 0.98, 0.95), 0.001)]
	_show_fare(0)
	refresh_style()
	SignalBus.vehicle_loadout_changed.connect(func(_s: VehicleStats) -> void: refresh_style())

func _text(parent: Node3D, pos: Vector3, yaw: float, size: int, colour: Color, pixel: float) -> Label3D:
	var l: Label3D = Label3D.new()
	l.position = pos
	l.rotation.y = yaw
	l.font = UIKit.body_font()
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = colour
	l.outline_size = 0
	l.double_sided = false
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	l.visibility_range_end = 25.0
	parent.add_child(l)
	return l

## Rim colour, number plate and own lettering from the garage.
func refresh_style() -> void:
	if parts != null:
		parts.set_shader_parameter("rim_colour", GameState.RIMS[GameState.rim_equipped]["colour"])
	for l: Label3D in plate_labels:
		l.text = GameState.plate_text
	for l: Label3D in sign_labels:
		l.text = GameState.sign_text
		l.visible = GameState.sign_text != ""

## Wired for the auto being driven only: menu and garage autos stand still.
func follow(ctrl: AutoRickshawController) -> void:
	SignalBus.wiper_toggled.connect(func(on: bool) -> void: _wiper_on = on)
	SignalBus.ride_updated.connect(func(info: Dictionary) -> void:
		_fare_hold_s = 0.0
		_show_fare(int(info.get("fare", 0))))
	SignalBus.ride_completed.connect(func(b: Dictionary) -> void:
		_show_fare(int(b.get("total", 0)))
		_fare_hold_s = 8.0)
	SignalBus.ride_abandoned.connect(func(_line: String) -> void: _show_fare(0))
	SignalBus.camera_mode_changed.connect(func(mode_name: String) -> void:
		if mirrors != null:
			mirrors.set_active(mode_name == "Cockpit"))

func _show_fare(rupees: int) -> void:
	meter_label.text = "₹%d" % rupees

func drive(ctrl: AutoRickshawController, delta: float) -> void:
	bar_rad = clampf(ctrl.current_steer_rad, -MAX_BAR_RAD, MAX_BAR_RAD)
	_front_spin = fposmod(_front_spin + ctrl.forward_speed_mps / WHEEL_RADIUS_M * delta, TAU)
	_rear_spin = _front_spin
	_twist = move_toward(_twist, ctrl.throttle_input * TWIST_RAD, 4.0 * delta)
	_pedal = move_toward(_pedal, ctrl.brake_input * PEDAL_RAD, 2.5 * delta)
	var want: float = NEEDLE_ZERO + NEEDLE_SPAN * clampf(ctrl.current_speed_kmh / DIAL_MAX_KMH, 0.0, 1.0)
	needle_rad = lerpf(needle_rad, want, 1.0 - exp(-10.0 * delta))
	var kmh: int = roundi(ctrl.current_speed_kmh)
	if kmh != _shown_kmh:
		_shown_kmh = kmh
		speed_label.text = str(kmh)
	# The wiper finishes its stroke and parks after being switched off.
	if _wiper_on or _wiper_t > 0.0:
		_wiper_t += delta * WIPER_HZ
		if not _wiper_on and _wiper_t >= ceilf(_wiper_t - delta * WIPER_HZ) :
			_wiper_t = 0.0
	wiper_rad = -WIPER_SWEEP * (0.5 - 0.5 * cos(_wiper_t * TAU))
	if _fare_hold_s > 0.0:
		_fare_hold_s -= delta
		if _fare_hold_s <= 0.0:
			_show_fare(0)
	brake_lamp = ctrl.is_braking or ctrl.gear == AutoRickshawController.GEAR_REVERSE
	indicator_left = ctrl.indicator == -1 and ctrl.indicator_lamp_on
	indicator_right = ctrl.indicator == 1 and ctrl.indicator_lamp_on
	var light: Node = ctrl.get_node_or_null("Headlight")
	head_lamp = light != null and bool(light.get_meta("lamps_on", false))
	_dial.transform = Transform3D(Basis(STEER_AXIS.normalized(), bar_rad), HUB) * Transform3D(Basis.IDENTITY, -HUB)
	if parts != null:
		var values: Dictionary = {"steer": bar_rad, "front_spin": _front_spin, "rear_spin": _rear_spin,
			"twist": _twist, "pedal": _pedal, "needle": needle_rad, "wiper": wiper_rad,
			"brake_on": 1.0 if brake_lamp else 0.0, "ind_left": 1.0 if indicator_left else 0.0,
			"ind_right": 1.0 if indicator_right else 0.0, "head_on": 1.0 if head_lamp else 0.0,
			"tail_on": 1.0 if head_lamp else 0.0}
		for key: String in values:
			parts.set_shader_parameter(key, values[key])
	for m: ShaderMaterial in driver_materials:
		m.set_shader_parameter("steer", bar_rad)
		m.set_shader_parameter("pedal", _pedal / PEDAL_RAD)
