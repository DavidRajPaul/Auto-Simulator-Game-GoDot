class_name TouchHUD
extends CanvasLayer
## Mobile controls + dashboard. Touch input is converted into InputMap actions
## (Input.action_press), so the vehicle never knows whether it is driven by touch,
## keyboard or a test. Display data arrives only through SignalBus.
##
## Layout follows the usual Indian driving-sim phone layout: steer buttons bottom-left,
## brake + gas pedals bottom-right, gear / horn / camera top-left, pause top-right and the
## speedometer, mini-map and LPG gauge along the bottom centre.
##
## Touch handling is done here, per finger, straight from InputEventScreenTouch/Drag:
##  * a press acts on the touch-down event (no waiting for release, no mouse emulation);
##  * every button has a padded hit area, so a thumb that lands between buttons still hits one;
##  * a finger can slide from gas to brake, or left to right, without lifting.
## The TouchScreenButton nodes stay only as inert markers (tests check their visibility).

const STEER_DRAG_RANGE_PX: float = 140.0
const AMBER: Color = Color(1.0, 0.72, 0.1)
const PANEL_DARK: Color = Color(0.05, 0.05, 0.05, 0.55)
const ICON_ATLAS: String = "res://assets/ui/controls_atlas.png"
const ICON_CELL: int = 128
## Icon indices in assets/ui/controls_atlas.png (tools/art/make_ui_icons.py).
const ICONS: Dictionary = {"accel": 0, "brake": 1, "handbrake": 2, "horn": 3, "ind_left": 4, "ind_right": 5,
	"gear_d": 6, "gear_r": 7, "kick": 8, "camera": 9, "wiper": 10, "handlebar": 11}
const INDICATOR_ON: Color = Color(0.2, 0.85, 0.3, 0.95)
const INDICATOR_OFF: Color = Color(0.18, 0.2, 0.22, 0.7)
## Extra touch margin around each button (px). Half the usual gap, so neighbours never fight.
const HIT_PAD: float = 18.0
## Buttons a finger may slide onto and off without lifting (held controls only).
const SLIDEABLE: Array[String] = ["Accelerate", "Brake", "SteerLeft", "SteerRight"]
const PRESSED_TINT: Color = Color(1.45, 1.45, 1.45)
## Game art (tools/art/import_game_art.py): one 1536x768 atlas, 192 px cells, so every button
## icon batches into the same 2D draw. Falls back to the old icon atlas + panels if missing.
const ART_ATLAS: String = "res://assets/ui/controls_v2.png"
const ART_CELL: int = 192
const ART_COLS: int = 8
const ART_CELLS: Dictionary = {"steer_left": 0, "steer_left_p": 1, "steer_right": 2, "steer_right_p": 3,
	"gas": 4, "gas_p": 5, "brake": 6, "brake_p": 7, "gear_d": 8, "gear_d_p": 9, "gear_r": 10, "gear_r_p": 11,
	"horn": 12, "horn_p": 13, "air_horn": 14, "air_horn_p": 15, "camera": 16, "camera_p": 17,
	"ind_left": 18, "ind_left_on": 19, "ind_right": 20, "ind_right_on": 21, "handbrake": 22, "handbrake_p": 23,
	"kick": 24, "kick_p": 25, "wiper": 26, "wiper_p": 27, "pause": 28, "pause_p": 29, "ripple": 30}
## Button -> art cell base name ("<base>" normal, "<base>_p" pressed).
const BUTTON_ART: Dictionary = {"SteerLeft": "steer_left", "SteerRight": "steer_right", "Accelerate": "gas",
	"Brake": "brake", "Gear": "gear_d", "Handbrake": "handbrake", "Horn": "horn", "Camera": "camera",
	"KickStart": "kick", "Wiper": "wiper", "IndicatorLeft": "ind_left", "IndicatorRight": "ind_right"}
const RIPPLE_SECONDS: float = 0.28
## Dashboard / meter / banner art (3 series), one 2048x1024 atlas. Mirrors HUD_SLOTS in
## tools/art/import_game_art.py.
const HUD_ATLAS: String = "res://assets/ui/hud_v2.png"
const HUD_REGIONS: Dictionary = {
	"speedo": Rect2(0, 0, 512, 512), "lpg": Rect2(512, 0, 384, 384), "map_frame": Rect2(896, 0, 512, 512),
	"burst": Rect2(1408, 0, 512, 512), "needle": Rect2(0, 512, 128, 512), "meter_hire": Rect2(128, 512, 512, 256),
	"meter_fare": Rect2(640, 512, 512, 256), "pin_player": Rect2(1152, 512, 128, 128), "pin_rider": Rect2(1280, 512, 128, 128),
	"pin_lpg": Rect2(1408, 512, 128, 128), "banner_yellow": Rect2(128, 784, 640, 120), "banner_red": Rect2(768, 784, 640, 120),
	"banner_green": Rect2(1408, 784, 640, 120)}
## Needle sweep measured on the painted dials: 0 km/h / Empty at -122°, 80 km/h / Full at +122°.
const NEEDLE_SWEEP_DEG: float = 122.0
## Where the meter's dark display sits inside the meter_fare cell (fractions of the cell).
const METER_DISPLAY: Rect2 = Rect2(0.36, 0.36, 0.46, 0.40)
enum Tone { BONUS, WARN, GOOD }

var steer_value: float = 0.0
var wiper_on: bool = false

var _root: Control
## Draw-order layers: every panel first, then every label. Interleaving them broke 2D
## batching and cost ~55 draw calls on the compatibility renderer.
var _panels: Control
var _icons: Control
var _texts: Control
var _icon_tex: Texture2D
var gear: int = 1
var indicator: int = 0
var _steer_zone: Panel
var _handlebar: HandlebarDial
var _steer_touch_index: int = -1
var _steer_touch_origin_x: float = 0.0
var _speed_label: Label
var _meter_label: Label
var _lpg_bar: ProgressBar
var _status_label: Label
var _status_timer: float = 0.0
var _buttons: Dictionary = {} # name -> {panel, touch, label, icon, action}
var _ride_fare: int = -1 # -1 = meter flag up (FOR HIRE)
## Banner repeated while the engine is stopped: flooded (water) or switched off (tutorial).
var _stall_text: String = "Engine flooded! Tap KICK"
## 0 handlebar drag, 1 arrow buttons (default), 2 tilt (GameState.settings.control_scheme).
var _warned_sev: float = 0.0
var control_scheme: int = 1
## finger index -> button name it is holding.
var _fingers: Dictionary = {}
## button name -> number of fingers holding it.
var _held: Dictionary = {}
var _dash: Dashboard
var _art_tex: Texture2D
var _art_cache: Dictionary = {} # cell name -> AtlasTexture
var _ripple: TextureRect
var _hud_tex: Texture2D
var _speed_face: TextureRect
var _speed_needle: TextureRect
var _lpg_face: TextureRect
var _lpg_needle: TextureRect
var _meter: TextureRect
var _banner: NinePatchRect
var _burst: TextureRect
var _burst_tween: Tween
var _ripple_tween: Tween
## Quick taps can press and release inside one frame, and readers that poll
## is_action_just_pressed (camera, gear, indicators) would miss them. Every press is held for
## at least MIN_HOLD_FRAMES process frames; early releases wait here: action -> release frame.
const MIN_HOLD_FRAMES: int = 3
var _pressed_at: Dictionary = {}
var _late_release: Dictionary = {}

