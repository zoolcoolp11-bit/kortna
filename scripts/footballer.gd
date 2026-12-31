extends Node3D
# A footballer: rigged realistic model with animations, movement, stamina, kick and celebration.

var game = null
var team = 0
var idx = 0
var role = ""
var slot_x = 0.0
var slot_z = 0.0
var is_keeper = false
var is_human = false
var team_color = Color(1, 0.2, 0.2)
var marker_color = Color(1.0, 0.85, 0.25)

var move_dir = Vector3.ZERO
var sprinting = false
var base_speed = 5.4
var sprint_speed = 8.0
var stamina = 100.0
var velocity = Vector3.ZERO
var facing = 0.0
var model_scale = 0.98
var bound_x = 21.1
var bound_z = 13.6

var anim: AnimationPlayer = null
var skeleton: Skeleton3D = null
var rig: Node3D = null
var bib = null
var fallback = false
var limbs = {}
var anim_map = {}
var cur_kind = ""
var kick_t = 0.0
var celebrate_t = 0.0
var stun_t = 0.0
var decide_t = 0.0
var hold_t = 0.0
var run_phase = 0.0

var ring: MeshInstance3D = null
var marker: MeshInstance3D = null
var number_label: Label3D = null

func setup(game_ref, char_idx: int, kit: Color, shorts: Color, keeper_flag: bool, team_id: int, index: int, variant = -1) -> void:
	game = game_ref
	team = team_id
	idx = index
	is_keeper = keeper_flag
	team_color = kit
	if is_keeper:
		base_speed = 4.4
		sprint_speed = 5.6
	else:
		base_speed = 5.4
		sprint_speed = 8.0
	if variant < 0:
		variant = team_id * 11 + index
	if team_id < 2:
		var hv = float((index * 5 + team_id * 4) % 10)
		model_scale = 0.94 + 0.09 * hv / 9.0
	else:
		model_scale = 0.98
	var info = game.models.spawn_character(char_idx, kit, shorts, model_scale, variant)
	rig = info["root"]
	add_child(rig)
	anim = info.get("anim", null)
	skeleton = info.get("skel", null)
	bib = info.get("bib", null)
	fallback = bool(info.get("fallback", false))
	limbs = info.get("limbs", {})
	if anim != null:
		_build_anim_map()
		_play("idle")
	_add_ring()
	_add_marker()
	_add_blob_shadow()
	_add_number(index)

func _add_number(num: int) -> void:
	if team >= 2:
		return
	var lb = Label3D.new()
	lb.text = str(num + 1)
	lb.font = game.ui_font
	lb.font_size = 60
	lb.pixel_size = 0.0060
	lb.modulate = Color(1.0, 1.0, 1.0)
	lb.outline_size = 14
	lb.outline_modulate = Color(0.03, 0.03, 0.04, 0.95)
	lb.shaded = false
	lb.double_sided = false
	lb.position = Vector3(0.0, 1.34 * model_scale, -0.205)
	lb.rotation.y = PI
	number_label = lb
	add_child(lb)

func _add_blob_shadow() -> void:
	var sh = MeshInstance3D.new()
	var sq = QuadMesh.new()
	sq.size = Vector2(1.15, 1.15)
	sh.mesh = sq
	var sm = StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = game.models.gen_texture("glow")
	sm.albedo_color = Color(0.0, 0.0, 0.0, 0.42)
	sh.material_override = sm
	sh.rotation.x = -PI * 0.5
	sh.position.y = 0.02
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sh)

func set_kit(kit: Color, shorts: Color) -> void:
	team_color = kit
	if rig != null and game != null and game.models != null:
		game.models.retint_character(rig, kit, shorts)
		if bib != null:
			bib.material_override = game.models.color_mat(kit, 0.85)

func _add_ring() -> void:
	ring = MeshInstance3D.new()
	var qm = QuadMesh.new()
	qm.size = Vector2(1.9, 1.9)
	ring.mesh = qm
	var rmat = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_texture = game.models.gen_texture("ring")
	rmat.albedo_color = Color(1.0, 0.85, 0.25, 0.95)
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring.material_override = rmat
	ring.rotation.x = -PI * 0.5
	ring.position.y = 0.03
	ring.visible = false
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

