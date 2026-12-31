extends Node
# Kortna broadcast camera controller.
# Attached to the main game node by stadium.gd. Drives the Camera3D for every
# state (menu orbit, intro swoop, play broadcast view, goal close-up) and
# exposes explicit one-frame shot placements for the CI screenshot runner.

var game = null
var arena = null
var _pos = Vector3(0.0, 25.0, 31.0)
var _look = Vector3(0.0, 0.5, 0.0)
var _ang = 0.0
var _diag_done = false
var _diag_frames = 0

const PLAY_FOV = 38.0

func _ready() -> void:
	game = get_parent()
	process_priority = 20

func _process(delta: float) -> void:
	if game == null:
		return
	if arena == null:
		arena = game.get("arena")
	if not _diag_done:
		_diag_frames += 1
		if arena != null and _diag_frames > 4:
			_diag_done = true
			_print_diag()
	var st = String(game.state)
	if st == "frozen" or st == "paused":
		return
	_ang += delta
	if st == "menu" or st == "ended":
		_orbit()
	elif st == "intro":
		_intro()
	elif st == "play":
		if arena != null and String(arena.phase) == "goal":
			_goal_smooth(delta)
		else:
			_play_smooth(delta)

func _apply(pos: Vector3, look: Vector3, fov: float) -> void:
	var cam = game.camera
	if cam == null:
		return
	cam.global_position = pos
	cam.look_at(look, Vector3.UP)
	cam.fov = fov

func play_targets() -> Array:
	var bx = 0.0
	if arena != null:
		bx = float(arena.ball_pos.x)
	var cx = clampf(bx * 0.14, -2.5, 2.5)
	var lx = clampf(bx * 0.30, -3.5, 3.5)
	return [Vector3(cx, 25.0, 31.0), Vector3(lx, 0.4, 0.0)]

func goal_targets() -> Array:
	var c = Vector3(0.0, 0.0, 0.0)
	if arena != null:
		if arena.scorer != null:
			c = arena.scorer.position
		else:
			c = arena.ball_pos
	var cam_x = clampf(c.x - 2.5, -10.5, 10.5)
	var cam_z = clampf(c.z + 8.5, 4.0, 12.5)
	return [Vector3(cam_x, 6.6, cam_z), Vector3(clampf(c.x, -13.0, 13.0), 1.1, clampf(c.z, -9.0, 9.0))]

func _play_smooth(delta: float) -> void:
	var t = play_targets()
	var k = clampf(delta * 2.6, 0.0, 1.0)
	_pos = _pos.lerp(t[0], k)
	_look = _look.lerp(t[1], k)
	_apply(_pos, _look, PLAY_FOV)

func _goal_smooth(delta: float) -> void:
	var t = goal_targets()
	var k = clampf(delta * 2.2, 0.0, 1.0)
	_pos = _pos.lerp(t[0], k)
	_look = _look.lerp(t[1], k)
	_apply(_pos, _look, 42.0)

func _orbit() -> void:
	var r = 35.0
	var px = cos(_ang * 0.07) * r
	var pz = sin(_ang * 0.07) * r * 0.8
	var py = 23.0 + sin(_ang * 0.16) * 1.0
	_apply(Vector3(px, py, pz), Vector3(0.0, 2.0, 0.0), 46.0)

func _intro() -> void:
	var st = float(game.state_t)
	var k = clampf(st / 2.0, 0.0, 1.0)
	var e = k * k * (3.0 - 2.0 * k)
	var p0 = Vector3(0.0, 30.0, 36.0)
	var l0 = Vector3(0.0, 0.0, 0.0)
	var t = play_targets()
	_pos = p0.lerp(t[0], e)
	_look = l0.lerp(t[1], e)
	_apply(_pos, _look, lerpf(46.0, PLAY_FOV, e))

func shot(which: String) -> void:
	if which == "menu":
		_apply(Vector3(26.0, 17.0, 27.0), Vector3(0.0, 3.0, 0.0), 46.0)
	elif which == "play":
		var t = play_targets()
		_pos = t[0]
		_look = t[1]
		_apply(_pos, _look, PLAY_FOV)
	elif which == "celebration":
		var g = goal_targets()
		_pos = g[0]
		_look = g[1]
		_apply(_pos, _look, 42.0)
	elif which == "result":
		_apply(Vector3(0.0, 26.0, 32.0), Vector3(0.0, 0.5, 0.0), 40.0)

# ---------- diagnostics (printed into the CI log) ----------

func _print_diag() -> void:
	print("MATDIAG players=", arena.players.size())
	var p = null
	for q in arena.players:
		if q != null and q.rig != null:
			p = q
			break
	if p == null:
		print("MATDIAG no player rig")
		return
	print("MATDIAG fallback=", p.fallback, " has_anim=", p.anim != null, " anim_map=", str(p.anim_map))
	if p.anim != null:
		print("MATDIAG anims=", str(p.anim.get_animation_list()))
	_diag_node(p.rig)

func _diag_node(n: Node) -> void:
	if n is MeshInstance3D:
		var mi = n as MeshInstance3D
		var sc = 0
		if mi.mesh != null:
			sc = mi.mesh.get_surface_count()
		print("MATDIAG mesh name=[", String(mi.name), "] surf=", sc, " skinned=", mi.skin != null)
		for i in range(sc):
			var base = null
			var mk = "orig_mat_%d" % i
			if mi.has_meta(mk):
				base = mi.get_meta(mk)
			else:
				base = mi.get_active_material(i)
			var nm = ""
			var tx = ""
			if base != null:
				nm = String(base.resource_name)
				if base is StandardMaterial3D:
					var sm = base as StandardMaterial3D
					if sm.albedo_texture != null:
						tx = String(sm.albedo_texture.resource_path)
			var met = [0.0, 0.0, 0.0, 0]
			if mi.mesh != null and mi.mesh is ArrayMesh:
				var arr = mi.mesh.surface_get_arrays(i)
				if arr != null and arr.size() > 0:
					var vs = arr[Mesh.ARRAY_VERTEX]
					if vs != null and vs.size() > 0:
						var sum_y = 0.0
						var lo = 999.0
						var hi = -999.0
						for k in range(vs.size()):
							var y = float(vs[k].y)
							sum_y += y
							if y < lo:
								lo = y
							if y > hi:
								hi = y
						met = [sum_y / float(vs.size()), lo, hi, vs.size()]
			print("MATDIAG   s", i, " name=[", nm, "] tex=[", tx, "] n=", int(met[3]), " yavg=", snappedf(float(met[0]), 0.01), " ylo=", snappedf(float(met[1]), 0.01), " yhi=", snappedf(float(met[2]), 0.01))
	for c in n.get_children():
		_diag_node(c)
