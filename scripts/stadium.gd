extends Node3D
# Kortna night stadium: wide pitch, lines, goals, clean LED boards, a closed
# bowl with instanced 3D spectators (bodies + heads MultiMesh per stand, no
# shadows), roofs with rim lamps, floodlight towers with beams and halos, light
# pools on the pitch, scoreboard, night sky and city skyline.

const FX = 20.0
const FZ = 13.0
const GOAL_W = 2.6
const GOAL_H = 2.2
const WALL_Z = 14.4
const WALL_X = 22.4
const PB_D = 6.4
const PB_W = 7.6
const SB_D = 2.6
const SB_W = 4.2
const NEAR_FRONT = 15.4
const FAR_FRONT = 15.4
const SIDE_FRONT = 23.0

const CROWD_PALETTE = [
	Color(0.86, 0.86, 0.84), Color(0.70, 0.09, 0.10), Color(0.86, 0.68, 0.12),
	Color(0.08, 0.20, 0.50), Color(0.06, 0.38, 0.20), Color(0.10, 0.10, 0.12),
	Color(0.72, 0.34, 0.07), Color(0.30, 0.48, 0.68), Color(0.34, 0.10, 0.36),
	Color(0.52, 0.50, 0.46), Color(0.16, 0.18, 0.24), Color(0.62, 0.60, 0.56)
]
const SKINS = [Color(0.74, 0.55, 0.42), Color(0.60, 0.42, 0.31), Color(0.46, 0.32, 0.23), Color(0.34, 0.24, 0.18)]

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
var _body_mesh = null
var _head_mesh = null
var _crowd_mat = null
var _mat_cache = {}
var crowd_total = 0

func build(g) -> void:
	game = g
	models = game.models
	extra_root = Node3D.new()
	add_child(extra_root)
	fans_root = Node3D.new()
	add_child(fans_root)
	_build_env()
	_build_sky()
	_build_ground()
	_build_lines()
	_build_goals()
	_build_boards()
	_build_stands()
	_build_banners()
	_build_crowd_flags()
	_build_roof()
	_build_floodlights()
	_build_light_pools()
	_build_scoreboard()
	_build_city()
	print("STADIUM built crowd=", crowd_total, " pitch=", FX * 2.0, "x", FZ * 2.0)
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
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.09, 0.17)
	env.fog_density = 0.0022
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.70, 0.78, 1.0)
	moon.light_energy = 0.40
	moon.rotation_degrees = Vector3(-60, 35, 0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	add_child(moon)

func _build_sky() -> void:
	var mi = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 300.0
	sm.height = 600.0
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
	pm.size = Vector2(FX * 2.0 + 1.2, FZ * 2.0 + 1.2)
	mi.mesh = pm
	mi.material_override = models.grass_material()
	add_child(mi)
	var ro = MeshInstance3D.new()
	var rm = PlaneMesh.new()
	rm.size = Vector2(FX * 2.0 + 7.4, FZ * 2.0 + 6.4)
	ro.mesh = rm
	ro.position.y = -0.012
	ro.material_override = models.color_mat(Color(0.020, 0.062, 0.030), 0.98)
	ro.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ro)
	var apron = MeshInstance3D.new()
	var am = PlaneMesh.new()
	am.size = Vector2(240.0, 240.0)
	apron.mesh = am
	apron.material_override = models.color_mat(Color(0.045, 0.050, 0.062), 0.96)
	apron.position.y = -0.03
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

func _add_cylinder(radius: float, height: float, pos: Vector3, mat, parent = null, top_radius = -1.0) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == null:
		add_child(mi)
	else:
		parent.add_child(mi)
	return mi

func _add_disc(radius: float, pos: Vector3, mat) -> void:
	var mi = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.012
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _arc(cx: float, cz: float, radius: float, a0: float, a1: float, mat) -> void:
	var segs = 8
	var prev = Vector2(cx + radius * cos(a0), cz + radius * sin(a0))
	for i in range(1, segs + 1):
		var a = a0 + (a1 - a0) * float(i) / float(segs)
		var cur = Vector2(cx + radius * cos(a), cz + radius * sin(a))
		var mid = (prev + cur) * 0.5
		var d = cur - prev
		var ln = d.length()
		if ln < 0.001:
			continue
		var ang = atan2(-d.y, d.x)
		var mi = _add_box(Vector3(ln + 0.04, 0.02, 0.13), Vector3(mid.x, 0.02, mid.y), mat, null, true)
		mi.rotation.y = ang
		prev = cur

