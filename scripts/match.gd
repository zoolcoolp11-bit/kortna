extends Node3D
# 4v4 match simulation on the stadium pitch.

signal goal_scored(team)
signal match_ended()

const FX = 14.0
const FZ = 9.0
const GOAL_W = 2.2
const GOAL_H = 2.0
const WALL_Z = 10.1
const WALL_X = 16.0
const BALL_R = 0.11
const MATCH_LEN = 120.0

var game = null
var models = null
var players: Array = []
var ball_node: Node3D = null
var ball_mesh: MeshInstance3D = null
var ball_shadow: MeshInstance3D = null
var ball_pos = Vector3(0, 0.11, 0)
var ball_vel = Vector3.ZERO
var ball_owner = null
var ball_lock = 0.0

var score = [0, 0]
var time_left = MATCH_LEN
var phase = "idle"
var controlled = null
var switch_t = 0.0
var ai_tick = 0.0
var goal_t = 0.0
var scorer = null
var kickoff_side = 0
var keeper_hold = 0.0

var human_dir = Vector3.ZERO
var human_sprint = false

func setup(g) -> void:
	game = g
	models = game.models
	ball_node = Node3D.new()
	add_child(ball_node)
	ball_mesh = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = BALL_R
	sm.height = BALL_R * 2.0
	sm.radial_segments = 20
	sm.rings = 10
	ball_mesh.mesh = sm
	var bm = StandardMaterial3D.new()
	bm.albedo_texture = models.gen_texture("ball")
	bm.roughness = 0.5
	ball_mesh.material_override = bm
	ball_node.add_child(ball_mesh)
	ball_shadow = MeshInstance3D.new()
	var sq = QuadMesh.new()
	sq.size = Vector2(0.42, 0.42)
	ball_shadow.mesh = sq
	var shm = StandardMaterial3D.new()
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shm.albedo_texture = models.gen_texture("glow")
	shm.albedo_color = Color(0.0, 0.0, 0.0, 0.6)
	ball_shadow.material_override = shm
	ball_shadow.rotation.x = -PI * 0.5
	add_child(ball_shadow)
	var kit0 = Color(0.82, 0.09, 0.10)
	var kit1 = Color(0.06, 0.22, 0.64)
	var gk0 = Color(0.95, 0.72, 0.10)
	var gk1 = Color(0.08, 0.55, 0.30)
	for team in range(2):
		for i in range(4):
			var f = load("res://scripts/footballer.gd").new()
			add_child(f)
			var char_idx = team * 4 + i
			var kit = kit0 if team == 0 else kit1
			if i == 0:
				kit = gk0 if team == 0 else gk1
			f.setup(game, char_idx, kit, Color(0.94, 0.94, 0.94), i == 0, team, i)
			players.append(f)
	reset_match()

func team_sign(t: int) -> float:
	return 1.0 if t == 0 else -1.0

func _form_pos(team: int, idx: int) -> Vector3:
	var s = team_sign(team)
	if idx == 0:
		return Vector3(-13.3 * s, 0, 0)
	if idx == 1:
		return Vector3(-4.8 * s, 0, -4.6)
	if idx == 2:
		return Vector3(-4.8 * s, 0, 4.6)
	return Vector3(-1.0 * s, 0, 0)

func _player_of(team: int, idx: int):
	for p in players:
		if p.team == team and p.idx == idx:
			return p
	return null

func reset_match() -> void:
	score[0] = 0
	score[1] = 0
	time_left = MATCH_LEN
	phase = "idle"
	goal_t = 0.0
	scorer = null
	ball_owner = null
	ball_vel = Vector3.ZERO
	ball_pos = Vector3(0, BALL_R, 0)
	ball_lock = 0.4
	keeper_hold = 0.0
	for p in players:
		var pos = _form_pos(p.team, p.idx)
		var yaw = 0.0 if p.team == 0 else PI
		p.set_pose(pos, yaw)
		p.stamina = 100.0
	controlled = _player_of(0, 3)
	_update_rings()
	_update_ball_visuals(0.0)

func reset_kickoff(team_with_ball: int) -> void:
	ball_owner = null
	ball_vel = Vector3.ZERO
	ball_pos = Vector3(0, BALL_R, 0)
	ball_lock = 0.35
	keeper_hold = 0.0
	kickoff_side = team_with_ball
	goal_t = 0.0
	for p in players:
		var pos = _form_pos(p.team, p.idx)
		if p.team == team_with_ball and p.idx == 3:
			pos = Vector3(-1.0 * team_sign(p.team), 0, 0)
		var yaw = 0.0 if p.team == 0 else PI
		p.set_pose(pos, yaw)
	controlled = _player_of(0, 3)
	_update_rings()

