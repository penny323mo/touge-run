extends Node3D
## M0 boot scene: proving ground + one car + chase camera + HUD + touch controls.
## Wires InputAdapter -> ArcadeCar (SPEC-M0-001). No race logic yet (M2).


var input_adapter: InputAdapter
var car: ArcadeCar
var camera: ChaseCamera
var speed_fx: SpeedFx
var car_fx: CarFx
var hud: Hud
var touch_controls: TouchControls
var perf: PerformanceMonitor
var web: WebBridge
var build: Dictionary
var track_path: TrackPath
var track_def: Dictionary = {}
var car_def: Dictionary = {}
var theme: Dictionary = {}
var best_ms: int = 0
var reverse: bool = false
var new_record: bool = false
var _publish_timer: float = 0.0
var sun: DirectionalLight3D
var world_env: Environment
var is_phone: bool = false
var shadows_on: bool = true
var fx_on: bool = true
var quality_low: bool = false
var _snowfall: CPUParticles3D
var _quality_locked: bool = false
const SKY_YAW_DEG := 0.0
const GHOST_ALPHA := 0.55
var director: RaceDirector          ## null on the proving ground (no track)
var _spawn: Transform3D
var _beep: AudioStreamPlayer
var _go: AudioStreamPlayer
var _music: AudioStreamPlayer
var _split_text: String = ""
var _record_splits: Array = []
var _practice: SectorPractice
var _bend: SectorPractice
var _coach: CornerCoach
var _show_ghost := false
var _practising := false
var _race_title := ""
var _first_query: bool = false
var _auto: PathDriver
var _auto_hold: float = 0.0
var _split_timer: float = 0.0
var _progress: float = 0.0
var _progress_index: int = -1
var drift_score: DriftScore = DriftScore.new()
var ghost_rec: GhostRun = GhostRun.new()      ## this run, being recorded
var ghost_play: GhostRun                      ## best run for this track/direction/car, if any
var ghost_node: Node3D
var _ghost_mat: StandardMaterial3D
var _wall_hit_pending: bool = false
var best_drift: int = 0
var _ghost_index: int = -1
var ghost_is_pace: bool = false
var _brake_plan: PathDriver                   ## speed plan behind the automatic brake (brake_level > 0)
var _base_spec: CarSpec                       ## the car as built, before the player's assist settings          ## the car's own corner-entry speed shedding, before steering assist
var _tilt_state: String = "off"               ## motion-sensor state reported by the web shell
const TRAFFIC_PACE_FACTOR := GameConfig.TRAFFIC_PACE_FACTOR
var traffic: Traffic                          ## traffic mode: ordinary cars on the course
var versus: bool = false                      ## racing a computer-driven car (Rival)
var rival: ArcadeCar
var rival_def: Dictionary = {}
var rival_driver: PathDriver
var rival_finish_s: float = -1.0              ## race time at which the rival took the flag; < 0 = still racing
var _after_flag_s: float = 0.0                ## race time run on after the player's flag (the director's clock stops there)
var stage: RallyStage                           ## endless rally: the road is laid as the player goes; null otherwise
var rally: RallyRules
var lap_length: float = 0.0                     ## circuits: metres per lap (0 on point-to-point courses)
var _lap_shown: int = 1
var drift_run: bool = false                     ## drift attack: points against a time limit
var _drift_timed_out: bool = false
var _drift_rank: int = 0                        ## drift attack: medal the banked score has reached so far
var _run_counts: bool = true                    ## false for dev starts (?s=): nothing is saved
var _next_gate: int = 0
var _route_timer: float = 0.0
var chase: Chase                               ## chase battle rules; null in an ordinary versus race
var _rival_spawn: Transform3D
var _rival_stuck: float = 0.0

## "touge" = TRK-01 mountain road (default); "proving" = flat physics proving ground (tests).
@export var world_kind: String = "touge"


