extends Control
# In-game HUD + touch controls, drawn in code (touch and desktop mouse).

signal pause_pressed

const JOY_R = 88.0

var enabled = false
var show_hud = false
var font = null
var move = Vector2.ZERO
var sprint_held = false
var shoot_held = false
var _shoot_press = false
var _shoot_release = false
var _pass_press = false
var _through_press = false
var joy_index = -1
var joy_base = Vector2.ZERO
var joy_vec = Vector2.ZERO
var roles = {}

var score_a = 0
var score_b = 0
var team_a_code = "SUD"
var team_b_code = "BRA"
var team_a_color = Color(0.78, 0.06, 0.08)
var team_b_color = Color(0.95, 0.80, 0.10)
var time_text = "00:00"
var stamina = 1.0
var banner_text = ""
var banner_t = 0.0
var hint_t = 0.0
var shoot_flash = 0.0
var pass_flash = 0.0
var through_flash = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ResourceLoader.exists("res://fonts/DroidKufi-Arabic.ttf"):
		font = load("res://fonts/DroidKufi-Arabic.ttf")
	if font == null:
		font = ThemeDB.fallback_font

func reset_inputs() -> void:
	move = Vector2.ZERO
	sprint_held = false
	shoot_held = false
	_shoot_press = false
	_shoot_release = false
	_pass_press = false
	_through_press = false
	joy_index = -1
	joy_vec = Vector2.ZERO
	roles.clear()

func consume_shoot_press() -> bool:
	var v = _shoot_press
	_shoot_press = false
	return v

func consume_shoot_release() -> bool:
	var v = _shoot_release
	_shoot_release = false
	return v

func consume_pass() -> bool:
	var v = _pass_press
	_pass_press = false
	return v

func consume_through() -> bool:
	var v = _through_press
	_through_press = false
	return v

func _screen() -> Vector2:
	var s = size
	if s.x < 50.0 or s.y < 50.0:
		s = get_viewport_rect().size
	return s

func _btns() -> Dictionary:
	var s = _screen()
	return {
		"shoot": Vector2(s.x - 118.0, s.y - 138.0),
		"pass": Vector2(s.x - 264.0, s.y - 96.0),
		"through": Vector2(s.x - 290.0, s.y - 232.0),
		"sprint": Vector2(s.x - 122.0, s.y - 312.0),
		"pause": Vector2(s.x - 52.0, 52.0)
	}

func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if event is InputEventScreenTouch:
		var t = event as InputEventScreenTouch
		if t.pressed:
			_press(t.index, t.position)
		else:
			_release(t.index)
	elif event is InputEventScreenDrag:
		var d = event as InputEventScreenDrag
		_drag(d.index, d.position)
	elif event is InputEventMouseButton:
		var mb = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_press(-1, mb.position)
			else:
				_release(-1)
	elif event is InputEventMouseMotion:
		var mm = event as InputEventMouseMotion
		if roles.get(-1, "") == "joy":
			_drag(-1, mm.position)

func _press(index: int, pos: Vector2) -> void:
	var s = _screen()
	var b = _btns()
	if pos.distance_to(b["shoot"]) <= 86.0:
		roles[index] = "shoot"
		shoot_held = true
		_shoot_press = true
		shoot_flash = 0.18
		return
	if pos.distance_to(b["pass"]) <= 60.0:
		roles[index] = "pass"
		_pass_press = true
		pass_flash = 0.18
		return
	if pos.distance_to(b["through"]) <= 60.0:
		roles[index] = "through"
		_through_press = true
		through_flash = 0.18
		return
	if pos.distance_to(b["sprint"]) <= 56.0:
		roles[index] = "sprint"
		sprint_held = true
		return
	if pos.distance_to(b["pause"]) <= 46.0:
		pause_pressed.emit()
		return
	if pos.x < s.x * 0.48 and pos.y > s.y * 0.25:
		roles[index] = "joy"
		joy_index = index
		joy_base = pos
		joy_vec = Vector2.ZERO
		move = Vector2.ZERO

func _release(index: int) -> void:
	var role = roles.get(index, "")
	if role == "shoot":
		shoot_held = false
		_shoot_release = true
	elif role == "sprint":
		sprint_held = false
	elif role == "joy":
		joy_index = -1
		joy_vec = Vector2.ZERO
		move = Vector2.ZERO
	roles.erase(index)

func _drag(index: int, pos: Vector2) -> void:
	if roles.get(index, "") != "joy":
		return
	var d = pos - joy_base
	if d.length() > JOY_R:
		d = d.normalized() * JOY_R
	joy_vec = d / JOY_R
	move = joy_vec

func _process(delta: float) -> void:
	if banner_t > 0.0:
		banner_t = maxf(banner_t - delta, 0.0)
	if hint_t > 0.0:
		hint_t = maxf(hint_t - delta, 0.0)
	if shoot_flash > 0.0:
		shoot_flash = maxf(shoot_flash - delta, 0.0)
	if pass_flash > 0.0:
		pass_flash = maxf(pass_flash - delta, 0.0)
	if through_flash > 0.0:
		through_flash = maxf(through_flash - delta, 0.0)
	queue_redraw()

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

