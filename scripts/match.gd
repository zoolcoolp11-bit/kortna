extends Node3D
# 11v11 match simulation on the stadium pitch with formations, roles and a referee.

signal goal_scored(team)
signal match_ended()

const FX = 20.0
const FZ = 13.0
const GOAL_W = 2.6
const GOAL_H = 2.2
const WALL_Z = 14.4
const WALL_X = 22.4
const BALL_R = 0.11
const MATCH_LEN = 120.0
const TEAM_SIZE = 11

var game = null
var models = null
var players: Array = []
var referee = null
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
var team_teams = []
var team_formations = ["4-3-3", "4-4-2"]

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
	ball_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball_shadow)
	team_teams = [game.teams.team_by_id(game.user_team_id), game.teams.team_by_id(game.opp_team_id)]
	team_formations = [game.formation_choice, "4-4-2"]
	for team in range(2):
		var tdata = team_teams[team]
		for i in range(TEAM_SIZE):
			var f = load("res://scripts/footballer.gd").new()
			add_child(f)
			var char_idx = (team * TEAM_SIZE + i) % models.CHAR_COUNT
			var shirt = tdata["shirt"]
			var shorts = tdata["shorts"]
			if i == 0:
				shirt = tdata["gk"]
				shorts = Color(0.08, 0.09, 0.10)
			f.setup(game, char_idx, shirt, shorts, i == 0, team, i, team * TEAM_SIZE + i)
			f.bound_x = FX + 1.1
			f.bound_z = FZ + 0.6
			players.append(f)
	referee = load("res://scripts/footballer.gd").new()
	add_child(referee)
	referee.setup(game, 5, Color(0.07, 0.07, 0.08), Color(0.07, 0.07, 0.08), false, 2, 0)
	referee.bound_x = FX + 1.1
	referee.bound_z = FZ + 0.6
	apply_selection()

func apply_selection() -> void:
	team_teams = [game.teams.team_by_id(game.user_team_id), game.teams.team_by_id(game.opp_team_id)]
	var opp_form = "4-4-2"
	if String(game.formation_choice) == "4-4-2":
		opp_form = "4-3-3"
	team_formations = [game.formation_choice, opp_form]
	for p in players:
		var t = team_teams[p.team]
		var slots = game.teams.slots_for(team_formations[p.team])
		var sl = slots[p.idx % slots.size()]
		p.role = String(sl[0])
		p.slot_x = float(sl[1])
		p.slot_z = float(sl[2])
		p.is_keeper = (p.role == "GK")
		var shirt = t["shirt"]
		var shorts = t["shorts"]
		if p.is_keeper:
			shirt = t["gk"]
			shorts = Color(0.08, 0.09, 0.10)
		p.team_color = shirt
		p.set_kit(shirt, shorts)
	if referee != null:
		referee.set_kit(Color(0.07, 0.07, 0.08), Color(0.07, 0.07, 0.08))
	reset_match()

func team_sign(t: int) -> float:
	return 1.0 if t == 0 else -1.0

func slots_of(team: int) -> Array:
	var fname = "4-4-2"
	if team < team_formations.size():
		fname = team_formations[team]
	return game.teams.slots_for(fname)

func _form_pos(team: int, idx: int, kickoff: bool) -> Vector3:
	var slots = slots_of(team)
	var sl = slots[idx % slots.size()]
	var sx = float(sl[1])
	var sz = float(sl[2])
	if kickoff:
		sx = minf(sx, -0.07)
		sz = clampf(sz, -0.85, 0.85)
	return Vector3(sx * FX * team_sign(team), 0.0, sz * FZ)

func _player_of(team: int, idx: int):
	for p in players:
		if p.team == team and p.idx == idx:
			return p
	return null

func center_forward(team: int):
	var best = null
	var bz = 99.0
	for p in players:
		if p.team == team and p.role == "FWD":
			var az = absf(p.slot_z)
			if az < bz or best == null:
				bz = az
				best = p
	if best == null:
		for p in players:
			if p.team == team and not p.is_keeper:
				best = p
				break
	return best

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
	ai_tick = 0.0
	switch_t = 0.0
	for p in players:
		var pos = _form_pos(p.team, p.idx, true)
		var yaw = PI * 0.5 if p.team == 0 else -PI * 0.5
		p.set_pose(pos, yaw)
		p.stamina = 100.0
	controlled = center_forward(0)
	if referee != null:
		referee.set_pose(Vector3(-2.6, 0.0, 7.6), 0.0)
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
		var pos = _form_pos(p.team, p.idx, true)
		var yaw = PI * 0.5 if p.team == 0 else -PI * 0.5
		p.set_pose(pos, yaw)
	var taker = center_forward(team_with_ball)
	if taker != null:
		var tyaw = PI * 0.5 if taker.team == 0 else -PI * 0.5
		taker.set_pose(Vector3(-0.7 * team_sign(taker.team), 0.0, 0.0), tyaw)
	controlled = center_forward(0)
	_update_rings()
	_update_ball_visuals(0.0)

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
		if referee != null:
			referee.move_dir = Vector3.ZERO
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
	_update_referee()
	_update_ball(delta)