func _ready() -> void:
	_t_ready = Time.get_ticks_msec()
	# Main keeps running while paused (publishes state, handles UI); gameplay nodes are PAUSABLE.
	process_mode = Node.PROCESS_MODE_ALWAYS
	build = BuildInfo.load_info()
	print("[TougeRun] boot ", JSON.stringify(build))
	web = WebBridge.new()
	add_child(web)
	Loc.lang = Loc.resolve(web.query_param("lang"), SaveService.option("lang_en", false))
	# Selection: menu (GameConfig), overridable by URL (?track=TRK-03&car=drift) for dev / deep links.
	var q_track := web.query_param("track")
	var q_car := web.query_param("car")
	var q_dir := web.query_param("dir")
	_first_query = not GameConfig.query_applied
	if not GameConfig.query_applied:
		GameConfig.query_applied = true
		if q_track != "":
			GameConfig.track_id = q_track
		if q_car != "":
			GameConfig.car_id = q_car
		if q_dir != "":
			GameConfig.reverse = q_dir == "rev"
	reverse = GameConfig.reverse
	if _first_query and web.query_param("rally") != "":
		GameConfig.rally = web.query_param("rally") == "1"
		if web.query_param("seed").is_valid_int():
			GameConfig.rally_seed = web.query_param("seed").to_int()
	if _first_query and web.query_param("time") != "":       # deep link / screenshots: ?time=day|dusk|night
		GameConfig.time_of_day = web.query_param("time") if web.query_param("time") in TrackTheme.TIMES else ""
	if _first_query and web.query_param("weather") != "":    # ?weather=rain|clear
		GameConfig.weather = "rain" if web.query_param("weather") == "rain" else ""
	track_def = TrackCatalog.get_def(GameConfig.track_id)
	if GameConfig.rally and world_kind != "proving":
		track_def = RallyStage.DEF
		reverse = false
		GameConfig.versus = 0
		GameConfig.traffic = false
		GameConfig.chase = false
		GameConfig.drift = false
		if GameConfig.rally_seed == 0:
			GameConfig.rally_seed = randi_range(1, 999999)
		track_def = track_def.duplicate()
		track_def["theme"] = RallyStage.look_for(GameConfig.rally_seed)
	car_def = CarCatalog.get_def(GameConfig.car_id)
	# Edge anti-aliasing: 4x on desktop, 2x on phones (tile GPUs resolve MSAA cheaply).
	is_phone = OS.has_feature("web_ios") or OS.has_feature("web_android") or DisplayServer.is_touchscreen_available()
	get_viewport().msaa_3d = Viewport.MSAA_2X if is_phone else Viewport.MSAA_4X
	if world_kind == "proving":
		theme = TrackTheme.get_theme("mountain")
	elif GameConfig.rally:
		theme = TrackTheme.get_theme(track_def["theme"])          # each rally stage brings its own light
	else:
		theme = TrackTheme.with_conditions(track_def["theme"], GameConfig.time_of_day, GameConfig.weather)
	if bool(track_def.get("circuit", false)):
		theme["centre_line"] = 0.0          # a race track has no centre line: white edges and kerbs only
	_build_environment()
	var spawn := Transform3D(Basis.IDENTITY, TestGroundBuilder.SPAWN)
	if world_kind == "proving":
		TestGroundBuilder.build(self)
	elif GameConfig.rally:
		stage = RallyStage.new()
		stage.name = "Track"
		add_child(stage)
		stage.setup(theme, GameConfig.rally_seed)
		track_path = stage.path
		rally = RallyRules.new()
		# cornering speed goes with the square root of grip; the woods stage (0.9) is the reference
		rally.pace = sqrt(float(theme["grip"]) / float(TrackTheme.get_theme("rally")["grip"]))
		spawn = TrackBuilder.spawn_transform(track_path)
	else:
		var lap_path := TrackCatalog.build_path(track_def, reverse)
		if reverse:
			track_def = TrackCatalog.reversed_def(track_def, lap_path.length)   # tunnels measured along the reversed road
		TrackBuilder.build(self, lap_path, track_def, theme)
		track_path = lap_path.repeated(int(track_def.get("laps", 1)))      # circuits: the same road, lap after lap
		lap_length = lap_path.length
		spawn = TrackBuilder.spawn_transform(track_path)
		var q_vs := web.query_param("vs") if _first_query else ""
		if q_vs.is_valid_int():
			GameConfig.versus = clampi(q_vs.to_int(), 0, Rival.LEVELS.size())
		if _first_query and web.query_param("traffic") != "":
			GameConfig.traffic = web.query_param("traffic") == "1"
			if GameConfig.traffic:
				GameConfig.versus = 0
		if _first_query and web.query_param("chase") != "":
			GameConfig.chase = web.query_param("chase") == "1" or web.query_param("chase") == "2"
			GameConfig.chase_lead = web.query_param("chase") == "2"
			if GameConfig.chase:
				GameConfig.versus = GameConfig.LEAD_LEVEL if GameConfig.chase_lead else GameConfig.CHASE_LEVEL
		if _first_query and web.query_param("drift") != "":
			GameConfig.drift = web.query_param("drift") == "1"
		if GameConfig.drift:
			GameConfig.versus = 0
			GameConfig.traffic = false
			GameConfig.chase = false
		drift_run = GameConfig.drift
		if GameConfig.versus > 0:
			GameConfig.traffic = false
		else:
			GameConfig.chase = false
		GameConfig.chase_lead = GameConfig.chase_lead and GameConfig.chase
		versus = GameConfig.versus > 0
		net = NetLink.get_link(get_tree()) if GameConfig.online else null
		if net != null and not net.is_open():
			net = null
		if net != null:
			versus = true
			GameConfig.traffic = false
			ControlPrefs.load_saved()
			ControlPrefs.auto_gas = false          # the same driving help for both players: normal
			ControlPrefs.brake_level = 0        # (not saved: the player's own choice is back after the race)
			ControlPrefs.steer_level = ControlPrefs.WEAK_LEVEL  # WEAK steering assist, drift assist on, MID sensitivity: the same for both
			ControlPrefs.drift_assist = true
			ControlPrefs.steer_sense = 1
			GameConfig.chase = false
			GameConfig.drift = false
			drift_run = false
		if versus and GameConfig.chase:
			chase = Chase.new()
			chase.lead = GameConfig.chase_lead
			chase.reset()                                                   # the rival starts down the road; the player keeps the usual spot
		elif versus:
			# grid: player left, rival right (online: PLAYER 1 left, PLAYER 2 right)
			var side := 1.0 if net != null and net.room.seat == NetRoom.Seat.TWO else -1.0
			spawn = track_path.transform_at(22.0, side * Rival.GRID_LATERAL, 0.05)

	car = ArcadeCar.new()
	car.name = "Car"
	car.spec = CarCatalog.make_spec(car_def, float(theme["grip"]))
	_base_spec = car.spec.duplicate() as CarSpec
	car.look = CarCatalog.look(car_def, CarCatalog.paint_index(String(car_def["id"])))
	car.assist_path = track_path
	car.transform = spawn
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(car)
	if versus:
		_add_rival()
	var fx := CarFx.new()
	car_fx = fx
	fx.name = "Fx"
	fx.loose_surface = float(theme["frost"]) > 0.0
	fx.wet_surface = float(theme.get("puddles", 0.0)) > 0.0
	car.add_child(fx)

	camera = ChaseCamera.new()
	camera.load_preferences()
	camera.name = "ChaseCamera"
	camera.target = car
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.near = 0.1
	camera.far = 900.0
	if rival != null:
		camera.ignore = [rival.get_rid()]
	add_child(camera)
	camera.current = true
	camera.snap_to_target()
	speed_fx = SpeedFx.new()
	speed_fx.name = "SpeedFx"
	camera.add_child(speed_fx)
	if bool(theme.get("petals", false)):
		# cherry petals: the snowfall emitter, slower, pink and drifting sideways
		_snowfall = _make_snowfall()
		_snowfall.name = "Petals"
		_snowfall.amount = 110
		_snowfall.lifetime = 3.2
		_snowfall.preprocess = 3.2
		_snowfall.direction = Vector3(0.6, -1.0, 0.3)
		_snowfall.spread = 35.0
		_snowfall.initial_velocity_min = 1.0
		_snowfall.initial_velocity_max = 2.2
		_snowfall.emission_box_extents = Vector3(9.0, 3.0, 9.0)
		_snowfall.position = Vector3(0, 3.5, -10.0)
		_snowfall.scale_amount_min = 1.3
		_snowfall.scale_amount_max = 2.4
		(_snowfall.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.74, 0.84, 0.95)
		camera.add_child(_snowfall)
	if bool(theme.get("rain", false)):
		var rain := _make_snowfall()
		rain.name = "Rain"
		rain.amount = 260 if is_phone else 420
		rain.lifetime = 0.55
		rain.preprocess = 0.55
		rain.direction = Vector3(0.05, -1.0, 0.25)
		rain.spread = 4.0
		rain.initial_velocity_min = 17.0
		rain.initial_velocity_max = 21.0
		rain.particle_flag_align_y = true
		var streak := QuadMesh.new()
		streak.size = Vector2(0.026, 0.6)
		rain.mesh = streak
		rain.scale_amount_min = 0.8
		rain.scale_amount_max = 1.2
		(rain.material_override as StandardMaterial3D).albedo_color = Color(0.82, 0.87, 0.95, 0.62)
		(rain.material_override as StandardMaterial3D).billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED   # streaks along their fall
		camera.add_child(rain)
	if float(theme["frost"]) > 0.0:
		_snowfall = _make_snowfall()
		if is_phone:
			_snowfall.amount = 170          # phones: half the flakes
		camera.add_child(_snowfall)

	input_adapter = InputAdapter.new()
	input_adapter.name = "InputAdapter"
	add_child(input_adapter)
	input_adapter.frame_ready.connect(_on_frame)
	input_adapter.pause_requested.connect(toggle_pause)
	input_adapter.view_requested.connect(toggle_view)
	camera.hood = SaveService.option("hood_view", false)
	if web.query_param("view") != "":   # dev / screenshots: ?view=hood|chase (not saved)
		camera.hood = web.query_param("view") == "hood"

	perf = PerformanceMonitor.new()
	add_child(perf)
	web.interrupted.connect(_on_interrupted)
	_add_car_lights()
	var orbit := web.query_param("orbit")
	if orbit.is_valid_float():
		camera.orbit_deg = orbit.to_float()
		camera.distance = 6.2
		camera.height = 1.5
		camera.snap_to_target()
	if web.query_param("quality") == "high":
		_quality_locked = true                # capture / comparison: full quality whatever the frame rate
	if web.query_param("shadows") == "0":
		set_shadows(false)
		_quality_locked = true
	if web.query_param("auto") == "1" and track_path != null:
		_auto = PathDriver.new(track_path)
		_auto_hold = maxf(web.query_param("autohold").to_float(), 0.0)
	# Dev aid: ?quality=low applies every step of the quality ladder at once (what the slowest device ends up with).
	if web.query_param("quality") == "low" or SaveService.option("quality_low", false):
		set_quality_low(true)
	elif not _quality_locked:
		_apply_saved_quality()
	# Dev aid: ?s=<metres> starts at that distance along the track (not a gameplay feature).
	_spawn = car.global_transform
	var s_param := web.query_param("s") if _first_query else ""   # like the other URL selections: first load only
	if track_path != null and s_param.is_valid_float():
		car.reset_to_spawn(TrackBuilder.spawn_transform(track_path, clampf(s_param.to_float(), 0.0, track_path.length - 5.0)))
		camera.snap_to_target()
	if _auto != null:
		_auto.index = track_path.nearest_index(car.global_position)      # after the dev start has moved the car
	web.layout_changed.connect(_on_layout_changed)
	get_tree().root.size_changed.connect(_on_layout_changed)   # desktop windows and fold / unfold
	ScreenFit.apply(get_tree())

	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	touch_controls = TouchControls.new()
	touch_controls.snow_contrast = float(theme["frost"]) > 0.0
	touch_controls.touch = input_adapter.touch
	ui.add_child(touch_controls)
	hud.resume_button.pressed.connect(func() -> void: set_paused(false))
	hud.menu_button.pressed.connect(go_to_menu)
	_music = _sfx("music")
	_music.volume_db = -19.0
	hud.set_music_label(SaveService.option("music", true))
	hud.music_button.pressed.connect(_toggle_music)
	hud.view_button.pressed.connect(toggle_view)
	hud.camera_button.pressed.connect(func() -> void:
		hud.pause_panel.hide()
		hud.camera_panel.open(camera, maxf(hud.safe_left, hud.safe_right)))
	hud.camera_panel.closed.connect(func() -> void:
		hud.set_view_label(camera.hood)
		hud.pause_panel.visible = _menu_open)
	hud.quality_button.pressed.connect(_toggle_quality)
	ControlPrefs.load_saved()
	hud.controls_button.pressed.connect(func() -> void:
		hud.refresh_controls(_tilt_state)
		hud.controls_panel.visible = true)
	hud.tilt_button.pressed.connect(func() -> void:
		ControlPrefs.tilt = not ControlPrefs.tilt
		_apply_controls(true))
	hud.tilt_level_button.pressed.connect(func() -> void:
		ControlPrefs.tilt_level = (ControlPrefs.tilt_level + 1) % ControlPrefs.TILT_LOCK_DEG.size()
		_apply_controls(true))
	hud.auto_gas_button.pressed.connect(func() -> void:
		ControlPrefs.auto_gas = not ControlPrefs.auto_gas
		_apply_controls(true))
	hud.auto_brake_button.level_changed.connect(func(level: int) -> void:
		ControlPrefs.brake_level = level
		_apply_controls(true))
	hud.steer_assist_button.level_changed.connect(func(level: int) -> void:
		ControlPrefs.steer_level = level
		_apply_controls(true))
	hud.drift_assist_button.pressed.connect(func() -> void:
		ControlPrefs.drift_assist = not ControlPrefs.drift_assist
		_apply_controls(true))
	hud.steer_sense_button.pressed.connect(func() -> void:
		ControlPrefs.steer_sense = (ControlPrefs.steer_sense + 1) % 3
		_apply_controls(true))
	hud.easy_button.pressed.connect(func() -> void:
		ControlPrefs.set_easy(not ControlPrefs.easy())
		_apply_controls(true))
	if net != null:                            # online: the driving help is fixed for both players
		for b: Button in [hud.auto_gas_button, hud.auto_brake_button, hud.steer_assist_button, hud.easy_button, hud.drift_assist_button, hud.steer_sense_button]:
			b.disabled = true
	_apply_controls(false)
	hud.set_quality_label(quality_low)
	hud.show_help = not SaveService.option("help_done", false)
	hud.set_view_label(camera.hood)
	if SaveService.option("music", true):
		_play(_music)
	hud.restart_button.pressed.connect(restart_run)
	hud.retry_button.pressed.connect(restart_run)
	hud.results_menu_button.pressed.connect(go_to_menu)
	hud.next_button.pressed.connect(next_course)
	hud.result_action.pressed.connect(_on_result_action)
	hud.corner_action.pressed.connect(func() -> void:
		if _bend != null and hud.results_panel.visible:
			_practice = _bend
			_on_result_action())
	hud.retry_save.pressed.connect(func() -> void:
		if hud.results.get("save_failed", false):
			_save_finish())
	hud.cues_button.pressed.connect(func() -> void:
		ControlPrefs.corner_cues = not ControlPrefs.corner_cues
		SaveService.set_option("corner_cues", ControlPrefs.corner_cues)
		_apply_controls(false))
	hud.title_text = "%s%s%s  /  %s" % [Loc.t(track_def.get("name", "")), Loc.t(" (LONG)") if track_def.has("base") else "", Loc.t(" (REVERSE)") if reverse else "", car_def.get("name", "")]
	if not GameConfig.daily_date.is_empty():
		hud.title_text = "%s  %s  /  %s" % [Loc.t("DAILY RALLY"), GameConfig.daily_date, car_def["name"]]
		hud.timer_label = Loc.t("DAILY RALLY")
		hud.rally_target_m = GameConfig.daily_target_m
		if hud.rally_target_m >= 0:
			hud.timer_label = Loc.t("FRIEND'S TARGET  %d m") % hud.rally_target_m
		hud.next_button.text = Loc.t("FREE RALLY")
	if rival != null and net != null:
		hud.title_text += "  /  " + Loc.t("ONLINE BATTLE") + "  " + Loc.t("PLAYER %d" % net.room.seat)
	elif rival != null:
		hud.title_text += "  /  %s " % (Loc.t("LEAD" if chase.lead else "CHASE") if chase != null else "VS") + String(rival_def["name"])
	if drift_run:
		hud.title_text += "  /  " + Loc.t("DRIFT ATTACK")
	if GameConfig.traffic and track_path != null and not versus:
		traffic = Traffic.new()
		traffic.name = "Traffic"
		traffic.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(traffic)
		traffic.setup(track_path, track_path.length - 40.0, hash(String(track_def.get("id", "")) + ("r" if reverse else "f")), float(theme["grip"]))
		traffic.overtaken.connect(func(n: int) -> void:
			_split_text = Loc.t("OVERTAKE  %d") % n
			_split_timer = 1.6)
		traffic.bumped.connect(func(_n: int) -> void:
			_split_text = Loc.t("CONTACT!")
			_split_timer = 1.2
			_wall_hit_pending = true)          # a bump throws the drift chain away, like a rail
		hud.title_text += "  /  " + Loc.t("TRAFFIC")
	if not track_def.is_empty():
		best_ms = SaveService.best_ms(_key(), car_def["id"])
	hud.set_track(track_path)
	hud.touch_layout = touch_controls.visible
	hud.debug_label.visible = web.query_param("debug") == "1"
	touch_controls.touch_detected.connect(func() -> void: hud.touch_layout = true)
	if track_path != null:
		director = RaceDirector.new()
		director.countdown_tick.connect(_on_countdown_tick)
		director.checkpoint_passed.connect(_on_checkpoint)
		director.finished.connect(_on_finished)
		_beep = _sfx("beep")
		_go = _sfx("go")
		_progress_index = track_path.nearest_index(car.global_position)
		car.wall_hit.connect(func(_impact: float) -> void: _wall_hit_pending = true)
		best_drift = SaveService.best_drift(_key(), car_def["id"])
		_record_splits = SaveService.best_splits(_key(), car_def["id"])
		if not versus and traffic == null and stage == null and not drift_run:
			_coach = CornerCoach.new(track_path, track_path.distance_at(track_path.nearest_index(_spawn.origin)), track_path.length - 40.0)
			_show_ghost = web.query_param("ghost") != "0"
		if _show_ghost:
			ghost_play = GhostRun.load_run(_key(), car_def["id"])
			if ghost_play == null:
				# No record yet: race the baked pace run (a tidy, unhurried lap) instead.
				var pace := "res://game/resources/ghosts/%s.res" % TrackCatalog.run_key(track_def, reverse).to_lower()
				if ResourceLoader.exists(pace):
					ghost_play = GhostRun.new()
					ghost_play.data = (load(pace) as GhostData).data
					ghost_is_pace = true
		_build_ghost()
		# Dev starts (?s=) skip the countdown and never count for records.
		var s0 := track_path.distance_at(_progress_index)
		_run_counts = not s_param.is_valid_float() and s0 < 60.0
		director.start(track_path.length, s0, _run_counts)      # (3rd argument: countdown, skipped for dev starts)
		_run_counts = _run_counts and _auto == null      # the test autopilot (?auto=1) never sets records
		director.valid = director.valid and _run_counts
		_rally_open_road()
	_on_layout_changed()
	_warm_up()