func start_play() -> void:
	phase = "playing"

func _update_rings() -> void:
	for p in players:
		p.set_marker(p == controlled)

func _pick_control() -> void:
	if phase != "playing":
		return
	var best = controlled
	if ball_owner != null and ball_owner.team == 0 and not ball_owner.is_keeper:
		best = ball_owner
	else:
		var bd = 999.0
		for p in players:
			if p.team != 0 or p.is_keeper:
				continue
			var d = p.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z))
			if d < bd:
				bd = d
				best = p
	if best != controlled and best != null:
		controlled = best
		_update_rings()

func front_dir(p) -> Vector3:
	return Vector3(sin(p.facing), 0.0, cos(p.facing))

func update(delta: float) -> void:
	if phase == "ended" or phase == "idle":
		return
	if ball_lock > 0.0:
		ball_lock -= delta
	if phase == "goal":
		goal_t += delta
		for p in players:
			p.move_dir = Vector3.ZERO
			p.sprinting = false
		_update_ball_physics(delta)
		_update_ball_visuals(delta)
		if goal_t > 2.9:
			if time_left <= 0.0:
				finish()
			else:
				phase = "playing"
				reset_kickoff(kickoff_side)
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		finish()
		return
	switch_t -= delta
	if switch_t <= 0.0:
		switch_t = 0.25
		_pick_control()
	if controlled != null:
		for p in players:
			p.is_human = (p == controlled)
		controlled.move_dir = human_dir
		controlled.sprinting = human_sprint and controlled.stamina > 1.0
	ai_tick -= delta
	if ai_tick <= 0.0:
		ai_tick = 0.12
		_run_ai()
	_update_ball(delta)

func _run_ai() -> void:
	var team_has = -1
	if ball_owner != null:
		team_has = ball_owner.team
	for p in players:
		if p == controlled:
			continue
		_ai_think(p, team_has)

func _ai_think(p, team_has: int) -> void:
	if p.celebrate_t > 0.0 or p.stun_t > 0.2 or p.kick_t > 0.15:
		return
	var s = team_sign(p.team)
	if p.is_keeper:
		var kx = -FX * s + s * 0.85
		var kz = clampf(ball_pos.z * 0.55, -1.9, 1.9)
		if p.team != team_has:
			kz = clampf(ball_pos.z * 0.7, -2.0, 2.0)
		else:
			kz = clampf(ball_pos.z * 0.3, -1.2, 1.2)
		var tgt = Vector3(kx, 0, kz)
		var dd = tgt - p.position
		dd.y = 0.0
		if dd.length() > 0.25:
			p.move_dir = dd.normalized()
		else:
			p.move_dir = Vector3.ZERO
		p.sprinting = false
		return
	var opp_goal_x = FX * s
	if team_has == p.team:
		if ball_owner == p:
			var aim = Vector3(opp_goal_x, 0, clampf(p.position.z * 0.5, -1.5, 1.5))
			var dir = aim - p.position
			dir.y = 0.0
			var dist_goal = absf(opp_goal_x - p.position.x)
			if dir.length() > 0.1:
				p.move_dir = dir.normalized()
			p.sprinting = dist_goal > 7.0 and p.stamina > 5.0
			if p.decide_t <= 0.0:
				if dist_goal < 8.5 and absf(p.position.z) < 5.0 and randf() < 0.55:
					var tz = clampf(-p.position.z * 0.25, -1.7, 1.7)
					shoot_ai(p, Vector3(opp_goal_x, 0.95, tz))
					p.decide_t = 1.4
					return
				var pressed = false
				for o in players:
					if o.team != p.team and o.position.distance_to(p.position) < 1.7:
						pressed = true
						break
				if pressed and randf() < 0.5:
					if pass_ai(p):
						p.decide_t = 0.9
						return
				p.decide_t = 0.35
		else:
			var fx = 4.2 * s
			var fz = 0.0
			if p.idx == 1:
				fz = -4.6
			elif p.idx == 2:
				fz = 4.6
			else:
				fx = 7.0 * s
				fz = clampf(ball_pos.z, -3.0, 3.0)
			var tgt2 = Vector3(fx + ball_pos.x * 0.35, 0, fz)
			var dir2 = tgt2 - p.position
			dir2.y = 0.0
			if dir2.length() > 0.6:
				p.move_dir = dir2.normalized()
				p.sprinting = dir2.length() > 5.0 and p.stamina > 10.0
			else:
				p.move_dir = Vector3.ZERO
				p.sprinting = false
		return
	# defending or loose ball
	var mates: Array = []
	for q in players:
		if q.team == p.team and not q.is_keeper:
			mates.append(q)
	mates.sort_custom(func(a, b): return a.position.distance_to(ball_pos) < b.position.distance_to(ball_pos))
	var rank = mates.find(p)
	if team_has == -1:
		if rank == 0:
			var dir3 = ball_pos - p.position
			dir3.y = 0.0
			if dir3.length() > 0.15:
				p.move_dir = dir3.normalized()
			p.sprinting = p.stamina > 8.0
		else:
			_hold_shape(p, rank)
	else:
		if rank == 0:
			var chase = ball_pos
			if ball_owner != null:
				chase = ball_owner.position
			var dir4 = chase - p.position
			dir4.y = 0.0
			if dir4.length() > 0.15:
				p.move_dir = dir4.normalized()
			p.sprinting = p.stamina > 5.0
		else:
			_hold_shape(p, rank)

