extends SceneTree
## T2 scene integration: real Godot physics with the real main scene (headless).
## godot --headless --path . --script tests/integration/run_scene_tests.gd

var main: Node3D
var car: ArcadeCar
var results: Array = []
var failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	GameConfig.reverse = false
	main = (load("res://game/scenes/boot/proving_ground.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	car = main.get("car")
	# Drive the car directly; detach the live keyboard/touch adapter.
	var adapter: InputAdapter = main.get("input_adapter")
	adapter.frame_ready.disconnect(Callable(main, "_on_frame"))

	await _case("boot_settles_on_ground", _t_boot)
	await _case("straight_line_acceleration", _t_straight)
	await _case("reset_returns_to_spawn", _t_reset)
	await _case("wall_collision_no_tunnel_no_launch_not_stuck", _t_wall)
	await _case("wall_brush_vs_impact", _t_wall_glance)
	await _case("hill_up_and_down_stays_on_road", _t_hill)
	await _case("drift_in_engine_physics", _t_drift)
	await _case("wheels_are_straight_and_do_not_wobble", _t_wheels)
	await _case("pause_and_interrupt_release_input", _t_pause)
	await _case("controls_panel_options", _t_controls)
	await _case("chase_camera_preview_and_storage", _t_camera)
	await _case("touch_fade_preview_and_save", _t_fade)
	await _case("touch_layout_multitouch_and_storage", _t_pedals)
	await _case("wet_circuit_lamps_follow_car_and_wrap", _t_lamps)
	await _case("tunnel_weather_and_quality", _t_shelter)
	await _case("traffic_spray_tracks_the_car_and_weather", _t_spray)
	await _case("lighting_warmup_restores_the_race", _t_warmup)

	print("\nT2 SUMMARY: %d PASS / %d RUN / %d FAIL" % [results.size() - failed, results.size(), failed])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		var fa := FileAccess.open(out, FileAccess.WRITE)
		fa.store_string(JSON.stringify({"engine": Engine.get_version_info().string, "total": results.size(), "failed": failed, "results": results}, "  "))
	# Free the scene before quitting so looping audio streams are released (otherwise the engine
	# reports "resources still in use at exit", which tools/test.sh treats as a failure).
	main.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed > 0 else 0)


func _case(name: String, fn: Callable) -> void:
	var ctx := {"fail": [], "notes": []}
	await fn.call(ctx)
	var ok: bool = (ctx.fail as Array).is_empty()
	if not ok:
		failed += 1
	results.append({"test": name, "pass": ok, "failures": ctx.fail, "notes": ctx.notes})
	print("%s  %s" % ["PASS" if ok else "FAIL", name])
	for x in ctx.fail: print("      ✗ ", x)
	for x in ctx.notes: print("      · ", x)


func _check(ctx: Dictionary, cond: bool, msg: String) -> void:
	if not cond:
		(ctx.fail as Array).append(msg)


func _note(ctx: Dictionary, msg: String) -> void:
	(ctx.notes as Array).append(msg)


func _place(pos: Vector3, heading: float) -> void:
	car.reset_to_spawn(Transform3D(Basis(Vector3.UP, heading), pos))
	car.set_input(VehicleInputFrame.new())


func _drive(secs: float, frame: VehicleInputFrame, probe: Callable = Callable()) -> void:
	var n := roundi(secs * 60.0)
	for i in n:
		car.set_input(frame)
		await physics_frame
		if probe.is_valid():
			probe.call()


func _t_boot(ctx: Dictionary) -> void:
	await _drive(1.0, VehicleInputFrame.new())
	_note(ctx, "pos %s on_ground %s" % [car.global_position, car.is_on_floor()])
	_check(ctx, car.is_on_floor(), "on floor after 1 s")
	_check(ctx, absf(car.global_position.y) < 0.15, "rests at ground height")
	_check(ctx, car.state.speed() < 0.05, "at rest without input")


func _t_straight(ctx: Dictionary) -> void:
	_place(TestGroundBuilder.SPAWN, 0.0)
	var z0 := car.global_position.z
	var air := [0]
	await _drive(5.0, VehicleInputFrame.make(0, 1, 0), func() -> void: if not car.is_on_floor(): air[0] += 1)
	var kmh := car.telemetry.speed_kmh
	_note(ctx, "after 5 s: %.1f km/h, moved %.1f m, airborne frames %d, x drift %.3f" % [kmh, z0 - car.global_position.z, air[0], car.global_position.x])
	_check(ctx, kmh > 100.0 and kmh < 145.0, "≈ unit-model speed (100..145 km/h)")
	_check(ctx, air[0] <= 2, "stays grounded on flat road")
	_check(ctx, absf(car.global_position.x) < 0.2, "tracks straight")


func _t_reset(ctx: Dictionary) -> void:
	var resets := car.telemetry.resets
	var f := VehicleInputFrame.make(0, 1, 0)
	f.reset = true
	car.set_input(f)
	await physics_frame
	await physics_frame
	_check(ctx, car.global_position.distance_to(car.spawn_transform.origin) < 0.3, "back at spawn")
	_check(ctx, car.velocity.length() < 0.5, "velocity cleared (%.2f)" % car.velocity.length())
	_check(ctx, car.telemetry.resets == resets + 1, "reset counted once")


## Use the real car and the flat wall at x = -8.5. Its rear corner reaches the
## wall during a drift even when its nose points back towards the road.
func _wall_pass(ctx: Dictionary, label: String, heading_deg: float, approach_deg: float, gap: float) -> Dictionary:
	var heading := deg_to_rad(heading_deg)
	var reach := (car.spec.width * cos(heading) + car.spec.length * absf(sin(heading))) * 0.5
	_place(Vector3(-8.5 + reach + gap, 0.01, 10.0), heading)
	await physics_frame
	await physics_frame
	if heading_deg < 0.0:
		car.state.drift_state = CarState.Drift.DRIFTING
	car.nudge(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(approach_deg)) * (100.0 / 3.6))
	var hits := car.telemetry.wall_hits
	var touches := 0
	var first := 0.0
	for tick in 16:
		await physics_frame
		if car.is_on_wall():
			touches += 1
		if tick == 0:
			first = car._vel.length() * 3.6
			if heading_deg < 0.0:
				_check(ctx, car.state.drift_state == CarState.Drift.DRIFTING, "rear corner test must actually be drifting")
	var speed := car._vel.length() * 3.6
	var count := car.telemetry.wall_hits - hits
	_note(ctx, "%s: 100 km/h entry, %.2f after 1 tick, %.2f after another 0.25 s, %d wall frames, %d hits" % [label, first, speed, touches, count])
	return {"speed": speed, "touches": touches, "hits": count}


