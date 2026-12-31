extends Node3D
# Builds the big night stadium: pitch, lines, goals, packed stands all round,
# floodlight towers, LED boards, scoreboard, sky and city skyline.

const FX = 14.0
const FZ = 9.0
const GOAL_W = 2.2
const GOAL_H = 2.0
const WALL_Z = 10.1
const WALL_X = 16.0

var game = null
var models = null
var moon: DirectionalLight3D = null
var fans_root: Node3D = null
var extra_root: Node3D = null
var score_label: Label3D = null
var time_label: Label3D = null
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
	env.background_color = Color(0.008, 0.012, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.50, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.45
	moon.rotation_degrees = Vector3(-58, 35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 55.0
	add_child(moon)

func _build_sky() -> void:
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 170.0
	sm.height = 340.0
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
	pm.size = Vector2(34.0, 23.0)
	mi.mesh = pm
	mi.material_override = models.grass_material()
	add_child(mi)
	var apron = MeshInstance3D.new()
	var am = PlaneMesh.new()
	am.size = Vector2(170.0, 170.0)
	apron.mesh = am
	apron.material_override = models.pbr("asphalt", Color(0.055, 0.06, 0.075), 0.96, true, 0.3)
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
	lm.albedo_color = Color(0.92, 0.94, 0.96)
	lm.roughness = 0.8
	lm.emission_enabled = true
	lm.emission = Color(0.85, 0.9, 0.95)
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
	post_mat.albedo_color = Color(0.96, 0.96, 0.98)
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
		for i in range(6):
			var x = -13.0 + 5.2 * float(i)
			_add_box(Vector3(5.05, 0.85, 0.12), Vector3(x, 0.43, WALL_Z * s), models.color_mat(colors[i % colors.size()], 0.7))
			_add_label(texts[i % texts.size()], Vector3(x, 0.46, (WALL_Z - 0.08) * s), PI if s > 0.0 else 0.0, 0.26)
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		for i in range(3):
			var z = -6.0 + 6.0 * float(i)
			_add_box(Vector3(0.12, 0.85, 5.7), Vector3(WALL_X * s2, 0.43, z), models.color_mat(colors[(i + 1) % colors.size()], 0.7))
			var ry = -PI * 0.5 if s2 > 0.0 else PI * 0.5
			_add_label(texts[(i + 2) % texts.size()], Vector3((WALL_X - 0.08) * s2, 0.46, z), ry, 0.26)

func _build_stands() -> void:
	var step_mat = models.pbr("paving", Color(0.16, 0.17, 0.19), 0.92, true, 0.55)
	var wall_mat = models.pbr("plaster", Color(0.12, 0.12, 0.14), 0.94, true, 0.35)
	var roof_mat = models.color_mat(Color(0.08, 0.09, 0.11), 0.7, 0.2)
	var rows = 10
	var depth = 0.88
	var rh = 0.74
	var z0 = WALL_Z + 1.25
	var x0 = WALL_X + 1.3
	# long sides
	for sz in [-1.0, 1.0]:
		var s = float(sz)
		for i in range(rows):
			var z = (z0 + float(i) * depth) * s
			var ty = 0.37 + float(i) * rh
			_add_box(Vector3(52.0, rh, depth + 0.08), Vector3(0, ty, z), step_mat, null, true)
			var q = MeshInstance3D.new()
			var qm = QuadMesh.new()
			qm.size = Vector2(51.6, 1.5)
			q.mesh = qm
			q.material_override = models.crowd_material(13.0)
			q.position = Vector3(0, ty + 0.34 + 0.55, z - 0.48 * s)
			q.rotation.y = PI if s > 0.0 else 0.0
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q)
		var bz = (z0 + float(rows) * depth + 0.4) * s
		_add_box(Vector3(53.0, 10.0, 0.7), Vector3(0, 5.0, bz), wall_mat, null, true)
		_add_box(Vector3(53.0, 0.35, 5.0), Vector3(0, 10.5, (bz - 1.6 * s)), roof_mat, null, true)
	# short sides
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		for i in range(rows):
			var x = (x0 + float(i) * depth) * s2
			var ty2 = 0.37 + float(i) * rh
			_add_box(Vector3(depth + 0.08, rh, 27.0), Vector3(x, ty2, 0), step_mat, null, true)
			var q2 = MeshInstance3D.new()
			var qm2 = QuadMesh.new()
			qm2.size = Vector2(26.6, 1.5)
			q2.mesh = qm2
			q2.material_override = models.crowd_material(6.8)
			q2.position = Vector3(x - 0.48 * s2, ty2 + 0.34 + 0.55, 0)
			q2.rotation.y = -PI * 0.5 if s2 > 0.0 else PI * 0.5
			q2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q2)
		var bx2 = (x0 + float(rows) * depth + 0.4) * s2
		_add_box(Vector3(0.7, 10.0, 27.4), Vector3(bx2, 5.0, 0), wall_mat, null, true)
		_add_box(Vector3(5.0, 0.35, 27.4), Vector3(bx2 - 1.6 * s2, 10.5, 0), roof_mat, null, true)
	# front advertising rail walls around pitch
	for sz in [-1.0, 1.0]:
		_add_box(Vector3(40.0, 0.65, 0.25), Vector3(0, 0.33, (WALL_Z + 0.9) * float(sz)), wall_mat, null, true)
	for sx in [-1.0, 1.0]:
		_add_box(Vector3(0.25, 0.65, 23.0), Vector3((WALL_X + 0.9) * float(sx), 0.33, 0), wall_mat, null, true)