func _build_lines() -> void:
	var lm = StandardMaterial3D.new()
	lm.albedo_color = Color(0.92, 0.94, 0.96)
	lm.roughness = 0.85
	lm.emission_enabled = true
	lm.emission = Color(0.82, 0.87, 0.92)
	lm.emission_energy_multiplier = 0.30
	var y = 0.02
	var w = 0.13
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, FZ), lm, null, true)
	_add_box(Vector3(FX * 2.0 + w, 0.02, w), Vector3(0, y, -FZ), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(FX, y, 0), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0 + w), Vector3(-FX, y, 0), lm, null, true)
	_add_box(Vector3(w, 0.02, FZ * 2.0), Vector3(0, y, 0), lm, null, true)
	var torus = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 3.50
	tm.outer_radius = 3.64
	tm.rings = 48
	tm.ring_segments = 6
	torus.mesh = tm
	torus.material_override = lm
	torus.position = Vector3(0, y, 0)
	torus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(torus)
	_add_disc(0.16, Vector3(0, y + 0.004, 0), lm)
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		_add_box(Vector3(w, 0.02, PB_W * 2.0 + w), Vector3(gx - s * PB_D, y, 0), lm, null, true)
		_add_box(Vector3(PB_D, 0.02, w), Vector3(gx - s * PB_D * 0.5, y, PB_W), lm, null, true)
		_add_box(Vector3(PB_D, 0.02, w), Vector3(gx - s * PB_D * 0.5, y, -PB_W), lm, null, true)
		_add_box(Vector3(w, 0.02, SB_W * 2.0 + w), Vector3(gx - s * SB_D, y, 0), lm, null, true)
		_add_box(Vector3(SB_D, 0.02, w), Vector3(gx - s * SB_D * 0.5, y, SB_W), lm, null, true)
		_add_box(Vector3(SB_D, 0.02, w), Vector3(gx - s * SB_D * 0.5, y, -SB_W), lm, null, true)
		_add_disc(0.13, Vector3(gx - s * 4.4, y + 0.004, 0), lm)
		var cx = gx - s * 4.4
		var off = acos(2.0 / 3.6)
		if s > 0.0:
			_arc(cx, 0.0, 3.6, PI - off, PI + off, lm)
		else:
			_arc(cx, 0.0, 3.6, -off, off, lm)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var sxv = float(sx)
			var szv = float(sz)
			var a_start = PI if sxv > 0.0 else 0.0
			var a_end = -PI * 0.5 if szv > 0.0 else PI * 0.5
			var diff = a_end - a_start
			if diff > PI:
				diff -= TAU
			elif diff < -PI:
				diff += TAU
			_arc(sxv * FX, szv * FZ, 0.9, a_start, a_start + diff, lm)

func _build_goals() -> void:
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.94, 0.95, 0.97)
	post_mat.roughness = 0.35
	post_mat.metallic = 0.2
	post_mat.emission_enabled = true
	post_mat.emission = Color(0.5, 0.52, 0.58)
	post_mat.emission_energy_multiplier = 0.25
	var m_back = models.net_material(9.0, 3.0)
	var m_side = models.net_material(3.0, 3.0)
	var m_top = models.net_material(9.0, 2.0)
	var depth = 1.7
	for sgn in [-1.0, 1.0]:
		var s = float(sgn)
		var gx = FX * s
		for zs in [-1.0, 1.0]:
			var z = float(zs) * GOAL_W
			_add_cylinder(0.07, GOAL_H + 0.07, Vector3(gx, (GOAL_H + 0.07) * 0.5, z), post_mat)
			_add_cylinder(0.05, GOAL_H - 0.30, Vector3(gx + s * depth, (GOAL_H - 0.30) * 0.5, z), post_mat)
		var bar = _add_cylinder(0.07, GOAL_W * 2.0 + 0.14, Vector3(gx, GOAL_H + 0.07, 0), post_mat)
		bar.rotation.x = PI * 0.5
		var tbar = _add_cylinder(0.05, GOAL_W * 2.0, Vector3(gx + s * depth, GOAL_H - 0.30, 0), post_mat)
		tbar.rotation.x = PI * 0.5
		_add_box(Vector3(0.03, GOAL_H - 0.30, GOAL_W * 2.0), Vector3(gx + s * depth, (GOAL_H - 0.30) * 0.5, 0), m_back, null, true)
		var topn = _add_box(Vector3(depth, 0.03, GOAL_W * 2.0), Vector3(gx + s * depth * 0.5, GOAL_H - 0.10, 0), m_top, null, true)
		topn.rotation.z = s * 0.10
		_add_box(Vector3(depth, GOAL_H - 0.30, 0.03), Vector3(gx + s * depth * 0.5, (GOAL_H - 0.30) * 0.5, GOAL_W), m_side, null, true)
		_add_box(Vector3(depth, GOAL_H - 0.30, 0.03), Vector3(gx + s * depth * 0.5, (GOAL_H - 0.30) * 0.5, -GOAL_W), m_side, null, true)