func _t_wall_glance(ctx: Dictionary) -> void:
	var clear := await _wall_pass(ctx, "straight, 1 m clear", 0, 0, 1.0)
	var near := await _wall_pass(ctx, "straight, 5 cm clear", 0, 0, 0.05)
	_check(ctx, near.touches == 0 and absf(near.speed - clear.speed) < 0.1, "proximity must not cost speed")
	var slide := await _wall_pass(ctx, "drift, 1 m clear", -14, 5, 1.0)
	var brush := await _wall_pass(ctx, "drift, rear corner brush", -14, 5, 0.03)
	_check(ctx, slide.touches == 0 and brush.touches > 0 and brush.hits == 1, "compare a clear drift with one real contact")
	_check(ctx, brush.speed >= slide.speed - 4.0, "a released graze should cost at most 4 km/h against a clean drift")
	var rub := await _wall_pass(ctx, "shallow rub", 3, 3, 0.03)
	_check(ctx, rub.hits == 1 and rub.speed >= clear.speed - 5.0, "a shallow scrape should keep momentum")
	var glance := await _wall_pass(ctx, "10 degree glance", 10, 10, 0.06)
	_check(ctx, glance.hits > 0 and glance.speed > 80.0 and glance.speed < rub.speed, "a moderate side impact should cost more than a brush without halving speed")
	var crash := await _wall_pass(ctx, "45 degree impact", 45, 45, 0.1)
	_check(ctx, crash.hits >= 1 and crash.speed < 55.0, "a hard impact must still slow the car significantly")
	var reset := await _wall_pass(ctx, "straight after reset", 0, 0, 0.05)
	_check(ctx, absf(reset.speed - clear.speed) < 0.1, "reset must clear wall drag immediately")


func _t_wall(ctx: Dictionary) -> void:
	# TestWall: x=-9 (thickness 1 => face at x=-8.5), z -20..20. Car faces -X.
	_place(Vector3(10, 0.05, 0), PI * 0.5)
	var min_x := [999.0]
	var max_y := [0.0]
	var max_speed_before := [0.0]
	await _drive(4.0, VehicleInputFrame.make(0, 1, 0), func() -> void:
		min_x[0] = minf(min_x[0], car.global_position.x)
		max_y[0] = maxf(max_y[0], car.global_position.y)
		if car.telemetry.wall_hits == 0: max_speed_before[0] = car.telemetry.speed_kmh)
	var hit_speed: float = max_speed_before[0]
	var after := car.telemetry.speed_kmh
	_note(ctx, "impact ≈%.0f km/h, min x %.2f, max y %.2f, hits %d, speed after %.1f km/h" % [hit_speed, min_x[0], max_y[0], car.telemetry.wall_hits, after])
	_check(ctx, car.telemetry.wall_hits >= 1, "wall hit registered")
	var sparks := car.get_node_or_null("Fx/Sparks") as Node3D
	_check(ctx, sparks != null and absf(sparks.global_position.x - (-8.5)) < 0.6, "spark burst placed at the wall face (x %.2f)" % (sparks.global_position.x if sparks != null else 999.0))
	_check(ctx, min_x[0] > -8.5 + 1.5, "no tunnelling (front stays outside wall face)")
	_check(ctx, max_y[0] < 1.0, "no launch / abnormal bounce")
	var x_before := car.global_position.x
	await _drive(3.0, VehicleInputFrame.make(0, 0, 1))
	_note(ctx, "reversed %.1f m away from wall" % (car.global_position.x - x_before))
	_check(ctx, car.global_position.x - x_before > 2.0, "can reverse away (not permanently stuck)")


func _t_hill(ctx: Dictionary) -> void:
	# Hill on x=80: ramp z -45..-15 up 7°, plateau, ramp 15..45 down. Approach from z=-80 heading +Z.
	_place(Vector3(80, 0.05, -80), PI)
	var max_y := [-99.0]
	var min_y := [99.0]
	var air := [0]
	await _drive(9.0, VehicleInputFrame.make(0, 0.8, 0), func() -> void:
		max_y[0] = maxf(max_y[0], car.global_position.y)
		min_y[0] = minf(min_y[0], car.global_position.y)
		if not car.is_on_floor(): air[0] += 1)
	var top := 30.0 * tan(deg_to_rad(7.0))
	_note(ctx, "z end %.1f, max y %.2f (plateau %.2f), min y %.2f, airborne frames %d, speed %.0f km/h" % [car.global_position.z, max_y[0], top, min_y[0], air[0], car.telemetry.speed_kmh])
	_check(ctx, car.global_position.z > 50.0, "crossed the hill")
	_check(ctx, absf(max_y[0] - top) < 0.6, "climbed to plateau height")
	_check(ctx, min_y[0] > -0.2, "never sank through the road")
	_check(ctx, absf(car.global_position.y) < 0.15, "back on flat ground")
	_check(ctx, air[0] < 30, "no big launches over crests (airborne frames %d)" % air[0])