func _build_floodlights() -> void:
	var pole_mat = models.color_mat(Color(0.12, 0.13, 0.16), 0.55, 0.6)
	var lamp_mat = models.glow_mat(Color(1.0, 0.96, 0.85), 5.0)
	var positions = [Vector3(22.0, 0, 17.0), Vector3(-22.0, 0, 17.0), Vector3(22.0, 0, -17.0), Vector3(-22.0, 0, -17.0)]
	for p in positions:
		var base: Vector3 = p
		var pc = CylinderMesh.new()
		pc.top_radius = 0.18
		pc.bottom_radius = 0.32
		pc.height = 21.0
		pc.radial_segments = 8
		var pole = MeshInstance3D.new()
		pole.mesh = pc
		pole.material_override = pole_mat
		pole.position = base + Vector3(0, 10.5, 0)
		pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pole)
		var head = Node3D.new()
		head.position = base + Vector3(0, 21.4, 0)
		add_child(head)
		head.look_at(Vector3(0, 0.5, 0), Vector3.UP)
		_add_box(Vector3(4.4, 2.2, 0.35), Vector3.ZERO, pole_mat, head, true)
		for lx in range(-2, 2):
			for ly in range(-1, 2):
				var lb = BoxMesh.new()
				lb.size = Vector3(0.74, 0.52, 0.12)
				var lamp = MeshInstance3D.new()
				lamp.mesh = lb
				lamp.material_override = lamp_mat
				lamp.position = Vector3(0.86 * float(lx) + 0.43, 0.55 * float(ly), -0.26)
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				head.add_child(lamp)
		var hq = QuadMesh.new()
		hq.size = Vector2(5.0, 5.0)
		var halo = MeshInstance3D.new()
		halo.mesh = hq
		halo.material_override = models.additive_mat("glow", Color(1.0, 0.93, 0.72, 0.30), true)
		halo.position = Vector3(0, 0, -0.7)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(halo)
		var sp = SpotLight3D.new()
		sp.spot_range = 90.0
		sp.spot_angle = 48.0
		sp.spot_attenuation = 0.8
		sp.light_energy = 6.5
		sp.light_color = Color(1.0, 0.96, 0.86)
		sp.shadow_enabled = false
		head.add_child(sp)
		flood_lights.append(sp)
		var bcm = CylinderMesh.new()
		bcm.top_radius = 3.4
		bcm.bottom_radius = 0.5
		bcm.height = 16.0
		bcm.radial_segments = 10
		bcm.rings = 1
		var beam = MeshInstance3D.new()
		beam.mesh = bcm
		beam.material_override = models.additive_mat("beam", Color(1.0, 0.95, 0.8, 0.055), false)
		beam.rotation.x = -PI * 0.5
		beam.position = Vector3(0, 0, -9.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(beam)

func _build_scoreboard() -> void:
	var bm = BoxMesh.new()
	bm.size = Vector3(8.0, 3.4, 0.35)
	var panel = MeshInstance3D.new()
	panel.mesh = bm
	panel.material_override = models.color_mat(Color(0.02, 0.025, 0.04), 0.5)
	panel.position = Vector3(0, 12.9, -21.6)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)
	score_label = _add_label("0 - 0", Vector3(0, 13.35, -21.38), 0.0, 0.022)
	score_label.font_size = 120
	score_label.modulate = Color(1.0, 0.9, 0.55)
	time_label = _add_label("00:00", Vector3(0, 12.15, -21.38), 0.0, 0.012)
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
		models.pbr("plaster", Color(0.10, 0.11, 0.14), 0.95, true, 0.35),
		models.pbr("brick", Color(0.11, 0.09, 0.09), 0.95, true, 0.35),
		models.pbr("plaster", Color(0.09, 0.10, 0.12), 0.95, true, 0.35)
	]
	var win_mat = StandardMaterial3D.new()
	win_mat.albedo_texture = models.gen_texture("windows")
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.78, 0.42)
	win_mat.emission_texture = models.gen_texture("windows")
	win_mat.emission_energy_multiplier = 1.5
	win_mat.roughness = 0.7
	win_mat.uv1_triplanar = true
	win_mat.uv1_world_triplanar = true
	win_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
	var beacon_mat = models.glow_mat(Color(1.0, 0.12, 0.08), 3.0)
	for i in range(44):
		var ang = TAU * float(i) / 44.0 + rng.randf_range(-0.05, 0.05)
		var rad = rng.randf_range(36.0, 62.0)
		var x = cos(ang) * rad
		var z = sin(ang) * rad
		var w = rng.randf_range(6.0, 12.0)
		var h = rng.randf_range(9.0, 26.0)
		var d = rng.randf_range(6.0, 10.0)
		var house = _add_box(Vector3(w, h, d), Vector3(x, h * 0.5, z), mats[i % mats.size()], null, true)
		house.rotation.y = -ang + PI * 0.5
		var dir = Vector3(-x, 0.0, -z).normalized()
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
	# a few palms inside the bowl corners
	var palm_pos = [Vector3(18.2, 0, 16.8), Vector3(-18.2, 0, 16.8), Vector3(18.2, 0, -16.8), Vector3(-18.2, 0, -16.8)]
	for pp in palm_pos:
		var real_palm = models.spawn_palm(8.5)
		if real_palm != null:
			real_palm.position = pp
			real_palm.rotation.y = rng.randf_range(0.0, TAU)
			add_child(real_palm)
		else:
			_add_palm(pp, rng.randf_range(0.9, 1.2))
	_build_water_tower(Vector3(29.0, 0, 27.0))

