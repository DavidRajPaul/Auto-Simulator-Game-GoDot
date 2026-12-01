class_name HandlebarDial
extends Control
## The steering handlebar the player sees (Dec 1 owner: "the handlebar looks very low quality ...
## make it a realistic handlebar that moves left or right, top or bottom from the player's
## perspective", like the steering control in Auto Simulator Indonesia).
##
## It is drawn, not a flat rotated rectangle: the bar is a 3D segment that YAWS about the steering
## column and is projected with a little perspective, so turning right brings the right grip
## towards the rider (bigger, lower) and pushes the left grip away (smaller, higher), as seen from
## the driver's seat. Chrome tube with a highlight, ribbed rubber grips, the throttle collar on
## the right, clutch and brake levers, and the steering hub on the column.
##
## Cost: it redraws only when the shown angle changes (`queue_redraw`), no textures, no nodes. The
## drawn pose eases towards `steer` so a finger lift swings back smoothly; the steering INPUT that
## the auto reads is TouchHUD's `steer_value` and is never delayed by this.

## -1 full left .. +1 full right. Set every frame by TouchHUD.
var steer: float = 0.0
var _shown: float = 0.0
var _hub_box: StyleBoxFlat
var _hub_ring: StyleBoxFlat

const YAW_MAX: float = 0.62          # radians at full lock (about 35 degrees)
const EASE_K: float = 24.0           # 1 - exp(-k * delta)
const REDRAW_EPS: float = 0.002
const SEGMENTS: int = 10
const CHROME: Color = Color(0.78, 0.8, 0.84)
const TUBE_DARK: Color = Color(0.12, 0.13, 0.15)
const TUBE_MID: Color = Color(0.42, 0.44, 0.48)
const RUBBER: Color = Color(0.045, 0.045, 0.05)
const RIB: Color = Color(0.2, 0.2, 0.22)
const COLLAR: Color = Color(0.95, 0.62, 0.1)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hub_box = StyleBoxFlat.new()
	_hub_box.bg_color = Color(0.1, 0.1, 0.12)
	_hub_box.set_corner_radius_all(10)
	_hub_box.set_border_width_all(3)
	_hub_box.border_color = Color(0.58, 0.6, 0.64)
	_hub_ring = StyleBoxFlat.new()
	_hub_ring.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_hub_ring.set_corner_radius_all(40)
	_hub_ring.set_border_width_all(3)
	_hub_ring.border_color = COLLAR

func _process(delta: float) -> void:
	var next: float = lerpf(_shown, steer, 1.0 - exp(-EASE_K * delta))
	if absf(next - _shown) > REDRAW_EPS or (absf(steer - _shown) <= REDRAW_EPS and _shown != steer):
		_shown = next if absf(steer - next) > REDRAW_EPS else steer
		queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

## Where a point `t` (0 hub .. 1 grip tip) of the bar on side `sgn` (-1 left, +1 right) lands on
## screen for a yaw of `yaw` radians. Pure maths: the tests use it too.
func bar_point(sgn: float, t: float, yaw: float) -> Vector3:
	var w: float = size.x
	var h: float = size.y
	var half: float = w * 0.40
	var x3: float = sgn * half * t * cos(yaw)
	var z3: float = sgn * half * t * sin(yaw) # + = towards the rider
	var persp: float = 1.0 / (1.0 - clampf(z3 / (half * 2.6), -0.6, 0.6))
	var sweep: float = h * 0.13 * t * t # grips sweep back and down
	var y: float = h * 0.46 + sweep * persp + z3 * 0.30
	return Vector3(w * 0.5 + x3 * persp, y, persp) # z carries the scale

func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	var yaw: float = _shown * YAW_MAX
	var h: float = size.y
	var w: float = size.x
	var thick: float = h * 0.082
	# The side that is further from the rider draws first.
	var far_side: float = -1.0 if yaw >= 0.0 else 1.0
	_column(w, h)
	_draw_side(far_side, yaw, thick)
	_draw_side(-far_side, yaw, thick)
	_hub(w, h)