func _t_drift(ctx: Dictionary) -> void:
	_place(Vector3(-60, 0.05, 225), 0.0)   # open grass: 460 m ahead, 180 m to the left before any wall
	await _drive(2.5, VehicleInputFrame.make(0, 1, 0))
	var seen := {}
	var hits0 := car.telemetry.wall_hits
	var max_slip := [0.0]
	var probe := func() -> void:
		seen[car.telemetry.drift_state] = true
		max_slip[0] = maxf(max_slip[0], absf(car.telemetry.slip_angle_deg))
	await _drive(0.4, VehicleInputFrame.make(-1, 1, 0, true), probe)
	await _drive(1.2, VehicleInputFrame.make(-0.6, 1, 0), probe)
	await _drive(0.5, VehicleInputFrame.make(0.6, 0.5, 0), probe)
	await _drive(1.6, VehicleInputFrame.make(0, 0.5, 0), probe)
	_check(ctx, car.telemetry.wall_hits == hits0, "scenario stayed clear of walls (%d hits)" % (car.telemetry.wall_hits - hits0))
	_note(ctx, "states %s, max slip %.1f°, final %s, %.0f km/h" % [seen.keys(), max_slip[0], car.telemetry.drift_state, car.telemetry.speed_kmh])
	_check(ctx, seen.has("DRIFTING"), "entered DRIFTING in engine physics")
	_check(ctx, max_slip[0] > 12.0, "observable slip angle")
	_check(ctx, car.telemetry.drift_state == "GRIP", "recovered to GRIP")
	_check(ctx, max_slip[0] <= car.spec.max_slip_angle_deg + 8.0, "slip bounded")
	_check(ctx, car.telemetry.speed_kmh > 40.0, "keeps speed through drift")
	# Exit boost in the real scene: hold a slide for 1.4 s, let the steering go, keep the throttle in.
	_place(Vector3(-60, 0.05, 225), 0.0)
	await _drive(2.5, VehicleInputFrame.make(0, 1, 0))
	var hits1 := car.telemetry.wall_hits
	await _drive(1.4, VehicleInputFrame.make(-1, 1, 0))
	var boosted := [false]
	var v_exit := [0.0]
	await _drive(0.35, VehicleInputFrame.make(0, 1, 0), func() -> void:
		boosted[0] = boosted[0] or car.telemetry.boost)
	v_exit[0] = car.telemetry.speed_kmh
	await _drive(1.0, VehicleInputFrame.make(0, 1, 0), func() -> void:
		boosted[0] = boosted[0] or car.telemetry.boost)
	_note(ctx, "exit boost: seen=%s, %.0f -> %.0f km/h in the next second" % [boosted[0], v_exit[0], car.telemetry.speed_kmh])
	_check(ctx, car.telemetry.wall_hits == hits1, "boost scenario stayed clear of walls")
	_check(ctx, boosted[0], "a held slide released cleanly gives the exit boost in the engine")
	_check(ctx, car.telemetry.speed_kmh > v_exit[0] + 8.0, "car pulls away after the slide")


func _t_pause(ctx: Dictionary) -> void:
	_place(TestGroundBuilder.SPAWN, 0.0)
	await _drive(1.0, VehicleInputFrame.make(0, 1, 0))
	var adapter: InputAdapter = main.get("input_adapter")
	adapter.touch.touch_down(0, TouchState.Ctl.GAS)
	main.call("_on_interrupted", "blur")
	_check(ctx, paused, "blur pauses the game")
	_check(ctx, adapter.touch.finger_count() == 0, "touches released on blur")
	_check(ctx, car.input_frame.throttle == 0.0, "car throttle zeroed on blur")
	var p0 := car.global_position
	for i in 30:
		await physics_frame
	_check(ctx, car.global_position.distance_to(p0) < 0.001, "car frozen while paused")
	main.call("set_paused", false)
	_check(ctx, not paused, "resume")
	_check(ctx, adapter.sample().throttle == 0.0, "no stuck throttle after resume")


