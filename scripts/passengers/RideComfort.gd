class_name RideComfort
extends RefCounted
## The passenger's comfort, 0-1 (pure logic, unit-tested). Dec 24 rework after tester feedback
## ("the comfort drops on a straight road and I don't know why"): a normal stop cost 29 %, 8 s of
## small steering taps 17-31 %, and nothing ever gave it back.
##
##  * Only harsh driving costs: g-forces are smoothed over SMOOTH_S (a steering tap is not a turn)
##    and scaled by speed, so slow, careful driving is close to free.
##  * Smooth driving refills it, but KEEP_LOSS of every loss stays for the ride: a rough ride
##    never ends as a perfect one.
##  * Every noticeable loss has a reason, which the passenger says (reaction()).

const SMOOTH_S: float = 0.35
const SLOW_KMH: float = 20.0
const FAST_KMH: float = 45.0
const SLOW_SHARE: float = 0.15
const TURN_RATE: float = 0.45
const BRAKE_FROM_G: float = 0.75
const BRAKE_RATE: float = 0.35
const BUMP_FROM: float = 0.9
const NEAR_MISS_LOSS: float = 0.04
const REFILL_PER_S: float = 0.015
const REFILL_AFTER_S: float = 2.0
const REFILL_MIN_KMH: float = 10.0
const KEEP_LOSS: float = 0.4
## A loss this big within WINDOW_S makes the passenger speak, at most every SPEAK_GAP_S.
const SPEAK_LOSS: float = 0.04
const WINDOW_S: float = 1.5
const SPEAK_GAP_S: float = 7.0
const PRAISE_FROM: float = 0.8

var value: float = 1.0
var cap: float = 1.0
var _lat: float = 0.0
var _brake: float = 0.0
var _calm_s: float = 0.0
var _gap_s: float = 0.0
var _recent: Dictionary = {} # reason -> loss in the current window
var _window_s: float = 0.0
var _was_low: bool = false

func reset() -> void:
	value = 1.0
	cap = 1.0
	_lat = 0.0
	_brake = 0.0
	_calm_s = 0.0
	_gap_s = 0.0
	_recent.clear()
	_window_s = 0.0
	_was_low = false

func step(dt: float, lateral_g: float, longitudinal_g: float, jolt: float, kmh: float, rider: PassengerArchetype, damping: float) -> void:
	var k: float = 1.0 - exp(-dt / SMOOTH_S)
	_lat = lerpf(_lat, lateral_g, k)
	_brake = lerpf(_brake, maxf(0.0, -longitudinal_g), k)
	var share: float = lerpf(SLOW_SHARE, 1.0, smoothstep(SLOW_KMH, FAST_KMH, kmh)) * damping
	if rider.likes_fast_driving:
		share *= 0.35
	_calm_s += dt
	_gap_s = maxf(0.0, _gap_s - dt)
	_window_s += dt
	if _window_s > WINDOW_S:
		_window_s = 0.0
		_recent.clear()
	if absf(_lat) > rider.comfort_tolerance_g:
		lose("turn", (absf(_lat) - rider.comfort_tolerance_g) * TURN_RATE * share * dt)
	if _brake > BRAKE_FROM_G:
		lose("brake", (_brake - BRAKE_FROM_G) * BRAKE_RATE * share * dt)
	if jolt > BUMP_FROM: # speed breaker / pothole at speed: not smoothed, it is one hit
		lose("bump", minf((jolt - BUMP_FROM) * 0.08, 0.15) * damping * (0.35 if rider.likes_fast_driving else 1.0))
	if rider.likes_fast_driving and kmh < SLOW_KMH:
		value = maxf(0.0, value - 0.004 * dt) # bored
	elif _calm_s > REFILL_AFTER_S and kmh > REFILL_MIN_KMH:
		value = maxf(value, minf(cap, value + REFILL_PER_S * dt))

func lose(reason: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var before: float = value
	value = clampf(value - amount, 0.0, 1.0)
	cap = maxf(value, cap - (before - value) * KEEP_LOSS)
	_calm_s = 0.0
	_recent[reason] = float(_recent.get(reason, 0.0)) + (before - value)

func gain(amount: float) -> void:
	value = clampf(value + amount, 0.0, 1.0)
	cap = maxf(cap, value)

## What the passenger has to say right now ("" = nothing): the biggest recent annoyance, or
## relief once a shaken passenger is comfortable again.
func reaction() -> String:
	if value < PRAISE_FROM:
		_was_low = true
	if _gap_s > 0.0:
		return ""
	var worst: String = ""
	for reason: String in _recent:
		if float(_recent[reason]) >= SPEAK_LOSS and (worst == "" or float(_recent[reason]) > float(_recent[worst])):
			worst = reason
	if worst == "" and _was_low and value >= minf(PRAISE_FROM + 0.05, cap - 0.01) and value > PRAISE_FROM:
		_was_low = false
		worst = "smooth"
	if worst != "":
		_gap_s = SPEAK_GAP_S
		_recent.clear()
	return worst
