extends Node3D
# كورتنا — main: builds stadium, menu, match, HUD, camera, settings, audio, autotest.

static var autostart = false

var models = null
var teams = null
var audio = null
var stadium = null
var arena = null
var camera: Camera3D = null
var ui_font = null
var controls = null

var state = "menu"
var state_t = 0.0
var sound_on = true
var shadows_on = true
var high_quality = true
var crowd_on = true
var cam_shake_amt = 0.0
var menu_t = 0.0
var orbit_angle = 0.0

var user_team_id = "sudan"
var opp_team_id = "brazil"
var formation_choice = "4-3-3"

var sfx_players: Array = []
var sfx_idx = 0
var crowd_player: AudioStreamPlayer = null
var cheer_player: AudioStreamPlayer = null

var menu_layer: CanvasLayer = null
var menu_root: Control = null
var menu_panel: PanelContainer = null
var title_label: Label = null
var settings_root: Control = null
var about_root: Control = null
var team_panel_root: Control = null
var team_grid: GridContainer = null
var team_header: Label = null
var team_tab = 0
var formation_view = null
var formation_info: Label = null
var formation_buttons: Array = []
var overlay_layer: CanvasLayer = null
var overlay_root: Control = null
var overlay_vbox: VBoxContainer = null
var fade_rect: ColorRect = null
var btn_sound: Button = null
var btn_shadows: Button = null
var btn_quality: Button = null
var btn_crowd: Button = null

var _shoot_charging = false
var _shoot_time = 0.0
var _prev_space = false
var _prev_pass = false
var _prev_through = false

func _ready() -> void:
	models = load("res://scripts/models.gd").new()
	teams = load("res://scripts/teams.gd").new()
	audio = load("res://scripts/audio_bank.gd").new()
	ui_font = _load_font()
	_load_settings()
	_build_audio()
	stadium = load("res://scripts/stadium.gd").new()
	add_child(stadium)
	stadium.build(self)
	for sp in stadium.flood_lights:
		sp.light_energy = 5.0
	if stadium.moon != null:
		stadium.moon.light_energy = 0.40
	for c in stadium.get_children():
		if c is WorldEnvironment:
			var we = c as WorldEnvironment
			if we.environment != null:
				we.environment.ambient_light_energy = 0.50
				we.environment.tonemap_exposure = 1.0
	camera = Camera3D.new()
	camera.fov = 50.0
	camera.near = 0.1
	camera.far = 400.0
	add_child(camera)
	camera.position = Vector3(24, 22, 24)
	camera.look_at(Vector3(0, 3.0, 0), Vector3.UP)
	camera.current = true
	arena = load("res://scripts/match.gd").new()
	add_child(arena)
	arena.setup(self)
	arena.goal_scored.connect(_on_goal_scored)
	arena.match_ended.connect(_on_match_ended)
	_build_hud()
	_build_menu()
	_build_overlay()
	_build_fade()
	_apply_quality()
	var args = OS.get_cmdline_user_args()
	if "autotest" in args:
		call_deferred("_run_autotest")
	elif autostart:
		autostart = false
		call_deferred("_start_match")
	else:
		_enter_menu()

func _load_font():
	if ResourceLoader.exists("res://fonts/DroidKufi-Arabic.ttf"):
		var f = load("res://fonts/DroidKufi-Arabic.ttf")
		if f != null:
			return f
	return ThemeDB.fallback_font

func _build_audio() -> void:
	for i in range(12):
		var p = AudioStreamPlayer.new()
		add_child(p)
		sfx_players.append(p)
	crowd_player = AudioStreamPlayer.new()
	add_child(crowd_player)
	crowd_player.stream = audio.get_stream("crowd")
	crowd_player.volume_db = -16.0
	if crowd_player.stream != null:
		crowd_player.play()
	cheer_player = AudioStreamPlayer.new()
	add_child(cheer_player)
	cheer_player.stream = audio.get_stream("cheer")
	cheer_player.volume_db = -2.0

func play_sfx(sname: String, vol_db = -4.0, pitch = 1.0) -> void:
	if not sound_on or sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = null
	for i in range(sfx_players.size()):
		var cand: AudioStreamPlayer = sfx_players[(sfx_idx + i) % sfx_players.size()]
		if not cand.playing:
			p = cand
			sfx_idx = (sfx_idx + i + 1) % sfx_players.size()
			break
	if p == null:
		p = sfx_players[sfx_idx % sfx_players.size()]
		sfx_idx = (sfx_idx + 1) % sfx_players.size()
	p.stream = audio.get_stream(sname)
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func cam_shake(amount: float) -> void:
	cam_shake_amt = maxf(cam_shake_amt, amount)

