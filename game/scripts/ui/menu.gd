extends Control
## Title / selection screen (clean dark presentation in the spirit of sim-racing menus):
## left = track list + map outline + data, centre = rotating showroom car, right = car list + spec bars.
## Deep link: ?track=TRK-02&car=drift (or any ?s=) skips straight into the game.

const GAME_SCENE := "res://game/scenes/boot/main.tscn"
const ACCENT := Color(0.86, 0.12, 0.1)

var _font: Font
var _tracks: Array = []
var _cars: Array = []
var _track_i: int = 0
var _car_i: int = 0
var _track_buttons: Array[Button] = []
var _car_buttons: Array[Button] = []
var _map_pts: PackedVector2Array = PackedVector2Array()
var _track_len: float = 0.0
var _corners: int = 0
var _turntable: Node3D
var _vp: SubViewport
var _start: Button
var _dir_button: Button
var _mode_button: Button
var _lang_button: Button
var _clear_button: Button
var _random_button: Button
var _clear_armed_ms: int = 0
var _badges: Control
var _cam: Camera3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	_tracks = TrackCatalog.all()
	_cars = CarCatalog.all()
	var web := WebBridge.new()
	add_child(web)
	Loc.lang = Loc.resolve(web.query_param("lang"), SaveService.option("lang_en", false))
	if not GameConfig.query_applied and (web.query_param("track") != "" or web.query_param("car") != "" or web.query_param("s") != "" or web.query_param("dir") != ""):
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	if not GameConfig.versus_restored:
		GameConfig.versus_restored = true
		GameConfig.set_mode_index(clampi(SaveService.number("versus", 0), 0, Rival.LEVELS.size() + 4))
	for i in _tracks.size():
		if _tracks[i]["id"] == GameConfig.track_id:
			_track_i = i
	for i in _cars.size():
		if _cars[i]["id"] == GameConfig.car_id:
			_car_i = i
	_build_showroom()
	_build_ui()
	# Medal dots sit on top of the course buttons (the buttons' own backgrounds would hide _draw output).
	_badges = Control.new()
	_badges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_badges.draw.connect(_draw_badges)
	add_child(_badges)
	# Same backing loop as in the race (browsers start audio on the first tap / key press).
	if SaveService.option("music", true) and DisplayServer.get_name() != "headless" and ResourceLoader.exists("res://game/assets/audio/music.res"):
		var music := AudioStreamPlayer.new()
		music.stream = load("res://game/assets/audio/music.res")
		music.volume_db = -22.0
		add_child(music)
		music.play()
	_select_track(_track_i)
	_select_car(_car_i)
	ScreenFit.apply(get_tree())
	get_viewport().size_changed.connect(func() -> void:
		ScreenFit.apply(get_tree())
		_layout())
	_layout()


# ---------- 3D showroom ----------
func _build_showroom() -> void:
	var holder := SubViewportContainer.new()
	holder.name = "Showroom"
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.038, 0.045)
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = TrackBuilder.ph("sky_day.jpg")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, -50, 0)
	key.light_energy = 1.5
	_vp.add_child(key)
	# Cool rim light from behind-left so the roofline and shoulders separate from the dark backdrop.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 150, 0)
	rim.light_energy = 1.1
	rim.light_color = Color(0.62, 0.78, 1.0)
	_vp.add_child(rim)
	# Accent ring on the turntable edge.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.06
	torus.outer_radius = 4.14
	torus.rings = 64
	torus.ring_segments = 6
	ring.mesh = torus
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = ACCENT
	ring.material_override = rm
	ring.position.y = 0.01
	_vp.add_child(ring)
	var floor_mesh := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 4.2
	disc.bottom_radius = 4.2
	disc.height = 0.06
	disc.radial_segments = 48
	floor_mesh.mesh = disc
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.045, 0.047, 0.052)
	fm.roughness = 0.9
	fm.metallic = 0.0
	floor_mesh.material_override = fm
	floor_mesh.position.y = -0.03
	_vp.add_child(floor_mesh)
	_turntable = Node3D.new()
	_vp.add_child(_turntable)
	var cam := Camera3D.new()
	_cam = cam
	cam.fov = 38.0
	cam.position = Vector3(0.0, 1.45, 6.7)
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.55, 0), Vector3.UP)


func _process(delta: float) -> void:
	if _turntable != null:
		_turntable.rotation.y += delta * 0.45