## Behind the loading card, draw the whole course once and every effect the race can show (tunnel
## lamps on the car, tyre smoke, sparks, petals...). WebGL compiles a shader the first time something
## is drawn with it; done here instead of on the road, where it froze the picture for a second or two
## on a phone. The race clock is held (tree paused) meanwhile.
func _warm_up() -> void:
	if DisplayServer.get_name() == "headless" or track_path == null:
		if net != null:
			get_tree().paused = true
			await _net_wait_for_go()
			get_tree().paused = false
		LoadingOverlay.close(get_tree())
		return
	LoadingOverlay.open(get_tree())
	var t0 := Time.get_ticks_msec()
	var was_paused := get_tree().paused
	get_tree().paused = true
	var cam_xf := camera.global_transform
	var cam_far := camera.far
	var cam_fov := camera.fov
	# whole course in view
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for i in range(0, track_path.count(), 8):
		mn = mn.min(track_path.positions[i])
		mx = mx.max(track_path.positions[i])
	var mid := (mn + mx) * 0.5
	var span := maxf(mx.x - mn.x, mx.z - mn.z) + 200.0
	camera.far = span * 3.0
	camera.fov = 75.0
	camera.global_position = mid + Vector3(0.0, span * 0.8, span * 0.45)
	camera.look_at(mid, Vector3.UP)
	# a lamp on the car (tunnel / street lights) and every particle emitter running
	var lamp := OmniLight3D.new()
	lamp.omni_range = 9.0
	lamp.light_energy = 2.0
	car.add_child(lamp)
	lamp.position = Vector3(0, 2.5, 0)
	var emitters: Array[Node] = find_children("*", "CPUParticles3D", true, false)
	var modes: Array[int] = []
	var was_on: Array[bool] = []
	for e: Node in emitters:
		modes.append(e.process_mode)
		was_on.append((e as CPUParticles3D).emitting)
		e.process_mode = Node.PROCESS_MODE_ALWAYS
		(e as CPUParticles3D).emitting = true
	for k in 2:
		await get_tree().process_frame
	camera.global_transform = cam_xf
	camera.far = cam_far
	camera.fov = cam_fov
	for k in 3:
		await get_tree().process_frame
	lamp.queue_free()
	for j in emitters.size():
		var p := emitters[j] as CPUParticles3D
		if not is_instance_valid(p):
			continue
		p.process_mode = modes[j] as Node.ProcessMode
		if not was_on[j]:
			p.emitting = false
			p.restart()
			p.emitting = false
	print("[timing] warm-up %d ms" % (Time.get_ticks_msec() - t0))
	if net != null:
		await _net_wait_for_go()
	get_tree().paused = was_paused
	LoadingOverlay.close(get_tree())


func _build_environment() -> void:
	# Photographed sky (CC0 Poly Haven, tonemapped) drives ambient light and paint reflections.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var panorama := TrackBuilder.ph(theme["sky"])
	CarVisualBuilder.set_environment(theme, panorama)
	if theme["golden_hour"]:
		var sunset := ShaderMaterial.new()
		sunset.shader = load("res://game/assets/shaders/sunset_sky.gdshader")
		sunset.set_shader_parameter("panorama", panorama)
		sunset.set_shader_parameter("energy", theme["sky_energy"])
		sunset.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
		sky.sky_material = sunset
	else:
		var mat := PanoramaSkyMaterial.new()
		mat.panorama = panorama
		mat.energy_multiplier = float(theme["sky_energy"])
		sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	var amb: Color = theme["ambient_color"]
	if amb.a > 0.0 or amb.r + amb.g + amb.b > 0.0:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(amb.r, amb.g, amb.b)
		env.ambient_light_sky_contribution = 0.0
	else:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = float(theme["ambient_energy"])
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(theme["exposure"])
	env.tonemap_white = 8.0
	# Bloom on bright things (lamps, tail lights, shop signs, sun glints) + a light colour grade.
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.85
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.35
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.adjustment_enabled = true
	env.adjustment_contrast = 0.99 if theme["fill_light"] else 1.015
	env.adjustment_saturation = 1.02
	world_env = env
	env.fog_enabled = true
	env.fog_light_color = theme["fog_color"]
	env.fog_density = float(theme["fog_density"])
	env.fog_sky_affect = 0.32 if theme["fill_light"] else 0.08
	# Haze lights up towards the sun (strongest with a low sun), as it does outdoors.
	env.fog_sun_scatter = float(theme["sun_scatter"])
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = theme["sun_euler"]
	sun.light_energy = float(theme["sun_energy"])
	sun.light_color = theme["sun_color"]
	sun.light_specular = 0.48
	shadows_on = bool(theme["shadows"])
	sun.shadow_enabled = shadows_on
	# Desktop: two cascades, so the shadows next to the car are crisp and distant ones still reach.
	# Phones keep the single map (half the shadow draw cost).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if is_phone else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_blend_splits = not is_phone
	sun.directional_shadow_max_distance = 74.0 if is_phone else 125.0
	sun.directional_shadow_fade_start = 0.72
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.05
	sun.shadow_blur = 1.35
	add_child(sun)


## Versus mode: a second real car, on the right of the grid, driven by PathDriver. It lives on its
## own collision layer: both cars hit the rails, but each other only through Rival.contact().
func _add_rival() -> void:
	var track_i := 0
	var tracks := TrackCatalog.all()
	for i in tracks.size():
		if tracks[i]["id"] == track_def.get("id", ""):
			track_i = i
	rival_def = Rival.pick_def(car_def, track_i + (1 if reverse else 0))
	var paint := -1
	if net != null:                    # the other player's own car and colour
		rival_def = CarCatalog.get_def(String(net.room.peer.get("car", "gt")))
		paint = int(net.room.peer.get("paint", 0))
	rival = ArcadeCar.new()
	rival.name = "Rival"
	rival.spec = CarCatalog.make_spec(rival_def, float(theme["grip"]))
	rival.look = CarCatalog.look(rival_def, paint)
	rival.assist_path = track_path
	rival.transform = track_path.transform_at(22.0, Rival.GRID_LATERAL * (-1.0 if net != null and net.room.seat == NetRoom.Seat.TWO else 1.0), 0.05)
	if chase != null:
		rival.transform = track_path.transform_at(track_path.distance_at(track_path.nearest_index(car.global_position)) + (-Chase.LEAD_HEAD_M if chase.lead else Chase.HEAD_M), 0.0, 0.05)
	rival.collision_layer = 2
	rival.collision_mask = 1          # the world only
	car.collision_layer = 4           # ...and the player leaves layer 1, or the rival would hit it like a wall
	rival.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(rival)
	if net != null:
		rival.set_physics_process(false)     # placed from the other player's reports, not simulated here
		_net_pos = rival.global_position
		_net_basis = rival.global_basis
	_rival_spawn = rival.global_transform
	rival_driver = PathDriver.new(track_path)
	rival_driver.index = track_path.nearest_index(rival.global_position)
	var snd := RivalSound.new()
	snd.name = "RivalSound"
	snd.rival = rival
	snd.listener = car
	snd.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(snd)


func _physics_process(dt: float) -> void:
	if director == null or get_tree().paused:
		return
	# Past the flag there are only 40 m of road left: more than the brakes alone can do from top speed.
	if director.phase == RaceDirector.Phase.FINISHED:
		_slow_after_flag(car, dt)
	if traffic != null:
		traffic.step(dt, car, track_path.distance_at(_progress_index), director.phase != RaceDirector.Phase.COUNTDOWN)
	if rival == null:
		return
	if net != null:
		_net_step(dt)
		return
	if rival_finish_s >= 0.0:
		_slow_after_flag(rival, dt)
	if director.phase == RaceDirector.Phase.FINISHED:
		_after_flag_s += dt
		_vs_result()
	var racing := director.phase != RaceDirector.Phase.COUNTDOWN and rival_finish_s < 0.0
	var frame := VehicleInputFrame.new()
	if racing:
		var gap := rival_gap_m()
		rival_driver.lat_accel_budget = Rival.budget_for(gap, GameConfig.versus)
		rival_driver.max_speed = rival.spec.max_speed * Rival.speed_share_for(gap)
		var ahead_i := mini(rival_driver.index + 8, track_path.count() - 1)
		var want := Rival.lane_for(gap, _lateral(car, _progress_index), _lateral(rival, rival_driver.index), track_path.curvature[ahead_i])
		rival_driver.lane = move_toward(rival_driver.lane, want, 3.0 * dt)
		frame = rival_driver.drive(rival)
		if Rival.should_yield(gap, _lateral(rival, rival_driver.index)):
			frame.throttle = 0.0
		# Wedged against a rail: put it back on the road, like the player's own recovery.
		_rival_stuck = _rival_stuck + dt if rival.state.speed() < 2.0 and director.elapsed > 3.0 else 0.0
		if _rival_stuck > 2.5:
			_rival_stuck = 0.0
			rival.reset_to_spawn(TrackBuilder.spawn_transform(track_path, rival_driver.progress()))
		if rival_driver.progress() >= director.finish_s:
			rival_finish_s = director.elapsed + _after_flag_s
			_vs_result()
		if chase != null and director.phase == RaceDirector.Phase.RUNNING:
			chase.step(dt, gap)
			if chase.escaped and not chase.lead:
				director.abort()
	else:
		# On the grid / past the flag: keep steering down the road, no throttle.
		rival_driver.lane = move_toward(rival_driver.lane, 0.0, 3.0 * dt)
		frame = rival_driver.drive(rival)
		frame.throttle = 0.0
		frame.brake = 1.0 if rival.state.v_fwd > 0.6 else 0.0
	rival.set_input(frame)
	if net == null:
		_car_contact(dt)