func _build_hud() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	controls = load("res://scripts/touch_controls.gd").new()
	layer.add_child(controls)
	controls.pause_pressed.connect(_on_pause_pressed)
	controls.enabled = false
	controls.show_hud = false

func _style_button(b: Button, fs = 26, primary = false) -> void:
	b.add_theme_font_override("font", ui_font)
	b.add_theme_font_size_override("font_size", fs)
	if primary:
		b.add_theme_color_override("font_color", Color(0.06, 0.05, 0.03))
		b.add_theme_color_override("font_hover_color", Color(0.02, 0.02, 0.01))
		b.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.04))
	else:
		b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.82))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.55))
		b.add_theme_color_override("font_pressed_color", Color(1.0, 0.78, 0.45))
	var sb = StyleBoxFlat.new()
	if primary:
		sb.bg_color = Color(0.93, 0.76, 0.34, 0.96)
		sb.border_color = Color(1.0, 0.93, 0.7, 0.95)
	else:
		sb.bg_color = Color(0.07, 0.11, 0.17, 0.9)
		sb.border_color = Color(0.55, 0.68, 0.85, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 = sb.duplicate() as StyleBoxFlat
	if primary:
		sb2.bg_color = Color(1.0, 0.88, 0.52, 0.98)
	else:
		sb2.bg_color = Color(0.12, 0.2, 0.32, 0.96)
	b.add_theme_stylebox_override("hover", sb2)
	b.add_theme_stylebox_override("pressed", sb2)
	b.custom_minimum_size = Vector2(440, 60)

func _label(text: String, fs: int, color: Color, align = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_override("font", ui_font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l

func _panel_style() -> StyleBoxFlat:
	var psb = StyleBoxFlat.new()
	psb.bg_color = Color(0.025, 0.045, 0.075, 0.88)
	psb.border_color = Color(0.95, 0.78, 0.38, 0.75)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(18)
	psb.set_content_margin_all(24)
	return psb

func _build_menu() -> void:
	menu_layer = CanvasLayer.new()
	menu_layer.layer = 3
	add_child(menu_layer)
	menu_root = Control.new()
	menu_root.mouse_filter = Control.MOUSE_FILTER_PASS
	menu_layer.add_child(menu_root)
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade = ColorRect.new()
	shade.color = Color(0.01, 0.02, 0.05, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 52)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	margin.add_theme_constant_override("margin_right", 52)
	menu_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hb = HBoxContainer.new()
	margin.add_child(hb)
	menu_panel = PanelContainer.new()
	menu_panel.add_theme_stylebox_override("panel", _panel_style())
	menu_panel.custom_minimum_size = Vector2(520, 0)
	menu_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(menu_panel)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(spacer)
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	menu_panel.add_child(vb)
	title_label = _label("كورتنا", 76, Color(1.0, 0.86, 0.45))
	title_label.add_theme_constant_override("outline_size", 10)
	vb.add_child(title_label)
	vb.add_child(_label("ملعب الحلة — كرة قدم ١١ ضد ١١", 21, Color(0.95, 0.92, 0.84)))
	vb.add_child(_label("ليل تحت الكشافات • بث تلفزيوني • دقيقتين", 14, Color(0.72, 0.82, 0.95)))
	var gap = Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vb.add_child(gap)
	var b_start = Button.new()
	b_start.text = "ابدأ المباراة"
	_style_button(b_start, 27, true)
	b_start.custom_minimum_size = Vector2(400, 50)
	b_start.pressed.connect(_on_start_pressed)
	vb.add_child(b_start)
	var b_team = Button.new()
	b_team.text = "الفريق والخطة"
	_style_button(b_team, 20, false)
	b_team.custom_minimum_size = Vector2(400, 48)
	b_team.pressed.connect(_show_teams)
	vb.add_child(b_team)
	var b_set = Button.new()
	b_set.text = "الإعدادات"
	_style_button(b_set, 20, false)
	b_set.custom_minimum_size = Vector2(400, 48)
	b_set.pressed.connect(_show_settings)
	vb.add_child(b_set)
	var b_about = Button.new()
	b_about.text = "حول اللعبة"
	_style_button(b_about, 20, false)
	b_about.custom_minimum_size = Vector2(400, 48)
	b_about.pressed.connect(_show_about)
	vb.add_child(b_about)
	vb.add_child(_label("نسخة 1.2 — من صنع Pally لأبوبكر", 12, Color(0.65, 0.7, 0.78)))
	settings_root = _build_settings_panel()
	menu_layer.add_child(settings_root)
	about_root = _build_about_panel()
	menu_layer.add_child(about_root)
	team_panel_root = _build_team_panel()
	menu_layer.add_child(team_panel_root)

func _kit_text_color(c: Color) -> Color:
	if c.get_luminance() > 0.58:
		return Color(0.06, 0.06, 0.08)
	return Color(0.98, 0.98, 0.98)

func _team_button_style(c: Color, selected: bool) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = c.darkened(0.05)
	if selected:
		sb.border_color = Color(1.0, 0.86, 0.45, 1.0)
		sb.set_border_width_all(4)
	else:
		sb.border_color = Color(1, 1, 1, 0.25)
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(6)
	return sb

func _build_team_panel() -> Control:
	var root = Control.new()
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.90)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.custom_minimum_size = Vector2(1060, 0)
	center.add_child(panel)
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	vb.add_child(_label("الفريق والخطة", 36, Color(1.0, 0.86, 0.45)))
	team_header = _label("", 18, Color(0.95, 0.92, 0.84))
	vb.add_child(team_header)
	var hb = HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	vb.add_child(hb)
	var left = VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	hb.add_child(left)
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	left.add_child(tabs)
	var t_user = Button.new()
	t_user.text = "فريقك"
	_style_button(t_user, 21, true)
	t_user.custom_minimum_size = Vector2(0, 44)
	t_user.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_user.pressed.connect(_set_team_tab.bind(0))
	tabs.add_child(t_user)
	var t_opp = Button.new()
	t_opp.text = "الخصم"
	_style_button(t_opp, 21, false)
	t_opp.custom_minimum_size = Vector2(0, 44)
	t_opp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_opp.pressed.connect(_set_team_tab.bind(1))
	tabs.add_child(t_opp)
	team_grid = GridContainer.new()
	team_grid.columns = 2
	team_grid.add_theme_constant_override("h_separation", 8)
	team_grid.add_theme_constant_override("v_separation", 5)
	left.add_child(team_grid)
	var right = VBoxContainer.new()
	right.custom_minimum_size = Vector2(390, 0)
	right.add_theme_constant_override("separation", 8)
	hb.add_child(right)
	right.add_child(_label("الخطة", 23, Color(1.0, 0.86, 0.45)))
	var frow = HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	right.add_child(frow)
	for fname in teams.FORMATION_NAMES:
		var fb = Button.new()
		fb.text = String(fname)
		_style_button(fb, 19, false)
		fb.custom_minimum_size = Vector2(0, 40)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.pressed.connect(_on_formation_pressed.bind(String(fname)))
		frow.add_child(fb)
		formation_buttons.append(fb)
	formation_view = load("res://scripts/formation_view.gd").new()
	formation_view.custom_minimum_size = Vector2(380, 250)
	formation_view.ui_font = ui_font
	right.add_child(formation_view)
	formation_info = _label("", 16, Color(0.9, 0.9, 0.86))
	formation_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	formation_info.custom_minimum_size = Vector2(370, 0)
	right.add_child(formation_info)
	var back = Button.new()
	back.text = "رجوع"
	_style_button(back, 22, true)
	back.custom_minimum_size = Vector2(0, 44)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(_hide_sub_panels)
	vb.add_child(back)
	_refresh_team_panel()
	return root

func _refresh_team_panel() -> void:
	if team_grid == null:
		return
	for c in team_grid.get_children():
		team_grid.remove_child(c)
		c.queue_free()
	var active_id = user_team_id if team_tab == 0 else opp_team_id
	for t in teams.TEAMS:
		var b = Button.new()
		b.text = String(t["name"])
		_style_button(b, 17, false)
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tc = _kit_text_color(t["shirt"])
		b.add_theme_color_override("font_color", tc)
		b.add_theme_color_override("font_hover_color", tc)
		b.add_theme_color_override("font_pressed_color", tc)
		var sel = (String(t["id"]) == active_id)
		b.add_theme_stylebox_override("normal", _team_button_style(t["shirt"], sel))
		var sbh = _team_button_style(t["shirt"].lightened(0.12), sel)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.pressed.connect(_on_team_pressed.bind(String(t["id"])))
		team_grid.add_child(b)
	var ut = teams.team_by_id(user_team_id)
	var ot = teams.team_by_id(opp_team_id)
	if team_header != null:
		var side = "فريقك" if team_tab == 0 else "الخصم"
		team_header.text = "فريقك: %s  •  الخصم: %s  •  الخطة: %s  |  تعديل: %s" % [ut["name"], ot["name"], formation_choice, side]
	if formation_view != null:
		formation_view.slots = teams.slots_for(formation_choice)
		formation_view.shirt_color = ut["shirt"]
		formation_view.shorts_color = ut["shorts"]
		formation_view.queue_redraw()
	if formation_info != null:
		var slots = teams.slots_for(formation_choice)
		var c_gk = 0
		var c_def = 0
		var c_mid = 0
		var c_fwd = 0
		for sl in slots:
			var r = String(sl[0])
			if r == "GK":
				c_gk += 1
			elif r == "DEF":
				c_def += 1
			elif r == "MID":
				c_mid += 1
			else:
				c_fwd += 1
		formation_info.text = "التشكيلة الأساسية: %s حارس • %s دفاع • %s وسط • %s هجوم" % [_ar(c_gk), _ar(c_def), _ar(c_mid), _ar(c_fwd)]
	for i in range(formation_buttons.size()):
		var fb = formation_buttons[i]
		var is_sel = (String(teams.FORMATION_NAMES[i]) == formation_choice)
		_style_button(fb, 19, is_sel)
		fb.custom_minimum_size = Vector2(0, 40)
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _set_team_tab(i: int) -> void:
	team_tab = i
	play_sfx("click", -10.0)
	_refresh_team_panel()

func _on_team_pressed(id: String) -> void:
	if team_tab == 0:
		if id == opp_team_id:
			opp_team_id = user_team_id
		user_team_id = id
	else:
		if id == user_team_id:
			user_team_id = opp_team_id
		opp_team_id = id
	play_sfx("click", -8.0)
	_save_settings()
	_refresh_team_panel()

func _on_formation_pressed(fname: String) -> void:
	formation_choice = fname
	play_sfx("click", -8.0)
	_save_settings()
	_refresh_team_panel()

func _build_settings_panel() -> Control:
	var root = Control.new()
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.86)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	vb.add_child(_label("الإعدادات", 42, Color(1.0, 0.86, 0.45)))
	btn_sound = Button.new()
	_style_button(btn_sound, 23, false)
	btn_sound.pressed.connect(_toggle_sound)
	vb.add_child(btn_sound)
	btn_shadows = Button.new()
	_style_button(btn_shadows, 23, false)
	btn_shadows.pressed.connect(_toggle_shadows)
	vb.add_child(btn_shadows)
	btn_quality = Button.new()
	_style_button(btn_quality, 23, false)
	btn_quality.pressed.connect(_toggle_quality)
	vb.add_child(btn_quality)
	btn_crowd = Button.new()
	_style_button(btn_crowd, 23, false)
	btn_crowd.pressed.connect(_toggle_crowd)
	vb.add_child(btn_crowd)
	var back = Button.new()
	back.text = "رجوع"
	_style_button(back, 23, true)
	back.pressed.connect(_hide_sub_panels)
	vb.add_child(back)
	return root

func _build_about_panel() -> Control:
	var root = Control.new()
	root.visible = false
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.86)
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	panel.custom_minimum_size = Vector2(700, 0)
	center.add_child(panel)
	var vb = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	vb.add_child(_label("حول اللعبة", 40, Color(1.0, 0.86, 0.45)))
	var txt = "كورتنا — كرة قدم ١١ ضد ١١ في ملعب ليلي.\n\n"
	txt += "اختر فريقك والخصم (أندية ومنتخبات) والخطة: 4-3-3 أو 4-4-2 أو 3-5-2.\n"
	txt += "لاعبون واقعيون مربوطون: «Footballer» من vinish.dev (https://vinish.dev/free-3d-models/athletes) — CC BY 4.0، مع إعادة تلوين الأطقم.\n"
	txt += "حكم يرافق اللعب + صافرة + جمهور مدرجات ممتلئة.\n\n"
	txt += "التكسترات: ambientCG (CC0).\n"
	txt += "أصوات: OpenGameArt CC0 و Wikimedia Commons، والباقي مولّد بالكود.\n"
	txt += "الخط: Noto Kufi Arabic (OFL) / Droid Kufi (Apache 2.0).\n\n"
	txt += "تحكم: عصا يسار للحركة، «شوت» (اضغط مطولاً لقوة أكبر)، «باصي»، «طويلة»، «رقعة».\n"
	txt += "كيبورد: WASD + مسافة شوت + E باصي + Q طويلة + Shift رقعة."
	var body = _label(txt, 17, Color(0.9, 0.88, 0.8), HORIZONTAL_ALIGNMENT_RIGHT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(640, 0)
	vb.add_child(body)
	var back = Button.new()
	back.text = "رجوع"
	_style_button(back, 23, true)
	back.pressed.connect(_hide_sub_panels)
	vb.add_child(back)
	return root

func _build_overlay() -> void:
	overlay_layer = CanvasLayer.new()
	overlay_layer.layer = 5
	add_child(overlay_layer)
	overlay_root = Control.new()
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_layer.add_child(overlay_root)
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_root.visible = false
	var bg = ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.04, 0.72)
	overlay_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center = CenterContainer.new()
	overlay_root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(panel)
	overlay_vbox = VBoxContainer.new()
	overlay_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(overlay_vbox)

