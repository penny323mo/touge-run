extends Node3D
## M0 boot scene: proving ground + one car + chase camera + HUD + touch controls.
## Wires InputAdapter -> ArcadeCar (SPEC-M0-001). No race logic yet (M2).


var input_adapter: InputAdapter
var car: ArcadeCar
var camera: ChaseCamera
var _pavement: TrackBuilder.HongKong.Walk
var _pavement_s := 0.0
var speed_fx: SpeedFx
var car_fx: CarFx
var hud: Hud
var touch_controls: TouchControls
var _pedal_editor: PedalEditor
var _fade_panel: TouchFadePanel
var perf: PerformanceMonitor
var web: WebBridge
var build: Dictionary
var track_path: TrackPath
var track_def: Dictionary = {}
var car_def: Dictionary = {}
var theme: Dictionary = {}
var best_ms: int = 0
var series: MountainSeries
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
var _rain: CPUParticles3D
var _sheltered := false
var _headlight: SpotLight3D
var _rival_headlight: SpotLight3D
var _wet_lighting: WetLighting
var _wake: TrafficWake
var _shop_lights: Texture2D
var _quality_locked: bool = false
var _phone_pacing := QualityLadder.new()
var _phone_step := 0
var _phone_dropped := false
var _phone_recover := false
const SKY_YAW_DEG := 0.0
const GHOST_ALPHA := 0.55
var director: RaceDirector          ## null on the proving ground (no track)
var _spawn: Transform3D
var _beep: AudioStreamPlayer
var _go: AudioStreamPlayer
var _series_sounds := {}
var _music: AudioStreamPlayer
var _split_text: String = ""
var _record_splits: Array = []
var _practice: SectorPractice
var _bend: SectorPractice
var _coach: CornerCoach
var _flow: CornerFlow
var _link_record := 0
var _line_road: ShaderMaterial
var _line_window := Vector4.ZERO
var _show_ghost := false
var _practising := false
var _recent_bend: SectorPractice
var _confirm_switch := false
var _race_title := ""
var _friend_lap: LapChallenge
var _first_query: bool = false
var _auto: PathDriver
var _auto_hold: float = 0.0
var _split_timer: float = 0.0
var _traffic_notice_s := 0.0
var _sun_map: RoadSun
var _progress: float = 0.0
var _progress_index: int = -1
var drift_score: DriftScore = DriftScore.new()
var ghost_rec: GhostRun = GhostRun.new()      ## this run, being recorded
var ghost_play: GhostRun                      ## best run for this track/direction/car, if any
var ghost_node: Node3D
var _ghost_mat: ShaderMaterial
var _wall_hit_pending: bool = false
var best_drift: int = 0
var _ghost_index: int = -1
var ghost_is_pace: bool = false
var _brake_plan: PathDriver                   ## speed plan behind the automatic brake (brake_level > 0)
var _base_spec: CarSpec                       ## the car as built, before the player's assist settings          ## the car's own corner-entry speed shedding, before steering assist
var _tilt_state: String = "off"               ## motion-sensor state reported by the web shell
const TRAFFIC_PACE_FACTOR := GameConfig.TRAFFIC_PACE_FACTOR
var _opponent_audio: RivalSound
var traffic: Traffic                          ## traffic mode: ordinary cars on the course
var versus: bool = false                      ## racing a computer-driven car (Rival)
var rival: ArcadeCar
var rival_def: Dictionary = {}
var rival_driver: PathDriver
var rival_finish_s: float = -1.0              ## race time at which the rival took the flag; < 0 = still racing
var _after_flag_s: float = 0.0                ## race time run on after the player's flag (the director's clock stops there)
var stage: RallyStage                           ## endless rally: the road is laid as the player goes; null otherwise
var rally: RallyRules
var lap_length: float = 0.0                     ## length of one survey before any timed run-out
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
	series = MountainSeries.current
	_t_ready = Time.get_ticks_msec()
	WebBridge.mark_startup("scene")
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
	is_phone = OS.has_feature("web_ios") or OS.has_feature("web_android") or DisplayServer.is_touchscreen_available()
	# The root viewport survives scene changes. Select the saved phone tier
	# below before warm-up, without allocating an intermediate MSAA target.
	if not is_phone:
		get_viewport().msaa_3d = Viewport.MSAA_4X
		get_viewport().scaling_3d_scale = 1.0
	if world_kind == "proving":
		theme = TrackTheme.get_theme("mountain")
	elif GameConfig.rally:
		theme = TrackTheme.get_theme(track_def["theme"])          # each rally stage brings its own light
	else:
		theme = TrackTheme.with_conditions(track_def["theme"], GameConfig.time_of_day, GameConfig.weather)
	if track_def.get("hong_kong", false) or track_def.get("shuto", false):
		theme["centre_line"] = 1.0
		theme["centre_color"] = Color(.89, .88, .81)
		theme["centre_dash"] = 1.0
	elif bool(track_def.get("circuit", false)):
		theme["centre_line"] = 0.0          # a race track has no centre line: white edges and kerbs only
	_build_environment()
	var player_spec := CarCatalog.make_spec(car_def, float(theme["grip"]))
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
		if get_node("Track").has_meta("wet_lighting"):
			_wet_lighting = get_node("Track").get_meta("wet_lighting")
		track_path = lap_path.for_race(int(track_def.get("laps", 1)))      # circuits: the same road, lap after lap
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
			# Incompatible deep links keep the vehicle and fall back to a
			# timed run. The picker prevents the same combination up front.
			GameConfig.drift = player_spec.can_drift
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
			if not net.room.racing:
				net.room.begin(GameConfig.online_nonce)
			GameConfig.traffic = false
			ControlPrefs.load_saved()
			ControlPrefs.auto_gas = false          # the same driving help for both players: normal
			ControlPrefs.brake_level = 0        # (not saved: the player's own choice is back after the race)
			ControlPrefs.steer_level = ControlPrefs.NORMAL_LEVEL  # Normal steering assist, drift assist on, MID sensitivity: the same for both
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
			spawn = track_path.transform_at(net.room.grid_s(net.room.seat) if net != null else 22.0, side * Rival.GRID_LATERAL, 0.05)

	car = ArcadeCar.new()
	car.name = "Car"
	car.spec = player_spec
	_base_spec = car.spec.duplicate() as CarSpec
	car.look = CarCatalog.player_look(car_def)
	car.assist_path = track_path
	if track_def.get("guia",false):
		car.runoff = get_node("Track").get_meta("runoff")
	car.transform = spawn
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(car)
	if versus:
		_add_rival()
	if track_def.get("shuto", false):
		car.use_sidewall_lamps()
		if rival != null:
			rival.use_sidewall_lamps()
	var scenery := get_node_or_null("Track")
	_pavement = get_node_or_null("Track/HarbourWalk") as TrackBuilder.HongKong.Walk
	if _wet_lighting != null and theme["lamps_lit"]:
		_shop_lights = _wet_lighting.road.get_shader_parameter("shop_lights") as Texture2D
		_set_shop_reflections(true)
	if scenery != null and scenery.has_meta("road_sun"):
		_sun_map = scenery.get_meta("road_sun")
	if scenery != null and scenery.has_meta("street_roofs"):
		car.set_street(scenery.get_meta("street_roofs"), scenery.get_meta("street_uv"), scenery.has_meta("guia_light"))
		if rival != null:
			rival.set_street(scenery.get_meta("street_roofs"), scenery.get_meta("street_uv"), scenery.has_meta("guia_light"))
	if scenery != null and scenery.has_meta("c1_domes"):
		var dome: Texture2D = scenery.get_meta("c1_domes")
		# Set the capture for each grid slot before the first render.
		for vehicle: ArcadeCar in [car, rival]:
			if vehicle == null:
				continue
			vehicle.set_c1_domes(dome, lap_length)
			var grid := track_path.nearest_index(vehicle.global_position)
			var phase := TrackBuilder.tunnel_metres(track_path, track_def, grid) if TrackCatalog.in_tunnel(track_def, track_path.distance_at(grid)) else 0.
			vehicle.set_light_frame(track_path, grid, phase, -1 if reverse else 1)
	if scenery != null and scenery.has_meta("guia_domes"):
		var signed_lap := -lap_length if reverse else lap_length
		var gates: Array = scenery.get_meta("guia_gates", [])
		car.set_guia_domes(scenery.get_meta("guia_domes"), signed_lap, gates)
		if rival != null:
			rival.set_guia_domes(scenery.get_meta("guia_domes"), signed_lap, gates)
	if scenery != null and scenery.has_meta("crown_map"):
		car.set_canopy(scenery.get_meta("crown_map"), scenery.get_meta("crown_uv"))
		if rival != null:
			rival.set_canopy(scenery.get_meta("crown_map"), scenery.get_meta("crown_uv"))
	var fx := CarFx.new()
	car_fx = fx
	fx.name = "Fx"
	fx.loose_surface = float(theme["frost"]) > 0.0
	fx.wet_surface = float(theme.get("puddles", 0.0)) > 0.0
	fx.has_tunnels = track_def.has("tunnels")
	car.add_child(fx)

	camera = ChaseCamera.new()
	camera.load_preferences()
	camera.name = "ChaseCamera"
	camera.target = car
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.near = 0.1
	camera.far = 900.
	if track_def.get("hong_kong",false) or track_def.get("shuto",false):
		camera.far = 6400. if track_def.get("circuit",false) else 3450.
	if rival != null:
		camera.ignore = [rival.get_rid()]
	add_child(camera)
	camera.current = true
	camera.snap_to_target()
	speed_fx = SpeedFx.new()
	speed_fx.name = "SpeedFx"
	if scenery != null and scenery.has_meta("shutter_materials"):
		speed_fx.materials.assign(scenery.get_meta("shutter_materials"))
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
		_rain = rain
		rain.name = "Rain"
		rain.amount = 320 if is_phone else 480
		rain.position = Vector3(0, 2.9, -11.5)
		rain.emission_box_extents = Vector3(9.5, 2.5, 7.5)
		rain.lifetime = 0.55
		rain.preprocess = 0.55
		rain.direction = Vector3(0.05, -1.0, 0.25)
		rain.spread = 4.0
		rain.initial_velocity_min = 17.0
		rain.initial_velocity_max = 21.0
		rain.particle_flag_align_y = true
		var streak := QuadMesh.new()
		streak.size = Vector2(0.031, 0.26)
		rain.mesh = streak
		rain.scale_amount_min = 0.8
		rain.scale_amount_max = 1.2
		var rain_mat := ShaderMaterial.new()
		rain_mat.shader = load("res://game/assets/shaders/rain.gdshader")
		rain_mat.set_shader_parameter("night", theme["fill_light"])
		rain.material_override = rain_mat
		rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	if _headlight != null and scenery != null:
		# Sample after suspension and steering, including a paused view.
		var receivers: Array[ShaderMaterial] = []
		var paired: Array[ShaderMaterial] = []
		for key in ["twisk_beam_receiver", "twisk_facade_receiver", "harbour_tunnel_receiver"]:
			if scenery.has_meta(key):
				var receiver := scenery.get_meta(key) as ShaderMaterial
				receiver.set_shader_parameter("beam_reach", _headlight.spot_range)
				receivers.append(receiver)
				if _rival_headlight != null and key == "harbour_tunnel_receiver":
					receiver.set_shader_parameter("rival_beam_reach", _rival_headlight.spot_range)
					paired.append(receiver)
		if not receivers.is_empty():
			RenderingServer.frame_pre_draw.connect(_light_verge.bind(receivers, paired))
	var orbit := web.query_param("orbit")
	if orbit.is_valid_float():
		camera.orbit_deg = orbit.to_float()
		camera.distance = 6.2
		camera.height = 1.5
		camera.snap_to_target()
	# Shared links used to force full quality for a whole race. On phones even
	# high-detail links keep the pixel cap and the ability to shed load.
	var high := web.query_param("quality") == "high"
	if is_phone:
		set_shadows(high and bool(theme["shadows"]))
	else:
		# Desktop can stay at its initial tier for the whole race. Bind
		# the city's static light to the car and rail before the first draw.
		if _sun_map != null and _surveyed_cover():
			set_shadows(shadows_on)
		if high:
			_quality_locked = true
	if web.query_param("shadows") == "0":
		set_shadows(false)
		_quality_locked = not is_phone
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
	hud.left_pedals = touch_controls.pedals.left
	hud.fade_button.pressed.connect(func() -> void:
		if is_instance_valid(_fade_panel):
			return
		hud.pause_panel.hide()
		_fade_panel = TouchFadePanel.new()
		_fade_panel.open_on(hud, web, touch_controls.snow_contrast)
		hud.move_child(_fade_panel, hud.rotate_panel.get_index())
		_fade_panel.closed.connect(func() -> void:
			_fade_panel = null
			touch_controls.fade = TouchControls.saved_fade()
			touch_controls.queue_redraw()
			hud.fade_button.text = TouchControls.visibility_label(touch_controls.fade)
			hud.pause_panel.visible = _menu_open))
	hud.layout_button.pressed.connect(func() -> void:
		if is_instance_valid(_pedal_editor):
			return
		_pedal_editor = PedalEditor.new()
		_pedal_editor.open_on(hud, web)
		hud.move_child(_pedal_editor, hud.rotate_panel.get_index())
		_pedal_editor.applied.connect(func() -> void:
			touch_controls.pedals.load_saved()
			touch_controls._resize()
			hud.left_pedals = touch_controls.pedals.left))
	hud.resume_button.pressed.connect(func() -> void: set_paused(false))
	hud.practice_switch.pressed.connect(_request_practice_switch)
	for option in hud.pause_panel.get_children():
		if option is Button and option != hud.practice_switch:
			option.pressed.connect(_cancel_practice_switch)
	hud.rotate_panel.visibility_changed.connect(_cancel_practice_switch)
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
	hud.invite_button.pressed.connect(_invite_friend)
	hud.corner_action.pressed.connect(func() -> void:
		if _bend != null and hud.results_panel.visible:
			_practice = _bend
			_on_result_action())
	hud.retry_save.pressed.connect(func() -> void:
		if hud.results.get("save_failed", false):
			_save_finish())
	hud.cues_button.pressed.connect(func() -> void:
		ControlPrefs.corner_cues = not ControlPrefs.corner_cues
		SaveService.set_options({"corner_cues": ControlPrefs.corner_cues, "racing_line": ControlPrefs.racing_line})
		_apply_controls(false))
	hud.title_text = "%s%s%s  /  %s" % [Loc.t(track_def.get("name", "")), Loc.t(" (LONG)") if track_def.has("base") else "", Loc.t(" (REVERSE)") if reverse else "", car_def.get("name", "")]
	if not GameConfig.daily_date.is_empty():
		hud.title_text = "%s  %s  /  %s" % [Loc.t("DAILY RALLY"), GameConfig.daily_date, car_def["name"]]
		hud.timer_label = Loc.t("DAILY RALLY")
		hud.rally_target_m = GameConfig.daily_target_m
		if hud.rally_target_m >= 0:
			hud.retry_button.text = Loc.t("REMATCH")
			hud.timer_label = Loc.t("FRIEND'S TARGET  %d m") % hud.rally_target_m
		if GameConfig.daily_invalid:
			hud.rally_notice = Loc.t("INVALID DATA") + "  " + GameConfig.daily_date
		elif GameConfig.daily_date != GameConfig.today_in_macau():
			hud.rally_notice = Loc.t("DAILY REPLAY") + "  " + GameConfig.daily_date
		hud.next_button.text = Loc.t("FREE RALLY")
	if rival != null and net != null:
		hud.restart_button.text = Loc.t("LEAVE ROOM")
		hud.results_menu_button.text = Loc.t("LEAVE ROOM")
		hud.retry_button.text = Loc.t("SWAP & RACE")
		hud.next_button.text = Loc.t("NEXT COURSE")
		hud.timer_label = _match_label()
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
		_add_opponent_audio()
		traffic.setup(track_path, track_path.length - 40.0, hash(String(track_def.get("id", "")) + ("r" if reverse else "f")), float(theme["grip"]))
		traffic.set_lighting(track_def, _sun_map, TrackTheme.sun_direction(theme), _mobile_sun_cast(), theme["lamps_lit"])
		if _wet_lighting != null and theme.get("rain", false):
			_wake = TrafficWake.new()
			_wake.prepare(_wet_lighting.road, theme["lamps_lit"])
			traffic.add_child(_wake)
		traffic.set_target(SaveService.best_passes(_key(), car_def["id"]))
		hud.traffic = traffic
		traffic.overtaken.connect(func(n: int) -> void:
			_clear_traffic_notice()
			hud.pass_side = traffic.pass_side
			hud.pass_streak = traffic.clean_chain
			_opponent_audio.confirm_pass(traffic.pass_side, traffic.close_chain > 0, traffic.clean_chain)
			hud.traffic_notice = Loc.t("OVERTAKE  %d") % n
			hud.traffic_contact = false
			_traffic_notice_s = 1.6)
		traffic.close_pass.connect(func(gap_m: float, chain: int) -> void:
			hud.traffic_notice = Loc.t("CLOSE PASS")
			hud.close_chain = chain
			hud.close_gap_m = gap_m
			_traffic_notice_s = Hud.CLOSE_NOTICE_S)
		traffic.goal_reached.connect(func() -> void:
			hud.pass_goal_left = Hud.GOAL_NOTICE_S)
		traffic.bumped.connect(func(_n: int) -> void:
			_clear_traffic_notice()
			_opponent_audio.quiet()
			hud.traffic_notice = Loc.t("CONTACT!")
			hud.traffic_contact = true
			_traffic_notice_s = 1.2
			_wall_hit_pending = true)          # a bump throws the drift chain away, like a rail
		hud.title_text += "  /  " + Loc.t("TRAFFIC")
	if series != null:
		for sound: String in ["stage_miss", "stage_pass", "stage_award"]:
			var voice := _sfx(sound)
			voice.volume_db = -10.0
			_series_sounds[sound] = voice
		best_ms = series.best_ms()
		hud.timer_label = "%d/3   %s" % [series.index + 1, Loc.t(MountainSeries.SETS[series.group].name)]
		hud.series_goal = series.objective()
		hud.next_button.text = Loc.t("NEXT SET" if series.index == MountainSeries.ROUNDS - 1 else "NEXT ROUND")
	elif not track_def.is_empty():
		best_ms = SaveService.best_ms(_key(), car_def["id"])
		if net == null and stage == null and GameConfig.daily_date.is_empty():
			_label_next_course()
	hud.checkpoint_clock = series == null and net == null and (rival != null or traffic != null)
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
		if stage == null and net == null:
			_flow = CornerFlow.new(track_path, car.spec)
			_flow.reset(_progress_index)
			hud.flow = _flow
		car.wall_hit.connect(func(_impact: float) -> void:
			_wall_hit_pending = true
			if traffic != null and director.phase == RaceDirector.Phase.RUNNING:
				traffic.break_chain()
				_opponent_audio.quiet()
				if not hud.traffic_contact:
					_clear_traffic_notice()
			if series != null and director.phase == RaceDirector.Phase.RUNNING:
				series.hits += 1)
		if series == null:
			best_drift = SaveService.best_drift(_key(), car_def["id"])
			_record_splits = SaveService.best_splits(_key(), car_def["id"])
		if series == null and not versus and traffic == null and stage == null and not drift_run:
			_link_record = SaveService.best_link(_key(), car_def["id"])
			_coach = CornerCoach.new(track_path, track_path.distance_at(track_path.nearest_index(_spawn.origin)), track_path.length - 40.0)
			_show_ghost = web.query_param("ghost") != "0"
		# Local opponents, events and rally all use the same visual help.
		# Only a live multiplayer session enforces shared driving rules.
		if net == null:
			_line_road = get_node("Track").get_meta("road_material")
			hud.enable_line_control(_tilt_state)
			hud.line_button.pressed.connect(func() -> void:
				ControlPrefs.racing_line = not ControlPrefs.racing_line
				SaveService.set_option("racing_line", ControlPrefs.racing_line)
				_apply_controls(false))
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
		_set_course_guide(s0)
		_pavement_s = -director.countdown_left
		GuiaScenery.set_grid_lights(get_node_or_null("Track"), director.countdown_number())
		_run_counts = _run_counts and _auto == null      # the test autopilot (?auto=1) never sets records
		director.valid = director.valid and _run_counts
		if _first_query and _coach != null and _run_counts and s_param.is_empty() and not web.query_param("beat").is_empty():
			if q_dir in ["", "rev"] and web.query_param("time") in TrackTheme.TIMES and web.query_param("weather") in ["", "clear", "rain"]:
				_friend_lap = LapChallenge.parse(q_track, q_car, web.query_param("beat"), web.query_param("gates"))
				hud.friend_lap = _friend_lap
		_rally_open_road()
	_on_layout_changed()
	WebBridge.mark_startup("built")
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
	hud.prime_race_text(_coach != null or (series == null and (rival != null or traffic != null)), rival != null or traffic != null)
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
	# The first wheel spin and skid would otherwise compile their own shaders at speed.
	var discs := find_children("Blur", "MeshInstance3D", true, false).filter(func(d: MeshInstance3D) -> bool: return not d.visible)
	for disc: MeshInstance3D in discs:
		disc.show()
	car_fx.prime_skid_material()
	if _wake != null:
		_wake.global_transform = car.global_transform
		_wake.show()
	# Link the translucent replay shader before GO, including on touch WebGL.
	if ghost_node != null:
		ghost_node.global_transform = car.global_transform
		ghost_node.visible = true
	var emitters: Array[Node] = find_children("*", "CPUParticles3D", true, false)
	var modes: Array[int] = []
	var was_on: Array[bool] = []
	for e: Node in emitters:
		modes.append(e.process_mode)
		was_on.append((e as CPUParticles3D).emitting)
		e.process_mode = Node.PROCESS_MODE_ALWAYS
		(e as CPUParticles3D).emitting = true
	# The overview is beyond the normal range of the cuts and the city.
	# Include one real batch of each material for the headlight variants.
	var distant: Dictionary = {}
	if get_node("Track").has_meta("survey_warm"):
		for batch: GeometryInstance3D in get_node("Track").get_meta("survey_warm"):
			distant[batch] = batch.visibility_range_end
			batch.visibility_range_end = 0.0
	if track_def.get("guia", false):
		var track := get_node("Track")
		# Spectators use per-instance colours and animation data. Even with
		# the same shader, the pit boxes do not warm their WebGL program.
		for batch: GeometryInstance3D in [
			track.get_meta("guia_cut"), track.get_meta("guia_facade"),
			track.get_meta("guia_crowd"), track.get_node("LisboaMarkings"),
			# Prime the actual apron surfaces while the overview is already
			# visible. The normal 335 m range first admits all three at once
			# on the approach, even if the shared shaders are already linked.
			track.get_node("RunoffRoad"), track.get_node("RunoffBeams"),
			track.get_node("RunoffWire"), track.get_node("RunoffSigns")
		]:
			distant[batch] = batch.visibility_range_end
			batch.visibility_range_end = 0.0
	# A saved automatic low tier can regain the verge and weather effects
	# on Retry. Link their shaders in the existing overview, without
	# changing resolution, saving a tier, or drawing them during the lap.
	var prewarm_fx := is_phone and not _quality_locked and not fx_on and _phone_step >= 3 \
			and _coach != null and _run_counts and _auto == null and _friend_lap == null \
			and GameConfig.daily_date.is_empty()
	if prewarm_fx:
		set_fx(true)
	# First draw the actual course. In the compatibility renderer, a moving
	# headlight and a point light can each select a different shader variant.
	for k in 2:
		await get_tree().process_frame
	if _headlight != null or not track_def.get("tunnels", []).is_empty():
		await _warm_lights(mid, span)
	if prewarm_fx:
		set_fx(false)
		await get_tree().process_frame
	if is_phone and shadows_on:
		# A high-detail link can fall back mid-race. Cache the no-shadow
		# programs now, while every material is still in view.
		set_shadows(false)
		await get_tree().process_frame
		set_shadows(true)
	for batch: GeometryInstance3D in distant:
		batch.visibility_range_end = distant[batch]
	camera.global_transform = cam_xf
	camera.far = cam_far
	camera.fov = cam_fov
	for k in 3:
		await get_tree().process_frame
	for disc: MeshInstance3D in discs:
		disc.hide()
	if ghost_node != null:
		ghost_node.visible = false
	car_fx.clear_marks()
	if _wake != null:
		_wake.clear()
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
	WebBridge.mark_startup("warmed")
	LoadingOverlay.close(get_tree())