func _add_label(text: String, pos: Vector3, rot_y: float, px: float, col = Color(1.0, 0.93, 0.72)) -> Label3D:
	var lb = Label3D.new()
	lb.text = text
	lb.font = game.ui_font
	lb.font_size = 96
	lb.pixel_size = px
	lb.modulate = col
	lb.outline_size = 0
	lb.shaded = false
	lb.double_sided = true
	lb.position = pos
	lb.rotation.y = rot_y
	lb.width = 800.0
	lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	add_child(lb)
	return lb

func _led_mat(c: Color):
	var key = "led|" + c.to_html(false)
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.35)
	m.roughness = 0.45
	m.emission_enabled = true
	m.emission = c.lightened(0.15)
	m.emission_energy_multiplier = 1.15
	_mat_cache[key] = m
	return m

func _glowish(c: Color, energy: float):
	var key = "fg|%s|%.2f" % [c.to_html(false), energy]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = c.darkened(0.25)
	m.roughness = 0.8
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_mat_cache[key] = m
	return m

func _build_boards() -> void:
	var frame = models.color_mat(Color(0.020, 0.023, 0.030), 0.55)
	var texts = ["كورتنا", "Stikzo", "ونسة", "يلا كورة", "السوداني الأصيل", "حكايتنا", "كورتنا"]
	var cols = [Color(0.04, 0.18, 0.70), Color(0.70, 0.05, 0.09), Color(0.03, 0.46, 0.24), Color(0.80, 0.38, 0.03), Color(0.42, 0.06, 0.62)]
	var bh = 0.85
	for sz in [-1.0, 1.0]:
		var s = float(sz)
		var bw = 5.30
		for i in range(7):
			var x = -15.9 + 5.3 * float(i)
			var c = cols[i % cols.size()]
			_add_box(Vector3(bw + 0.08, bh + 0.10, 0.20), Vector3(x, (bh + 0.10) * 0.5, WALL_Z * s), frame, null, true)
			_add_box(Vector3(bw, bh, 0.06), Vector3(x, (bh + 0.10) * 0.5, (WALL_Z - 0.085) * s), _led_mat(c), null, true)
			var lb = _add_label(texts[i % texts.size()], Vector3(x, (bh + 0.10) * 0.5, (WALL_Z - 0.125) * s), PI if s > 0.0 else 0.0, 0.0056, Color(1.0, 0.97, 0.90))
			lb.outline_size = 6
			lb.outline_modulate = Color(c.r * 0.3, c.g * 0.3, c.b * 0.3)
	for sx in [-1.0, 1.0]:
		var s2 = float(sx)
		var ry = -PI * 0.5 if s2 > 0.0 else PI * 0.5
		for i in range(3):
			var z = -5.6 + 5.6 * float(i)
			var c2 = cols[(i + 2) % cols.size()]
			_add_box(Vector3(0.20, bh + 0.10, 5.70), Vector3(WALL_X * s2, (bh + 0.10) * 0.5, z), frame, null, true)
			_add_box(Vector3(0.06, bh, 5.60), Vector3((WALL_X - 0.085) * s2, (bh + 0.10) * 0.5, z), _led_mat(c2), null, true)
			var lb2 = _add_label(texts[(i + 3) % texts.size()], Vector3((WALL_X - 0.125) * s2, (bh + 0.10) * 0.5, z), ry, 0.0056, Color(1.0, 0.97, 0.90))
			lb2.outline_size = 6
			lb2.outline_modulate = Color(c2.r * 0.3, c2.g * 0.3, c2.b * 0.3)

# ---------- crowd ----------

func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	st.set_normal(n)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)

