extends RefCounted
# Assets + materials for Kortna: loads downloadable CC0 textures/characters,
# falls back to procedural art when files are missing.

const CHAR_COUNT = 12
const SKIN_TONES = [Color(0.88, 0.69, 0.56), Color(0.76, 0.57, 0.44), Color(0.62, 0.44, 0.32), Color(0.48, 0.34, 0.25), Color(0.35, 0.24, 0.18)]
const HAIR_COLORS = [Color(0.05, 0.045, 0.04), Color(0.11, 0.075, 0.045), Color(0.22, 0.14, 0.07), Color(0.46, 0.33, 0.15), Color(0.16, 0.14, 0.13)]

var _mats = {}
var _tex = {}
var _scenes = {}
var _kit_cache = {}
var _surf_cache = {}
var _art = null
var _football_scene = null
var _football_checked = false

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
		var img = null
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
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_tex = false;
uniform vec2 tiling = vec2(14.0, 10.0);
uniform float stripe_count = 20.0;
void fragment() {
	vec3 c = vec3(0.060, 0.240, 0.075);
	if (use_tex) { c = texture(albedo_tex, UV * tiling).rgb * vec3(0.60, 0.92, 0.58); }
	float s = step(0.5, fract(UV.x * stripe_count));
	c *= mix(0.84, 1.14, s);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.06;
}
"""
	m.shader = sh
	var t = texture("grass_color")
	if t != null:
		m.set_shader_parameter("albedo_tex", t)
		m.set_shader_parameter("use_tex", true)
	_mats["grass_shader"] = m
	return m

func crowd_material(tiles = 5.0) -> StandardMaterial3D:
	var key = "crowd|%.1f" % tiles
	if _mats.has(key):
		return _mats[key]
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = gen_texture("crowd")
	m.albedo_color = Color(0.78, 0.80, 0.86)
	m.uv1_scale = Vector3(tiles, 0.5, 1.0)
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

func football_scene():
	if not _football_checked:
		_football_checked = true
		if ResourceLoader.exists("res://assets/models/footballer.glb"):
			_football_scene = load("res://assets/models/footballer.glb")
	return _football_scene

func has_char(idx: int) -> bool:
	return ResourceLoader.exists("res://assets/models/char_%d.glb" % (idx + 1))

func char_scene(idx: int):
	return football_scene()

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
	var box = AABB(Vector3(-1, 0, -1), Vector3(2, 7, 2))
	if not boxes.is_empty():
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

func _kit_key(mat, col: Color, role: String) -> String:
	var nm = ""
	var rp = ""
	if mat != null:
		nm = String(mat.resource_name)
		rp = String(mat.resource_path)
	return "%s|%s|%s|%s" % [rp, nm, col.to_html(false), role]

func _has_any(hay: String, words: Array) -> bool:
	for w in words:
		if hay.find(String(w)) >= 0:
			return true
	return false

func _surface_metric(mesh, i: int) -> Array:
	var out = [0.0, 0.0, 0.0, 0]
	if mesh == null:
		return out
	var key = str(mesh.get_instance_id()) + "|" + str(i)
	if _surf_cache.has(key):
		return _surf_cache[key]
	if mesh is ArrayMesh:
		var arr = mesh.surface_get_arrays(i)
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
				out = [sum_y / float(vs.size()), lo, hi, vs.size()]
	_surf_cache[key] = out
	return out

func _surface_role(mi: MeshInstance3D, i: int) -> String:
	var mesh = mi.mesh
	var mat = null
	var mk = "orig_mat_%d" % i
	if mi.has_meta(mk):
		mat = mi.get_meta(mk)
	else:
		mat = mi.get_active_material(i)
	var hint = String(mi.name).to_lower()
	if mesh != null:
		hint += " " + String(mesh.resource_name).to_lower()
	if mat != null:
		hint += " " + String(mat.resource_name).to_lower()
		if mat is StandardMaterial3D:
			var sm = mat as StandardMaterial3D
			if sm.albedo_texture != null:
				hint += " " + String(sm.albedo_texture.resource_path).to_lower()
	if _has_any(hint, ["face", "skin", "hair", "beard", "eye", "brow", "mouth", "tooth", "ear"]):
		return ""
	if _has_any(hint, ["boot", "shoe", "stud", "cleat", "glove", "leather", "sole"]):
		return ""
	if _has_any(hint, ["sock", "stocking"]):
		return "sock"
	if _has_any(hint, ["short", "pant", "trunk", "waist"]):
		return "shorts"
	if _has_any(hint, ["kit", "shirt", "jersey", "top", "torso", "chest", "vest", "singlet", "jacket", "hoodie"]):
		if _has_any(hint, ["white", "short", "pant"]):
			return "shorts"
		return "shirt"
	var met = _surface_metric(mesh, i)
	if int(met[3]) <= 0:
		return ""
	var lo2 = float(met[1])
	var hi2 = float(met[2])
	if hi2 <= 0.30:
		return ""
	if hi2 <= 0.55 and lo2 <= 0.22:
		return "sock"
	if lo2 >= 0.55 and hi2 <= 1.10:
		return "shorts"
	if lo2 >= 0.85 and hi2 <= 1.65:
		return "shirt"
	return ""

func _apply_tone(mi: MeshInstance3D, i: int, variant: int) -> void:
	var mat = null
	var mk = "orig_mat_%d" % i
	if mi.has_meta(mk):
		mat = mi.get_meta(mk)
	else:
		mat = mi.get_active_material(i)
		if mat != null:
			mi.set_meta(mk, mat)
	if mat == null:
		return
	if not (mat is StandardMaterial3D):
		return
	var hint = String(mi.name).to_lower() + " " + String(mat.resource_name).to_lower()
	var kind = ""
	if hint.find("skin") >= 0 or hint.find("face") >= 0:
		kind = "skin"
	elif hint.find("hair") >= 0 or hint.find("beard") >= 0:
		kind = "hair"
	if kind == "":
		return
	var col = Color(1, 1, 1)
	if kind == "skin":
		col = SKIN_TONES[(variant * 3 + 1) % SKIN_TONES.size()]
	else:
		col = HAIR_COLORS[(variant * 2 + 2) % HAIR_COLORS.size()]
	var key = _kit_key(mat, col, kind)
	if not _kit_cache.has(key):
		var dup = mat.duplicate() as StandardMaterial3D
		if dup == null:
			return
		if kind == "hair":
			dup.albedo_texture = null
			dup.albedo_color = col
			dup.roughness = 0.72
		else:
			if dup.albedo_texture != null:
				dup.albedo_color = Color(col.r + (1.0 - col.r) * 0.45, col.g + (1.0 - col.g) * 0.45, col.b + (1.0 - col.b) * 0.45)
			else:
				dup.albedo_color = col
			dup.roughness = 0.78
		_kit_cache[key] = dup
	mi.set_surface_override_material(i, _kit_cache[key])

func retint_character(root: Node, kit: Color, shorts: Color, variant = -1) -> bool:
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
			if not mi.has_meta(mk):
				mi.set_meta(mk, mat)
			var role = _surface_role(mi, i)
			if role == "":
				if variant >= 0:
					_apply_tone(mi, i, variant)
				continue
			var col = kit
			if role == "shorts":
				col = shorts
			if role == "shirt":
				shirt_done = true
			var base_mat = mi.get_meta(mk)
			var key = _kit_key(base_mat, col, role)
			if not _kit_cache.has(key):
				var dup = base_mat.duplicate() as StandardMaterial3D
				if dup == null:
					continue
				dup.albedo_color = col
				dup.albedo_texture = null
				dup.metallic = 0.0
				dup.roughness = 0.82
				_kit_cache[key] = dup
			mi.set_surface_override_material(i, _kit_cache[key])
	return shirt_done

func spawn_character(char_idx: int, kit: Color, shorts: Color, height_scale: float, variant = -1) -> Dictionary:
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
	retint_character(inst, kit, shorts, variant)
	if anim != null:
		anim.playback_default_blend_time = 0.12
		for a in anim.get_animation_list():
			var nm = String(a).to_lower()
			if nm.find("idle") >= 0 or nm.find("walk") >= 0 or nm.find("run") >= 0 or nm.find("jog") >= 0 or nm.find("sprint") >= 0 or nm.find("dance") >= 0 or nm.find("victory") >= 0:
				var an = anim.get_animation(a)
				if an != null:
					an.loop_mode = Animation.LOOP_LINEAR
		anim.stop()
	return {"root": root, "anim": anim, "skel": skel, "fallback": false, "limbs": {}, "bib": null}

func spawn_fan(char_idx: int):
	return null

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