func _update_referee() -> void:
	if referee == null:
		return
	var target = Vector3(clampf(ball_pos.x - 3.8, -(FX - 2.0), FX - 2.0), 0.0, clampf(ball_pos.z + 7.0, -(FZ - 1.2), FZ - 1.2))
	var dir = target - referee.position
	dir.y = 0.0
	var d = dir.length()
	if d > 0.7:
		referee.move_dir = dir.normalized()
		referee.sprinting = d > 4.0 and referee.stamina > 10.0
	else:
		referee.move_dir = Vector3.ZERO
		referee.sprinting = false

func _run_ai() -> void:
	var team_has = -1
	if ball_owner != null:
		team_has = ball_owner.team
	var chasers = [null, null]
	for team in [0, 1]:
		var best = null
		var bd = 999.0
		for p in players:
			if p.team != team or p.is_keeper:
				continue
			if p == controlled and team == 0:
				continue
			var d = Vector2(p.position.x - ball_pos.x, p.position.z - ball_pos.z).length()
			if d < bd:
				bd = d
				best = p
		chasers[team] = best
	for p in players:
		if p == controlled:
			continue
		_ai_think(p, team_has, chasers)

func _ai_think(p, team_has: int, chasers) -> void:
	if p.celebrate_t > 0.0 or p.stun_t > 0.2 or p.kick_t > 0.15:
		return
	var s = team_sign(p.team)
	if p.is_keeper:
		var kx = -FX * s + s * 1.0
		var kz = clampf(ball_pos.z * 0.3, -1.6, 1.6)
		if p.team != team_has:
			kz = clampf(ball_pos.z * 0.7, -2.4, 2.4)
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
	if ball_owner == p:
		var aim = Vector3(opp_goal_x, 0, clampf(p.position.z * 0.5, -2.0, 2.0))
		var dir = aim - p.position
		dir.y = 0.0
		var dist_goal = absf(opp_goal_x - p.position.x)
		if dir.length() > 0.1:
			p.move_dir = dir.normalized()
		p.sprinting = dist_goal > 9.0 and p.stamina > 5.0
		if p.decide_t <= 0.0:
			if dist_goal < 14.0 and absf(p.position.z) < 7.2 and randf() < 0.34:
				var tz = clampf(-p.position.z * 0.28, -2.0, 2.0)
				shoot_ai(p, Vector3(opp_goal_x, 1.05, tz))
				p.decide_t = 1.3
				return
			var pressed = false
			for o in players:
				if o.team != p.team and o.position.distance_to(p.position) < 1.9:
					pressed = true
					break
			if pressed and randf() < 0.55:
				if pass_ai(p):
					p.decide_t = 0.8
					return
			p.decide_t = 0.3
		return
	var tx = p.slot_x
	var tz2 = p.slot_z
	var ball_xs = clampf(ball_pos.x * s / FX, -1.0, 1.0)
	var ball_zs = clampf(ball_pos.z / FZ, -1.0, 1.0)
	var has = (team_has == p.team)
	if has:
		tx = tx + 0.24 + ball_xs * 0.16
		if p.role == "FWD":
			tx = tx + 0.10
		tz2 = tz2 + ball_zs * 0.16
		tx = clampf(tx, -0.82, 0.82)
	else:
		tx = tx - 0.10 + ball_xs * 0.20
		tz2 = tz2 + ball_zs * 0.24
		tx = clampf(tx, -0.86, 0.45)
	tz2 = clampf(tz2, -0.88, 0.88)
	var target = Vector3(tx * FX * s, 0.0, tz2 * FZ)
	var chase = false
	if not has and chasers[p.team] == p:
		chase = true
	if team_has == -1 and chasers[p.team] == p:
		chase = true
	if chase:
		target = Vector3(ball_pos.x, 0.0, ball_pos.z)
		if ball_owner != null:
			target = Vector3(ball_owner.position.x, 0.0, ball_owner.position.z)
	var dir2 = target - p.position
	dir2.y = 0.0
	var dist = dir2.length()
	if dist > 0.55:
		p.move_dir = dir2.normalized()
		if chase:
			p.sprinting = p.stamina > 5.0
		else:
			p.sprinting = dist > 8.5 and p.stamina > 12.0
	else:
		p.move_dir = Vector3.ZERO
		if not chase:
			p.sprinting = false

func _hold_shape(p, rank: int) -> void:
	pass

func shoot_ai(p, target: Vector3) -> void:
	var dir = target - p.position
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(team_sign(p.team), 0, 0)
	dir = dir.normalized()
	kick_ball(p, dir, randf_range(20.0, 26.0), randf_range(2.4, 4.6))

