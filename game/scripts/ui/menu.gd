extends Control
## Front end, one step per page like a console racing game:
##   TITLE -> MAIN -> quick race, or MODE -> CAR (showroom) -> COURSE -> race
## SETTINGS hangs off MAIN. BACK (or Esc) goes one page back. The endless rally has no course page.
## Deep link: ?track=TRK-02&car=drift (or any ?s=) skips straight into the game.

const GAME_SCENE := "res://game/scenes/boot/main.tscn"
const ACCENT := Color(0.86, 0.12, 0.1)
const AMBER := Color(0.95, 0.64, 0.07)       ## the road's centre line: the menu's second colour
const INK := Color(0.045, 0.055, 0.075)      ## asphalt at dusk: panels and scrims
const CAR_PITCH := 88.0                      ## row pitch of the car grid (2026-11-24: 76 gave 36 px tall buttons on a landscape phone)
const CAR_STAT_PITCH := 20.0                 ## figure rows under the car list (car page)
const SLANT := 0.14                          ## every plate leans like a racing number board
const BACKDROP_THEME := "mountain"            ## clear day: blue sky and clouds for the paint and glass to mirror
const BACKDROP_SEED := 77
const BACKDROP_S := 250.0                    ## metres along the backdrop road where the car is parked
const PARK_YAW := 0.62                       ## parked across the lane, nose towards the camera side

enum Page { TITLE, MAIN, MODE, CAR, COURSE, SETTINGS, LEVEL, LOBBY }
## Mode page entries, in GameConfig.set_mode_index order: [name, one-line description].
const MODES: Array = [
	["TIME ATTACK", "Alone against the clock"],
	["VS CPU  EASY", "Side by side start, first to the flag"],
	["VS CPU  NORMAL", "Side by side start, first to the flag"],
	["VS CPU  HARD", "Side by side start, first to the flag"],
	["TRAFFIC", "Weave through ordinary traffic"],
	["CHASE BATTLE (CHASER)", "Rival starts ahead: catch it"],
	["CHASE BATTLE (LEADER)", "Rival hunts you: stay in front"],
	["ENDLESS RALLY", "Random road, no finish: go as far as you can"],
	["DRIFT ATTACK", "Score by sliding: reach the medal points before time runs out"],
	["ONLINE BATTLE", "Two players in one room: first in is PLAYER 1"],
]
const ONLINE_ENTRY := 9                     ## mode-page entry of the two-player room (not a GameConfig mode index)
## What the mode page lists: one entry per kind of game, as a GameConfig mode index. Racing the
## computer is ONE entry (index 1); its three levels are chosen on the next page.
const MODE_MENU: Array[int] = [0, 1, 4, 5, 6, 7, 8, 9]
const VS_ENTRY := ["VS CPU", "Side by side start, first to the flag"]
const LEVEL_NOTES: Array[String] = ["Slower rival: learn the course", "An even fight", "Fast rival: only a clean run wins"]
const PAGE_TITLES: Array = ["", "MAIN MENU", "SELECT MODE", "SELECT CAR", "SELECT COURSE", "SETTINGS", "SELECT DIFFICULTY", "ONLINE ROOM"]

var page: int = Page.TITLE
var _back: Button
var _main_buttons: Array[Button] = []
var _mode_buttons: Array[Button] = []
var _level_buttons: Array[Button] = []
var _paint_buttons: Array[Button] = []      ## colour swatches of the selected car (car page)
const MAX_PAINTS := 5
var _set_buttons: Array[Button] = []
var _music: AudioStreamPlayer
var _font: Font
var _tracks: Array = []
var _cars: Array = []
var _track_i: int = 0
var _car_i: int = 0
var _track_buttons: Array[Button] = []
var _car_buttons: Array[Button] = []
var _map_pts: PackedVector2Array = PackedVector2Array()      ## the road raced (map units 0..1)
var _map_all: PackedVector2Array = PackedVector2Array()      ## the whole road of the course, long version included (drawn faint)
var _track_len: float = 0.0
var _corners: int = 0
var _turntable: Node3D
var _vp: SubViewport
var _start: Button
var _dir_button: Button
var _len_button: Button
var _lang_button: Button
var _clear_button: Button
var _random_button: Button
var _clear_armed_ms: int = 0
var _badges: Control
var _cam: Camera3D
var _spot: Vector3 = Vector3.ZERO
var _spot_fwd: Vector3 = Vector3.FORWARD
var _swing: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = ThemeDB.fallback_font
	_tracks = TrackCatalog.all()
	_cars = CarCatalog.all()
	var web := WebBridge.new()
	add_child(web)
	Loc.lang = Loc.resolve(web.query_param("lang"), SaveService.option("lang_en", false))
	var day := web.query_param("daily")
	if not GameConfig.query_applied and GameConfig.valid_daily_date(day):
		GameConfig.start_daily(day, web.query_param("target"))
		_on_start.call_deferred()
		return
	if not GameConfig.query_applied and (web.query_param("track") != "" or web.query_param("car") != "" or web.query_param("s") != "" or web.query_param("dir") != ""):
		# deep link: fetch that course / car first (the race reads the same query)
		var q_track := web.query_param("track")
		var tid := q_track if q_track != "" else GameConfig.track_id
		var cid := web.query_param("car") if web.query_param("car") != "" else GameConfig.car_id
		GameConfig.track_id = tid
		GameConfig.car_id = cid
		GameConfig.reverse = web.query_param("dir") == "rev"
		if web.query_param("vs").is_valid_int():
			GameConfig.versus = clampi(web.query_param("vs").to_int(), 0, Rival.LEVELS.size())
		if web.query_param("chase") in ["1", "2"]:
			GameConfig.versus = GameConfig.LEAD_LEVEL if web.query_param("chase") == "2" else GameConfig.CHASE_LEVEL
		_on_start.call_deferred()
		return
	if not GameConfig.versus_restored:
		GameConfig.versus_restored = true
		GameConfig.set_mode_index(clampi(SaveService.number("versus", 0), 0, Rival.LEVELS.size() + 5))
	for i in _tracks.size():
		if _tracks[i]["id"] == String(TrackCatalog.get_def(GameConfig.track_id).get("base", GameConfig.track_id)):
			_track_i = i
	GameConfig.long_course = TrackCatalog.get_def(GameConfig.track_id).has("base")
	for i in _cars.size():
		if _cars[i]["id"] == GameConfig.car_id:
			_car_i = i
	ControlPrefs.load_saved()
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
		_music = AudioStreamPlayer.new()
		_music.stream = load("res://game/assets/audio/music.res")
		_music.volume_db = -22.0
		add_child(_music)
		_music.play()
	_select_track(_track_i)
	_select_car(_car_i)
	ScreenFit.apply(get_tree())
	get_viewport().size_changed.connect(func() -> void:
		ScreenFit.apply(get_tree())
		_layout())
	set_page(GameConfig.menu_page)


# ---------- 3D showroom ----------
func _build_showroom() -> void:
	var holder := SubViewportContainer.new()
	holder.name = "Showroom"
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.show_behind_parent = true          # the menu's own drawing (scrims, bars, cards) goes over the scene
	add_child(holder)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_vp)
	# The backdrop is a real stretch of mountain road (the endless-rally generator lays it),
	# with the selected car parked across it.
	var theme := TrackTheme.get_theme(BACKDROP_THEME)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PanoramaSkyMaterial.new()
	sm.panorama = TrackBuilder.ph(theme["sky"])
	sm.energy_multiplier = float(theme["sky_energy"])
	CarVisualBuilder.set_environment(theme, sm.panorama)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(theme["ambient_energy"]) * 0.8      # a little less fill than in the race: more shape on the parked car
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 8.0
	env.tonemap_exposure = float(theme["exposure"])
	env.fog_enabled = true
	env.fog_light_color = theme["fog_color"]
	env.fog_density = float(theme["fog_density"]) * 1.5
	env.fog_sky_affect = 0.0
	env.fog_sun_scatter = float(theme["sun_scatter"])
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var phone := OS.has_feature("web_ios") or OS.has_feature("web_android") or DisplayServer.is_touchscreen_available()
	var key := DirectionalLight3D.new()
	key.rotation_degrees = theme["sun_euler"]
	key.light_energy = float(theme["sun_energy"])
	key.light_color = theme["sun_color"]
	key.shadow_enabled = not phone
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 60.0
	key.shadow_bias = 0.06
	key.shadow_normal_bias = 1.5
	key.shadow_blur = 1.2
	_vp.add_child(key)
	# Cool rim light so the roofline separates from the trees.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 150, 0)
	rim.light_energy = 0.5
	rim.light_color = Color(0.62, 0.78, 1.0)
	_vp.add_child(rim)
	_turntable = Node3D.new()
	_vp.add_child(_turntable)
	var stage := RallyStage.new()
	stage.name = "Backdrop"
	_vp.add_child(stage)
	stage.setup(theme, BACKDROP_SEED)
	if phone:
		stage.set_shade(0.2)
	var path := stage.path
	var i := 0
	while i < path.count() - 4 and path.distance_at(i) < BACKDROP_S:
		i += 1
	_spot = path.positions[i]
	_spot_fwd = (path.positions[i + 3] - path.positions[i]).normalized()
	var road := Basis.looking_at(_spot_fwd, Vector3.UP)
	_turntable.transform = Transform3D(road.rotated(road.y, PARK_YAW), _spot + road.y * 0.02)
	# Sun from the camera's side of the road, so the paint facing the player is lit and the shadow falls behind the car.
	key.look_at_from_position(_spot + _spot_fwd * 8.0 + _spot_fwd.cross(Vector3.UP).normalized() * 6.0 + Vector3.UP * 7.5, _spot, Vector3.UP)
	var cam := Camera3D.new()
	_cam = cam
	cam.fov = 38.0
	_vp.add_child(cam)
	_aim_camera()