func _t_camera(ctx: Dictionary) -> void:
	var hud: Hud = main.get("hud")
	var camera: ChaseCamera = main.get("camera")
	var fx: SpeedFx = main.get("speed_fx")
	var panel := hud.camera_panel
	camera.set_framing(ChaseCamera.DEFAULT_FRAME, false)
	camera.hood = true
	main.call("set_paused", true)
	hud.camera_button.pressed.emit()
	_check(ctx, paused and panel.visible and not hud.pause_panel.visible and not camera.hood, "preview chase without unpausing")
	var p0 := camera.global_position
	panel.rows[0].increase.pressed.emit()
	_check(ctx, p0.distance_to(camera.global_position) > 0.2, "camera moves before applying")
	main.call("toggle_pause")
	_check(ctx, paused and not panel.visible and camera.hood and camera.framing == ChaseCamera.DEFAULT_FRAME, "Escape restores bonnet and pauses")
	hud.camera_button.pressed.emit()
	panel.rows[1].increase.pressed.emit()
	panel.rows[2].decrease.pressed.emit()
	panel.shake.pressed.emit()
	var path := SaveService.PATH
	SaveService.PATH = path + "/blocked"
	panel.apply.pressed.emit()
	SaveService.PATH = path
	_check(ctx, panel.visible and not SaveService.option("cam_steady", false), "failed save stays open and preserves settings")
	panel.apply.pressed.emit()
	_check(ctx, not panel.visible and not camera.hood and hud.pause_panel.visible, "save returns to the pause menu in chase view")
	SaveService._loaded = false
	SaveService._data = {}
	camera.load_preferences()
	_check(ctx, camera.steady and camera.framing == Vector3i(2, 4, 3), "reload saved camera choices")
	fx.trauma = 1.0
	fx._process(0.016)
	_check(ctx, camera.h_offset == 0.0 and camera.v_offset == 0.0, "no impact shake in steady mode")
	hud.camera_button.pressed.emit()
	panel.defaults.pressed.emit()
	panel.apply.pressed.emit()
	fx._process(0.016)
	_check(ctx, camera.framing == ChaseCamera.DEFAULT_FRAME and Vector2(camera.h_offset, camera.v_offset).length() > 0.0, "defaults restore normal shake")
	main.call("set_paused", false)


func _t_controls(ctx: Dictionary) -> void:
	var hud: Hud = main.get("hud")
	var tc: TouchControls = main.get("touch_controls")
	var adapter: InputAdapter = main.get("input_adapter")
	var vp := tc.get_viewport_rect().size
	var gas0: Vector2 = tc._btn[TouchState.Ctl.GAS]["c"]
	_check(ctx, gas0.x > vp.x * 0.5 and tc.hit_test(Vector2(vp.x * 0.2, vp.y * 0.7)) == TouchState.Ctl.STICK, "default layout: pedals right, stick left")
	main.call("set_paused", true)
	hud.controls_button.pressed.emit()
	_check(ctx, hud.controls_panel.visible, "CONTROLS opens the panel from the pause menu")
	for b: Button in [hud.auto_gas_button, hud.auto_brake_button, hud.steer_assist_button, hud.tilt_button, hud.tilt_level_button]:
		_check(ctx, b.offset_left >= hud.easy_button.offset_left - 0.5 and b.offset_right <= hud.easy_button.offset_right + 0.5, "%s sits inside the panel's column" % b.text)
	hud.auto_gas_button.pressed.emit()
	_check(ctx, ControlPrefs.auto_gas and adapter.auto_gas, "auto gas reaches the input layer")
	hud.tilt_button.pressed.emit()
	_check(ctx, ControlPrefs.tilt and not hud.tilt_level_button.disabled and hud.controls_status.text != "", "tilt on: sensitivity unlocked, status line shown (%s)" % hud.controls_status.text)
	var lv := ControlPrefs.tilt_level
	hud.tilt_level_button.pressed.emit()
	_check(ctx, ControlPrefs.tilt_level == (lv + 1) % 3, "sensitivity cycles")
	_check(ctx, SaveService.option("tilt", false) and SaveService.option("auto_gas", false), "choices are saved")
	hud.tilt_button.pressed.emit()
	hud.auto_gas_button.pressed.emit()
	_check(ctx, is_equal_approx((tc._btn[TouchState.Ctl.GAS]["c"] as Vector2).x, gas0.x), "no control option moves the pedals")
	var base: float = CarCatalog.make_spec(CarCatalog.get_def(GameConfig.car_id), float((main.get("theme") as Dictionary)["grip"])).assist_strength   # the car's own (WEAK)
	hud.easy_button.pressed.emit()
	_check(ctx, ControlPrefs.easy() and adapter.auto_gas and is_equal_approx(car.spec.assist_strength, ControlPrefs.MID_ASSIST_STRENGTH), "easy preset uses the capped maximum")
	for i in 5:
		hud.steer_assist_button.decrease.pressed.emit()
	_check(ctx, ControlPrefs.steer_level == 5 and ControlPrefs.brake_level == 10 and is_equal_approx(car.spec.assist_strength, lerpf(base, 0.14, 0.4)), "steering at 5 matches former 7; brake stays at 10")
	for i in 10:
		hud.auto_brake_button.decrease.pressed.emit()
	hud.steer_assist_button.increase.pressed.emit()
	_check(ctx, ControlPrefs.steer_level == 6 and ControlPrefs.brake_level == 0 and car.spec.drift_corner_brake == 0.0 and hud.auto_brake_button.decrease.disabled, "independent controls with hard endpoints")
	hud.drift_assist_button.pressed.emit()
	_check(ctx, not car.spec.auto_drift, "drift assist switches off on the car")
	hud.drift_assist_button.pressed.emit()
	var lock0 := car.spec.steering_limit_high_speed
	hud.steer_sense_button.pressed.emit()
	_check(ctx, ControlPrefs.steer_sense == 2 and car.spec.steering_limit_high_speed > lock0, "sensitivity MID -> HIGH on the car")
	hud.steer_sense_button.pressed.emit()
	hud.steer_sense_button.pressed.emit()
	hud.easy_button.pressed.emit()
	hud.easy_button.pressed.emit()
	_check(ctx, not ControlPrefs.auto_gas and ControlPrefs.brake_level == 0 and ControlPrefs.steer_level == 0, "EASY MODE off clears all three")
	_check(ctx, not ControlPrefs.tilt and not adapter.auto_gas and adapter.tilt_steer == 0.0, "everything switches back off")
	main.call("set_paused", false)
	_check(ctx, not hud.controls_panel.visible, "resuming closes the panel")


