class_name TutorialOffer
extends CanvasLayer
## First launch: "New to driving an auto?" with Teach me / Skip (Dec 23 tester feedback: players
## did not realise they were in a tutorial). Pauses the game until answered.

signal answered(teach: bool)

var yes_button: Button
var no_button: Button
var _was_paused: bool = false

func _ready() -> void:
	name = "TutorialOffer"
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("blocking_dialog") # GarageUI: the back button does not open Pause under it
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UIKit.theme()
	add_child(root)
	var dim: ColorRect = UIKit.backdrop()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card: PanelContainer = UIKit.card()
	center.add_child(card)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)
	var title: Label = UIKit.label(tr("TUT_OFFER_TITLE"), 34, UIKit.YELLOW, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var body: Label = UIKit.label(tr("TUT_OFFER_BODY"), 22)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(600, 0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(body)
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	no_button = UIKit.button(tr("TUT_OFFER_NO"), UIKit.Tone.PURPLE, _answer.bind(false), 22)
	no_button.custom_minimum_size = Vector2(280, 68)
	row.add_child(no_button)
	yes_button = UIKit.button(tr("TUT_OFFER_YES"), UIKit.Tone.GREEN, _answer.bind(true), 26)
	yes_button.custom_minimum_size = Vector2(280, 68)
	row.add_child(yes_button)
	_was_paused = get_tree().paused
	get_tree().paused = true
	SignalBus.ui_modal_changed.emit(true)
	UIKit.pop_in(card, 0.0, 0.25)

## Take the card down and let the game run again (idempotent).
func close() -> void:
	if is_queued_for_deletion():
		return
	remove_from_group("blocking_dialog")
	get_tree().paused = _was_paused
	SignalBus.ui_modal_changed.emit(false)
	queue_free()

func _answer(teach: bool) -> void:
	if is_queued_for_deletion():
		return
	close()
	answered.emit(teach)