func _st_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var hx = size.x * 0.5
	var hy = size.y * 0.5
	var hz = size.z * 0.5
	var c = center
	_st_quad(st, c + Vector3(hx, hy, hz), c + Vector3(hx, hy, -hz), c + Vector3(hx, -hy, -hz), c + Vector3(hx, -hy, hz), Vector3(1, 0, 0))
	_st_quad(st, c + Vector3(-hx, hy, -hz), c + Vector3(-hx, hy, hz), c + Vector3(-hx, -hy, hz), c + Vector3(-hx, -hy, -hz), Vector3(-1, 0, 0))
	_st_quad(st, c + Vector3(-hx, hy, -hz), c + Vector3(hx, hy, -hz), c + Vector3(hx, hy, hz), c + Vector3(-hx, hy, hz), Vector3(0, 1, 0))
	_st_quad(st, c + Vector3(-hx, hy, hz), c + Vector3(hx, hy, hz), c + Vector3(hx, -hy, hz), c + Vector3(-hx, -hy, hz), Vector3(0, 0, 1))
	_st_quad(st, c + Vector3(hx, hy, -hz), c + Vector3(-hx, hy, -hz), c + Vector3(-hx, -hy, -hz), c + Vector3(hx, -hy, -hz), Vector3(0, 0, -1))

func _spectator_body_mesh() -> ArrayMesh:
	if _body_mesh != null:
		return _body_mesh
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_box(st, Vector3(0, 0.60, -0.01), Vector3(0.44, 0.52, 0.28))
	_st_box(st, Vector3(0, 0.86, -0.01), Vector3(0.50, 0.10, 0.30))
	_st_box(st, Vector3(-0.27, 0.58, 0.03), Vector3(0.11, 0.42, 0.16))
	_st_box(st, Vector3(0.27, 0.58, 0.03), Vector3(0.11, 0.42, 0.16))
	_st_box(st, Vector3(0, 0.36, 0.24), Vector3(0.38, 0.16, 0.46))
	_body_mesh = st.commit()
	return _body_mesh

func _st_ell(st: SurfaceTool, center: Vector3, rad: Vector3, u: float, v: float) -> void:
	var cv = cos(v)
	var p = Vector3(center.x + rad.x * cv * cos(u), center.y + rad.y * sin(v), center.z + rad.z * cv * sin(u))
	var n = Vector3(rad.x * cv * cos(u), rad.y * sin(v), rad.z * cv * sin(u))
	st.set_normal(n.normalized() if n.length() > 0.0001 else Vector3.UP)
	st.add_vertex(p)

func _spectator_head_mesh() -> ArrayMesh:
	if _head_mesh != null:
		return _head_mesh
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center = Vector3(0, 1.0, 0.0)
	var rad = Vector3(0.125, 0.145, 0.125)
	var segs = 6
	var rings = 4
	for iy in range(rings):
		var v0 = float(iy) / float(rings) * PI - PI * 0.5
		var v1 = float(iy + 1) / float(rings) * PI - PI * 0.5
		for ix in range(segs):
			var u0 = float(ix) / float(segs) * TAU
			var u1 = float(ix + 1) / float(segs) * TAU
			_st_ell(st, center, rad, u0, v0)
			_st_ell(st, center, rad, u0, v1)
			_st_ell(st, center, rad, u1, v1)
			_st_ell(st, center, rad, u0, v0)
			_st_ell(st, center, rad, u1, v1)
			_st_ell(st, center, rad, u1, v0)
	_head_mesh = st.commit()
	return _head_mesh

func _crowd_material():
	if _crowd_mat != null:
		return _crowd_mat
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	_crowd_mat = m
	return _crowd_mat

func _crowd_color(rng) -> Color:
	var team = game.teams.team_by_id(game.user_team_id)
	var r = rng.randf()
	if r < 0.42:
		var c1 = Color(team["shirt"])
		return c1.lightened(rng.randf_range(-0.18, 0.25)) * 0.80
	elif r < 0.54:
		var c2 = Color(team["shorts"])
		return c2.lightened(rng.randf_range(-0.08, 0.05)) * 0.80
	elif r < 0.60:
		var c3 = Color(team["gk"])
		return c3.lightened(rng.randf_range(-0.10, 0.05)) * 0.80
	var p = CROWD_PALETTE[int(rng.randf() * float(CROWD_PALETTE.size())) % CROWD_PALETTE.size()]
	return p.darkened(rng.randf_range(0.05, 0.38)) * 0.80

func _add_mm(mesh, xforms: Array, cols: Array, mat, aabb: AABB) -> MultiMeshInstance3D:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = aabb
	fans_root.add_child(mmi)
	return mmi

