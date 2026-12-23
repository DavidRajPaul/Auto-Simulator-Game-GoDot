class_name MoodFace
extends Control
## The passenger's mood as a small drawn face (no emoji in the fonts): happy, fine, uneasy, upset.

const COLOURS: Array[Color] = [Color("ff5a4d"), Color("ff9a3c"), Color("ffd23c"), Color("5fdc6a")]
var _mood: int = 3

static func mood_of(comfort: float) -> int:
	return 3 if comfort > 0.75 else (2 if comfort > 0.5 else (1 if comfort > 0.25 else 0))

func set_comfort(comfort: float) -> void:
	var m: int = mood_of(comfort)
	if m == _mood:
		return
	_mood = m
	queue_redraw()
	pivot_offset = size * 0.5
	scale = Vector2.ONE * 1.35
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func mood() -> int:
	return _mood

func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	var ink: Color = UIKit.PLUM
	draw_circle(c, r, ink)
	draw_circle(c, r - 2.0, COLOURS[_mood])
	for s: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(s * r * 0.35, -r * 0.18), r * 0.13, ink)
	var w: float = maxf(2.0, r * 0.15)
	match _mood:
		3: draw_arc(c + Vector2(0, r * 0.02), r * 0.52, 0.35, PI - 0.35, 12, ink, w)
		2: draw_line(c + Vector2(-r * 0.36, r * 0.38), c + Vector2(r * 0.36, r * 0.38), ink, w)
		_: draw_arc(c + Vector2(0, r * 0.78), r * 0.46, PI + 0.45, TAU - 0.45, 12, ink, w)
	if _mood == 0: # angry brows
		draw_line(c + Vector2(-r * 0.58, -r * 0.56), c + Vector2(-r * 0.14, -r * 0.36), ink, w)
		draw_line(c + Vector2(r * 0.58, -r * 0.56), c + Vector2(r * 0.14, -r * 0.36), ink, w)
