extends Node
## Dev-only: the Settings screen with the "Best for this phone" line. Run:
## SHOT_OUT=/tmp/settings.png xvfb-run godot --path . res://tests/shot_settings_tier.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.persistence_enabled = false
	var menu: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	for i: int in 40:
		await get_tree().process_frame
	menu.call("open_settings")
	for i: int in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT"))
	get_tree().quit()