func _show_overlay(title: String, subtitle: String, body: String, buttons: Array) -> void:
	for c in overlay_vbox.get_children():
		overlay_vbox.remove_child(c)
		c.queue_free()
	overlay_vbox.add_child(_label(title, 44, Color(1.0, 0.86, 0.45)))
	if subtitle != "":
		overlay_vbox.add_child(_label(subtitle, 22, Color(0.95, 0.92, 0.84)))
	if body != "":
		var bl = _label(body, 18, Color(0.9, 0.88, 0.8))
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.custom_minimum_size = Vector2(520, 0)
		overlay_vbox.add_child(bl)
	for b in buttons:
		var btn = Button.new()
		btn.text = b["text"]
		_style_button(btn, 22, false)
		btn.custom_minimum_size = Vector2(440, 52)
		btn.pressed.connect(b["cb"])
		overlay_vbox.add_child(btn)
	overlay_root.visible = true

func _build_fade() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tw = create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, 0.6)

func _ar(n: int) -> String:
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

func _update_menu_labels() -> void:
	if btn_sound != null:
		btn_sound.text = "الصوت: " + ("تشغيل" if sound_on else "مقفول")
	if btn_shadows != null:
		btn_shadows.text = "الظلال: " + ("تشغيل" if shadows_on else "مقفول")
	if btn_quality != null:
		btn_quality.text = "الجودة: " + ("عالية" if high_quality else "خفيفة")
	if btn_crowd != null:
		btn_crowd.text = "الحشود: " + ("تشغيل" if crowd_on else "مقفول")

