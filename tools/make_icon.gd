extends SceneTree
# Build-time generator for the Kortna app icons.

func _init() -> void:
	_make(192, "res://icon_192.png")
	_make(432, "res://icon_432.png")
	_make(432, "res://icon_432_bg.png")
	quit()

func _make(size: int, path: String) -> void:
	var img = Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var u = float(x) / float(size)
			var v = float(y) / float(size)
			var c = Color(0.012, 0.022, 0.065).lerp(Color(0.055, 0.085, 0.17), clampf(v * 1.5, 0.0, 1.0))
			var d1 = sqrt((u - 0.14) * (u - 0.14) + (v - 0.18) * (v - 0.18))
			var d2 = sqrt((u - 0.86) * (u - 0.86) + (v - 0.18) * (v - 0.18))
			var g1 = clampf(1.0 - d1 / 0.34, 0.0, 1.0)
			var g2 = clampf(1.0 - d2 / 0.34, 0.0, 1.0)
			c = c.lerp(Color(1.0, 0.95, 0.78), g1 * g1 * 0.6)
			c = c.lerp(Color(1.0, 0.95, 0.78), g2 * g2 * 0.6)
			if v > 0.52:
				var k = (v - 0.52) / 0.48
				var stripe = int(floor(u * 10.0)) % 2
				var gcol = Color(0.10, 0.34, 0.10)
				if stripe == 1:
					gcol = Color(0.13, 0.42, 0.12)
				gcol = gcol.lerp(Color(0.02, 0.09, 0.03), k * 0.45)
				var dxx = u - 0.5
				var dyy = v - 0.80
				var rim = sqrt(dxx * dxx + dyy * dyy * 2.6)
				if absf(dxx) < 0.008 or (rim > 0.16 and rim < 0.178):
					gcol = Color(0.92, 0.95, 0.92)
				c = gcol
			var bx = u - 0.5
			var by = v - 0.62
			var bd = sqrt(bx * bx + by * by)
			if bd < 0.185:
				c = Color(0.96, 0.96, 0.94)
				var ang = atan2(by, bx)
				if bd < 0.07 or (bd > 0.105 and bd < 0.145 and absf(sin(ang * 5.0)) < 0.28):
					c = Color(0.06, 0.06, 0.07)
				var sh = clampf(1.0 - (bx * 0.6 + by * 0.9) * 2.2, 0.55, 1.0)
				c = Color(c.r * sh, c.g * sh, c.b * sh)
			img.set_pixel(x, y, c)
	img.save_png(path)
	print("icon saved: ", path)
