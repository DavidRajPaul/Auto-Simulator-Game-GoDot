extends Node
## Usage analytics (Firebase). The ONLY place in the game that talks to the GodotFirebase plugin
## (addons/firebase). Listens on SignalBus and sends a few gameplay events.
##
## Off unless all of these hold: the export carries a Firebase app id (project settings
## firebase/android/*), the player has "Share usage data" on, Google's consent step allows it, and
## this is a release build (or DebugView is switched on over adb).
## No names, no save contents, no locations.

const SINGLETON: StringName = &"GodotFirebase"
const SETTING: String = "share_usage"

var _sdk: Object = null
var _consent_known: bool = false
var _enabled: bool = false
## Recorded locally too, so tests can see what would be sent.
var recent_events: Array[String] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Engine.has_singleton(SINGLETON):
		var s: Object = Engine.get_singleton(SINGLETON)
		if bool(s.call("is_configured")):
			use_sdk(s)
	SignalBus.ad_consent_resolved.connect(_on_consent_resolved)
	SignalBus.settings_changed.connect(func(_s: Dictionary) -> void: refresh())
	_connect_events()

## Public for tests, which pass a stand-in for the plugin.
func use_sdk(sdk: Object) -> void:
	_sdk = sdk
	_enabled = false

## True when this build can report at all; the Settings switch is shown only then.
func is_supported() -> bool:
	return _sdk != null

func is_on() -> bool:
	return bool(GameState.settings.get(SETTING, true))

func set_enabled(on: bool) -> void:
	GameState.set_setting(SETTING, on)

## Where the GDPR applies the player must have allowed purpose 1 in Google's form. When the form
## never answered (offline first launch), stay off.
static func consent_allows(gdpr_applies: int, purposes: String, consent_known: bool) -> bool:
	if gdpr_applies == 1:
		return purposes.begins_with("1")
	return gdpr_applies == 0 or consent_known

func _on_consent_resolved(info_received: bool) -> void:
	_consent_known = _consent_known or info_received
	refresh()

func refresh() -> void:
	if _sdk == null:
		return
	var allowed: bool = is_on() \
		and consent_allows(int(_sdk.call("tcf_gdpr_applies")), str(_sdk.call("tcf_purpose_consents")), _consent_known) \
		and (not OS.is_debug_build() or bool(_sdk.call("debug_view_on")))
	_apply(allowed)

func _apply(on: bool) -> void:
	if on != _enabled:
		_enabled = on
		_sdk.call("set_enabled", on)

func log_event(name: String, params: Dictionary = {}) -> void:
	if not _enabled:
		return
	recent_events.append(name)
	if recent_events.size() > 50:
		recent_events.remove_at(0)
	_sdk.call("log_event", name, params)

func _connect_events() -> void:
	SignalBus.tutorial_step_completed.connect(func(step: String, seconds: float) -> void:
		log_event("tutorial_step", {"step": step, "seconds": roundi(seconds)}))
	SignalBus.tutorial_finished.connect(func(skipped: bool) -> void:
		log_event("tutorial_end", {"skipped": skipped}))
	SignalBus.haggle_resolved.connect(func(result: Dictionary) -> void:
		log_event("haggle", {"accepted": bool(result.get("accepted", false))}))
	SignalBus.ride_completed.connect(func(b: Dictionary) -> void:
		log_event("ride_complete", {"fare": int(b.get("total", 0)), "stars": float(b.get("stars", 0.0)),
			"distance_km": snappedf(float(b.get("distance_km", 0.0)), 0.1), "rider": str(b.get("archetype", ""))}))
	SignalBus.ride_abandoned.connect(func(_line: String) -> void: log_event("ride_abandoned"))
	SignalBus.mission_start_requested.connect(func(id: String) -> void:
		log_event("quest_start", {"quest": id}))
	SignalBus.mission_finished.connect(func(id: String, status: String, _reason: String) -> void:
		log_event("quest_end", {"quest": id, "status": status}))
	SignalBus.shift_ended.connect(func(s: Dictionary) -> void:
		log_event("shift_end", {"day": int(s.get("day", 0))}))
	SignalBus.police_called.connect(func() -> void: log_event("police_called"))
	SignalBus.rewarded_ad_completed.connect(func(placement: String, _c: Dictionary) -> void:
		log_event("ad_reward", {"placement": placement}))