func _enter_menu() -> void:
	state = "menu"
	state_t = 0.0
	menu_root.visible = true
	settings_root.visible = false
	about_root.visible = false
	if team_panel_root != null:
		team_panel_root.visible = false
	overlay_root.visible = false
	if controls != null:
		controls.enabled = false
		controls.show_hud = false
		controls.banner_t = 0.0
		controls.reset_inputs()
	arena.phase = "idle"
	arena.reset_match()
	if crowd_player != null:
		crowd_player.volume_db = -16.0
	_update_menu_labels()
	menu_panel.modulate = Color(1, 1, 1, 0)
	var tw = create_tween()
	tw.tween_property(menu_panel, "modulate", Color(1, 1, 1, 1), 0.5)

func _show_settings() -> void:
	settings_root.visible = true
	about_root.visible = false
	if team_panel_root != null:
		team_panel_root.visible = false
	play_sfx("click", -10.0)

func _show_about() -> void:
	about_root.visible = true
	settings_root.visible = false
	if team_panel_root != null:
		team_panel_root.visible = false
	play_sfx("click", -10.0)

func _show_teams() -> void:
	if team_panel_root != null:
		team_panel_root.visible = true
	settings_root.visible = false
	about_root.visible = false
	_refresh_team_panel()
	play_sfx("click", -10.0)