## Exercise all four local light combinations behind the loading screen.
## No additional lights survive into the countdown or a running race.
func _warm_lights(mid: Vector3, span: float) -> void:
	var active := func(light: Light3D) -> bool: return light.visible
	var points := find_children("*", "OmniLight3D", true, false).filter(active)
	var spots := find_children("*", "SpotLight3D", true, false).filter(active)
	var fill := OmniLight3D.new()
	fill.light_cull_mask &= ~Grove.CANOPY_LAYER
	fill.omni_range = span * 2.0
	add_child(fill)
	fill.global_position = mid + Vector3.UP * 5.0
	if _headlight != null:
		var beam := SpotLight3D.new()
		beam.light_cull_mask &= ~(Grove.CANOPY_LAYER | GuiaScenery.SHELTERED_TIER)
		beam.spot_range = span * 2.0
		beam.spot_angle = 65.0
		beam.rotation.x = -PI * 0.5
		add_child(beam)
		beam.global_position = mid + Vector3.UP * span
		await get_tree().process_frame
		fill.hide()
		for point: OmniLight3D in points:
			point.hide()
		await get_tree().process_frame
		for point: OmniLight3D in points:
			point.show()
		fill.show()
		beam.free()
	# The real headlights can still intersect the body, preventing the
	# point-only variant from compiling until the first turn.
	for spot: SpotLight3D in spots:
		spot.hide()
	await get_tree().process_frame
	fill.free()
	# Street meshes near the start can leave both moving lights halfway
	# around the course. Prime their instanced, ambient-only variants too.
	for point: OmniLight3D in points:
		point.hide()
	await get_tree().process_frame
	for point: OmniLight3D in points:
		point.show()
	for spot: SpotLight3D in spots:
		spot.show()