func _add_palm(pos: Vector3, sc: float) -> void:
	var root = Node3D.new()
	root.position = pos
	root.scale = Vector3(sc, sc, sc)
	root.rotation.y = randf() * TAU
	add_child(root)
	var trunk_mat = models.color_mat(Color(0.16, 0.12, 0.08), 0.95)
	var leaf_mat = models.color_mat(Color(0.05, 0.16, 0.06), 0.9)
	var tc = CylinderMesh.new()
	tc.top_radius = 0.12
	tc.bottom_radius = 0.20
	tc.height = 7.0
	tc.radial_segments = 8
	var trunk = MeshInstance3D.new()
	trunk.mesh = tc
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0, 3.5, 0)
	root.add_child(trunk)
	for i in range(8):
		var pivot = Node3D.new()
		pivot.position = Vector3(0, 7.0, 0)
		pivot.rotation.y = TAU * float(i) / 8.0
		root.add_child(pivot)
		var fm = BoxMesh.new()
		fm.size = Vector3(0.32, 0.05, 3.2)
		var frond = MeshInstance3D.new()
		frond.mesh = fm
		frond.material_override = leaf_mat
		frond.position = Vector3(0, 0, 1.6)
		frond.rotation.x = 0.55
		pivot.add_child(frond)

func _build_water_tower(pos: Vector3) -> void:
	var root = Node3D.new()
	root.position = pos
	add_child(root)
	var metal = models.color_mat(Color(0.16, 0.18, 0.22), 0.55, 0.5)
	var dark = models.color_mat(Color(0.09, 0.10, 0.12), 0.6, 0.4)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lc = CylinderMesh.new()
			lc.top_radius = 0.09
			lc.bottom_radius = 0.11
			lc.height = 8.0
			lc.radial_segments = 6
			var leg = MeshInstance3D.new()
			leg.mesh = lc
			leg.material_override = dark
			leg.position = Vector3(1.1 * float(sx), 4.0, 1.1 * float(sz))
			root.add_child(leg)
	var tk = CylinderMesh.new()
	tk.top_radius = 2.1
	tk.bottom_radius = 2.1
	tk.height = 2.6
	tk.radial_segments = 16
	var tank = MeshInstance3D.new()
	tank.mesh = tk
	tank.material_override = metal
	tank.position = Vector3(0, 9.2, 0)
	root.add_child(tank)
	var rc = CylinderMesh.new()
	rc.top_radius = 0.15
	rc.bottom_radius = 2.3
	rc.height = 1.3
	rc.radial_segments = 16
	var roof = MeshInstance3D.new()
	roof.mesh = rc
	roof.material_override = dark
	roof.position = Vector3(0, 11.15, 0)
	root.add_child(roof)

func apply_quality(shadows_on: bool, high: bool, crowd_on: bool) -> void:
	if moon != null:
		moon.shadow_enabled = shadows_on
	if fans_root != null:
		fans_root.visible = crowd_on and high
	if extra_root != null:
		extra_root.visible = high
