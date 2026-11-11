extends Node3D
## M0 boot scene: proving ground + one car + chase camera + HUD + touch controls.
## Wires InputAdapter -> ArcadeCar (SPEC-M0-001). No race logic yet (M2).

const CAR_SPEC_PATH := "res://game/resources/cars/proto_a.tres"

var input_adapter: InputAdapter
var car: ArcadeCar
var camera: ChaseCamera
var hud: Hud
var touch_controls: TouchControls
var perf: PerformanceMonitor
var web: WebBridge
var build: Dictionary
var track_path: TrackPath
var _publish_timer: float = 0.0
var sun: DirectionalLight3D
var shadows_on: bool = true
var _quality_locked: bool = false
const SKY_YAW_DEG := 0.0
var _run_time: float = 0.0
var _run_started: bool = false
var _run_finished: bool = false
var _progress: float = 0.0
var _progress_index: int = -1

## "touge" = TRK-01 mountain road (default); "proving" = flat physics proving ground (tests).
@export var world_kind: String = "touge"


func _ready() -> void:
	# Main keeps running while paused (publishes state, handles UI); gameplay nodes are PAUSABLE.
	process_mode = Node.PROCESS_MODE_ALWAYS
	build = BuildInfo.load_info()
	print("[TougeRun] boot ", JSON.stringify(build))
	_build_environment()
	var spawn := Transform3D(Basis.IDENTITY, TestGroundBuilder.SPAWN)
	if world_kind == "proving":
		TestGroundBuilder.build(self)
	else:
		track_path = Trk01.build()
		TrackBuilder.build(self, track_path, Trk01.ROAD_WIDTH)
		spawn = TrackBuilder.spawn_transform(track_path)

	car = ArcadeCar.new()
	car.name = "Car"
	car.spec = load(CAR_SPEC_PATH) as CarSpec
	car.transform = spawn
	car.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(car)

	camera = ChaseCamera.new()
	camera.name = "ChaseCamera"
	camera.target = car
	camera.process_mode = Node.PROCESS_MODE_PAUSABLE
	camera.near = 0.1
	camera.far = 900.0
	add_child(camera)
	camera.current = true
	camera.snap_to_target()

	input_adapter = InputAdapter.new()
	input_adapter.name = "InputAdapter"
	add_child(input_adapter)
	input_adapter.frame_ready.connect(car.set_input)
	input_adapter.pause_requested.connect(toggle_pause)

	perf = PerformanceMonitor.new()
	add_child(perf)
	web = WebBridge.new()
	add_child(web)
	web.interrupted.connect(_on_interrupted)
	var orbit := web.query_param("orbit")
	if orbit.is_valid_float():
		camera.orbit_deg = orbit.to_float()
		camera.distance = 6.2
		camera.height = 1.5
		camera.snap_to_target()
	if web.query_param("shadows") == "0":
		set_shadows(false)
		_quality_locked = true
	# Dev aid: ?s=<metres> starts at that distance along the track (not a gameplay feature).
	var s_param := web.query_param("s")
	if track_path != null and s_param.is_valid_float():
		car.reset_to_spawn(TrackBuilder.spawn_transform(track_path, clampf(s_param.to_float(), 0.0, track_path.length - 5.0)))
		camera.snap_to_target()
	web.layout_changed.connect(_on_layout_changed)

	var ui := CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	hud = Hud.new()
	ui.add_child(hud)
	touch_controls = TouchControls.new()
	touch_controls.touch = input_adapter.touch
	ui.add_child(touch_controls)
	hud.resume_button.pressed.connect(func() -> void: set_paused(false))
	hud.set_track(track_path)
	hud.touch_layout = touch_controls.visible
	touch_controls.touch_detected.connect(func() -> void: hud.touch_layout = true)
	car.was_reset.connect(func() -> void:
		_run_time = 0.0
		_run_started = false
		_run_finished = false
		_progress_index = -1)
	_on_layout_changed()


func _build_environment() -> void:
	# Real photographed sky (CC0 Poly Haven HDRI, tonemapped) drives ambient light and paint reflections.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = TrackBuilder.ph("sky_4k.jpg")
	mat.energy_multiplier = 1.0
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky = sky
	env.sky_rotation = Vector3(0, deg_to_rad(SKY_YAW_DEG), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.83, 0.93)
	env.fog_density = 0.0014
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = TrackBuilder.SUN_EULER_DEG
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 95.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.2
	add_child(sun)