func _build_environment() -> void:
	# Photographed sky (CC0 Poly Haven, tonemapped) drives ambient light and paint reflections.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var panorama := TrackBuilder.ph(theme["sky"])
	CarVisualBuilder.set_environment(theme, panorama)
	sky.sky_material = TrackTheme.sky_material(theme, panorama)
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
	env.glow_enabled = not is_phone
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
	if track_def.get("guia",false) and not theme.get("rain",false) and not theme.fill_light:
		# Clear-weather skyline along Avenida da Amizade. Keep a thin
		# veil at 400 m, then blend the blocks into the horizon before
		# their 690 m visibility limit. Preserve rain and night contrast.
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 0.
		env.fog_depth_end = 688.
		env.fog_density = .89
		env.fog_depth_curve = 1.73 if theme.golden_hour else 2.42
		# Sky fill under a covered straight should preserve the red paint
		# and the pavement even at the centre of a high-rise canyon.
		env.ambient_light_energy *= 1.12 if theme.golden_hour else 1.31
	elif track_def.get("hong_kong",false) or track_def.get("shuto",false):
		# The far bank is more than a kilometre away. Short-range
		# exponential fog would erase it from the waterfront altogether.
		env.fog_mode = Environment.FOG_MODE_DEPTH
		var harbour: bool = track_def.get("circuit",false)
		env.fog_depth_begin = 13.
		env.fog_depth_end = 5250. if harbour else 3220.
		env.fog_density = .91
		env.fog_depth_curve = .72 if harbour else .81
		if track_def.get("hong_kong",false) and not harbour and not theme.fill_light:
			env.ambient_light_energy *= 1.23 if theme.golden_hour else 1.3
		if theme.get("rain",false):
			env.fog_depth_end *= .39
			env.fog_depth_curve = .61
		elif theme.fill_light:
			env.fog_depth_end *= .78
			env.fog_density = .77
	elif world_kind != "proving" and not GameConfig.rally and not theme.bake.buildings:
		Landscape.apply_valley_air(env, theme)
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
	sun.light_specular = 0.20 if theme["golden_hour"] and theme["bake"]["buildings"] else 0.48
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
	elif rival_def.id == car_def.id:
		paint = Rival.contrast_paint(car_def.id, car.look.paint)
	rival = ArcadeCar.new()
	rival.name = "Rival"
	rival.spec = CarCatalog.make_spec(rival_def, float(theme["grip"]))
	rival.look = CarCatalog.look(rival_def, paint)
	rival.assist_path = track_path
	rival.runoff = car.runoff
	rival.transform = track_path.transform_at(net.room.grid_s(3 - net.room.seat) if net != null else 22.0, Rival.GRID_LATERAL * (-1.0 if net != null and net.room.seat == NetRoom.Seat.TWO else 1.0), 0.05)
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
	_add_opponent_audio()


func _add_opponent_audio() -> void:
	_opponent_audio = RivalSound.new()
	_opponent_audio.name = "RivalSound" if rival != null else "TrafficSound"
	_opponent_audio.rival = rival
	_opponent_audio.listener = car
	_opponent_audio.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_opponent_audio)


func _physics_process(dt: float) -> void:
	if director == null or get_tree().paused:
		return
	if series != null and director.phase == RaceDirector.Phase.RUNNING:
		series.observe(car.telemetry.speed_kmh, chase.passes if chase != null else 0)
	if _flow != null and director.phase == RaceDirector.Phase.RUNNING:
		# Read the preceding physics tick, even when a slow screen renders
		# several ticks at once. Contact from a rail is latched by the car.
		var idx := track_path.nearest_index(car.global_position, _progress_index, 5, 12)
		var alignment := cos(car.state.heading - track_path.headings[idx])
		var side_speed := car.get_real_velocity().dot(track_path.right(idx))
		if _flow.observe(dt, idx, car.telemetry, alignment, car.in_runoff() or car.scraping_wall() or _wall_hit_pending, _lateral(car, idx), side_speed):
			if series != null and series.rule.has("target"):
				series.observe(car.telemetry.speed_kmh, 0, _flow.best, _flow.clean + _flow.slides)
				hud.series_ready = series.target_reached()
				hud.series_goal = series.objective()
			if ControlPrefs.corner_feedback and _split_timer <= 0.0:
				car_fx.reward_exit(_flow)
	# Past the flag there are only 40 m of road left: more than the brakes alone can do from top speed.
	if director.phase == RaceDirector.Phase.FINISHED:
		_slow_after_flag(car, dt)
	if traffic != null:
		traffic.step(dt, car, track_path.distance_at(_progress_index), director.phase)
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


## The forest, raised buildings and underpass use the dipped beam in their materials.
func _light_verge(receivers: Array[ShaderMaterial], paired: Array[ShaderMaterial]) -> void:
	if not is_inside_tree():
		return
	_write_lamp(_headlight, receivers, &"beam_lens", &"beam_axis", &"beam_up")
	if not paired.is_empty():
		_write_lamp(_rival_headlight, paired, &"rival_beam_lens", &"rival_beam_axis", &"rival_beam_up")


func _write_lamp(lamp: SpotLight3D, receivers: Array[ShaderMaterial], lens_key: StringName, axis_key: StringName, up_key: StringName) -> void:
	if not is_instance_valid(lamp) or not lamp.is_inside_tree():
		for receiver in receivers:
			receiver.set_shader_parameter(lens_key, Vector4.ZERO)
		return
	var pose := lamp.global_transform
	var p := pose.origin
	var aim := -pose.basis.z.normalized()
	var power := lamp.light_energy if lamp.is_visible_in_tree() else 0.0
	var lens := Vector4(p.x,p.y,p.z,power)
	var up := pose.basis.y.normalized()
	var axis := Vector4(aim.x,aim.y,aim.z,cos(deg_to_rad(lamp.spot_angle)))
	for receiver in receivers:
		receiver.set_shader_parameter(lens_key, lens)
		receiver.set_shader_parameter(up_key, up)
		receiver.set_shader_parameter(axis_key, axis)


## One shared beam for the two headlamps. On unlit stages a soft cool bounce reveals the car.
func _add_car_lights() -> void:
	if theme.get("headlight", false):
		var unlit_stage := bool(theme["fill_light"])
		var beam := SpotLight3D.new()
		_headlight = beam
		beam.name = "Headlight"
		beam.light_cull_mask &= ~(Grove.CANOPY_LAYER | GuiaScenery.SHELTERED_TIER)
		beam.position = Vector3(0, 0.78, -1.7)
		beam.rotation_degrees = Vector3(-4.0, 0, 0)
		beam.spot_range = 88.0 if unlit_stage else 55.0
		beam.spot_angle = 43.0 if unlit_stage else 33.0
		# Range falloff controls the reach down the road. Soften the cone separately.
		beam.spot_attenuation = 0.21 if unlit_stage else 0.64
		beam.spot_angle_attenuation = 0.85 if unlit_stage else 0.58
		beam.light_energy = 16.0 if unlit_stage else 6.0
		beam.light_color = Color(1.0, 0.97, 0.9)
		beam.light_specular = 0.45
		beam.shadow_enabled = false
		car.visual_root.add_child(beam)
		if rival != null:
			# The rival's own lamps: a shorter, dimmer beam (it only has to read as "a car with its lights on").
			var rb := beam.duplicate() as SpotLight3D
			_rival_headlight = rb
			rb.name = "RivalHeadlight"
			rb.spot_range = 30.0
			rb.spot_attenuation = 0.7
			rb.light_energy = 4.0
			rival.visual_root.add_child(rb)
	if theme.get("fill_light", false):
		var fill := OmniLight3D.new()
		fill.name = "StreetFill"
		fill.light_cull_mask &= ~Grove.CANOPY_LAYER
		fill.position = Vector3(-2.4, 4.1, 4.0)
		fill.omni_range = 11.5
		fill.omni_attenuation = 0.8
		fill.light_energy = float(theme.get("fill_energy", 4.5))
		fill.light_color = Color(0.84, 0.89, 1.0)
		fill.light_specular = 0.09
		fill.shadow_enabled = false
		car.add_child(fill)