func _stand(axis: String, sign: float, length: float, rows: int, rise: float, tread: float, front: float, step_mat, wall_mat, rng) -> void:
	var xforms = []
	var bcols = []
	var hcols = []
	var base_y = 0.42
	for i in range(rows):
		var ytop = base_y + float(i + 1) * rise
		var center_off = front + (float(i) + 0.5) * tread
		if axis == "z":
			_add_box(Vector3(length, ytop, tread), Vector3(0.0, ytop * 0.5, sign * center_off), step_mat, null, true)
		else:
			_add_box(Vector3(tread, ytop, length), Vector3(sign * center_off, ytop * 0.5, 0.0), step_mat, null, true)
		var seats = int(length / 0.62)
		for k in range(seats):
			if rng.randf() < 0.07:
				continue
			var along = -length * 0.5 + 0.45 + float(k) * 0.62 + rng.randf_range(-0.07, 0.07)
			var off = center_off + rng.randf_range(-0.10, 0.10)
			var pos = Vector3.ZERO
			var yaw = 0.0
			if axis == "z":
				pos = Vector3(along, ytop, sign * off)
				yaw = PI if sign > 0.0 else 0.0
			else:
				pos = Vector3(sign * off, ytop, along)
				yaw = -PI * 0.5 if sign > 0.0 else PI * 0.5
			var sx = rng.randf_range(0.90, 1.08)
			var sy = rng.randf_range(0.90, 1.10)
			var b = Basis(Vector3(0, 1, 0), yaw).scaled(Vector3(sx, sy, sx))
			xforms.append(Transform3D(b, pos))
			bcols.append(_crowd_color(rng))
			var skc = SKINS[int(rng.randf() * 4.0) % 4]
			hcols.append(skc.darkened(rng.randf_range(0.0, 0.16)) * 0.85)
	var back_off = front + float(rows) * tread + 0.28
	var back_h = base_y + float(rows) * rise + 1.3
	if axis == "z":
		_add_box(Vector3(length + 0.4, back_h, 0.45), Vector3(0.0, back_h * 0.5, sign * back_off), wall_mat, null, true)
	else:
		_add_box(Vector3(0.45, back_h, length + 0.4), Vector3(sign * back_off, back_h * 0.5, 0.0), wall_mat, null, true)
	if xforms.is_empty():
		return
	crowd_total += xforms.size()
	var aabb = AABB(Vector3(-42, -2, -44), Vector3(84, 24, 88))
	_add_mm(_spectator_body_mesh(), xforms, bcols, _crowd_material(), aabb)
	_add_mm(_spectator_head_mesh(), xforms, hcols, _crowd_material(), aabb)

func _build_stands() -> void:
	var step_mat = models.color_mat(Color(0.062, 0.066, 0.080), 0.95)
	var wall_mat = models.color_mat(Color(0.038, 0.041, 0.052), 0.92)
	var rng = RandomNumberGenerator.new()
	rng.seed = 4242
	_stand("z", 1.0, 50.0, 7, 0.50, 0.92, NEAR_FRONT, step_mat, wall_mat, rng)
	_stand("z", -1.0, 54.0, 15, 0.56, 0.92, FAR_FRONT, step_mat, wall_mat, rng)
	_stand("x", 1.0, 31.0, 13, 0.56, 0.92, SIDE_FRONT, step_mat, wall_mat, rng)
	_stand("x", -1.0, 31.0, 13, 0.56, 0.92, SIDE_FRONT, step_mat, wall_mat, rng)
	_add_box(Vector3(50.0, 0.8, 0.16), Vector3(0.0, 0.4, NEAR_FRONT - 0.10), wall_mat, null, true)
	_add_box(Vector3(54.0, 0.8, 0.16), Vector3(0.0, 0.4, -(FAR_FRONT - 0.10)), wall_mat, null, true)
	_add_box(Vector3(0.16, 0.8, 31.0), Vector3(SIDE_FRONT - 0.10, 0.4, 0.0), wall_mat, null, true)
	_add_box(Vector3(0.16, 0.8, 31.0), Vector3(-(SIDE_FRONT - 0.10), 0.4, 0.0), wall_mat, null, true)