# ---------- UI ----------
func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(1, 1, 1, 0.06)
	normal.content_margin_left = 18
	normal.set_border_width_all(0)
	normal.border_width_left = 4
	normal.border_color = Color(1, 1, 1, 0.18)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85)
	pressed.border_color = Color.WHITE
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", pressed)   # selected = disabled look
	b.add_theme_color_override("font_disabled_color", Color.WHITE)
	add_child(b)
	return b


func _build_ui() -> void:
	for i in _tracks.size():
		var b := _button(Loc.t(_tracks[i]["name"]), 24)
		b.pressed.connect(_select_track.bind(i))
		_track_buttons.append(b)
	for i in _cars.size():
		var b := _button(_cars[i]["name"], 24)
		b.pressed.connect(_select_car.bind(i))
		_car_buttons.append(b)
	_dir_button = _button("", 18)
	_dir_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dir_button.pressed.connect(func() -> void:
		GameConfig.reverse = not GameConfig.reverse
		_select_track(_track_i))
	# Time attack alone, or against a computer-driven car at one of three paces.
	_mode_button = _button("", 20)
	_mode_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_button.pressed.connect(func() -> void:
		GameConfig.set_mode_index(GameConfig.mode_index() + 1)
		SaveService.set_number("versus", GameConfig.mode_index())
		_layout())
	_lang_button = _button("EN" if Loc.lang != "en" else Loc.NAME_ZH, 22)
	_lang_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lang_button.pressed.connect(func() -> void:
		SaveService.set_option("lang_en", Loc.lang != "en")
		Loc.lang = "en" if Loc.lang != "en" else "zh"
		get_tree().reload_current_scene())
	# Takes the next free cell of the course grid.
	_random_button = _button(Loc.t("RANDOM"), 20)
	_random_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_random_button.pressed.connect(func() -> void:
		_select_track(GameConfig.random_other_index(_tracks.size(), _track_i, randi())))
	_clear_button = _button(Loc.t("CLEAR RECORDS"), 20)
	_clear_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clear_button.pressed.connect(_on_clear_pressed)
	_start = _button(Loc.t("START"), 40)
	_start.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = ACCENT
	st.set_corner_radius_all(4)
	_start.add_theme_stylebox_override("normal", st)
	var sth := st.duplicate() as StyleBoxFlat
	sth.bg_color = ACCENT.lightened(0.15)
	_start.add_theme_stylebox_override("hover", sth)
	_start.add_theme_stylebox_override("pressed", sth)
	_start.pressed.connect(_on_start)