## The camera swings slowly from side to side in front of the car, staying between the guard rails.
func _aim_camera() -> void:
	if _cam == null:
		return
	var a := sin(_swing) * 0.5
	var right := _spot_fwd.cross(Vector3.UP).normalized()
	_cam.global_position = _spot + (_spot_fwd * cos(a) + right * sin(a)) * 6.9 + Vector3.UP * 1.35
	_cam.look_at(_spot + Vector3.UP * 0.6, Vector3.UP)


func _process(delta: float) -> void:
	_swing += delta * 0.22
	_aim_camera()
	if GameConfig.online:
		_lobby_tick()
	if page == Page.TITLE and _badges != null:
		_badges.queue_redraw()                  # blinking prompt


# ---------- UI ----------
func _button(text: String, size: int, stepper: bool = false) -> Button:
	var b: Button = AssistStepper.new() if stepper else Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", size)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.1, 0.115, 0.15, 0.84)
	normal.skew = Vector2(SLANT, 0.0)
	normal.content_margin_left = 18
	normal.set_border_width_all(0)
	normal.border_width_left = 4
	normal.border_color = Color(1, 1, 1, 0.18)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.17, 0.19, 0.24, 0.92)
	hover.border_color = AMBER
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
	_len_button = _button("", 18)
	_len_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_len_button.pressed.connect(func() -> void:
		GameConfig.long_course = not GameConfig.long_course
		_select_track(_track_i))
	_back = _button(Loc.t("BACK"), 22)
	_back.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back.pressed.connect(go_back)
	var quick := _primary_button(Loc.t("QUICK PLAY"), 34)
	quick.focus_mode = Control.FOCUS_ALL
	quick.pressed.connect(_quick_play)
	_main_buttons.append(quick)
	for def: Array in [["CUSTOM RACE", Page.MODE], ["SETTINGS", Page.SETTINGS]]:
		var mb := _button(Loc.t(def[0]), 34)
		mb.alignment = HORIZONTAL_ALIGNMENT_CENTER
		mb.focus_mode = Control.FOCUS_ALL
		mb.pressed.connect(set_page.bind(int(def[1])))
		_main_buttons.append(mb)
	var daily := _button(Loc.t("DAILY RALLY"), 34)
	daily.alignment = HORIZONTAL_ALIGNMENT_CENTER
	daily.focus_mode = Control.FOCUS_ALL
	daily.pressed.connect(func() -> void:
		GameConfig.start_daily(GameConfig.today_in_macau())
		_on_start())
	_main_buttons.append(daily)
	for mi: int in MODE_MENU:
		var b := _button(Loc.t(_mode_entry(mi)[0]), 24)
		b.pressed.connect(_pick_mode.bind(mi))
		_mode_buttons.append(b)
	for i in Rival.LEVELS.size():
		var lb := _button(Loc.t(String(Rival.LEVELS[i]["name"])), 30)
		lb.pressed.connect(_pick_level.bind(i + 1))
		_level_buttons.append(lb)
	# Settings: the same choices as the in-race pause menu, reachable before driving.
	_lang_button = _button("", 22)
	_lang_button.pressed.connect(func() -> void:
		SaveService.set_option("lang_en", Loc.lang != "en")
		Loc.lang = "en" if Loc.lang != "en" else "zh"
		get_tree().reload_current_scene())
	_set_buttons.append(_lang_button)
	for key: String in ["music", "quality", "easy", "auto_gas", "auto_brake", "steer_assist", "drift_assist", "steer_sense", "tilt", "tilt_level", "corner_cues", "brake_test"]:
		var sb := _button("", 22, key in ["auto_brake", "steer_assist"])
		if sb is AssistStepper:
			(sb as AssistStepper).level_changed.connect(func(level: int) -> void: _toggle_setting(key, level))
		else:
			sb.pressed.connect(_toggle_setting.bind(key))
		sb.set_meta("key", key)
		_set_buttons.append(sb)
	# Takes the next free cell of the course grid.
	_random_button = _button(Loc.t("RANDOM"), 20)
	_random_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_random_button.pressed.connect(func() -> void:
		_select_track(GameConfig.random_other_index(_tracks.size(), _track_i, randi())))
	for i in MAX_PAINTS:
		var pb := Button.new()
		pb.focus_mode = Control.FOCUS_NONE
		pb.pressed.connect(_pick_paint.bind(i))
		add_child(pb)
		_paint_buttons.append(pb)
	_clear_button = _button(Loc.t("CLEAR RECORDS"), 22)
	_clear_button.pressed.connect(_on_clear_pressed)
	_set_buttons.append(_clear_button)
	_start = _primary_button(Loc.t("START"), 40)
	_start.pressed.connect(advance)
	_build_lobby()


func _primary_button(label: String, font_size: int) -> Button:
	var b := _button(label, font_size)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = ACCENT
	st.skew = Vector2(SLANT, 0.0)
	st.border_width_bottom = 5
	st.border_color = AMBER
	b.add_theme_stylebox_override("normal", st)
	var sth := st.duplicate() as StyleBoxFlat
	sth.bg_color = ACCENT.lightened(0.15)
	b.add_theme_stylebox_override("hover", sth)
	b.add_theme_stylebox_override("pressed", sth)
	return b


## Show one page: only its own controls are visible.
func set_page(p: int) -> void:
	page = clampi(p, Page.TITLE, Page.LOBBY)
	if page == Page.LOBBY and not GameConfig.online:
		page = Page.MODE
	var link := NetLink.ensure(get_tree()) if GameConfig.online and page == Page.LOBBY else NetLink.get_link(get_tree())
	if link != null:
		# the room list listens to every room; in a room, the car and course pages keep the seat
		var keep := GameConfig.online and (page == Page.LOBBY or (link.is_open() and (page == Page.CAR or page == Page.COURSE)))
		if not keep:
			link.leave()
		link.watch(GameConfig.online and page == Page.LOBBY and not link.is_open())
	GameConfig.menu_page = page
	for b: Button in _track_buttons:
		b.visible = page == Page.COURSE
	_random_button.visible = page == Page.COURSE
	_dir_button.visible = page == Page.COURSE
	_len_button.visible = page == Page.COURSE
	for b: Button in _car_buttons:
		b.visible = page == Page.CAR
	for b: Button in _main_buttons:
		b.visible = page == Page.MAIN
	for b: Button in _mode_buttons:
		b.visible = page == Page.MODE
	for b: Button in _level_buttons:
		b.visible = page == Page.LEVEL
	_refresh_paints()
	for b: Button in _set_buttons:
		b.visible = page == Page.SETTINGS
	_back.visible = page != Page.TITLE
	_start.visible = page == Page.CAR or page == Page.COURSE
	if page == Page.CAR:
		_prefetch_beside(_car_i)
	_prefetch_course()
	_start.text = Loc.t("START" if page == Page.COURSE or GameConfig.rally else "NEXT")
	if (page == Page.COURSE or page == Page.CAR) and GameConfig.online:
		_start.text = Loc.t("DONE")
	_refresh_lobby()
	var show := get_node_or_null("Showroom") as Control
	if show != null:
		show.visible = true
	_refresh_settings()
	_layout()


func go_back() -> void:
	match page:
		Page.MAIN:
			set_page(Page.TITLE)
		Page.MODE, Page.SETTINGS:
			set_page(Page.MAIN)
		Page.LEVEL:
			set_page(Page.MODE)
		Page.CAR:
			if GameConfig.online and _in_room():
				set_page(Page.LOBBY)
			else:
				set_page(Page.LEVEL if _plain_versus() else Page.MODE)
		Page.COURSE:
			set_page(Page.LOBBY if GameConfig.online and _in_room() else Page.CAR)
		Page.LOBBY:
			var link := NetLink.get_link(get_tree())
			if link != null and link.is_open():
				link.leave()                  # out of the room, back to the room list
				link.watch(true)
				_refresh_lobby()
				_layout()
			else:
				set_page(Page.MODE)


## Racing the computer side by side (not a chase battle, which has no level to choose).
static func _plain_versus() -> bool:
	return GameConfig.versus > 0 and not GameConfig.chase


## [name, description] of a mode-page entry.
## Which mode-page entry the current mode belongs to.
static func _mode_entry_index() -> int:
	if GameConfig.online:
		return MODE_MENU.find(ONLINE_ENTRY)
	return MODE_MENU.find(1 if _plain_versus() else GameConfig.mode_index())


static func _mode_entry(mode_i: int) -> Array:
	return VS_ENTRY if mode_i == 1 else MODES[mode_i]


# ---------- online room ----------
## Room list (not in a room): one button per room slot. In a room: car / course / time / weather /
## READY buttons around a panel that shows both players, the course and the shared settings.
var _slot_buttons: Array[Button] = []
var _room_car: Button
var _room_course: Button
var _ready_button: Button
var _time_button: Button              ## also on the course page for every mode
var _weather_button: Button
var _peer_sig: String = ""            ## PLAYER 1's settings as last seen by PLAYER 2 (a change clears READY)


