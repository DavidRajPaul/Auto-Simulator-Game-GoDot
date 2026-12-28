class_name DrivingTips
extends Node
## The rest of the old tutorial, one line at a time and only when it helps (Dec 23 tester
## feedback). Each tip shows once per player, never during the tutorial, a side quest or a menu:
##   horn       the first time the auto touches traffic
##   indicator  the first time a ride's route is about to turn
##   comfort    the first time a rider gets uncomfortable

const SHOW_S: float = 5.0
const GAP_S: float = 12.0
const TURN_AHEAD_M: float = 90.0
const TURN_TOO_LATE_M: float = 25.0
const COMFORT_BELOW: float = 0.75

## Off in test runs (no saves), like the tutorial itself; suites switch it on.
var enabled: bool = false
var _gps: GpsRoute
var _indicator: int = 0
var _modal: bool = false
var _wait_s: float = 0.0

func _ready() -> void:
	name = "DrivingTips"
	enabled = GameState.persistence_enabled
	SignalBus.ui_modal_changed.connect(func(open: bool) -> void: _modal = open)
	SignalBus.indicator_changed.connect(func(d: int) -> void: _indicator = d)
	SignalBus.gps_route_changed.connect(func(gps: RefCounted) -> void: _gps = gps as GpsRoute)
	SignalBus.traffic_bumped.connect(func(_v: Node3D, _mps: float) -> void: _tip("horn", "TIP_HORN"))
	SignalBus.ride_updated.connect(_on_ride_updated)

func _process(delta: float) -> void:
	_wait_s = maxf(0.0, _wait_s - delta)

func _on_ride_updated(info: Dictionary) -> void:
	if float(info.get("comfort", 1.0)) < COMFORT_BELOW:
		_tip("comfort", "TIP_COMFORT")
	if _indicator == 0 and _turn_is_near(float(info.get("remaining_m", 0.0))):
		_tip("indicator", "TIP_INDICATOR")

func _turn_is_near(remaining_m: float) -> bool:
	if _gps == null:
		return false
	var along: float = _gps.length - remaining_m
	for m: Dictionary in _gps.maneuvers:
		var turn: int = int(m["turn"])
		if turn == GpsRoute.Turn.STRAIGHT or turn == GpsRoute.Turn.ARRIVE:
			continue
		var ahead: float = float(m["s"]) - along
		if ahead > TURN_TOO_LATE_M and ahead < TURN_AHEAD_M:
			return true
	return false

func _tip(id: String, key: String) -> void:
	if not enabled or _modal or _wait_s > 0.0 or GameState.tutorial_active or GameState.mission_active:
		return
	var seen: Array = GameState.settings.get("tips_seen", []) as Array
	if seen.has(id):
		return
	seen = seen.duplicate()
	seen.append(id)
	GameState.settings["tips_seen"] = seen
	_wait_s = GAP_S
	SignalBus.hint_requested.emit(tr(key), SHOW_S)