func _add_marker() -> void:
	marker = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 0.17
	cm.bottom_radius = 0.0
	cm.height = 0.30
	cm.radial_segments = 4
	marker.mesh = cm
	var mm = StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = marker_color
	mm.emission_enabled = true
	mm.emission = marker_color
	mm.emission_energy_multiplier = 1.6
	marker.material_override = mm
	marker.position.y = 2.25
	marker.visible = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)

func _pick_anim(cands: Array) -> String:
	if anim == null:
		return ""
	var names = anim.get_animation_list()
	for c in cands:
		for nm in names:
			if String(nm).to_lower().find(c) >= 0:
				return String(nm)
	return ""

func _build_anim_map() -> void:
	anim_map["idle"] = _pick_anim(["idle_loop", "idle"])
	anim_map["run"] = _pick_anim(["walk", "jog_fwd", "run"])
	anim_map["sprint"] = _pick_anim(["run", "sprint", "jog_fwd", "walk"])
	anim_map["kick"] = _pick_anim(["shoot", "kick", "punch", "swordslash", "shoot_onehanded", "slide", "melee_hook", "overhandthrow"])
	anim_map["celebrate"] = _pick_anim(["celebrate", "victory", "dance", "yes"])
	var kn = String(anim_map.get("kick", ""))
	if kn != "":
		var ka = anim.get_animation(kn)
		if ka != null:
			ka.loop_mode = Animation.LOOP_NONE
	var cn = String(anim_map.get("celebrate", ""))
	if cn != "":
		var ca = anim.get_animation(cn)
		if ca != null:
			ca.loop_mode = Animation.LOOP_LINEAR

func _play(kind: String) -> void:
	if anim == null:
		return
	if cur_kind == kind:
		return
	var nm = String(anim_map.get(kind, ""))
	if nm == "":
		return
	cur_kind = kind
	anim.play(nm, 0.12)
	if kind == "kick" or kind == "celebrate":
		anim.seek(0.0, true)

func play_kick() -> void:
	kick_t = 0.42
	cur_kind = ""
	_play("kick")

func team_sign() -> float:
	return 1.0 if team == 0 else -1.0

func front_point(dist: float) -> Vector3:
	return global_position + Vector3(sin(facing), 0.0, cos(facing)) * dist

func set_marker(active: bool) -> void:
	if marker != null:
		marker.visible = active
	if ring != null:
		ring.visible = active

func set_pose(pos: Vector3, yaw: float) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	facing = yaw
	rotation.y = yaw
	velocity = Vector3.ZERO
	move_dir = Vector3.ZERO
	sprinting = false
	kick_t = 0.0
	celebrate_t = 0.0
	stun_t = 0.0
	decide_t = 0.0
	cur_kind = ""
	if rig != null:
		rig.rotation.x = 0.0
		rig.position.y = 0.0
	if anim != null:
		_play("idle")

func _swing(key: String, angle: float, twist: float) -> void:
	if limbs.has(key):
		var p = limbs[key] as Node3D
		if p != null:
			p.rotation.x = angle
			p.rotation.z = twist

