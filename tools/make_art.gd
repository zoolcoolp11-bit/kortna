extends SceneTree
# Build-time generator: writes procedural textures into res://textures/gen_*.png

func _init() -> void:
	var art = load("res://scripts/gen_art.gd").new()
	var dir = DirAccess.open("res://")
	if dir != null and not dir.dir_exists("textures"):
		dir.make_dir("textures")
	var items = {
		"ball": art.ball_image(),
		"net": art.net_image(),
		"crowd": art.crowd_image(),
		"sky": art.sky_image(),
		"glow": art.glow_image(),
		"beam": art.beam_image(),
		"ring": art.ring_image(),
		"windows": art.windows_image()
	}
	for k in items.keys():
		var p = "res://textures/gen_%s.png" % k
		items[k].save_png(p)
		print("gen art: ", p)
	quit()
