class_name ParticleSleep
extends Node
## Hides CPUParticles3D emitters that have nothing to show (Nov 28 device perf pass).
##
## A CPUParticles3D is drawn every frame while it is visible, emitting or not: its MultiMesh still
## goes to the GPU with every particle parked. On the player auto eight idle emitters (wheel spray,
## bow wave, smoke, flames, embers, crash sparks, dust) cost 8 draws, and 8 more in the shadow pass
## because the auto's self-shadow toggle switched them to cast shadows. This node watches the
## emitters under its parent: an emitter is shown while emitting and for one lifetime after it
## stops (so the last particles fade out), hidden otherwise. Emitters never cast shadows.
## Add it as a child of the node that owns the emitters; it collects them a frame after ready.


var emitters: Array[CPUParticles3D] = []
var _stopped_at: Dictionary = {} # emitter -> seconds since it stopped emitting

func _ready() -> void:
	name = "ParticleSleep"
	process_priority = 50
	_collect.call_deferred()

func _collect() -> void:
	emitters.clear()
	var parent: Node = get_parent()
	if parent == null:
		return
	for n: Node in parent.find_children("*", "CPUParticles3D", true, false):
		var e: CPUParticles3D = n as CPUParticles3D
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emitters.append(e)
	tick(INF)

## Visible emitters right now (tests read it).
func shown_count() -> int:
	var n: int = 0
	for e: CPUParticles3D in emitters:
		if is_instance_valid(e) and e.visible:
			n += 1
	return n

## Every frame, after the owners' own _process (process_priority 50): an emitter switched on this
## frame is shown this frame, so a one-shot burst never starts hidden.
func _process(delta: float) -> void:
	tick(delta)

func tick(elapsed: float) -> void:
	for e: CPUParticles3D in emitters:
		if not is_instance_valid(e):
			continue
		if e.emitting:
			_stopped_at[e] = 0.0
			if not e.visible:
				e.visible = true
			continue
		var since: float = float(_stopped_at.get(e, INF)) + elapsed
		_stopped_at[e] = since
		var show: bool = since <= e.lifetime / maxf(e.speed_scale, 0.01) + 0.2
		if e.visible != show:
			e.visible = show