func _hold_shape(p, rank: int) -> void:
	var s = team_sign(p.team)
	var own_goal = Vector3(-FX * s, 0, 0)
	var cover = Vector3(lerpf(ball_pos.x, own_goal.x, 0.35), 0, lerpf(ball_pos.z, 0.0, 0.4))
	var tgt = cover
	if rank != 1:
		var zoff = 2.6 if p.idx == 2 else -2.6
		tgt = Vector3(ball_pos.x * 0.4 - 4.0 * s, 0, clampf(ball_pos.z * 0.5 + zoff, -6.5, 6.5))
	var dir = tgt - p.position
	dir.y = 0.0
	if dir.length() > 0.5:
		p.move_dir = dir.normalized()
		p.sprinting = dir.length() > 6.0 and p.stamina > 10.0
	else:
		p.move_dir = Vector3.ZERO
		p.sprinting = false

func shoot_ai(p, target: Vector3) -> void:
	var dir = target - p.position
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(team_sign(p.team), 0, 0)
	dir = dir.normalized()
	kick_ball(p, dir, randf_range(17.0, 21.5), randf_range(2.0, 4.0))

func pass_ai(p) -> bool:
	var s = team_sign(p.team)
	var best = null
	var best_sc = -999.0
	for q in players:
		if q == p or q.team != p.team or q.is_keeper:
			continue
		var dx = (q.position.x - p.position.x) * s
		var dist = q.position.distance_to(p.position)
		if dist < 2.5 or dist > 18.0:
			continue
		var sc = dx * 1.1 - absf(q.position.z) * 0.1 - dist * 0.08
		if sc > best_sc:
			best_sc = sc
			best = q
	if best == null:
		return false
	var target = best.position + Vector3(s * 1.8, 0, 0)
	var dir = target - p.position
	dir.y = 0.0
	var dist2 = dir.length()
	if dist2 < 0.6:
		return false
	dir = dir.normalized()
	kick_ball(p, dir, clampf(9.5 + dist2 * 0.8, 9.5, 19.0), 1.0 + dist2 * 0.08)
	return true

func kick_ball(f, dir: Vector3, speed: float, loft: float) -> void:
	if ball_owner == f:
		ball_owner = null
	var d = Vector3(dir.x, 0.0, dir.z)
	if d.length() < 0.01:
		d = Vector3(team_sign(f.team), 0.0, 0.0)
	d = d.normalized()
	ball_pos = Vector3(f.position.x + d.x * 0.5, BALL_R + 0.04, f.position.z + d.z * 0.5)
	ball_vel = Vector3(d.x * speed, loft, d.z * speed)
	ball_lock = 0.4
	keeper_hold = 0.0
	f.play_kick()
	game.play_sfx("kick" if speed > 11.0 else "pass", -3.0, randf_range(0.92, 1.08))

func keeper_clears(f) -> void:
	var s = team_sign(f.team)
	var dir = Vector3(s, 0.0, randf_range(-0.45, 0.45)).normalized()
	kick_ball(f, dir, 19.0, 5.5)