# The static city never enters Godot's real-time shadow pass. The
# direction-specific atlas still shades the car and road on desktop.
func _vehicle_cover(vehicle: ArcadeCar, index: int) -> float:
	var p := vehicle.global_position
	var strip := _sun_map.vehicle(track_path, index, p)
	return strip if vehicle.runoff == null else vehicle.runoff.vehicle_cover(p, strip, track_path, index)


func _surveyed_cover() -> bool:
	return TrackCatalog.measured_course(track_def)


func _uses_road_sun() -> bool:
	return not shadows_on or _surveyed_cover()


func _mobile_sun_cast() -> float:
	return 0.0 if shadows_on else _sun_occlusion_weight()


func _sun_occlusion_weight() -> float:
	if not theme["shadows"] or theme.get("rain", false):
		return 0.0
	return clampf(float(theme["sun_energy"]) * 0.36, 0.0, 0.48)


## Real-time shadows are the first thing to go when the device cannot hold frame rate; the baked
## leaf-shadow dapple in the road / terrain shaders takes over so the road never looks flat.
func set_shadows(on: bool) -> void:
	shadows_on = on
	sun.shadow_enabled = on
	var cast := _mobile_sun_cast()
	var direction := TrackTheme.sun_direction(theme)
	# The vehicle shadow card is independent of the static occlusion
	# falling onto its paint. A real-time vehicle never casts twice.
	var city_cover: bool = _sun_map != null and _surveyed_cover()
	car.set_sun_shadow(direction, cast, city_cover)
	if traffic != null:
		traffic.set_lighting(track_def, _sun_map, direction, cast, theme["lamps_lit"])
	if rival != null:
		rival.set_sun_shadow(direction, cast, city_cover)
	# Leaf shadows need a canopy and direct sun. Night headlights should illuminate clean asphalt.
	var shade := 0.0
	if not on and bool(theme["shadows"]) and int(theme["bake"]["tree_count"]) > 0:
		shade = clampf(float(theme["sun_energy"]) * 0.23, 0.0, 0.32)
	var track := get_node_or_null("Track")
	if track is RallyStage:
		(track as RallyStage).set_shade(shade, cast)
	elif track != null:
		if track.has_meta("road_material"):
			(track.get_meta("road_material") as ShaderMaterial).set_shader_parameter("rail_cast", cast)
		if track.has_meta("rail_material"):
			# The barrier receives the same static city cover as the road.
			# Its own shadow on the road is already drawn in real-time.
			var cover := _sun_occlusion_weight() if city_cover else cast
			(track.get_meta("rail_material") as ShaderMaterial).set_shader_parameter("cast_weight", cover)
		if track.has_meta("facade_material"):
			for key: String in ["facade_material", "terrain_material"]:
				(track.get_meta(key) as ShaderMaterial).set_shader_parameter("baked_sun", not on)
		for key: String in ["road_material", "terrain_material"]:
			if track.has_meta(key) and not (key == "terrain_material" and track.has_meta("street_roofs")):
				(track.get_meta(key) as ShaderMaterial).set_shader_parameter("shade_strength", shade)


func _auto_quality(stats: Dictionary, delta: float) -> void:
	if _quality_locked:
		return
	if is_phone:
		if get_tree().paused or _menu_open or (director != null and director.phase != RaceDirector.Phase.RUNNING):
			_phone_pacing.reset()
			return
		# Keep measuring saved low tiers. Stationary frames still count
		# for overload protection, never as headroom for the next grid.
		var moving := _phone_step > 0 and car.state.speed() >= 3.0
		if _phone_pacing.sample_phone(delta, moving):
			if not fx_on:
				# No more steps. Confirm a temporary floor only if slow
				# frames continue, including after a burst of interruptions.
				if _phone_recover and _phone_dropped and not _phone_pacing.temporary_drop:
					SaveService.set_number(QualityLadder.AUTO_KEY, _phone_step)
					_phone_recover = false
				return
			_phone_recover = _phone_pacing.temporary_drop
			_phone_dropped = true
			# Even a small display benefits from resolving two samples
			# instead of four before turning off coverage altogether.
			var step := _phone_step + 1
			if step >= 3:
				step = QualityLadder.STEPS.size()
			_set_phone_tier(step)
			if not _phone_recover:
				SaveService.set_number(QualityLadder.AUTO_KEY, step)
			print("[TougeRun] quality: phone step %d" % step)
		return
	if float(stats.get("window_s", 0.0)) < 6.0:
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
	SaveService.set_number(QualityLadder.AUTO_KEY, QualityLadder.STEPS.find(step) + 1)
	perf.reset()
	print("[TougeRun] quality: %s off (median fps %.0f)" % [step, fps])


func _remember_phone_recovery() -> void:
	if not is_phone or _quality_locked or _phone_step == 0 or _phone_dropped:
		return
	if _coach == null or _practising or _auto != null or not _run_counts or not director.valid \
			or _friend_lap != null or not GameConfig.daily_date.is_empty() or hud.results.get("save_failed", false):
		return
	var tier := _phone_pacing.next_grid_tier(_phone_step)
	if tier < _phone_step and SaveService.number(QualityLadder.AUTO_KEY, 0) == _phone_step:
		_phone_recover = SaveService.set_number(QualityLadder.AUTO_KEY, tier)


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


func _set_phone_tier(step: int) -> void:
	_phone_pacing.reset()
	_phone_step = step
	if step > 0 and shadows_on:
		set_shadows(false)
	if fx_on != (step < 3):
		set_fx(step < 3)
	get_viewport().msaa_3d = QualityLadder.phone_msaa(step)
	_update_phone_scale()


func _update_phone_scale() -> void:
	get_viewport().scaling_3d_scale = QualityLadder.phone_scale(DisplayServer.window_get_size(), not fx_on, _phone_step)


## Before the first frame: the ladder steps this device needed in earlier races.
func _apply_saved_quality() -> void:
	var n := clampi(SaveService.number(QualityLadder.AUTO_KEY, 0), 0, QualityLadder.STEPS.size())
	if is_phone:
		# Previous saves used the third and fourth steps for FX and resolution.
		_set_phone_tier(n)
		return
	for k in n:
		_drop_quality(QualityLadder.STEPS[k])
	if n > 0:
		print("[TougeRun] quality: %d saved step(s) applied at load" % n)


## Player choice in the pause menu. Low = every step of the ladder at once, and it stays there;
## Auto restores the device's starting budget and resumes monitoring.
func set_quality_low(low: bool) -> void:
	_phone_recover = false
	quality_low = low
	set_shadows(not low and not is_phone and bool(theme["shadows"]))
	world_env.glow_enabled = not low and not is_phone
	set_fx(not low)
	if is_phone:
		_set_phone_tier(QualityLadder.STEPS.size() if low else 0)
	else:
		get_viewport().msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_4X
		get_viewport().scaling_3d_scale = 0.75 if low else 1.0
	_quality_locked = low
	if perf != null:
		perf.reset()
	if hud != null:
		hud.set_quality_label(low)


func _toggle_quality() -> void:
	set_quality_low(not quality_low)
	SaveService.set_quality_low(quality_low)


## Decorative motion and snowfall. Tyre smoke and sparks stay: they are gameplay feedback.
func set_fx(on: bool) -> void:
	fx_on = on
	if speed_fx != null:
		speed_fx.motion_enabled = on
	# The single terrain surface closes the horizon even in low quality.
	for node_path: String in ["Track/Tufts", "Track/Valley", "Track/SpanWires"]:
		var detail := get_node_or_null(node_path) as Node3D
		if detail != null:
			detail.visible = on
	if _wet_lighting != null:
		_wet_lighting.set_detail(on)
	_set_shop_reflections(on)
	_update_precipitation(_sheltered)


func _set_shop_reflections(on: bool) -> void:
	if _shop_lights == null:
		return
	var street: Vector2 = _wet_lighting.road.get_shader_parameter("street") if on else Vector2.ZERO
	car.set_shop_reflections(_shop_lights, street)
	if rival != null:
		rival.set_shop_reflections(_shop_lights, street)


func _update_precipitation(under_cover: bool) -> void:
	_sheltered = under_cover
	if car_fx != null:
		car_fx.in_tunnel = under_cover
	var show_fx := fx_on and not under_cover
	if not show_fx and _wake != null:
		_wake.clear()
	for emitter: CPUParticles3D in [_snowfall, _rain]:
		if emitter != null:
			emitter.emitting = show_fx
			emitter.visible = show_fx
	if car_fx != null:
		car_fx.spray_enabled = show_fx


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
	elif ControlPrefs.brake_level > 0 and not car.in_runoff() and _brake_plan != null and director != null and not director.input_locked():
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
	if (ControlPrefs.brake_level > 0 or ControlPrefs.corner_cues or ControlPrefs.racing_line) and track_path != null:
		if _brake_plan == null:
			_brake_plan = PathDriver.new(track_path)
		_brake_plan.configure_assist(car.spec, ControlPrefs.brake_level)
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


func _clear_traffic_notice() -> void:
	_traffic_notice_s = 0.0
	hud.close_time_left = 0.0
	hud.close_chain = 0
	hud.close_gap_m = 0.0
	hud.traffic_notice = ""
	hud.pass_side = 0
	hud.pass_streak = 0
	hud.pass_goal_left = 0.0
	hud.traffic_contact = false


## Put the car back on the centreline where it is, stopped, pointing down the road (+ time penalty).
func recover_car() -> void:
	if track_path == null or director == null:
		car.reset_to_spawn()
		return
	if director.phase != RaceDirector.Phase.RUNNING:
		return
	var s := maxf(track_path.distance_at(_progress_index) - 6.0, 0.0)
	if car.in_runoff():
		s = car.runoff.reset_station(track_path.distance_at(_progress_index),lap_length,reverse)
	car.reset_to_spawn(TrackBuilder.spawn_transform(track_path, s))
	camera.snap_to_target()
	director.add_reset_penalty()
	if traffic != null:
		traffic.break_chain()
		_opponent_audio.quiet()
		_clear_traffic_notice()
	if _flow != null:
		_flow.break_chain()
		car_fx.clear_exit()