func _center_text(f, center: Vector2, text: String, fs: int, color: Color) -> void:
	var ts = f.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
	draw_string(f, Vector2(center.x - ts.x * 0.5, center.y + ts.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _draw() -> void:
	if font == null:
		return
	var s = _screen()
	var w = s.x
	var h = s.y
	if show_hud or enabled:
		_draw_scoreboard(w)
	if enabled:
		_draw_controls(w, h)
	if banner_t > 0.0 and banner_text != "":
		_draw_banner(w, h)
	if enabled and hint_t > 0.0:
		draw_string(font, Vector2(26, h * 0.60), "عصا: حركة • شوت • باصي • طويلة • رقعة", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, clampf(hint_t, 0.0, 1.0) * 0.85))

func _draw_scoreboard(w: float) -> void:
	var x0 = 16.0
	var y0 = 14.0
	var bw = 392.0
	var bh = 68.0
	draw_rect(Rect2(x0, y0, bw, bh), Color(0.02, 0.035, 0.065, 0.86))
	draw_rect(Rect2(x0, y0, 6.0, bh), team_a_color)
	draw_rect(Rect2(x0 + bw - 6.0, y0, 6.0, bh), team_b_color)
	draw_rect(Rect2(x0, y0, bw, 2.0), Color(0.95, 0.78, 0.35, 0.85))
	draw_string(font, Vector2(x0 + 16, y0 + 37), team_a_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(1, 1, 1, 0.96))
	var tb_w = font.get_string_size(team_b_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	draw_string(font, Vector2(x0 + bw - 22 - tb_w, y0 + 37), team_b_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Color(1, 1, 1, 0.96))
	var sc = "%d - %d" % [score_a, score_b]
	_center_text(font, Vector2(x0 + bw * 0.5, y0 + 28), sc, 32, Color(1.0, 0.93, 0.6))
	_center_text(font, Vector2(x0 + bw * 0.5, y0 + 54), time_text, 18, Color(0.72, 0.9, 1.0))

func _draw_controls(w: float, h: float) -> void:
	var b = _btns()
	var jb = joy_base if joy_index != -1 else Vector2(175, h - 165)
	draw_circle(jb, JOY_R, Color(0.03, 0.05, 0.08, 0.32))
	draw_arc(jb, JOY_R, 0.0, TAU, 40, Color(1, 1, 1, 0.38), 2.5)
	var kp = jb + joy_vec * JOY_R
	draw_circle(kp, 34.0, Color(1.0, 0.86, 0.55, 0.62))
	draw_arc(kp, 34.0, 0.0, TAU, 28, Color(1, 1, 1, 0.72), 2.0)
	var sp = b["shoot"]
	var sc_col = Color(0.85, 0.62, 0.16, 0.9) if shoot_held else Color(0.25, 0.17, 0.05, 0.58)
	draw_circle(sp, 78.0, sc_col)
	draw_arc(sp, 78.0, 0.0, TAU, 44, Color(1.0, 0.88, 0.55, 0.9), 3.5)
	_center_text(font, sp + Vector2(0, -6), "شوت", 26, Color(1, 1, 1, 0.95))
	_center_text(font, sp + Vector2(0, 20), "SHOOT", 11, Color(1, 1, 1, 0.78))
	var pp = b["pass"]
	draw_circle(pp, 54.0, Color(0.10, 0.30, 0.28, 0.82) if pass_flash > 0.0 else Color(0.05, 0.12, 0.12, 0.58))
	draw_arc(pp, 54.0, 0.0, TAU, 36, Color(0.7, 1.0, 0.9, 0.75), 2.5)
	_center_text(font, pp + Vector2(0, -6), "باصي", 20, Color(1, 1, 1, 0.95))
	_center_text(font, pp + Vector2(0, 16), "PASS", 10, Color(1, 1, 1, 0.78))
	var tp = b["through"]
	draw_circle(tp, 54.0, Color(0.10, 0.32, 0.55, 0.85) if through_flash > 0.0 else Color(0.05, 0.12, 0.24, 0.58))
	draw_arc(tp, 54.0, 0.0, TAU, 36, Color(0.72, 0.88, 1.0, 0.75), 2.5)
	_center_text(font, tp + Vector2(0, -7), "طويلة", 18, Color(1, 1, 1, 0.95))
	_center_text(font, tp + Vector2(0, 14), "THROUGH", 9, Color(1, 1, 1, 0.78))
	var spr = b["sprint"]
	draw_circle(spr, 50.0, Color(0.34, 0.13, 0.30, 0.82) if sprint_held else Color(0.10, 0.05, 0.10, 0.58))
	draw_arc(spr, 50.0, 0.0, TAU, 34, Color(1.0, 0.7, 0.95, 0.7), 2.5)
	draw_arc(spr, 43.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(stamina, 0.0, 1.0), 30, Color(0.45, 1.0, 0.55, 0.9), 4.0)
	_center_text(font, spr + Vector2(0, -6), "رقعة", 18, Color(1, 1, 1, 0.92))
	_center_text(font, spr + Vector2(0, 15), "SPRINT", 9, Color(1, 1, 1, 0.78))
	var pc = b["pause"]
	draw_circle(pc, 28.0, Color(0.03, 0.05, 0.08, 0.6))
	draw_rect(Rect2(pc.x - 9, pc.y - 10, 6, 20), Color(1, 1, 1, 0.88))
	draw_rect(Rect2(pc.x + 3, pc.y - 10, 6, 20), Color(1, 1, 1, 0.88))

func _draw_banner(w: float, h: float) -> void:
	var a = clampf(banner_t * 1.6, 0.0, 1.0)
	draw_rect(Rect2(0, h * 0.34, w, 92), Color(0.02, 0.03, 0.05, 0.62 * a))
	draw_rect(Rect2(0, h * 0.34, w, 3), Color(0.95, 0.78, 0.35, 0.85 * a))
	_center_text(font, Vector2(w * 0.5, h * 0.34 + 48), banner_text, 44, Color(1.0, 0.9, 0.6, a))