## Endless rally: the director keeps the clock and the countdown, but there is no finish line and no
## sector split - the RallyRules clock ends the run.
func _rally_open_road() -> void:
	if stage == null:
		return
	director.finish_s = INF
	director.checkpoints.clear()
	_next_gate = 0


func _slow_after_flag(c: ArcadeCar, dt: float) -> void:
	var v := c.state.speed()
	if stage != null:
		if v > 0.3:
			c.nudge(-c.velocity.normalized() * minf(9.0 * dt, v))     # time up: roll to a stop wherever it is
		return
	# Only in the run-off itself: a car put back somewhere else on the course is left alone.
	var at := track_path.distance_at(track_path.nearest_index(c.global_position))
	var in_runoff := at >= director.finish_s - 5.0
	if lap_length > 0.0 and int(track_def.get("laps", 1)) > 1:
		# Circuit: every lap lies on the same road, so a whole-path search answers with lap 1. The
		# run-off is the stretch of the LAP from the line onwards, carrying on round onto the grid straight.
		var d := fposmod(at, lap_length)
		var line := fposmod(director.finish_s, lap_length)
		in_runoff = fposmod(d - (line - 5.0), lap_length) <= 200.0
	if v > 0.3 and in_runoff:
		c.nudge(-c.velocity.normalized() * minf(14.0 * dt, v))


func _lateral(c: ArcadeCar, index: int) -> float:
	return (c.global_position - track_path.positions[index]).dot(track_path.right(index))


## Metres the rival is ahead (+) or behind (-) of the player along the road.
func rival_gap_m() -> float:
	return rival_driver.progress() - track_path.distance_at(_progress_index)


func _car_contact(dt: float) -> void:
	var d := rival.global_position - car.global_position
	if d.length_squared() > 36.0:
		return
	var fwd := -car.global_transform.basis.z
	var right := car.global_transform.basis.x
	var rel := car.velocity - rival.velocity
	var a := Rival.contact(d.dot(fwd), d.dot(right), rel.dot(fwd) * signf(d.dot(fwd)),
		(car.spec.width + rival.spec.width) * 0.5 + 0.4, (car.spec.length + rival.spec.length) * 0.5 + 0.1, rel.dot(right) * signf(d.dot(right)))
	if a == Vector2.ZERO:
		return
	var dv := (right * a.x + fwd * a.y) * dt
	rival.nudge(dv)
	car.nudge(-dv)


## One shared beam for the two headlamps. On unlit stages a soft cool bounce reveals the car.
func _add_car_lights() -> void:
	if theme.get("headlight", false):
		var unlit_stage := bool(theme["fill_light"])
		var beam := SpotLight3D.new()
		beam.name = "Headlight"
		beam.position = Vector3(0, 0.78, -1.7)
		beam.rotation_degrees = Vector3(-4.0, 0, 0)
		beam.spot_range = 88.0 if unlit_stage else 55.0
		beam.spot_angle = 43.0 if unlit_stage else 33.0
		# Range falloff controls the reach down the road. Soften the cone separately.
		beam.spot_attenuation = 0.21 if unlit_stage else 0.64
		beam.spot_angle_attenuation = 0.48
		beam.light_energy = 16.0 if unlit_stage else 6.0
		beam.light_color = Color(1.0, 0.97, 0.9)
		beam.light_specular = 0.45
		beam.shadow_enabled = false
		car.visual_root.add_child(beam)
		if rival != null:
			# The rival's own lamps: a shorter, dimmer beam (it only has to read as "a car with its lights on").
			var rb := beam.duplicate() as SpotLight3D
			rb.name = "RivalHeadlight"
			rb.spot_range = 30.0
			rb.spot_attenuation = 0.7
			rb.light_energy = 4.0
			rival.visual_root.add_child(rb)
	if theme.get("fill_light", false):
		var fill := OmniLight3D.new()
		fill.name = "StreetFill"
		fill.position = Vector3(-2.4, 4.1, 4.0)
		fill.omni_range = 11.5
		fill.omni_attenuation = 0.8
		fill.light_energy = float(theme.get("fill_energy", 4.5))
		fill.light_color = Color(0.84, 0.89, 1.0)
		fill.light_specular = 0.09
		fill.shadow_enabled = false
		car.add_child(fill)


## Real-time shadows are the first thing to go when the device cannot hold frame rate; the baked
## leaf-shadow dapple in the road / terrain shaders takes over so the road never looks flat.
func set_shadows(on: bool) -> void:
	shadows_on = on
	sun.shadow_enabled = on
	# Leaf shadows need a canopy and direct sun. Night headlights should illuminate clean asphalt.
	var shade := 0.0
	if not on and bool(theme["shadows"]) and int(theme["bake"]["tree_count"]) > 0:
		shade = clampf(float(theme["sun_energy"]) * 0.23, 0.0, 0.32)
	var track := get_node_or_null("Track")
	if track is RallyStage:
		(track as RallyStage).set_shade(shade)
	elif track != null:
		for key: String in ["road_material", "terrain_material"]:
			if track.has_meta(key):
				(track.get_meta(key) as ShaderMaterial).set_shader_parameter("shade_strength", shade)


func _auto_quality(stats: Dictionary) -> void:
	if _quality_locked or float(stats.get("window_s", 0.0)) < 6.0:
		return
	var fps := float(stats.get("median_fps", 60.0))
	var step := QualityLadder.next_step(fps, {"shadows": shadows_on,
		"msaa_glow": get_viewport().msaa_3d != Viewport.MSAA_DISABLED or world_env.glow_enabled,
		"fx": fx_on, "scale": get_viewport().scaling_3d_scale > 0.8})
	if step == "":
		_quality_locked = true
		return
	_drop_quality(step)
	# Remembered (this device, every later race): each step re-compiles shaders or re-allocates
	# buffers, a 1-2 s freeze on a phone, so it must not happen again mid-race in every run.
	SaveService.set_number(AUTO_QUALITY_KEY, QualityLadder.STEPS.find(step) + 1)
	perf.reset()
	print("[TougeRun] quality: %s off (median fps %.0f)" % [step, fps])


const AUTO_QUALITY_KEY := "auto_quality_steps"   ## how many ladder steps this device needed (saved)

func _drop_quality(step: String) -> void:
	match step:
		"shadows":
			set_shadows(false)
		"msaa_glow":
			get_viewport().msaa_3d = Viewport.MSAA_DISABLED
			world_env.glow_enabled = false
		"fx":
			set_fx(false)
		"scale":
			get_viewport().scaling_3d_scale = 0.75


## Before the first frame: the ladder steps this device needed in earlier races.
func _apply_saved_quality() -> void:
	var n := clampi(SaveService.number(AUTO_QUALITY_KEY, 0), 0, QualityLadder.STEPS.size())
	for k in n:
		_drop_quality(QualityLadder.STEPS[k])
	if n > 0:
		print("[TougeRun] quality: %d saved step(s) applied at load" % n)


## Player choice in the pause menu. Low = every step of the ladder at once, and it stays there;
## Auto = full quality again, with the ladder free to step down if the device cannot keep up.
func set_quality_low(low: bool) -> void:
	quality_low = low
	set_shadows(false if low else bool(theme["shadows"]))
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low else (Viewport.MSAA_2X if is_phone else Viewport.MSAA_4X)
	world_env.glow_enabled = not low
	set_fx(not low)
	get_viewport().scaling_3d_scale = 0.75 if low else 1.0
	_quality_locked = low
	if perf != null:
		perf.reset()
	if hud != null:
		hud.set_quality_label(low)


func _toggle_quality() -> void:
	set_quality_low(not quality_low)
	if not quality_low:
		SaveService.set_number(AUTO_QUALITY_KEY, 0)     # AUTO again: start from full quality
	SaveService.set_option("quality_low", quality_low)


## Decorative particles (wind streaks, snowfall). Tyre smoke and sparks stay: they are gameplay feedback.
func set_fx(on: bool) -> void:
	fx_on = on
	if speed_fx != null:
		speed_fx.streaks_enabled = on
	if _snowfall != null:
		_snowfall.emitting = on
		_snowfall.visible = on


## Snowfall that travels with the camera: flakes are emitted in a box ahead of and above the lens
## (CPU particles: fine on WebGL 2).
func _make_snowfall() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Snowfall"
	p.amount = 320
	p.lifetime = 1.6
	p.preprocess = 1.6
	p.local_coords = true          # the cloud rides with the camera: density stays the same at any speed
	p.position = Vector3(0, 3.0, -7.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(6.5, 2.5, 6.0)
	p.direction = Vector3(0.25, -1.0, 0.5)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 3.2
	p.initial_velocity_max = 5.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var quad := QuadMesh.new()
	quad.size = Vector2(0.075, 0.075)
	p.mesh = quad
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 16
	tex.height = 16
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, 0.9)
	m.disable_fog = true
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Chase view <-> bonnet view (key C / V, or the pause-menu button). Remembered between sessions.
func toggle_view() -> void:
	if hud.camera_panel.visible:
		return
	camera.hood = not camera.hood
	SaveService.set_option("hood_view", camera.hood)
	hud.set_view_label(camera.hood)
	if not camera.hood:
		camera.snap_to_target()


func _toggle_music() -> void:
	var on := not SaveService.option("music", true)
	SaveService.set_option("music", on)
	hud.set_music_label(on)
	if on:
		_play(_music)
	else:
		_music.stop()