## Speedometer + LPG dial, drawn in one Control (a handful of 2D draw calls).
class Dashboard:
	extends Control
	var speed_kmh: float = 0.0
	var max_kmh: float = 80.0
	var lpg: float = 1.0
	var speed_centre: Vector2 = Vector2.ZERO
	var speed_radius: float = 70.0
	var fuel_centre: Vector2 = Vector2.ZERO
	var fuel_radius: float = 48.0

	func _draw() -> void:
		_dial(speed_centre, speed_radius, clampf(speed_kmh / max_kmh, 0.0, 1.0), Color(1.0, 0.72, 0.1), 8)
		_dial(fuel_centre, fuel_radius, clampf(lpg, 0.0, 1.0), Color(0.3, 0.85, 0.4) if lpg > 0.2 else Color(0.95, 0.25, 0.2), 4)

	func _dial(c: Vector2, r: float, t: float, accent: Color, ticks: int) -> void:
		var a0: float = deg_to_rad(135.0)
		var a1: float = deg_to_rad(405.0)
		draw_circle(c, r, Color(0.04, 0.04, 0.05, 0.82))
		draw_arc(c, r - 3.0, a0, a1, 40, Color(1, 1, 1, 0.85), 3.0, true)
		draw_arc(c, r - 10.0, a0, lerpf(a0, a1, t), 32, accent, 6.0, true)
		for i: int in ticks + 1:
			var a: float = lerpf(a0, a1, float(i) / float(ticks))
			var d: Vector2 = Vector2(cos(a), sin(a))
			draw_line(c + d * (r - 18.0), c + d * (r - 6.0), Color(1, 1, 1, 0.8), 2.0, true)
		var na: float = lerpf(a0, a1, t)
		draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 16.0), Color(0.95, 0.2, 0.15), 3.0, true)
		draw_circle(c, 5.0, Color(0.9, 0.9, 0.9))

func _ready() -> void:
	layer = 10
	# Deliver every touch event the moment it arrives instead of merging them per frame.
	Input.use_accumulated_input = false
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	for layer_name: String in ["Panels", "Icons", "Texts"]:
		var c: Control = Control.new()
		c.name = layer_name
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(c)
	_panels = _root.get_node("Panels") as Control
	_icons = _root.get_node("Icons") as Control
	_texts = _root.get_node("Texts") as Control
	_icon_tex = load(ICON_ATLAS) as Texture2D
	_build_dashboard()
	_build_controls()
	_apply_art()
	_apply_hud_art()
	get_viewport().size_changed.connect(_layout)
	_layout()
	SignalBus.telemetry_updated.connect(_on_telemetry)
	SignalBus.engine_stalled_in_water.connect(_on_stalled)
	SignalBus.flood_restart_blocked.connect(func() -> void: _flash("Engine submerged! Tap RESCUE to tow out.", 3.0, Tone.WARN))
	SignalBus.teleport_requested.connect(func(_xform: Transform3D) -> void:
		_set_button_visible("FloodRescue", false))
	SignalBus.kick_start_attempt.connect(_on_kick_attempt)
	SignalBus.kick_timed.connect(func(good: bool) -> void:
		if not good:
			_flash("Too fast/slow — kick... kick... kick", 1.2, Tone.WARN))
	SignalBus.engine_restarted.connect(func() -> void: _flash("Engine started — vaanga po!", 2.0, Tone.GOOD))
	SignalBus.camera_mode_changed.connect(func(mode_name: String) -> void: _flash("Camera: " + mode_name, 1.2))
	SignalBus.settings_changed.connect(func(st: Dictionary) -> void: set_control_scheme(int(st.get("control_scheme", 1))))
	# Smoke, then fire (DamageFX): warn once as the auto crosses each stage.
	SignalBus.condition_changed.connect(func(c: float) -> void:
		var sev: float = 1.0 - c / 100.0
		if sev >= DamageFX.FIRE_FROM and _warned_sev < DamageFX.FIRE_FROM and c > 0.0:
			_flash(tr("ENGINE_FIRE"), 4.0, Tone.WARN)
		elif sev >= DamageFX.SMOKE_FROM and _warned_sev < DamageFX.SMOKE_FROM:
			_flash(tr("ENGINE_SMOKING"), 3.5, Tone.WARN)
		_warned_sev = sev)
	set_control_scheme(int(GameState.settings.get("control_scheme", 1)))
	SignalBus.ride_updated.connect(func(info: Dictionary) -> void: _ride_fare = int(info["fare"]))
	SignalBus.ride_completed.connect(func(_b: Dictionary) -> void: _ride_fare = -1)
	SignalBus.ride_abandoned.connect(func(_l: String) -> void: _ride_fare = -1)
	SignalBus.lpg_empty.connect(func() -> void: _flash("Fuel empty! Tow to the nearest bunk.", 4.0, Tone.WARN))
	SignalBus.fuel_low.connect(func(_level: float, _capacity: float) -> void: _flash("Fuel low! Head to the nearest bunk.", 4.0, Tone.WARN))
	SignalBus.gear_changed.connect(_on_gear_changed)
	SignalBus.gear_change_refused.connect(func() -> void: _flash(tr("STOP_TO_SHIFT"), 1.5, Tone.WARN))
	SignalBus.indicator_blink.connect(_on_indicator_blink)
	SignalBus.indicator_changed.connect(func(d: int) -> void:
		indicator = d
		_on_indicator_blink(d, d != 0))
	SignalBus.signalled_turn.connect(func(_d: int) -> void: _flash(tr("SIGNAL_SIR"), 1.4))
	SignalBus.engine_restarted.connect(func() -> void: _set_button_visible("KickStart", false))
	SignalBus.engine_switched_off.connect(func() -> void:
		_stall_text = tr("ENGINE_OFF_KICK")
		_flash(_stall_text, 3.0, Tone.WARN)
		_set_button_visible("KickStart", true))
	SignalBus.tutorial_highlight.connect(_on_tutorial_highlight)
	# A ribbon still up when the tutorial starts would sit on top of the coach strip.
	SignalBus.tutorial_step_started.connect(func(_i: Dictionary) -> void: _show_banner("", Tone.BONUS))
	SignalBus.weather_changed.connect(func(_r: bool) -> void: _refresh_wiper_visibility())
	_set_button_visible("KickStart", false)
	_set_button_visible("FloodRescue", false)
	_refresh_wiper_visibility()
	SignalBus.ui_modal_changed.connect(func(open: bool) -> void:
		_root.visible = not open
		if open:
			release_all())
	# The full map pauses the tree, so this HUD never sees the gas finger lift while it is open:
	# let go of everything now, or the auto would shoot off when the map closes.
	SignalBus.full_map_state_changed.connect(func(open: bool) -> void:
		if open:
			release_all())

