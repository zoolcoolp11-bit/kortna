extends Node
# CI screenshot driver.
# Enabled only with: godot --path . --rendering-driver opengl3 -- --screenshots
# Inert in normal runs, headless smoke tests, autotest and Android exports.

var game = null
var out_dir = "res://screenshots"
var saved = []

func _ready() -> void:
	var enabled = false
	for a in OS.get_cmdline_user_args():
		var s = String(a)
		if s == "screenshots" or s == "--screenshots":
			enabled = true
		elif s.begins_with("--out="):
			out_dir = s.substr(6)
	if not enabled:
		queue_free()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_boot")

func _boot() -> void:
	var tries = 0
	while game == null and tries < 30:
		await get_tree().process_frame
		game = get_tree().current_scene
		tries += 1
	if game == null:
		print("SCREENSHOT FAIL no main scene")
		get_tree().quit(1)
		return
	if out_dir.begins_with("res://") or out_dir.begins_with("user://"):
		out_dir = ProjectSettings.globalize_path(out_dir)
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("SCREENSHOT START out=", out_dir)
	await _run()

func _wait_frames(n = 4) -> void:
	for i in range(n):
		await get_tree().process_frame

func _wait(sec) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout

func _capture(fname) -> bool:
	for attempt in range(4):
		await RenderingServer.frame_post_draw
		var img = get_viewport().get_texture().get_image()
		if img != null and img.get_width() > 0 and img.get_height() > 0:
			var path = out_dir.path_join(fname)
			var err = img.save_png(path)
			if err == OK:
				print("SCREENSHOT OK ", fname, " ", img.get_width(), "x", img.get_height(), " ", path)
				saved.append(fname)
				return true
			print("SCREENSHOT RETRY ", fname, " save_err=", err)
		else:
			print("SCREENSHOT RETRY ", fname, " no_image")
		await _wait_frames(2)
	print("SCREENSHOT FAIL ", fname)
	return false

func _player(team, idx):
	if game == null or game.arena == null:
		return null
	for p in game.arena.players:
		if p.team == team and p.idx == idx:
			return p
	return null

func _set_controls(on) -> void:
	if game.controls != null:
		game.controls.enabled = on
		game.controls.show_hud = on
		game.controls.hint_t = 0.0
		game.controls.banner_t = 0.0
		game.controls.reset_inputs()

func _snap_camera() -> void:
	game.cam_shake_amt = 0.0
	game._update_play_camera(1.0)

func _run() -> void:
	# 1) Main menu
	game._enter_menu()
	await _wait(1.4)
	await _wait_frames(4)
	await _capture("01-main-menu.png")

	# 2) Kickoff / gameplay: controlled player beside the ball at the centre spot
	game._start_match()
	await _wait_frames(3)
	game.state = "frozen"
	game.arena.phase = "playing"
	game.arena.reset_match()
	var striker = _player(0, 3)
	var opp_striker = _player(1, 3)
	game.arena.controlled = striker
	game.arena.ball_owner = null
	game.arena.ball_vel = Vector3.ZERO
	game.arena.ball_lock = 0.0
	game.arena.ball_pos = Vector3(0.0, 0.11, 0.0)
	game.arena.score[0] = 0
	game.arena.score[1] = 0
	game.arena.time_left = 118.0
	game.arena.goal_t = 0.0
	game.arena.scorer = null
	if striker != null:
		striker.set_pose(Vector3(-1.25, 0.0, 0.2), PI * 0.5)
	if opp_striker != null:
		opp_striker.set_pose(Vector3(1.9, 0.0, -0.9), -PI * 0.5)
	game.arena._update_rings()
	game.arena._update_ball_visuals(0.0)
	_set_controls(true)
	game._update_hud()
	_snap_camera()
	await _wait_frames(4)
	await _capture("02-kickoff.png")

	# 3) Shot on goal: striker striking, ball flying toward the goal, keeper set
	game.state = "frozen"
	game.arena.reset_match()
	game.arena.phase = "playing"
	striker = _player(0, 3)
	game.arena.controlled = striker
	game.arena.ball_owner = null
	game.arena.ball_lock = 0.5
	game.arena.ball_pos = Vector3(12.15, 1.02, 0.3)
	game.arena.ball_vel = Vector3(15.5, 1.2, -0.5)
	game.arena.score[0] = 1
	game.arena.score[1] = 0
	game.arena.time_left = 64.0
	if striker != null:
		var syaw = atan2(14.0 - 9.7, 0.1 - 0.85)
		striker.set_pose(Vector3(9.7, 0.0, 0.85), syaw)
		striker.play_kick()
		if striker.anim != null:
			striker.anim.seek(0.16, true)
			striker.anim.pause()
		striker.set_physics_process(false)
	var keeper = _player(1, 0)
	if keeper != null:
		var kyaw = atan2(12.15 - 13.2, 0.3 - 0.25)
		keeper.set_pose(Vector3(13.2, 0.0, 0.25), kyaw)
	var defender = _player(1, 1)
	if defender != null:
		var dyaw = atan2(12.15 - 12.1, 0.3 - 1.7)
		defender.set_pose(Vector3(12.1, 0.0, 1.7), dyaw)
		defender.set_physics_process(false)
	var mate = _player(0, 2)
	if mate != null:
		mate.set_pose(Vector3(10.9, 0.0, -1.9), PI * 0.5)
	game.arena._update_rings()
	game.arena._update_ball_visuals(0.0)
	_set_controls(true)
	game._update_hud()
	_snap_camera()
	await _wait_frames(3)
	await _capture("03-shot-on-goal.png")

	# 4) Goal celebration: real _on_goal(0) so banner, confetti and orbit camera run
	for p in game.arena.players:
		p.set_physics_process(true)
	game.arena.reset_match()
	game.state = "play"
	game.arena.phase = "playing"
	var scorer = _player(0, 3)
	game.arena.controlled = scorer
	game.arena.ball_owner = scorer
	game.arena.ball_lock = 0.5
	game.arena.ball_pos = Vector3(14.25, 0.55, 0.45)
	game.arena.ball_vel = Vector3(2.0, 0.0, 0.0)
	game.arena.score[0] = 1
	game.arena.score[1] = 0
	game.arena.time_left = 52.0
	game.arena.goal_t = 0.0
	if scorer != null:
		scorer.set_pose(Vector3(13.05, 0.0, 0.75), 0.0)
	var m1 = _player(0, 1)
	if m1 != null:
		m1.set_pose(Vector3(11.6, 0.0, 2.5), 1.2)
	var m2 = _player(0, 2)
	if m2 != null:
		m2.set_pose(Vector3(11.9, 0.0, -1.6), -1.2)
	game.arena._update_rings()
	game.arena._update_ball_visuals(0.0)
	game.arena._on_goal(0)
	await _wait(0.6)
	await _capture("04-goal-celebration.png")
	game.state = "frozen"

	# 5) Result screen: real finish() so the win overlay appears
	game.state = "play"
	game.arena.phase = "playing"
	game.arena.score[0] = 3
	game.arena.score[1] = 1
	game.arena.time_left = 0.02
	game._update_hud()
	game.arena.finish()
	await _wait(0.45)
	await _wait_frames(3)
	await _capture("05-result-screen.png")

	await _wait_frames(3)
	print("SCREENSHOTS DONE saved=", saved.size(), " files=", str(saved))
	await _wait_frames(2)
	if saved.size() >= 5:
		get_tree().quit(0)
	else:
		get_tree().quit(1)