func _layout() -> void:
	var vp := size
	var col_w := clampf(vp.x * 0.25, 280.0, 360.0)
	var top := _top()
	var en_size := 24
	for i in _track_buttons.size():
		# Clip first: a button's minimum size follows its text, so placing it before clipping lets a
		# long English name push the button past its cell.
		_track_buttons[i].clip_text = true
		_track_buttons[i].text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cell := _track_rect(i)
		var left := 18.0 if _track_cols() == 1 else 10.0
		var room := cell.size.x - left - 52.0 - 4.0
		var label := Loc.t(_tracks[i]["name"])
		if _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > room:
			label = label.get_slice(" ", 0)       # long English name in a narrow cell: first word only
		_track_buttons[i].text = label
		_track_buttons[i].add_theme_font_size_override("font_size", fit_font_size(_font, label, room, 24, 12))
		if Loc.lang == "en":
			en_size = mini(en_size, fit_font_size(_font, label, room, 24, 12))
		for sn: String in ["normal", "hover", "pressed", "disabled"]:      # keep the name clear of the medal dots
			var sb := _track_buttons[i].get_theme_stylebox(sn) as StyleBoxFlat
			sb.content_margin_right = 52.0
			sb.content_margin_left = 18.0 if _track_cols() == 1 else 10.0
		_place(_track_buttons[i], cell)
	if Loc.lang == "en":                    # English names differ a lot in length: one size for the whole list
		for b: Button in _track_buttons:
			b.add_theme_font_size_override("font_size", en_size)
	for i in _car_buttons.size():
		_place(_car_buttons[i], Rect2(vp.x - col_w - 28, top + i * 84, col_w, 74))
	var start_w := minf(340.0, vp.x - 2.0 * col_w - 76.0)
	_place(_start, Rect2(vp.x * 0.5 - start_w * 0.5, vp.y - 108, start_w, 80))
	_mode_button.text = mode_label(GameConfig.versus, GameConfig.traffic, GameConfig.chase, GameConfig.chase_lead)
	_mode_button.add_theme_font_size_override("font_size", fit_font_size(_font, _mode_button.text, start_w - 36.0, 20, 11))
	for sn: String in ["normal", "hover"]:           # lit while a rival is selected
		(_mode_button.get_theme_stylebox(sn) as StyleBoxFlat).border_color = ACCENT if GameConfig.mode_index() > 0 else Color(1, 1, 1, 0.18)
	_place(_mode_button, Rect2(vp.x * 0.5 - start_w * 0.5, vp.y - 108 - 58, start_w, 50))
	# Direction lives in the top bar: the row it used to take under the course card goes to the list,
	# which keeps the course buttons a comfortable touch size as courses are added.
	_place(_dir_button, Rect2(vp.x - 28 - 130 - 12 - 210 - 12 - 196, 4, 196, 56))
	_place(_lang_button, Rect2(vp.x - 28 - 130, 4, 130, 56))
	_place(_random_button, _track_rect(_tracks.size()))
	_random_button.add_theme_font_size_override("font_size", fit_font_size(_font, _random_button.text, _track_rect(_tracks.size()).size.x - 16.0, 24, 12))
	for sn: String in ["normal", "hover", "pressed", "disabled"]:      # the default right margin is for wide buttons
		var rsb := _random_button.get_theme_stylebox(sn) as StyleBoxFlat
		rsb.content_margin_left = 6.0
		rsb.content_margin_right = 6.0
	_place(_clear_button, Rect2(vp.x - 28 - 130 - 12 - 210, 4, 210, 56))
	var show := get_node_or_null("Showroom") as Control
	if show != null:
		if ScreenFit.is_tall_canvas(vp):
			_place(show, Rect2(0, 70, vp.x, _top() - 118.0))      # stacked: car on top, lists underneath
		else:
			_place(show, Rect2(col_w + 40, 70, vp.x - 2.0 * col_w - 80, vp.y - 190))
		if _cam != null:
			var sr := show.size
			_cam.fov = ScreenFit.fov_for_aspect(38.0, sr.x / maxf(sr.y, 1.0))
	queue_redraw()
	if _badges != null:
		_badges.queue_redraw()


## Vertical spacing of the course buttons: the list, the course card and the direction button have to
## fit in the left column whatever the number of courses.
func _track_pitch() -> float:
	return minf(84.0, (size.y - _top() - 6.0 - 180.0 - 20.0) / maxf(_track_rows(), 1.0))


## More than four courses go in two columns so every button stays a comfortable touch target
## (one column of six would be 27 CSS px high on a phone).
func _track_cols() -> int:
	return 2 if _tracks.size() > 4 else 1


func _track_rows() -> int:
	return int(ceil((_tracks.size() + 1) / float(_track_cols())))   # + 1: the RANDOM cell


func _track_rect(i: int) -> Rect2:
	var col_w := clampf(size.x * 0.25, 280.0, 360.0)
	var cols := _track_cols()
	var w := (col_w - 8.0 * (cols - 1)) / cols
	return Rect2(28.0 + (i % cols) * (w + 8.0), _top() + (i / cols) * _track_pitch(), w, _track_pitch() - 10.0)


## Y where the two lists start. On a tall canvas (opened foldable held upright) the showroom takes
## the band above them instead of the middle column.
func _top() -> float:
	if ScreenFit.is_tall_canvas(size):
		return 118.0 + clampf(size.y - 118.0 - 6.0 * 84.0 - 180.0 - 120.0, 200.0, 460.0)
	return 118.0


## Clearing records cannot be undone, so it takes two presses within 4 s.
func _on_clear_pressed() -> void:
	var now := Time.get_ticks_msec()
	if _clear_armed_ms == 0 or now - _clear_armed_ms > 4000:
		_clear_armed_ms = now
		_clear_button.text = Loc.t("TAP AGAIN TO CLEAR")
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(_clear_button) and _clear_armed_ms == now:
				_clear_armed_ms = 0
				_clear_button.text = Loc.t("CLEAR RECORDS"))
		return
	_clear_armed_ms = 0
	SaveService.clear_records()
	GhostRun.wipe_all()
	_clear_button.text = Loc.t("RECORDS CLEARED")
	queue_redraw()
	if _badges != null:
		_badges.queue_redraw()


## Largest font size from `max_size` down to `min_size` at which `text` fits in `width` px
## (`min_size` if nothing fits: the button then trims with an ellipsis).
static func fit_font_size(font: Font, text: String, width: float, max_size: int, min_size: int) -> int:
	var fs := max_size
	while fs > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