func _process(delta: float) -> void:
	var now: int = Engine.get_process_frames()
	for a: String in _late_release.keys():
		if now >= int(_late_release[a]):
			_late_release.erase(a)
			Input.action_release(a)
	if _status_timer > 0.0:
		_status_timer -= delta
		if _status_timer <= 0.0:
			_status_label.text = ""
			if _banner != null:
				_banner.visible = false
	if control_scheme == 2:
		_tilt_steer(delta)
	if Input.is_action_just_pressed("wiper_toggle"):
		_toggle_wiper()
	_handlebar.steer = steer_value

func _notification(what: int) -> void:
	# A finger lifted while the app was in the background never sends its release.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		release_all()
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_WM_SIZE_CHANGED:
		recalibrate_tilt()

# --- Building --------------------------------------------------------------

func _build_dashboard() -> void:
	_dash = Dashboard.new()
	_dash.name = "Dashboard"
	_dash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panels.add_child(_dash)
	_speed_label = _make_label("0", 30, Color.WHITE)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_label = _make_label("METER\nFOR HIRE", 24, AMBER)
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label = _make_label("", 30, Color(1.0, 0.9, 0.3))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kmh: Label = _make_label("km/h", 14, Color(1, 1, 1, 0.75), false)
	kmh.name = "KmhCaption"
	kmh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lpg: Label = _make_label("LPG", 14, Color(1, 1, 1, 0.75), false)
	lpg.name = "LpgCaption"
	lpg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# The dial shows the level; the bar is kept for code that reads it.
	_lpg_bar = ProgressBar.new()
	_lpg_bar.name = "LPGBar"
	_lpg_bar.max_value = 1.0
	_lpg_bar.step = 0.001
	_lpg_bar.value = 1.0
	_lpg_bar.show_percentage = false
	_lpg_bar.visible = false
	_lpg_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panels.add_child(_lpg_bar)

func _build_controls() -> void:
	_steer_zone = _make_panel("SteerZone", PANEL_DARK)
	_handlebar = HandlebarDial.new()
	_handlebar.name = "Handlebar"
	_steer_zone.add_child(_handlebar)
	var hint: Label = _make_label("◀  drag to steer  ▶", 18, Color(1, 1, 1, 0.7), false)
	hint.name = "SteerHint"
	_add_button("Accelerate", "", "accelerate", Color(0.12, 0.5, 0.18, 0.78), "accel")
	_add_button("Brake", "", "brake", Color(0.68, 0.12, 0.1, 0.78), "brake")
	_add_button("Gear", "", "gear_toggle", Color(0.16, 0.18, 0.22, 0.8), "gear_d")
	_add_button("Handbrake", "", "handbrake", Color(0.3, 0.3, 0.3, 0.7), "handbrake")
	_add_button("Horn", "", "horn", Color(0.95, 0.7, 0.05, 0.82), "horn")
	_add_button("IndicatorLeft", "", "indicator_left", INDICATOR_OFF, "ind_left")
	_add_button("IndicatorRight", "", "indicator_right", INDICATOR_OFF, "ind_right")
	_add_button("KickStart", "KICK", "kick_start", Color(0.55, 0.36, 0.1, 0.9), "kick")
	_add_button("FloodRescue", "RESCUE", "", Color(0.6, 0.2, 0.13, 0.92))
	_add_button("Camera", "", "camera_cycle", Color(0.2, 0.2, 0.45, 0.7), "camera")
	_add_button("Wiper", "", "", Color(0.2, 0.35, 0.45, 0.7), "wiper")
	_add_button("SteerLeft", "◀", "steer_left", Color(0.2, 0.2, 0.24, 0.72))
	_add_button("SteerRight", "▶", "steer_right", Color(0.2, 0.2, 0.24, 0.72))

