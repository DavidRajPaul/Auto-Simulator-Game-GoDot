class_name HandlebarDial
extends Control
## The steering handlebar the player sees (Dec 1 owner: "the handlebar looks very low quality ...
## make it a realistic handlebar that moves left or right, top or bottom from the player's
## perspective", like the steering control in Auto Simulator Indonesia; reference photos of a
## Bajaj RE cockpit from the owner, same day).
##
## What a Bajaj RE bar looks like from the driver's seat, and what this draws:
##  * a big moulded NACELLE in the middle (black plastic or body colour) that the bar grows out of,
##    with a small round speedometer on top-front;
##  * a SHORT, almost straight painted bar (not a chrome motorcycle bar);
##  * thick black rubber grips: the left one is the gear-change twist grip, the right the throttle;
##  * a big switch box inboard of the left grip, a smaller one with a red button on the right;
##  * ONE lever: the clutch, ahead of the left grip (the brake is a foot pedal);
##  * a chrome steering column dropping from the nacelle with the triangular fork bracket.
##
## A small 3D model drawn in 2D: points are (x right, y up, z towards the rider) in bar
## half-widths, YAW about the column and are projected from the driver's eye looking down.
## Turning right pulls the right grip back towards the rider (lower, bigger) and pushes the left
## away (higher, smaller). Redraws only when the shown angle changes; no textures, no nodes. The
## drawn pose eases towards `steer`; the steering INPUT is TouchHUD's `steer_value`, never delayed.

## -1 full left .. +1 full right. Set every frame by TouchHUD.
var steer: float = 0.0
var _shown: float = 0.0

const YAW_MAX: float = 0.55          # radians at full lock (about 31 degrees)
const PITCH: float = 0.62            # eye looks down at the bar (radians)
const EYE_DIST: float = 3.2          # in bar half-widths; smaller = stronger perspective
const EASE_K: float = 22.0
const REDRAW_EPS: float = 0.002
## Bar centre line from inside the nacelle outwards: short, nearly straight, a slight rise/sweep.
const BAR: Array[Vector3] = [
	Vector3(0.0, 0.0, 0.0), Vector3(0.2, 0.0, 0.0), Vector3(0.34, 0.01, 0.01),
	Vector3(0.46, 0.025, 0.03), Vector3(0.56, 0.035, 0.05), Vector3(0.66, 0.045, 0.07),
	Vector3(0.78, 0.05, 0.09), Vector3(0.9, 0.055, 0.11), Vector3(1.0, 0.06, 0.125)]
const GRIP_FROM: int = 4             # BAR index where the rubber grip starts
const TUBE_R: float = 0.06
const GRIP_R: float = 0.105
const NACELLE_HALF: float = 0.4     # the moulding's half-width; the bar shows from here out

const PAINT_DARK: Color = Color(0.04, 0.05, 0.05)
const PAINT_MID: Color = Color(0.13, 0.15, 0.16)
const PAINT_HI: Color = Color(0.42, 0.46, 0.48)
const CHROME_DARK: Color = Color(0.25, 0.27, 0.3)
const CHROME_MID: Color = Color(0.6, 0.63, 0.67)
const CHROME_HI: Color = Color(0.95, 0.96, 0.98)
const RUBBER: Color = Color(0.07, 0.07, 0.075)
const RUBBER_HI: Color = Color(0.24, 0.24, 0.26)
const PLASTIC: Color = Color(0.08, 0.08, 0.09)
const PLASTIC_HI: Color = Color(0.32, 0.33, 0.36)
const LEVER: Color = Color(0.12, 0.3, 0.75)      # painted clutch lever, as on the photo
const LEVER_HI: Color = Color(0.45, 0.62, 1.0)
const DIAL: Color = Color(0.16, 0.24, 0.55)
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
	return Vector3(size.x * 0.5 + p.x * u * persp, size.y * 0.52 + sy * u * persp, persp)

## A bar-space point on side `sgn` (-1 left, +1 right), yawed by `yaw`.
static func yawed(p: Vector3, sgn: float, yaw: float) -> Vector3:
	var x: float = p.x * sgn
	return Vector3(x * cos(yaw) - p.z * sin(yaw), p.y, x * sin(yaw) + p.z * cos(yaw))

