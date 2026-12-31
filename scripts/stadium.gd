extends Node3D
# Builds the night stadium: pitch, lines, goals with nets, stands + crowd,
# floodlights, ad boards, scoreboard, sky, city silhouettes, palms, water tower.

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
	_build_pitch()
	_build_lines()
	_build_goals()
	_build_boards()
	_build_stands()
	_build_floodlights()
	_build_scoreboard()
	_build_surroundings()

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
	env.tonemap_exposure = 1.05
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.55
	moon.rotation_degrees = Vector3(-58, 35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 55.0
	add_child(moon)

func _build_sky() -> void:
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 150.0
	sm.height = 300.0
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

func _build_pitch() -> void:
	var mi = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(34.0, 23.0)
	mi.mesh = pm
	mi.material_override = models.grass_material()
	add_child(mi)
	var apron = MeshInstance3D.new()
	var am = PlaneMesh.new()
	am.size = Vector2(120.0, 120.0)
	apron.mesh = am
	apron.material_override = models.pbr("asphalt", Color(0.10, 0.11, 0.13), 0.95, true, 0.15)
	apron.position.y = -0.03
	add_child(apron)

func _add_box(size: Vector3, pos: Vector3, mat, parent = null) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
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
	lm.emission_energy_multiplier = 0.35
	var y = 0.015
	var w = 0.12
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, FZ), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, -FZ), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(FX, y, 0), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(-FX, y, 0), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_box(Vector3(w, 0.02, FZ * 2.0), Vector3(0, y, 0), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	add_child(spot)
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		_add_box(Vector3(w, 0.02, 6.4), Vector3(gx - s * 4.6, y, 0), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(4.6, 0.02, w), Vector3(gx - s * 2.3, y, 3.2), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(4.6, 0.02, w), Vector3(gx - s * 2.3, y, -3.2), lm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ps = MeshInstance3D.new()
		var pcm = CylinderMesh.new()
		pcm.top_radius = 0.1
		pcm.bottom_radius = 0.1
		pcm.height = 0.02
		ps.mesh = pcm
		ps.material_override = lm
		ps.position = Vector3(gx - s * 3.2, 0.02, 0)
		add_child(ps)

func _build_goals() -> void:
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.96, 0.96, 0.98)
	post_mat.roughness = 0.35
	post_mat.metallic = 0.2
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		for zs in [-1.0, 1.0]:
			var z = float(zs) * GOAL_W
			var post = MeshInstance3D.new()
			var pc = CylinderMesh.new()
			pc.top_radius = 0.06
			pc.bottom_radius = 0.06
			pc.height = GOAL_H + 0.06
			pc.radial_segments = 10
			post.mesh = pc
			post.material_override = post_mat
			post.position = Vector3(gx, (GOAL_H + 0.06) * 0.5, z)
			add_child(post)
			var bp = MeshInstance3D.new()
			var bpc = CylinderMesh.new()
			bpc.top_radius = 0.045
			bpc.bottom_radius = 0.045
			bpc.height = 1.76
			bpc.radial_segments = 8
			bp.mesh = bpc
			bp.material_override = post_mat
			bp.position = Vector3(gx + s * 1.55, 0.88, z)
			add_child(bp)
		var bar = MeshInstance3D.new()
		var bc = CylinderMesh.new()
		bc.top_radius = 0.06
		bc.bottom_radius = 0.06
		bc.height = GOAL_W * 2.0 + 0.12
		bc.radial_segments = 10
		bar.mesh = bc
		bar.material_override = post_mat
		bar.rotation.x = PI * 0.5
		bar.position = Vector3(gx, GOAL_H + 0.06, 0)
		add_child(bar)
		var tbar = MeshInstance3D.new()
		var tbc = CylinderMesh.new()
		tbc.top_radius = 0.045
		tbc.bottom_radius = 0.045
		tbc.height = GOAL_W * 2.0
		tbc.radial_segments = 8
		tbar.mesh = tbc
		tbar.material_override = post_mat
		tbar.rotation.x = PI * 0.5
		tbar.position = Vector3(gx + s * 1.55, 1.76, 0)
		add_child(tbar)
		# nets as thin slabs with net texture
		var m_back = models.net_material(10.0, 4.0)
		_add_box(Vector3(0.03, 1.76, GOAL_W * 2.0), Vector3(gx + s * 1.55, 0.88, 0), m_back).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(1.55, 0.03, GOAL_W * 2.0), Vector3(gx + s * 0.78, GOAL_H, 0), m_back).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m_side = models.net_material(4.0, 4.0)
		_add_box(Vector3(1.55, 1.76, 0.03), Vector3(gx + s * 0.78, 0.88, GOAL_W), m_side).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(1.55, 1.76, 0.03), Vector3(gx + s * 0.78, 0.88, -GOAL_W), m_side).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	var colors = [Color(0.08, 0.16, 0.38), Color(0.45, 0.08, 0.10), Color(0.08, 0.32, 0.22), Color(0.35, 0.26, 0.06)]
	for sz in [-1.0, 1.0]:
		var s = float(sz)
		for i in range(5):
			var x = -12.0 + 6.0 * float(i)
			_add_box(Vector3(5.85, 0.9, 0.12), Vector3(x, 0.45, WALL_Z * s), models.color_mat(colors[i % colors.size()], 0.7))
			_add_label(texts[i % texts.size()], Vector3(x, 0.48, (WALL_Z - 0.09) * s), PI if s > 0.0 else 0.0, 0.30)
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		for i in range(3):
			var z = -6.0 + 6.0 * float(i)
			_add_box(Vector3(0.12, 0.9, 5.7), Vector3(WALL_X * s2, 0.45, z), models.color_mat(colors[(i + 1) % colors.size()], 0.7))
			var ry = -PI * 0.5 if s2 > 0.0 else PI * 0.5
			_add_label(texts[(i + 2) % texts.size()], Vector3((WALL_X - 0.09) * s2, 0.48, z), ry, 0.30)