static func _place(c: Control, r: Rect2) -> void:
	c.position = r.position
	c.size = r.size


func _select_track(i: int) -> void:
	_track_i = i
	GameConfig.track_id = _tracks[i]["id"]
	for k in _track_buttons.size():
		_track_buttons[k].disabled = k == i
	var path := TrackCatalog.build_path(_tracks[i], GameConfig.reverse)
	if _dir_button != null:
		_dir_button.text = Loc.t("DIRECTION:  REVERSE" if GameConfig.reverse else "DIRECTION:  FORWARD")
		_dir_button.add_theme_font_size_override("font_size", fit_font_size(_font, _dir_button.text, 196.0 - 36.0, 18, 11))
	_track_len = path.length
	_corners = 0
	for seg: Array in _tracks[i]["segments"]:
		if seg[0] != "S":
			_corners += 1
	var mn := Vector2(INF, INF)
	var mx := -mn
	for p in path.positions:
		mn = mn.min(Vector2(p.x, p.z))
		mx = mx.max(Vector2(p.x, p.z))
	var span := maxf(mx.x - mn.x, mx.y - mn.y)
	var off := (Vector2(span, span) - (mx - mn)) * 0.5
	_map_pts.clear()
	for k in range(0, path.count(), 3):
		_map_pts.append((Vector2(path.positions[k].x, path.positions[k].z) - mn + off) / span)
	queue_redraw()


func _select_car(i: int) -> void:
	_car_i = i
	GameConfig.car_id = _cars[i]["id"]
	for k in _car_buttons.size():
		_car_buttons[k].disabled = k == i
	for c in _turntable.get_children():
		c.queue_free()
	var holder := Node3D.new()
	_turntable.add_child(holder)
	CarVisualBuilder.build_visual(holder, CarCatalog.make_spec(_cars[i]), CarCatalog.look(_cars[i]))
	queue_redraw()
	if _badges != null:
		_badges.queue_redraw()


static func mode_label(versus: int, traffic: bool = false, chase: bool = false, lead: bool = false) -> String:
	if GameConfig.rally and versus == 0 and not traffic and not chase:
		return Loc.t("MODE:  RALLY")
	if chase:
		return Loc.t("MODE:  LEAD" if lead else "MODE:  CHASE")
	if traffic:
		return Loc.t("MODE:  TRAFFIC")
	return Loc.t("MODE:  TIME ATTACK" if versus <= 0 else "MODE:  VS CPU  %s" % Rival.level(versus)["name"])


func _on_start() -> void:
	GameConfig.rally_seed = 0             # a fresh stage every time the rally is started from the menu
	get_tree().change_scene_to_file(GAME_SCENE)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			_on_start()
		elif key == KEY_UP or key == KEY_DOWN:
			_select_track(posmod(_track_i + (1 if key == KEY_DOWN else -1), _tracks.size()))
		elif key == KEY_R:
			_dir_button.pressed.emit()
		elif key == KEY_V:
			_mode_button.pressed.emit()
		elif key == KEY_LEFT or key == KEY_RIGHT:
			_select_car(posmod(_car_i + (1 if key == KEY_RIGHT else -1), _cars.size()))