func _sfx(name: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var path := "res://game/assets/audio/%s.res" % name
	if ResourceLoader.exists(path):
		p.stream = load(path)
	p.volume_db = -8.0
	add_child(p)
	return p


func _play(p: AudioStreamPlayer) -> void:
	if p != null and p.stream != null and DisplayServer.get_name() != "headless":
		p.play()


## Every input frame goes through here: reset = recover on the road (not back to the start), and
## the car gets neutral input while the race is not running (countdown / after the finish).
func _on_frame(frame: VehicleInputFrame) -> void:
	if _auto != null and director != null and not frame.reset:
		frame = _auto.drive(car)               # dev aid ?auto=1: the test autopilot drives (browser end-to-end checks)
		if director.elapsed < _auto_hold:      # ?autohold=0.5: the autopilot leaves the line late (finish-gap tests)
			frame = VehicleInputFrame.new()
	elif ControlPrefs.brake_level > 0 and _brake_plan != null and director != null and not director.input_locked():
		frame = ControlPrefs.with_auto_brake(frame, _brake_plan.assist_pedals(_progress_index, car.state.speed()))
	if _menu_open:
		frame = VehicleInputFrame.new()          # online pause menu over a running race: hands off
	if frame.reset:
		frame.reset = false
		recover_car()
	if director != null and director.input_locked():
		var hold := VehicleInputFrame.new()
		# After the finish: brake to a stop, then release (a held brake at standstill means reverse).
		hold.brake = 1.0 if director.phase == RaceDirector.Phase.FINISHED and car.state.v_fwd > 0.6 else 0.0
		car.set_input(hold)
		# On the line: the throttle revs the engine (sound + tachometer) but the car stays put.
		car_fx.rev_throttle = frame.throttle if director.phase == RaceDirector.Phase.COUNTDOWN else 0.0
	else:
		car_fx.rev_throttle = 0.0
		car.set_input(frame)


## Push ControlPrefs into the input layer, the touch layout and the browser's motion sensor.
func _apply_controls(save: bool) -> void:
	if save:
		if net != null:
			ControlPrefs.save_tilt()           # online: only tilt can change; keep the player's own help
		else:
			ControlPrefs.save()
	input_adapter.auto_gas = ControlPrefs.auto_gas
	ControlPrefs.apply_to_spec(car.spec, _base_spec)
	if (ControlPrefs.brake_level > 0 or ControlPrefs.corner_cues) and track_path != null:
		if _brake_plan == null:
			_brake_plan = PathDriver.new(track_path)
		_brake_plan.configure_assist(car.spec)
	web.tilt_enable(ControlPrefs.tilt)
	if not ControlPrefs.tilt:
		_tilt_state = "off"
		input_adapter.tilt_steer = 0.0
	hud.refresh_controls(_tilt_state)


## Each frame: the phone's roll angle becomes steering (lightly smoothed; the sensor is noisy).
func _update_tilt(delta: float) -> void:
	if not ControlPrefs.tilt:
		return
	var rep := ControlPrefs.parse_report(web.tilt_report())
	if rep["state"] != _tilt_state:
		_tilt_state = rep["state"]
		hud.refresh_controls(_tilt_state)
	var want := ControlPrefs.tilt_steer(float(rep["deg"]), ControlPrefs.tilt_level) if _tilt_state == "on" and not get_tree().paused else 0.0
	input_adapter.tilt_steer = lerpf(input_adapter.tilt_steer, want, 1.0 - exp(-22.0 * delta))


## Put the car back on the centreline where it is, stopped, pointing down the road (+ time penalty).
func recover_car() -> void:
	if track_path == null or director == null:
		car.reset_to_spawn()
		return
	if director.phase != RaceDirector.Phase.RUNNING:
		return
	var s := maxf(track_path.distance_at(_progress_index) - 6.0, 0.0)
	car.reset_to_spawn(TrackBuilder.spawn_transform(track_path, s))
	camera.snap_to_target()
	director.add_reset_penalty()


func restart_run() -> void:
	if net != null:                       # online: RETRY goes back to the room, where PLAYER 1 starts again
		GameConfig.menu_page = 7
		go_to_menu()
		return
	set_paused(false)
	if director == null:
		car.reset_to_spawn()
		return
	if stage != null:
		stage.rebuild()                       # the same stage again from the start line
		rally.reset()
	var grid_s := track_path.distance_at(track_path.nearest_index(_spawn.origin))
	var launch_s := _practice.approach_s(track_path, grid_s) if _practising else grid_s
	car.reset_to_spawn(TrackBuilder.spawn_transform(track_path, launch_s) if _practising else _spawn)
	if rival != null:
		rival.reset_to_spawn(_rival_spawn)
		rival_driver.index = track_path.nearest_index(rival.global_position)
		rival_driver.lane = 0.0
		rival_finish_s = -1.0
		_after_flag_s = 0.0
		_rival_stuck = 0.0
		if chase != null:
			chase.reset()
	if traffic != null:
		traffic.reset()
	if car_fx != null:
		car_fx.clear_marks()
	camera.snap_to_target()
	_progress_index = track_path.index_at(launch_s)
	if _coach != null:
		_coach.reset(launch_s)
	if _auto != null:
		_auto.index = _progress_index
	if _brake_plan != null:
		_brake_plan.index = _progress_index
	new_record = false
	hud.results = {}
	_split_text = ""
	drift_score.reset()
	_drift_timed_out = false
	_drift_rank = 0
	_lap_shown = 1
	ghost_rec.clear()
	_ghost_index = -1
	_wall_hit_pending = false
	_run_counts = _auto == null and not _practising
	director.start(track_path.length, track_path.distance_at(_progress_index), true)
	if _practising:
		director.checkpoints.clear()
		director.finish_s = _practice.finish_s
		director.timing_gate = _practice.start_s if _practice.corner > 0 or _practice.sector > 1 else -1.0
		_ghost_index = track_path.index_at(_practice.start_s)
		hud.title_text = Loc.t("PRACTISE SECTOR %d") % _practice.sector
		if _practice.corner > 0:
			hud.title_text = _practice.label()
		hud.timer_label = hud.title_text
		best_ms = SaveService.best_ms(_practice.record_key(_key()), car_def["id"])
		hud.next_button.text = Loc.t("FULL RACE")
		hud.split_delta_ms = Hud.NO_DELTA
	director.valid = director.valid and _run_counts
	_rally_open_road()


func _on_countdown_tick(number: int) -> void:
	_play(_go if number == 0 else _beep)
	if number == 0:
		car_fx.launch()
		_net_go_ms = Time.get_ticks_msec()


func _on_checkpoint(index: int, time_ms: int) -> void:
	_split_text = Loc.t("SECTOR %d   %s") % [index + 1, SaveService.format_ms(time_ms)]
	# Against the same checkpoint of the record run (none on a first run or after a practice start).
	hud.split_delta_ms = time_ms - int(_record_splits[index]) if director.valid and index < _record_splits.size() else Hud.NO_DELTA
	_split_timer = 2.5
	_play(_beep)


## Records key of this run (traffic runs keep their own times).
func _key() -> String:
	return GameConfig.mode_key(TrackCatalog.run_key(track_def, reverse)) if traffic != null or drift_run else TrackCatalog.run_key(track_def, reverse)


## Medal reference lap: the pace car's, with an allowance for getting through traffic.
func _pace_ms() -> int:
	var pace := Medals.pace_ms(TrackCatalog.run_key(track_def, reverse))
	return int(pace * TRAFFIC_PACE_FACTOR) if traffic != null else pace


func _on_finished(final_ms: int) -> void:
	if _practising:
		var practice_key := _practice.record_key(_key())
		hud.results = {"practice": _practice.sector, "final_ms": final_ms,
			"reference_ms": _practice.reference_ms, "best_ms": SaveService.best_ms(practice_key, car_def["id"])}
		if _practice.corner > 0:
			hud.results["corner"] = _practice.label()
			hud.results["speeds"] = _coach.samples.get(str(_practice.corner), {})
			hud.results["previous"] = _practice.speeds
		_save_finish()
		return
	if net != null:
		_net_fin_ms = Time.get_ticks_msec()
	if net != null and _net_go_ms > 0:
		# Online the result is the wall-clock time from the shared GO to the line (plus reset penalties):
		# a phone that went to the background, or a paused tab, does not stop its own race clock.
		final_ms = maxi(final_ms, Time.get_ticks_msec() - _net_go_ms + director.penalty_ms)
		# "the other car is still short of the line" only proves a win once this player's whole time,
		# reset penalties included, has run out (review 2026-11-18, B139: 62.000 with penalties showed
		# WIN, then LOSE to a 61.700 that crossed the line after this car)
		_net_fin_ms = _net_go_ms + final_ms
	if net == null and stage == null:
		# the results card offers NEXT COURSE: fetch its scenery while the player reads the card
		var nid := GameConfig.next_track_id(track_def.get("id", GameConfig.track_id))
		var ahead := ContentPacks.for_race(nid, GameConfig.reverse, GameConfig.car_id)
		if not ahead.is_empty():
			ContentPacks.ensure(get_tree(), ahead)
	if net != null and not _net_finish_sent:
		_net_finish_sent = true
		for k in 3:
			net.room.send({"t": "fin", "n": GameConfig.online_nonce, "ms": final_ms})
	if hud.show_help:
		hud.show_help = false                 # finished once: the player knows the controls
		SaveService.set_option("help_done", true)
	var key := _key()
	var prev := SaveService.best_ms(key, car_def["id"])
	var reference_elapsed := SaveService.best_elapsed(key, car_def["id"])
	if reference_elapsed == 0 and ghost_play != null and not ghost_is_pace:
		reference_elapsed = roundi(ghost_play.duration() * 1000.0)
	_practice = null
	_bend = null
	if director.valid and rival == null and net == null and stage == null and traffic == null and not drift_run and director.splits_ms.size() == 2:
		var previous := _record_splits.duplicate()
		previous.append(reference_elapsed)
		_practice = SectorPractice.choose(director, track_path.distance_at(track_path.nearest_index(_spawn.origin)), previous)
		_practice.set_reference(_record_splits, reference_elapsed)
		var old := SaveService.corners(key, car_def["id"])
		_bend = _coach.select_bend(_practice, old)
		if _bend != null:
			_set_bend_reference(old)
	drift_score.bank()
	if net != null:
		hud.finish_banner_s = NET_BANNER_S
		_play(_go)
	hud.results = {"time_ms": director.time_ms(), "penalty_ms": director.penalty_ms, "final_ms": final_ms,
		"best_ms": best_ms, "prev_best_ms": prev, "new_record": new_record, "valid": director.valid,
		"splits": Array(director.splits_ms), "drift": drift_score.total, "drift_best_chain": drift_score.best_chain,
		"drift_best": best_drift, "drift_record": false,
		"pace_ms": _pace_ms(), "medal": Medals.rank_for(final_ms if director.valid else 0, _pace_ms())}
	if drift_run:
		hud.results["drift_run"] = {"points": drift_score.total, "best": best_drift, "new_best": false, "timed_out": _drift_timed_out,
			"medal": DriftRules.rank_for(drift_score.total, _pace_ms()) if _run_counts else 0, "best_chain": drift_score.best_chain}
	if stage != null:
		var distance_key := "rally_best_m" if GameConfig.daily_date.is_empty() else "daily_rally_" + GameConfig.daily_date
		var best_m := SaveService.number(distance_key, 0)
		var dist := int(rally.distance_m)
		hud.results["rally"] = {"distance_m": dist, "best_m": best_m, "new_best": false, "gates": rally.gates, "seed": stage.stage_seed, "look": RallyStage.LOOK_NAMES[track_def["theme"]]}
		if hud.rally_target_m >= 0:
			hud.results["rally"]["target_m"] = hud.rally_target_m
	_save_finish()
	if traffic != null:
		hud.results["traffic"] = {"overtakes": traffic.overtakes, "hits": traffic.hits, "total": traffic.total()}
	if rival != null:
		hud.results["versus"] = {"win": false, "gap_s": 0.0, "rival": rival_def["name"], "level": GameConfig.versus}
		if chase != null:
			# chase battles end on the gap between the cars, not a race to the line
			var left := director.finish_s - rival_driver.progress()
			var gap := Rival.result_gap(float(final_ms) / 1000.0, rival_finish_s, left, rival.state.speed()) if rival_finish_s >= 0.0 \
				else director.elapsed + Rival.result_gap(0.0, -1.0, left, rival.state.speed()) - float(final_ms) / 1000.0
			hud.results["versus"]["win"] = gap > 0.0
			hud.results["versus"]["gap_s"] = absf(gap)
		elif net == null:
			_vs_result()
		if net != null:
			_net_result()
		if chase != null:
			var vs: Dictionary = hud.results["versus"]
			vs["chase"] = true
			vs["lead"] = chase.lead
			vs["escaped"] = chase.escaped
			vs["tail_s"] = chase.tail_s
			vs["passes"] = chase.passes
			if chase.escaped and not chase.lead:
				vs["win"] = false
	_play(_go)


func _set_bend_reference(samples: Dictionary) -> void:
	_bend.speeds = samples.get(str(_bend.corner), {})
	_bend.reference_ms = int(_bend.speeds.get("ms", 0))
	_bend.reference_start_ms = int(_bend.speeds.get("begin", 0))


## Retry the frozen result without sending another finish packet or changing the race.
func _save_finish() -> void:
	var r := hud.results
	var key := _key()
	var id := String(car_def["id"])
	var ok := true
	if _practising:
		key = _practice.record_key(key)
		if _auto == null:
			var speeds: Dictionary = r.get("speeds", {})
			var saved := SaveService.save_result(key, id, r.final_ms, 0, [], 0, null, speeds)
			ok = saved.ok
			if saved.time and _practice.corner > 0:
				_practice.speeds = speeds
		best_ms = SaveService.best_ms(key, id)
		r.best_ms = best_ms
	elif stage != null:
		var distance_key := "rally_best_m" if GameConfig.daily_date.is_empty() else "daily_rally_" + GameConfig.daily_date
		if _run_counts and RallyRules.is_new_best(int(r.rally.distance_m), SaveService.number(distance_key, 0)):
			ok = SaveService.set_number(distance_key, int(r.rally.distance_m))
			r.rally.new_best = ok
			r.rally.best_m = SaveService.number(distance_key, 0)
	elif _run_counts and (director.valid or drift_run):
		var record_time := 0 if drift_run else int(r.final_ms)
		var replay := ghost_rec if traffic == null and not drift_run else null
		var stored := SaveService.save_result(key, id, record_time, r.drift, r.splits, r.time_ms, replay, _coach.samples if _coach != null else {})
		ok = stored.ok
		best_drift = SaveService.best_drift(key, id)
		r.drift_best = best_drift
		r.drift_record = stored.drift
		if drift_run:
			r.drift_run.best = best_drift
			r.drift_run.new_best = stored.drift
		if stored.time:
			new_record = true
			r.new_record = true
			best_ms = int(r.final_ms)
			r.best_ms = best_ms
			_record_splits = r.splits
			if _show_ghost:
				ghost_play = ghost_rec
				ghost_rec = GhostRun.new()
				ghost_is_pace = false
			if _practice != null:
				_practice.set_reference(_record_splits, r.time_ms)
			if _bend != null:
				_set_bend_reference(_coach.samples)
	r.save_failed = not ok
	hud.retry_save.visible = not ok
	if ok and not _practising:
		if _practice != null:
			hud.offer_practice(_practice, _bend)
		elif _can_share_daily():
			hud.result_action.text = Loc.t("SHARE CHALLENGE")
			hud.result_action.show()
	hud.queue_redraw()


func _can_share_daily() -> bool:
	return stage != null and _run_counts and not GameConfig.daily_date.is_empty() and web.enabled and hud.results.has("rally")


func _process(delta: float) -> void:
	_log_timing(delta)
	if hud != null and hud.banner_showing():
		hud.queue_redraw()                     # the banner's chequers roll
	touch_controls.suppressed = get_tree().paused or _menu_open or hud.results_panel.visible or hud.rotate_panel.visible
	_update_tilt(delta)
	var stats := perf.stats()
	_update_run(delta)
	_auto_quality(stats)
	hud.best_ms = best_ms
	var finished := director != null and director.phase == RaceDirector.Phase.FINISHED
	hud.new_record = new_record and finished
	hud.countdown = director.countdown_number() if director != null else 0
	hud.free_rev_rpm = CarFx.free_rev_rpm(car_fx.rev_throttle) if car_fx != null else 0.0
	hud.go_flash = director != null and director.phase == RaceDirector.Phase.RUNNING and director.timing_gate < 0.0 and director.elapsed < 0.9
	hud.penalty_ms = director.penalty_ms if director != null else 0
	_split_timer = maxf(_split_timer - delta, 0.0)
	hud.split_text = _split_text if _split_timer > 0.0 else ""
	if _practising and director.timing_gate >= 0.0 and director.phase == RaceDirector.Phase.RUNNING:
		hud.split_text = Loc.t("TIMING STARTS IN %d m") % maxi(0, roundi(director.timing_gate - track_path.distance_at(_progress_index)))
	hud.corner_cue = {}
	if ControlPrefs.corner_cues and _brake_plan != null and director != null and director.phase == RaceDirector.Phase.RUNNING and car.state.v_fwd > 0:
		hud.corner_cue = _brake_plan.corner_cue(_progress_index, car.state.speed(), director.finish_s)
	hud.drift = drift_score
	hud.ghost_gap_s = _ghost_gap()
	hud.ghost_label = "PACE" if ghost_is_pace else "BEST"
	if rival != null:
		var racing := director.phase == RaceDirector.Phase.RUNNING
		hud.versus = true
		hud.ghost_visible = true
		hud.ghost_world = rival.global_position
		hud.ghost_gap_s = -rival_gap_m() / maxf(car.state.speed(), 12.0) if racing and director.elapsed > 1.0 else NAN
		hud.rival_done = rival_finish_s >= 0.0
		hud.chase_gap_m = rival_gap_m() if chase != null and racing else NAN
		hud.chase_lead = chase != null and chase.lead
	hud.show_state(car.telemetry, stats, input_adapter.touch.debug_string(),
		(director.final_ms() / 1000.0) if director != null else 0.0, finished, _progress, BuildInfo.short_label(build))
	_publish_timer += delta
	if _publish_timer >= 0.25:
		_publish_timer = 0.0
		var race := {}
		if director != null:
			race = {"phase": RaceDirector.Phase.keys()[director.phase], "countdown": director.countdown_number(),
				"time_ms": director.time_ms(), "penalty_ms": director.penalty_ms, "final_ms": director.final_ms(),
				"splits": Array(director.splits_ms), "valid": director.valid, "new_record": new_record}
		web.publish({
			"build": build,
			"camera": {"distance": camera.distance, "height": camera.height, "look_ahead": camera.look_ahead,
				"steady": camera.steady, "hood": camera.hood, "panel": hud.camera_panel.visible,
				"fov": camera.fov, "shake": Vector2(camera.h_offset, camera.v_offset).length()},
			"perf": stats,
			"telemetry": car.telemetry.to_dict(),
			"input": input_adapter.current.to_dict(),
			"touch": {"fingers": input_adapter.touch.finger_count(), "desc": input_adapter.touch.debug_string()},
			"paused": get_tree().paused or _menu_open,
			"track": track_def.get("id", ""), "reverse": reverse, "car": car_def.get("id", ""), "best_ms": best_ms,
			"tyre_fx": car_fx.debug_state() if car_fx != null else {},
			"quality": {"shadows": shadows_on, "fx": fx_on, "render_scale": get_viewport().scaling_3d_scale, "msaa": get_viewport().msaa_3d, "glow": world_env.glow_enabled},
			"run": {"time_s": snappedf((director.final_ms() / 1000.0) if director != null else 0.0, 0.001), "finished": finished, "progress": snappedf(_progress, 0.0001)},
			"race": race, "coach": {"cue": hud.corner_cue, "enabled": ControlPrefs.corner_cues,
				"practice": _practising, "corner": hud.results.get("corner", ""), "save_failed": hud.results.get("save_failed", false),
				"share": _can_share_daily()},
			"drift": {"total": drift_score.total, "chain": int(drift_score.chain), "mult": drift_score.multiplier(), "best_chain": drift_score.best_chain},
			"controls": {"tilt": ControlPrefs.tilt, "tilt_state": _tilt_state, "tilt_level": ControlPrefs.tilt_level, "tilt_steer": snappedf(input_adapter.tilt_steer, 0.001),
				"auto_gas": ControlPrefs.auto_gas, "auto_brake": ControlPrefs.brake_level > 0, "steer_assist": ControlPrefs.steer_level > 0,
				"brake_level": ControlPrefs.brake_level, "steer_level": ControlPrefs.steer_level, "panel": hud.controls_panel.visible},
			"drift_run": {"on": drift_run, "left_s": snappedf(hud.drift_left_s, 0.01) if drift_run and not is_nan(hud.drift_left_s) else 0.0, "goal": hud.drift_goal, "result": hud.results.get("drift_run", {})},
			"rally": {"on": stage != null, "look": String(track_def["theme"]) if stage != null else "", "seed": stage.stage_seed if stage != null else 0, "time_left": snappedf(rally.time_left, 0.01) if rally != null else 0.0, "distance_m": snappedf(rally.distance_m, 0.1) if rally != null else 0.0,
				"gates": rally.gates if rally != null else 0, "target_m": hud.rally_target_m, "over": rally != null and rally.over, "chunks_live": stage.chunks.size() if stage != null else 0, "chunks_built": stage.chunks_built if stage != null else 0,
				"path_m": snappedf(track_path.length, 0.1) if stage != null else 0.0, "result": hud.results.get("rally", {})},
			"traffic": {"on": traffic != null, "cars": traffic.total() if traffic != null else 0, "overtakes": traffic.overtakes if traffic != null else 0, "hits": traffic.hits if traffic != null else 0},
			"versus": {"on": rival != null, "level": GameConfig.versus, "rival": rival_def.get("id", ""), "gap_m": snappedf(rival_gap_m(), 0.1) if rival != null else 0.0,
				"rival_kmh": snappedf(rival.state.speed() * 3.6, 0.1) if rival != null else 0.0, "rival_finish_s": rival_finish_s,
				"rival_wall_hits": rival.telemetry.wall_hits if rival != null else 0, "rival_resets": rival.telemetry.resets if rival != null else 0,
				"chase": {"on": chase != null, "lead": chase != null and chase.lead, "tail_s": snappedf(chase.tail_s, 0.01) if chase != null else 0.0, "closest_m": snappedf(chase.closest_m, 0.1) if chase != null else 0.0,
					"passes": chase.passes if chase != null else 0, "escaped": chase != null and chase.escaped},
				"result": hud.results.get("versus", {})},
			"ghost": {"loaded": ghost_play != null, "pace": ghost_is_pace, "samples": ghost_play.count() if ghost_play != null else 0, "visible": ghost_node != null and ghost_node.visible, "recording": ghost_rec.count()},
		})


func _update_run(delta: float) -> void:
	if track_path == null or director == null or get_tree().paused:
		return
	_progress_index = track_path.nearest_index(car.global_position, _progress_index)
	var s := track_path.distance_at(_progress_index)
	_progress = s / track_path.length
	if _practising:
		_progress = clampf(inverse_lerp(_practice.start_s, _practice.finish_s, s), 0.0, 1.0)
	var laps := int(track_def.get("laps", 1))
	if laps > 1 and lap_length > 0.0 and stage == null:
		var lap := clampi(int(s / lap_length) + 1, 1, laps)
		if lap != _lap_shown and director.phase == RaceDirector.Phase.RUNNING:
			_lap_shown = lap
			_split_text = Loc.t("FINAL LAP") if lap == laps else Loc.t("LAP %d / %d") % [lap, laps]
			_split_timer = 2.5
			_play(_beep)
		hud.lap_text = Loc.t("LAP %d / %d") % [lap, laps]
	if track_def.has("tunnels"):
		car.update_sky_reflection(TrackCatalog.in_tunnel(track_def, s), delta)
		if rival != null and rival_driver != null:
			rival.update_sky_reflection(TrackCatalog.in_tunnel(track_def, rival_driver.progress()), delta)
		if _snowfall != null:
			_snowfall.emitting = fx_on and not TrackCatalog.in_tunnel(track_def, s, -8.0)      # no petals indoors
	if _coach != null and director.phase == RaceDirector.Phase.RUNNING and (not _practising or _practice.corner > 0):
		_coach.observe(s, int((director.elapsed + delta) * 1000.0), car.state.speed() * 3.6)
	director.update(delta, s)
	var running := director.phase == RaceDirector.Phase.RUNNING
	if stage != null:
		_update_rally(delta, s, running)
	if running:
		if director.valid and stage == null and traffic == null and not drift_run and not _practising:
			ghost_rec.record(director.elapsed, car.global_position, car.state.heading)
		var t := car.telemetry
		var lat := absf((car.global_position - track_path.positions[_progress_index]).dot(track_path.right(_progress_index)))
		drift_score.update(delta, t.drift_state == "DRIFTING", t.slip_angle_deg, t.speed_kmh, _wall_hit_pending,
			TrackBuilder.RAIL_OFFSET - lat - car.spec.width * 0.5)
		if drift_run:
			var left := DriftRules.limit_s(_pace_ms()) - director.elapsed
			hud.drift_left_s = maxf(left, 0.0)
			hud.drift_goal = DriftRules.goal(drift_score.total + int(drift_score.chain), _pace_ms())
			var rank_now := DriftRules.rank_for(drift_score.total, _pace_ms())
			if rank_now > _drift_rank:            # the banked score just reached a medal: say so
				_drift_rank = rank_now
				_split_text = Loc.t("%s REACHED") % Loc.t(Medals.NAMES[rank_now])
				_split_timer = 2.5
				_play(_beep)
			if left <= 0.0:
				_drift_timed_out = true
				director.abort()
	_wall_hit_pending = false
	_update_ghost(running)


func _update_rally(delta: float, s: float, running: bool) -> void:
	stage.ensure(s)
	if running:
		rally.step(delta, s - 22.0)               # the start line (TrackBuilder.spawn_transform)
		while _next_gate < stage.gates.size() and _progress_index >= stage.gates[_next_gate]:
			var bonus := rally.pass_gate(stage.gate_sections[_next_gate])
			_next_gate += 1
			_split_text = Loc.t("CHECKPOINT  +%.1f s") % bonus
			_split_timer = 2.2
			_play(_beep)
		if rally.over:
			director.abort()
	_progress = rally.time_left / RallyRules.MAX_S
	hud.rally_left_s = rally.time_left
	hud.rally_distance_m = rally.distance_m
	_route_timer -= delta
	if _route_timer <= 0.0:
		_route_timer = 0.15
		hud.set_route_window(track_path, _progress_index)


## Translucent copy of the player's car that replays the record run.
func _build_ghost() -> void:
	if ghost_play == null or ghost_node != null:
		return
	ghost_node = Node3D.new()
	ghost_node.name = "Ghost"
	ghost_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(ghost_node)
	CarVisualBuilder.build_visual(ghost_node, car.spec, car.look)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.35, 0.82, 1.0, GHOST_ALPHA)
	_ghost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	for n: Node in ghost_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name in [&"ContactShadow", &"Blur", &"ShadowProxy", &"RearTrim"]:
			mi.visible = false
			continue
		# The ghost has one translucent material. Release the per-car paint overrides
		# before the renderer replaces every surface with the silhouette.
		for surface in mi.get_surface_override_material_count():
			mi.set_surface_override_material(surface, null)
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = 0.35        # a ghost can be a coarse silhouette: far fewer triangles than the hero car
	for n: Node in ghost_node.find_children("*", "Label3D", true, false):
		(n as Label3D).visible = false          # door lettering is not a mesh: it would float, fully opaque, where the ghost is
	ghost_node.visible = false