## Regression for the "crooked / deforming wheels" device reports: the licensed model ships with its
## front wheels posed at 30° steer. Every wheel's real axle (thin axis of the rim mesh) must match the
## car's lateral axis when driving straight, and must stay on it while the wheel spins (no wobble).
func _wheel_axle_error_deg(pivot_name: String) -> float:
	var pivot := car.get_node("Visual/Wheels/" + pivot_name) as Node3D
	var wheel := (pivot.get_node("Spin") as Node3D).get_child(0) as Node3D
	var rim: MeshInstance3D = null
	for c: Node in wheel.get_children():
		if c is MeshInstance3D and String(c.name).contains("Rim"):
			rim = c
	if rim == null:
		return 0.0   # procedural fallback body: wheels are built axis-aligned
	var ab := rim.get_aabb()
	var axis := Vector3.RIGHT
	if ab.size.y < ab.size.x and ab.size.y < ab.size.z: axis = Vector3.UP
	elif ab.size.z < ab.size.x and ab.size.z < ab.size.y: axis = Vector3.BACK
	var axle := (rim.global_transform.basis * axis).normalized()
	var lateral := (car.get_node("Visual") as Node3D).global_transform.basis.x.normalized()
	return rad_to_deg(acos(clampf(absf(axle.dot(lateral)), 0.0, 1.0)))


func _t_wheels(ctx: Dictionary) -> void:
	_place(Vector3(-120, 0.05, 150), 0.0)
	await _drive(0.5, VehicleInputFrame.new())
	for w: String in ["FL", "FR", "RL", "RR"]:
		var e := _wheel_axle_error_deg(w)
		_check(ctx, e < 1.0, "%s axle aligned at rest (off by %.2f deg)" % [w, e])
	var worst := [0.0]
	await _drive(3.0, VehicleInputFrame.make(0, 1, 0), func() -> void:
		for w: String in ["FL", "FR", "RL", "RR"]:
			worst[0] = maxf(worst[0], _wheel_axle_error_deg(w)))
	_note(ctx, "max axle deviation while rolling straight for 3 s: %.3f deg" % worst[0])
	_check(ctx, worst[0] < 1.0, "no wobble while spinning (max %.2f deg)" % worst[0])
	await _drive(0.6, VehicleInputFrame.make(1, 0.3, 0))
	var fl := _wheel_axle_error_deg("FL")
	var shown := rad_to_deg(minf(absf(car.state.steer_angle), ArcadeCar.MAX_VISUAL_STEER))
	_note(ctx, "front-left axle while steering: %.1f deg (shown steer %.1f deg)" % [fl, shown])
	_check(ctx, absf(fl - shown) < 1.5, "front wheel turns by exactly the shown steer angle")
	_check(ctx, _wheel_axle_error_deg("RL") < 1.0, "rear wheel unaffected by steering")


func _press_three(target: Control, tc: TouchControls) -> void:
	var points := [tc._stick_home, tc._btn[TouchState.Ctl.GAS].c, tc._btn[TouchState.Ctl.DRIFT].c]
	for i in points.size():
		var event := InputEventScreenTouch.new()
		event.index = i
		event.position = points[i]
		event.pressed = true
		target.call("_input", event)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = tc._stick_home - Vector2(tc._stick_radius, 0)
	target.call("_input", drag)


func _t_fade(ctx: Dictionary) -> void:
	var hud: Hud = main.get("hud")
	var tc: TouchControls = main.get("touch_controls")
	var before := tc.fade
	main.call("set_paused", true)
	hud.fade_button.pressed.emit()
	await process_frame
	var panel: TouchFadePanel = main.get("_fade_panel")
	panel.slider.value = 100
	_press_three(panel, panel.preview)
	_check(ctx, panel.preview.touch.finger_count() == 3 and tc.touch.finger_count() == 0 and panel.preview.fade == 100, "private preview takes three fingers at full transparency")
	panel.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(ctx, panel.preview.touch.finger_count() == 0 and panel.get("_fingers").is_empty(), "native focus loss clears held preview contacts")
	_check(ctx, panel.preview.fade == 100 and tc.fade == before, "losing focus preserves the draft without applying it")
	panel.cancel.pressed.emit()
	await process_frame
	_check(ctx, hud.pause_panel.visible and tc.fade == before and TouchControls.saved_fade() == before, "cancel returns to pause without changing the live controls")
	hud.fade_button.pressed.emit()
	await process_frame
	panel = main.get("_fade_panel")
	panel.slider.value = 100
	var path := SaveService.PATH
	SaveService.PATH = path + "/blocked"
	panel.apply.pressed.emit()
	SaveService.PATH = path
	_check(ctx, panel.visible and tc.fade == before and TouchControls.saved_fade() == before, "retry after failed save retains both draft and current layout")
	panel.apply.pressed.emit()
	await process_frame
	SaveService._loaded = false
	_check(ctx, tc.fade == 100 and TouchControls.saved_fade() == 100 and hud.pause_panel.visible, "apply persists and returns to pause")
	main.call("set_paused", false)
	await process_frame
	_press_three(tc, tc)
	_check(ctx, tc.touch.finger_count() == 3 and tc.touch.is_down(TouchState.Ctl.GAS) and tc.touch.is_down(TouchState.Ctl.DRIFT) and tc.touch.steer_value() < -0.8, "invisible controls remain playable")
	tc.clear_input()
	main.call("set_paused", true)
	hud.fade_button.pressed.emit()
	await process_frame
	panel = main.get("_fade_panel")
	panel.slider.value = before
	panel.apply.pressed.emit()
	main.call("set_paused", false)
	await process_frame