func restart_run() -> void:
	if net != null:
		if hud.results.has("versus") and hud.results_panel.visible and not _menu_open:
			net.room.choose("swap")
			return
		go_to_menu()
		return
	set_paused(false)
	if director == null:
		car.reset_to_spawn()
		return
	if is_phone:
		_phone_pacing.reset()
		_phone_dropped = false
		if _phone_recover and not _quality_locked:
			_apply_saved_quality()
		_phone_recover = false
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
		if _wake != null:
			_wake.clear()
		traffic.set_target(SaveService.best_passes(_key(), car_def["id"]))
		_opponent_audio.quiet()
		_opponent_audio.clearance_count = 0
	if car_fx != null:
		car_fx.after_flag = false
		car_fx.clear_marks()
	if _opponent_audio != null:
		_opponent_audio.after_flag = false
	camera.snap_to_target()
	_progress_index = track_path.index_at(launch_s)
	if _flow != null:
		_flow.reset(_progress_index)
		car_fx.clear_exit()
	if _coach != null:
		_coach.reset(launch_s)
	if _auto != null:
		_auto.index = _progress_index
	if _brake_plan != null:
		_brake_plan.index = _progress_index
	if series != null:
		series.reset()
		for voice: AudioStreamPlayer in _series_sounds.values():
			voice.stop()
		hud.series_ready = false
		hud.series_failed = false
		hud.series_goal = series.objective()
	new_record = false
	hud.results = {}
	_split_text = ""
	_split_timer = 0.0
	_clear_traffic_notice()
	hud.split_text = ""
	hud.live_sector = 0
	hud.split_delta_ms = Hud.NO_DELTA
	drift_score.reset()
	_drift_timed_out = false
	_drift_rank = 0
	_lap_shown = 1
	ghost_rec.clear()
	_ghost_index = -1
	_wall_hit_pending = false
	_run_counts = _auto == null and not _practising
	hud.friend_lap = null if _practising else _friend_lap
	director.start(track_path.length, track_path.distance_at(_progress_index), true)
	_set_course_guide(grid_s)
	_pavement_s = -director.countdown_left
	if _pavement != null:
		_pavement.pose(camera.global_position, _pavement_s)
	GuiaScenery.set_grid_lights(get_node_or_null("Track"), director.countdown_number())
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
		hud.next_button.add_theme_font_size_override("font_size", 26)
	director.valid = director.valid and _run_counts
	_rally_open_road()


func _on_countdown_tick(number: int) -> void:
	GuiaScenery.set_grid_lights(get_node_or_null("Track"), number)
	_play(_go if number == 0 else _beep)
	if number == 0:
		car_fx.launch()
		_net_go_ms = Time.get_ticks_msec() - _net_late_ms


func _on_checkpoint(index: int, time_ms: int) -> void:
	if _coach != null:
		# Match the result card: compare this sector, not the accumulated gap.
		var elapsed := time_ms - (director.splits_ms[index - 1] if index > 0 else 0)
		var best := SectorPractice.durations(_record_splits) if director.valid else []
		if hud.friend_lap != null and not hud.friend_lap.sectors.is_empty():
			# Shared runs include the last sector. Only intermediate times
			# have a live gate; show the third on the results screen.
			best = hud.friend_lap.sectors.slice(0, director.checkpoints.size())
		hud.live_sector = index + 1
		_split_text = SaveService.format_ms(elapsed)
		hud.split_delta_ms = elapsed - int(best[index]) if best.size() == director.checkpoints.size() else Hud.NO_DELTA
	else:
		# A contest compares elapsed time since the grid. A time attack
		# compares a single sector against the same sector in the best lap.
		if hud.checkpoint_clock:
			hud.live_sector = index + 1
			_split_text = SaveService.format_ms(time_ms)
		else:
			_split_text = Loc.t("SECTOR %d   %s") % [index + 1, SaveService.format_ms(time_ms)]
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
	car_fx.after_flag = true
	if _wake != null:
		_wake.clear()
	if _opponent_audio != null:
		_opponent_audio.after_flag = true
		if traffic != null:
			_opponent_audio.quiet()
	if series != null:
		var won := true
		if chase != null:
			# Defend the lead on the road. A reset changes the timed score
			# only. Sample both cars on the same update at the finish.
			var rival_index := track_path.nearest_index(rival.global_position, rival_driver.index)
			won = rival_finish_s < 0.0 and track_path.distance_at(rival_index) < director.finish_s
		var result := series.finish(final_ms, director.resets, _run_counts and director.valid, won)
		hud.results = {"series": result, "final_ms": final_ms, "valid": _run_counts and director.valid}
		_save_finish()
		return
	if _practising:
		var practice_key := _practice.record_key(_key())
		hud.results = {"practice": _practice.sector, "final_ms": final_ms,
			"reference_ms": _practice.reference_ms, "best_ms": SaveService.best_ms(practice_key, car_def["id"])}
		if _practice.corner > 0:
			hud.results["corner"] = _practice.label()
			hud.results["speeds"] = _coach.samples.get(str(_practice.corner), {})
			hud.results["previous"] = _practice.speeds
			hud.results["last_pass"] = _practice.last_pass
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
	if net == null and stage == null and not TrackCatalog.measured_course(track_def):
		# Only the standard courses prefetch. The city / mountain survey packs
		# can be larger than the original game, so wait for an actual selection.
		var nid := GameConfig.next_track_id(track_def.get("id", GameConfig.track_id))
		var ahead := ContentPacks.for_race(nid, GameConfig.reverse, GameConfig.car_id)
		if not ahead.is_empty():
			ContentPacks.ensure(get_tree(), ahead)
	if net != null and not _net_finish_sent:
		_net_finish_sent = true
		net.room.finish_ms = final_ms
		net.room.announce()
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
	var previous := []
	if director.valid and _coach != null and rival == null and net == null and director.splits_ms.size() == 2:
		previous = _record_splits.duplicate()
		previous.append(reference_elapsed)
		if _friend_lap != null and not _friend_lap.gates.is_empty():
			previous = _friend_lap.gates
		_practice = SectorPractice.choose(director, track_path.distance_at(track_path.nearest_index(_spawn.origin)), previous)
		_practice.set_reference(_record_splits, reference_elapsed)
		var old := SaveService.corners(key, car_def["id"])
		_bend = _coach.select_bend(_practice, old, director.checkpoints)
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
	# Freeze the comparison before saving can replace the personal best.
	# A local contest has no coach, but still has a personal driving time.
	# Old saves without elapsed time cannot separate the reset penalty.
	var local_contest := net == null and stage == null and (rival != null or traffic != null)
	if local_contest and director.valid and _run_counts and director.splits_ms.size() == 2:
		if _record_splits.size() == 2 and reference_elapsed > 0 and reference_elapsed <= prev:
			var gates := _record_splits.duplicate()
			gates.append(reference_elapsed)
			var comparison := SectorPractice.breakdown(director, gates)
			if comparison.delta.size() == 3:
				comparison.practice = 0
				hud.results["sectors"] = comparison
	elif _coach != null and director.splits_ms.size() == 2:
		var report := SectorPractice.breakdown(director, previous)
		if report.times.size() == 3:
			report.practice = _practice.sector if _practice != null else 0
			hud.results["sectors"] = report
			if director.valid and _run_counts:
				var capacity := _flow.available(track_path.nearest_index(_spawn.origin), track_path.index_at(director.finish_s))
				hud.results["goal"] = Medals.next_goal(final_ms, prev, hud.results.pace_ms)
				hud.results["links"] = {"run": _flow.best, "previous": _link_record, "new": false, "count": capacity}
				if _bend != null:
					report["bend"] = {"id": _bend.corner, "sector": _bend.sector, "contact": _bend.contact, "loss_ms": _bend.loss_ms}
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
	if traffic != null:
		hud.results["traffic"] = traffic.result()
	_save_finish()
	_remember_phone_recovery()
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
	if r.has("series"):
		r.save_failed = not series.store(r.series)
		hud.retry_save.visible = r.save_failed
		hud.next_button.disabled = not r.series.passed or r.save_failed
		best_ms = r.series.best_ms
		# The result survives a write retry. Never sound an award while the
		# badge only exists in RAM, or play it again after a successful save.
		if not r.save_failed and not r.has("cue"):
			r.cue = "stage_miss" if not r.series.passed else ("stage_award" if r.series.awarded else "stage_pass")
			_play(_series_sounds[r.cue])
		hud.queue_redraw()
		return
	var key := _key()
	var id := String(car_def["id"])
	var ok := true
	if _practising:
		key = _practice.record_key(key)
		if _auto == null:
			var speeds: Dictionary = r.get("speeds", {})
			var saved := SaveService.save_result(key, id, r.final_ms, 0, [], 0, null, speeds)
			ok = saved.ok
			if _practice.corner > 0 and not speeds.is_empty():
				if not ok:
					# Compare the next attempt to this pass, even if an older
					# best survives on disk. Do not change its time or replay.
					_practice.speeds = speeds
					_practice.last_pass = true
				elif saved.time or _practice.last_pass:
					# A slower repeat can leave the previous record untouched.
					var best := SaveService.corners(key, id)
					if not best.is_empty():
						_practice.speeds = best
						_practice.last_pass = false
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
		var streak := int(r.get("links", {}).get("run", 0))
		var passes := Vector2i(r.traffic.clean, r.traffic.best) if r.has("traffic") else Vector2i.ZERO
		var stored := SaveService.save_result(key, id, record_time, r.drift, r.splits, r.time_ms, replay,
			_coach.samples if _coach != null else {}, streak, passes)
		if r.has("traffic") and stored.ok:
			var saved := SaveService.best_passes(key, id)
			r.traffic.record = saved.x
			r.traffic.record_close = saved.y
			r.traffic.next = Traffic.next_target(saved.x, r.traffic.total)
		if r.has("links"):
			_link_record = SaveService.best_link(key, id)
			r.links.new = stored.link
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
			if _can_invite_friend():
				hud.offer_invite()
		elif _can_share_daily():
			hud.result_action.text = Loc.t("SHARE CHALLENGE")
			hud.result_action.show()
	hud.queue_redraw()


## Only share a time actually driven on the full course and saved locally.
## The incoming target is never forwarded as the current player's result.
func _can_invite_friend() -> bool:
	var result := hud.results
	return web.enabled and _coach != null and _auto == null and _run_counts and not _practising \
		and director.valid and result.has("sectors") and not result.get("save_failed", false) \
		and int(result.final_ms) > 0 and int(result.final_ms) <= LapChallenge.MAX_MS \
		and not (_first_query and not web.query_param("s").is_empty())


func _invite_friend() -> void:
	if not _can_invite_friend() or not hud.results_panel.visible:
		return
	var r := hud.results
	var caption := Loc.t("Beat my time  %s") % SaveService.format_ms(r.final_ms)
	caption += "  /  " + Loc.t(track_def.name) + Loc.t(" (REVERSE)" if reverse else "") + "  /  " + String(car_def.name)
	var route := {"track": track_def.id, "car": car_def.id, "reverse": reverse,
		"time": GameConfig.time_of_day, "weather": GameConfig.weather, "ms": r.final_ms}
	var gate_text := LapChallenge.encode_gates(r.splits, r.time_ms)
	var shell := JavaScriptBridge.get_interface("window")
	shell.__tougeShareLap(JSON.stringify(route), caption, Loc.t("SHARE CHALLENGE"), Loc.t("COPY LINK"), Loc.t("CLOSE"),
		gate_text, Loc.t("Include sector times"))


func _can_share_daily() -> bool:
	return stage != null and _run_counts and not GameConfig.daily_date.is_empty() and web.enabled and hud.results.has("rally") \
		and not web.query_param("s").is_valid_float() and web.query_param("auto") != "1"


var _drive_marked := false