func _update_ghost(running: bool) -> void:
	if ghost_play == null:
		return
	if ghost_node == null:
		_build_ghost()
	var t := _ghost_time()
	ghost_node.visible = running and t >= 0.0 and t <= ghost_play.duration() + 0.5
	hud.ghost_visible = ghost_node.visible
	if not ghost_node.visible:
		return
	var a := ghost_play.sample(t)
	var b := ghost_play.sample(t + 0.1)
	var pa: Vector3 = a["pos"]
	hud.ghost_world = pa
	var d: Vector3 = (b["pos"] as Vector3) - pa
	var pitch := atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.3))
	ghost_node.global_transform = Transform3D(Basis(Vector3.UP, a["heading"]) * Basis(Vector3.RIGHT, pitch), pa)
	# Fade out when it is right on top of the player so it never hides the road.
	_ghost_mat.albedo_color.a = GHOST_ALPHA * smoothstep(2.5, 9.0, pa.distance_to(car.global_position))


## Seconds ahead (+) or behind (-) of the ghost at the player's current point on the road; NAN if none.
func _ghost_time() -> float:
	if _practising:
		if director.timing_gate >= 0.0 or ghost_is_pace or _practice.reference_ms <= 0:
			return -1.0
		return _practice.reference_start_ms / 1000.0 + director.elapsed
	return director.elapsed


