extends SceneTree
## T2 race flow (AC-008 / AC-009) through the real scene and the real input path (main._on_frame):
## countdown lock -> GO -> sectors -> on-road recovery with penalty -> finish -> results -> record -> retry.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_race_flow.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _run() -> void:
	SaveService.wipe()
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var feed := func(f: VehicleInputFrame) -> void: main.call("_on_frame", f)

	# 1. countdown: full throttle must not move the car, timer stays at zero
	var p0 := car.global_position
	for i in 150:
		feed.call(VehicleInputFrame.make(0, 1, 0))
		await physics_frame
		await process_frame
	_check(dir.phase == RaceDirector.Phase.COUNTDOWN, "still counting down after 2.5 s")
	_check(car.global_position.distance_to(p0) < 0.3, "car held during the countdown (moved %.2f m)" % car.global_position.distance_to(p0))
	_check(dir.time_ms() == 0, "timer at zero during the countdown")
	_check(hud.countdown >= 1, "HUD shows the countdown")

	# 2. drive with the autopilot; recover once mid-run
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	var t := 0.0
	var recovered := false
	var s_before := 0.0
	var off_after := 0.0
	while t < 200.0 and dir.phase != RaceDirector.Phase.FINISHED:
		var f := driver.drive(car)
		if not recovered and dir.phase == RaceDirector.Phase.RUNNING and driver.progress() > 400.0:
			s_before = driver.progress()
			f.reset = true
			recovered = true
		feed.call(f)
		await physics_frame
		await process_frame
		if recovered and off_after == 0.0:
			var i := path.nearest_index(car.global_position)
			off_after = absf(path.distance_at(i) - s_before) + 0.001
			_check(off_after < 15.0, "recovery keeps the car where it was on the track (moved %.1f m along)" % off_after)
			_check(car.state.speed() < 1.0, "recovery stops the car")
			_check(absf((car.global_position - path.positions[i]).dot(path.right(i))) < 0.5, "recovery puts the car on the centreline")
			driver.index = i
		t += 1.0 / 60.0
	_check(dir.phase == RaceDirector.Phase.FINISHED, "race finished (phase %s)" % RaceDirector.Phase.keys()[dir.phase])
	_check(dir.splits_ms.size() == 2, "both sector splits recorded")
	_check(dir.penalty_ms == RaceDirector.RESET_PENALTY_MS, "one reset penalty applied")
	_check(dir.valid, "run from the start line is valid")
	notes.append("finish: time %s + penalty %d ms = %s; sim time %.1f s incl. 3 s countdown" % [SaveService.format_ms(dir.time_ms()), dir.penalty_ms, SaveService.format_ms(dir.final_ms()), t + 2.5])
	_check(absf(dir.time_ms() / 1000.0 - (t - 0.5)) < 1.0, "race time = driving time, countdown excluded")

	# 3. results + record
	await process_frame
	_check(hud.results_panel.visible and not hud.results.is_empty(), "results panel shown")
	_check(hud.results.get("final_ms", 0) == dir.final_ms(), "results show the final time")
	_check(hud.results.get("new_record", false), "first valid run is a new record")
	_check(SaveService.best_ms("TRK-02", "gt") == dir.final_ms(), "best time saved")
	var stop_p := car.global_position
	for i in 240:
		feed.call(VehicleInputFrame.make(0, 1, 0))
		await physics_frame
	_check(car.state.speed() < 1.0, "car is held (braked) after the finish despite throttle")

	# 4. retry: back at the start, countdown again, clock cleared, record kept
	hud.retry_button.pressed.emit()
	await physics_frame
	await process_frame
	_check(dir.phase == RaceDirector.Phase.COUNTDOWN and dir.time_ms() == 0 and dir.penalty_ms == 0, "retry restarts the countdown with a clean clock")
	_check(car.global_position.distance_to(p0) < 1.0, "retry puts the car back on the start line")
	_check(not hud.results_panel.visible, "results hidden after retry")
	_check(SaveService.best_ms("TRK-02", "gt") > 0, "record survives a retry")
	SaveService.wipe()

	var ok := fails.is_empty()
	print("%s  race_flow_trk02" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-RACE SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