# ---------- drawing ----------
func _draw() -> void:
	var vp := size
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.035, 0.038, 0.045))
	draw_rect(Rect2(0, 0, vp.x, 64), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(0, 64, vp.x, 3), ACCENT)
	_text("TOUGE RUN", Vector2(28, 46), 36, Color.WHITE)
	if vp.x >= 1000.0:                       # on a narrow canvas the top-bar buttons need that space
		_text(Loc.t("TRAFFIC" if GameConfig.traffic else ("TIME ATTACK" if GameConfig.versus == 0 else "VS CPU")), Vector2(270, 44), 18, Color(1, 1, 1, 0.55))
	var col_w := clampf(vp.x * 0.25, 280.0, 360.0)
	_text(Loc.t("COURSE"), Vector2(28, _top() - 14.0), 16, Color(1, 1, 1, 0.5))
	_text(Loc.t("CAR"), Vector2(vp.x - col_w - 28, _top() - 14.0), 16, Color(1, 1, 1, 0.5))

	# track card
	var ty := _top() + _track_rows() * _track_pitch() + 6
	var map := Rect2(28, ty, 134, 134)
	draw_rect(map, Color(1, 1, 1, 0.05))
	if _map_pts.size() > 1:
		var pts := PackedVector2Array()
		var inner := map.grow(-12)
		for p in _map_pts:
			pts.append(inner.position + p * inner.size)
		draw_polyline(pts, Color.WHITE, 3.0, true)
		draw_circle(pts[0], 5.0, Color(0.3, 0.9, 0.4))
		draw_circle(pts[pts.size() - 1], 5.0, ACCENT)
	var tx := map.end.x + 16
	_text("%.2f km" % (_track_len / 1000.0), Vector2(tx, ty + 28), 26, Color.WHITE)
	_text(Loc.t("%d corners") % _corners, Vector2(tx, ty + 56), 18, Color(1, 1, 1, 0.75))
	var blurb := Loc.t(String(_tracks[_track_i]["blurb"]))
	_text(blurb, Vector2(tx, ty + 84), fit_font_size(_font, blurb, 28.0 + col_w - tx, 15, 10), Color(1, 1, 1, 0.6))
	var best := SaveService.best_ms(TrackCatalog.run_key(_tracks[_track_i], GameConfig.reverse), _cars[_car_i]["id"])
	_text(Loc.t("BEST"), Vector2(tx, ty + 108), 14, Color(1, 1, 1, 0.5))
	_text(SaveService.format_ms(best), Vector2(tx, ty + 132), 22, Color(1.0, 0.86, 0.3))
	var pace := Medals.pace_ms(TrackCatalog.run_key(_tracks[_track_i], GameConfig.reverse))
	var medal := Medals.rank_for(best, pace)
	var goal := Medals.next_rank(medal)
	if medal > 0:
		draw_circle(Vector2(tx + 118, ty + 124), 8.0, Medals.COLORS[medal])
	if goal > 0 and pace > 0:
		_text("%s %s" % [Loc.t(Medals.NAMES[goal]), SaveService.format_ms(Medals.target_ms(goal, pace))], Vector2(tx, ty + 152), 13, Medals.COLORS[goal])
	var drift_best := SaveService.best_drift(TrackCatalog.run_key(_tracks[_track_i], GameConfig.reverse), _cars[_car_i]["id"])
	if drift_best > 0:
		_text(Loc.t("DRIFT BEST  %d") % drift_best, Vector2(tx, ty + 172), 13, Color(1.0, 0.8, 0.15))

	# car card
	var cx := vp.x - col_w - 28
	var cy := _top() + _cars.size() * 84 + 14
	_text(Loc.t(String(_cars[_car_i]["tag"])), Vector2(cx, cy + 6), 17, Color(1, 1, 1, 0.75))
	var stats := CarCatalog.stats(_cars[_car_i])
	var row := 0
	for label: String in stats:
		var y := cy + 30 + row * 26
		_text(Loc.t(label), Vector2(cx, y + 12), 15, Color(1, 1, 1, 0.6))
		draw_rect(Rect2(cx + 76, y, col_w - 76, 12), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(cx + 76, y, (col_w - 76) * float(stats[label]), 12), Color.WHITE)
		row += 1
	_text(Loc.t("Enter / START to drive   -   arrows change course / car"), Vector2(vp.x * 0.5 - 220, vp.y - 14), 14, Color(1, 1, 1, 0.4))


func _text(s: String, baseline: Vector2, fs: int, col: Color) -> void:
	draw_string(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Records at a glance: two dots per course (forward, reverse) for the selected car, filled in the
## medal colour that car has earned there, hollow when it has none yet.
func _draw_badges() -> void:
	var col_w := clampf(size.x * 0.25, 280.0, 360.0)
	for k in 2:
		_badges.draw_string(_font, Vector2(28 + col_w - 49 + k * 22, _top() - 12.0), Loc.t("F" if k == 0 else "R"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.45))
	for i in _tracks.size():
		var r := _track_rect(i)
		for k in 2:
			var key := TrackCatalog.run_key(_tracks[i], k == 1)
			var rank := Medals.rank_for(SaveService.best_ms(key, _cars[_car_i]["id"]), Medals.pace_ms(key))
			var c := Vector2(r.end.x - 42.0 + k * 22.0, r.get_center().y)
			if rank > 0:
				_badges.draw_circle(c, 8.0, Medals.COLORS[rank])
			else:
				_badges.draw_arc(c, 7.0, 0.0, TAU, 20, Color(1, 1, 1, 0.22), 1.5, true)