## The line is independent of coaching. It cannot affect inputs,
## tyre grip, passing traffic, opponents or record eligibility.
func _update_advice(delta: float) -> void:
	hud.corner_cue = {}
	var show_line := _line_road != null and ControlPrefs.racing_line
	var next := Vector4.ZERO
	if (ControlPrefs.corner_cues or show_line) and not car.in_runoff() and _brake_plan != null and director != null and director.phase == RaceDirector.Phase.RUNNING and car.state.v_fwd > 0:
		var speed := car.state.speed()
		var cue := _brake_plan.corner_cue(_progress_index, speed, director.finish_s)
		if ControlPrefs.corner_cues:
			hud.corner_cue = cue
		if show_line:
			var s := track_path.distance_at(_progress_index)
			s += (car.global_position - track_path.positions[_progress_index]).dot(track_path.forward(_progress_index))
			var warning := RacingLine.pressure(_brake_plan, _progress_index, speed, cue)
			next = RacingLine.window(maxf(0.0, s), lap_length, director.finish_s, speed,
				lerpf(_line_window.z, warning, 1.0 - exp(-12.0 * delta)))
	if next != _line_window:
		_line_window = next
		_line_road.set_shader_parameter("guide", next)


func _update_proximity(delta: float) -> void:
	if rival == null and traffic == null:
		return
	var nearby := hud.nearby
	nearby.clear()
	if net != null:
		_opponent_audio.stale = _menu_open or _net_wait_for_audio or _net_left or _net_age >= 0.75 or net.room.remaining() > 0
	if director == null or get_tree().paused or _menu_open or director.phase != RaceDirector.Phase.RUNNING:
		if traffic != null:
			_opponent_audio.quiet()
		return
	var local := car.global_transform.affine_inverse()
	if rival != null:
		if rival.is_visible_in_tree() and not _opponent_audio.stale:
			nearby.include(local * rival.global_position)
		return
	var show_water := _wake != null and fx_on and not _sheltered
	var nearest_wet: Dictionary = {}
	var gap := TrafficWake.FAR
	var range_sq := RivalSound.PASS_RANGE_M * RivalSound.PASS_RANGE_M
	var closest := Vector3.ZERO
	var touched := false
	var speed := -1.0
	var s := track_path.distance_at(_progress_index)
	# The visual fade spans just a few metres. Project between path samples
	# so it does not flicker when the nearest road index changes beside a car.
	var wet_s := s
	if show_water:
		wet_s += (car.global_position - track_path.positions[_progress_index]).dot(track_path.forward(_progress_index))
	for entry: Dictionary in traffic.cars:
		var vehicle := entry.node as Node3D
		if not vehicle.is_visible_in_tree() or not traffic.in_play(float(entry.s)):
			continue
		var ahead := float(entry.s) - s
		if ControlPrefs.corner_cues and _progress_index >= 0 and ahead > 0.0 and ahead < Proximity.LOOK_AHEAD + 6.0:
			nearby.watch(camera, car, track_path, _progress_index, entry, ahead, director.finish_s)
		if show_water:
			var wet_gap := float(entry.s) - wet_s
			if wet_gap > TrafficWake.BEHIND and wet_gap < gap and not TrackCatalog.in_tunnel(track_def, float(entry.s)) and not TrackCatalog.below_bridge(track_def, float(entry.s)):
				nearest_wet = entry
				gap = wet_gap
		if absf(ahead) > 24.0:
			continue
		var offset := local * vehicle.global_position
		if absf(offset.y) > Proximity.HEIGHT:
			continue
		nearby.include(offset)
		if offset.length_squared() < range_sq:
			range_sq = offset.length_squared()
			closest = offset
			touched = bool(entry.touching)
			speed = float(entry.v)
	if show_water:
		_wake.follow(nearest_wet, gap, delta)
	if speed < 0.0:
		_opponent_audio.out_of_range()
	else:
		_opponent_audio.passing(delta, closest, speed, touched)


func _process(delta: float) -> void:
	_log_timing(delta)
	if not _drive_marked and web.enabled and director != null and director.phase == RaceDirector.Phase.RUNNING and not get_tree().paused:
		_drive_marked = true
		WebBridge.mark_startup("driving")
	if hud != null and hud.banner_showing():
		hud.queue_redraw()                     # the banner's chequers roll
	touch_controls.suppressed = get_tree().paused or _menu_open or hud.results_panel.visible or hud.rotate_panel.visible
	_update_tilt(delta)
	var stats := perf.stats()
	# RaceDirector emits finished synchronously from _update_run. Include
	# this render interval before deciding the next grid's saved quality.
	_auto_quality(stats, delta)
	_update_run(delta)
	hud.best_ms = best_ms
	var finished := director != null and director.phase == RaceDirector.Phase.FINISHED
	hud.new_record = new_record and finished
	hud.countdown = director.countdown_number() if director != null else 0
	hud.free_rev_rpm = CarFx.free_rev_rpm(car_fx.rev_throttle, car.spec) if car_fx != null else 0.0
	hud.go_flash = director != null and director.phase == RaceDirector.Phase.RUNNING and director.timing_gate < 0.0 and director.elapsed < 0.9
	hud.penalty_ms = director.penalty_ms if director != null else 0
	# Keep both displays on race time. A pass or a touch must never
	# replace a timed split or inherit its personal-best delta.
	var notice_delta := 0.0 if get_tree().paused else delta
	if _traffic_notice_s > 0.0:
		_traffic_notice_s = 0.0 if finished else maxf(_traffic_notice_s - notice_delta, 0.0)
		hud.close_time_left = _traffic_notice_s
		hud.pass_goal_left = maxf(0.0, hud.pass_goal_left - notice_delta)
		if _traffic_notice_s == 0.0:
			_clear_traffic_notice()
	_split_timer = 0.0 if finished else maxf(_split_timer - notice_delta, 0.0)
	if _split_timer == 0.0:
		hud.live_sector = 0
		hud.split_delta_ms = Hud.NO_DELTA
	hud.split_text = _split_text if _split_timer > 0.0 else ""
	if _practising and director.timing_gate >= 0.0 and director.phase == RaceDirector.Phase.RUNNING:
		hud.split_text = Loc.t("TIMING STARTS IN %d m") % maxi(0, roundi(director.timing_gate - track_path.distance_at(_progress_index)))
	_update_advice(delta)
	_update_proximity(delta)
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
	if net != null and (_net_left or net.room.remaining() > 0):
		hud.ghost_visible = false
		hud.ghost_gap_s = NAN
	var clock_progress := director.timed_progress() if director != null and stage == null and not _practising else _progress
	hud.show_state(car.telemetry, stats, input_adapter.touch.debug_string(),
		(director.final_ms() / 1000.0) if director != null else 0.0, finished, clock_progress, BuildInfo.short_label(build),
		car.state, car.spec)
	_publish_timer += delta
	if _publish_timer >= 0.25:
		_publish_timer = 0.0
		var race := {}
		if director != null:
			race = {"phase": RaceDirector.Phase.keys()[director.phase], "countdown": director.countdown_number(),
				"time_ms": director.time_ms(), "penalty_ms": director.penalty_ms, "final_ms": director.final_ms(),
				"splits": Array(director.splits_ms), "valid": director.valid, "new_record": new_record, "progress": snappedf(clock_progress, 0.0001)}
		if hud.friend_lap != null:
			race["challenge"] = {"target": hud.friend_lap.target, "sectors": hud.friend_lap.sectors,
				"gap": hud.friend_lap.compare(director.final_ms()) if finished else null}
		if hud.results.has("sectors"):
			race["sectors"] = hud.results.sectors
			race["goal"] = hud.results.get("goal", {})
			race["links"] = hud.results.get("links", {})
		web.publish({
			"build": build,
			"camera": {"distance": camera.distance, "height": camera.height, "look_ahead": camera.look_ahead,
				"steady": camera.steady, "hood": camera.hood, "panel": hud.camera_panel.visible,
				"fov": camera.fov, "shake": Vector2(camera.h_offset, camera.v_offset).length()},
			"perf": stats,
			"telemetry": car.telemetry.to_dict(),
			"input": input_adapter.current.to_dict(),
			"touch": {"fingers": input_adapter.touch.finger_count(), "desc": input_adapter.touch.debug_string(),
				"transparency": touch_controls.fade, "fading": is_instance_valid(_fade_panel),
				"left_pedals": touch_controls.pedals.left, "editing": is_instance_valid(_pedal_editor) and _pedal_editor.visible,
				"test_fingers": _pedal_editor.preview.touch.finger_count() if is_instance_valid(_pedal_editor) else 0},
			"paused": get_tree().paused or _menu_open,
			"track": track_def.get("id", ""), "reverse": reverse, "car": car_def.get("id", ""), "best_ms": best_ms,
			"corner_exit": _flow.snapshot() if _flow != null else {},
			"place": hud.guide.snapshot() if hud.guide != null and not finished and hud.results.is_empty() else {},
			"nearby": hud.nearby.snapshot(),
			"tyre_fx": car_fx.debug_state() if car_fx != null else {},
			"weather": {"time": GameConfig.time_of_day, "rain": _rain != null and _rain.visible and _rain.emitting, "sheltered": _sheltered,
				"street_mist": snappedf(_wake.strength, 0.01) if _wake != null else 0.0,
				"street_tail": snappedf(_wake.glow, 0.01) if _wake != null else 0.0,
				"lamp_sources": _wet_lighting.active if _wet_lighting != null else 0},
			"quality": {"shadows": shadows_on, "fx": fx_on, "render_scale": get_viewport().scaling_3d_scale, "msaa": get_viewport().msaa_3d, "glow": world_env.glow_enabled},
			"run": {"time_s": snappedf((director.final_ms() / 1000.0) if director != null else 0.0, 0.001), "finished": finished, "progress": snappedf(_progress, 0.0001)},
			"series": {"id": series.schedule.id, "round": series.index + 1,
				"goal": hud.series_goal, "failed": hud.series_failed, "ready": hud.series_ready, "cue": hud.results.get("cue", ""), "times": MountainSeries.progress(series.group),
				"result": hud.results.get("series", {})} if series != null else {},
			"online": _online_state() if net != null else {},
			"race": race, "coach": {"cue": hud.corner_cue, "enabled": ControlPrefs.corner_cues,
				"best_link": _link_record, "feedback": ControlPrefs.corner_feedback,
				"line": _line_road != null and ControlPrefs.racing_line, "line_pressure": snappedf(_line_window.z, 0.01),
				"practice": _practising, "corner": hud.results.get("corner", ""), "save_failed": hud.results.get("save_failed", false),
				"pause_bend": _recent_bend.corner if _recent_bend != null else 0, "confirm_switch": _confirm_switch,
				"share": _can_share_daily()},
			"drift": {"total": drift_score.total, "chain": int(drift_score.chain), "mult": drift_score.multiplier(), "best_chain": drift_score.best_chain},
			"controls": {"tilt": ControlPrefs.tilt, "tilt_state": _tilt_state, "tilt_level": ControlPrefs.tilt_level, "tilt_steer": snappedf(input_adapter.tilt_steer, 0.001),
				"auto_gas": ControlPrefs.auto_gas, "auto_brake": ControlPrefs.brake_level > 0, "steer_assist": ControlPrefs.steer_level > 0,
				"brake_level": ControlPrefs.brake_level, "steer_level": ControlPrefs.steer_level, "panel": hud.controls_panel.visible},
			"drift_run": {"on": drift_run, "left_s": snappedf(hud.drift_left_s, 0.01) if drift_run and not is_nan(hud.drift_left_s) else 0.0, "goal": hud.drift_goal, "result": hud.results.get("drift_run", {})},
			"rally": {"on": stage != null, "look": String(track_def["theme"]) if stage != null else "", "seed": stage.stage_seed if stage != null else 0, "time_left": snappedf(rally.time_left, 0.01) if rally != null else 0.0, "distance_m": snappedf(rally.distance_m, 0.1) if rally != null else 0.0,
				"gates": rally.gates if rally != null else 0, "target_m": hud.rally_target_m, "split": hud.rally_split, "notice": hud.rally_notice, "over": rally != null and rally.over, "chunks_live": stage.chunks.size() if stage != null else 0, "chunks_built": stage.chunks_built if stage != null else 0,
				"path_m": snappedf(track_path.length, 0.1) if stage != null else 0.0, "result": hud.results.get("rally", {})},
			"traffic": {"on": traffic != null, "cars": traffic.total() if traffic != null else 0, "overtakes": traffic.overtakes if traffic != null else 0, "hits": traffic.hits if traffic != null else 0,
				"clearances": _opponent_audio.clearance_count if traffic != null else 0,
				"goal_notice": hud.pass_goal_left > 0.0,
				"side": traffic.pass_side if traffic != null else 0,
				"streak": traffic.clean_chain if traffic != null else 0, "clean": traffic.clean_best if traffic != null else 0,
				"target": traffic.target if traffic != null else 0, "record": traffic.personal.x if traffic != null else 0,
				"record_close": traffic.personal.y if traffic != null else 0, "result": hud.results.get("traffic", {}),
				"close": traffic.close_total if traffic != null else 0, "chain": traffic.close_chain if traffic != null else 0,
				"best": traffic.close_best if traffic != null else 0, "closing": snappedf(hud.nearby.closing_s, 0.01), "notice": hud.traffic_notice, "gap_m": snappedf(hud.close_gap_m, 0.01)},
			"versus": {"on": rival != null, "level": GameConfig.versus, "rival": rival_def.get("id", ""), "gap_m": snappedf(rival_gap_m(), 0.1) if rival != null else 0.0,
				"rival_kmh": snappedf(rival.state.speed() * 3.6, 0.1) if rival != null else 0.0, "rival_finish_s": rival_finish_s,
				"rival_wall_hits": rival.telemetry.wall_hits if rival != null else 0, "rival_resets": rival.telemetry.resets if rival != null else 0,
				"chase": {"on": chase != null, "lead": chase != null and chase.lead, "tail_s": snappedf(chase.tail_s, 0.01) if chase != null else 0.0, "closest_m": snappedf(chase.closest_m, 0.1) if chase != null else 0.0,
					"passes": chase.passes if chase != null else 0, "escaped": chase != null and chase.escaped},
				"result": hud.results.get("versus", {})},
			"ghost": {"loaded": ghost_play != null, "pace": ghost_is_pace, "samples": ghost_play.count() if ghost_play != null else 0, "visible": ghost_node != null and ghost_node.visible, "recording": ghost_rec.count()},
		})