func _add_button(button_name: String, text: String, action: String, colour: Color, icon: String = "") -> void:
	var panel: Panel = _make_panel(button_name + "Panel", colour)
	var sb: StyleBoxFlat = panel.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = Color(1, 1, 1, 0.35)
	sb.set_border_width_all(2)
	var icon_rect: TextureRect = null
	if icon != "":
		icon_rect = TextureRect.new()
		icon_rect.name = button_name + "Icon"
		icon_rect.texture = _icon(icon)
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icons.add_child(icon_rect)
	var label: Label = _make_label(text, 16 if icon != "" else 44, Color.WHITE, false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM if icon != "" else VERTICAL_ALIGNMENT_CENTER
	# Inert marker: input is handled in _input() so a press acts on touch-down.
	var touch: TouchScreenButton = TouchScreenButton.new()
	touch.name = button_name
	add_child(touch)
	_buttons[button_name] = {"panel": panel, "touch": touch, "label": label, "icon": icon_rect, "action": action}

func _icon(icon_name: String) -> AtlasTexture:
	var idx: int = int(ICONS[icon_name])
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = _icon_tex
	at.region = Rect2((idx % 8) * ICON_CELL, (idx / 8) * ICON_CELL, ICON_CELL, ICON_CELL)
	return at

func _set_button_visible(button_name: String, on: bool) -> void:
	var e: Dictionary = _buttons[button_name]
	(e["panel"] as Panel).visible = on
	(e["label"] as Label).visible = on
	(e["touch"] as TouchScreenButton).visible = on
	if e["icon"] != null:
		(e["icon"] as TextureRect).visible = on
	if not on:
		_force_release(button_name)

func _make_panel(panel_name: String, colour: Color) -> Panel:
	var p: Panel = Panel.new()
	p.name = panel_name
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = colour
	sb.set_corner_radius_all(16)
	p.add_theme_stylebox_override("panel", sb)
	_panels.add_child(p)
	return p

func _make_label(text: String, size: int, colour: Color, outline: bool = true) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	if outline:
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texts.add_child(l)
	return l

# --- Layout ------------------------------------------------------------------

## Screen-space insets for notches / rounded corners, in canvas units.
func _safe_margins() -> Vector4:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var screen: Vector2 = Vector2(DisplayServer.screen_get_size())
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.x <= 0.0 or safe.size.x <= 0 or OS.get_name() != "Android":
		return Vector4.ZERO
	var k: Vector2 = vp / screen
	return Vector4(safe.position.x * k.x, safe.position.y * k.y,
		(screen.x - safe.end.x) * k.x, (screen.y - safe.end.y) * k.y)

## Right edge of the top-left button row (gear, horn, camera, indicators), for panels that share
## the top of the screen (PassengerHUD's ride strip keeps clear of it).
static var top_left_end_x: float = 0.0
## Top edge and right edge of the bottom-left steer pair, for panels on the left kerb (QuestHUD
## keeps its card above them: Nov 25 device report, the quest card hid both steer buttons).
static var steer_top_y: float = INF
static var steer_end_x: float = 0.0

func _layout() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var safe: Vector4 = _safe_margins()
	var ml: float = 26.0 + safe.x
	var mt: float = 20.0 + safe.y
	var mr: float = 26.0 + safe.z
	var mb: float = 22.0 + safe.w
	var g: float = 14.0 # gap between controls
	var b: float = base_button_size(vp, ml, mr, g)

	# Bottom-left: two big steer buttons, indicators just above them.
	var sl: Rect2 = Rect2(ml, vp.y - mb - b * 1.5, b * 1.3, b * 1.5)
	var sr: Rect2 = Rect2(sl.end.x + g, sl.position.y, b * 1.3, b * 1.5)
	_place_button("SteerLeft", sl)
	_place_button("SteerRight", sr)
	# Drag-to-steer zone (scheme 0) covers the same area.
	var steer: Rect2 = Rect2(sl.position, Vector2(sr.end.x - sl.position.x, sl.size.y))
	steer_top_y = sl.position.y
	steer_end_x = sr.end.x
	_place(_steer_zone, steer)
	_handlebar.size = steer.size
	_handlebar.position = Vector2.ZERO
	var hint: Label = _texts.get_node("SteerHint") as Label
	# Above the bar, centred: the steering column runs down the middle of the lower half.
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(steer.size.x, hint.size.y)
	hint.position = steer.position + Vector2(0.0, steer.size.y * 0.04)

	# Bottom-right: tall gas pedal at the edge, wider brake pedal beside it, handbrake further in.
	var accel: Rect2 = Rect2(vp.x - mr - b * 1.0, vp.y - mb - b * 1.95, b * 1.0, b * 1.95)
	var brake: Rect2 = Rect2(accel.position.x - g - b * 1.15, vp.y - mb - b * 1.5, b * 1.15, b * 1.5)
	var hbrake: Rect2 = Rect2(brake.position.x - g - b * 0.75, vp.y - mb - b * 0.75, b * 0.75, b * 0.75)
	_place_button("Accelerate", accel)
	_place_button("Brake", brake)
	_place_button("Handbrake", hbrake)
	_place_button("KickStart", Rect2(hbrake.position.x, hbrake.position.y - g - b * 0.8, b * 0.75, b * 0.8))
	_place_button("FloodRescue", Rect2(hbrake.position.x + b * 0.8, hbrake.position.y - g - b * 0.8, b * 1.1, b * 0.8))

	# Top-left: D/R gear, horn, camera; wiper under the gear.
	var s: float = b * 0.78
	var gear_r: Rect2 = Rect2(ml, mt, s, s * 1.15)
	_place_button("Gear", gear_r)
	_place_button("Horn", Rect2(gear_r.end.x + g, mt, s * 1.1, s * 1.15))
	var cam: Rect2 = Rect2(gear_r.end.x + g * 2.0 + s * 1.1, mt, s, s * 0.8)
	_place_button("Camera", cam)
	# Indicators: a separate pair on the top row so they never look like steering.
	_place_button("IndicatorLeft", Rect2(cam.end.x + g * 2.0, mt, s * 0.85, s * 0.8))
	_place_button("IndicatorRight", Rect2(cam.end.x + g * 2.5 + s * 0.85, mt, s * 0.85, s * 0.8))
	top_left_end_x = cam.end.x + g * 2.5 + s * 1.7
	_place_button("Wiper", Rect2(ml, gear_r.end.y + g, s, s * 0.8))

	# Bottom centre: speedometer | mini-map (PassengerHUD) | LPG dial.
	# The painted ring (MiniMap) reaches ~17% past the map edge; keep the dials clear of it.
	var map_half: float = PassengerHUD.MINIMAP_SIZE * 0.5 * 1.17
	var cx: float = vp.x * 0.5
	var r_speed: float = clampf(b * 0.62, 48.0, 84.0)
	var r_fuel: float = r_speed * 0.68
	_dash.speed_centre = Vector2(cx - map_half - g - r_speed, vp.y - mb - r_speed)
	_dash.fuel_centre = Vector2(cx + map_half + g + r_fuel, vp.y - mb - r_fuel)
	_dash.speed_radius = r_speed
	_dash.fuel_radius = r_fuel
	_dash.queue_redraw()
	_speed_label.position = _dash.speed_centre + Vector2(-r_speed, r_speed * 0.18)
	_speed_label.size = Vector2(r_speed * 2.0, 40.0)
	var kmh: Label = _texts.get_node("KmhCaption") as Label
	kmh.position = _dash.speed_centre + Vector2(-r_speed, r_speed * 0.62)
	kmh.size = Vector2(r_speed * 2.0, 20.0)
	var lpg: Label = _texts.get_node("LpgCaption") as Label
	lpg.position = _dash.fuel_centre + Vector2(-r_fuel, r_fuel * 0.35)
	lpg.size = Vector2(r_fuel * 2.0, 20.0)

	# Meter flag sits under the wallet on the right.
	_meter_label.position = Vector2(vp.x - mr - 240.0, 180.0 + safe.y)
	_meter_label.size = Vector2(240.0, 64.0)
	_status_label.position = Vector2(0.0, vp.y * 0.22)
	_status_label.size = Vector2(vp.x, 50.0)
	_layout_hud_art()

## Base button size. Tablets used to get oversized, overlapping controls: the layout keeps its
## width (stretch "expand"), so a 4:3 / 16:10 screen is just *taller* and a height-based size grew
## by up to 40 %. Now: (1) size from the 16:9-equivalent height, (2) on a real device cap the
## physical size (~1.5 cm base, steer buttons ~2 cm wide) so a 10" tablet isn't all buttons,
## (3) shrink until the steer pair, the dashboard (speedo | map | LPG) and the pedals can't touch.
const MAX_BUTTON_IN: float = 0.6
func base_button_size(vp: Vector2, ml: float, mr: float, g: float) -> float:
	var h169: float = minf(vp.y, vp.x * 9.0 / 16.0)
	var b: float = clampf(h169 * 0.165, 64.0, 128.0)
	if OS.has_feature("mobile"):
		var dpi: float = float(DisplayServer.screen_get_dpi())
		var win: Vector2 = Vector2(DisplayServer.window_get_size())
		var px_per_unit: float = win.x / maxf(vp.x, 1.0)
		if dpi > 0.0 and px_per_unit > 0.0:
			b = minf(b, MAX_BUTTON_IN * dpi / px_per_unit)
	var map_half: float = PassengerHUD.MINIMAP_SIZE * 0.5 * 1.17
	var cx: float = vp.x * 0.5
	for i: int in 12:
		var r_speed: float = clampf(b * 0.62, 48.0, 84.0)
		var r_fuel: float = r_speed * 0.68
		var left_end: float = ml + b * 1.3 * 2.0 + g
		var right_start: float = vp.x - mr - (b * 1.0 + g + b * 1.15 + g + b * 0.75)
		var dash_l: float = cx - map_half - g - r_speed * 2.0 * 1.12
		var dash_r: float = cx + map_half + g + r_fuel * 2.0 * 1.15
		if left_end + g <= dash_l and dash_r + g <= right_start:
			break
		b *= 0.92
	return maxf(b, 56.0)

func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size

func _place_button(button_name: String, r: Rect2) -> void:
	var entry: Dictionary = _buttons[button_name]
	_place(entry["panel"] as Panel, r)
	var lbl: Label = entry["label"] as Label
	lbl.position = r.position
	lbl.size = r.size
	var t: TouchScreenButton = entry["touch"] as TouchScreenButton
	t.position = r.position
	if entry.has("art") and entry["icon"] != null:
		var art_ic: TextureRect = entry["icon"] as TextureRect
		art_ic.position = r.position
		art_ic.size = r.size
	elif entry["icon"] != null:
		var ic: TextureRect = entry["icon"] as TextureRect
		var has_text: bool = lbl.text != ""
		var side: float = minf(r.size.x, r.size.y) * (0.6 if has_text else 0.7)
		ic.size = Vector2(side, side)
		ic.position = r.position + Vector2((r.size.x - side) * 0.5, (r.size.y - side) * (0.35 if has_text else 0.5))
		lbl.position.y -= 6.0

# --- Touch input (per finger, acts on touch-down) ----------------------------

func set_control_scheme(scheme: int) -> void:
	control_scheme = clampi(scheme, 0, 2)
	var drag: bool = control_scheme == 0
	_steer_zone.visible = control_scheme != 1 # tilt shows the bar as a live indicator
	for n: String in ["SteerLeft", "SteerRight"]:
		var e: Dictionary = _buttons[n]
		var on: bool = control_scheme == 1
		(e["panel"] as Panel).visible = on
		(e["label"] as Label).visible = on
		(e["touch"] as TouchScreenButton).visible = on
		if e["icon"] != null:
			(e["icon"] as TextureRect).visible = on
		if not on:
			_force_release(n)
	var hint: Label = _texts.get_node("SteerHint") as Label
	hint.visible = control_scheme != 1
	hint.text = tr("STEER_HINT_DRAG") if drag else tr("STEER_HINT_TILT")
	if not drag:
		_steer_touch_index = -1
	if control_scheme != 2:
		set_steer(0.0)
	recalibrate_tilt()

## Which visible button is under `pos` (padded hit areas; the closest centre wins).
func button_at(pos: Vector2) -> String:
	var best: String = ""
	var best_d: float = INF
	for n: String in _buttons:
		var e: Dictionary = _buttons[n]
		var p: Panel = e["panel"] as Panel
		if not p.visible:
			continue
		var r: Rect2 = Rect2(p.position, p.size)
		if not r.grow(HIT_PAD).has_point(pos):
			continue
		var d: float = pos.distance_squared_to(r.get_center())
		if r.has_point(pos):
			d *= 0.25 # a direct hit beats a padded neighbour
		if d < best_d:
			best_d = d
			best = n
	return best

func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		if st.pressed:
			_touch_down(st.index, st.position)
		else:
			_touch_up(st.index)
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_touch_move(sd.index, sd.position)

func _touch_down(index: int, pos: Vector2) -> void:
	if control_scheme == 0 and _steer_touch_index == -1 and _steer_zone.get_global_rect().grow(HIT_PAD).has_point(pos):
		_steer_touch_index = index
		_steer_touch_origin_x = pos.x
		return
	var hit: String = button_at(pos)
	if hit != "":
		_finger_on(index, hit)
		_play_ripple(pos)

func _touch_move(index: int, pos: Vector2) -> void:
	if index == _steer_touch_index:
		# Gentle curve: fine control near centre, full lock at the edge.
		var raw: float = clampf((pos.x - _steer_touch_origin_x) / STEER_DRAG_RANGE_PX, -1.0, 1.0)
		set_steer(signf(raw) * pow(absf(raw), 1.4))
		return
	var cur: String = str(_fingers.get(index, ""))
	if cur != "" and not SLIDEABLE.has(cur):
		return # tap buttons stay pressed until the finger lifts
	var hit: String = button_at(pos)
	if hit == cur:
		return
	if hit != "" and not SLIDEABLE.has(hit):
		hit = ""
	if cur != "":
		_finger_off(index)
	if hit != "":
		_finger_on(index, hit)

func _touch_up(index: int) -> void:
	if index == _steer_touch_index:
		_steer_touch_index = -1
		set_steer(0.0)
		return
	if _fingers.has(index):
		_finger_off(index)

func _finger_on(index: int, button_name: String) -> void:
	_fingers[index] = button_name
	var n: int = int(_held.get(button_name, 0)) + 1
	_held[button_name] = n
	if n == 1:
		_press(button_name)

func _finger_off(index: int) -> void:
	var button_name: String = str(_fingers[index])
	_fingers.erase(index)
	var n: int = int(_held.get(button_name, 1)) - 1
	if n <= 0:
		_held.erase(button_name)
		_release(button_name)
	else:
		_held[button_name] = n

func _press(button_name: String) -> void:
	var e: Dictionary = _buttons[button_name]
	(e["panel"] as Panel).modulate = PRESSED_TINT
	_show_art(button_name, true)
	var action: String = str(e["action"])
	if button_name == "Wiper":
		_toggle_wiper()
	elif button_name == "FloodRescue":
		SignalBus.tow_requested.emit(Vector3.ZERO)
	elif action != "":
		_late_release.erase(action)
		Input.action_press(action)
		_pressed_at[action] = Engine.get_process_frames()
	if button_name == "SteerLeft" or button_name == "SteerRight":
		steer_value = -1.0 if button_name == "SteerLeft" else 1.0
	Haptics.tick()

func _release(button_name: String) -> void:
	var e: Dictionary = _buttons[button_name]
	(e["panel"] as Panel).modulate = Color.WHITE
	_show_art(button_name, false)
	var action: String = str(e["action"])
	if action != "":
		var due: int = int(_pressed_at.get(action, -100)) + MIN_HOLD_FRAMES
		if not SLIDEABLE.has(button_name) and Engine.get_process_frames() < due:
			_late_release[action] = due
		else:
			Input.action_release(action)
	if (button_name == "SteerLeft" or button_name == "SteerRight") and not _held.has("SteerLeft") and not _held.has("SteerRight"):
		steer_value = 0.0

## Drop every finger holding this button (it was hidden or the scheme changed).
func _force_release(button_name: String) -> void:
	if not _held.has(button_name):
		return
	for i: int in _fingers.keys():
		if str(_fingers[i]) == button_name:
			_fingers.erase(i)
	_held.erase(button_name)
	_release(button_name)

func release_all() -> void:
	for n: String in _held.keys():
		_force_release(n)
	_fingers.clear()
	if _steer_touch_index != -1:
		_steer_touch_index = -1
		set_steer(0.0)

## Tilt steering. Dec 1 owner report: "tilt to steer did not work on my tablet". Causes: (1) Godot's
## Android sensors are OFF unless `input_devices/sensors/enable_gravity|accelerometer` are set, so
## `Input.get_gravity()` was always zero and this returned early; (2) it read one fixed axis, wrong on
## a tablet whose natural orientation differs. Now the roll is the angle of gravity inside the SCREEN
## plane (Godot already remaps sensors to the screen orientation) against the pose the player held
## when tilt mode started, so any orientation / holding angle works.
const TILT_DEADZONE_DEG: float = 4.0
const TILT_FULL_DEG: float = 28.0
const TILT_MIN_PLANE: float = 2.5   # m/s^2 of gravity in the screen plane; below that the device is flat
const TILT_SMOOTH_K: float = 14.0

var _tilt_ref: Vector2 = Vector2.ZERO
var _tilt_value: float = 0.0

## Pure maths (tested): screen-plane gravity `g` against the neutral direction `ref` -> -1..1.
static func tilt_to_steer(g: Vector2, ref: Vector2) -> float:
	if ref.length_squared() < 0.0001 or g.length() < TILT_MIN_PLANE:
		return 0.0
	var deg: float = rad_to_deg(atan2(ref.x * g.y - ref.y * g.x, ref.dot(g)))
	var mag: float = absf(deg)
	if mag <= TILT_DEADZONE_DEG:
		return 0.0
	var t: float = clampf((mag - TILT_DEADZONE_DEG) / (TILT_FULL_DEG - TILT_DEADZONE_DEG), 0.0, 1.0)
	return signf(deg) * pow(t, 1.3)

## Hold the device as you want "straight" and call this (done when tilt mode starts and on resume).
func recalibrate_tilt() -> void:
	_tilt_ref = Vector2.ZERO
	_tilt_value = 0.0

func _tilt_steer(delta: float) -> void:
	var gv: Vector3 = Input.get_gravity()
	if gv.length_squared() < 0.01:
		gv = Input.get_accelerometer()
	if gv.length_squared() < 0.01:
		return # no sensor (desktop / emulator)
	var plane: Vector2 = Vector2(gv.x, gv.y)
	if _tilt_ref == Vector2.ZERO:
		if plane.length() < TILT_MIN_PLANE:
			return # lying flat: wait until it is held up
		_tilt_ref = plane.normalized()
	_tilt_value = lerpf(_tilt_value, tilt_to_steer(plane, _tilt_ref), 1.0 - exp(-TILT_SMOOTH_K * delta))
	set_steer(_tilt_value)

## -1 = full left, +1 = full right. Public so tests and tilt-steering can reuse it.
func set_steer(value: float) -> void:
	steer_value = clampf(value, -1.0, 1.0)
	if steer_value > 0.02:
		Input.action_press("steer_right", steer_value)
		Input.action_release("steer_left")
	elif steer_value < -0.02:
		Input.action_press("steer_left", -steer_value)
		Input.action_release("steer_right")
	else:
		Input.action_release("steer_left")
		Input.action_release("steer_right")

# --- SignalBus handlers ----------------------------------------------------

func _on_telemetry(data: Dictionary) -> void:
	var speed: float = data.get("speed_kmh", 0.0)
	_speed_label.text = "%d" % roundi(absf(speed))
	_dash.speed_kmh = absf(speed)
	_meter_label.text = "METER\nFOR HIRE" if _ride_fare < 0 else "METER  ₹%d\nhired" % _ride_fare
	var cap: float = maxf(data.get("lpg_capacity", 1.0), 0.001)
	_lpg_bar.value = float(data.get("lpg_liters", cap)) / cap
	_dash.lpg = _lpg_bar.value
	if _speed_needle != null:
		_speed_needle.rotation = deg_to_rad(lerpf(-NEEDLE_SWEEP_DEG, NEEDLE_SWEEP_DEG, clampf(_dash.speed_kmh / _dash.max_kmh, 0.0, 1.0)))
		_lpg_needle.rotation = deg_to_rad(lerpf(-NEEDLE_SWEEP_DEG, NEEDLE_SWEEP_DEG, clampf(_dash.lpg, 0.0, 1.0)))
		_meter.texture = _hud("meter_hire" if _ride_fare < 0 else "meter_fare")
		_meter_label.text = "" if _ride_fare < 0 else "₹%d" % _ride_fare
	else:
		_dash.queue_redraw()
	if data.get("is_stalled", false):
		_set_button_visible("KickStart", true)
		if _status_timer <= 0.0:
			_status_label.text = _stall_text
			_show_banner(_status_label.text, Tone.WARN)

func _on_stalled(_pos: Vector3) -> void:
	_stall_text = "Engine flooded! RESCUE or kick when clear"
	_flash("Engine flooded! Tap RESCUE to tow to safety.", 4.0, Tone.WARN)
	_set_button_visible("KickStart", true)
	_set_button_visible("FloodRescue", true)

## Tutorial spotlight: report where the named control sits so the overlay can cut a hole for it.
func _on_tutorial_highlight(control_id: String) -> void:
	if not _buttons.has(control_id):
		return # not ours (mini-map lives in PassengerHUD; "" is handled by the overlay)
	var panel: Panel = _buttons[control_id]["panel"] as Panel
	SignalBus.tutorial_spotlight.emit(panel.get_global_rect())

func _on_gear_changed(g: int) -> void:
	gear = g
	var e: Dictionary = _buttons["Gear"]
	if e.has("art"):
		e["art"] = "gear_r" if g < 0 else "gear_d"
		_show_art("Gear", _held.has("Gear"))
		_flash(tr("GEAR_REVERSE") if g < 0 else tr("GEAR_DRIVE"), 1.2)
		return
	(e["icon"] as TextureRect).texture = _icon("gear_r" if g < 0 else "gear_d")
	((e["panel"] as Panel).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(0.85, 0.85, 0.88, 0.9) if g < 0 else Color(0.16, 0.18, 0.22, 0.8)
	(e["icon"] as TextureRect).modulate = Color(0.1, 0.1, 0.12) if g < 0 else Color.WHITE
	_flash(tr("GEAR_REVERSE") if g < 0 else tr("GEAR_DRIVE"), 1.2)

## Blink the indicator button with the lamps; the other side stays dark.
func _on_indicator_blink(d: int, lamp_on: bool) -> void:
	for side: int in [-1, 1]:
		var e: Dictionary = _buttons["IndicatorLeft" if side < 0 else "IndicatorRight"]
		var lit: bool = d == side and lamp_on
		if e.has("art"):
			var base: String = "ind_left" if side < 0 else "ind_right"
			(e["icon"] as TextureRect).texture = _art(base + "_on" if lit else base)
			continue
		((e["panel"] as Panel).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = INDICATOR_ON if lit else (Color(0.12, 0.35, 0.16, 0.85) if d == side else INDICATOR_OFF)

func _refresh_wiper_visibility() -> void:
	_set_button_visible("Wiper", GameState.is_raining or wiper_on)

func _on_kick_attempt(ratio: float) -> void:
	_flash("Kick… %d%%" % roundi(ratio * 100.0), 1.0)

func _toggle_wiper() -> void:
	wiper_on = not wiper_on
	SignalBus.wiper_toggled.emit(wiper_on)
	_flash("Wiper " + ("ON" if wiper_on else "OFF"), 1.0)
	_refresh_wiper_visibility()

func _flash(text: String, seconds: float, tone: Tone = Tone.BONUS) -> void:
	_status_label.text = text
	_status_timer = seconds
	_show_banner(text, tone)

# --- Game art ----------------------------------------------------------------

func _art(cell: String) -> AtlasTexture:
	if _art_cache.has(cell):
		return _art_cache[cell] as AtlasTexture
	var idx: int = int(ART_CELLS[cell])
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = _art_tex
	at.region = Rect2((idx % ART_COLS) * ART_CELL, (idx / ART_COLS) * ART_CELL, ART_CELL, ART_CELL)
	_art_cache[cell] = at
	return at

## Swap panels + atlas icons for the painted buttons (they carry their own base and outline).
func _apply_art() -> void:
	if not ResourceLoader.exists(ART_ATLAS):
		return
	_art_tex = load(ART_ATLAS) as Texture2D
	for n: String in BUTTON_ART:
		var e: Dictionary = _buttons[n]
		var sb: StyleBoxFlat = (e["panel"] as Panel).get_theme_stylebox("panel") as StyleBoxFlat
		sb.draw_center = false
		sb.set_border_width_all(0)
		if e["icon"] == null:
			var ic: TextureRect = TextureRect.new()
			ic.name = n + "Icon"
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.visible = (e["panel"] as Panel).visible
			_icons.add_child(ic)
			e["icon"] = ic
		(e["label"] as Label).text = ""
		e["art"] = str(BUTTON_ART[n])
		(e["icon"] as TextureRect).modulate = Color.WHITE
		if n.begins_with("Indicator"):
			(e["icon"] as TextureRect).texture = _art(str(e["art"]))
		_show_art(n, false)
	_refresh_horn_art(GameState.active_stats())
	SignalBus.vehicle_loadout_changed.connect(_refresh_horn_art)
	SignalBus.vehicle_wrecked.connect(func(w: bool) -> void:
		_refresh_horn_enabled()
		if w:
			# The wreck panel (GarageUI) takes over: the "Fire! Stop..." warning would only peek out
			# from behind it.
			_status_timer = 0.0
			_status_label.text = ""
			if _banner != null:
				_banner.visible = false)
	_refresh_horn_enabled()
	_ripple = TextureRect.new()
	_ripple.name = "Ripple"
	_ripple.texture = _art("ripple")
	_ripple.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ripple.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ripple.visible = false
	_icons.add_child(_ripple)

func _show_art(button_name: String, pressed: bool) -> void:
	var e: Dictionary = _buttons[button_name]
	if not e.has("art"):
		return
	var base: String = str(e["art"])
	if base.begins_with("ind_"):
		return # indicators follow the blink, not the finger
	(e["icon"] as TextureRect).texture = _art(base + "_p" if pressed else base)

## The level-4 air horn gets its own chrome button.
func _refresh_horn_art(st: VehicleStats) -> void:
	var e: Dictionary = _buttons["Horn"]
	if not e.has("art") or st == null:
		return
	e["art"] = "air_horn" if st.horn_tier >= VehicleAudio.AIR_HORN_TIER else "horn"
	_show_art("Horn", _held.has("Horn"))

## Greyed out while the auto is wrecked: the horn does nothing then (AutoRickshawController).
const HORN_OFF_TINT: Color = Color(0.45, 0.45, 0.45, 0.55)

func _refresh_horn_enabled() -> void:
	var e: Dictionary = _buttons.get("Horn", {})
	if e.is_empty() or e.get("icon") == null:
		return
	(e["icon"] as TextureRect).modulate = HORN_OFF_TINT if GameState.is_wrecked() else Color.WHITE

## One reused ring under the finger: scale up and fade (no nodes created while driving).
func _play_ripple(pos: Vector2) -> void:
	if _ripple == null:
		return
	if _ripple_tween != null and _ripple_tween.is_valid():
		_ripple_tween.kill()
	var size0: float = 60.0
	_ripple.visible = true
	_ripple.size = Vector2(size0, size0)
	_ripple.pivot_offset = _ripple.size * 0.5
	_ripple.position = pos - _ripple.size * 0.5
	_ripple.scale = Vector2.ONE * 0.5
	_ripple.modulate = Color(1, 1, 1, 0.95)
	_ripple_tween = create_tween().set_parallel(true)
	_ripple_tween.tween_property(_ripple, "scale", Vector2.ONE * 2.4, RIPPLE_SECONDS)
	_ripple_tween.tween_property(_ripple, "modulate:a", 0.0, RIPPLE_SECONDS)
	_ripple_tween.chain().tween_callback(func() -> void: _ripple.visible = false)

# --- Dashboard / meter / banner art ---------------------------------------------

func _hud(cell: String) -> AtlasTexture:
	var key: String = "hud:" + cell
	if _art_cache.has(key):
		return _art_cache[key] as AtlasTexture
	var at: AtlasTexture = AtlasTexture.new()
	at.atlas = _hud_tex
	at.region = HUD_REGIONS[cell] as Rect2
	_art_cache[key] = at
	return at

func _hud_rect(cell: String, parent: Control) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.name = cell.capitalize().replace(" ", "")
	t.texture = _hud(cell)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

## Painted dials with rotating needles, the meter flag, the map ring and message ribbons.
## All from one atlas (one 2D batch); the drawn Dashboard stays as the fallback.
func _apply_hud_art() -> void:
	if not ResourceLoader.exists(HUD_ATLAS):
		return
	_hud_tex = load(HUD_ATLAS) as Texture2D
	_dash.visible = false
	_speed_face = _hud_rect("speedo", _icons)
	_speed_needle = _hud_rect("needle", _icons)
	_lpg_face = _hud_rect("lpg", _icons)
	_lpg_needle = _hud_rect("needle", _icons)
	_meter = _hud_rect("meter_hire", _icons)
	_burst = _hud_rect("burst", _icons)
	_burst.visible = false
	_banner = NinePatchRect.new()
	_banner.name = "Banner"
	_banner.texture = _hud("banner_yellow")
	_banner.patch_margin_left = 110
	_banner.patch_margin_right = 110
	_banner.patch_margin_top = 10
	_banner.patch_margin_bottom = 10
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_icons.add_child(_banner)
	for n: String in ["KmhCaption", "LpgCaption"]:
		(_texts.get_node(n) as Label).visible = false
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_meter_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.2))
	_meter_label.add_theme_font_size_override("font_size", 26)
	_meter_label.text = ""
	_layout()

func _layout_hud_art() -> void:
	if _speed_face == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var rs: float = _dash.speed_radius * 1.12
	_place(_speed_face, Rect2(_dash.speed_centre - Vector2(rs, rs), Vector2(rs, rs) * 2.0))
	_place_needle(_speed_needle, _dash.speed_centre, rs * 0.78)
	var rf: float = _dash.fuel_radius * 1.15
	_place(_lpg_face, Rect2(_dash.fuel_centre - Vector2(rf, rf), Vector2(rf, rf) * 2.0))
	_place_needle(_lpg_needle, _dash.fuel_centre + Vector2(0, rf * 0.12), rf * 0.62)
	_speed_label.position = _dash.speed_centre + Vector2(-rs, rs * 0.14)
	_speed_label.size = Vector2(rs * 2.0, 22.0)
	_speed_label.add_theme_font_size_override("font_size", 18)
	# Meter flag top-right, under the wallet; the fare prints on its dark display.
	var mw: float = 220.0
	var meter_r: Rect2 = Rect2(Vector2(vp.x - 26.0 - mw, 216.0), Vector2(mw, mw * 0.5)) # below the XP bar (196–206)
	_place(_meter, meter_r)
	_meter_label.position = meter_r.position + meter_r.size * METER_DISPLAY.position
	_meter_label.size = meter_r.size * METER_DISPLAY.size

## A needle image points up with its pivot at the hub; scale it to `length` and pivot there.
func _place_needle(n: TextureRect, centre: Vector2, length: float) -> void:
	var w: float = length * 0.25
	n.size = Vector2(w, length)
	n.pivot_offset = Vector2(w * 0.5, length * 0.80) # hub sits ~80% down the needle art
	n.position = centre - n.pivot_offset

func _show_banner(text: String, tone: Tone) -> void:
	if _banner == null:
		return
	# During the first ride the coach strip owns the top of the screen; the big ribbon repeated
	# its instruction ("Engine off. Tap KICK...") on top of the road.
	_status_label.visible = not GameState.tutorial_active
	if text == "" or GameState.tutorial_active:
		_banner.visible = false
		return
	_banner.texture = _hud(["banner_yellow", "banner_red", "banner_green"][int(tone)])
	var font: Font = _status_label.get_theme_font("font")
	var fs: int = _status_label.get_theme_font_size("font_size")
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 260.0
	var h: float = 74.0
	var y: float = _status_label.position.y + _status_label.size.y * 0.5
	_banner.position = Vector2((_status_label.size.x - w) * 0.5, y - h * 0.5)
	_banner.size = Vector2(w, h)
	_banner.visible = true

## Stunt bonus: yellow ribbon plus a quick pop of the burst behind it.
func _stunt(stunt: String, inr: int) -> void:
	_flash("%s! +₹%d" % [stunt, inr], 2.0, Tone.BONUS)
	if _burst == null:
		return
	if _burst_tween != null and _burst_tween.is_valid():
		_burst_tween.kill()
	var side: float = 200.0
	var c: Vector2 = Vector2(_status_label.size.x * 0.5, _status_label.position.y + _status_label.size.y * 0.5)
	_burst.size = Vector2(side, side)
	_burst.pivot_offset = _burst.size * 0.5
	_burst.position = c - _burst.pivot_offset
	_burst.visible = true
	_burst.scale = Vector2.ONE * 0.3
	_burst.modulate = Color.WHITE
	_burst_tween = create_tween()
	_burst_tween.tween_property(_burst, "scale", Vector2.ONE * 1.15, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst_tween.tween_interval(0.9)
	_burst_tween.tween_property(_burst, "modulate:a", 0.0, 0.35)
	_burst_tween.tween_callback(func() -> void: _burst.visible = false)