func _build_banners() -> void:
	var cols = [Color(0.62, 0.05, 0.07), Color(0.88, 0.74, 0.14), Color(0.05, 0.22, 0.60), Color(0.88, 0.88, 0.88), Color(0.06, 0.42, 0.22)]
	var btexts = ["كورتنا", "السودان", "Stikzo", "ونسة", "يلا كورة"]
	for i in range(5):
		if i == 2:
			continue
		var x = -16.0 + float(i) * 8.0
		var c = cols[i % cols.size()]
		_add_box(Vector3(5.6, 0.95, 0.06), Vector3(x, 1.38, -(FAR_FRONT - 0.15)), _glowish(c, 0.35), null, true)
		var lc = Color(0.05, 0.05, 0.06) if c.get_luminance() > 0.55 else Color(1.0, 0.97, 0.92)
		var lb = _add_label(btexts[i % btexts.size()], Vector3(x, 1.38, -(FAR_FRONT - 0.20)), 0.0, 0.0062, lc)
		lb.outline_size = 0
	for sx in [-1.0, 1.0]:
		var s = float(sx)
		var ry = -PI * 0.5 if s > 0.0 else PI * 0.5
		for i in range(3):
			var z = -8.0 + float(i) * 8.0
			var c2 = cols[(i + 2) % cols.size()]
			_add_box(Vector3(0.06, 0.95, 5.6), Vector3(s * (SIDE_FRONT - 0.15), 1.38, z), _glowish(c2, 0.35), null, true)
			var lc2 = Color(0.05, 0.05, 0.06) if c2.get_luminance() > 0.55 else Color(1.0, 0.97, 0.92)
			var lb2 = _add_label(btexts[(i + 1) % btexts.size()], Vector3(s * (SIDE_FRONT - 0.20), 1.38, z), ry, 0.0062, lc2)
			lb2.outline_size = 0

