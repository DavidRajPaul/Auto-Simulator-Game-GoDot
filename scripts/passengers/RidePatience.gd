class_name RidePatience
extends RefCounted
## How long a passenger puts up with a rogue driver (pure logic, unit-tested; Dec 24 tester idea).
## Three warnings, then they call the police. Normal rides only: never a side quest or the tutorial.
##
##  * Two causes: hard crashes, and driving AWAY from the destination. Both are measured, not
##    timed: standing in traffic, at a signal or reading the map costs nothing.
##  * A lost player is not a rogue one: the "Turn around" sign and the passenger's "It's the other
##    way" come first, and the first warning only after STRAY_FREE_M of driving on regardless.
##  * Driving properly again calms them, all the way back to a normal ride.
##  * One step at a time, STEP_GAP_S apart, so there is always time to react to a warning.

enum Level { CALM, WORRIED, ANGRY, LAST, POLICE }

const STRAY_FREE_M: float = 350.0
const STRAY_STEP_M: float = 200.0
## Metres in the right direction take this much of the wrong ones back (under 1: going round in
## circles still adds up).
const STRAY_BACK: float = 0.7
const CRASH_FROM_MPS: float = 5.0
const CRASH_PER_MPS: float = 0.12
const CRASH_MAX: float = 0.7
const THRILL_SHARE: float = 0.6
const CALM_AFTER_S: float = 10.0
const CALM_PER_S: float = 0.03
const CALM_MIN_KMH: float = 10.0
const STEP_GAP_S: float = 8.0
## Falls back a level only this far under it, so a warning does not flicker on and off.
const EASE: float = 0.5

var level: Level = Level.CALM
var stray_m: float = 0.0
var crash_anger: float = 0.0
## What the last rise was about: "crash" or "stray".
var cause: String = "stray"
var _calm_s: float = 0.0
var _gap_s: float = 0.0

func reset() -> void:
	level = Level.CALM
	stray_m = 0.0
	crash_anger = 0.0
	cause = "stray"
	_calm_s = 0.0
	_gap_s = 0.0

func crash(impact_mps: float, rider: PassengerArchetype) -> void:
	if impact_mps < CRASH_FROM_MPS:
		return
	_calm_s = 0.0
	crash_anger += minf((impact_mps - CRASH_FROM_MPS + 2.0) * CRASH_PER_MPS, CRASH_MAX) * (THRILL_SHARE if rider.likes_fast_driving else 1.0)

## moved_m driven since the last call; closer_m of the route it took off (negative = further away).
func drove(moved_m: float, closer_m: float) -> void:
	if moved_m <= 0.0:
		return
	if closer_m > moved_m * 0.3:
		stray_m = maxf(0.0, stray_m - moved_m * STRAY_BACK)
	elif closer_m < -moved_m * 0.3:
		stray_m += moved_m

func anger() -> float:
	return crash_anger + stray_anger()

func stray_anger() -> float:
	return stray_m / STRAY_FREE_M if stray_m < STRAY_FREE_M else 1.0 + (stray_m - STRAY_FREE_M) / STRAY_STEP_M

## Returns +1 when they step up a level, -1 when they are calm again, 0 otherwise.
func step(dt: float, kmh: float) -> int:
	_gap_s = maxf(0.0, _gap_s - dt)
	if level == Level.POLICE:
		return 0 # the call is made; only getting out ends it
	if kmh > CALM_MIN_KMH:
		_calm_s += dt
		if _calm_s > CALM_AFTER_S:
			crash_anger = maxf(0.0, crash_anger - CALM_PER_S * dt)
	var a: float = anger()
	if a >= float(level + 1) and _gap_s <= 0.0:
		cause = "crash" if crash_anger > stray_anger() else "stray"
		level = (level + 1) as Level
		_gap_s = STEP_GAP_S
		return 1
	if level > Level.CALM and a < float(level) - EASE:
		level = (level - 1) as Level
		return -1 if level == Level.CALM else 0
	return 0

## They asked to be let out: a stop is where they leave.
func wants_out() -> bool:
	return level >= Level.ANGRY
