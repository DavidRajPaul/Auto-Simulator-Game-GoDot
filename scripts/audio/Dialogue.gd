class_name Dialogue
extends RefCounted
## Is anyone speaking right now? (Dec 1 owner: "make sure all the sounds like dialogues or the
## ambient sounds are audible".) Voice lines play on plain 2D players at -16 LUFS; the city bed,
## rain, a storm and the engine can still cover a quiet word on a phone speaker. Every voice
## source reports here (`QuestStory`, `SavariVoice`), and the beds (`AmbienceAudio`,
## `VehicleAudio`) dip by `duck_db()` while a line plays, the way films and games duck music
## under dialogue. Static, like `Haptics`: no node paths between subsystems.

## How far beds dip under speech (dB) and how fast they move (1 - exp(-k * delta)).
const AMBIENCE_DUCK_DB: float = -7.0
const ENGINE_DUCK_DB: float = -5.0
const DUCK_K: float = 10.0

static var _talking: Dictionary = {} # source -> true
static var _amount: float = 0.0       # 0 = no duck .. 1 = full duck
static var _last_frame: int = -1

## A voice source starts / stops speaking.
static func set_talking(source: StringName, on: bool) -> void:
	if on:
		_talking[source] = true
	else:
		_talking.erase(source)

static func talking() -> bool:
	return not _talking.is_empty()

## Eased 0..1 duck amount; advance once per frame (several listeners call it).
static func amount(delta: float) -> float:
	var f: int = Engine.get_process_frames()
	if f != _last_frame:
		_last_frame = f
		_amount = lerpf(_amount, 1.0 if talking() else 0.0, 1.0 - exp(-DUCK_K * delta))
	return _amount

static func reset() -> void:
	_talking.clear()
	_amount = 0.0
