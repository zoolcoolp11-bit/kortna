extends RefCounted
# Assets + materials for Kortna: loads downloadable CC0 textures/characters,
# falls back to procedural art when files are missing.

const CHAR_COUNT = 12

var _mats = {}
var _tex = {}
var _scenes = {}
var _kit_cache = {}
var _art = null

func _art_ref():
	if _art == null:
		_art = load("res://scripts/gen_art.gd").new()
	return _art

func texture(name: String):
	if _tex.has(name):
		return _tex[name]
	var t = null
	for ext in ["png", "jpg", "webp"]:
		var p = "res://textures/%s.%s" % [name, ext]
		if ResourceLoader.exists(p):
			t = load(p)
			if t != null:
				break
	_tex[name] = t
	return t

func gen_texture(name: String):
	var key = "gen_" + name
	if _tex.has(key) and _tex[key] != null:
		return _tex[key]
	var t = texture(key)
	if t == null:
		var a = _art_ref()
		var img: Image = null
		match name:
			"ball": img = a.ball_image()
			"net": img = a.net_image()
			"crowd": img = a.crowd_image()
			"sky": img = a.sky_image()
			"glow": img = a.glow_image()
			"beam": img = a.beam_image()
			"ring": img = a.ring_image()
			"windows": img = a.windows_image()
		if img != null:
			t = ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

func color_mat(color: Color, rough = 0.85, metal = 0.0) -> StandardMaterial3D:
	var key = "col|%s|%.2f|%.2f" % [color.to_html(false), rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m

func glow_mat(color: Color, energy = 2.0) -> StandardMaterial3D:
	var key = "glow|%s|%.2f" % [color.to_html(false), energy]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m

func additive_mat(tex_name: String, color: Color, billboard = false) -> StandardMaterial3D:
	var key = "add|%s|%s|%s" % [tex_name, color.to_html(false), str(billboard)]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = color
	var t = gen_texture(tex_name)
	if t != null:
		m.albedo_texture = t
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_mats[key] = m
	return m

func pbr(tex_name: String, fallback: Color, rough = 0.9, triplanar = true, uv_scale = 0.25) -> StandardMaterial3D:
	var key = "pbr|%s|%s|%.2f|%s|%.2f" % [tex_name, fallback.to_html(false), rough, str(triplanar), uv_scale]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = fallback
	m.roughness = rough
	m.metallic = 0.0
	var t = texture(tex_name + "_color")
	if t != null:
		m.albedo_texture = t
		m.albedo_color = Color(1, 1, 1)
		if triplanar:
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
			m.uv1_triplanar_sharpness = 2.0
		else:
			m.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)
	var nt = texture(tex_name + "_normal")
	if nt != null:
		m.normal_enabled = true
		m.normal_texture = nt
		m.normal_scale = 0.8
	var rt = texture(tex_name + "_rough")
	if rt != null:
		m.roughness_texture = rt
	_mats[key] = m
	return m

func grass_material() -> ShaderMaterial:
	if _mats.has("grass_shader"):
		return _mats["grass_shader"]
	var m = ShaderMaterial.new()
	var sh = Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform vec2 tiling = vec2(16.0, 11.0);
