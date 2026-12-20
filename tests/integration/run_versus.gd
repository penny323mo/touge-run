extends SceneTree
## T2 versus mode through the real scene: grid, countdown hold, rival laps the course cleanly and
## stops after the flag, HUD gap, retry, soft car-to-car contact, win / lose result card.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_versus.gd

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
	GameConfig.versus = 2
	GameConfig.query_applied = true
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var rival: ArcadeCar = main.get("rival")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var feed := func(f: VehicleInputFrame) -> void: main.call("_on_frame", f)
	_check(rival != null, "versus mode adds a rival car")
	if rival == null:
		_finish(main)
		return
	var rdef: Dictionary = main.get("rival_def")
	_check(rdef["id"] != "gt", "the rival drives a different car (%s)" % rdef["id"])
	_check(main.get("ghost_play") == null, "no ghost in a versus race")
	var snd := main.get_node_or_null("RivalSound") as RivalSound
	_check(snd != null and snd.rival == rival and snd.listener == car, "the rival has an engine note heard from the player's car")
	var lit: bool = (main.get("theme") as Dictionary).get("headlight", false)
	_check((rival.visual_root.get_node_or_null("RivalHeadlight") != null) == lit, "rival runs headlights exactly when the course is a night one (%s)" % str(lit))

	# 1. grid + countdown
	var side := (rival.global_position - car.global_position).dot(car.global_transform.basis.x)
	_check(absf(side - 2.0 * Rival.GRID_LATERAL) < 0.3, "side by side on the grid, rival on the right (%.2f m)" % side)
	var r0 := rival.global_position
	for i in 150:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
	_check(dir.phase == RaceDirector.Phase.COUNTDOWN and rival.global_position.distance_to(r0) < 0.3, "rival holds during the countdown")

	# 2. player parked: the rival runs the whole course by itself
	var t := 0.0
	_check(hud.nearby.snapshot().is_empty(), "countdown has no driving arrows")
	var door := false
	var seen_behind := false
	while t < 150.0 and float(main.get("rival_finish_s")) < 0.0:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if not door and hud.nearby.at(1) != Vector2.ZERO:
			door = true
			_check(dir.phase == RaceDirector.Phase.RUNNING, "right arrow only from GO")
			main.call("set_paused", true)
			await process_frame
			await process_frame
			_check(hud.nearby.snapshot().is_empty(), "no proximity on pause")
			main.call("set_paused", false)
			await process_frame
			await process_frame
			_check(hud.nearby.at(1) != Vector2.ZERO, "right arrow resumes with the race")
		if not is_nan(hud.ghost_gap_s) and hud.ghost_gap_s < -1.0:
			seen_behind = true
	var rf := float(main.get("rival_finish_s"))
	_check(door and hud.nearby.snapshot().is_empty(), "right arrow clears once the rival is gone")
	_check(rf > 30.0, "rival reaches the flag (%.1f s)" % rf)
	_check(seen_behind and hud.versus, "HUD shows the player behind while the rival pulls away")
	_check(rival.telemetry.wall_hits == 0, "rival's solo lap touches no rail (%d hits)" % rival.telemetry.wall_hits)
	notes.append("NORMAL rival, unopposed lap on TRK-02: %.2f s (gold target %.2f s)" % [rf, Medals.pace_ms("TRK-02") / 1000.0])
	for i in 300:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
	_check(hud.rival_done, "HUD notes that the rival has finished")
	_check(rival.state.speed() < 1.0 and rival.telemetry.wall_hits == 0, "rival pulls up after the flag without hitting the end of the road (%.1f m/s, %d hits)" % [rival.state.speed(), rival.telemetry.wall_hits])
	_check(dir.phase == RaceDirector.Phase.RUNNING, "the player's race goes on after the rival finishes")

	# The same gate is usable after the AI has crossed the line. It must
	# not replace the live gap or put a large split across the driving line.
	main.call("_on_checkpoint", 1, 58721)
	await physics_frame
	await process_frame
	_check(hud.live_sector == 2 and hud.split_text == SaveService.format_ms(58721), "a duel uses the compact CP2 cumulative time")
	_check(hud.split_delta_ms == Hud.NO_DELTA, "a non-record duel has no invented comparison")

	# 3. retry puts both cars back; easy rival this time
	GameConfig.versus = 1
	main.call("restart_run")
	await physics_frame
	await process_frame
	_check(hud.nearby.snapshot().is_empty(), "no stale arrow after restart")
	_check(rival.global_position.distance_to(r0) < 1.0 and float(main.get("rival_finish_s")) < 0.0, "retry: rival back on the grid, result cleared")

	# 4. soft contact: overlapped cars are pushed apart, neither stops dead
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 9.0
	t = 0.0
	var min_side := 99.0
	var bumped := false
	while t < 200.0 and dir.phase != RaceDirector.Phase.FINISHED:
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if not bumped and dir.phase == RaceDirector.Phase.RUNNING and dir.elapsed > 4.0:
			bumped = true
			# drop the player half a car width from the rival, level with it
			var xf := rival.global_transform
			xf.origin -= xf.basis.x * 0.9
			var v_before := rival.state.speed()
			car.reset_to_spawn(xf)
			car.nudge(-xf.basis.z * v_before)
			for i in 45:
				feed.call(driver.drive(car))
				await physics_frame
				await process_frame
			var d := rival.global_position - car.global_position
			min_side = absf(d.dot(rival.global_transform.basis.x))
			_check(min_side > 1.5 or absf(d.dot(rival.global_transform.basis.z)) > 4.0, "overlapping cars are pushed apart (%.2f m side by side after 0.75 s)" % min_side)
			_check(rival.state.speed() > v_before * 0.6 and car.state.speed() > v_before * 0.6, "contact does not stop either car (%.0f / %.0f m/s from %.0f)" % [car.state.speed(), rival.state.speed(), v_before])
			driver.index = path.nearest_index(car.global_position)
	_check(dir.phase == RaceDirector.Phase.FINISHED, "player finishes the race")
	await process_frame
	_check(hud.nearby.snapshot().is_empty(), "proximity hidden at flag")
	var vs: Dictionary = hud.results.get("versus", {})
	_check(not vs.is_empty(), "result card carries the versus outcome")
	if not vs.is_empty():
		_check(bool(vs["win"]) and bool(vs.get("ahead", false)) and not vs.get("pending", false), "first across the line, race clock past the player's time: WIN while the rival is still racing (%s)" % str(vs))
		var w := 0.0
		while float(main.get("rival_finish_s")) < 0.0 and w < 60.0:
			feed.call(VehicleInputFrame.make(0, 0, 0))
			await physics_frame
			await process_frame
			w += 1.0 / 60.0
		vs = hud.results.get("versus", {})
		_check(bool(vs["win"]) and float(vs["gap_s"]) > 0.0 and not vs.get("ahead", false), "a quick lap beats the EASY rival, by its real time once it finishes (%s)" % str(vs))
		var rf_s := float(main.get("rival_finish_s"))
		_check(absf(rf_s - (dir.elapsed + float(main.get("_after_flag_s")))) < 0.2 and rf_s > dir.elapsed, "the rival's time runs on past the player's flag (%.2f s, player %.2f s)" % [rf_s, dir.elapsed])
		# reset penalties (review 2026-11-18, B139): 62.000 with penalties vs the rival's 61.700 is a loss,
		# and before the rival is in, a penalised time still running out is not a win yet
		var keep_res: Dictionary = hud.results.duplicate(true)
		hud.results["final_ms"] = int(rf_s * 1000.0) + 300
		hud.results["versus"] = {"win": false, "gap_s": 0.0, "rival": rdef["name"], "level": 1}
		main.call("_vs_result")
		var pv: Dictionary = hud.results["versus"]
		_check(not pv["win"] and absf(float(pv["gap_s"]) - 0.3) < 0.002, "penalised 0.3 s slower than the rival: LOSE by 0.30 (%s)" % str(pv))
		main.set("rival_finish_s", -1.0)
		hud.results["final_ms"] = int((dir.elapsed + float(main.get("_after_flag_s"))) * 1000.0) + 3000
		hud.results["versus"] = {"win": false, "gap_s": 0.0, "rival": rdef["name"], "level": 1}
		main.call("_vs_result")
		_check(bool(hud.results["versus"].get("pending", false)), "penalised time not yet run out, rival not in: waiting (%s)" % str(hud.results["versus"]))
		main.set("rival_finish_s", rf_s)
		hud.results = keep_res
		vs = keep_res["versus"]
		_check(String(vs["rival"]) == String(rdef["name"]) and int(vs["level"]) == 1, "result names the rival and the level")
		notes.append("player (autopilot, budget 9.0) vs EASY: %s by %.2f s" % ["won" if vs["win"] else "lost", float(vs["gap_s"])])
	hud.queue_redraw()
	await process_frame            # the win / lose card draws without script errors

	# Replay the same race twice. Legacy times include penalties, so they
	# cannot be used to infer S3 when no driving duration was saved.
	var pb := SaveService.best_ms("TRK-02", "gt")
	var gates := SaveService.best_splits("TRK-02", "gt")
	var driven := SaveService.best_elapsed("TRK-02", "gt")
	_check(gates.size() == 2 and pb >= driven and driven > 0, "duel saved a complete lap")
	_check(Hud.race_report(hud.results).delta.is_empty(), "first duel has no fabricated comparison")
	if gates.size() == 2 and driven > 0:
		for legacy: bool in [true, false]:
			_check(SaveService.set_best_splits("TRK-02", "gt", gates, 0 if legacy else driven), "prepare prior split format")
			main.call("restart_run")
			await physics_frame
			driver.index = path.nearest_index(car.global_position)
			driver.lat_accel_budget = 7.2
			t = 0.0
			while t < 200.0 and dir.phase != RaceDirector.Phase.FINISHED:
				feed.call(driver.drive(car))
				await physics_frame
				t += 1.0 / 60.0
			await process_frame
			_check(dir.phase == RaceDirector.Phase.FINISHED and dir.valid, "duel retry completes")
			_check(hud.results.has("versus") and not hud.result_action.visible, "keep the duel result without solo practice")
			var card := Hud.race_report(hud.results)
			_check(card.times.size() == 3, "all three duel times remain visible")
			if legacy:
				_check(card.delta.is_empty(), "no fabricated delta for legacy record without elapsed time")
				_check(SaveService.best_ms("TRK-02", "gt") == pb, "prior duel remains the reference")
			else:
				var prior := [gates[0], gates[1] - gates[0], driven - gates[1]]
				_check(card.delta.size() == 3, "compare the complete duel with the player's previous race")
				if card.delta.size() == 3:
					for i in 3:
						_check(card.delta[i] == card.times[i] - prior[i], "S%d uses the player's personal time rather than the rival" % (i + 1))
			notes.append("duel retry legacy=%s, sector deltas %s ms" % [legacy, str(card.delta)])
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")
	GameConfig.versus = 0
	_finish(main)


func _finish(main: Node) -> void:
	var ok := fails.is_empty()
	print("%s  versus_trk02" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-VERSUS SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