## Where a grip tip lands on screen for steer `s` (used by tests).
func grip_tip(sgn: float, s: float) -> Vector3:
	return project(yawed(BAR[BAR.size() - 1], sgn, s * YAW_MAX))

func _p2(p: Vector3, sgn: float, yaw: float) -> Vector2:
	var q: Vector3 = project(yawed(p, sgn, yaw))
	return Vector2(q.x, q.y)

func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	var yaw: float = _shown * YAW_MAX
	var u: float = _unit()
	_column(yaw, u)
	var far_side: float = -1.0 if yaw >= 0.0 else 1.0
	_side(far_side, yaw, u)
	_side(-far_side, yaw, u)
	_nacelle(yaw, u) # the bar grows OUT of the moulding, so it draws on top

func _pts(sgn: float, yaw: float, from: int, to: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i: int in range(from, to + 1):
		out.append(project(yawed(BAR[i], sgn, yaw)))
	return out

## A shaded round tube along projected points: dark rim, body, lit band, specular line.
func _tube(pts: Array[Vector3], r: float, dark: Color, mid: Color, hi: Color, spec: bool = true) -> void:
	var line: PackedVector2Array = PackedVector2Array()
	var s: float = 0.0
	for p: Vector3 in pts:
		line.append(Vector2(p.x, p.y))
		s += p.z
	s /= float(pts.size())
	var w: float = r * 2.0 * s
	draw_polyline(line, dark, w, true)
	draw_polyline(line, mid, w * 0.74, true)
	var up: Vector2 = Vector2(0.0, -w * 0.18)
	var band: PackedVector2Array = PackedVector2Array()
	for q: Vector2 in line:
		band.append(q + up)
	draw_polyline(band, hi.lerp(mid, 0.45), w * 0.26, true)
	if spec:
		var sl: PackedVector2Array = PackedVector2Array()
		for q: Vector2 in line:
			sl.append(q + up * 1.55)
		draw_polyline(sl, hi, maxf(w * 0.08, 1.2), true)

func _column(yaw: float, u: float) -> void:
	# Chrome column under the nacelle, and the triangular fork bracket below it.
	var top: Vector3 = project(yawed(Vector3(0.0, -0.04, 0.02), 1.0, yaw))
	var cw: float = 0.16 * u
	var bottom: float = size.y
	draw_rect(Rect2(top.x - cw * 0.5, top.y, cw, bottom - top.y), Color(0.12, 0.13, 0.15))
	draw_rect(Rect2(top.x - cw * 0.36, top.y, cw * 0.72, bottom - top.y), Color(0.38, 0.4, 0.44))
	draw_rect(Rect2(top.x - cw * 0.2, top.y, cw * 0.12, bottom - top.y), Color(0.75, 0.77, 0.8))
	var by: float = top.y + (bottom - top.y) * 0.62
	var bw: float = 0.3 * u
	var tri: PackedVector2Array = PackedVector2Array([
		Vector2(top.x - bw * 0.5, by), Vector2(top.x + bw * 0.5, by),
		Vector2(top.x + cw * 0.5, by + (bottom - by) * 0.75), Vector2(top.x - cw * 0.5, by + (bottom - by) * 0.75)])
	draw_colored_polygon(tri, Color(0.3, 0.32, 0.35))
	draw_colored_polygon(PackedVector2Array([tri[0], (tri[0] + tri[1]) * 0.5, (tri[2] + tri[3]) * 0.5, tri[3]]), Color(0.45, 0.47, 0.5))
	draw_line(tri[0], tri[1], Color(0.75, 0.77, 0.8), maxf(u * 0.015, 1.2), true)
	draw_line(tri[0], tri[3], CHROME_DARK, maxf(u * 0.015, 1.2), true)

func _side(sgn: float, yaw: float, u: float) -> void:
	# Painted bar from inside the nacelle to the grip.
	_tube(_pts(sgn, yaw, 1, GRIP_FROM), TUBE_R * u, PAINT_DARK, PAINT_MID, PAINT_HI)
	var gs: Vector3 = project(yawed(BAR[GRIP_FROM], sgn, yaw))
	if sgn < 0.0:
		# Clutch lever ahead of the left grip: pivot perch on the bar, painted blade out past the grip.
		var piv: Vector2 = _p2(Vector3(0.5, 0.05, -0.1), sgn, yaw)
		var bend: Vector2 = _p2(Vector3(0.66, 0.07, -0.2), sgn, yaw)
		var tip: Vector2 = _p2(Vector3(1.04, 0.06, -0.12), sgn, yaw)
		var lw: float = 0.05 * u * gs.z
		draw_circle(piv, lw * 1.2, CHROME_MID)
		var blade: PackedVector2Array = PackedVector2Array([piv, bend, tip])
		draw_polyline(blade, Color(0.03, 0.06, 0.18), lw * 1.35, true)
		draw_polyline(blade, LEVER, lw, true)
		draw_polyline(PackedVector2Array([bend, tip]), LEVER_HI, maxf(lw * 0.25, 1.0), true)
		draw_circle(tip, lw * 0.6, LEVER)
		draw_circle(piv, lw * 0.5, CHROME_HI)
	# Switch box inboard of the grip: big on the left (lights, horn, dip), small on the right.
	var big: bool = sgn < 0.0
	var bw: float = (0.17 if big else 0.12) * u * gs.z
	var bh: float = (0.2 if big else 0.16) * u * gs.z
	var bc: Vector2 = Vector2(gs.x, gs.y) + Vector2(-sgn * bw * 0.15, bh * 0.12)
	var box: Rect2 = Rect2(bc - Vector2(bw, bh) * 0.5, Vector2(bw, bh))
	draw_rect(box.grow(1.5), Color(0, 0, 0, 0.8))
	draw_rect(box, PLASTIC)
	draw_rect(Rect2(box.position, Vector2(bw, bh * 0.2)), PLASTIC_HI)
	if big:
		draw_rect(Rect2(box.position + Vector2(bw * 0.18, bh * 0.38), Vector2(bw * 0.28, bh * 0.2)), Color(0.42, 0.43, 0.46))
		draw_rect(Rect2(box.position + Vector2(bw * 0.56, bh * 0.38), Vector2(bw * 0.26, bh * 0.2)), Color(0.42, 0.43, 0.46))
		draw_rect(Rect2(box.position + Vector2(bw * 0.3, bh * 0.68), Vector2(bw * 0.4, bh * 0.14)), Color(0.55, 0.56, 0.6))
	else:
		draw_rect(Rect2(box.position + Vector2(bw * 0.25, bh * 0.4), Vector2(bw * 0.5, bh * 0.26)), KILL_RED)
	# Thick rubber grip (gear twist on the left, throttle on the right) with grooves and an end cap.
	var grip: Array[Vector3] = _pts(sgn, yaw, GRIP_FROM, BAR.size() - 1)
	_tube(grip, GRIP_R * u, Color(0.0, 0.0, 0.0), RUBBER, RUBBER_HI, false)
	var a: Vector3 = grip[0]
	var b: Vector3 = grip[grip.size() - 1]
	var av: Vector2 = Vector2(a.x, a.y)
	var bv: Vector2 = Vector2(b.x, b.y)
	var dir: Vector2 = (bv - av).normalized()
	var nrm: Vector2 = dir.orthogonal()
	var gr: float = GRIP_R * u
	for k: int in 7:
		var t: float = 0.2 + float(k) * 0.11
		var q: Vector2 = av.lerp(bv, t)
		var hw: float = gr * lerpf(a.z, b.z, t) * 0.9
		draw_line(q - nrm * hw, q + nrm * hw, Color(0.0, 0.0, 0.0, 0.55), maxf(gr * 0.08, 1.0), true)
	# Flange where the grip meets the switch box (the twist ring on the gear grip).
	var fl: Vector2 = av.lerp(bv, 0.06)
	draw_line(fl - nrm * gr * a.z * 1.12, fl + nrm * gr * a.z * 1.12, Color(0.02, 0.02, 0.02), maxf(gr * 0.35 * a.z, 2.5), true)
	draw_line(fl - nrm * gr * a.z * 1.05, fl + nrm * gr * a.z * 1.05, RUBBER_HI, maxf(gr * 0.08 * a.z, 1.0), true)
	# Flat end cap, seen slightly from the end.
	var end: Vector2 = bv + dir * gr * 0.12 * b.z
	var cap: PackedVector2Array = PackedVector2Array()
	for i: int in 20:
		var ang: float = TAU * float(i) / 20.0
		cap.append(end + nrm * cos(ang) * gr * b.z * 0.98 + dir * sin(ang) * gr * b.z * 0.38)
	draw_colored_polygon(cap, Color(0.03, 0.03, 0.035))
	cap.append(cap[0])
	draw_polyline(cap, RUBBER_HI, maxf(gr * 0.08, 1.0), true)

func _nacelle(yaw: float, u: float) -> void:
	# The moulded headset cover: a rounded body, pinched to the bar's thickness at each side. Its
	# outline is built in bar space (so it turns with the bar) and projected.
	var ring: PackedVector2Array = PackedVector2Array()
	var n: int = 28
	for i: int in n:
		var ang: float = TAU * float(i) / float(n)
		var cx: float = cos(ang)
		var sz: float = sin(ang)
		var x: float = cx * NACELLE_HALF
		var side_pinch: float = lerpf(1.0, 0.45, pow(absf(cx), 6.0))
		var z: float = (sz * 0.3 - 0.08) * side_pinch
		var y: float = 0.08 + 0.11 * (1.0 - absf(cx)) * side_pinch
		ring.append(_p2(Vector3(x, y, z), 1.0, yaw))
	# Body + a darker lower skirt for volume.
	var skirt: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in ring:
		skirt.append(p + Vector2(0.0, 0.07 * u))
	draw_colored_polygon(skirt, Color(0.02, 0.02, 0.025))
	draw_colored_polygon(ring, PLASTIC)
	# Soft highlight along the rider-side edge.
	var hi: PackedVector2Array = PackedVector2Array()
	for i: int in range(n / 8, n * 3 / 8 + 1):
		hi.append(ring[i].lerp(ring[0].lerp(ring[n / 2], 0.5), 0.12))
	draw_polyline(hi, PLASTIC_HI, maxf(u * 0.025, 1.5), true)
	ring.append(ring[0])
	draw_polyline(ring, Color(0, 0, 0, 0.9), maxf(u * 0.012, 1.0), true)
	# Ignition / warning-lamp plate on the rider side, and the key.
	var plate_c: Vector2 = _p2(Vector3(0.12, 0.1, 0.1), 1.0, yaw)
	var pw: float = 0.12 * u
	var plate: Rect2 = Rect2(plate_c - Vector2(pw, pw * 0.5) * 0.5, Vector2(pw, pw * 0.5))
	draw_rect(plate, Color(0.78, 0.78, 0.74))
	draw_rect(plate, Color(0.3, 0.3, 0.3), false, 1.0)
	var key: Vector2 = _p2(Vector3(-0.15, 0.1, 0.08), 1.0, yaw)
	draw_circle(key, 0.035 * u, CHROME_MID)
	draw_circle(key, 0.017 * u, Color(0.05, 0.05, 0.05))
	# Small round speedometer on the top-front, in a chrome bezel with a blue rim.
	var sc: Vector3 = project(yawed(Vector3(0.0, 0.16, -0.12), 1.0, yaw))
	var c: Vector2 = Vector2(sc.x, sc.y)
	var sr: float = 0.11 * u * sc.z
	draw_circle(c + Vector2(0.0, sr * 0.25), sr * 1.25, Color(0.02, 0.02, 0.02))
	draw_circle(c, sr * 1.15, CHROME_MID)
	draw_arc(c, sr * 1.1, PI * 1.05, PI * 1.7, 10, CHROME_HI, maxf(sr * 0.08, 1.0), true)
	draw_circle(c, sr, DIAL)
	draw_circle(c, sr * 0.72, Color(0.86, 0.88, 0.92))
	for k: int in 7:
		var ang: float = PI * 0.8 + float(k) * (PI * 1.4 / 6.0)
		var d: Vector2 = Vector2(cos(ang), sin(ang))
		draw_line(c + d * sr * 0.5, c + d * sr * 0.68, Color(0.1, 0.1, 0.12), maxf(sr * 0.06, 1.0), true)
	var needle: float = PI * 0.8 + 0.3
	draw_line(c, c + Vector2(cos(needle), sin(needle)) * sr * 0.62, Color(0.85, 0.1, 0.08), maxf(sr * 0.08, 1.4), true)
	draw_circle(c, sr * 0.1, Color(0.1, 0.1, 0.1))
	draw_arc(c, sr * 0.92, PI * 1.1, PI * 1.55, 8, Color(1, 1, 1, 0.45), maxf(sr * 0.07, 1.0), true)
