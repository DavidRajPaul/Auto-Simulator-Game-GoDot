class_name HandlebarDial
extends Control
## The steering handlebar the player sees (Dec 1 owner: "the handlebar looks very low quality ...
## make it a realistic handlebar that moves left or right, top or bottom from the player's
## perspective", like the steering control in Auto Simulator Indonesia).
##
## A small 3D model drawn in 2D: the bar's centre line is a set of 3D points (x right, y up,
## z towards the rider) that YAW about the steering column and are projected from the driver's eye,
## which looks down at the bar. Turning right pulls the right grip back towards the rider (lower
## and bigger on screen) and pushes the left grip away (higher and smaller), as from the seat.
## Parts, as on a Bajaj RE: chrome pulled-back bar, black clamp + nacelle with a round speedometer,
## switch boxes inboard of the grips (red kill switch on the right), ribbed rubber grips with
## chrome bar-end weights, the clutch lever ahead of the left grip and the brake lever ahead of
## the right grip, and the twist-throttle collar.
##
## Cost: redraws only when the shown angle changes; no textures, no nodes. The drawn pose eases
## towards `steer` so a finger lift swings back smoothly; the steering INPUT is TouchHUD's
## `steer_value` and is never delayed by this.

## -1 full left .. +1 full right. Set every frame by TouchHUD.
var steer: float = 0.0
var _shown: float = 0.0

const YAW_MAX: float = 0.55          # radians at full lock (about 31 degrees)
const PITCH: float = 0.62            # eye looks down at the bar (radians)
const EYE_DIST: float = 3.2          # in bar half-widths; smaller = stronger perspective
const EASE_K: float = 22.0           # 1 - exp(-k * delta)
const REDRAW_EPS: float = 0.002
## Bar centre line from the clamp outwards (x, y, z) in half-widths: rises, then sweeps back.
const BAR: Array[Vector3] = [
	Vector3(0.0, 0.0, 0.0), Vector3(0.14, 0.01, 0.0), Vector3(0.26, 0.05, 0.02),
	Vector3(0.38, 0.1, 0.07), Vector3(0.5, 0.13, 0.14), Vector3(0.6, 0.14, 0.2),
	Vector3(0.7, 0.14, 0.25), Vector3(0.8, 0.135, 0.29), Vector3(0.9, 0.13, 0.32),
	Vector3(1.0, 0.125, 0.345)]
const GRIP_FROM: int = 6             # BAR index where the rubber grip starts
const TUBE_R: float = 0.058          # tube radius, half-widths
const GRIP_R: float = 0.092

const CHROME_DARK: Color = Color(0.25, 0.27, 0.3)
const CHROME_MID: Color = Color(0.6, 0.63, 0.67)
const CHROME_HI: Color = Color(0.95, 0.96, 0.98)
const RUBBER: Color = Color(0.06, 0.06, 0.065)
const RUBBER_HI: Color = Color(0.22, 0.22, 0.24)
const PLASTIC: Color = Color(0.09, 0.09, 0.1)
const PLASTIC_HI: Color = Color(0.3, 0.3, 0.33)
const COLLAR: Color = Color(0.92, 0.6, 0.12)
const KILL_RED: Color = Color(0.85, 0.12, 0.1)

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if is_equal_approx(_shown, steer):
		return
	var next: float = lerpf(_shown, steer, 1.0 - exp(-EASE_K * delta))
	_shown = steer if absf(steer - next) <= REDRAW_EPS else next
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

## Half the bar's width on screen, in pixels.
func _unit() -> float:
	return minf(size.x * 0.37, size.y * 0.8)

## Projects a bar-space point (already yawed) to the screen. z of the result is the scale.
func project(p: Vector3) -> Vector3:
	var u: float = _unit()
	var depth: float = p.z * cos(PITCH) + p.y * sin(PITCH) # + = towards the eye
	var persp: float = EYE_DIST / maxf(EYE_DIST - depth, 0.5)
	var sy: float = -p.y * cos(PITCH) + p.z * sin(PITCH)
	return Vector3(size.x * 0.5 + p.x * u * persp, size.y * 0.5 + sy * u * persp, persp)

## A bar-space point on side `sgn` (-1 left, +1 right), yawed by `yaw`.
static func yawed(p: Vector3, sgn: float, yaw: float) -> Vector3:
	var x: float = p.x * sgn
	return Vector3(x * cos(yaw) - p.z * sin(yaw), p.y, x * sin(yaw) + p.z * cos(yaw))

## Where a grip tip lands on screen for steer `s` (used by tests).
func grip_tip(sgn: float, s: float) -> Vector3:
	return project(yawed(BAR[BAR.size() - 1], sgn, s * YAW_MAX))

