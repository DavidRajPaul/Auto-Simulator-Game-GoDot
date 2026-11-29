class_name ViewRange
## Visibility-range hysteresis (Nov 29 device video: shop boards, lit signs, stalls, parked cars and
## people popping in and out at their range limit, over and over when the auto idles or the camera
## sways right at that distance). Godot's Mobile renderer can't fade visibility ranges, but with a
## margin a node only changes state once it is this far past the limit, so it stops flickering.
static func margin(end_m: float) -> float:
	return maxf(4.0, end_m * 0.1)
