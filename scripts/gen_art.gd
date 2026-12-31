extends RefCounted
# Procedural art generators for Kortna (used at build time, and as runtime fallback).

func ball_image() -> Image:
	var w = 256
	var h = 128
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	var phi = (1.0 + sqrt(5.0)) * 0.5
	var raw = [
		Vector3(0, 1, phi), Vector3(0, -1, phi), Vector3(0, 1, -phi), Vector3(0, -1, -phi),
		Vector3(1, phi, 0), Vector3(-1, phi, 0), Vector3(1, -phi, 0), Vector3(-1, -phi, 0),
		Vector3(phi, 0, 1), Vector3(-phi, 0, 1), Vector3(phi, 0, -1), Vector3(-phi, 0, -1)
	]
	var verts: Array = []
	for v in raw:
		verts.append((v as Vector3).normalized())
	for y in range(h):
		var tv = (float(y) + 0.5) / float(h)
		var sy = cos(tv * PI)
		var sr = sin(tv * PI)
		for x in range(w):
			var th = (float(x) + 0.5) / float(w) * TAU
			var d = Vector3(sr * cos(th), sy, sr * sin(th))
			var m = -2.0
			for vv in verts:
				var dd = d.dot(vv)
				if dd > m:
					m = dd
			var col = Color(0.95, 0.95, 0.93)
			if m > 0.94:
				col = Color(0.05, 0.05, 0.06)
			elif m > 0.93:
				col = Color(0.22, 0.22, 0.24)
			img.set_pixel(x, y, col)
	return img

func crowd_image() -> Image:
	var w = 320
	var h = 110
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.03, 0.04, 0.07))
	var rng = RandomNumberGenerator.new()
	rng.seed = 9173
	var palette = [Color(0.88, 0.87, 0.84), Color(0.80, 0.12, 0.10), Color(0.92, 0.75, 0.16), Color(0.10, 0.26, 0.66), Color(0.10, 0.46, 0.28), Color(0.16, 0.16, 0.19), Color(0.86, 0.44, 0.10), Color(0.95, 0.95, 0.95), Color(0.42, 0.12, 0.50)]
	var skins = [Color(0.64, 0.44, 0.30), Color(0.46, 0.30, 0.20), Color(0.76, 0.56, 0.40), Color(0.33, 0.21, 0.14)]
	for r in range(2):
		var top = r * 55
		var dim = 0.94 - float(r) * 0.14
		var x = 2
		while x < w - 10:
			var pw = 20 + int(rng.randf() * 8.0)
			var body: Color = palette[int(rng.randf() * float(palette.size()))] * dim
			var skin: Color = skins[int(rng.randf() * float(skins.size()))] * dim
			img.fill_rect(Rect2i(x, top + 24, pw, 32), body)
			img.fill_rect(Rect2i(x + 3, top + 18, pw - 6, 8), body)
			var hx = x + pw / 2 - 6
			img.fill_rect(Rect2i(hx, top + 4, 12, 14), skin)
			img.fill_rect(Rect2i(hx - 1, top + 2, 14, 5), Color(0.10, 0.08, 0.07) * dim)
			x += pw + 1
	return img

func sky_image() -> Image:
	var w = 512
	var h = 256
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var t = float(y) / float(h)
		var c = Color(0.010, 0.014, 0.050)
		if t < 0.46:
			c = Color(0.010, 0.014, 0.050).lerp(Color(0.040, 0.060, 0.150), t / 0.46)
		elif t < 0.52:
			c = Color(0.040, 0.060, 0.150).lerp(Color(0.200, 0.120, 0.070), (t - 0.46) / 0.06)
		else:
			c = Color(0.200, 0.120, 0.070).lerp(Color(0.015, 0.016, 0.020), minf((t - 0.52) / 0.18, 1.0))
		img.fill_rect(Rect2i(0, y, w, 1), c)
	var rng = RandomNumberGenerator.new()
	rng.seed = 5150
	for i in range(220):
		var sx = int(rng.randf() * float(w))
		var sy = int(rng.randf() * float(h) * 0.42)
		var br = 0.55 + rng.randf() * 0.45
		img.set_pixel(sx, sy, Color(br, br, br * 1.05))
	var mx = 380.0
	var my = 52.0
	for yy in range(int(my) - 22, int(my) + 23):
		for xx in range(int(mx) - 22, int(mx) + 23):
			if xx < 0 or xx >= w or yy < 0 or yy >= h:
				continue
			var dx = float(xx) - mx
			var dy = float(yy) - my
			var dd = sqrt(dx * dx + dy * dy)
			if dd < 15.0:
				img.set_pixel(xx, yy, Color(0.92, 0.94, 0.88))
			elif dd < 22.0:
				var a = (1.0 - (dd - 15.0) / 7.0) * 0.5
				img.set_pixel(xx, yy, Color(0.10, 0.13, 0.25).lerp(Color(0.45, 0.52, 0.70), a))
	return img

func net_image() -> Image:
	var s = 64
	var img = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.90, 0.94, 1.0, 0.0))
	for y in range(s):
		for x in range(s):
			if (x + y) % 8 == 0 or (x - y + 64) % 8 == 0:
				img.set_pixel(x, y, Color(0.90, 0.94, 1.0, 0.82))
	return img

func glow_image() -> Image:
	var s = 64
	var img = Image.create(s, s, false, Image.FORMAT_RGBA8)
	var c = float(s - 1) * 0.5
	for y in range(s):
		for x in range(s):
			var dx = float(x) - c
			var dy = float(y) - c
			var d = clampf(sqrt(dx * dx + dy * dy) / c, 0.0, 1.0)
			var a = pow(1.0 - d, 2.2)
			img.set_pixel(x, y, Color(1.0, 0.97, 0.88, a))
	return img

func beam_image() -> Image:
	var w = 16
	var h = 64
	var img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var t = float(y) / float(h - 1)
		var a = (1.0 - t) * 0.55 + 0.05
		for x in range(w):
			var e = 1.0 - absf(float(x) / float(w - 1) - 0.5) * 2.0
			img.set_pixel(x, y, Color(1.0, 0.96, 0.85, a * (0.35 + 0.65 * e)))
	return img

func ring_image() -> Image:
	var s = 128
	var img = Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var c = float(s - 1) * 0.5
	for y in range(s):
		for x in range(s):
			var dx = float(x) - c
			var dy = float(y) - c
			var d = sqrt(dx * dx + dy * dy)
			if d > 42.0 and d < 58.0:
				var e = 1.0 - absf(d - 50.0) / 8.0
				img.set_pixel(x, y, Color(1, 1, 1, clampf(e, 0.0, 1.0)))
	return img

func windows_image() -> Image:
	var w = 128
	var h = 64
	var img = Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.02, 0.02, 0.03))
	var rng = RandomNumberGenerator.new()
	rng.seed = 771
	for row in range(3):
		for col in range(7):
			var colr = Color(0.03, 0.035, 0.05)
			if rng.randf() < 0.45:
				colr = Color(0.95, 0.75, 0.35) if rng.randf() < 0.7 else Color(0.55, 0.70, 0.95)
			img.fill_rect(Rect2i(6 + col * 17, 8 + row * 18, 9, 10), colr)
	return img
