extends Node3D
# Kortna night stadium: pitch, lines, goals, LED boards, open stands with
# tiled crowds, floodlight towers, scoreboard, night sky and city skyline.
# Built for the broadcast camera (scripts/broadcast_cam.gd): the near stand is
# low and there are no roofs, so nothing blocks the pitch view.

const FX = 14.0
const FZ = 9.0
const GOAL_W = 2.2
const GOAL_H = 2.0
const WALL_Z = 10.1
const WALL_X = 16.0

var game = null
var models = null
var moon = null
var fans_root = null
var extra_root = null
var score_label = null
var time_label = null
var flood_lights: Array = []
var last_score_text = ""
var last_time_text = ""

func build(g) -> void:
	game = g
	models = game.models
	_build_env()
	_build_sky()
	_build_ground()
	_build_lines()
	_build_goals()
	_build_boards()
	_build_stands()
	_build_floodlights()
	_build_scoreboard()
	_build_city()
	fans_root = Node3D.new()
	extra_root = Node3D.new()
	add_child(fans_root)
	add_child(extra_root)
	if game.get_node_or_null("BroadcastCam") == null:
		var cam_ctl = load("res://scripts/broadcast_cam.gd").new()
		cam_ctl.name = "BroadcastCam"
		game.add_child(cam_ctl)

func ar_digits(n: int) -> String:
	var s = str(n)
	var out = ""
	for i in range(s.length()):
		var ch = s.substr(i, 1)
		var code = ch.unicode_at(0)
		if code >= 48 and code <= 57:
			out += String.chr(1632 + (code - 48))
		else:
			out += ch
	return out

func _build_env() -> void:
	var we = WorldEnvironment.new()
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.015, 0.040)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.36, 0.55)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.70, 0.78, 1.0)
	moon.light_energy = 0.40
	moon.rotation_degrees = Vector3(-60, 35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)

func _build_sky() -> void:
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 220.0
	sm.height = 440.0
	sm.radial_segments = 32
	sm.rings = 16
	mi.mesh = sm
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = models.gen_texture("sky")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _build_ground() -> void:
	var mi = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(34.0, 20.2)
	mi.mesh = pm
	mi.material_override = models.grass_material()
	add_child(mi)
	var apron = MeshInstance3D.new()
	var am = PlaneMesh.new()
	am.size = Vector2(190.0, 190.0)
	apron.mesh = am
	apron.material_override = models.color_mat(Color(0.050, 0.054, 0.065), 0.96)
	apron.position.y = -0.04
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(apron)

func _add_box(size: Vector3, pos: Vector3, mat, parent = null, no_shadow = false) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if no_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == null:
		add_child(mi)
	else:
		parent.add_child(mi)
	return mi

func _build_lines() -> void:
	var lm = StandardMaterial3D.new()
	lm.albedo_color = Color(0.90, 0.92, 0.95)
	lm.roughness = 0.8
	lm.emission_enabled = true
	lm.emission = Color(0.8, 0.85, 0.9)
	lm.emission_energy_multiplier = 0.25
	var y = 0.015
	var w = 0.12
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, FZ), lm, null, true)
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, -FZ), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(FX, y, 0), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(-FX, y, 0), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0), Vector3(0, y, 0), lm, null, true)
	var torus = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 2.75
	tm.outer_radius = 2.87
	tm.rings = 40
	tm.ring_segments = 6
	torus.mesh = tm
	torus.material_override = lm
	torus.position = Vector3(0, 0.02, 0)
	torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(torus)
	var spot = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.12
	cm.height = 0.02
	spot.mesh = cm
	spot.material_override = lm
	spot.position = Vector3(0, 0.02, 0)
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spot)
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		_add_box(Vector3(w, 0.02, 6.4), Vector3(gx - s * 4.6, y, 0), lm, null, true)
		_add_box(Vector3(4.6, 0.02, w), Vector3(gx - s * 2.3, y, 3.2), lm, null, true)
		_add_box(Vector3(4.6, 0.02, w), Vector3(gx - s * 2.3, y, -3.2), lm, null, true)
		var ps = MeshInstance3D.new()
		var pcm = CylinderMesh.new()
		pcm.top_radius = 0.1
		pcm.bottom_radius = 0.1
		pcm.height = 0.02
		ps.mesh = pcm
		ps.material_override = lm
		ps.position = Vector3(gx - s * 3.2, 0.02, 0)
		ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ps)