func _hide_sub_panels() -> void:
	settings_root.visible = false
	about_root.visible = false
	if team_panel_root != null:
		team_panel_root.visible = false
	play_sfx("click", -10.0)

func _on_start_pressed() -> void:
	play_sfx("click", -8.0)
	_start_match()

func _start_match() -> void:
	settings_root.visible = false
	about_root.visible = false
	if team_panel_root != null:
		team_panel_root.visible = false
	overlay_root.visible = false
	if controls != null:
		controls.enabled = false
		controls.show_hud = true
		controls.banner_t = 0.0
		controls.reset_inputs()
	arena.apply_selection()
	arena.phase = "idle"
	state = "intro"
	state_t = 0.0
	menu_root.visible = false
	_shoot_charging = false
	_shoot_time = 0.0
	if crowd_player != null:
		crowd_player.volume_db = -12.0
	camera.fov = 48.0
	camera.global_position = Vector3(24, 22, 22)
	camera.look_at(Vector3(0, 1.0, 0), Vector3.UP)

func _restart_match() -> void:
	overlay_root.visible = false
	_start_match()

func _to_menu() -> void:
	overlay_root.visible = false
	_enter_menu()

func _on_pause_pressed() -> void:
	if state == "play":
		_pause_game()

func _pause_game() -> void:
	if state != "play":
		return
	state = "paused"
	if controls != null:
		controls.enabled = false
		controls.reset_inputs()
	_show_overlay("توقف مؤقت", "المباراة واقفة", "", [
		{"text": "كمّل اللعب", "cb": _resume_game},
		{"text": "إعادة المباراة", "cb": _restart_match},
		{"text": "القائمة الرئيسية", "cb": _to_menu}
	])

