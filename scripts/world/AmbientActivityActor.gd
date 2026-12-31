class_name AmbientActivityActor
extends Node3D
## Visual-only pooled actor. Descendants must inherit process mode; never add gameplay
## colliders, independently processing children, or self-freeing nodes.
## Adapter hooks must be allocation-free during play and reset animation/audio/FX state.
var activity_id: String = ""
var variant: int = 0  ## the site's look (livery, model); set before _on_activate

func park() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED
	_on_deactivate()
	activity_id = ""

func activate_at(id: String, placement: Transform3D) -> void:
	activity_id = id
	global_transform = placement
	reset_physics_interpolation()
	_on_activate()
	process_mode = Node.PROCESS_MODE_INHERIT
	visible = true

## Start existing animations/FX at a valid pose; do not allocate or load resources here.
func _on_activate() -> void:
	pass

## Explicitly stop audio/particles/tweens and reset mutable state before returning to pool.
func _on_deactivate() -> void:
	pass