func _build_goals() -> void:
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.94, 0.95, 0.97)
	post_mat.roughness = 0.35
	post_mat.metallic = 0.2
	var m_back = models.net_material(10.0, 4.0)
	var m_side = models.net_material(4.0, 4.0)
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		for zs in [-1.0, 1.0]:
			var z = float(zs) * GOAL_W
			var pc = CylinderMesh.new()
			pc.top_radius = 0.06
			pc.bottom_radius = 0.06
			pc.height = GOAL_H + 0.06
			pc.radial_segments = 10
			var post = MeshInstance3D.new()
			post.mesh = pc
			post.material_override = post_mat
			post.position = Vector3(gx, (GOAL_H + 0.06) * 0.5, z)
			add_child(post)
			var bpc = CylinderMesh.new()
			bpc.top_radius = 0.045
			bpc.bottom_radius = 0.045
			bpc.height = 1.76
			bpc.radial_segments = 8
			var bp = MeshInstance3D.new()
			bp.mesh = bpc
			bp.material_override = post_mat
			bp.position = Vector3(gx + s * 1.55, 0.88, z)
			add_child(bp)
		var bc = CylinderMesh.new()
		bc.top_radius = 0.06
		bc.bottom_radius = 0.06
		bc.height = GOAL_W * 2.0 + 0.12
		bc.radial_segments = 10
		var bar = MeshInstance3D.new()
		bar.mesh = bc
		bar.material_override = post_mat
		bar.rotation.x = PI * 0.5
		bar.position = Vector3(gx, GOAL_H + 0.06, 0)
		add_child(bar)
		var tbc = CylinderMesh.new()
		tbc.top_radius = 0.045
		tbc.bottom_radius = 0.045
		tbc.height = GOAL_W * 2.0
		tbc.radial_segments = 8
		var tbar = MeshInstance3D.new()
		tbar.mesh = tbc
		tbar.material_override = post_mat
		tbar.rotation.x = PI * 0.5
		tbar.position = Vector3(gx + s * 1.55, 1.76, 0)
		add_child(tbar)
		_add_box(Vector3(0.03, 1.76, GOAL_W * 2.0), Vector3(gx + s * 1.55, 0.88, 0), m_back, null, true)
		_add_box(Vector3(1.55, 0.03, GOAL_W * 2.0), Vector3(gx + s * 0.78, GOAL_H, 0), m_back, null, true)
		_add_box(Vector3(0.03, 1.76, 1.55), Vector3(gx + s * 0.78, 0.88, GOAL_W), m_side, null, true)
		_add_box(Vector3(0.03, 1.76, 1.55), Vector3(gx + s * 0.78, 0.88, -GOAL_W), m_side, null, true)

func _add_label(text: String, pos: Vector3, rot_y: float, px: float) -> Label3D:
	var lb = Label3D.new()
	lb.text = text
	lb.font = game.ui_font
	lb.font_size = 96
	lb.pixel_size = px
	lb.modulate = Color(1.0, 0.93, 0.72)
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = true
	lb.position = pos
	lb.rotation.y = rot_y
	lb.width = 800.0
	lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(lb)
	return lb

func _build_boards() -> void:
	var texts = ["كورتنا", "Stikzo", "ونسة", "يلا كورة", "السوداني الأصيل", "حكايتنا"]
	var colors = [Color(0.05, 0.11, 0.28), Color(0.30, 0.05, 0.07), Color(0.05, 0.22, 0.15), Color(0.24, 0.18, 0.04)]
	for sz in [-1.0, 1.0]:
		var s = float(sz)
		var bh = 0.72
		for i in range(6):
			var x = -13.0 + 5.2 * float(i)
			_add_box(Vector3(5.05, bh, 0.12), Vector3(x, bh * 0.5, WALL_Z * s), models.color_mat(colors[i % colors.size()], 0.7))
			_add_label(texts[i % texts.size()], Vector3(x, bh * 0.5, (WALL_Z - 0.08) * s), PI if s > 0.0 else 0.0, 0.0055)
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		for i in range(3):
			var z = -6.0 + 6.0 * float(i)
			_add_box(Vector3(0.12, 0.72, 5.7), Vector3(WALL_X * s2, 0.36, z), models.color_mat(colors[(i + 1) % colors.size()], 0.7))
			var ry = -PI * 0.5 if s2 > 0.0 else PI * 0.5
			_add_label(texts[(i + 2) % texts.size()], Vector3((WALL_X - 0.08) * s2, 0.36, z), ry, 0.0055)

func _crowd_quad(width: float, height: float, pos: Vector3, rot_y: float, tiles: float) -> void:
	var q = MeshInstance3D.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(width, height)
	q.mesh = qm
	q.material_override = models.crowd_material(tiles)
	q.position = pos
	q.rotation.y = rot_y
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)