func _set_course_guide(at: float) -> void:
	hud.guide = null
	if _practising or stage != null or series != null or net != null or not TrackCatalog.measured_course(track_def):
		return
	hud.guide = CourseGuide.for_course(track_def.id, lap_length, reverse)
	if hud.guide != null:
		hud.guide.seek(at, director.finish_s)


func _update_run(delta: float) -> void:
	if track_path == null or director == null or get_tree().paused:
		return
	# The clock keeps running. Never credit a corner or a checkpoint
	# by projecting the escape road onto a different part of the lap.
	var off_line := car.in_runoff()
	if not off_line:
		_progress_index = track_path.nearest_index(car.global_position, _progress_index)
	var s := track_path.distance_at(_progress_index)
	_progress = s / track_path.length
	hud.map_progress = _progress
	if hud.guide != null:
		hud.guide.seek(s, director.finish_s)
	if _practising:
		_progress = clampf(inverse_lerp(_practice.start_s, _practice.finish_s, s), 0.0, 1.0)
	var laps := int(track_def.get("laps", 1))
	if laps > 1 and lap_length > 0.0 and stage == null:
		var lap := clampi(int(s / lap_length) + 1, 1, laps)
		if lap != _lap_shown and director.phase == RaceDirector.Phase.RUNNING:
			_lap_shown = lap
			hud.live_sector = 0
			hud.split_delta_ms = Hud.NO_DELTA
			_split_text = Loc.t("FINAL LAP") if lap == laps else Loc.t("LAP %d / %d") % [lap, laps]
			_split_timer = 2.5
			_play(_beep)
		hud.lap_text = Loc.t("LAP %d / %d") % [lap, laps]
	if _sun_map != null and _uses_road_sun():
		car.sun_cover = _vehicle_cover(car, _progress_index)
		if rival != null and rival_driver != null:
			rival.sun_cover = _vehicle_cover(rival, rival_driver.index)
	if _wet_lighting != null:
		_wet_lighting.update(s, car, rival)
	if ((_shop_lights != null and fx_on) or track_def.get("guia", false)) and not track_def.get("shuto",false):
		car.set_light_frame(track_path, _progress_index, fposmod(s, lap_length))
		if rival != null and rival_driver != null:
			rival.set_light_frame(track_path, rival_driver.index, fposmod(rival_driver.progress(), lap_length))
	if _rain != null and _rain.visible:
		# In the moving camera frame the faster car overtakes more drops.
		_rain.direction = Vector3(0.12, -1.0, 0.12 + clampf(car.state.v_fwd / 20.0, 0.0, 2.2)).normalized()
	if track_def.has("tunnels"):
		var inside := TrackCatalog.in_tunnel(track_def, s)
		var covered := inside or TrackCatalog.below_bridge(track_def, s)
		if covered != _sheltered:
			_update_precipitation(covered)
		if _headlight != null:
			var power := 16.0 if theme["fill_light"] else 6.0
			var blend := 1.0 - exp(-6.0 * delta)
			_headlight.light_energy = lerpf(_headlight.light_energy, power * (0.36 if inside else 1.0), blend)
			_headlight.rotation.x = lerpf(_headlight.rotation.x, deg_to_rad(-11.0 if inside else -4.0), blend)
		var fixed_tube := 0
		if track_def.get("hong_kong",false) or track_def.get("shuto",false):
			fixed_tube = -1 if track_def.get("reverse_sun",false) else 1
		# Street probes follow the absolute position, even below open-sided
		# decks. Only the side lights need a bore-relative station.
		var tokyo: bool = track_def.get("shuto",false)
		if inside or tokyo:
			var phase := TrackBuilder.tunnel_metres(track_path, track_def, _progress_index) if inside else 0.
			car.set_light_frame(track_path, _progress_index, phase, fixed_tube)
		car.update_sky_reflection(inside, delta)
		if rival != null and rival_driver != null:
			var rival_inside := TrackCatalog.in_tunnel(track_def, rival_driver.progress())
			if rival_inside or tokyo:
				var phase := TrackBuilder.tunnel_metres(track_path, track_def, rival_driver.index) if rival_inside else 0.
				rival.set_light_frame(track_path, rival_driver.index, phase, fixed_tube)
			rival.update_sky_reflection(rival_inside, delta)
	if _coach != null and director.phase == RaceDirector.Phase.RUNNING and (not _practising or _practice.corner > 0):
		_coach.observe(s, int((director.elapsed + delta) * 1000.0), car.state.speed() * 3.6, off_line or _wall_hit_pending or car.scraping_wall())
	if series != null and director.phase == RaceDirector.Phase.RUNNING:
		series.observe(car.telemetry.speed_kmh, chase.passes if chase != null else 0)
		var failure := series.failure(director.final_ms(), director.resets)
		hud.series_failed = not failure.is_empty()
		if hud.series_failed:
			hud.series_goal = failure
	director.update(delta, s)
	if _pavement != null and director.phase != RaceDirector.Phase.FINISHED:
		# Practice gates can delay or reset the stopwatch. Street time
		# runs through that approach, but always stops with the race.
		_pavement_s += delta
		_pavement.pose(camera.global_position, _pavement_s)
	var running := director.phase == RaceDirector.Phase.RUNNING
	if stage != null:
		_update_rally(delta, s, running)
	if running:
		if series == null and director.valid and stage == null and traffic == null and not drift_run and not _practising:
			ghost_rec.record(director.elapsed, car.global_position, car.state.heading)
		var t := car.telemetry
		var lat := (car.global_position - track_path.positions[_progress_index]).dot(track_path.right(_progress_index))
		drift_score.update(delta, t.drift_state == "DRIFTING", t.slip_angle_deg, t.speed_kmh, off_line or _wall_hit_pending or car.scraping_wall(),
			track_path.rail(_progress_index,lat) - absf(lat) - car.spec.width * 0.5)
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
		while not rally.over and _next_gate < stage.gates.size() and _progress_index >= stage.gates[_next_gate]:
			var bonus := rally.pass_gate(stage.gate_sections[_next_gate], director.time_ms())
			_next_gate += 1
			_split_text = Loc.t("CHECKPOINT  +%.1f s") % bonus
			if _next_gate <= GameConfig.daily_splits.size():
				_split_text += "   " + Hud.split_gap(_next_gate, director.time_ms() - GameConfig.daily_splits[_next_gate - 1])
			_split_timer = 2.2
			_play(_beep)
		if rally.over:
			director.abort()
	_progress = rally.time_left / RallyRules.MAX_S
	hud.rally_left_s = rally.time_left
	hud.rally_distance_m = rally.distance_m
	if not GameConfig.daily_splits.is_empty():
		var gate := mini(rally.checkpoint_ms.size(), GameConfig.daily_splits.size())
		hud.rally_split = Loc.t("FIRST CHECKPOINT AHEAD") if gate == 0 else Hud.split_gap(gate, rally.checkpoint_ms[gate - 1] - GameConfig.daily_splits[gate - 1])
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
	_ghost_mat = ShaderMaterial.new()
	_ghost_mat.shader = preload("res://game/assets/shaders/pace_car.gdshader")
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
	ghost_node.visible = running and not car.in_runoff() and t >= 0.0 and t <= ghost_play.duration() + 0.5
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
	_ghost_mat.set_shader_parameter("strength", GHOST_ALPHA * smoothstep(2.5, 9.0, pa.distance_to(car.global_position)))


## Seconds ahead (+) or behind (-) of the ghost at the player's current point on the road; NAN if none.
func _ghost_time() -> float:
	if _practising:
		if director.timing_gate >= 0.0 or ghost_is_pace or _practice.reference_ms <= 0:
			return -1.0
		return _practice.reference_start_ms / 1000.0 + director.elapsed
	return director.elapsed


func _ghost_gap() -> float:
	if ghost_play == null or director == null or director.phase != RaceDirector.Phase.RUNNING or director.elapsed < 1.0 or car.in_runoff():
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
	if net != null:
		net.room.choose("round" if net.room.continuing() else "cup")
		return
	if _practice != null and hud.results_panel.visible:
		_start_practice(_practice)
	elif _can_share_daily():
		var metres := int(hud.results["rally"]["distance_m"])
		var caption := Loc.t("I drove %d m in the Touge Run daily rally. Your turn!") % metres
		var shell := JavaScriptBridge.get_interface("window")
		shell.__tougeShareDaily(GameConfig.daily_date, caption, Loc.t("SHARE CHALLENGE"), Loc.t("COPY LINK"), Loc.t("CLOSE"), metres, rally.share_splits(), Loc.t("Include checkpoint times"))