func _build_stands() -> void:
	var step_mat = models.pbr("paving", Color(0.22, 0.23, 0.26), 0.92, true, 0.35)
	var wall_mat = models.pbr("plaster", Color(0.26, 0.24, 0.22), 0.92, true, 0.25)
	var rows = 6
	for sz in [-1.0, 1.0]:
		var s = float(sz)
		for i in range(rows):
			var z = (WALL_Z + 1.1 + float(i) * 1.12) * s
			var ty = 0.5 + float(i) * 0.62
			_add_box(Vector3(33.0, 0.62, 1.18), Vector3(0, ty, z), step_mat)
			var q = MeshInstance3D.new()
			var qm = QuadMesh.new()
			qm.size = Vector2(32.6, 1.1)
			q.mesh = qm
			q.material_override = models.crowd_material(9.0)
			q.position = Vector3(0, ty + 0.31 + 0.56, z - 0.36 * s)
			q.rotation.y = 0.0 if s < 0.0 else PI
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q)
		var bz = (WALL_Z + 1.1 + float(rows) * 1.12 + 0.5) * s
		_add_box(Vector3(34.0, 7.0, 0.5), Vector3(0, 3.5, bz), wall_mat)
		_add_box(Vector3(34.0, 0.25, 8.2), Vector3(0, 7.2, (WALL_Z + 1.1 + 6.0 * 1.12 * 0.5) * s), models.color_mat(Color(0.07, 0.08, 0.10), 0.8))
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		for i in range(4):
			var x = (WALL_X + 0.9 + float(i) * 1.12) * s2
			var ty2 = 0.5 + float(i) * 0.62
			_add_box(Vector3(1.18, 0.62, 17.0), Vector3(x, ty2, 0), step_mat)
			var q2 = MeshInstance3D.new()
			var qm2 = QuadMesh.new()
			qm2.size = Vector2(16.6, 1.1)
			q2.mesh = qm2
			q2.material_override = models.crowd_material(5.0)
			q2.position = Vector3(x - 0.36 * s2, ty2 + 0.31 + 0.56, 0)
			q2.rotation.y = -PI * 0.5 if s2 > 0.0 else PI * 0.5
			q2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(q2)
		var bx2 = (WALL_X + 0.9 + 4.0 * 1.12 + 0.5) * s2
		_add_box(Vector3(0.5, 5.5, 18.0), Vector3(bx2, 2.75, 0), wall_mat)
	fans_root = Node3D.new()
	extra_root = Node3D.new()
	add_child(fans_root)
	add_child(extra_root)
	var rng = RandomNumberGenerator.new()
	rng.seed = 2026
	var placed = 0
	var tries = 0
	while placed < 10 and tries < 40:
		tries += 1
		var sz2 = -1.0 if placed % 2 == 0 else 1.0
		var row = rng.randi() % 3
		var fx = rng.randf_range(-14.0, 14.0)
		var fz = (WALL_Z + 1.1 + float(row) * 1.12) * sz2
		var fy = 0.5 + float(row) * 0.62 + 0.31
		var idx = 8 + (placed % 4)
		var fan = models.spawn_fan(idx)
		if fan == null:
			break
		fan.position = Vector3(fx, fy, fz)
		fan.rotation.y = 0.0 if sz2 < 0.0 else PI
		fans_root.add_child(fan)
		placed += 1
	var sign_lb = _add_label("كورتنا", Vector3(0, 9.6, WALL_Z + 4.15), PI, 0.022)
	sign_lb.modulate = Color(1.0, 0.85, 0.45)