func _column(w: float, h: float) -> void:
	var cx: float = w * 0.5
	var top: float = h * 0.50
	draw_rect(Rect2(cx - h * 0.035, top, h * 0.07, h - top), Color(0.07, 0.07, 0.09))
	draw_rect(Rect2(cx - h * 0.035, top, h * 0.018, h - top), Color(0.3, 0.31, 0.35, 0.8))

func _hub(w: float, h: float) -> void:
	var hub: Rect2 = Rect2(w * 0.5 - h * 0.17, h * 0.46 - h * 0.12, h * 0.34, h * 0.30)
	draw_style_box(_hub_box, hub)
	# Ignition ring and a headlamp lens: the details a real Bajaj column shows.
	var c: Vector2 = hub.get_center() + Vector2(0.0, h * 0.01)
	draw_circle(c, h * 0.075, Color(0.02, 0.02, 0.03))
	draw_arc(c, h * 0.075, 0.0, TAU, 28, COLLAR, 3.0, true)
	draw_circle(c, h * 0.026, Color(0.95, 0.85, 0.5, 0.9))
	draw_line(hub.position + Vector2(8.0, 6.0), hub.position + Vector2(hub.size.x - 8.0, 6.0), Color(1, 1, 1, 0.22), 2.0)

func _draw_side(sgn: float, yaw: float, thick: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var scale: PackedFloat32Array = PackedFloat32Array()
	for i: int in SEGMENTS + 1:
		var p: Vector3 = bar_point(sgn, float(i) / float(SEGMENTS), yaw)
		pts.append(Vector2(p.x, p.y))
		scale.append(p.z)
	# Tube: dark body, mid tone, chrome highlight on the upper edge (hub to the grip).
	var grip_from: int = int(SEGMENTS * 0.68)
	var tube: PackedVector2Array = pts.slice(0, grip_from + 1)
	var s_mid: float = scale[grip_from / 2]
	draw_polyline(tube, TUBE_DARK, thick * s_mid, true)
	draw_polyline(tube, TUBE_MID, thick * s_mid * 0.62, true)
	var hi: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in tube:
		hi.append(p + Vector2(0.0, -thick * s_mid * 0.2))
	draw_polyline(hi, CHROME, maxf(thick * s_mid * 0.16, 1.5), true)
	# Rubber grip with ribs; the right one carries the twist-throttle collar.
	var grip: PackedVector2Array = pts.slice(grip_from, SEGMENTS + 1)
	var s_grip: float = scale[(grip_from + SEGMENTS) / 2]
	draw_polyline(grip, RUBBER, thick * s_grip * 1.5, true)
	var a: Vector2 = pts[grip_from]
	var b: Vector2 = pts[SEGMENTS]
	var dir: Vector2 = (b - a).normalized()
	var nrm: Vector2 = dir.orthogonal()
	for k: int in 7:
		var q: Vector2 = a.lerp(b, 0.12 + float(k) * 0.125)
		var half_w: float = thick * s_grip * 0.72
		draw_line(q - nrm * half_w, q + nrm * half_w, RIB, 2.0)
	draw_circle(b + dir * thick * s_grip * 0.1, thick * s_grip * 0.78, Color(0.1, 0.1, 0.12))
	draw_circle(b + dir * thick * s_grip * 0.1, thick * s_grip * 0.4, Color(0.3, 0.31, 0.35))
	if sgn > 0.0:
		var c0: Vector2 = a.lerp(b, 0.0)
		draw_line(c0 - nrm * thick * s_grip * 0.82, c0 + nrm * thick * s_grip * 0.82, COLLAR, maxf(thick * s_grip * 0.34, 3.0))
	# Lever (clutch left, brake right): a curved blade under the grip pointing at the rider.
	var lever_a: Vector2 = a.lerp(b, 0.25) + nrm * thick * s_grip * 0.25
	var lever_b: Vector2 = lever_a + Vector2(-sgn * thick * 1.2 * s_grip, thick * 1.5 * s_grip)
	var lever_c: Vector2 = lever_b + Vector2(-sgn * thick * 0.5 * s_grip, thick * 1.4 * s_grip)
	draw_polyline(PackedVector2Array([lever_a, lever_b, lever_c]), CHROME, maxf(thick * s_grip * 0.28, 2.5), true)
	draw_circle(lever_c, thick * s_grip * 0.24, CHROME)