func _t_pedals(ctx: Dictionary) -> void:
	var hud: Hud = main.get("hud")
	var tc: TouchControls = main.get("touch_controls")
	var adapter: InputAdapter = main.get("input_adapter")
	main.call("set_paused", true)
	hud.controls_button.pressed.emit()
	hud.layout_button.pressed.emit()
	await process_frame
	var editor: PedalEditor = main.get("_pedal_editor")
	editor.hand.pressed.emit()
	editor.scale_row.increase.pressed.emit()
	editor.opacity_row.decrease.pressed.emit()
	editor.test.pressed.emit()
	_press_three(editor, editor.preview)
	var state := editor.preview.touch
	_check(ctx, state.finger_count() == 3 and state.steer_value() < -0.8 and state.is_down(TouchState.Ctl.GAS) and state.is_down(TouchState.Ctl.DRIFT), "three touches in test")
	_check(ctx, tc.touch.finger_count() == 0 and paused, "test is isolated from live pedals")
	(main.get("web") as WebBridge).interrupted.emit("blur")
	_check(ctx, state.finger_count() == 0, "blur clears test fingers")
	var path := SaveService.PATH
	SaveService.PATH = path + "/blocked"
	editor.apply.pressed.emit()
	SaveService.PATH = path
	_check(ctx, editor.visible and not tc.pedals.left and not SaveService.option("pedals_left", false), "failed save preserves live layout")
	editor.apply.pressed.emit()
	SaveService._loaded = false
	var saved := PedalLayout.new()
	saved.load_saved()
	_check(ctx, saved.left and saved.sizes == Vector3i(6, 5, 5) and saved.alphas == Vector3i(9, 10, 10), "per-pedal settings survive reload")
	_check(ctx, hud.left_pedals and tc.pedals.left and tc._stick_home.x > tc.size.x * 0.5, "steering and tutorial swap sides")
	main.call("set_paused", false)
	await process_frame
	await process_frame
	_press_three(tc, tc)
	var frame := adapter.sample()
	_check(ctx, frame.throttle == 1.0 and frame.steer < -0.8 and frame.drift, "three fingers reach driving frame")
	tc.set_safe_insets(90, 0, 0, 42)
	_check(ctx, tc.touch.finger_count() == 0 and adapter.sample().throttle == 0.0, "safe area change releases throttle")
	_press_three(tc, tc)
	main.call("_on_interrupted", "blur")
	_check(ctx, tc.touch.finger_count() == 0 and adapter.sample().throttle == 0.0, "focus loss releases throttle")
	hud.controls_button.pressed.emit()
	hud.layout_button.pressed.emit()
	editor = main.get("_pedal_editor")
	editor.defaults.pressed.emit()
	editor.apply.pressed.emit()
	_check(ctx, not tc.pedals.left and tc.pedals.sizes == Vector3i(5, 5, 5) and tc.pedals.alphas == Vector3i(10, 10, 10), "defaults restore the original pedals")
	main.call("set_paused", false)