func _build_lobby() -> void:
	for i in NetSlots.SLOTS:
		var b := _button("", 26)
		b.pressed.connect(_enter_room.bind(i))
		_slot_buttons.append(b)
	_room_car = _button(Loc.t("CHANGE CAR"), 22)
	_room_car.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_car.pressed.connect(func() -> void: set_page(Page.CAR))
	_room_course = _button(Loc.t("CHOOSE COURSE"), 22)
	_room_course.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_room_course.pressed.connect(func() -> void: set_page(Page.COURSE))
	_ready_button = _button("", 26)
	_ready_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ready_button.pressed.connect(func() -> void:
		var link := NetLink.get_link(get_tree())
		if link != null and link.is_open():
			link.room.ready = not link.room.ready
			link.room.ready_sig = link.room.offered_sig() if link.room.ready else ""
			link.room.announce()
			_refresh_lobby())
	_time_button = _button("", 18)
	_time_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_button.pressed.connect(func() -> void:
		var k := TrackTheme.TIMES.find(GameConfig.time_of_day)
		GameConfig.time_of_day = TrackTheme.TIMES[(k + 1) % TrackTheme.TIMES.size()]
		SaveService.set_number("time_of_day", TrackTheme.TIMES.find(GameConfig.time_of_day))
		_refresh_conditions())
	_weather_button = _button("", 18)
	_weather_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_weather_button.pressed.connect(func() -> void:
		var k := TrackTheme.WEATHERS.find(GameConfig.weather)
		GameConfig.weather = TrackTheme.WEATHERS[(k + 1) % TrackTheme.WEATHERS.size()]
		SaveService.set_number("weather", TrackTheme.WEATHERS.find(GameConfig.weather))
		_refresh_conditions())
	GameConfig.time_of_day = TrackTheme.TIMES[clampi(SaveService.number("time_of_day", 0), 0, TrackTheme.TIMES.size() - 1)]
	GameConfig.weather = TrackTheme.WEATHERS[clampi(SaveService.number("weather", 0), 0, TrackTheme.WEATHERS.size() - 1)]
	_refresh_conditions()


static func time_label(t: String) -> String:
	return Loc.t({"": "TIME: COURSE DEFAULT", "day": "TIME: DAY", "dusk": "TIME: DUSK", "night": "TIME: NIGHT"}[t])


static func weather_label(w: String) -> String:
	return Loc.t({"": "WEATHER: CLEAR", "rain": "WEATHER: RAIN"}[w])


func _refresh_conditions() -> void:
	if _time_button == null:
		return
	_time_button.text = time_label(GameConfig.time_of_day)
	var snow := float(TrackTheme.get_theme(String(TrackCatalog.get_def(GameConfig.track_id)["theme"]))["frost"]) > 0.0
	_weather_button.text = Loc.t("WEATHER: SNOW") if snow else weather_label(GameConfig.weather)
	_weather_button.disabled = snow
	for b: Button in [_time_button, _weather_button]:
		b.add_theme_font_size_override("font_size", fit_font_size(_font, b.text, 196.0 - 36.0, 18, 11))
	_sync_room()


func _in_room() -> bool:
	var link := NetLink.get_link(get_tree())
	return link != null and link.is_open()


func _is_host() -> bool:
	var link := NetLink.get_link(get_tree())
	return link != null and link.is_open() and link.room.seat == NetRoom.Seat.ONE


func _enter_room(i: int) -> void:
	var link := NetLink.ensure(get_tree())
	if link.slots.state(i) in [NetSlots.State.FULL, NetSlots.State.RACING]:
		return
	link.join(i)
	_sync_room()
	_refresh_lobby()
	_layout()


## What this player brings to the room: the car, and (PLAYER 1) the course and the shared settings.
func _sync_room() -> void:
	var link := NetLink.get_link(get_tree())
	if link == null or not link.is_open():
		return
	var r := link.room
	var before := [r.car, r.paint, r.track, r.dir, r.long, r.time_of_day, r.weather]
	r.car = GameConfig.car_id
	r.paint = CarCatalog.paint_index(GameConfig.car_id)
	if r.seat != NetRoom.Seat.TWO:
		r.track = GameConfig.track_id
		r.dir = "rev" if GameConfig.reverse else ""
		r.long = GameConfig.long_course
		r.time_of_day = GameConfig.time_of_day
		r.weather = GameConfig.weather
	if before != [r.car, r.paint, r.track, r.dir, r.long, r.time_of_day, r.weather]:
		r.announce()


func _refresh_lobby() -> void:
	var in_room := _in_room()
	var host := _is_host()
	var link := NetLink.get_link(get_tree())
	var lobby := page == Page.LOBBY
	for i in _slot_buttons.size():
		var b := _slot_buttons[i]
		b.visible = lobby and not in_room
		if link != null and b.visible:
			var st := link.slots.state(i)
			var name := Loc.t("ROOM %d") % (i + 1)
			var what := ""
			match st:
				NetSlots.State.EMPTY:
					what = Loc.t("Empty: tap to open it")
				NetSlots.State.WAITING:
					var td := TrackCatalog.get_def(link.slots.track(i))
					what = Loc.t("1 / 2  waiting: tap to join") + "  ·  " + Loc.t(String(td.get("name", "")))
				NetSlots.State.FULL:
					what = Loc.t("Full")
				NetSlots.State.RACING:
					what = Loc.t("Racing")
			b.text = "%s   %s" % [name, what]
			b.disabled = st in [NetSlots.State.FULL, NetSlots.State.RACING]
			b.add_theme_font_size_override("font_size", fit_font_size(_font, b.text, b.size.x - 40.0 if b.size.x > 100.0 else 400.0, 26, 13))
	var seated := in_room and link.room.seat in [NetRoom.Seat.ONE, NetRoom.Seat.TWO]
	_room_car.visible = lobby and seated
	_room_course.visible = lobby and seated and host
	_ready_button.visible = lobby and seated and not host
	if seated and not host:
		_ready_button.text = Loc.t("CANCEL READY") if link.room.ready else Loc.t("READY")
	_time_button.visible = page == Page.COURSE and not GameConfig.rally or (lobby and seated and host)
	_weather_button.visible = _time_button.visible
	if lobby:
		_start.visible = seated and host
		_start.text = Loc.t("START RACE")
		_start.disabled = not (seated and host and link.room.peer_ready_for_current())
		_start.modulate.a = 0.45 if _start.disabled else 1.0
	else:
		_start.disabled = false
		_start.modulate.a = 1.0


## PLAYER 1, PLAYER 2 ready: race on PLAYER 1's course and settings. PLAYER 2 follows on "start".
func _online_start() -> void:
	var link := NetLink.get_link(get_tree())
	if link == null or not _is_host() or not link.room.peer_ready_for_current():
		return
	GameConfig.online_nonce = randi_range(1, 1 << 30)
	link.room.send(_start_message(GameConfig.online_nonce))
	_go_race()


static func _start_message(n: int) -> Dictionary:
	return {"t": "start", "track": GameConfig.track_id, "dir": "rev" if GameConfig.reverse else "", "long": GameConfig.long_course,
		"time": GameConfig.time_of_day, "weather": GameConfig.weather, "n": n}


func _go_race() -> void:
	var link := NetLink.get_link(get_tree())
	if link != null:
		link.watch(false)
		link.room.racing = true
		link.room.ready = false
		link.room.announce()
	GameConfig.menu_page = Page.LOBBY
	GameConfig.start_pressed_ms = Time.get_ticks_msec()
	var td := TrackCatalog.get_def(GameConfig.track_id)
	ContentPacks.go_to_race(get_tree(), GAME_SCENE, "%s  ·  %s" % [Loc.t(String(td.get("name", ""))), Loc.t("ONLINE BATTLE")])


## Every frame while online: room list, settings, READY, and PLAYER 2 following PLAYER 1 into the race.
func _lobby_tick() -> void:
	var link := NetLink.get_link(get_tree())
	if link == null:
		return
	if link.is_open():
		link.room.racing = false
		_sync_room()
		var r := link.room
		if r.seat == NetRoom.Seat.TWO and r.has_peer():
			# PLAYER 1 changed the course or a setting: READY has to be given again
			var sig := str([r.peer.get("track"), r.peer.get("dir"), r.peer.get("long"), r.peer.get("time"), r.peer.get("weather")])
			if r.ready and r.ready_sig != r.offered_sig():
				r.ready = false
				r.ready_sig = ""
				r.announce()
			_peer_sig = sig
		for e: Dictionary in link.take_events():
			# PLAYER 2 only follows a start for the settings it said READY to
			var start_sig := NetRoom.settings_sig(String(e.get("track", "")), String(e.get("dir", "")), bool(e.get("long", false)), String(e.get("time", "")), String(e.get("weather", "")))
			if e["t"] == "start" and r.seat == NetRoom.Seat.TWO and r.ready and start_sig == r.ready_sig:
				GameConfig.track_id = String(e.get("track", GameConfig.track_id))
				GameConfig.reverse = String(e.get("dir", "")) == "rev"
				GameConfig.long_course = bool(e.get("long", false))
				GameConfig.time_of_day = String(e.get("time", ""))
				GameConfig.weather = String(e.get("weather", ""))
				GameConfig.online_nonce = int(e.get("n", 0))
				_go_race()
				return
	if page == Page.LOBBY:
		var shown := [_room_car.visible, _room_course.visible, _ready_button.visible, _time_button.visible, _start.visible, _slot_buttons[0].visible]
		_refresh_lobby()
		if shown != [_room_car.visible, _room_course.visible, _ready_button.visible, _time_button.visible, _start.visible, _slot_buttons[0].visible]:
			_layout()
		if _badges != null:
			_badges.queue_redraw()


