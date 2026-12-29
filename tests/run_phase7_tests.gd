extends Node
## Phase 7 (game UI screens, Stitch art 4A-5B) verification: UI kit, home screen, haggle card,
## ride-complete screen, level-up, pause / garage restyle, HUD hidden under menus.
## Run:  godot --headless --path . --fixed-fps 60 res://tests/run_phase7_tests.tscn

const MENU_SCENE: String = "res://scenes/main_menu.tscn"
const PASSENGER_HUD: String = "res://scenes/ui/passenger_hud.tscn"
const TOUCH_HUD: String = "res://scenes/ui/touch_hud.tscn"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	print("\n=== Namma Auto — Phase 7 tests ===")
	GameState.reset_profile()
	_test_kit()
	await _test_menu()
	var phud: PassengerHUD = (load(PASSENGER_HUD) as PackedScene).instantiate() as PassengerHUD
	add_child(phud)
	var thud: TouchHUD = (load(TOUCH_HUD) as PackedScene).instantiate() as TouchHUD
	add_child(thud)
	var ui: GarageUI = GarageUI.new()
	add_child(ui)
	await _frames(3)
	await _test_haggle(phud)
	await _test_fare(phud)
	await _test_level_up(phud)
	_test_modals(ui, phud, thud)
	_test_indicator_art(thud)
	ui.queue_free()
	phud.queue_free()
	thud.queue_free()
	await _frames(2)
	print("\n=== %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)

## Oct 31 device test: the LEFT indicator blinked to a right-pointing badge. The lit art must have
## the same silhouette as the unlit button on its own side (not the other side's).
func _test_indicator_art(t: TouchHUD) -> void:
	var left_on: Image = t._art("ind_left_on").get_image()
	var right_on: Image = t._art("ind_right_on").get_image()
	right_on.flip_x()
	var diff: int = 0
	for y: int in range(0, left_on.get_height(), 3):
		for x: int in range(0, left_on.get_width(), 3):
			var a: Color = left_on.get_pixel(x, y)
			var b: Color = right_on.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) > 0.08:
				diff += 1
	_check("Lit LEFT indicator is the lit right one mirrored (left-pointing badge)", diff < 40, "%d differing samples" % diff)
	t._on_indicator_blink(-1, true)
	var icon: TextureRect = t._buttons["IndicatorLeft"]["icon"] as TextureRect
	_check("Blinking left shows the ind_left_on cell", icon.texture == t._art("ind_left_on"))
	t._on_indicator_blink(0, false)

func _test_kit() -> void:
	_check("Shared theme is built once and cached", UIKit.theme() == UIKit.theme())
	_check("Arcade buttons reuse cached styleboxes", UIKit.button_box(UIKit.Tone.YELLOW) == UIKit.button_box(UIKit.Tone.YELLOW))
	var pressed: StyleBoxFlat = UIKit.button_box(UIKit.Tone.GREEN, "pressed")
	var normal: StyleBoxFlat = UIKit.button_box(UIKit.Tone.GREEN, "normal")
	_check("Pressed buttons drop onto their shelf (content moves down 4 px)", pressed.content_margin_top - normal.content_margin_top == UIKit.PRESS_PX and pressed.shadow_offset.y < normal.shadow_offset.y)
	_check("Rewards atlas cells resolve (coin, gift, padlock)", UIKit.reward_cell("coin").atlas != null and UIKit.reward_cell("gift").region.position.x == 256.0 and UIKit.reward_cell("lock").region.position == Vector2(512, 512))
	_check("Rank badge by level: bronze 1, silver 5, gold 9, diamond 20", UIKit.badge_for_level(1) == "badge_bronze" and UIKit.badge_for_level(5) == "badge_silver"
		and UIKit.badge_for_level(9) == "badge_gold" and UIKit.badge_for_level(20) == "badge_diamond")
	_check("Indian rupee grouping", UIKit.inr(123456) == "1,23,456" and UIKit.inr(14850) == "14,850" and UIKit.inr(500) == "500")

