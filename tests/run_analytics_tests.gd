extends Node
## Analytics wiring, with a stand-in for the Firebase plugin.
## Run: godot --headless --path . --fixed-fps 60 res://tests/run_analytics_tests.tscn

class FakeSdk extends RefCounted:
	var gdpr: int = 0
	var purposes: String = ""
	var debug_view: bool = true
	var on: bool = false
	var events: Array = []
	func tcf_gdpr_applies() -> int: return gdpr
	func tcf_purpose_consents() -> String: return purposes
	func debug_view_on() -> bool: return debug_view
	func set_enabled(v: bool) -> void: on = v
	func log_event(n: String, p: Dictionary) -> void: events.append([n, p])

var _passed: int = 0
var _failed: int = 0

func _check(label: String, ok: bool) -> void:
	if ok:
		_passed += 1
		print("  PASS  " + label)
	else:
		_failed += 1
		print("  FAIL  " + label)

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Analytics tests ===")
	var keep: Dictionary = GameState.settings.duplicate()
	_check("Without the plugin nothing is supported", not Analytics.is_supported())
	Analytics.log_event("nothing")
	_check("Without the plugin nothing is recorded", Analytics.recent_events.is_empty())
	_check("EU player who allowed it: on", Analytics.consent_allows(1, "1111", true))
	_check("EU player who refused: off", not Analytics.consent_allows(1, "0000", true))
	_check("EU player who has not answered: off", not Analytics.consent_allows(1, "", true))
	_check("Outside the EU: on", Analytics.consent_allows(0, "", false))
	_check("Unknown region, no consent answer: off", not Analytics.consent_allows(-1, "", false))
	_check("Unknown region, consent step answered: on", Analytics.consent_allows(-1, "", true))

	var sdk: FakeSdk = FakeSdk.new()
	sdk.gdpr = -1
	Analytics.use_sdk(sdk)
	SignalBus.ride_abandoned.emit("x")
	_check("Nothing is sent before consent is settled", sdk.events.is_empty() and not sdk.on)
	SignalBus.ad_consent_resolved.emit(true)
	_check("Consent step turns it on", sdk.on)
	SignalBus.tutorial_step_completed.emit("steer", 4.4)
	SignalBus.ride_completed.emit({"total": 85, "stars": 4.5, "distance_km": 2.34, "archetype": "it_commuter", "destination": "secret"})
	SignalBus.mission_finished.emit("sq01", "completed", "")
	_check("Game events arrive", sdk.events.size() == 3 and sdk.events[1][0] == "ride_complete" and sdk.events[1][1]["fare"] == 85)
	_check("Only the listed ride values are sent", not (sdk.events[1][1] as Dictionary).has("destination"))
	Analytics.set_enabled(false)
	SignalBus.ride_abandoned.emit("x")
	_check("The player's switch turns it off", not sdk.on and sdk.events.size() == 3)
	Analytics.set_enabled(true)
	_check("And back on", sdk.on)
	sdk.debug_view = false
	Analytics.refresh()
	_check("Debug builds stay out of the reports", sdk.on != OS.is_debug_build())

	Analytics.use_sdk(null)
	GameState.settings = keep
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
