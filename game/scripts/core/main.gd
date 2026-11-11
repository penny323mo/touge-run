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
	hud.build_label.text = BuildInfo.short_label(build)
	_on_layout_changed()


func _build_environment() -> void:
	# Dusk: readable road first (Master Plan §11.2) — bright horizon, cool ambient, light distance fog.
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.07, 0.1, 0.24)
	mat.sky_horizon_color = Color(0.95, 0.5, 0.28)
	mat.sky_curve = 0.09
	mat.ground_horizon_color = Color(0.5, 0.33, 0.3)
	mat.ground_bottom_color = Color(0.06, 0.07, 0.1)
	mat.sun_angle_max = 12.0
	mat.sun_curve = 0.08
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.56, 0.78)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.47, 0.4, 0.5)
	env.fog_density = 0.0042
	env.fog_sky_affect = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-14, -128, 0)   # low sun
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.76, 0.58)
	sun.shadow_enabled = false  # default off for mobile; contact shadow under the car instead
	add_child(sun)


func _process(delta: float) -> void:
	var stats := perf.stats()
	hud.show_state(car.telemetry, stats, input_adapter.touch.debug_string())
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
		})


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