func _start_practice(drill: SectorPractice) -> void:
	_practice = drill
	if drill.corner > 0:
		var previous := SaveService.corners(drill.record_key(_key()), car_def["id"])
		if not previous.is_empty():
			drill.speeds = previous
			drill.last_pass = false
	_race_title = hud.title_text
	_practising = true
	restart_run()


func _can_practise_now() -> bool:
	# Only the unopposed time trial creates a coach. An invitation
	# supplies its own sector targets and must keep its original gates.
	return _coach != null and not _practising and _auto == null and _run_counts \
		and net == null and rival == null and _friend_lap == null and GameConfig.daily_date.is_empty() \
		and director != null and director.valid and director.phase == RaceDirector.Phase.RUNNING


func _cancel_practice_switch() -> void:
	if _confirm_switch:
		_confirm_switch = false
		hud.offer_switch(_recent_bend, _practising)


func _request_practice_switch() -> void:
	if not _menu_open or not hud.practice_switch.is_visible_in_tree() or hud.controls_panel.visible \
			or hud.rotate_panel.visible or is_instance_valid(_pedal_editor):
		return
	if not _practising and (_recent_bend == null or not _can_practise_now()):
		return
	if not _confirm_switch:
		_confirm_switch = true
		hud.offer_switch(_recent_bend, _practising, true)
	elif _practising:
		next_course()
	else:
		# Only a saved full run can align the ghost. A recent partial
		# attempt can supply speeds, never an invented reference clock.
		var saved: Dictionary = SaveService.corners(_key(), car_def["id"]).get(str(_recent_bend.corner), {})
		if not saved.is_empty():
			_recent_bend.reference_ms = int(saved.get("ms", 0))
			_recent_bend.reference_start_ms = int(saved.get("begin", 0))
			if _recent_bend.speeds.is_empty():
				_recent_bend.speeds = saved
		_start_practice(_recent_bend)


func _label_next_course() -> void:
	hud.next_button.text = Loc.t("NEXT COURSE")
	if TrackCatalog.measured_course(track_def):
		var id := GameConfig.next_local_track_id(track_def.id)
		hud.next_button.text += "\n" + Loc.t(TrackCatalog.get_def(id).name)
		hud.next_button.add_theme_font_size_override("font_size", 22)


func next_course() -> void:
	if get_tree().root.has_node(LoadingOverlay.NODE_NAME):
		return
	if series != null:
		if not hud.results.get("series", {}).get("passed", false) or hud.results.get("save_failed", false):
			return
		if series.index == MountainSeries.ROUNDS - 1:
			go_to_menu()
			MountainSeries.returning = (series.group + 1) % MountainSeries.SETS.size()
			return
		series.prepare(series.index + 1)
		get_tree().paused = false
		ContentPacks.go_to_race(get_tree(), scene_file_path, MountainSeries.description(series.rule))
		return
	if _practising:
		_practising = false
		_practice = null
		hud.title_text = _race_title
		hud.timer_label = ""
		best_ms = SaveService.best_ms(_key(), car_def["id"])
		_label_next_course()
		restart_run()
		return
	if net != null:
		net.room.choose("next")
		return
	GameConfig.clear_daily()
	GameConfig.rally_seed = 0             # rally: "next" = another random stage
	GameConfig.track_id = GameConfig.next_local_track_id(track_def.get("id", GameConfig.track_id))
	get_tree().paused = false
	ContentPacks.go_to_race(get_tree(), scene_file_path, Loc.t(String(TrackCatalog.get_def(GameConfig.track_id).get("name", ""))))


func go_to_menu() -> void:
	if series != null:
		MountainSeries.leave()
	if not GameConfig.daily_date.is_empty():
		GameConfig.clear_daily()
		GameConfig.rally_seed = 0
		GameConfig.versus_restored = false
	get_tree().paused = false
	if net != null:
		ControlPrefs.load_saved(true)          # the player's own driving help again
		net.leave()
		GameConfig.menu_page = 7
	get_tree().change_scene_to_file("res://game/scenes/menus/menu.tscn")


var _menu_open: bool = false

func toggle_pause() -> void:
	if is_instance_valid(_fade_panel):
		_fade_panel.discard()
		return
	if is_instance_valid(_pedal_editor):
		_pedal_editor.discard()
		return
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
	if p and is_phone:
		_phone_pacing.reset()
	_confirm_switch = false
	_recent_bend = _coach.recent_bend(track_path, director.checkpoints) if p and _can_practise_now() else null
	hud.offer_switch(_recent_bend, p and _practising)
	if p:
		hud.nearby.clear()
		if _opponent_audio != null:
			_opponent_audio.quiet()
			if net != null:
				_net_wait_for_audio = true
				_opponent_audio.stale = true
	hud.pause_panel.visible = p and not hud.camera_panel.visible and not is_instance_valid(_fade_panel)
	if not p:
		if is_instance_valid(_fade_panel):
			_fade_panel.discard()
		if is_instance_valid(_pedal_editor):
			_pedal_editor.discard()
		hud.camera_panel.discard()
		hud.controls_panel.visible = false
	touch_controls.suppressed = p or hud.results_panel.visible or hud.rotate_panel.visible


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
	if is_phone:
		_update_phone_scale()
	if hud == null:
		return
	var portrait := web.is_portrait() if web.enabled else false
	hud.rotate_panel.visible = portrait
	if is_instance_valid(_pedal_editor):
		_pedal_editor.visible = not portrait
	if is_instance_valid(_fade_panel):
		_fade_panel.visible = not portrait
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
var _net_wait_for_audio := false  ## Ignore positions received behind the pause screen for audio.
var _net_age: float = 0.0              ## seconds since the last state report
var _net_send_t: float = 0.0
var _net_left: bool = false
var _net_loading := false
var _net_lost := false
var _net_recovered_until := 0
var _net_finish_sent: bool = false
var _net_go_ms: int = 0                ## wall clock (ms) at this player's GO: online times run from here
var _net_late_ms := 0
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
		if net.room.remaining() > 0:
			LoadingOverlay.open(get_tree()).set_subtitle(Loc.t("RECONNECTING  %d s") % net.room.remaining())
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
						if e.has("left"):
							director.countdown_left = clampf(float(e.left) - net.room.latency, 0.01, director.countdown_left)
						elif e.has("elapsed_ms"):
							director.countdown_left = 0.01
							_net_late_ms = clampi(int(e.elapsed_ms) + roundi(net.room.latency * 1000), 0, int(NET_WAIT_S * 1000))
						return
				"left":
					gone = true
		if not gone and peer_loaded and net.room.seat == NetRoom.Seat.ONE:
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
		vs["win"] = false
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
				if not _menu_open:
					_net_wait_for_audio = false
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
				net.leave()
				_split_text = Loc.t("The other player has left")
				_split_timer = 3.0
				if director.phase == RaceDirector.Phase.FINISHED:
					_net_result()
			"advance":
				if net.room.seat == NetRoom.Seat.TWO:
					_advance_match(int(e.n))
			"ld":
				# The guest repeats LD if the initial GO was lost. A late start
				# must include time missed while the host was already racing.
				if net.room.seat == NetRoom.Seat.ONE and int(e.get("n", -1)) == n and not _net_loading:
					if director.phase == RaceDirector.Phase.COUNTDOWN:
						net.room.send({"t": "go", "n": n, "left": director.countdown_left})
					elif _net_go_ms > 0:
						net.room.send({"t": "go", "n": n, "elapsed_ms": Time.get_ticks_msec() - _net_go_ms})
	_update_match()
	if _net_left or _net_loading or _net_lost:
		rival.hide()
		rival.velocity = Vector3.ZERO
		rival.state.v_fwd = 0.0
		return
	rival.show()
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



func _match_label() -> String:
	var room := net.room
	var label := Loc.t("P%d LEADS GRID") % room.lead
	if room.cup:
		label = "%d - %d   /   %s" % [room.wins[0], room.wins[1], label]
	return label


func _online_state() -> Dictionary:
	var room := net.room
	return {"seat": room.seat, "lead": room.lead, "cup": room.cup, "score": room.score(),
		"choice": room.choice, "peer_choice": room.peer_choice, "status": hud.net_status,
		"remaining": room.remaining(), "left": _net_left, "mine": room.finish_ms, "theirs": room.rival_ms,
		"result": hud.results.get("versus", {}), "card": hud.results_panel.visible}


func _advance_match(n: int) -> void:
	var room := net.room
	var action := room.choice
	if _net_loading or _net_left or not room.advance(n):
		return
	_net_loading = true
	if action == "next":
		GameConfig.track_id = GameConfig.next_track_id(GameConfig.track_id)
	room.track = GameConfig.track_id
	GameConfig.online_nonce = n
	GameConfig.start_pressed_ms = Time.get_ticks_msec()
	get_tree().paused = false
	var course := Loc.t(String(TrackCatalog.get_def(GameConfig.track_id).name))
	ContentPacks.go_to_race(get_tree(), scene_file_path, course + "   /   " + _match_label())


func _update_match() -> void:
	if _net_loading:
		return
	var room := net.room
	var remaining := room.remaining()
	if _net_lost and remaining == 0:
		_net_recovered_until = Time.get_ticks_msec() + 2400
	_net_lost = remaining > 0
	hud.net_status = ""
	if _net_left:
		hud.net_status = Loc.t("The other player has left")
	elif _net_lost:
		hud.net_status = Loc.t("RECONNECTING  %d s") % remaining
	elif Time.get_ticks_msec() < _net_recovered_until:
		hud.net_status = Loc.t("RECONNECTED")
	if not hud.results.has("versus"):
		return
	if room.seat == NetRoom.Seat.ONE and room.agreed():
		_advance_match(randi_range(1, 1 << 30))
		return
	var locked := _net_left or _net_lost
	var next := "round" if room.continuing() else "cup"
	hud.result_action.text = Loc.t("NEXT ROUND" if next == "round" else "BEST OF THREE")
	hud.result_action.visible = not _net_left
	hud.result_action.disabled = locked or not room.can_choose(next)
	hud.next_button.disabled = locked or not room.can_choose("next")
	hud.retry_button.disabled = locked or not room.can_choose("swap")
	var info := hud.net_status
	var option := room.choice if room.seat == NetRoom.Seat.ONE else room.peer_choice
	if info.is_empty():
		if room.rival_ms <= 0:
			info = Loc.t("Waiting for the other player...")
		elif option.is_empty():
			info = Loc.t("P1 PICKS  /  P2 CONFIRMS")
		else:
			var action := str({"swap": hud.retry_button.text, "next": hud.next_button.text,
				"cup": hud.result_action.text, "round": hud.result_action.text}.get(option, ""))
			info = Loc.t("P2 TO CONFIRM  /  %s") % action
	var title := Loc.t("ONLINE BATTLE")
	if room.cup:
		var score := room.score()
		title = "%s   /   P1  %d - %d  P2" % [Loc.t("BEST OF THREE" if room.continuing() else "SERIES COMPLETE"), score[0], score[1]]
	hud.results.online = {"title": title, "info": info, "mine": room.finish_ms, "theirs": room.rival_ms,
		"seat": room.seat, "left": _net_left, "lead": 3 - room.lead}