func _lobby_text(pos: Vector2, text: String, fs: int, col: Color, width: float) -> void:
	_badges.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit_font_size(_font, text, width, fs, 11), col)


func _room_panel() -> Rect2:
	var w := minf(620.0, size.x - 56.0 - 236.0)
	return Rect2(28.0, 84.0, w, minf(size.y - 84.0 - 120.0, 400.0))


func _draw_lobby() -> void:
	var link := NetLink.get_link(get_tree())
	if not _in_room():
		var hint := Loc.t("Pick a room. The first one in is PLAYER 1 and chooses the course.")
		var hw := _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_badges.draw_string(_font, Vector2(size.x * 0.5 - minf(hw, size.x - 40.0) * 0.5, 104.0), hint, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40.0, fit_font_size(_font, hint, size.x - 40.0, 20, 11), Color(1, 1, 1, 0.85))
		if link != null and link.status().ends_with(":local"):
			_badges.draw_string(_font, Vector2(28.0, size.y - 20.0), Loc.t("(test mode: only tabs of this browser can meet)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.45))
		return
	var r := link.room
	var panel := _room_panel()
	var inner := panel.size.x - 36.0
	_badges.draw_rect(panel, Color(INK.r, INK.g, INK.b, 0.9))
	_badges.draw_rect(Rect2(panel.position, Vector2(panel.size.x, 4.0)), ACCENT)
	var x := panel.position.x + 18.0
	var y := panel.position.y + 40.0
	_lobby_text(Vector2(x, y), Loc.t("ROOM %d") % (link.slot + 1), 30, AMBER, inner)
	var st := link.status()
	y += 40.0
	if st.begins_with("error"):
		_lobby_text(Vector2(x, y), Loc.t("Cannot reach the room server"), 22, Color(1.0, 0.5, 0.45), inner)
		return
	if r.seat == NetRoom.Seat.NONE or st.begins_with("connecting"):
		_lobby_text(Vector2(x, y), Loc.t("Entering the room..."), 22, Color.WHITE, inner)
		return
	if r.seat == NetRoom.Seat.FULL:
		_lobby_text(Vector2(x, y), Loc.t("This room already has two players"), 22, Color(1.0, 0.5, 0.45), inner)
		return
	# player cards
	var card_w := (inner - 12.0) * 0.5
	for s: int in [1, 2]:
		var cr := Rect2(x + (s - 1) * (card_w + 12.0), y - 8.0, card_w, 78.0)
		var mine := s == r.seat
		var present := mine or r.has_peer()
		_badges.draw_rect(cr, Color(1, 1, 1, 0.07 if present else 0.03))
		_badges.draw_rect(Rect2(cr.position, Vector2(4.0, cr.size.y)), ACCENT if s == 1 else AMBER)
		var who := Loc.t("PLAYER %d" % s) + (Loc.t("  (HOST)") if s == 1 else "") + (Loc.t("  · YOU") if mine else "")
		_lobby_text(cr.position + Vector2(14.0, 26.0), who, 20, Color.WHITE, card_w - 20.0)
		var car_id := GameConfig.car_id if mine else String(r.peer.get("car", ""))
		var line2 := String(CarCatalog.get_def(car_id)["name"]) if present else Loc.t("waiting...")
		_lobby_text(cr.position + Vector2(14.0, 50.0), line2, 17, Color(1, 1, 1, 0.8 if present else 0.45), card_w - 20.0)
		if present:
			var rdy := s == 1 or (bool(r.ready) if mine else (r.peer_ready_for_current() if r.seat == NetRoom.Seat.ONE else bool(r.peer.get("ready", false))))
			var tag := Loc.t("READY") if rdy else Loc.t("NOT READY")
			_lobby_text(cr.position + Vector2(14.0, 70.0), tag, 14, Color(0.45, 0.9, 0.5) if rdy else Color(1, 1, 1, 0.5), card_w - 20.0)
	y += 96.0
	# course and shared settings: PLAYER 1's choice, the same for both
	var src := {"track": GameConfig.track_id, "dir": "rev" if GameConfig.reverse else "", "time": GameConfig.time_of_day, "weather": GameConfig.weather}
	if r.seat == NetRoom.Seat.TWO:
		src = {"track": String(r.peer.get("track", "")), "dir": String(r.peer.get("dir", "")), "time": String(r.peer.get("time", "")), "weather": String(r.peer.get("weather", ""))}
	var td := TrackCatalog.get_def(src["track"]) if src["track"] != "" else {}
	var course := (Loc.t(String(td.get("name", ""))) + (Loc.t(" (LONG)") if td.has("base") else "")) if not td.is_empty() else "-"
	var pth: TrackPath = TrackCatalog.build_path(td, src["dir"] == "rev") if not td.is_empty() else null
	_lobby_text(Vector2(x, y), Loc.t("COURSE") + ":  " + course, 22, Color.WHITE, inner)
	y += 26.0
	if pth != null:
		var info := "%.2f km  ·  %s" % [pth.length / 1000.0, Loc.t("REVERSE") if src["dir"] == "rev" else Loc.t("FORWARD")]
		_lobby_text(Vector2(x, y), info, 16, Color(1, 1, 1, 0.7), inner)
	y += 30.0
	var snow := not td.is_empty() and float(TrackTheme.get_theme(String(td["theme"]))["frost"]) > 0.0
	var rows: Array = [[time_label(String(src["time"])), true], [Loc.t("WEATHER: SNOW") if snow else weather_label(String(src["weather"])), true],
		[Loc.t("ASSISTS: NORMAL (same for both)"), false], [Loc.t("AUTO GAS / AUTO BRAKE: OFF (same for both)"), false]]
	for row: Array in rows:
		_lobby_text(Vector2(x, y), "·  " + String(row[0]), 17, Color(1, 1, 1, 0.85) if row[1] else Color(1, 1, 1, 0.6), inner)
		y += 24.0
	y += 6.0
	var note := ""
	if not r.has_peer():
		note = Loc.t("Waiting for PLAYER 2 to join")
	elif r.seat == NetRoom.Seat.ONE:
		note = Loc.t("Both ready: press START RACE") if r.peer_ready_for_current() else Loc.t("Waiting for PLAYER 2 to get ready")
	else:
		note = Loc.t("Ready: waiting for PLAYER 1 to start") if r.ready else Loc.t("Press READY when you are set")
	if y < panel.end.y - 8.0:
		_lobby_text(Vector2(x, y), note, 19, AMBER, inner)
	if st.ends_with(":local"):
		_badges.draw_string(_font, Vector2(28.0, size.y - 20.0), Loc.t("(test mode: only tabs of this browser can meet)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.45))

## The page's main action (START / NEXT button, Enter).
func advance() -> void:
	match page:
		Page.TITLE:
			set_page(Page.MAIN)
		Page.MAIN:
			_quick_play()
		Page.MODE:
			set_page(Page.LEVEL if _plain_versus() else Page.CAR)
		Page.LEVEL:
			set_page(Page.CAR)
		Page.CAR:
			if GameConfig.online:
				set_page(Page.LOBBY)          # back to the room
			elif GameConfig.rally:
				_on_start()                   # the rally lays its own road: nothing to choose
			else:
				set_page(Page.COURSE)
		Page.COURSE:
			if GameConfig.online:
				set_page(Page.LOBBY)
			else:
				_on_start()
		Page.LOBBY:
			_online_start()


func _pick_mode(i: int) -> void:
	GameConfig.online = i == ONLINE_ENTRY
	if GameConfig.online:                     # a straight race against the other player: the room list first
		GameConfig.set_mode_index(0)
		set_page(Page.LOBBY)
		return
	if i == 1:                                # racing the computer: the level comes next
		if not _plain_versus():
			GameConfig.set_mode_index(1)
		SaveService.set_number("versus", GameConfig.mode_index())
		set_page(Page.LEVEL)
		return
	GameConfig.set_mode_index(i)
	SaveService.set_number("versus", GameConfig.mode_index())
	set_page(Page.CAR)


func _pick_paint(i: int) -> void:
	CarCatalog.set_paint_index(String(_cars[_car_i]["id"]), i)
	_select_car(_car_i)


## Swatches for the selected car: one per colour it comes in, the chosen one ringed.
func _refresh_paints() -> void:
	var id := String(_cars[_car_i]["id"])
	var list := CarCatalog.paints(id)
	var chosen := CarCatalog.paint_index(id)
	for i in _paint_buttons.size():
		var b := _paint_buttons[i]
		b.visible = page == Page.CAR and i < list.size() and list.size() > 1
		if not b.visible:
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = list[i][1]
		sb.skew = Vector2(SLANT, 0.0)
		sb.set_border_width_all(4 if i == chosen else 1)
		sb.border_color = Color.WHITE if i == chosen else Color(1, 1, 1, 0.3)
		for sn: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(sn, sb)
		b.tooltip_text = Loc.t(String(list[i][0]))
		_place(b, _paint_rect(i))


## Swatch `i`: a row under the car's figures.
func _paint_rect(i: int) -> Rect2:
	var pw := _car_panel_w()
	var w := minf(72.0, (pw - (MAX_PAINTS - 1) * 10.0) / MAX_PAINTS)
	return Rect2(_car_rect(0).position.x + i * (w + 10.0), _top() + _car_rows() * CAR_PITCH + 14.0 + 30.0 + 4 * CAR_STAT_PITCH + 30.0, w, 64.0)


func _pick_level(level: int) -> void:
	GameConfig.set_mode_index(level)
	SaveService.set_number("versus", GameConfig.mode_index())
	set_page(Page.CAR)


func _toggle_setting(key: String, level: int = 0) -> void:
	match key:
		"music":
			var on := not SaveService.option("music", true)
			SaveService.set_option("music", on)
			if _music != null:
				_music.stream_paused = not on
		"quality":
			SaveService.set_option("quality_low", not SaveService.option("quality_low", false))
		"easy":
			ControlPrefs.set_easy(not ControlPrefs.easy())
		"auto_gas":
			ControlPrefs.auto_gas = not ControlPrefs.auto_gas
		"corner_cues":
			ControlPrefs.corner_cues = not ControlPrefs.corner_cues
		"brake_test":
			if not has_node("BrakePreview"):
				var preview := preload("res://game/scripts/ui/brake_preview.gd").new()
				preview.applied.connect(func(value: int) -> void: _toggle_setting("auto_brake", value))
				add_child(preview)
			return
		"auto_brake":
			ControlPrefs.brake_level = level
		"steer_assist":
			ControlPrefs.steer_level = level
		"drift_assist":
			ControlPrefs.drift_assist = not ControlPrefs.drift_assist
		"steer_sense":
			ControlPrefs.steer_sense = (ControlPrefs.steer_sense + 1) % 3
		"tilt":
			ControlPrefs.tilt = not ControlPrefs.tilt
		"tilt_level":
			ControlPrefs.tilt_level = (ControlPrefs.tilt_level + 1) % ControlPrefs.TILT_LOCK_DEG.size()
	ControlPrefs.save()
	_refresh_settings()


func _refresh_settings() -> void:
	_lang_button.text = Loc.t("LANGUAGE:  %s") % (Loc.NAME_ZH if Loc.lang != "en" else "English")
	for b: Button in _set_buttons:
		match String(b.get_meta("key", "")):
			"music":
				b.text = Loc.t("MUSIC: ON" if SaveService.option("music", true) else "MUSIC: OFF")
			"quality":
				b.text = Loc.t("QUALITY: LOW" if SaveService.option("quality_low", false) else "QUALITY: AUTO")
			"easy":
				b.text = Loc.t("EASY MODE: ON" if ControlPrefs.easy() else "EASY MODE: OFF").get_slice("（", 0)
			"auto_gas":
				b.text = Loc.t("AUTO GAS: ON" if ControlPrefs.auto_gas else "AUTO GAS: OFF")
			"corner_cues":
				b.text = Loc.t("CORNER CUES ON" if ControlPrefs.corner_cues else "CORNER CUES OFF")
			"brake_test":
				b.text = Loc.t("BRAKE TEST")
			"auto_brake":
				(b as AssistStepper).show_level(Loc.t("AUTO BRAKE"), ControlPrefs.brake_level)
			"steer_assist":
				(b as AssistStepper).show_level(Loc.t("STEER ASSIST"), ControlPrefs.steer_level)
			"drift_assist":
				b.text = Loc.t("DRIFT ASSIST: ON" if ControlPrefs.drift_assist else "DRIFT ASSIST: OFF")
			"steer_sense":
				b.text = Loc.t("STEERING SENSITIVITY: %s" % ControlPrefs.SENSE_NAMES[ControlPrefs.steer_sense])
			"tilt":
				b.text = Loc.t("STEERING: TILT" if ControlPrefs.tilt else "STEERING: STICK")
			"tilt_level":
				b.text = Loc.t("TILT SENSITIVITY: %s" % ControlPrefs.TILT_NAMES[ControlPrefs.tilt_level])
				b.modulate.a = 1.0 if ControlPrefs.tilt else 0.45


## Centred grid of equal buttons.
func _grid(buttons: Array[Button], cols: int, cell: Vector2, top: float, gap: float = 14.0) -> void:
	var w := minf(cell.x, (size.x - 56.0 - gap * (cols - 1)) / cols)
	var x0 := size.x * 0.5 - (cols * w + (cols - 1) * gap) * 0.5
	for i in buttons.size():
		buttons[i].clip_text = true
		_place(buttons[i], Rect2(x0 + (i % cols) * (w + gap), top + (i / cols) * (cell.y + gap), w, cell.y))


## Where the page grids start: centred in the room under the top bar.
func _grid_top(rows: int, cell_h: float, gap: float = 14.0) -> float:
	return maxf(92.0, 67.0 + (size.y - 67.0 - (rows * cell_h + (rows - 1) * gap)) * 0.5)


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
		_car_buttons[i].clip_text = true
		var cr := _car_rect(i)
		_place(_car_buttons[i], cr)
		_car_buttons[i].add_theme_font_size_override("font_size", fit_font_size(_font, _car_buttons[i].text, cr.size.x - 30.0, 24, 13))
	if not _paint_buttons.is_empty() and not _cars.is_empty():
		_refresh_paints()                       # the swatches follow a resize too (a phone turned round)
	var start_w := minf(340.0, vp.x - 2.0 * col_w - 76.0)
	var start_x := vp.x * 0.5 - start_w * 0.5
	if page == Page.CAR and not _tall_car_page():
		# keep clear of the car list's colour swatches on narrower landscape screens (951 x 640 overlapped)
		start_x = maxf(28.0, minf(start_x, _car_rect(0).position.x - 24.0 - start_w))
	_place(_start, Rect2(start_x, vp.y - 108, start_w, 80))
	_grid(_main_buttons, 1, Vector2(440.0, 104.0), _grid_top(_main_buttons.size(), 104.0, 22.0), 22.0)
	var mode_rows := int(ceil(_mode_buttons.size() / 2.0))
	var mode_h := clampf((size.y - 92.0 - 16.0 - 14.0 * (mode_rows - 1)) / mode_rows, 64.0, 96.0)
	_grid(_mode_buttons, 2, Vector2(410.0, mode_h), _grid_top(mode_rows, mode_h))
	var slot_h := clampf((size.y - 130.0 - 30.0 - 14.0 * 2.0) / 3.0, 60.0, 96.0)
	_grid(_slot_buttons, 1, Vector2(620.0, slot_h), maxf(124.0, _grid_top(3, slot_h)))
	_refresh_lobby()
	# room page: a button column right of the room panel
	var rp := _room_panel()
	var bx := rp.end.x + 16.0
	var bw := minf(260.0, vp.x - 28.0 - bx)
	var by := rp.position.y
	for b: Button in [_room_car, _room_course, _ready_button]:
		# 2026-11-24: 60 / 50 tall were 34 / 27 px on a landscape phone; 80 / 76 are ~43 / 41 px
		_place(b, Rect2(bx, by, bw, 80.0))
		b.add_theme_font_size_override("font_size", fit_font_size(_font, b.text, bw - 30.0, 24, 12))
		if b.visible:
			by += 88.0
	if page == Page.LOBBY:
		for b: Button in [_time_button, _weather_button]:
			_place(b, Rect2(bx, by, bw, 76.0))
			by += 84.0
	else:
		# course page: bottom right, beside START (clear of the car's stat bars at every width; at
		# 1000x580 they used to cover the grip and drift bars)
		if _scene_fills():
			_place(_time_button, Rect2(vp.x - 28 - 196, vp.y - 108, 196, 38))
			_place(_weather_button, Rect2(vp.x - 28 - 196, vp.y - 64, 196, 38))
		else:
			_place(_time_button, Rect2(vp.x - 28 - 196, 122.0, 196, 46))
			_place(_weather_button, Rect2(vp.x - 28 - 196, 174.0, 196, 46))
	_grid(_level_buttons, 1, Vector2(440.0, 104.0), _grid_top(3, 104.0, 22.0), 22.0)
	for i in _level_buttons.size():
		for sn: String in ["normal", "hover"]:
			var lsb := _level_buttons[i].get_theme_stylebox(sn) as StyleBoxFlat
			lsb.border_color = ACCENT if i + 1 == GameConfig.versus else Color(1, 1, 1, 0.18)
			lsb.content_margin_bottom = 30.0
	var set_rows := int(ceil(_set_buttons.size() / 2.0))
	var set_h := clampf((size.y - 92.0 - 16.0 - 14.0 * (set_rows - 1)) / set_rows, 48.0, 70.0)
	_grid(_set_buttons, 2, Vector2(410.0, set_h), _grid_top(set_rows, set_h))
	for i in _mode_buttons.size():
		for sn: String in ["normal", "hover"]:           # the current mode is lit; the description sits under the name
			var msb := _mode_buttons[i].get_theme_stylebox(sn) as StyleBoxFlat
			msb.border_color = ACCENT if i == _mode_entry_index() else Color(1, 1, 1, 0.18)
			msb.content_margin_bottom = 30.0
		_mode_buttons[i].add_theme_font_size_override("font_size", fit_font_size(_font, _mode_buttons[i].text, _mode_buttons[i].size.x - 36.0, 26, 14))
	for b: Button in _set_buttons:
		b.add_theme_font_size_override("font_size", fit_font_size(_font, b.text, b.size.x - 36.0, 22, 12))
	# Direction lives in the top bar: the row it used to take under the course card goes to the list,
	# which keeps the course buttons a comfortable touch size as courses are added.
	_place(_dir_button, Rect2(vp.x - 28 - 150 - 12 - 196, 4, 196, 56))
	# length: beside the direction button where there is room, else under the top bar on the right
	if vp.x >= 1150.0:
		_place(_len_button, Rect2(vp.x - 28 - 150 - 12 - 196 - 12 - 196, 4, 196, 56))
	else:
		_place(_len_button, Rect2(vp.x - 28 - 196, 70, 196, 46))
	# 74: ~40 px tall on a landscape phone (was 56: 30 px); 64 where the course length button sits under it
	var back_h := 64.0 if page == Page.COURSE and vp.x < 1150.0 else 74.0
	_place(_back, Rect2(vp.x - 28 - 150, 2, 150, back_h))
	_place(_random_button, _track_rect(_tracks.size()))
	_random_button.add_theme_font_size_override("font_size", fit_font_size(_font, _random_button.text, _track_rect(_tracks.size()).size.x - 16.0, 24, 12))
	for sn: String in ["normal", "hover", "pressed", "disabled"]:      # the default right margin is for wide buttons
		var rsb := _random_button.get_theme_stylebox(sn) as StyleBoxFlat
		rsb.content_margin_left = 6.0
		rsb.content_margin_right = 6.0
	var show := get_node_or_null("Showroom") as Control
	if show != null:
		if _scene_fills():
			_place(show, Rect2(0, 0, vp.x, vp.y))                   # the road scene is the backdrop of the page
		else:
			_place(show, Rect2(0, 70, vp.x, _top() - 118.0))      # stacked: car on top, lists underneath
		if _cam != null:
			# car list on the right: the car moves left; upright title: clear of the signboard
			_cam.h_offset = 1.5 if page == Page.CAR and _scene_fills() else (-0.9 if page == Page.TITLE and ScreenFit.is_tall_canvas(vp) else 0.0)
			var sr := show.size
			_cam.fov = ScreenFit.fov_for_aspect(38.0, sr.x / maxf(sr.y, 1.0))
	queue_redraw()
	if _badges != null:
		_badges.queue_redraw()


## Vertical spacing of the course buttons: the list, the course card and the direction button have to
## fit in the left column whatever the number of courses.
func _track_pitch() -> float:
	return minf(84.0, (size.y - _top() - 6.0 - 180.0 - 20.0) / maxf(_track_rows(), 1.0))


## Keep the expanded catalogue to five rows on a landscape phone.
func _track_cols() -> int:
	if _tracks.size() >= 12:
		return 3
	return 2 if _tracks.size() > 4 else 1


func _course_list_width() -> float:
	if _track_cols() == 3:
		return clampf(size.x * 0.42, 450.0, 600.0)
	return clampf(size.x * 0.25, 280.0, 360.0)


func _track_rows() -> int:
	return int(ceil((_tracks.size() + 1) / float(_track_cols())))   # + 1: the RANDOM cell


func _track_rect(i: int) -> Rect2:
	var cols := _track_cols()
	var w := (_course_list_width() - 8.0 * (cols - 1)) / cols
	return Rect2(28.0 + (i % cols) * (w + 8.0), _top() + (i / cols) * _track_pitch(), w, _track_pitch() - 10.0)


## The 3D scene covers the whole page, except on an upright canvas while choosing a car or a course
## (there the lists need the lower half, so the scene takes a band on top).
func _scene_fills() -> bool:
	return not (ScreenFit.is_tall_canvas(size) and (page == Page.CAR or page == Page.COURSE))


## Rectangle that fades from `c0` (left / top) to `c1` (right / bottom).
func _fade(r: Rect2, c0: Color, c1: Color, vertical: bool = false) -> void:
	var cols := PackedColorArray([c0, c0 if vertical else c1, c1, c1 if vertical else c0])
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), cols)


## Width of the car list panel on the car page (two columns of cars).
func _car_panel_w() -> float:
	return size.x - 56.0 if _tall_car_page() else clampf(size.x * 0.36, 400.0, 500.0)


func _car_rows() -> int:
	return (_cars.size() + 1) / 2


## Cell of car `i`: two columns, on the right (or across the page on an upright canvas).
func _car_rect(i: int) -> Rect2:
	var pw := _car_panel_w()
	var w := (pw - 10.0) * 0.5
	var x0 := 28.0 if _tall_car_page() else size.x - pw - 28.0
	return Rect2(x0 + (i % 2) * (w + 10.0), _top() + (i / 2) * CAR_PITCH, w, CAR_PITCH - 10.0)


func _tall_car_page() -> bool:
	return page == Page.CAR and ScreenFit.is_tall_canvas(size)


## Y where the two lists start. On a tall canvas (opened foldable held upright) the showroom takes
## the band above them instead of the middle column.
func _top() -> float:
	if _tall_car_page():
		return 118.0 + clampf(size.y - 118.0 - _car_rows() * CAR_PITCH - 230.0 - 130.0, 200.0, 620.0)     # more room for the car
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
	if not SaveService.clear_records():
		_clear_button.text = Loc.t("CLEAR FAILED")
		return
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


## Course `i` of the list as it will be raced: its LONG version when that is switched on and exists.
func _course(i: int) -> Dictionary:
	return TrackCatalog.get_def(TrackCatalog.variant(_tracks[i]["id"], GameConfig.long_course))


## Fetch the selected course's scenery in the background while the player looks at it (2026-11-24:
## it was only fetched after START, behind the loading card). START waits for a fetch on its way.
func _prefetch_course() -> void:
	if page != Page.COURSE:
		return
	# (and the computer car's body in a VS race: it depends on the course)
	var need := ContentPacks.for_race(GameConfig.track_id, GameConfig.reverse, GameConfig.car_id, ContentPacks.other_car_id())
	if not need.is_empty():
		ContentPacks.ensure(get_tree(), need)


func _select_track(i: int) -> void:
	_track_i = i
	GameConfig.track_id = TrackCatalog.variant(_tracks[i]["id"], GameConfig.long_course)
	for k in _track_buttons.size():
		_track_buttons[k].disabled = k == i
	var path := TrackCatalog.build_path(_course(i), GameConfig.reverse)
	if _len_button != null:
		var has_long := TrackLong.EXT.has(_tracks[i]["id"])
		_len_button.text = Loc.t("LENGTH:  LONG" if _course(i).has("base") else "LENGTH:  SHORT") if has_long else Loc.t("LENGTH:  FIXED")
		_len_button.disabled = false
		_len_button.modulate.a = 1.0 if has_long else 0.45
		_len_button.add_theme_font_size_override("font_size", fit_font_size(_font, _len_button.text, 196.0 - 36.0, 18, 11))
	_refresh_conditions()
	_prefetch_course()
	if _dir_button != null:
		_dir_button.text = Loc.t("DIRECTION:  REVERSE" if GameConfig.reverse else "DIRECTION:  FORWARD")
		_dir_button.add_theme_font_size_override("font_size", fit_font_size(_font, _dir_button.text, 196.0 - 36.0, 18, 11))
	_track_len = path.length
	_corners = 0
	for seg: Array in _course(i)["segments"]:
		if seg[0] != "S":
			_corners += 1
	# The map is fitted to the whole road (the long version where there is one), drawn faint; the part
	# that will be raced is drawn over it, so short and long can be told apart at a glance.
	var whole := TrackCatalog.build_path(TrackCatalog.get_def(TrackCatalog.variant(_tracks[i]["id"], true)))
	var raced_n := TrackCatalog.build_path(_course(i)).count()          # forward samples of the raced road
	var mn := Vector2(INF, INF)
	var mx := -mn
	for p in whole.positions:
		mn = mn.min(Vector2(p.x, p.z))
		mx = mx.max(Vector2(p.x, p.z))
	var span := maxf(mx.x - mn.x, mx.y - mn.y)
	var off := (Vector2(span, span) - (mx - mn)) * 0.5
	_map_all.clear()
	_map_pts.clear()
	for k in whole.count():
		if k % 3 != 0 and k != raced_n - 1 and k != whole.count() - 1:
			continue
		var q := (Vector2(whole.positions[k].x, whole.positions[k].z) - mn + off) / span
		_map_all.append(q)
		if k < raced_n:
			_map_pts.append(q)
	if GameConfig.reverse:
		_map_pts.reverse()                  # start dot at the far end
	queue_redraw()


func _select_car(i: int) -> void:
	_car_i = i
	GameConfig.car_id = _cars[i]["id"]
	for k in _car_buttons.size():
		_car_buttons[k].disabled = k == i
	for c in _turntable.get_children():
		c.queue_free()
	var need := ContentPacks.for_car(String(_cars[i]["id"]))
	if need.is_empty() or _car_failed.has(i):
		var holder := Node3D.new()
		_turntable.add_child(holder)
		CarVisualBuilder.build_visual(holder, CarCatalog.make_spec(_cars[i]), CarCatalog.look(_cars[i], CarCatalog.paint_index(String(_cars[i]["id"]))))
		_car_dl = -1.0
		_prefetch_beside(i)
	else:
		# Penny 2026-11-23: the simple stand-in body looked like a lumpy toy for seconds. The turntable
		# stays empty with a loading line until the model has arrived.
		_car_dl = 0.0
		_fetch_car(i, need)
	_refresh_paints()
	queue_redraw()
	if _badges != null:
		_badges.queue_redraw()


## Medal shown beside a course in the list: the one the race would show in the selected mode (the
## same records key and targets: drift points in drift attack, the traffic records in traffic).
static func course_medal(run_key: String, car_id: String) -> int:
	var key := GameConfig.mode_key(run_key)
	if GameConfig.drift:
		return DriftRules.rank_for(SaveService.best_drift(key, car_id), Medals.pace_ms(run_key))
	return Medals.rank_for(SaveService.best_ms(key, car_id), GameConfig.pace_ms(run_key))


static func mode_label(versus: int, traffic: bool = false, chase: bool = false, lead: bool = false) -> String:
	if GameConfig.drift and versus == 0 and not traffic and not chase:
		return Loc.t("MODE:  DRIFT")
	if GameConfig.rally and versus == 0 and not traffic and not chase:
		return Loc.t("MODE:  RALLY")
	if chase:
		return Loc.t("MODE:  LEAD" if lead else "MODE:  CHASE")
	if traffic:
		return Loc.t("MODE:  TRAFFIC")
	return Loc.t("MODE:  TIME ATTACK" if versus <= 0 else "MODE:  VS CPU  %s" % Rival.level(versus)["name"])


var _car_dl: float = -1.0              ## showroom: download share of the selected car's model (< 0: none)
var _car_failed: Dictionary = {}       ## car indexes whose model could not be fetched (drawn simple)


func _fetch_car(i: int, need: Array[String]) -> void:
	var ok := await ContentPacks.ensure(get_tree(), need, func(f: float) -> void:
		if _car_i == i and is_inside_tree():
			_car_dl = f
			_badges.queue_redraw())
	if not ok:
		_car_failed[i] = true
	if _car_i == i and is_inside_tree():
		_select_car(i)


## Fetch the models of the cars either side of `i` quietly, so stepping through the showroom finds
## them already here.
func _prefetch_beside(i: int) -> void:
	if page != Page.CAR or _car_dl >= 0.0:
		return
	for d: int in [1, -1]:
		var j := posmod(i + d, _cars.size())
		var need := ContentPacks.for_car(String(_cars[j]["id"]))
		if not need.is_empty():
			ContentPacks.ensure(get_tree(), need)


func _quick_play() -> void:
	GameConfig.online = false
	GameConfig.set_mode_index(0)
	GameConfig.track_id = "TRK-01"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.long_course = false
	GameConfig.time_of_day = ""
	GameConfig.weather = ""
	GameConfig.query_applied = true
	GameConfig.versus_restored = false   # custom mode is read from the save on return
	_on_start()


func _on_start() -> void:
	if get_tree().root.has_node(LoadingOverlay.NODE_NAME):
		return
	if GameConfig.daily_date.is_empty():
		GameConfig.rally_seed = 0
	GameConfig.menu_page = Page.MAIN      # coming back from the race lands on the main menu
	GameConfig.start_pressed_ms = Time.get_ticks_msec()
	# Show the loading card first: the course build below blocks for seconds on a phone.
	var td := TrackCatalog.get_def(GameConfig.track_id)
	var name_text := Loc.t("DAILY RALLY") + "  " + GameConfig.daily_date if not GameConfig.daily_date.is_empty() else Loc.t(String(td.get("name", "")))
	ContentPacks.go_to_race(get_tree(), GAME_SCENE, "%s  ·  %s" % [name_text, String(CarCatalog.get_def(GameConfig.car_id)["name"])])


func _input(event: InputEvent) -> void:
	if get_tree().root.has_node(LoadingOverlay.NODE_NAME):
		return
	# Title screen: any tap, click or key goes on.
	if page != Page.TITLE:
		return
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		get_viewport().set_input_as_handled()
		# A touch also emits mouse events. Reveal the buttons only after the title tap ends.
		if not event.pressed:
			_leave_title.call_deferred()
	elif event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_leave_title.call_deferred()


func _leave_title() -> void:
	if page == Page.TITLE:
		advance()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().root.has_node(LoadingOverlay.NODE_NAME):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			advance()
		elif key == KEY_ESCAPE or key == KEY_BACKSPACE:
			go_back()
		elif page == Page.COURSE and (key == KEY_UP or key == KEY_DOWN):
			_select_track(posmod(_track_i + (1 if key == KEY_DOWN else -1), _tracks.size()))
		elif page == Page.COURSE and key == KEY_R:
			_dir_button.pressed.emit()
		elif page == Page.CAR and (key == KEY_LEFT or key == KEY_RIGHT or key == KEY_UP or key == KEY_DOWN):
			_select_car(posmod(_car_i + (1 if key == KEY_RIGHT or key == KEY_DOWN else -1), _cars.size()))
		elif page == Page.MODE and (key == KEY_UP or key == KEY_DOWN):
			GameConfig.set_mode_index(MODE_MENU[posmod(_mode_entry_index() + (1 if key == KEY_DOWN else -1), MODE_MENU.size())])
			SaveService.set_number("versus", GameConfig.mode_index())
			_layout()
		elif page == Page.LEVEL and (key == KEY_UP or key == KEY_DOWN):
			GameConfig.set_mode_index(1 + posmod(GameConfig.versus - 1 + (1 if key == KEY_DOWN else -1), Rival.LEVELS.size()))
			SaveService.set_number("versus", GameConfig.mode_index())
			_layout()


# ---------- drawing ----------
func _draw() -> void:
	var vp := size
	var col_w := clampf(vp.x * 0.25, 280.0, 360.0)
	var clear := Color(INK.r, INK.g, INK.b, 0.0)
	if not _scene_fills():                    # upright car / course page: the scene is a band, the rest is solid
		var band_end := 70.0 + _top() - 118.0
		draw_rect(Rect2(0, 0, vp.x, 70.0), INK)
		draw_rect(Rect2(0, band_end, vp.x, vp.y - band_end), INK)
		_fade(Rect2(0, band_end - 70.0, vp.x, 70.0), clear, INK, true)
	if page == Page.TITLE:
		_fade(Rect2(0, vp.y - 220.0, vp.x, 220.0), clear, Color(INK.r, INK.g, INK.b, 0.8), true)
		return                                  # the title itself is drawn on top (_draw_badges)
	if _scene_fills():
		var side := Color(INK.r, INK.g, INK.b, 0.84)
		if page == Page.CAR or page == Page.COURSE:      # the car stays in the clear; the lists sit on dark sides
			if page == Page.COURSE:
				draw_rect(Rect2(0, 0, _course_list_width() + 40.0, vp.y), side)
				_fade(Rect2(_course_list_width() + 40.0, 0, 90.0, vp.y), side, clear)
			var rw := _car_panel_w() if page == Page.CAR else col_w
			draw_rect(Rect2(vp.x - rw - 40.0, 0, rw + 40.0, vp.y), side)
			_fade(Rect2(vp.x - rw - 130.0, 0, 90.0, vp.y), clear, side)
		else:
			draw_rect(Rect2(Vector2.ZERO, vp), Color(INK.r, INK.g, INK.b, 0.66))
	_fade(Rect2(0, 0, vp.x, 96.0), Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.0), true)
	# game name on a red board leaning the same way as the buttons; the page name beside it
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(262, 0), Vector2(244, 64), Vector2(0, 64)]), ACCENT)
	draw_colored_polygon(PackedVector2Array([Vector2(262, 0), Vector2(270, 0), Vector2(252, 64), Vector2(244, 64)]), AMBER)
	_text("TOUGE RUN", Vector2(24, 45), 34, Color.WHITE)
	var sub := Loc.t(PAGE_TITLES[page])
	if page == Page.CAR or page == Page.COURSE:
		sub += "  /  " + Loc.t("ONLINE BATTLE" if GameConfig.online else MODES[GameConfig.mode_index()][0])
	_text(sub, Vector2(288, 44), fit_font_size(_font, sub, vp.x - 288.0 - (400.0 if page == Page.COURSE else 200.0), 24, 11), Color(1, 1, 1, 0.92))
	if page != Page.CAR and page != Page.COURSE:
		return
	_text(Loc.t("CAR"), Vector2(_car_rect(0).position.x if page == Page.CAR else vp.x - col_w - 28, _top() - 14.0), 16, Color(1, 1, 1, 0.5))
	if page == Page.COURSE:
		_text(Loc.t("COURSE"), Vector2(28, _top() - 14.0), 16, Color(1, 1, 1, 0.5))
		_draw_course_card(_course_list_width())

	# car card: under the list on the car page; on the course page the list is gone, so name + figures only
	var cx := vp.x - col_w - 28
	var cy := _top() + _cars.size() * 84 + 14
	if page == Page.CAR:
		col_w = _car_panel_w()
		cx = _car_rect(0).position.x
		cy = _top() + _car_rows() * CAR_PITCH + 14
	if page == Page.COURSE:
		_text(String(_cars[_car_i]["name"]), Vector2(cx, _top() + 26.0), 26, Color.WHITE)
		cy = _top() + 52.0
	_text(Loc.t(String(_cars[_car_i]["tag"])), Vector2(cx, cy + 6), 17, Color(1, 1, 1, 0.75))
	var stats := CarCatalog.stats(_cars[_car_i])
	var row := 0
	var stat_pitch := CAR_STAT_PITCH if page == Page.CAR else 26.0
	for label: String in stats:
		var y := cy + 30 + row * stat_pitch
		_text(Loc.t(label), Vector2(cx, y + 12), 15, Color(1, 1, 1, 0.6))
		draw_rect(Rect2(cx + 76, y, col_w - 76, 12), Color(1, 1, 1, 0.1))
		draw_rect(Rect2(cx + 76, y, (col_w - 76) * float(stats[label]), 12), Color.WHITE)
		row += 1
	if page == Page.CAR and _paint_buttons[0].visible:
		_text(Loc.t("COLOUR"), _paint_rect(0).position + Vector2(0, -8), 15, Color(1, 1, 1, 0.6))
	var hint := Loc.t("Enter = next   Esc = back   arrows = choose")
	if DisplayServer.is_touchscreen_available():
		hint = ""                             # a phone has no keys to press
	_text(hint, Vector2(vp.x * 0.5 - _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, vp.y - 14), 14, Color(1, 1, 1, 0.4))


