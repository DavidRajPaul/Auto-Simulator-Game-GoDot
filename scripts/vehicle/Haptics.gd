class_name Haptics
extends RefCounted
## The ONE place that buzzes the phone (Dec 1 owner report: "I turned on vibration and rammed
## vehicles and street boards, nothing happened").
##
## What was wrong: three scripts each called Input.vibrate_handheld with pulses of 12-40 ms (and
## 0.6 strength from ComfortAssist). Phone vibration motors need about 40-50 ms to spin up, and
## many phones ignore anything shorter or weaker, so a "light" buzz was never felt; CollisionFX
## only buzzed at severity >= 0.45 and ComfortAssist added a second, weaker buzz for the same crash.
##
## Now: every buzz is at least MIN_MS long, hits are full strength, one crash is one buzz (a weaker
## request right after a stronger one is dropped, a stronger one replaces it: Android cancels the
## running vibration when a new one starts), and the Settings switch gives a test buzz so the
## player can tell "off in the game" from "off in the phone".
##
## Never call Input.vibrate_handheld anywhere else. Android only; headless and desktop do nothing.

const MIN_MS: int = 50
const MAX_MS: int = 300
## A request this soon after a stronger one is the same event: skip it.
const MERGE_WINDOW_MS: int = 160
## Severity (0..1) below which a bump is too light to buzz for. 0.15 is the weakest impact the
## auto reports at all (1.2 m/s closing speed / IMPACT_HARD_MPS 8), so every counted hit buzzes.
const IMPACT_MIN_SEVERITY: float = 0.15

## Tests set this (ms) instead of waiting: headless runs at --fixed-fps are faster than the wall
## clock, so the merge window must not depend on it. -1 = use the real clock.
static var clock_override: int = -1
static var _last_at_ms: int = -100000
static var _last_strength: float = 0.0
## What the last accepted buzz was (tests read these; nothing is buzzed off-device).
static var last_ms: int = 0
static var last_strength: float = 0.0
static var count: int = 0

## Forget the last buzz (tests, and a fresh start): the merge window must not carry over.
static func reset() -> void:
	_last_at_ms = -100000
	_last_strength = 0.0

static func _now() -> int:
	return clock_override if clock_override >= 0 else Time.get_ticks_msec()

## True when a buzz would actually be sent: the setting is on and this is an Android build.
static func available() -> bool:
	return OS.has_feature("android")

static func enabled() -> bool:
	return bool(GameState.settings.get("vibration", true))

## Buzz for `ms` (clamped to MIN_MS..MAX_MS) at `strength` 0..1.
static func buzz(ms: int, strength: float = 1.0) -> void:
	if not enabled():
		return
	var now: int = _now()
	var s: float = clampf(strength, 0.4, 1.0)
	if now >= _last_at_ms and now - _last_at_ms < MERGE_WINDOW_MS and s <= _last_strength:
		return
	_last_at_ms = now
	_last_strength = s
	last_ms = clampi(ms, MIN_MS, MAX_MS)
	last_strength = s
	count += 1
	if available():
		Input.vibrate_handheld(last_ms, s)

## A crash or scrape of severity 0..1: a firm tap for a bump, a long thud for a smash.
static func impact(severity: float) -> void:
	if severity < IMPACT_MIN_SEVERITY:
		return
	buzz(roundi(lerpf(70.0, 260.0, clampf(severity, 0.0, 1.0))), lerpf(0.8, 1.0, severity))

## Short confirmation (horn, near miss, a deal). Still long enough to be felt.
static func tap(ms: int = 60) -> void:
	buzz(ms, 0.8)

## A finger on a HUD button: a very light tick, never merged into a crash buzz.
static func tick() -> void:
	if not enabled() or not available():
		return
	if _now() >= _last_at_ms and _now() - _last_at_ms < MERGE_WINDOW_MS:
		return
	Input.vibrate_handheld(30, 0.5)

## Settings switch turned on: the player feels what it does (and learns if the phone has it off).
static func test() -> void:
	reset()
	buzz(160, 1.0)