func _crowd_flat(width: float, depth: float, pos: Vector3, tiles: float) -> void:
	var q = MeshInstance3D.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(width, depth)
	q.mesh = qm
	q.material_override = models.crowd_material(tiles)
	q.position = pos
	q.rotation.x = -PI * 0.5
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)

func _build_stands() -> void:
	var step_mat = models.color_mat(Color(0.070, 0.074, 0.086), 0.95)
	var wall_mat = models.color_mat(Color(0.040, 0.043, 0.052), 0.92)
	var long_len = 54.0
	var side_len = 46.0
	# near side (camera side): low stand, 6 rows so it never blocks the pitch;
	# seated crowd lies flat on each tread so the broadcast view sees a packed block
	var near_rows = 6
	var near_d = 1.0
	var near_rise = 0.56
	var near_front = 10.75
	for i in range(near_rows):
		var ytop = 0.35 + float(i + 1) * near_rise
		var zc = near_front + (float(i) + 0.5) * near_d
		_add_box(Vector3(long_len, ytop, near_d), Vector3(0.0, ytop * 0.5, zc), step_mat, null, true)
		_crowd_flat(long_len, near_d * 0.94, Vector3(0.0, ytop + 0.02, zc), long_len / 3.0)
	_add_box(Vector3(long_len, 4.6, 0.5), Vector3(0.0, 2.3, near_front + float(near_rows) * near_d + 0.30), wall_mat, null, true)
	# far side: bigger stand, 12 rows
	var far_rows = 12
	var far_d = 0.95
	var far_rise = 0.62
	var far_front = -10.75
	for i in range(far_rows):
		var ytop2 = 0.35 + float(i + 1) * far_rise
		var zc2 = far_front - (float(i) + 0.5) * far_d
		_add_box(Vector3(long_len, ytop2, far_d), Vector3(0.0, ytop2 * 0.5, zc2), step_mat, null, true)
		_crowd_quad(long_len, 0.95, Vector3(0.0, ytop2 - 0.33, far_front - float(i) * far_d + 0.03), 0.0, long_len / 8.8)
	_add_box(Vector3(long_len, 9.4, 0.6), Vector3(0.0, 4.7, far_front - float(far_rows) * far_d - 0.30), wall_mat, null, true)
	# short sides
	var side_rows = 10
	var side_d = 0.95
	var side_rise = 0.62
	for sx in [-1.0, 1.0]:
		var s = float(sx)
		var front_x = 16.75 * s
		for i in range(side_rows):
			var ytop3 = 0.35 + float(i + 1) * side_rise
			var xc = front_x + s * (float(i) + 0.5) * side_d
			_add_box(Vector3(side_d, ytop3, side_len), Vector3(xc, ytop3 * 0.5, 0.0), step_mat, null, true)
			var ry = -PI * 0.5 if s > 0.0 else PI * 0.5
			_crowd_quad(side_len, 0.95, Vector3(front_x + s * float(i) * side_d - s * 0.03, ytop3 - 0.33, 0.0), ry, side_len / 8.8)
		_add_box(Vector3(0.6, 8.2, side_len), Vector3(front_x + s * float(side_rows) * side_d + s * 0.30, 4.1, 0.0), wall_mat, null, true)
	# low front rail in front of the nearest row on every side
	_add_box(Vector3(long_len, 0.75, 0.18), Vector3(0.0, 0.375, near_front - 0.12), wall_mat, null, true)
	_add_box(Vector3(long_len, 0.75, 0.18), Vector3(0.0, 0.375, far_front + 0.12), wall_mat, null, true)
	for sx2 in [-1.0, 1.0]:
		var s3 = float(sx2)
		_add_box(Vector3(0.18, 0.75, side_len), Vector3(17.55 * s3 - s3 * 0.9, 0.375, 0.0), wall_mat, null, true)