func _test_menu() -> void:
	var menu: MainMenu = (load(MENU_SCENE) as PackedScene).instantiate() as MainMenu
	add_child(menu)
	await _frames(4)
	_check("Home screen: driver card, rank chips, vehicle card", menu._buttons.has("profile") and menu._top_chips.get_child_count() >= 4 and menu._stats_card != null)
	_check("Home screen PLAY uses the yellow arcade style", (menu._buttons["new"] as Button).get_theme_stylebox("normal") == UIKit.button_box(UIKit.Tone.YELLOW))
	await _test_menu_screens(menu)
	menu.queue_free()
	await _frames(2)

func _test_haggle(h: PassengerHUD) -> void:
	SignalBus.haggle_started.emit({"archetype": "it_commuter", "name": "IT Commuter", "line": "Anna, podhuma?", "destination": "TIDEL Park",
		"distance_km": 6.2, "meter": 100, "offer": 80, "asks": [100, 130], "clues": PackedStringArray(["late"]), "patience": 2, "patience_max": 2}, 5.0)
	await _frames(2)
	_check("Bargain card shows the offer, asks and a clue, never odds", h._haggle.visible and h._offer_price[0].text == "₹80" and h._offer_price[1].text == "₹100" and h._haggle_clues.text != "")
	_check("Countdown ring runs down", h._haggle_ring.value < 1.0 and h._haggle_ring.value > 0.9)
	_check("Hints and toasts stay hidden while a card is up", not h._hint.visible and not h._toast.visible)
	var got: Array[int] = []
	var on_choice: Callable = func(o: int) -> void: got.append(o)
	SignalBus.haggle_choice_made.connect(on_choice)
	h._haggle_buttons[1].pressed.emit()
	SignalBus.haggle_choice_made.disconnect(on_choice)
	_check("Tapping an offer sends it and locks the buttons", got == [1] and h._haggle_buttons[0].disabled)
	SignalBus.haggle_resolved.emit({"accepted": true, "line": "Sari", "fare": 100})
	# Dec 23 tester report: with fewer prices the green button stretched over the whole card.
	for asks: Array in [[], [100]]:
		SignalBus.haggle_started.emit({"archetype": "it_commuter", "name": "IT Commuter", "line": "Anna, podhuma?", "destination": "TIDEL Park",
			"distance_km": 1.2, "meter": 100, "offer": 80, "asks": asks, "clues": PackedStringArray(), "patience": 1, "patience_max": 2, "scripted": true}, 60.0)
		await _frames(4)
		_check("Offer button keeps its height with %d prices to ask" % asks.size(), h._haggle_buttons[0].size.y <= 100.0, "%.0f px" % h._haggle_buttons[0].size.y)
		SignalBus.haggle_resolved.emit({"accepted": true, "line": "Sari", "fare": 100})

func _test_fare(h: PassengerHUD) -> void:
	SignalBus.ride_completed.emit({"stars": 4.0, "destination": "Marina Beach", "line": "Mass!", "archetype_name": "Tourist", "archetype": "tourist",
		"fare": 140, "comfort_tip": 35, "gethu_bonus": 65, "total": 240, "on_time": true})
	await _frames(90)
	_check("Ride-complete screen: 4 gold stars and 1 empty", h._fare_card.visible and h._fare_stars[3].texture == UIKit.reward_cell("star") and h._fare_stars[4].texture == UIKit.reward_cell("star_empty"))
	_check("Total rolls up to the fare", h._fare_total.text == "₹240", h._fare_total.text)
	_check("Receipt lists fare, tip, good deal and close-pass rows", h._fare_rows.get_child_count() == 5)

func _test_level_up(h: PassengerHUD) -> void:
	SignalBus.driver_level_up.emit(5, "Mylapore Regular", 250, "UNLOCK_EV")
	await _frames(2)
	_check("Level-up overlay: silver badge for Lv 5, cash + unlock rewards", h._level_up.visible and h._medal.texture == UIKit.reward_cell("badge_silver") and h._level_rewards.get_child_count() == 2)
	_check("Level-up replaces the fare card", not h._fare_card.visible)
	h._close_level_up()
	_check("COLLECT closes it and pauses the ray spin", not h._level_up.visible and not h._rays_spin.is_running())

func _test_modals(ui: GarageUI, h: PassengerHUD, t: TouchHUD) -> void:
	ui.open_pause()
	_check("Menus hide the driving HUD underneath (fewer draws)", not h._root.visible and not t._root.visible)
	_check("Pause has the big RESUME button and status chips", ui._modal_body.get_child_count() >= 6)
	ui.close_modal()
	_check("…and bring it back on close", h._root.visible and t._root.visible)
	ui.open_garage()
	_check("Garage items are tiles with arcade buttons", ui._modal_body.get_child(ui._modal_body.get_child_count() - 1) is PanelContainer)
	ui.close_modal()