func _draw_course_card(col_w: float) -> void:
	# track card
	var ty := _top() + _track_rows() * _track_pitch() + 6
	var map := Rect2(28, ty, 134, 134)
	draw_rect(map, Color(1, 1, 1, 0.05))
	if _map_pts.size() > 1:
		var pts := PackedVector2Array()
		var inner := map.grow(-12)
		for p in _map_pts:
			pts.append(inner.position + p * inner.size)
		if TrackLong.EXT.has(_tracks[_track_i]["id"]):          # course with two lengths: highlight what is raced
			var all_pts := PackedVector2Array()
			for p in _map_all:
				all_pts.append(inner.position + p * inner.size)
			draw_polyline(all_pts, Color(1, 1, 1, 0.22), 3.0, true)       # the rest of the long road
			draw_polyline(pts, AMBER, 6.0, true)                          # glow under the raced part
		draw_polyline(pts, Color.WHITE, 3.0, true)
		draw_circle(pts[0], 5.0, Color(0.3, 0.9, 0.4))
		draw_circle(pts[pts.size() - 1], 5.0, ACCENT)
	var tx := map.end.x + 16
	_text("%.2f km" % (_track_len / 1000.0), Vector2(tx, ty + 28), 26, Color.WHITE)
	_text(Loc.t("%d corners") % _corners, Vector2(tx, ty + 56), 18, Color(1, 1, 1, 0.75))
	var blurb := Loc.t(String(_tracks[_track_i]["blurb"]))
	_text(blurb, Vector2(tx, ty + 84), fit_font_size(_font, blurb, 28.0 + col_w - tx, 15, 10), Color(1, 1, 1, 0.6))
	var run_key := TrackCatalog.run_key(_course(_track_i), GameConfig.reverse)
	var record_key := GameConfig.mode_key(run_key)
	if GameConfig.drift:                      # drift attack: the course's record is a score, with its own medals
		var dbest := SaveService.best_drift(record_key, _cars[_car_i]["id"])
		var dpace := Medals.pace_ms(run_key)
		var dmedal := DriftRules.rank_for(dbest, dpace)
		_text(Loc.t("BEST"), Vector2(tx, ty + 108), 14, Color(1, 1, 1, 0.5))
		_text(Loc.t("%d pts") % dbest if dbest > 0 else "-", Vector2(tx, ty + 132), 22, Color(1.0, 0.86, 0.3))
		if dmedal > 0:
			draw_circle(Vector2(tx + 118, ty + 124), 8.0, Medals.COLORS[dmedal])
		if dmedal < Medals.Rank.GOLD and dpace > 0:
			_text("%s %s" % [Loc.t(Medals.NAMES[dmedal + 1]), Loc.t("%d pts") % DriftRules.target(dmedal + 1, dpace)], Vector2(tx, ty + 152), 13, Medals.COLORS[dmedal + 1])
		return
	var best := SaveService.best_ms(record_key, _cars[_car_i]["id"])
	_text(Loc.t("BEST"), Vector2(tx, ty + 108), 14, Color(1, 1, 1, 0.5))
	_text(SaveService.format_ms(best), Vector2(tx, ty + 132), 22, Color(1.0, 0.86, 0.3))
	var pace := GameConfig.pace_ms(run_key)
	var medal := Medals.rank_for(best, pace)
	var goal := Medals.next_rank(medal)
	if medal > 0:
		draw_circle(Vector2(tx + 118, ty + 124), 8.0, Medals.COLORS[medal])
	if goal > 0 and pace > 0:
		_text("%s %s" % [Loc.t(Medals.NAMES[goal]), SaveService.format_ms(Medals.target_ms(goal, pace))], Vector2(tx, ty + 152), 13, Medals.COLORS[goal])
	var drift_best := SaveService.best_drift(record_key, _cars[_car_i]["id"])
	if drift_best > 0:
		_text(Loc.t("DRIFT BEST  %d") % drift_best, Vector2(tx, ty + 172), 13, Color(1.0, 0.8, 0.15))