func human_shoot(power: float) -> void:
	var f = controlled
	if f == null or phase != "playing":
		return
	var s = team_sign(f.team)
	var gx = FX * s
	var target_z = clampf(-f.position.z * 0.3, -1.7, 1.7)
	if absf(f.position.z) < 1.0:
		target_z = 1.35 if randf() < 0.5 else -1.35
	var target = Vector3(gx, 0.95, target_z)
	var dir = target - f.position
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(s, 0, 0)
	dir = dir.normalized()
	var near = ball_owner == f or f.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z)) < 1.7
	if near and ball_owner != f and ball_owner != null and ball_owner.team != f.team:
		if randf() < 0.6:
			ball_owner = null
		kick_ball(f, dir, 10.0 + power * 6.0, 1.0)
		return
	if near:
		kick_ball(f, dir, 16.5 + power * 8.5, 2.2 + power * 2.6)
		game.play_sfx("kick", -1.0, 0.95)
		game.cam_shake(0.10)
	else:
		f.cur_kind = ""
		f.play_kick()

func human_pass() -> void:
	var f = controlled
	if f == null or phase != "playing":
		return
	if ball_owner != f and f.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z)) > 1.5:
		return
	var best = null
	var best_sc = -999.0
	var s = team_sign(f.team)
	for p in players:
		if p == f or p.team != f.team or p.is_keeper:
			continue
		var dx = (p.position.x - f.position.x) * s
		var dist = p.position.distance_to(f.position)
		if dist < 2.2 or dist > 20.0:
			continue
		var sc = dx * 1.2 - absf(p.position.z) * 0.12 - dist * 0.08
		if sc > best_sc:
			best_sc = sc
			best = p
	if best == null:
		return
	var target = best.position + Vector3(s * 1.8, 0, 0)
	var dir = target - f.position
	dir.y = 0.0
	var dist2 = dir.length()
	if dist2 < 0.5:
		return
	dir = dir.normalized()
	kick_ball(f, dir, clampf(9.0 + dist2 * 0.85, 9.0, 20.0), 1.0 + dist2 * 0.08)

func _update_ball(delta: float) -> void:
	if ball_owner != null:
		var f = ball_owner
		if f.is_keeper:
			var tp = f.front_point(0.35)
			ball_pos = Vector3(tp.x, 0.85, tp.z)
			ball_vel = Vector3.ZERO
			keeper_hold += delta
			if keeper_hold > 0.65:
				keeper_clears(f)
				keeper_hold = 0.0
		else:
			var fwd = front_dir(f)
			var target = f.position + fwd * 0.52
			ball_pos.x = lerpf(ball_pos.x, target.x, clampf(delta * 16.0, 0.0, 1.0))
			ball_pos.z = lerpf(ball_pos.z, target.z, clampf(delta * 16.0, 0.0, 1.0))
			ball_pos.y = BALL_R + absf(sin(float(Time.get_ticks_msec()) * 0.008)) * 0.02
			ball_vel = f.velocity
		_update_ball_visuals(delta)
		_check_steal(delta)
		_check_goal()
		return
	_update_ball_physics(delta)
	if ball_lock <= 0.0 and ball_pos.y < 1.3:
		var nearest = null
		var nd = 999.0
		for p in players:
			if p.is_keeper and absf(p.position.x) < 10.0:
				continue
			if p.stun_t > 0.2:
				continue
			var d = p.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z))
			var reach = 1.25 if p.is_keeper else 1.02
			if d < reach and d < nd:
				nd = d
				nearest = p
		if nearest != null:
			ball_owner = nearest
			ball_lock = 0.12
			keeper_hold = 0.0
			game.play_sfx("pass", -12.0, 1.3)
			_pick_control()
	_update_ball_visuals(delta)
	_check_goal()