func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame

## Nov 4 device feedback: card over the auto, no way to pick an auto, Lv padlocks, stale wallet.
func _test_menu_screens(menu: MainMenu) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var ticker_y: float = (menu._root.get_node("Ticker") as Control).position.y
	_check("Menu column ends above the ticker", menu._menu.get_global_rect().end.y <= ticker_y)
	_check("Auto card sits at the foot of the stage, clear of the auto band", menu._stats_card.position.y > 300.0 and menu._stats_card.get_global_rect().end.y <= ticker_y)
	_check("Auto card does not touch the menu column", not menu._stats_card.get_global_rect().intersects(menu._menu.get_global_rect()))
	_check("Comfort bar: the smoother auto scores higher", MainMenu.comfort_score(GameState.base_stats("madras_king_deluxe").comfort_damping) > MainMenu.comfort_score(GameState.base_stats("singara_classic").comfort_damping))
	GameState.reset_profile()
	GameState.wallet_inr = 2400
	menu._refresh_status()
	# GlitchTip 8761045: a button that rebuilds its own card must outlive the tap that pressed it.
	var arrow: Button = null
	for b: Node in menu._stats_card.find_children("*", "Button", true, false):
		if (b as Button).text == "◀":
			arrow = b as Button
	arrow.pressed.emit()
	_check("A tapped button stays in the tree until the tap is over", arrow.is_inside_tree() and not arrow.is_visible_in_tree())
	menu._shown_vehicle = GameState.active_vehicle
	menu._refresh_status()
	menu.browse_vehicle(1)
	_check("Browsing shows the next auto without changing what you drive", menu._shown_vehicle == "madras_king_deluxe" and GameState.active_vehicle == "singara_classic")
	_check("A showroom auto wears none of your crash damage", menu._body.get("show_damage") == false)
	menu.take_shown_vehicle()
	_check("Buying from the menu makes it the active auto and updates the wallet chip", GameState.active_vehicle == "madras_king_deluxe" and UIKit.chip_value(menu._top_chips.get_child(0) as HBoxContainer).text == "₹1,000")
	menu.browse_vehicle(1)
	_check("Locked EV shows a level, not a price", (menu._buttons["vehicle_action"] as Button).disabled and (menu._buttons["vehicle_action"] as Button).text.contains("5"))
	menu.browse_vehicle(1)
	GameState.condition = 55.0
	GameState.fuel_level = 2.0
	GameState.select_vehicle("singara_classic")
	GameState.condition = 80.0
	GameState.select_vehicle("madras_king_deluxe")
	_check("Damage and fuel stay with their auto: swapping neither repairs nor refuels", GameState.condition == 55.0 and GameState.fuel_level == 2.0)
	GameState.reset_profile()
	menu._shown_vehicle = GameState.active_vehicle
	menu._refresh_status()
	menu.open_profile()
	menu.close_panel()
	await _frames(1)
	menu.open_achievements()
	await _frames(1) # the last panel's controls are freed at the end of the frame
	_check("Achievements panel lists every achievement", menu._panel_body.find_children("*", "GridContainer", true, false).size() == RewardsEngine.ACHIEVEMENT_CATEGORIES.size())
	menu.close_panel()
	var missing: Array[String] = []
	for id: String in RewardsEngine.ACHIEVEMENTS:
		var a: Dictionary = RewardsEngine.ACHIEVEMENTS[id]
		if not RewardsEngine.ACHIEVEMENT_CATEGORIES.has(str(a["cat"])) or tr(RewardsEngine.title_key(id)) != str(a["title"]) or tr(RewardsEngine.desc_key(id)) != str(a["desc"]):
			missing.append(id)
	_check("Every achievement has a category and en/ta strings", missing.is_empty())

func _check(test_name: String, ok: bool, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("  PASS  ", test_name, ("  (" + detail + ")") if detail != "" else "")
	else:
		_failed += 1
		printerr("  FAIL  ", test_name, ("  (" + detail + ")") if detail != "" else "")