func _text(s: String, baseline: Vector2, fs: int, col: Color) -> void:
	draw_string(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Records at a glance: two dots per course (forward, reverse) for the selected car, filled in the
## medal colour that car has earned there, hollow when it has none yet.
func _draw_badges() -> void:
	if page == Page.CAR and _car_dl >= 0.0 and _cam != null and _turntable != null:
		var at := _cam.unproject_position(_turntable.global_position + Vector3.UP * 0.7)
		var lt := Loc.t("Loading car  %d%%") % int(_car_dl * 100.0) if _car_dl > 0.0 else Loc.t("Loading car...")
		var lw := _font.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_badges.draw_string(_font, Vector2(at.x - lw * 0.5, at.y), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.85))
	if page == Page.TITLE:
		var c := size * 0.5
		# The name hangs down the left edge like a roadside signboard, one character under the other.
		var fs := int(clampf(size.y * 0.165, 72.0, 124.0))
		var board := Rect2(clampf(size.x * 0.045, 28.0, 64.0), 0.0, fs + 48.0, 34.0 + 4.0 * fs * 1.06 + 62.0)
		_badges.draw_rect(board, ACCENT)
		_badges.draw_rect(Rect2(board.position.x, board.end.y, board.size.x, 8.0), AMBER)
		for k in Loc.NAME_GAME_ZH.length():
			var ch := Loc.NAME_GAME_ZH.substr(k, 1)
			var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_badges.draw_string(_font, Vector2(board.get_center().x - cw * 0.5, 34.0 + (k + 0.86) * fs * 1.06), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var en_fs := fit_font_size(_font, "TOUGE RUN", board.size.x - 20.0, 26, 12)
		var en_w := _font.get_string_size("TOUGE RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, en_fs).x
		_badges.draw_string(_font, Vector2(board.get_center().x - en_w * 0.5, board.end.y - 22.0), "TOUGE RUN", HORIZONTAL_ALIGNMENT_LEFT, -1, en_fs, Color(1, 1, 1, 0.92))
		var tap := Loc.t("TAP TO START")
		var tw := _font.get_string_size(tap, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var blink := 0.55 + 0.45 * sin(Time.get_ticks_msec() / 1000.0 * 3.0)
		_badges.draw_string(_font, Vector2(c.x - tw * 0.5, size.y - 70.0), tap, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, blink))
		return
	if page == Page.MODE:
		for i in _mode_buttons.size():
			var mr := Rect2(_mode_buttons[i].position, _mode_buttons[i].size)
			var d := Loc.t(_mode_entry(MODE_MENU[i])[1])
			_badges.draw_string(_font, Vector2(mr.position.x + 18.0, mr.end.y - 16.0), d, HORIZONTAL_ALIGNMENT_LEFT, -1, fit_font_size(_font, d, mr.size.x - 30.0, 18, 12), Color(1, 1, 1, 0.7))
		return
	if page == Page.LEVEL:
		for i in _level_buttons.size():
			var lr := Rect2(_level_buttons[i].position, _level_buttons[i].size)
			var ld := Loc.t(LEVEL_NOTES[i])
			_badges.draw_string(_font, Vector2(lr.position.x + 18.0, lr.end.y - 16.0), ld, HORIZONTAL_ALIGNMENT_LEFT, -1, fit_font_size(_font, ld, lr.size.x - 30.0, 18, 12), Color(1, 1, 1, 0.7))
		return
	if page == Page.LOBBY:
		_draw_lobby()
		return
	if page != Page.COURSE:
		return
	for col in _track_cols():
		for k in 2:
			_badges.draw_string(_font, Vector2(_track_rect(col).end.x - 49 + k * 22, _top() - 12.0), Loc.t("F" if k == 0 else "R"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.45))
	for i in _tracks.size():
		var r := _track_rect(i)
		for k in 2:
			var key := TrackCatalog.run_key(_course(i), k == 1)
			var rank := course_medal(key, String(_cars[_car_i]["id"]))
			var c := Vector2(r.end.x - 42.0 + k * 22.0, r.get_center().y)
			if rank > 0:
				_badges.draw_circle(c, 8.0, Medals.COLORS[rank])
			else:
				_badges.draw_arc(c, 7.0, 0.0, TAU, 20, Color(1, 1, 1, 0.22), 1.5, true)
