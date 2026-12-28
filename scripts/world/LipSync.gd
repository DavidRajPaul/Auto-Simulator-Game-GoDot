class_name LipSync
extends Node
## Moves a character's mouth while it talks. Works on any model that has the "open" / "round" morph
## targets (the Tripo characters, see tools/assets/add_mouth.py); attach() returns null for others.
##
## * By itself: the mouth moves whenever the body plays a talking clip ("talk", "talk_2", "talk_4").
## * LipSync.recite(model, stream) makes any such character say a voice line, mouth and gesture.
## * speak(seconds, player) drives it for a line played somewhere else (QuestStory).

const VOICE_BUS: StringName = &"Voice"
const RECITE_NAME: String = "Recital"
## Voice level (dB) that is a closed mouth, and the range up to a wide open one.
const QUIET_DB: float = -42.0
const RANGE_DB: float = 30.0
const SYLLABLES_HZ: float = 4.2
const FOLLOW_K: float = 22.0

var _mesh: MeshInstance3D
var _anim: AnimationPlayer
var _open_i: int = -1
var _round_i: int = -1
var _left: float = 0.0
var _player: Node
var _t: float = 0.0
var _open: float = 0.0
var _round: float = 0.0

## The model's LipSync (made on first call), or null when it has no mouth to move.
static func attach(model: Node) -> LipSync:
	if model == null:
		return null
	var have: LipSync = model.get_node_or_null("LipSync") as LipSync
	if have != null:
		return have
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = n as MeshInstance3D
		var open_i: int = mesh.find_blend_shape_by_name(&"open")
		if open_i < 0:
			continue
		var lips: LipSync = LipSync.new()
		lips.name = "LipSync"
		lips._mesh = mesh
		lips._open_i = open_i
		lips._round_i = mesh.find_blend_shape_by_name(&"round")
		var players: Array = model.find_children("*", "AnimationPlayer", true, false)
		lips._anim = players[0] as AnimationPlayer if not players.is_empty() else null
		lips._t = randf() * 10.0
		model.add_child(lips)
		return lips
	return null

## The bus voice lines play on, so the mouth can follow how loud they are. Made once.
static func voice_bus() -> StringName:
	if AudioServer.get_bus_index(VOICE_BUS) < 0:
		AudioServer.add_bus()
		var i: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, VOICE_BUS)
		AudioServer.set_bus_send(i, &"Master")
	return VOICE_BUS

## Makes a character say a line where it stands: voice from its head, mouth moving, talking with
## its hands if it has the clip. `seconds` is used when there is no recording (subtitle only).
## Returns how long it will talk (0 when the model cannot lip sync and there is no sound).
static func recite(model: Node3D, stream: AudioStream, seconds: float = 0.0) -> float:
	var lips: LipSync = attach(model)
	var length: float = stream.get_length() if stream != null else seconds
	var player: AudioStreamPlayer3D = model.get_node_or_null(RECITE_NAME) as AudioStreamPlayer3D
	if stream != null:
		if player == null:
			player = AudioStreamPlayer3D.new()
			player.name = RECITE_NAME
			player.position = Vector3(0.0, 1.55, 0.0)
			player.unit_size = 6.0
			player.max_distance = 30.0
			player.bus = voice_bus()
			model.add_child(player)
		player.stream = stream
		player.play()
	if lips == null:
		return length if stream != null else 0.0
	lips.speak(length, player if stream != null else null)
	if lips._anim != null and lips._anim.has_animation("talk_2"):
		lips._anim.play("talk_2", 0.3)
	return length

## Talk for this long. With the voice player, the mouth follows its loudness.
func speak(seconds: float, player: Node = null) -> void:
	_left = seconds
	_player = player

func stop() -> void:
	_left = 0.0
	_player = null

func openness() -> float:
	return _open

func talking() -> bool:
	if _left > 0.0:
		return true
	return _anim != null and _anim.is_playing() and String(_anim.current_animation).begins_with("talk")

func _process(delta: float) -> void:
	_left = maxf(0.0, _left - delta)
	var want: float = 0.0
	var pucker: float = 0.0
	if talking():
		_t += delta
		# Syllables at a speaking pace, no two alike, with short breaths between phrases.
		var beat: float = absf(sin(_t * PI * SYLLABLES_HZ))
		var weight: float = 0.55 + 0.45 * sin(_t * 7.3) * sin(_t * 2.9)
		var breath: float = 1.0 if sin(_t * 1.7) + sin(_t * 0.63) > -1.55 else 0.0
		want = clampf(0.12 + beat * (0.5 + 0.5 * weight), 0.0, 1.0) * breath
		var loud: float = _loudness()
		if loud >= 0.0:
			want = loud * (0.55 + 0.45 * beat)
		pucker = clampf(sin(_t * 2.3) * sin(_t * 3.7), 0.0, 1.0) * want
	elif _open == 0.0 and _round == 0.0:
		return
	var k: float = 1.0 - exp(-FOLLOW_K * delta)
	_open = lerpf(_open, want, k)
	_round = lerpf(_round, pucker, k)
	if want == 0.0 and _open < 0.01 and _round < 0.01:
		_open = 0.0
		_round = 0.0
	_mesh.set_blend_shape_value(_open_i, _open)
	if _round_i >= 0:
		_mesh.set_blend_shape_value(_round_i, _round)

## 0..1 from the voice bus while a given line is really sounding, -1 when that cannot be measured
## (no line given, or no audio device as in headless runs).
func _loudness() -> float:
	if _left <= 0.0 or _player == null or not is_instance_valid(_player) or not _player.get("playing"):
		return -1.0
	var bus: int = AudioServer.get_bus_index(_player.get("bus"))
	if bus <= 0 or AudioServer.get_driver_name() == "Dummy":
		return -1.0
	return clampf((AudioServer.get_bus_peak_volume_left_db(bus, 0) - QUIET_DB) / RANGE_DB, 0.0, 1.0)