func _resume_game() -> void:
	if state != "paused":
		return
	state = "play"
	overlay_root.visible = false
	if controls != null:
		controls.enabled = true
		controls.reset_inputs()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if state == "play":
				_pause_game()
			elif state == "paused":
				_resume_game()

func _collect_input(delta: float) -> void:
	var mv = Vector2.ZERO
	if controls != null and controls.enabled:
		mv = controls.move
	var kx = 0.0
	var ky = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kx -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kx += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		ky -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		ky += 1.0
	if kx != 0.0 or ky != 0.0:
		mv = Vector2(kx, ky).normalized()
	var wdir = Vector3(-mv.y, 0.0, mv.x)
	if wdir.length() > 1.0:
		wdir = wdir.normalized()
	arena.human_dir = wdir
	var sprint = false
	if controls != null and controls.enabled:
		sprint = controls.sprint_held
	if Input.is_key_pressed(KEY_SHIFT):
		sprint = true
	arena.human_sprint = sprint
	if controls != null and controls.enabled:
		if controls.consume_shoot_press():
			_shoot_charging = true
			_shoot_time = 0.0
		if controls.consume_shoot_release() and _shoot_charging:
			_shoot_charging = false
			var power = clampf(0.55 + _shoot_time * 0.85, 0.55, 1.2)
			arena.human_shoot(power)
		if controls.consume_pass():
			arena.human_pass()
		if controls.consume_through():
			arena.human_through()
	var space = Input.is_key_pressed(KEY_SPACE)
	if space and not _prev_space:
		_shoot_charging = true
		_shoot_time = 0.0
	elif not space and _prev_space and _shoot_charging:
		_shoot_charging = false
		var power2 = clampf(0.55 + _shoot_time * 0.85, 0.55, 1.2)
		arena.human_shoot(power2)
	_prev_space = space
	var e_key = Input.is_key_pressed(KEY_E)
	if e_key and not _prev_pass:
		arena.human_pass()
	_prev_pass = e_key
	var q_key = Input.is_key_pressed(KEY_Q)
	if q_key and not _prev_through:
		arena.human_through()
	_prev_through = q_key
	if _shoot_charging:
		_shoot_time += delta
		if _shoot_time > 1.5:
			_shoot_charging = false
			arena.human_shoot(1.2)

func _update_intro_camera() -> void:
	var k = clampf(state_t / 2.0, 0.0, 1.0)
	var e = k * k * (3.0 - 2.0 * k)
	var p0 = Vector3(24, 22, 22)
	var p1 = Vector3(0.0, 19.5, 20.0)
	camera.global_position = p0.lerp(p1, e)
	var l0 = Vector3(0, 1.0, 0)
	var l1 = Vector3(0, 0.0, 0)
	camera.look_at(l0.lerp(l1, e), Vector3.UP)
	camera.fov = lerpf(50.0, 44.0, e)
	if state_t > 2.0:
		state = "play"
		state_t = 0.0
		arena.start_play()
		if controls != null:
			controls.enabled = true
			controls.reset_inputs()
			controls.hint_t = 5.0
		play_sfx("whistle", -2.0)
		play_sfx("click", -14.0, 0.8)