func _add_flag(base: Vector3, yaw: float, c1: Color, c2: Color) -> void:
	_add_cylinder(0.025, 2.1, base + Vector3(0, 1.05, 0), models.color_mat(Color(0.55, 0.55, 0.58), 0.4, 0.4))
	var holder = Node3D.new()
	holder.position = base + Vector3(0, 1.85, 0)
	holder.rotation.y = yaw
	extra_root.add_child(holder)
	var q = MeshInstance3D.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(1.1, 0.68)
	q.mesh = qm
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c1
	q.material_override = m
	q.position = Vector3(0.58, 0.0, 0.0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(q)
	var q2 = MeshInstance3D.new()
	var qm2 = QuadMesh.new()
	qm2.size = Vector2(1.1, 0.24)
	q2.mesh = qm2
	var m2 = StandardMaterial3D.new()
	m2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m2.cull_mode = BaseMaterial3D.CULL_DISABLED
	m2.albedo_color = c2
	q2.material_override = m2
	q2.position = Vector3(0.58, 0.0, 0.015)
	q2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(q2)

func _build_crowd_flags() -> void:
	var cols = [Color(0.80, 0.08, 0.10), Color(0.95, 0.80, 0.12), Color(0.95, 0.95, 0.95), Color(0.08, 0.25, 0.65), Color(0.06, 0.50, 0.25), Color(0.10, 0.10, 0.12)]
	var spots = [
		Vector3(-15.0, 4.3, -17.2), Vector3(-6.0, 5.2, -19.0), Vector3(4.5, 5.8, -20.2), Vector3(12.0, 6.8, -21.8),
		Vector3(-19.5, 7.4, -24.8), Vector3(19.0, 7.8, -25.0), Vector3(0.0, 7.6, -25.4), Vector3(-9.0, 6.6, -21.6),
		Vector3(25.2, 4.0, -9.5), Vector3(27.0, 6.0, 4.0), Vector3(-25.4, 4.2, 8.0), Vector3(-27.0, 6.2, -4.0),
		Vector3(29.4, 7.6, -8.5), Vector3(-29.2, 7.4, 6.0)
	]
	for i in range(spots.size()):
		var p = Vector3(spots[i])
		var yaw = PI if p.x > 0.0 else 0.0
		_add_flag(p, yaw, cols[i % cols.size()], cols[(i + 2) % cols.size()])

func _build_roof() -> void:
	var roof_mat = models.color_mat(Color(0.050, 0.055, 0.068), 0.9)
	var trim_mat = models.color_mat(Color(0.13, 0.14, 0.17), 0.6, 0.3)
	var strip_mat = models.glow_mat(Color(1.0, 0.90, 0.72), 1.5)
	var far = _add_box(Vector3(54.0, 0.42, 12.8), Vector3(0, 11.0, -24.2), roof_mat, null, true)
	far.rotation.x = 0.10
	_add_box(Vector3(54.0, 0.46, 0.28), Vector3(0, 10.32, -17.62), trim_mat, null, true)
	_add_box(Vector3(53.0, 0.06, 0.10), Vector3(0, 10.06, -17.45), strip_mat, null, true)
	for i in range(23):
		_add_box(Vector3(0.55, 0.10, 0.14), Vector3(-24.2 + float(i) * 2.2, 10.02, -17.40), strip_mat, extra_root, true)
	for sx in [-1.0, 1.0]:
		var s = float(sx)
		var side = _add_box(Vector3(12.0, 0.42, 31.0), Vector3(s * 29.4, 9.7, 0.0), roof_mat, null, true)
		side.rotation.z = s * 0.10
		_add_box(Vector3(0.28, 0.46, 31.0), Vector3(s * 23.62, 8.98, 0.0), trim_mat, null, true)
		_add_box(Vector3(0.10, 0.06, 30.0), Vector3(s * 23.45, 8.72, 0.0), strip_mat, null, true)
	# corner blocks and roof slabs close the bowl
	for sx2 in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var cx = float(sx2)
			var cz = float(sz)
			_add_box(Vector3(12.0, 10.2, 12.0), Vector3(cx * 30.4, 5.1, cz * 22.0), roof_mat, null, true)
			_add_box(Vector3(13.8, 0.42, 13.8), Vector3(cx * 29.9, 10.85, cz * 23.0), roof_mat, null, true)
			_add_box(Vector3(0.30, 0.46, 12.0), Vector3(cx * 24.35, 10.15, cz * 22.0), trim_mat, null, true)
			_add_box(Vector3(12.0, 0.46, 0.30), Vector3(cx * 30.4, 10.15, cz * 15.85), trim_mat, null, true)
	for px in [-27.0, 27.0]:
		_add_box(Vector3(0.55, 3.0, 0.55), Vector3(px, 9.9, -30.4), trim_mat, null, true)

func _build_floodlights() -> void:
	var pole_mat = models.color_mat(Color(0.10, 0.11, 0.14), 0.55, 0.5)
	var lamp_mat = models.glow_mat(Color(1.0, 0.95, 0.82), 2.8)
	var positions = [Vector3(31.0, 10.2, 22.0), Vector3(-31.0, 10.2, 22.0), Vector3(31.0, 10.2, -22.0), Vector3(-31.0, 10.2, -22.0)]
	for p in positions:
		var base = Vector3(p)
		_add_cylinder(0.40, 11.0, base + Vector3(0, 5.5, 0), pole_mat, null, 0.22)
		var head = Node3D.new()
		head.position = base + Vector3(0, 11.6, 0)
		add_child(head)
		head.look_at(Vector3(0, 0.5, 0), Vector3.UP)
		_add_box(Vector3(4.4, 2.2, 0.32), Vector3.ZERO, pole_mat, head, true)
		for lx in range(-2, 2):
			for ly in range(-1, 1):
				var lamp = MeshInstance3D.new()
				var lb = BoxMesh.new()
				lb.size = Vector3(0.82, 0.62, 0.14)
				lamp.mesh = lb
				lamp.material_override = lamp_mat
				lamp.position = Vector3(0.92 * float(lx) + 0.46, 0.58 * float(ly) + 0.31, -0.24)
				lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				head.add_child(lamp)
		var sp = SpotLight3D.new()
		sp.spot_range = 120.0
		sp.spot_angle = 52.0
		sp.spot_attenuation = 1.0
		sp.spot_angle_attenuation = 0.9
		sp.light_energy = 5.0
		sp.light_color = Color(1.0, 0.96, 0.88)
		sp.shadow_enabled = false
		head.add_child(sp)
	for rig in [Vector3(11.0, 12.3, -18.2), Vector3(-11.0, 12.3, -18.2), Vector3(24.4, 10.9, 5.0), Vector3(-24.4, 10.9, 5.0), Vector3(24.4, 10.9, -5.0), Vector3(-24.4, 10.9, -5.0)]:
		_build_rig(Vector3(rig), pole_mat, lamp_mat)

func _build_rig(pos: Vector3, pole_mat, lamp_mat) -> void:
	_add_box(Vector3(2.6, 0.34, 0.80), Vector3(pos.x, pos.y - 0.25, pos.z), pole_mat, null, true)
	for k in range(4):
		var lamp = MeshInstance3D.new()
		var lb = BoxMesh.new()
		lb.size = Vector3(0.52, 0.20, 0.30)
		lamp.mesh = lb
		lamp.material_override = lamp_mat
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if absf(pos.x) < 20.0:
			lamp.position = Vector3(pos.x - 0.95 + float(k) * 0.63, pos.y - 0.30, pos.z + 0.30)
		else:
			lamp.position = Vector3(pos.x - 0.25 * signf(pos.x), pos.y - 0.30, pos.z - 0.95 + float(k) * 0.63)
		add_child(lamp)
	var halo = MeshInstance3D.new()
	var hq = QuadMesh.new()
	hq.size = Vector2(9.5, 6.5)
	halo.mesh = hq
	halo.material_override = models.additive_mat("glow", Color(1.0, 0.93, 0.78, 0.55), true)
	halo.position = Vector3(pos.x, pos.y + 0.1, pos.z)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_root.add_child(halo)
	var target = Vector3(pos.x * 0.25, 0.0, pos.z * 0.35)
	var dir = target - pos
	var L = dir.length()
	if L < 1.0:
		return
	var cone = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.8
	cm.bottom_radius = 6.8
	cm.height = L
	cm.radial_segments = 14
	cm.cap_top = false
	cm.cap_bottom = false
	cone.mesh = cm
	cone.material_override = models.additive_mat("beam", Color(1.0, 0.94, 0.80, 0.30))
	var b = Basis.looking_at(dir, Vector3.UP)
	var node = Node3D.new()
	node.transform = Transform3D(b, pos)
	extra_root.add_child(node)
	cone.rotation.x = PI * 0.5
	cone.position = Vector3(0, 0, -L * 0.5)
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(cone)

func _build_light_pools() -> void:
	var pools = [
		[Vector3(-9.5, 0.035, 0.0), Vector2(27.0, 21.0), Color(1.0, 0.95, 0.84, 0.13)],
		[Vector3(9.5, 0.035, 0.0), Vector2(27.0, 21.0), Color(1.0, 0.95, 0.84, 0.13)],
		[Vector3(0.0, 0.040, 0.0), Vector2(18.0, 14.0), Color(1.0, 0.96, 0.86, 0.07)]
	]
	for p in pools:
		var mi = MeshInstance3D.new()
		var q = QuadMesh.new()
		q.size = p[1]
		mi.mesh = q
		mi.material_override = models.additive_mat("glow", p[2])
		mi.position = p[0]
		mi.rotation.x = -PI * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _build_scoreboard() -> void:
	var frame = models.color_mat(Color(0.020, 0.023, 0.030), 0.55)
	_add_box(Vector3(8.8, 2.15, 0.30), Vector3(0, 9.20, -17.15), frame, null, true)
	_add_cylinder(0.06, 1.3, Vector3(-3.8, 10.6, -17.25), frame)
	_add_cylinder(0.06, 1.3, Vector3(3.8, 10.6, -17.25), frame)
	score_label = _add_label("0 - 0", Vector3(0, 9.55, -16.97), 0.0, 0.019, Color(1.0, 0.90, 0.55))
	score_label.font_size = 120
	time_label = _add_label("00:00", Vector3(0, 8.65, -16.97), 0.0, 0.011, Color(0.75, 0.95, 1.0))
	time_label.font_size = 96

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
	win_mat.emission_energy_multiplier = 1.4
	win_mat.roughness = 0.7
	win_mat.uv1_triplanar = true
	win_mat.uv1_world_triplanar = true
	win_mat.uv1_scale = Vector3(0.26, 0.26, 0.26)
	var beacon_mat = models.glow_mat(Color(1.0, 0.12, 0.08), 2.5)
	for i in range(64):
		var ang = TAU * float(i) / 64.0 + rng.randf_range(-0.04, 0.04)
		var rad = rng.randf_range(58.0, 90.0)
		var x = cos(ang) * rad
		var z = sin(ang) * rad
		var w = rng.randf_range(7.0, 14.0)
		var h = rng.randf_range(14.0, 32.0)
		var d = rng.randf_range(7.0, 11.0)
		var house = _add_box(Vector3(w, h, d), Vector3(x, h * 0.5, z), mats[i % mats.size()], null, true)
		house.rotation.y = -ang + PI * 0.5
		var win = _add_box(Vector3(w * 0.78, h * 0.62, 0.12), Vector3.ZERO, win_mat, house, true)
		win.position = Vector3(0, h * 0.10, d * 0.5 + 0.07)
		if h > 21.0:
			var beacon = MeshInstance3D.new()
			var bs = SphereMesh.new()
			bs.radius = 0.30
			bs.height = 0.60
			beacon.mesh = bs
			beacon.material_override = beacon_mat
			beacon.position = Vector3(x, h + 0.5, z)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beacon)
	var palms = [Vector3(16.5, 0, 25.5), Vector3(-16.5, 0, 25.5), Vector3(4.0, 0, 27.0), Vector3(-5.5, 0, 26.2)]
	for pp in palms:
		var ph = models.spawn_palm(7.2)
		if ph != null:
			ph.position = Vector3(pp)
			add_child(ph)

func apply_quality(shadows_on: bool, high: bool, crowd_on: bool) -> void:
	if moon != null:
		moon.shadow_enabled = shadows_on
	if fans_root != null:
		fans_root.visible = crowd_on and high
	if extra_root != null:
		extra_root.visible = high
