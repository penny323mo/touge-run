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
	await _case("hill_up_and_down_stays_on_road", _t_hill)
	await _case("drift_in_engine_physics", _t_drift)
	await _case("wheels_are_straight_and_do_not_wobble", _t_wheels)
	await _case("pause_and_interrupt_release_input", _t_pause)
	await _case("controls_panel_options", _t_controls)
	await _case("chase_camera_preview_and_storage", _t_camera)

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
	_check(ctx, ControlPrefs.steer_level == 5 and ControlPrefs.brake_level == 10 and is_equal_approx(car.spec.assist_strength, base), "steering at 5 matches former weak; brake stays at 10")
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