func pass_ai(p) -> bool:
	var s = team_sign(p.team)
	var best = null
	var best_sc = -999.0
	for q in players:
		if q == p or q.team != p.team or q.is_keeper:
			continue
		var dx = (q.position.x - p.position.x) * s
		var dist = q.position.distance_to(p.position)
		if dist < 2.4 or dist > 30.0:
			continue
		var sc = dx * 1.15 - absf(q.position.z) * 0.1 - dist * 0.06
		if sc > best_sc:
			best_sc = sc
			best = q
	if best == null:
		return false
	var target = best.position + Vector3(s * 2.0, 0, 0)
	var dir = target - p.position
	dir.y = 0.0
	var dist2 = dir.length()
	if dist2 < 0.6:
		return false
	dir = dir.normalized()
	kick_ball(p, dir, clampf(11.0 + dist2 * 0.85, 11.0, 24.0), 1.2 + dist2 * 0.09)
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
	game.play_sfx("kick" if speed > 13.0 else "pass", -3.0, randf_range(0.92, 1.08))

func keeper_clears(f) -> void:
	var s = team_sign(f.team)
	var dir = Vector3(s, 0.0, randf_range(-0.45, 0.45)).normalized()
	kick_ball(f, dir, 24.0, 6.0)

func human_shoot(power: float) -> void:
	var f = controlled
	if f == null or phase != "playing":
		return
	var s = team_sign(f.team)
	var gx = FX * s
	var target_z = clampf(-f.position.z * 0.3, -2.0, 2.0)
	if absf(f.position.z) < 1.3:
		target_z = 1.6 if randf() < 0.5 else -1.6
	var target = Vector3(gx, 1.05, target_z)
	var dir = target - f.position
	dir.y = 0.0
	if dir.length() < 0.2:
		dir = Vector3(s, 0, 0)
	dir = dir.normalized()
	var near = ball_owner == f or f.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z)) < 1.9
	if near and ball_owner != f and ball_owner != null and ball_owner.team != f.team:
		if randf() < 0.6:
			ball_owner = null
		kick_ball(f, dir, 12.0 + power * 6.0, 1.0)
		return
	if near:
		kick_ball(f, dir, 19.0 + power * 9.0, 2.4 + power * 2.6)
		game.play_sfx("kick", -1.0, 0.95)
		game.cam_shake(0.10)
	else:
		f.cur_kind = ""
		f.play_kick()

func human_pass() -> void:
	var f = controlled
	if f == null or phase != "playing":
		return
	if ball_owner != f and f.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z)) > 1.7:
		return
	var best = null
	var best_sc = -999.0
	var s = team_sign(f.team)
	for p in players:
		if p == f or p.team != f.team or p.is_keeper:
			continue
		var dx = (p.position.x - f.position.x) * s
		var dist = p.position.distance_to(f.position)
		if dist < 2.2 or dist > 28.0:
			continue
		var sc = dx * 1.2 - absf(p.position.z) * 0.12 - dist * 0.08
		if sc > best_sc:
			best_sc = sc
			best = p
	if best == null:
		return
	var target = best.position + Vector3(s * 2.0, 0, 0)
	var dir = target - f.position
	dir.y = 0.0
	var dist2 = dir.length()
	if dist2 < 0.5:
		return
	dir = dir.normalized()
	kick_ball(f, dir, clampf(10.5 + dist2 * 0.9, 10.5, 24.0), 1.2 + dist2 * 0.08)

func human_through() -> void:
	var f = controlled
	if f == null or phase != "playing":
		return
	if ball_owner != f and f.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z)) > 1.8:
		return
	var s = team_sign(f.team)
	var best = null
	var best_sc = -999.0
	for p in players:
		if p == f or p.team != f.team or p.is_keeper:
			continue
		var dx = (p.position.x - f.position.x) * s
		if dx < 0.5:
			continue
		var dist = p.position.distance_to(f.position)
		if dist > 34.0:
			continue
		var sc = dx * 1.35 - absf(p.position.z) * 0.08
		if String(p.role) == "FWD":
			sc = sc + 1.8
		if sc > best_sc:
			best_sc = sc
			best = p
	var target = Vector3(f.position.x + s * 24.0, 0.0, clampf(f.position.z * 0.4, -4.0, 4.0))
	if best != null:
		target = Vector3(best.position.x + s * 5.5, 0.0, best.position.z * 0.8)
	var dir = target - f.position
	dir.y = 0.0
	if dir.length() < 0.5:
		dir = Vector3(s, 0.0, 0.0)
	dir = dir.normalized()
	var dist2 = f.position.distance_to(target)
	kick_ball(f, dir, clampf(22.0 + dist2 * 0.25, 22.0, 30.0), 5.0 + clampf(dist2 * 0.07, 0.0, 1.8))
	game.play_sfx("kick", -2.0, 0.9)
	game.cam_shake(0.06)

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
			if p.is_keeper and absf(p.position.x) < FX * 0.72:
				continue
			if p.stun_t > 0.2:
				continue
			var d = p.position.distance_to(Vector3(ball_pos.x, 0.0, ball_pos.z))
			var reach = 1.25 if p.is_keeper else 1.05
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
	var net_x = FX + 1.6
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
				var rr = BALL_R + 0.07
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
		if d < 1.05:
			var chance = 1.8 * delta
			if p.is_human:
				chance = 1.4 * delta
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
		if p.team == team and p != scorer and p.position.distance_to(ball_pos) < 13.0:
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