func _rain_scene(id: String, mode := 0) -> Node3D:
	GameConfig.set_mode_index(mode)
	GameConfig.track_id = id
	GameConfig.car_id = "gt"
	GameConfig.time_of_day = "night"
	GameConfig.weather = "rain"
	var race := (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(race)
	race.call("set_quality_low", false)
	return race


func _check_grove_lights(ctx: Dictionary, race: Node3D) -> void:
	var stands := race.find_children("Stand_*","MultiMeshInstance3D",true,false)
	var camera: Camera3D = race.get("camera")
	_check(ctx, stands.size() > 0 and (camera.cull_mask & Grove.CANOPY_LAYER) != 0, "racing camera retains unshaded trees")
	for stand: MultiMeshInstance3D in stands:
		_check(ctx, stand.layers == Grove.CANOPY_LAYER, "no stand opts back into local lights")
	var found := 0
	for source: Light3D in race.find_children("*","Light3D",true,false):
		if source is OmniLight3D or source is SpotLight3D:
			found += 1
			_check(ctx, (source.light_cull_mask & Grove.CANOPY_LAYER) == 0, "no unused foliage lighting variant at " + str(source.name))
			_check(ctx, (source.light_cull_mask & 1) != 0, "normal lamps still reach road and car")
	_check(ctx, found >= 2, "actual headlight and fill")


func _t_lamps(ctx: Dictionary) -> void:
	var race := _rain_scene("TRK-10")
	_check_grove_lights(ctx, race)
	var player: ArcadeCar = race.get("car")
	var wet: WetLighting = race.get("_wet_lighting")
	var fixture := (race.get_node("Track/LampHeads") as MultiMeshInstance3D).multimesh
	_check(ctx, wet.lamps.size() == fixture.instance_count, "each source belongs to an actual lamp")
	var windows := (race.get_node("Track/ShopWindow") as MultiMeshInstance3D).multimesh
	var signs := (race.get_node("Track/ShopSign") as MultiMeshInstance3D).multimesh
	_check(ctx, windows.use_colors and windows.instance_count > signs.instance_count, "both panes of split storefronts receive the shop tint")
	var frontage := wet.road.get_shader_parameter("shop_lights") as Texture2D
	_check(ctx, frontage != null and frontage.get_height() == 2, "city wet road carries one strip per side")
	_check(ctx, not player._coats.is_empty(), "city paint and glass have reflection passes")
	for coat in player._coats:
		_check(ctx, coat.get_shader_parameter("shop_lights") == frontage, "car and road use the same storefronts")
	var contact := player.get_node("Visual/ContactShadow").material_override as ShaderMaterial
	race.call("set_shadows", false)
	_check(ctx, contact.get_shader_parameter("cast_strength") == 0.0, "night rain has no cast sun shadow")
	# The dummy headless renderer returns identity for every MultiMesh transform.
	# Check world positions against the actual centreline, including the turns.
	var lap := TrackCatalog.build_path(TrackCatalog.get_def("TRK-10"))
	_check(ctx, frontage != null and frontage.get_width() == ceili(lap.length), "shop reflections repeat with the lap")
	var race_path: TrackPath = race.get("track_path")
	for distance: float in [150.0, 150.0 + wet.loop_m]:
		var at := race_path.index_at(distance)
		player.reset_to_spawn(TrackBuilder.spawn_transform(race_path, distance))
		race.set("_progress_index", at)
		race.call("_update_run", 1.0 / 60.0)
		var anchor: Vector4 = player._coats[0].get_shader_parameter("road_anchor")
		_check(ctx, absf(anchor.w - 150.0) <= TrackPath.DS, "shop address wraps on the next lap")
		var r := race_path.right(at)
		_check(ctx, player._coats[0].get_shader_parameter("road_right") == Vector2(r.x, r.z), "reflection follows the track across laps")
	for i in wet.lamps.size():
		var index := lap.index_at(wet.distances[i])
		var offset := wet.lamps[i] - lap.positions[index]
		var lateral := offset.dot(lap.right(index))
		_check(ctx, absf(absf(lateral) - 4.15) < 0.001 and absf(offset.y - 6.4) < 0.001, "source %d lies at lamp height and setback" % i)
	_check(ctx, wet.distances[0] == wet.distances[1] and wet.lamps[0] != wet.lamps[1], "two heads flank the city circuit")
	wet.update(150.0, player, null)
	var initial: PackedVector3Array = wet.road.get_shader_parameter("lamp_positions")
	var left: Vector3 = wet.road.get_shader_parameter("tail_left")
	player.global_position += Vector3.RIGHT
	player.assist_braking = true
	wet.update(150.0 + wet.loop_m, player, null)
	_check(ctx, wet.road.get_shader_parameter("lamp_positions") == initial, "same lamps on lap two")
	_check(ctx, wet.road.get_shader_parameter("braking") and left + Vector3.RIGHT == wet.road.get_shader_parameter("tail_left"), "braking and movement update independently of the lamp row")
	wet.update(300.0, player, null)
	_check(ctx, wet.road.get_shader_parameter("lamp_positions") != initial, "moving along the road replaces distant lamps")
	race.call("set_quality_low", true)
	wet.update(300.0, player, null)
	for coat in player._coats:
		_check(ctx, coat.get_shader_parameter("street") == Vector2.ZERO, "low quality bypasses storefront samples")
	_check(ctx, wet.active == 2 and not wet.road.get_shader_parameter("rain_detail"), "low quality keeps just two reflections")
	race.call("set_quality_low", false)
	wet.update(300.0, player, null)
	for coat in player._coats:
		_check(ctx, coat.get_shader_parameter("street") == wet.road.get_shader_parameter("street"), "restore the correct street scale")
	_check(ctx, wet.active == WetLighting.LIMIT and wet.road.get_shader_parameter("rain_detail"), "restores quality without moving")
	race.queue_free()
	await process_frame


func _t_shelter(ctx: Dictionary) -> void:
	var race := _rain_scene("TRK-13")
	_check_grove_lights(ctx, race)
	var player: ArcadeCar = race.get("car")
	var path: TrackPath = race.get("track_path")
	var rain: CPUParticles3D = race.get("_rain")
	var fx: CarFx = race.get("car_fx")
	var road := race.get_node("Track/Road") as MeshInstance3D
	var mask: PackedVector2Array = road.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	for backwards in [false, true]:
		var def := TrackCatalog.get_def("TRK-08")
		var route := TrackCatalog.build_path(def, backwards)
		if backwards:
			def = TrackCatalog.reversed_def(def, route.length)
		for span: Array in def["tunnels"]:
			var portal := route.index_at(span[0])
			_check(ctx, TrackBuilder.tunnel_metres(route, def, portal + 6) == 12.0, "fitting pattern restarts at each entrance in either direction")
			_check(ctx, TrackBuilder.tunnel_metres(route, def, portal - 1) == 0.0, "no fitting before the portal")
	for s: float in [550.0, 650.0, 760.0]:
		player.reset_to_spawn(TrackBuilder.spawn_transform(path, s))
		race.set("_progress_index", path.index_at(s))
		race.call("_update_run", 1.0 / 60.0)
		var outside := s != 650.0
		_check(ctx, (mask[path.index_at(s) * 2].x < 0.5) == outside, "road water mask at %d m" % s)
		if not outside:
			var i := path.index_at(s)
			var metres := (i - path.index_at(585.0)) * TrackPath.DS
			_check(ctx, is_equal_approx(mask[i * 2].y, metres), "ceiling lights start at the actual portal")
			for coat in player._coats:
				var c := path.positions[i]
				_check(ctx, coat.get_shader_parameter("road_anchor") == Vector4(c.x, c.y, c.z, metres), "car and asphalt see the same tunnel bay")
		_check(ctx, rain.visible == outside and rain.emitting == outside and fx.spray_enabled == outside, "rain and spray at %d m" % s)
		race.call("set_fx", false)
		_check(ctx, not rain.visible and not fx.spray_enabled, "effects off at %d m" % s)
		race.call("set_fx", true)
		_check(ctx, rain.visible == outside and fx.spray_enabled == outside, "effects restored respect cover at %d m" % s)
	race.queue_free()
	await process_frame


func _t_spray(ctx: Dictionary) -> void:
	var scene := _rain_scene("TRK-13", 4)
	var wake := scene.get("_wake") as TrafficWake
	var traffic := scene.get("traffic") as Traffic
	_check(ctx, wake != null and traffic != null, "rain traffic has one pair of wakes")
	if wake == null or traffic == null:
		scene.queue_free()
		await process_frame
		return
	var driver := scene.get("car") as ArcadeCar
	var path := traffic.path
	var race := scene.get("director") as RaceDirector
	race.phase = RaceDirector.Phase.RUNNING
	var first: Dictionary = traffic.cars.front()
	for item: Dictionary in traffic.cars:
		item.node.hide()
	var body := first.node as TrafficBody
	body.show()
	driver.reset_to_spawn(TrackBuilder.spawn_transform(path, 552.0))
	scene.set("_progress_index", path.index_at(552.0))
	first.s = 562.0
	first.v = 14.0
	body.global_transform = traffic._xf(first.s, first.lat)
	scene.call("_update_proximity", 0.016)
	_check(ctx, wake.visible and wake.strength > 0.9 and wake.glow > 0.7, "spray and light travel with the near visible car")
	var idle := wake.glow
	var axle: Vector4 = wake.mist.get_shader_parameter("axle")
	_check(ctx, axle.x > 0.55 and axle.x < 1.05 and axle.y > 3.0 and axle.y < 6.0, "trails start on the rear axle")
	var left: Vector4 = wake.road.get_shader_parameter("traffic_left")
	var right: Vector3 = wake.road.get_shader_parameter("traffic_right")
	var across := Vector3(left.x, left.y, left.z).distance_to(right)
	_check(ctx, absf(across - float(first.width) * 0.7) < 0.005, "reflection separation follows car width")
	body.present(0.1, 14.0, true, true, false, null, first.s, first.lat)
	scene.call("_update_proximity", 0.016)
	_check(ctx, wake.glow > idle * 2.0, "braking feeds the asphalt without adding lights")
	first.v = 1.0
	scene.call("_update_proximity", 0.016)
	_check(ctx, not wake.visible and wake.glow > 0, "stopped car keeps tail lights but no spray")
	first.v = 14.0
	body.hide()
	scene.call("_update_proximity", 0.016)
	_check(ctx, not wake.visible and wake.glow == 0, "hidden car leaves neither effect")
	body.show()
	first.s = 593.0
	scene.call("_update_proximity", 0.016)
	_check(ctx, not wake.visible and wake.glow == 0, "the front car has already entered the tunnel")
	first.s = 562.0
	scene.call("_update_proximity", 0.016)
	scene.call("set_fx", false)
	_check(ctx, not wake.visible and wake.glow == 0.0, "immediate cleanup at low quality")
	scene.call("set_fx", true)
	scene.call("_update_proximity", 0.016)
	_check(ctx, wake.visible, "restored without restarting the race")
	scene.call("_update_precipitation", true)
	scene.call("_update_proximity", 0.016)
	_check(ctx, not wake.visible and wake.glow == 0, "no wake from inside tunnel")
	scene.call("_update_precipitation", false)
	scene.call("_update_proximity", 0.016)
	scene.call("restart_run")
	_check(ctx, not wake.visible and wake.glow == 0 and wake.road.get_shader_parameter("traffic_left") == Vector4.ZERO, "restart clears road and plume")
	scene.queue_free()
	await process_frame


func _t_warmup(ctx: Dictionary) -> void:
	var race := _rain_scene("TRK-07")
	var fx: CarFx = race.get("car_fx")
	var marks := fx.get_node("SkidMarks") as MeshInstance3D
	var hidden := OmniLight3D.new()
	hidden.hide()
	race.add_child(hidden)
	var lights := race.find_children("*", "Light3D", true, false)
	var visible_before := lights.map(func(light: Light3D) -> bool: return light.visible)
	paused = true
	fx.prime_skid_material()
	_check(ctx, marks.mesh.get_surface_count() == 1, "skid material drawn before first brake")
	var variants := {}
	var observe := func() -> void:
		var mask := 0
		for light: Light3D in race.find_children("*", "Light3D", true, false):
			if light.is_visible_in_tree():
				if light is SpotLight3D:
					mask |= 1
				if light is OmniLight3D:
					mask |= 2
		variants[mask] = true
	process_frame.connect(observe)
	await race.call("_warm_lights", Vector3.ZERO, 1000.0)
	process_frame.disconnect(observe)
	_check(ctx, variants.size() == 4, "prime spot, point, both and neither before the start")
	fx.clear_marks()
	_check(ctx, marks.mesh.get_surface_count() == 0, "temporary triangle gone before countdown")
	_check(ctx, race.find_children("*", "Light3D", true, false) == lights, "only original lights remain")
	_check(ctx, lights.map(func(light: Light3D) -> bool: return light.visible) == visible_before, "preserve individual light visibility")
	_check(ctx, paused and (race.get("director") as RaceDirector).time_ms() == 0, "lighting does not advance the clock")
	paused = false
	race.queue_free()
	await process_frame