func _physics_process(delta: float) -> void:
	if kick_t > 0.0:
		kick_t = maxf(kick_t - delta, 0.0)
		if kick_t <= 0.0 and cur_kind == "kick":
			cur_kind = ""
	if celebrate_t > 0.0:
		celebrate_t = maxf(celebrate_t - delta, 0.0)
		if celebrate_t <= 0.0 and cur_kind == "celebrate":
			cur_kind = ""
	if stun_t > 0.0:
		stun_t = maxf(stun_t - delta, 0.0)
	if decide_t > 0.0:
		decide_t = maxf(decide_t - delta, 0.0)
	if hold_t > 0.0:
		hold_t = maxf(hold_t - delta, 0.0)

	var dir = Vector3.ZERO
	if stun_t <= 0.0 and kick_t <= 0.12 and celebrate_t <= 0.0:
		dir = move_dir
		if dir.length() > 1.0:
			dir = dir.normalized()
	var moving = dir.length() > 0.06
	var spd_target = 0.0
	if moving:
		spd_target = sprint_speed if sprinting else base_speed
		dir = dir.normalized()
	if sprinting and moving and stamina > 0.0:
		stamina = maxf(stamina - 15.0 * delta, 0.0)
		if stamina <= 0.0:
			sprinting = false
	else:
		stamina = minf(stamina + 10.0 * delta, 100.0)
	var desired = dir * spd_target
	velocity = velocity.move_toward(desired, 34.0 * delta)
	position += velocity * delta
	position.x = clampf(position.x, -bound_x, bound_x)
	position.z = clampf(position.z, -bound_z, bound_z)
	position.y = 0.0
	var spd = velocity.length()
	if moving:
		var target_yaw = atan2(dir.x, dir.z)
		facing = lerp_angle(facing, target_yaw, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = facing

	if anim != null:
		anim.speed_scale = clampf(spd / 4.4, 0.75, 1.95)
		var has_cele = String(anim_map.get("celebrate", "")) != ""
		var has_kick = String(anim_map.get("kick", "")) != ""
		if celebrate_t > 0.0 and has_cele:
			_play("celebrate")
			if rig != null:
				rig.rotation.x = 0.0
				rig.position.y = 0.0
		elif kick_t > 0.0 and has_kick:
			_play("kick")
			if rig != null:
				rig.rotation.x = 0.0
				rig.position.y = 0.0
		elif celebrate_t > 0.0:
			_play("idle")
			if rig != null:
				var p = clampf(1.0 - celebrate_t / 2.6, 0.0, 1.0)
				rig.position.y = absf(sin(p * PI * 3.0)) * 0.30
				rig.rotation.x = 0.0
		elif kick_t > 0.0:
			_play("idle")
			if rig != null:
				var k = 1.0 - clampf(kick_t / 0.42, 0.0, 1.0)
				rig.rotation.x = -sin(k * PI) * 0.26
				rig.position.y = absf(sin(k * PI)) * 0.04
		elif spd > 0.7:
			if rig != null:
				rig.rotation.x = 0.0
				rig.position.y = 0.0
			if sprinting:
				_play("sprint")
			else:
				_play("run")
		else:
			if rig != null:
				rig.rotation.x = 0.0
				rig.position.y = 0.0
			_play("idle")
	elif fallback and not limbs.is_empty():
		if celebrate_t > 0.0:
			run_phase += delta * 10.0
			rig.position.y = absf(sin(run_phase * 0.7)) * 0.22
			_swing("arm_l", -2.3 + sin(run_phase) * 0.3, 0.0)
			_swing("arm_r", -2.3 - sin(run_phase) * 0.3, 0.0)
			_swing("leg_l", sin(run_phase) * 0.15, 0.0)
			_swing("leg_r", -sin(run_phase) * 0.15, 0.0)
		elif kick_t > 0.0:
			rig.position.y = 0.0
			var k2 = 1.0 - clampf(kick_t / 0.42, 0.0, 1.0)
			var sw = sin(k2 * PI) * 1.25
			_swing("leg_r", -sw, 0.0)
			_swing("leg_l", sw * 0.25, 0.0)
			_swing("arm_l", sw * 0.5, 0.0)
			_swing("arm_r", -sw * 0.35, 0.0)
		elif spd > 0.5:
			run_phase += delta * (spd * 2.2)
			var a = sin(run_phase) * 0.75
			_swing("leg_l", a, 0.0)
			_swing("leg_r", -a, 0.0)
			_swing("arm_l", -a * 0.8, 0.0)
			_swing("arm_r", a * 0.8, 0.0)
			rig.position.y = absf(sin(run_phase)) * 0.035
		else:
			rig.position.y = 0.0
			_swing("leg_l", 0.0, 0.0)
			_swing("leg_r", 0.0, 0.0)
			_swing("arm_l", 0.0, 0.06)
			_swing("arm_r", 0.0, -0.06)

	if marker != null and marker.visible:
		marker.position.y = 2.25 + sin(float(Time.get_ticks_msec()) * 0.004) * 0.08