func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	var yaw: float = _shown * YAW_MAX
	var u: float = _unit()
	_shadow(yaw, u)
	# The side further from the rider draws first.
	var far_side: float = -1.0 if yaw >= 0.0 else 1.0
	_column(yaw, u)
	_side(far_side, yaw, u)
	_side(-far_side, yaw, u)
	_clamp(yaw, u) # the bar runs INTO the nacelle, so it draws on top

func _pts(sgn: float, yaw: float, from: int, to: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in range(from, to + 1):
		out.append(project(yawed(BAR[i], sgn, yaw)))
	return out

## A shaded round tube along projected points: dark rim, body, lit band, specular line.
func _tube(pts: Array[Vector3], r: float, dark: Color, mid: Color, hi: Color) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	var s: float = 0.0
	for p: Vector3 in pts:
		line.append(Vector2(p.x, p.y))
		s += p.z
	s /= float(pts.size())
	var w: float = r * 2.0 * s
	draw_polyline(line, dark, w, true)
	draw_polyline(line, mid, w * 0.72, true)
	var up: Vector2 = Vector2(0.0, -w * 0.17)
	var band: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in line:
		band.append(q + up)
	draw_polyline(band, hi.lerp(mid, 0.35), w * 0.3, true)
	var spec: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in line:
		spec.append(q + up * 1.5)
	draw_polyline(spec, hi, maxf(w * 0.09, 1.2), true)

func _shadow(yaw: float, u: float) -> void:
	# Soft contact shadow under the bar so it sits on the panel instead of floating.
	for sgn: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = _pts(sgn, yaw, 0, BAR.size() - 1)
		var line: PackedVector2Array = PackedVector2Array()
		for p: Vector3 in pts:
			line.append(Vector2(p.x, p.y + u * 0.13))
		draw_polyline(line, Color(0, 0, 0, 0.18), u * 0.16, true)

func _side(sgn: float, yaw: float, u: float) -> void:
	var r: float = TUBE_R * u
	var gr: float = GRIP_R * u
	# Chrome tube from the clamp to the grip.
	_tube(_pts(sgn, yaw, 0, GRIP_FROM), r, CHROME_DARK, CHROME_MID, CHROME_HI)
	# Lever ahead of the grip (further from the rider): pivot block on the switch box end,
	# blade running out roughly along the grip, ball tip.
	var piv: Vector3 = project(yawed(BAR[GRIP_FROM] + Vector3(-0.04, 0.02, -0.11), sgn, yaw))
	var mid: Vector3 = project(yawed(Vector3(0.82, 0.16, 0.08), sgn, yaw))
	var tip: Vector3 = project(yawed(Vector3(0.96, 0.15, 0.13), sgn, yaw))
	var lw: float = 0.034 * u
	var blade: PackedVector2Array = PackedVector2Array([Vector2(piv.x, piv.y), Vector2(mid.x, mid.y), Vector2(tip.x, tip.y)])
	draw_polyline(blade, CHROME_DARK, lw * 1.5 * mid.z, true)
	draw_polyline(blade, CHROME_MID, lw * mid.z, true)
	draw_polyline(blade, CHROME_HI, maxf(lw * 0.35 * mid.z, 1.0), true)
	draw_circle(Vector2(tip.x, tip.y), lw * 0.95 * tip.z, CHROME_MID)
	draw_circle(Vector2(tip.x, tip.y) + Vector2(-1, -1) * lw * 0.3, lw * 0.4 * tip.z, CHROME_HI)
	draw_circle(Vector2(piv.x, piv.y), lw * 1.3 * piv.z, PLASTIC)
	# Switch box at the inner end of the grip.
	var sb: Vector3 = project(yawed(BAR[GRIP_FROM] + Vector3(-0.02, 0.0, 0.0), sgn, yaw))
	var bw: float = 0.12 * u * sb.z
	var bh: float = 0.17 * u * sb.z
	var box: Rect2 = Rect2(sb.x - bw * 0.5, sb.y - bh * 0.55, bw, bh)
	draw_rect(box, PLASTIC)
	draw_rect(Rect2(box.position, Vector2(bw, bh * 0.18)), PLASTIC_HI)
	if sgn > 0.0:
		draw_rect(Rect2(box.position + Vector2(bw * 0.22, bh * 0.32), Vector2(bw * 0.56, bh * 0.22)), KILL_RED)
	else:
		draw_circle(box.get_center() + Vector2(0, bh * 0.05), bw * 0.2, Color(0.55, 0.55, 0.58))
		draw_rect(Rect2(box.position + Vector2(bw * 0.25, bh * 0.66), Vector2(bw * 0.5, bh * 0.14)), Color(0.4, 0.42, 0.45))
	# Rubber grip with ribs; the right one turns (throttle collar).
	var grip: Array[Vector3] = _pts(sgn, yaw, GRIP_FROM, BAR.size() - 1)
	_tube(grip, GRIP_R * u, Color(0.02, 0.02, 0.02), RUBBER, RUBBER_HI)
	var a: Vector3 = grip[0]
	var b: Vector3 = grip[grip.size() - 1]
	var av: Vector2 = Vector2(a.x, a.y)
	var bv: Vector2 = Vector2(b.x, b.y)
	var nrm: Vector2 = (bv - av).normalized().orthogonal()
	for k: int in 9:
		var t: float = 0.14 + float(k) * 0.09
		var q: Vector2 = av.lerp(bv, t)
		var hw: float = gr * lerpf(a.z, b.z, t) * 0.92
		draw_line(q - nrm * hw, q + nrm * hw, Color(0.0, 0.0, 0.0, 0.7), maxf(gr * 0.12, 1.2), true)
	if sgn > 0.0:
		var c: Vector2 = av.lerp(bv, 0.07)
		draw_line(c - nrm * gr * a.z * 1.08, c + nrm * gr * a.z * 1.08, COLLAR, maxf(gr * 0.45 * a.z, 2.5), true)
	# Chrome bar-end weight.
	var dir: Vector2 = (bv - av).normalized()
	var end: Vector2 = bv + dir * gr * 0.35 * b.z
	draw_circle(end, gr * 0.95 * b.z, CHROME_DARK)
	draw_circle(end, gr * 0.75 * b.z, CHROME_MID)
	draw_circle(end + Vector2(-0.25, -0.3) * gr * b.z, gr * 0.28 * b.z, CHROME_HI)

func _column(yaw: float, u: float) -> void:
	# Steering column going down into the body.
	var top: Vector3 = project(yawed(Vector3(0.0, -0.05, -0.02), 1.0, yaw))
	var cw: float = 0.18 * u
	draw_rect(Rect2(top.x - cw * 0.5, top.y, cw, size.y - top.y), Color(0.05, 0.05, 0.06))
	draw_rect(Rect2(top.x - cw * 0.5, top.y, cw * 0.2, size.y - top.y), Color(0.24, 0.25, 0.28))

func _clamp(yaw: float, u: float) -> void:
	# Nacelle: a rounded black cover over the clamp, turning with the bar.
	var c: Vector3 = project(yawed(Vector3(0.0, 0.06, -0.06), 1.0, yaw))
	var l: Vector3 = project(yawed(Vector3(-0.27, 0.06, -0.06), 1.0, yaw))
	var r: Vector3 = project(yawed(Vector3(0.27, 0.06, -0.06), 1.0, yaw))
	var hh: float = 0.24 * u * c.z
	var poly: PackedVector2Array = PackedVector2Array()
	for i: int in 17:
		var t: float = float(i) / 16.0
		var x: Vector2 = Vector2(l.x, l.y).lerp(Vector2(r.x, r.y), t)
		poly.append(x + Vector2(0.0, -hh * 0.55 - hh * 0.35 * sin(t * PI)))
	for i: int in 17:
		var t: float = 1.0 - float(i) / 16.0
		var x: Vector2 = Vector2(l.x, l.y).lerp(Vector2(r.x, r.y), t)
		poly.append(x + Vector2(0.0, hh * 0.55 + hh * 0.15 * sin(t * PI)))
	draw_colored_polygon(poly, PLASTIC)
	draw_polyline(poly.slice(0, 17), PLASTIC_HI, maxf(u * 0.012, 1.5), true)
	# Round speedometer in a chrome bezel; needle at rest.
	var sc: Vector2 = Vector2(c.x, c.y - hh * 0.12)
	var sr: float = 0.13 * u * c.z
	draw_circle(sc, sr * 1.12, CHROME_MID)
	draw_circle(sc, sr, Color(0.93, 0.92, 0.86))
	for k: int in 9:
		var ang: float = PI * 0.8 + float(k) * (PI * 1.4 / 8.0)
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		draw_line(sc + d * sr * 0.72, sc + d * sr * 0.9, Color(0.1, 0.1, 0.1), maxf(sr * 0.06, 1.0), true)
	var needle: float = PI * 0.8 + 0.25
	draw_line(sc, sc + Vector2(cos(needle), sin(needle)) * sr * 0.75, Color(0.85, 0.1, 0.08), maxf(sr * 0.09, 1.5), true)
	draw_circle(sc, sr * 0.12, Color(0.1, 0.1, 0.1))
	draw_arc(sc, sr * 0.96, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.55), maxf(sr * 0.08, 1.0), true)
	# Clamp bolts where the bar enters the nacelle.
	for sgn: float in [-1.0, 1.0]:
		var bp: Vector3 = project(yawed(Vector3(0.22, 0.02, 0.0), sgn, yaw))
		draw_circle(Vector2(bp.x, bp.y), 0.035 * u * bp.z, CHROME_MID)
		draw_circle(Vector2(bp.x, bp.y), 0.018 * u * bp.z, CHROME_DARK)