func _ghost_gap() -> float:
	if ghost_play == null or director == null or director.phase != RaceDirector.Phase.RUNNING or director.elapsed < 1.0:
		return NAN
	var t := _ghost_time()
	if t < 0.0 or t > ghost_play.duration():
		return NAN
	var gp: Vector3 = ghost_play.sample(t)["pos"]
	_ghost_index = track_path.nearest_index(gp, _ghost_index)
	var gap_m := track_path.distance_at(_progress_index) - track_path.distance_at(_ghost_index)
	return gap_m / maxf(car.state.speed(), 8.0)


## Results screen: same car and direction on the next course in the list.
func _on_result_action() -> void:
	if _practice != null and hud.results_panel.visible:
		if _practice.corner > 0:
			var previous := SaveService.corners(_practice.record_key(_key()), car_def["id"])
			if not previous.is_empty():
				_practice.speeds = previous
		_race_title = hud.title_text
		_practising = true
		restart_run()
	elif _can_share_daily():
		var metres := int(hud.results["rally"]["distance_m"])
		var caption := Loc.t("I drove %d m in the Touge Run daily rally. Your turn!") % metres
		var shell := JavaScriptBridge.get_interface("window")
		shell.__tougeShareDaily(GameConfig.daily_date, caption, Loc.t("SHARE CHALLENGE"), Loc.t("COPY LINK"), Loc.t("CLOSE"), metres)


func next_course() -> void:
	if _practising:
		_practising = false
		_practice = null
		hud.title_text = _race_title
		hud.timer_label = ""
		best_ms = SaveService.best_ms(_key(), car_def["id"])
		hud.next_button.text = Loc.t("NEXT COURSE")
		restart_run()
		return
	if net != null:                       # online: the course is PLAYER 1's choice in the room
		GameConfig.menu_page = 7
		go_to_menu()
		return
	GameConfig.clear_daily()
	GameConfig.rally_seed = 0             # rally: "next" = another random stage
	GameConfig.track_id = GameConfig.next_track_id(track_def.get("id", GameConfig.track_id))
	get_tree().paused = false
	ContentPacks.go_to_race(get_tree(), scene_file_path, Loc.t(String(TrackCatalog.get_def(GameConfig.track_id).get("name", ""))))


func go_to_menu() -> void:
	if not GameConfig.daily_date.is_empty():
		GameConfig.clear_daily()
		GameConfig.rally_seed = 0
		GameConfig.versus_restored = false
	get_tree().paused = false
	if net != null:
		ControlPrefs.load_saved(true)          # the player's own driving help again
		net.room.racing = false
	get_tree().change_scene_to_file("res://game/scenes/menus/menu.tscn")


var _menu_open: bool = false

func toggle_pause() -> void:
	if hud.camera_panel.visible:
		hud.camera_panel.discard()
		return
	set_paused(not _menu_open)


func set_paused(p: bool) -> void:
	input_adapter.release_all()
	car.set_input(input_adapter.current)
	# Online the race cannot stop for one player: the menu opens over a running race (the car coasts
	# with no input) and the clock keeps going.
	get_tree().paused = p and net == null
	_menu_open = p
	hud.pause_panel.visible = p and not hud.camera_panel.visible
	if not p:
		hud.camera_panel.discard()
		hud.controls_panel.visible = false
	touch_controls.queue_redraw()