func _build_floodlights() -> void:
	var pole_mat = models.color_mat(Color(0.14, 0.15, 0.18), 0.55, 0.6)
	var lamp_mat = models.glow_mat(Color(1.0, 0.95, 0.82), 4.0)
	var positions = [Vector3(18.0, 0, 12.2), Vector3(-18.0, 0, 12.2), Vector3(18.0, 0, -12.2), Vector3(-18.0, 0, -12.2)]
	for p in positions:
		var base = p as Vector3
		var pole = MeshInstance3D.new()
		var pc = CylinderMesh.new()
		pc.top_radius = 0.16
		pc.bottom_radius = 0.26
		pc.height = 15.0
		pc.radial_segments = 8
		pole.mesh = pc
		pole.material_override = pole_mat
		pole.position = base + Vector3(0, 7.5, 0)
		add_child(pole)
		var head = Node3D.new()
		head.position = base + Vector3(0, 15.2, 0)
		add_child(head)
		head.look_at(Vector3(0, 0.5, 0), Vector3.UP)
		_add_box(Vector3(3.4, 1.7, 0.3), Vector3.ZERO, pole_mat, head)
		for lx in range(-2, 2):
			for ly in range(-1, 1):
				var lamp = MeshInstance3D.new()
				var lb = BoxMesh.new()
				lb.size = Vector3(0.62, 0.62, 0.12)
				lamp.mesh = lb
				lamp.material_override = lamp_mat
				lamp.position = Vector3(0.80 * float(lx) + 0.40, 0.45 * float(ly) + 0.22, -0.22)
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				head.add_child(lamp)
		var halo = MeshInstance3D.new()
		var hq = QuadMesh.new()
		hq.size = Vector2(7.0, 7.0)
		halo.mesh = hq
		halo.material_override = models.additive_mat("glow", Color(1.0, 0.9, 0.65, 0.85), true)
		halo.position = Vector3(0, 0, -0.6)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(halo)
		var sp = SpotLight3D.new()
		sp.spot_range = 70.0
		sp.spot_angle = 44.0
		sp.spot_attenuation = 0.9
		sp.light_energy = 14.0
		sp.light_color = Color(1.0, 0.95, 0.84)
		sp.shadow_enabled = false
		head.add_child(sp)
		flood_lights.append(sp)
		var beam = MeshInstance3D.new()
		var bcm = CylinderMesh.new()
		bcm.top_radius = 5.2
		bcm.bottom_radius = 0.5
		bcm.height = 17.0
		bcm.radial_segments = 12
		bcm.rings = 1
		beam.mesh = bcm
		beam.material_override = models.additive_mat("beam", Color(1.0, 0.95, 0.8, 0.18), false)
		beam.rotation.x = -PI * 0.5
		beam.position = Vector3(0, 0, -8.6)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(beam)

func _build_scoreboard() -> void:
	var panel = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = Vector3(0.3, 3.0, 6.4)
	panel.mesh = bm
	panel.material_override = models.color_mat(Color(0.02, 0.025, 0.04), 0.5)
	panel.position = Vector3(17.9, 8.6, 0)
	add_child(panel)
	score_label = _add_label("٠ - ٠", Vector3(17.72, 9.0, 0), -PI * 0.5, 0.02)
	score_label.font_size = 120
	score_label.modulate = Color(1.0, 0.9, 0.55)
	time_label = _add_label("٢:٠٠", Vector3(17.72, 7.9, 0), -PI * 0.5, 0.011)
	time_label.font_size = 96
	time_label.modulate = Color(0.75, 0.95, 1.0)

