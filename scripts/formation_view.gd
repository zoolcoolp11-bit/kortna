extends Control
# Mini pitch diagram showing the starting XI of the chosen formation.

var slots = []
var shirt_color = Color(0.78, 0.06, 0.08)
var shorts_color = Color(0.95, 0.95, 0.95)
var ui_font = null

func _draw() -> void:
	var w = size.x
	var h = size.y
	if w < 20.0 or h < 20.0:
		return
	draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.16, 0.07))
	var line = Color(0.88, 0.93, 0.90, 0.75)
	draw_rect(Rect2(8, 8, w - 16, h - 16), line, false, 2.0)
	var mid_y = h * 0.5
	draw_line(Vector2(8, mid_y), Vector2(w - 8, mid_y), line, 2.0)
	draw_arc(Vector2(w * 0.5, mid_y), minf(w, h) * 0.13, 0.0, TAU, 32, line, 2.0)
	draw_rect(Rect2(w * 0.28, 8, w * 0.44, h * 0.14), line, false, 2.0)
	draw_rect(Rect2(w * 0.28, h - 8 - h * 0.14, w * 0.44, h * 0.14), line, false, 2.0)
	for i in range(slots.size()):
		var sl = slots[i]
		var sx = float(sl[1])
		var sz = float(sl[2])
		var py = h * (0.88 - (sx + 0.94) * 0.55)
		py = clampf(py, h * 0.12, h * 0.90)
		var px = w * (0.5 + 0.38 * sz)
		var col = shirt_color
		if String(sl[0]) == "GK":
			col = Color(0.95, 0.78, 0.10)
		draw_circle(Vector2(px, py), 11.5, Color(0.02, 0.03, 0.05, 0.55))
		draw_circle(Vector2(px, py), 9.5, col)
		draw_arc(Vector2(px, py), 9.5, 0.0, TAU, 24, Color(1, 1, 1, 0.85), 1.5)
		if ui_font != null:
			var t = str(i + 1)
			var ts = ui_font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			var tc = Color(0.05, 0.05, 0.05) if col.get_luminance() > 0.55 else Color(1, 1, 1)
			draw_string(ui_font, Vector2(px - ts.x * 0.5, py + ts.y * 0.32), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tc)