func _on_interrupted(reason: String) -> void:
	print("[TougeRun] interrupted: ", reason)
	input_adapter.release_all()
	car.set_input(input_adapter.current)
	if reason != "orientationchange":
		set_paused(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_inside_tree() and input_adapter != null:
			_on_interrupted("focus_out")


func _on_layout_changed() -> void:
	ScreenFit.apply(get_tree())
	if hud == null:
		return
	var portrait := web.is_portrait() if web.enabled else false
	hud.rotate_panel.visible = portrait
	if portrait and not get_tree().paused and not _menu_open:
		set_paused(true)  # never keep driving behind the rotate overlay (AC-011)
	var css := web.safe_area_css()
	if css.is_empty():
		touch_controls.set_safe_insets(0, 0, 0, 0)
		hud.safe_left = 0.0
		hud.safe_right = 0.0
		hud.camera_panel.inset = 0.0
		return
	# CSS px -> canvas px.
	var vp := get_viewport().get_visible_rect().size
	var inner_w := float(css.get("innerWidth", vp.x))
	var k := vp.x / maxf(inner_w, 1.0)
	touch_controls.set_safe_insets(float(css.get("left", 0)) * k, float(css.get("top", 0)) * k,
		float(css.get("right", 0)) * k, float(css.get("bottom", 0)) * k)
	hud.safe_left = float(css.get("left", 0)) * k
	hud.safe_right = float(css.get("right", 0)) * k
	hud.camera_panel.inset = maxf(hud.safe_left, hud.safe_right)


var _t_ready: int = 0

# ---------- online race (two players, NetLink) ----------
var net: NetLink                       ## set when racing the other player of an online room
var _net_pos: Vector3
var _net_basis: Basis
var _net_vel: Vector3 = Vector3.ZERO
var _net_age: float = 0.0              ## seconds since the last state report
var _net_send_t: float = 0.0
var _net_left: bool = false
var _net_finish_sent: bool = false
var _net_go_ms: int = 0                ## wall clock (ms) at this player's GO: online times run from here
var _net_fin_ms: int = 0               ## wall clock at which this player's time (penalties included) ran out
var _net_behind_after: float = -INF    ## s after that finish of the latest report showing the other car short of the line
const NET_SEND_S := 0.1
const NET_BANNER_S := 1.2              ## "FINISH!" banner before the online result card


## Behind the loading card: tell the other player this course is ready; PLAYER 1 says GO once both are.
## Gives up after NET_WAIT_S (the other player never arrived): back to the room page.
const NET_WAIT_S := 25.0

func _net_wait_for_go() -> void:
	LoadingOverlay.open(get_tree()).set_subtitle(Loc.t("Waiting for the other player..."))
	var n := GameConfig.online_nonce
	var peer_loaded := false
	var gone := false
	var t := 0.0
	var tick := 0.0
	while t < NET_WAIT_S and not gone:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		tick -= dt
		if tick <= 0.0:
			tick = 0.5
			net.room.send({"t": "ld", "n": n})
			if net.room.seat == NetRoom.Seat.ONE and not peer_loaded:
				net.room.send({"t": "start", "track": GameConfig.track_id, "dir": "rev" if GameConfig.reverse else "", "long": GameConfig.long_course,
					"time": GameConfig.time_of_day, "weather": GameConfig.weather, "n": n})
		for e: Dictionary in net.take_events():
			if int(e.get("n", -1)) != n and e["t"] != "left":
				continue
			match String(e["t"]):
				"ld":
					peer_loaded = true
				"go":
					if net.room.seat == NetRoom.Seat.TWO:
						return
				"left":
					gone = true
		if peer_loaded and net.room.seat == NetRoom.Seat.ONE:
			for k in 3:
				net.room.send({"t": "go", "n": n})
			# GO reaches PLAYER 2 one message delay later: start our countdown then too
			await get_tree().create_timer(clampf(net.room.latency, 0.0, 0.5), true, false, true).timeout
			return
	# the other player never got here, or left: back to the room page
	GameConfig.menu_page = 7
	go_to_menu()


## VS computer result card (review 2026-11-18, B139): the player's time includes reset penalties, so
## the computer car can still beat it after the player has crossed the line. The card shows a result
## only once it is certain: the computer car's own time, or the race clock running past the player's
## time with the computer car still short of the line. Until then it says "waiting".
func _vs_result() -> void:
	if net != null or chase != null or not hud.results.has("versus"):
		return
	var vs: Dictionary = hud.results["versus"]
	var mine := float(hud.results.get("final_ms", 0)) / 1000.0
	if rival_finish_s >= 0.0:
		if not vs.get("pending", false) and not vs.get("ahead", false) and vs.has("decided"):
			return
		var r := NetResult.shown(mine, rival_finish_s)
		vs.erase("pending")
		vs.erase("ahead")
		vs["decided"] = true
		vs["win"] = r["state"] != "lose"
		vs["draw"] = r["state"] == "draw"
		vs["gap_s"] = float(r["gap"])
	elif director.elapsed + _after_flag_s > mine:
		if vs.get("ahead", false):
			return
		vs.erase("pending")
		vs["win"] = true
		vs["gap_s"] = 0.0
		vs["ahead"] = true                     # "first across the line: still racing" until its time is in
	else:
		if vs.get("pending", false):
			return
		vs["pending"] = true
	hud.queue_redraw()


## Online result card: decided by the two finish times as each player's own race clock measured them
## (both clocks start at the same GO). Until the other player's time arrives the card says so; the
## clocks are not compared with a guess.
func _net_result() -> void:
	if not hud.results.has("versus"):
		return
	var vs: Dictionary = hud.results["versus"]
	vs["rival"] = Loc.t("PLAYER %d" % (3 - net.room.seat))
	var mine := float(hud.results.get("final_ms", 0)) / 1000.0
	if rival_finish_s >= 0.0:
		vs.erase("pending")
		var r := NetResult.shown(mine, rival_finish_s)
		vs["win"] = r["state"] != "lose"
		vs["draw"] = r["state"] == "draw"
		vs["gap_s"] = float(r["gap"])
	elif _net_left:
		vs.erase("pending")
		vs["win"] = true
		vs["gap_s"] = 0.0
		vs["left"] = true
	elif NetResult.shown(mine, -1.0, _net_behind_after)["state"] == "win":
		# certain: the other car was seen short of the line after this player crossed it
		vs.erase("pending")
		vs["win"] = true
		vs["gap_s"] = 0.0
		vs["ahead"] = true
	else:
		vs["pending"] = true                   # the card says "checking..." until it is certain
	if vs.has("ahead") and rival_finish_s >= 0.0:
		vs.erase("ahead")
	hud.queue_redraw()


## Place the other player's car from its reports, send ours, and pick up its finish.
func _net_step(dt: float) -> void:
	var n := GameConfig.online_nonce
	for e: Dictionary in net.take_events():
		match String(e["t"]):
			"st":
				if int(e.get("n", -1)) != n:
					continue
				var p: Array = e.get("p", [0, 0, 0])
				var q: Array = e.get("q", [0, 0, 0, 1])
				var v: Array = e.get("v", [0, 0, 0])
				_net_pos = Vector3(p[0], p[1], p[2])
				_net_basis = Basis(Quaternion(q[0], q[1], q[2], q[3]).normalized())
				_net_vel = Vector3(v[0], v[1], v[2])
				_net_age = 0.0
				# a report sent after this player crossed the line, with the other car still short of it
				if _net_fin_ms > 0 and rival_finish_s < 0.0:
					var sent_ms := Time.get_ticks_msec() - int(net.room.latency * 1000.0)
					var at := track_path.distance_at(track_path.nearest_index(_net_pos, rival_driver.index))
					if at < director.finish_s - 0.5 and sent_ms > _net_fin_ms:
						_net_behind_after = maxf(_net_behind_after, (sent_ms - _net_fin_ms) / 1000.0)
						_net_result()
			"fin":
				if int(e.get("n", -1)) == n and rival_finish_s < 0.0:
					rival_finish_s = float(e.get("ms", 0)) / 1000.0
					if director.phase == RaceDirector.Phase.FINISHED:
						_net_result()
			"left":
				_net_left = true
				_split_text = Loc.t("The other player has left")
				_split_timer = 3.0
				if director.phase == RaceDirector.Phase.FINISHED:
					_net_result()
	_net_age += dt
	# where the other car is NOW: its last report moved on by the time since it arrived plus the
	# time it took to get here (half the measured round trip)
	var target := _net_pos + _net_vel * minf(_net_age + net.room.latency, 0.6)
	var k := 1.0 - exp(-14.0 * dt)
	rival.global_position = rival.global_position.lerp(target, k)
	rival.global_basis = rival.global_basis.slerp(_net_basis, k).orthonormalized()
	rival.visual_root.global_basis = rival.global_basis
	rival.velocity = _net_vel
	rival.state.v_fwd = _net_vel.length()
	rival_driver.index = track_path.nearest_index(rival.global_position, rival_driver.index)
	_net_send_t -= dt
	if _net_send_t <= 0.0 and director.phase != RaceDirector.Phase.COUNTDOWN:
		_net_send_t = NET_SEND_S
		var cp := car.global_position
		var cq := car.visual_root.global_basis.get_rotation_quaternion()
		var cv := car.velocity
		net.room.send({"t": "st", "n": n, "p": [snappedf(cp.x, 0.01), snappedf(cp.y, 0.01), snappedf(cp.z, 0.01)],
			"q": [snappedf(cq.x, 0.001), snappedf(cq.y, 0.001), snappedf(cq.z, 0.001), snappedf(cq.w, 0.001)],
			"v": [snappedf(cv.x, 0.01), snappedf(cv.y, 0.01), snappedf(cv.z, 0.01)]})
var _frames_seen: int = 0

## Console timing log: scene load (START -> first frames) and any frame that stalls (> 150 ms) during
## play, with where on the road it happened. Read from the browser console when hunting hitches.
func _log_timing(delta: float) -> void:
	_frames_seen += 1
	if _frames_seen == 1 or _frames_seen == 5:
		var since := GameConfig.start_pressed_ms
		print("[timing] frame %d: %d ms after _ready start, %s ms after START, this frame %d ms" % [_frames_seen,
			Time.get_ticks_msec() - _t_ready, str(Time.get_ticks_msec() - since) if since > 0 else "-", int(delta * 1000.0)])
	elif delta > 0.15 and car != null and track_path != null:
		var at := track_path.distance_at(track_path.nearest_index(car.global_position))
		print("[hitch] %d ms at s=%.0f m, %.0f km/h, drift=%s" % [int(delta * 1000.0), at, car.telemetry.speed_kmh, car.telemetry.drift_state])