func update_scoreboard(s_a: int, s_b: int, time_str: String) -> void:
	if score_label == null:
		return
	var st = "%s - %s" % [ar_digits(s_a), ar_digits(s_b)]
	if st != last_score_text:
		last_score_text = st
		score_label.text = st
	if time_str != last_time_text:
		last_time_text = time_str
		time_label.text = time_str

func _add_palm(pos: Vector3, sc: float) -> void:
	var root = Node3D.new()
	root.position = pos
	root.scale = Vector3(sc, sc, sc)
	root.rotation.y = randf() * TAU
	add_child(root)
	var trunk_mat = models.color_mat(Color(0.28, 0.20, 0.12), 0.95)
	var leaf_mat = models.color_mat(Color(0.08, 0.24, 0.09), 0.9)
	var trunk = MeshInstance3D.new()
	var tc = CylinderMesh.new()
	tc.top_radius = 0.14
	tc.bottom_radius = 0.22
	tc.height = 7.0
	tc.radial_segments = 8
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
		fm.size = Vector3(0.35, 0.05, 3.4)
		var frond = MeshInstance3D.new()
		frond.mesh = fm
		frond.material_override = leaf_mat
		frond.position = Vector3(0, 0, 1.7)
		frond.rotation.x = 0.55
		pivot.add_child(frond)

func _build_water_tower(pos: Vector3) -> void:
	var root = Node3D.new()
	root.position = pos
	add_child(root)
	var metal = models.color_mat(Color(0.20, 0.23, 0.28), 0.55, 0.5)
	var dark = models.color_mat(Color(0.12, 0.13, 0.16), 0.6, 0.4)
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

func _build_surroundings() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 912
	var house_mats = [
		models.pbr("plaster", Color(0.42, 0.36, 0.28), 0.95, true, 0.2),
		models.pbr("brick", Color(0.38, 0.24, 0.18), 0.95, true, 0.2),
		models.pbr("plaster", Color(0.30, 0.30, 0.32), 0.95, true, 0.2)
	]
	var win_mat = StandardMaterial3D.new()
	win_mat.albedo_texture = models.gen_texture("windows")
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.8, 0.45)
	win_mat.emission_texture = models.gen_texture("windows")
	win_mat.emission_energy_multiplier = 1.4
	win_mat.roughness = 0.6
	for i in range(22):
		var ang = TAU * float(i) / 22.0 + rng.randf_range(-0.08, 0.08)
		var rad = rng.randf_range(28.0, 40.0)
		var x = cos(ang) * rad
		var z = sin(ang) * rad
		if absf(z) < 18.0 and absf(x) < 19.0:
			continue
		var w = rng.randf_range(6.0, 10.0)
		var h = rng.randf_range(3.5, 7.0)
		var d = rng.randf_range(5.0, 8.0)
		var house = _add_box(Vector3(w, h, d), Vector3(x, h * 0.5, z), house_mats[i % house_mats.size()])
		house.rotation.y = -ang + PI * 0.5
		var win = _add_box(Vector3(w * 0.8, h * 0.55, 0.1), Vector3.ZERO, win_mat, house)
		win.position = Vector3(0, h * 0.06, d * 0.5 + 0.07)
		win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var palm_pos = [Vector3(20.5, 0, 16.0), Vector3(-20.5, 0, 16.0), Vector3(20.5, 0, -16.0), Vector3(-20.5, 0, -16.0), Vector3(24.0, 0, 6.0), Vector3(-24.0, 0, -7.0)]
	for pp in palm_pos:
		_add_palm(pp as Vector3, rng.randf_range(0.85, 1.15))
	_build_water_tower(Vector3(26.0, 0, 24.0))

func apply_quality(shadows_on: bool, high: bool, crowd_on: bool) -> void:
	if moon != null:
		moon.shadow_enabled = shadows_on
	if fans_root != null:
		fans_root.visible = crowd_on and high
	if extra_root != null:
		extra_root.visible = high