## Real-time shadows are the first thing to go when the device cannot hold frame rate; the baked
## leaf-shadow dapple in the road / terrain shaders takes over so the road never looks flat.
func set_shadows(on: bool) -> void:
	shadows_on = on
	sun.shadow_enabled = on
	var track := get_node_or_null("Track")
	if track != null:
		for key: String in ["road_material", "terrain_material"]:
			if track.has_meta(key):
				(track.get_meta(key) as ShaderMaterial).set_shader_parameter("shade_strength", 0.0 if on else 0.4)


func _auto_quality(stats: Dictionary) -> void:
	if _quality_locked or float(stats.get("window_s", 0.0)) < 6.0:
		return
	var fps := float(stats.get("median_fps", 60.0))
	if shadows_on and fps < 40.0:
		set_shadows(false)
		perf.reset()
		print("[TougeRun] quality: shadows off (median fps %.0f)" % fps)
	elif not shadows_on and fps < 28.0 and get_viewport().scaling_3d_scale > 0.8:
		get_viewport().scaling_3d_scale = 0.75
		perf.reset()
		print("[TougeRun] quality: render scale 0.75 (median fps %.0f)" % fps)
	else:
		_quality_locked = true


func _process(delta: float) -> void:
	var stats := perf.stats()
	_update_run(delta)
	_auto_quality(stats)
	hud.show_state(car.telemetry, stats, input_adapter.touch.debug_string(), _run_time, _run_finished,
		_progress, BuildInfo.short_label(build))
	_publish_timer += delta
	if _publish_timer >= 0.25:
		_publish_timer = 0.0
		web.publish({
			"build": build,
			"perf": stats,
			"telemetry": car.telemetry.to_dict(),
			"input": input_adapter.current.to_dict(),
			"touch": {"fingers": input_adapter.touch.finger_count(), "desc": input_adapter.touch.debug_string()},
			"paused": get_tree().paused,
			"quality": {"shadows": shadows_on, "render_scale": get_viewport().scaling_3d_scale},
			"run": {"time_s": snappedf(_run_time, 0.001), "finished": _run_finished, "progress": snappedf(_progress, 0.0001)},
		})


## Free-run timer: starts on first movement after a reset, stops at the finish gantry.
## (Not the race system — no countdown, checkpoints or validity yet; that is M2 / RaceDirector.)
func _update_run(delta: float) -> void:
	if track_path == null or get_tree().paused:
		return
	_progress_index = track_path.nearest_index(car.global_position, _progress_index)
	var s := track_path.distance_at(_progress_index)
	_progress = s / track_path.length
	if not _run_started and car.state.speed() > 0.5:
		_run_started = true
	if _run_started and not _run_finished:
		_run_time += delta
		if s >= track_path.length - 40.0:
			_run_finished = true


func toggle_pause() -> void:
	set_paused(not get_tree().paused)


func set_paused(p: bool) -> void:
	input_adapter.release_all()
	car.set_input(input_adapter.current)
	get_tree().paused = p
	hud.pause_panel.visible = p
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
	if hud == null:
		return
	var portrait := web.is_portrait() if web.enabled else false
	hud.rotate_panel.visible = portrait
	if portrait and not get_tree().paused:
		set_paused(true)  # never keep driving behind the rotate overlay (AC-011)
	var css := web.safe_area_css()
	if css.is_empty():
		touch_controls.set_safe_insets(0, 0, 0, 0)
		return
	# CSS px -> canvas px.
	var vp := get_viewport().get_visible_rect().size
	var inner_w := float(css.get("innerWidth", vp.x))
	var k := vp.x / maxf(inner_w, 1.0)
	touch_controls.set_safe_insets(float(css.get("left", 0)) * k, float(css.get("top", 0)) * k,
		float(css.get("right", 0)) * k, float(css.get("bottom", 0)) * k)
	hud.safe_left = float(css.get("left", 0)) * k
	hud.safe_right = float(css.get("right", 0)) * k