func _update_ball_physics(delta: float) -> void:
	ball_vel.y -= 18.0 * delta
	ball_pos += ball_vel * delta
	if ball_pos.y < BALL_R:
		ball_pos.y = BALL_R
		if ball_vel.y < -1.2:
			ball_vel.y = -ball_vel.y * 0.52
		else:
			ball_vel.y = 0.0
		ball_vel.x *= (1.0 - 0.7 * delta)
		ball_vel.z *= (1.0 - 0.7 * delta)
	if absf(ball_pos.z) > WALL_Z - BALL_R:
		ball_pos.z = signf(ball_pos.z) * (WALL_Z - BALL_R)
		ball_vel.z = -ball_vel.z * 0.62
	var in_mouth = absf(ball_pos.z) < GOAL_W and ball_pos.y < GOAL_H
	if absf(ball_pos.x) > WALL_X - BALL_R and not in_mouth:
		ball_pos.x = signf(ball_pos.x) * (WALL_X - BALL_R)
		ball_vel.x = -ball_vel.x * 0.62
	var net_x = FX + 1.5
	if absf(ball_pos.x) > net_x and in_mouth:
		ball_pos.x = signf(ball_pos.x) * net_x
		ball_vel.x = -ball_vel.x * 0.12
		ball_vel.z *= 0.3
		ball_vel.y *= 0.3
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if ball_pos.y < GOAL_H + 0.1:
				var px = FX * float(sx)
				var pz = GOAL_W * float(sz)
				var dx = ball_pos.x - px
				var dz = ball_pos.z - pz
				var dd = sqrt(dx * dx + dz * dz)
				var rr = BALL_R + 0.06
				if dd < rr and dd > 0.0001:
					var nx = dx / dd
					var nz = dz / dd
					ball_pos.x = px + nx * rr
					ball_pos.z = pz + nz * rr
					var vn = ball_vel.x * nx + ball_vel.z * nz
					if vn < 0.0:
						ball_vel.x -= 1.6 * vn * nx
						ball_vel.z -= 1.6 * vn * nz
					game.play_sfx("post", -10.0, randf_range(0.9, 1.1))

func _update_ball_visuals(delta: float) -> void:
	ball_node.position = ball_pos
	if delta > 0.0:
		var hv = Vector3(ball_vel.x, 0.0, ball_vel.z)
		if hv.length() > 0.3:
			var axis = Vector3(hv.z, 0.0, -hv.x).normalized()
			ball_mesh.rotate(axis, hv.length() * delta / BALL_R * 0.6)
	ball_shadow.position = Vector3(ball_pos.x, 0.025, ball_pos.z)
	var sh = clampf(1.0 - (ball_pos.y - BALL_R) * 0.18, 0.35, 1.0)
	ball_shadow.scale = Vector3(sh, sh, sh)

func _check_steal(delta: float) -> void:
	if ball_owner == null or ball_owner.is_keeper or ball_lock > 0.0:
		return
	var holder = ball_owner
	for p in players:
		if p.team == holder.team or p.is_keeper:
			continue
		if p.stun_t > 0.0:
			continue
		var d = p.position.distance_to(holder.position)
		if d < 0.95:
			var chance = 2.0 * delta
			if p.is_human:
				chance = 1.5 * delta
			if randf() < chance:
				ball_owner = p
				ball_lock = 0.15
				keeper_hold = 0.0
				holder.stun_t = 0.45
				holder.move_dir = Vector3.ZERO
				game.play_sfx("pass", -8.0, 0.8)
				_pick_control()
				return

func _check_goal() -> void:
	if phase != "playing":
		return
	if ball_pos.x > FX + 0.10 and absf(ball_pos.z) < GOAL_W and ball_pos.y < GOAL_H:
		_on_goal(0)
	elif ball_pos.x < -FX - 0.10 and absf(ball_pos.z) < GOAL_W and ball_pos.y < GOAL_H:
		_on_goal(1)

func _on_goal(team: int) -> void:
	if phase != "playing":
		return
	score[team] += 1
	phase = "goal"
	goal_t = 0.0
	kickoff_side = 1 - team
	scorer = ball_owner
	if scorer == null or scorer.team != team:
		var bd = 999.0
		for p in players:
			if p.team == team:
				var d = p.position.distance_to(ball_pos)
				if d < bd:
					bd = d
					scorer = p
	ball_owner = null
	ball_vel *= 0.4
	for p in players:
		p.move_dir = Vector3.ZERO
		p.sprinting = false
		if p.team == team and p != scorer and p.position.distance_to(ball_pos) < 9.0:
			p.celebrate_t = 2.2
	if scorer != null:
		scorer.celebrate_t = 2.6
		var gy = FX * team_sign(team)
		scorer.facing = atan2(gy - scorer.position.x, -scorer.position.z)
	goal_scored.emit(team)

func finish() -> void:
	if phase == "ended":
		return
	phase = "ended"
	for p in players:
		p.move_dir = Vector3.ZERO
		p.sprinting = false
	match_ended.emit()