func _build_floodlights() -> void:
	var pole_mat = models.color_mat(Color(0.10, 0.11, 0.14), 0.55, 0.5)
	var lamp_mat = models.glow_mat(Color(1.0, 0.95, 0.82), 2.6)
	var positions = [Vector3(25.0, 0, 19.0), Vector3(-25.0, 0, 19.0), Vector3(25.0, 0, -19.0), Vector3(-25.0, 0, -19.0)]
	for p in positions:
		var base: Vector3 = p
		var pc = CylinderMesh.new()
		pc.top_radius = 0.18
		pc.bottom_radius = 0.34
		pc.height = 20.0
		pc.radial_segments = 8
		var pole = MeshInstance3D.new()
		pole.mesh = pc
		pole.material_override = pole_mat
		pole.position = base + Vector3(0, 10.0, 0)
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pole)
		var head = Node3D.new()
		head.position = base + Vector3(0, 20.6, 0)
		add_child(head)
		head.look_at(Vector3(0, 0.5, 0), Vector3.UP)
		_add_box(Vector3(3.8, 1.9, 0.30), Vector3.ZERO, pole_mat, head, true)
		for lx in range(-2, 2):
			for ly in range(-1, 1):
				var lb = BoxMesh.new()
				lb.size = Vector3(0.70, 0.50, 0.12)
				var lamp = MeshInstance3D.new()
				lamp.mesh = lb
				lamp.material_override = lamp_mat
				lamp.position = Vector3(0.80 * float(lx) + 0.40, 0.55 * float(ly) + 0.28, -0.22)
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				head.add_child(lamp)
		var sp = SpotLight3D.new()
		sp.spot_range = 95.0
		sp.spot_angle = 46.0
		sp.spot_attenuation = 0.9
		sp.spot_angle_attenuation = 0.8
		sp.light_energy = 2.4
		sp.light_color = Color(1.0, 0.96, 0.88)
		sp.shadow_enabled = false
		head.add_child(sp)

func _build_scoreboard() -> void:
	var bm = BoxMesh.new()
	bm.size = Vector3(8.4, 3.2, 0.35)
	var panel = MeshInstance3D.new()
	panel.mesh = bm
	panel.material_override = models.color_mat(Color(0.02, 0.025, 0.04), 0.5)
	panel.position = Vector3(0, 11.6, -23.3)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	score_label = _add_label("0 - 0", Vector3(0, 12.05, -23.08), 0.0, 0.022)
	score_label.font_size = 120
	score_label.modulate = Color(1.0, 0.9, 0.55)
	time_label = _add_label("00:00", Vector3(0, 10.85, -23.08), 0.0, 0.012)
	time_label.font_size = 96
	time_label.modulate = Color(0.75, 0.95, 1.0)

func update_scoreboard(s_a: int, s_b: int, time_str: String) -> void:
	if score_label == null:
		return
	var st = "%d - %d" % [s_a, s_b]
	if st != last_score_text:
		last_score_text = st
		score_label.text = st
	if time_str != last_time_text:
		last_time_text = time_str
		time_label.text = time_str

func _build_city() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 912
	var mats = [
		models.color_mat(Color(0.050, 0.055, 0.070), 0.95),
		models.color_mat(Color(0.058, 0.050, 0.050), 0.95),
		models.color_mat(Color(0.045, 0.050, 0.062), 0.95)
	]
	var win_mat = StandardMaterial3D.new()
	win_mat.albedo_texture = models.gen_texture("windows")
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.42)
	win_mat.emission_texture = models.gen_texture("windows")
	win_mat.emission_energy_multiplier = 1.3
	win_mat.roughness = 0.7
	win_mat.uv1_triplanar = true
	win_mat.uv1_world_triplanar = true
	win_mat.uv1_scale = Vector3(0.26, 0.26, 0.26)
	var beacon_mat = models.glow_mat(Color(1.0, 0.12, 0.08), 2.5)
	for i in range(52):
		var ang = TAU * float(i) / 52.0 + rng.randf_range(-0.05, 0.05)
		var rad = rng.randf_range(46.0, 76.0)
		var x = cos(ang) * rad
		var z = sin(ang) * rad
		var w = rng.randf_range(7.0, 14.0)
		var h = rng.randf_range(9.0, 27.0)
		var d = rng.randf_range(7.0, 11.0)
		var house = _add_box(Vector3(w, h, d), Vector3(x, h * 0.5, z), mats[i % mats.size()], null, true)
		house.rotation.y = -ang + PI * 0.5
		var win = _add_box(Vector3(w * 0.78, h * 0.62, 0.12), Vector3.ZERO, win_mat, house, true)
		win.position = Vector3(0, h * 0.10, d * 0.5 + 0.07)
		if h > 21.0:
			var beacon = MeshInstance3D.new()
			var bs = SphereMesh.new()
			bs.radius = 0.28
			bs.height = 0.56
			beacon.mesh = bs
			beacon.material_override = beacon_mat
			beacon.position = Vector3(x, h + 0.5, z)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beacon)

func apply_quality(shadows_on: bool, high: bool, crowd_on: bool) -> void:
	if moon != null:
		moon.shadow_enabled = shadows_on
	if fans_root != null:
		fans_root.visible = crowd_on and high
	if extra_root != null:
		extra_root.visible = high