func _update_play_camera(delta: float) -> void:
	var bx = arena.ball_pos.x
	var cam_x = clampf(bx * 0.18, -6.0, 6.0)
	var cam_target = Vector3(cam_x, 19.5, 20.0)
	var cp = camera.global_position
	var np = cp.lerp(cam_target, clampf(delta * 3.0, 0.0, 1.0))
	if cam_shake_amt > 0.0:
		np += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * cam_shake_amt
	camera.global_position = np
	var look_x = clampf(bx * 0.25, -5.0, 5.0)
	camera.look_at(Vector3(look_x, 0.0, 0.0), Vector3.UP)
	camera.fov = 44.0

func _update_goal_camera(delta: float) -> void:
	var center = arena.ball_pos
	if arena.scorer != null:
		center = arena.scorer.position
	var cx = clampf(center.x - 2.0, -4.0, 10.0)
	camera.global_position = camera.global_position.lerp(Vector3(cx, 12.5, 13.0), clampf(delta * 2.2, 0.0, 1.0))
	camera.look_at(Vector3(clampf(center.x, -10.0, 12.0), 0.8, center.z), Vector3.UP)
	camera.fov = 42.0

func _update_hud() -> void:
	if controls == null:
		return
	controls.score_a = arena.score[0]
	controls.score_b = arena.score[1]
	var ut = teams.team_by_id(user_team_id)
	var ot = teams.team_by_id(opp_team_id)
	controls.team_a_code = String(ut.get("code", "SUD"))
	controls.team_b_code = String(ot.get("code", "BRA"))
	controls.team_a_color = ut["shirt"]
	controls.team_b_color = ot["shirt"]
	var frac = clampf(1.0 - arena.time_left / 120.0, 0.0, 1.0)
	var total_sec = int(frac * 90.0 * 60.0)
	var mins = int(total_sec / 60)
	var secs = total_sec % 60
	controls.time_text = "%d:%02d" % [mins, secs]
	var st = 1.0
	if arena.controlled != null:
		st = arena.controlled.stamina / 100.0
	controls.stamina = st
	stadium.update_scoreboard(arena.score[0], arena.score[1], controls.time_text)

func _physics_process(delta: float) -> void:
	state_t += delta
	cam_shake_amt = maxf(cam_shake_amt - delta * 1.6, 0.0)
	if state == "menu":
		menu_t += delta
		orbit_angle += delta * 0.06
		var r = 30.0
		var cy = 22.0 + sin(menu_t * 0.25) * 0.8
		camera.global_position = Vector3(cos(orbit_angle) * r, cy, sin(orbit_angle) * r * 0.78)
		camera.look_at(Vector3(0, 3.0, 0), Vector3.UP)
		camera.fov = 50.0
	elif state == "intro":
		_update_intro_camera()
	elif state == "play":
		_collect_input(delta)
		arena.update(delta)
		if arena.phase == "goal":
			_update_goal_camera(delta)
		else:
			_update_play_camera(delta)
		_update_hud()
	elif state == "ended":
		orbit_angle += delta * 0.08
		var r2 = 30.0
		camera.global_position = Vector3(cos(orbit_angle) * r2, 20.0, sin(orbit_angle) * r2 * 0.78)
		camera.look_at(Vector3(0, 2.0, 0), Vector3.UP)
		camera.fov = 48.0

func _on_goal_scored(team: int) -> void:
	if controls != null:
		if team == 0:
			controls.banner_text = "هدف! فريقك %s - %s" % [_ar(arena.score[0]), _ar(arena.score[1])]
		else:
			controls.banner_text = "هدف الخصم! %s - %s" % [_ar(arena.score[0]), _ar(arena.score[1])]
		controls.banner_t = 2.6
	cam_shake(0.18)
	play_sfx("cheer", -1.0)
	play_sfx("whistle", -10.0)
	_spawn_confetti()

func _spawn_confetti() -> void:
	var p = CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 90
	p.lifetime = 2.4
	p.explosiveness = 0.92
	p.direction = Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 9.0
	p.gravity = Vector3(0, -5.5, 0)
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.14
	p.color = Color(1.0, 0.82, 0.3, 0.95)
	var qm = QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = m
	p.mesh = qm
	var base = arena.ball_pos
	if arena.scorer != null:
		base = arena.scorer.position
	p.position = Vector3(base.x, 3.2, base.z)
	add_child(p)
	p.emitting = true
	_free_later(p, 3.0)

func _free_later(n, t: float) -> void:
	await get_tree().create_timer(t).timeout
	if is_instance_valid(n):
		n.queue_free()

