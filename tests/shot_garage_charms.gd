extends Node
## Dev-only: the garage Charms tab, with the garland bought and worn. Run:
## SHOT_OUT=/tmp/garage.png xvfb-run godot --path . res://tests/shot_garage_charms.tscn
func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	GameState.persistence_enabled = false
	GameState.reset_profile()
	GameState.settings["first_ride_done"] = true
	GameState.wallet_inr = 900
	GameState.progress.xp = 400
	var city: Node = (load("res://scenes/main_chennai.tscn") as PackedScene).instantiate()
	add_child(city)
	for i: int in 90:
		await get_tree().physics_frame
	GameState.buy_charm(1)
	var ui: GarageUI = city.get_node("GarageUI") as GarageUI
	ui._current_tab = "TAB_CHARMS"
	ui.open_garage()
	for i: int in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_OUT"))
	get_tree().quit()
