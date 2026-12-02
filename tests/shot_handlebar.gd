extends Control
## Renders HandlebarDial at several steer values side by side (SHOT_OUT = png path).

func _ready() -> void:
	get_window().size = Vector2i(1500, 330)
	var bg: ColorRect = ColorRect.new()
	bg.color = Color(0.35, 0.42, 0.5)
	bg.size = Vector2(1500, 330)
	add_child(bg)
	var vals: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
	for i: int in vals.size():
		var zone: Panel = Panel.new()
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.05, 0.07, 0.55)
		sb.set_corner_radius_all(18)
		zone.add_theme_stylebox_override("panel", sb)
		zone.position = Vector2(10 + i * 298, 40)
		zone.size = Vector2(285, 250)
		add_child(zone)
		var d: HandlebarDial = HandlebarDial.new()
		d.size = zone.size
		d.steer = vals[i]
		zone.add_child(d)
	for f: int in 40:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(OS.get_environment("SHOT_OUT") if OS.get_environment("SHOT_OUT") != "" else "/tmp/shots/handlebar.png")
	get_tree().quit()