void fragment() {
	vec3 c = vec3(0.075, 0.235, 0.065);
	if (use_tex) { c = texture(albedo_tex, UV * tiling).rgb; }
	float s = step(0.5, fract(UV.x * 14.0));
	c *= mix(0.80, 1.10, s);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
"""
	m.shader = sh
	var t = texture("grass_color")
	if t != null:
		m.set_shader_parameter("albedo_tex", t)
		m.set_shader_parameter("use_tex", true)
	_mats["grass_shader"] = m
	return m

func crowd_material(uv_x = 8.0) -> StandardMaterial3D:
	var key = "crowd|%.1f" % uv_x
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gen_texture("crowd")
	m.albedo_color = Color(0.82, 0.84, 0.9)
	m.uv1_scale = Vector3(uv_x, 1.0, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

func net_material(u_scale: float, v_scale: float) -> StandardMaterial3D:
	var key = "net|%.1f|%.1f" % [u_scale, v_scale]
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = gen_texture("net")
	m.albedo_color = Color(0.9, 0.94, 1.0, 0.9)
	m.uv1_scale = Vector3(u_scale, v_scale, 1.0)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[key] = m
	return m

# ---------- characters ----------

func has_char(idx: int) -> bool:
	return ResourceLoader.exists("res://assets/models/char_%d.glb" % (idx + 1))

func char_scene(idx: int):
	if _scenes.has(idx):
		return _scenes[idx]
	var scn = null
	for i in range(CHAR_COUNT):
		var k = (idx + i) % CHAR_COUNT
		var p = "res://assets/models/char_%d.glb" % (k + 1)
		if ResourceLoader.exists(p):
			scn = load(p)
			if scn != null:
				break
	_scenes[idx] = scn
	return scn

func find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r = find_anim_player(c)
		if r != null:
			return r
	return null

func find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r = find_skeleton(c)
		if r != null:
			return r
	return null

func collect_meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		collect_meshes(c, out)

func _collect_aabb(node: Node, xf: Transform3D, out: Array) -> void:
	var cur = xf
	if node is Node3D:
		cur = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi = node as MeshInstance3D
		if mi.mesh != null:
			out.append(cur * mi.mesh.get_aabb())
	for c in node.get_children():
		_collect_aabb(c, cur, out)

func spawn_palm(target_h: float):
	if DisplayServer.get_name() == "headless":
		return null
	if not ResourceLoader.exists("res://assets/models/palm.glb"):
		return null
	var scn = load("res://assets/models/palm.glb")
	if scn == null:
		return null
	var inst = scn.instantiate() as Node3D
	if inst == null:
		return null
	var boxes: Array = []
	_collect_aabb(inst, Transform3D.IDENTITY, boxes)
	var box: AABB
	if boxes.is_empty():
		box = AABB(Vector3(-1, 0, -1), Vector3(2, 7, 2))
	else:
		box = boxes[0]
		for i in range(1, boxes.size()):
			box = box.merge(boxes[i])
	var h = maxf(box.size.y, 0.01)
	var s = target_h / h
	var holder = Node3D.new()
	inst.scale = Vector3(s, s, s)
	inst.position = Vector3(-box.position.x * s - box.size.x * 0.5 * s, -box.position.y * s, -box.position.z * s - box.size.z * 0.5 * s)
	holder.add_child(inst)
	return holder

func _kit_key(mat, col: Color) -> String:
	return "%s|%s|%s" % [String(mat.resource_path), String(mat.resource_name), col.to_html(false)]

func retint_character(root: Node, kit: Color, shorts: Color) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var meshes: Array = []
	collect_meshes(root, meshes)
	var shirt_done = false
	for m in meshes:
		var mi = m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sc = mi.mesh.get_surface_count()
		for i in range(sc):
			var mat = mi.get_active_material(i)
			if mat == null:
				continue
			var mk = "orig_mat_%d" % i
			var base_mat = mat
			if mi.has_meta(mk):
				base_mat = mi.get_meta(mk)
			else:
				mi.set_meta(mk, mat)
			var nm = String(base_mat.resource_name).to_lower()
			var is_shirt = nm.find("shirt") >= 0 or nm.find("top") >= 0 or nm.find("torso") >= 0 or nm.find("jacket") >= 0 or nm.find("hoodie") >= 0
			var is_shorts = nm.find("pant") >= 0 or nm.find("short") >= 0 or nm.find("leg") >= 0 or nm.find("jean") >= 0 or nm.find("trouser") >= 0
			if not is_shirt and not is_shorts:
				continue
			var col = kit if is_shirt else shorts
			if is_shirt:
				shirt_done = true
			var key = _kit_key(base_mat, col)
			if not _kit_cache.has(key):
				var dup = base_mat.duplicate() as StandardMaterial3D
				if dup == null:
					continue
				dup.albedo_color = col
				_kit_cache[key] = dup
			mi.set_surface_override_material(i, _kit_cache[key])
	return shirt_done

func spawn_character(char_idx: int, kit: Color, shorts: Color, height_scale: float) -> Dictionary:
	var scn = char_scene(char_idx)
	if scn == null:
		return _fallback_character(kit, shorts)
	var root = Node3D.new()
	var inst = scn.instantiate() as Node3D
	if inst == null:
		return _fallback_character(kit, shorts)
	root.add_child(inst)
	inst.scale = Vector3(height_scale, height_scale, height_scale)
	var anim = find_anim_player(inst)
	var skel = find_skeleton(inst)
	var shirt_done = retint_character(inst, kit, shorts)
	var bib = null
	if not shirt_done:
		var bib_mi = MeshInstance3D.new()
		var cap = CapsuleMesh.new()
		cap.radius = 0.22
		cap.height = 0.58
		cap.radial_segments = 14
		cap.rings = 4
		bib_mi.mesh = cap
		bib_mi.material_override = color_mat(kit, 0.85)
		bib_mi.position = Vector3(0.0, 1.20, 0.0)
		bib_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bib_mi)
		bib = bib_mi
	if anim != null:
		anim.playback_default_blend_time = 0.12
		for a in anim.get_animation_list():
			var nm = String(a).to_lower()
			if nm.find("idle") >= 0 or nm.find("walk") >= 0 or nm.find("run") >= 0 or nm.find("jog") >= 0 or nm.find("sprint") >= 0 or nm.find("dance") >= 0 or nm.find("victory") >= 0:
				var an = anim.get_animation(a)
				if an != null:
					an.loop_mode = Animation.LOOP_LINEAR
		anim.stop()
	return {"root": root, "anim": anim, "skel": skel, "fallback": false, "limbs": {}, "bib": bib}

func spawn_fan(char_idx: int):
	var scn = char_scene(char_idx)
	if scn == null:
		return null
	var inst = scn.instantiate() as Node3D
	if inst == null:
		return null
	inst.scale = Vector3(0.86, 0.86, 0.86)
	var meshes: Array = []
	collect_meshes(inst, meshes)
	for m in meshes:
		if m is MeshInstance3D:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var anim = find_anim_player(inst)
	if anim != null:
		for a in anim.get_animation_list():
			var nm = String(a).to_lower()
			if nm.find("dance") >= 0 or nm.find("idle") >= 0 or nm.find("victory") >= 0:
				var an = anim.get_animation(a)
				if an != null:
					an.loop_mode = Animation.LOOP_LINEAR
		var pick = ""
		for a in anim.get_animation_list():
			if String(a).to_lower().find("dance") >= 0:
				pick = String(a)
				break
		if pick == "":
			for a in anim.get_animation_list():
				if String(a).to_lower().find("idle") >= 0:
					pick = String(a)
					break
		if pick != "":
			anim.play(pick)
			anim.seek(randf() * 1.5, true)
		anim.speed_scale = 0.75 + randf() * 0.2
	return inst

func _fallback_character(kit: Color, shorts: Color) -> Dictionary:
	var root = Node3D.new()
	var skin = Color(0.55, 0.38, 0.26)
	var limbs = {}
	var torso = MeshInstance3D.new()
	var tm = CapsuleMesh.new()
	tm.radius = 0.19
	tm.height = 0.62
	torso.mesh = tm
	torso.material_override = color_mat(kit, 0.85)
	torso.position = Vector3(0, 1.17, 0)
	torso.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(torso)
	var head = MeshInstance3D.new()
	var hm = SphereMesh.new()
	hm.radius = 0.125
	hm.height = 0.26
	head.mesh = hm
	head.material_override = color_mat(skin, 0.8)
	head.position = Vector3(0, 1.60, 0)
	root.add_child(head)
	var hair = MeshInstance3D.new()
	var hrm = SphereMesh.new()
	hrm.radius = 0.128
	hrm.height = 0.15
	hair.mesh = hrm
	hair.material_override = color_mat(Color(0.08, 0.06, 0.05), 0.9)
	hair.position = Vector3(0, 1.665, -0.01)
	root.add_child(hair)
	var sh = MeshInstance3D.new()
	var shm = BoxMesh.new()
	shm.size = Vector3(0.36, 0.22, 0.24)
	sh.mesh = shm
	sh.material_override = color_mat(shorts, 0.85)
	sh.position = Vector3(0, 0.82, 0)
	root.add_child(sh)
	for side in [-1, 1]:
		var leg = Node3D.new()
		leg.position = Vector3(0.10 * float(side), 0.80, 0)
		root.add_child(leg)
		var lm = CapsuleMesh.new()
		lm.radius = 0.075
		lm.height = 0.76
		var leg_mesh = MeshInstance3D.new()
		leg_mesh.mesh = lm
		leg_mesh.material_override = color_mat(skin, 0.85)
		leg_mesh.position = Vector3(0, -0.40, 0)
		leg.add_child(leg_mesh)
		var skm = CapsuleMesh.new()
		skm.radius = 0.078
		skm.height = 0.30
		var sock = MeshInstance3D.new()
		sock.mesh = skm
		sock.material_override = color_mat(kit.darkened(0.15), 0.85)
		sock.position = Vector3(0, -0.60, 0)
		leg.add_child(sock)
		var bm = BoxMesh.new()
		bm.size = Vector3(0.11, 0.08, 0.24)
		var boot = MeshInstance3D.new()
		boot.mesh = bm
		boot.material_override = color_mat(Color(0.05, 0.05, 0.06), 0.5)
		boot.position = Vector3(0, -0.78, 0.05)
		leg.add_child(boot)
		if side == -1:
			limbs["leg_l"] = leg
		else:
			limbs["leg_r"] = leg
		var arm = Node3D.new()
		arm.position = Vector3(0.25 * float(side), 1.40, 0)
		root.add_child(arm)
		var am = CapsuleMesh.new()
		am.radius = 0.055
		am.height = 0.54
		var arm_mesh = MeshInstance3D.new()
		arm_mesh.mesh = am
		arm_mesh.material_override = color_mat(skin, 0.85)
		arm_mesh.position = Vector3(0, -0.26, 0)
		arm.add_child(arm_mesh)
		var slm = CapsuleMesh.new()
		slm.radius = 0.07
		slm.height = 0.20
		var sleeve = MeshInstance3D.new()
		sleeve.mesh = slm
		sleeve.material_override = color_mat(kit, 0.85)
		sleeve.position = Vector3(0, -0.10, 0)
		arm.add_child(sleeve)
		if side == -1:
			limbs["arm_l"] = arm
		else:
			limbs["arm_r"] = arm
	return {"root": root, "anim": null, "skel": null, "fallback": true, "limbs": limbs, "bib": null}
