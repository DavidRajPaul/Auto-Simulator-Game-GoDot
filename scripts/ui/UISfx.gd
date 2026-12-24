class_name UISfx
extends Node
## UI sounds (Kenney Interface Sounds, CC0): every Button click, plus fare paid, level up,
## goal done, deal accepted and "can't do that". Hooks any Button added to the tree, so menus
## don't need to know about it.

const SOUNDS: Dictionary = {
	"click": "res://assets/audio/ui/click.ogg",
	"coin": "res://assets/audio/ui/coin.ogg",
	"level_up": "res://assets/audio/ui/level_up.ogg",
	"goal": "res://assets/audio/ui/goal.ogg",
	"refused": "res://assets/audio/ui/refused.ogg",
	"select": "res://assets/audio/ui/select.ogg",
	"back": "res://assets/audio/ui/back.ogg",
	"rating_drop": "res://assets/audio/ui/rating_drop.ogg",
}
const VOICES: int = 3
## After the coin sound and the scolding, so it is heard on its own.
const RATING_DROP_AFTER_S: float = 0.7
## Police siren somewhere near, coming closer, then gone (no jeep chases the player in 1.0). Not
## the ambulance's: see tools/audio/make_alert_sounds.py. The 1.1 chase jeeps use the same file.
const POLICE_SIREN: String = "res://assets/audio/vehicle/police_siren.ogg"
const SIREN_FAR_DB: float = -34.0
const SIREN_NEAR_DB: float = -13.0
const SIREN_IN_S: float = 3.0
const SIREN_HOLD_S: float = 1.5
const SIREN_OUT_S: float = 2.5

var last_played: String = ""
var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var siren: AudioStreamPlayer
var _siren_fade: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # menus click while the game is paused
	for k: String in SOUNDS:
		if ResourceLoader.exists(SOUNDS[k]):
			_streams[k] = load(SOUNDS[k])
	for i: int in VOICES:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_voices.append(p)
	siren = AudioStreamPlayer.new()
	siren.name = "PoliceSiren"
	siren.process_mode = Node.PROCESS_MODE_PAUSABLE # silent while the game is paused
	if ResourceLoader.exists(POLICE_SIREN):
		var wail: AudioStreamOggVorbis = (load(POLICE_SIREN) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		wail.loop = true
		siren.stream = wail
	add_child(siren)
	SignalBus.police_called.connect(play_siren)
	SignalBus.rating_dropped.connect(func(_from: float, _to: float) -> void:
		get_tree().create_timer(RATING_DROP_AFTER_S).timeout.connect(play.bind("rating_drop")))
	get_tree().node_added.connect(_on_node_added)
	for b: Node in get_tree().root.find_children("*", "Button", true, false):
		_hook(b as Button)
	SignalBus.ride_completed.connect(func(_b: Dictionary) -> void: play("coin"))
	SignalBus.driver_level_up.connect(func(_l: int, _t: String, _r: int, _u: String) -> void: play("level_up"))
	SignalBus.goal_completed.connect(func(_g: Dictionary) -> void: play("goal"))
	SignalBus.gear_change_refused.connect(func() -> void: play("refused"))
	SignalBus.haggle_resolved.connect(func(r: Dictionary) -> void: play("select" if bool(r["accepted"]) else "back"))

func play(kind: String) -> void:
	if not _streams.has(kind):
		return
	var p: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = _streams[kind]
	p.play()
	last_played = kind

func play_siren() -> void:
	if siren.stream == null:
		return
	if _siren_fade != null:
		_siren_fade.kill()
	siren.volume_db = SIREN_FAR_DB
	siren.play()
	_siren_fade = siren.create_tween()
	_siren_fade.tween_property(siren, "volume_db", SIREN_NEAR_DB, SIREN_IN_S)
	_siren_fade.tween_interval(SIREN_HOLD_S)
	_siren_fade.tween_property(siren, "volume_db", SIREN_FAR_DB, SIREN_OUT_S)
	_siren_fade.tween_callback(siren.stop)

func _on_node_added(n: Node) -> void:
	if n is Button:
		_hook(n as Button)

func _hook(b: Button) -> void:
	if not b.pressed.is_connected(_on_button):
		b.pressed.connect(_on_button)

func _on_button() -> void:
	play("click")