func _on_match_ended() -> void:
	if state != "play":
		return
	state = "ended"
	state_t = 0.0
	if controls != null:
		controls.enabled = false
		controls.reset_inputs()
		controls.banner_t = 0.0
	var title = "تعادل"
	var body = "المباراة الجاية أحسن."
	play_sfx("whistle", -5.0)
	if arena.score[0] > arena.score[1]:
		title = "فوز!"
		body = "أحسنت! كورتنا في ملعبنا."
		play_sfx("win", -2.0)
	elif arena.score[0] < arena.score[1]:
		title = "خسارة"
		play_sfx("lose", -2.0)
	var sub = "فريقك %s - %s الخصم" % [_ar(arena.score[0]), _ar(arena.score[1])]
	_show_overlay(title, sub, body, [
		{"text": "العب تاني", "cb": _restart_match},
		{"text": "القائمة الرئيسية", "cb": _to_menu}
	])

# ---------- settings ----------

func _load_settings() -> void:
	var cfg = ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		sound_on = bool(cfg.get_value("game", "sound", true))
		shadows_on = bool(cfg.get_value("game", "shadows", true))
		high_quality = bool(cfg.get_value("game", "high", true))
		crowd_on = bool(cfg.get_value("game", "crowd", true))
		user_team_id = String(cfg.get_value("game", "user_team", user_team_id))
		opp_team_id = String(cfg.get_value("game", "opp_team", opp_team_id))
		formation_choice = String(cfg.get_value("game", "formation", formation_choice))
	if user_team_id == opp_team_id:
		opp_team_id = "brazil" if user_team_id != "brazil" else "argentina"
	if not teams.FORMATIONS.has(formation_choice):
		formation_choice = "4-3-3"

func _save_settings() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("game", "sound", sound_on)
	cfg.set_value("game", "shadows", shadows_on)
	cfg.set_value("game", "high", high_quality)
	cfg.set_value("game", "crowd", crowd_on)
	cfg.set_value("game", "user_team", user_team_id)
	cfg.set_value("game", "opp_team", opp_team_id)
	cfg.set_value("game", "formation", formation_choice)
	cfg.save("user://settings.cfg")

func _apply_quality() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), not sound_on)
	if stadium != null:
		stadium.apply_quality(shadows_on, high_quality, crowd_on)
	var vp = get_viewport()
	if vp != null:
		vp.scaling_3d_scale = 1.0 if high_quality else 0.7
	_update_menu_labels()

func _toggle_sound() -> void:
	sound_on = not sound_on
	_apply_quality()
	_save_settings()

func _toggle_shadows() -> void:
	shadows_on = not shadows_on
	_apply_quality()
	_save_settings()

func _toggle_quality() -> void:
	high_quality = not high_quality
	_apply_quality()
	_save_settings()

func _toggle_crowd() -> void:
	crowd_on = not crowd_on
	_apply_quality()
	_save_settings()

# ---------- autotest (headless CI) ----------

func _run_autotest() -> void:
	await get_tree().process_frame
	var chars_found = 0
	for i in range(models.CHAR_COUNT):
		if models.has_char(i):
			chars_found += 1
	var anim_list = []
	var anim_map = {}
	if arena.players.size() > 0:
		var p0 = arena.players[0]
		if p0.anim != null:
			anim_list = p0.anim.get_animation_list()
			anim_map = p0.anim_map
	print("AUTOTEST assets chars=", chars_found, " anim_clips=", str(anim_list))
	print("AUTOTEST anim_map=", str(anim_map))
	print("AUTOTEST textures ball=", models.gen_texture("ball") != null, " grass=", models.texture("grass_color") != null, " crowd=", models.gen_texture("crowd") != null)
	_start_match()
	await get_tree().create_timer(0.3).timeout
	state = "play"
	arena.start_play()
	if controls != null:
		controls.enabled = true
	await get_tree().create_timer(0.5).timeout
	var pcount = arena.players.size()
	arena.ball_owner = null
	arena.ball_vel = Vector3.ZERO
	arena.ball_pos = Vector3(arena.FX + 0.2, 0.5, 0.0)
	await get_tree().create_timer(0.4).timeout
	var s1 = arena.score[0]
	await get_tree().create_timer(3.2).timeout
	arena.time_left = 0.35
	await get_tree().create_timer(1.5).timeout
	print("AUTOTEST players=", pcount, " score=", s1, " full_score=", arena.score[0], " state=", state)
	if pcount == 22 and s1 == 1 and state == "ended":
		print("AUTOTEST PASS")
	else:
		print("AUTOTEST FAIL")
	get_tree().quit(0)
