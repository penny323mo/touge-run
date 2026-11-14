extends SceneTree
## T2 chase battle through the real scene: rival starts down the road, a parked player loses it
## (run ends, nothing recorded), retry, then a quick lap reels it in and wins.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_chase.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _run() -> void:
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.set_mode_index(5)
	GameConfig.query_applied = true
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var rival: ArcadeCar = main.get("rival")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	var chase: Chase = main.get("chase")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var feed := func(f: VehicleInputFrame) -> void: main.call("_on_frame", f)
	_check(rival != null and chase != null, "chase mode adds a rival and the chase rules")
	if rival == null or chase == null:
		_finish(main)
		return

	# 1. grid: rival straight ahead by the head start, holding through the countdown
	var gap0 := float(main.call("rival_gap_m"))
	_check(absf(gap0 - Chase.HEAD_M) < 3.0, "rival starts %.0f m down the road (%.1f m)" % [Chase.HEAD_M, gap0])
	_check(absf((rival.global_position - car.global_position).dot(car.global_transform.basis.x)) < 1.5, "both cars start in the middle of the road")
	var r0 := rival.global_position
	for i in 150:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
	_check(dir.phase == RaceDirector.Phase.COUNTDOWN and rival.global_position.distance_to(r0) < 0.3, "rival holds during the countdown")

	# 2. player parked: the rival gets away and the battle ends
	var t := 0.0
	var warned := false
	while t < 40.0 and dir.phase != RaceDirector.Phase.FINISHED:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if not is_nan(hud.chase_gap_m) and Chase.danger(hud.chase_gap_m) > 0.0:
			warned = true
	_check(dir.phase == RaceDirector.Phase.FINISHED and chase.escaped, "a parked player loses the rival and the run ends (%.1f s)" % t)
	_check(warned, "the HUD warned before the rival got away")
	await process_frame
	var vs: Dictionary = hud.results.get("versus", {})
	_check(not vs.is_empty() and not bool(vs.get("win", true)) and bool(vs.get("escaped", false)), "result card: lost, rival got away (%s)" % str(vs))
	_check(not bool(hud.results.get("valid", true)) and SaveService.best_ms("TRK-02", "gt") == 0, "an abandoned battle records no time")
	notes.append("parked player: rival got away after %.1f s" % t)
	hud.queue_redraw()
	await process_frame

	# 3. retry: clean slate, then a quick lap catches and beats it
	main.call("restart_run")
	await physics_frame
	await process_frame
	_check(rival.global_position.distance_to(r0) < 1.0 and not chase.escaped and chase.tail_s == 0.0 and dir.valid, "retry: rival back down the road, chase reset, run valid again")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 7.5
	t = 0.0
	var pass_t := -1.0
	while t < 200.0 and dir.phase != RaceDirector.Phase.FINISHED:
		# go round on the side the rival is not on
		var gap := float(main.call("rival_gap_m"))
		var rlat := (rival.global_position - path.positions[path.nearest_index(rival.global_position)]).dot(path.right(path.nearest_index(rival.global_position)))
		var want := (-1.6 if rlat >= 0.0 else 1.6) if absf(gap) < 25.0 else 0.0
		driver.lane = move_toward(driver.lane, want, 3.0 / 60.0)
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if pass_t < 0.0 and chase.passes > 0:
			pass_t = dir.elapsed
	_check(dir.phase == RaceDirector.Phase.FINISHED and not chase.escaped, "the chasing player reaches the flag")
	await process_frame
	vs = hud.results.get("versus", {})
	_check(chase.passes >= 1 and chase.tail_s > 0.3, "the player closed up and went past (passes %d, tail %.1f s)" % [chase.passes, chase.tail_s])
	_check(not vs.is_empty() and bool(vs.get("win", false)) and bool(vs.get("chase", false)), "result card: chase won (%s)" % str(vs))
	_check(bool(hud.results.get("valid", false)) and SaveService.best_ms("TRK-02", "gt") > 0, "a completed chase keeps its time")
	_check(car.telemetry.wall_hits <= 2, "the passing move does not end in the rail (%d hits)" % car.telemetry.wall_hits)
	notes.append("autopilot (pace-car budget 7.5): passed at %.1f s, tail %.1f s, finished %.2f s, margin %.2f s" % [pass_t, chase.tail_s, dir.elapsed, float(vs.get("gap_s", 0.0))])
	hud.queue_redraw()
	await process_frame
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")
	GameConfig.set_mode_index(0)
	_finish(main)


func _finish(main: Node) -> void:
	var ok := fails.is_empty()
	print("%s  chase_trk02" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-CHASE SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
