extends SceneTree
## T2 drift attack through the real scene: no ghost or rival, a tidy lap finishes with its points as
## the result and saves no lap time; a parked car runs out of time and the points banked so far
## still count, with the medal and the best score saved under the mode's own key.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_drift.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _run() -> void:
	SaveService.wipe()
	GameConfig.track_id = "TRK-01"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.set_mode_index(8)
	GameConfig.query_applied = true
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	_check(hud.line_button.visible and main.get("_line_road") != null, "drift attack offers the shared racing line")
	var score: DriftScore = main.get("drift_score")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var pace := Medals.pace_ms("TRK-01")
	var limit := DriftRules.limit_s(pace)
	_check(bool(main.get("drift_run")) and main.get("rival") == null and main.get("traffic") == null and main.get("ghost_play") == null and main.get("stage") == null, "drift attack: alone on the course, no ghost")
	_check(pace > 0 and hud.title_text.contains(Loc.t("DRIFT ATTACK")), "course has a pace lap; the mode is named in the title")

	# 1. a tidy lap: reaches the flag inside the limit, points (few) are the result, no lap record
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 7.0
	var t := 0.0
	var seen_left := INF
	while t < limit + 30.0 and dir.phase != RaceDirector.Phase.FINISHED:
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if dir.phase == RaceDirector.Phase.RUNNING and not is_nan(hud.drift_left_s):
			seen_left = minf(seen_left, hud.drift_left_s)
	await process_frame
	var res: Dictionary = hud.results.get("drift_run", {})
	_check(dir.phase == RaceDirector.Phase.FINISHED and not res.is_empty() and not bool(res.get("timed_out", true)), "a tidy lap reaches the flag inside the limit (%.0f s of %.0f s)" % [dir.elapsed, limit])
	_check(seen_left < limit and seen_left > 5.0 and hud.drift_goal == DriftRules.goal(score.total, pace), "HUD shows the time left and the next target (least %.1f s, goal %d)" % [seen_left, hud.drift_goal])
	_check(int(res.get("points", -1)) == score.total and int(res.get("medal", -1)) == DriftRules.rank_for(score.total, pace), "result: the points and their medal (%s)" % str(res))
	_check(SaveService.best_ms("TRK-01", "gt") == 0 and SaveService.best_ms("TRK-01-DRF", "gt") == 0, "no lap time is recorded in this mode")
	notes.append("tidy autopilot lap: %.1f s of %.0f s limit, %d pts (targets %d / %d / %d)" % [dir.elapsed, limit, score.total,
		DriftRules.target(1, pace), DriftRules.target(2, pace), DriftRules.target(3, pace)])
	hud.queue_redraw()
	await process_frame

	# 2. retry, park with a gold score already banked: time runs out, the score still counts
	main.call("restart_run")
	await physics_frame
	await process_frame
	_check(hud.results.is_empty() and score.total == 0 and dir.phase == RaceDirector.Phase.COUNTDOWN, "retry clears the score and the result")
	var gold := DriftRules.target(Medals.Rank.GOLD, pace)
	t = 0.0
	while t < limit + 20.0 and dir.phase != RaceDirector.Phase.FINISHED:
		main.call("_on_frame", VehicleInputFrame.make(0, 0, 0))
		if dir.phase == RaceDirector.Phase.RUNNING and score.total == 0:
			score.total = gold + 40
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
	await process_frame
	res = hud.results.get("drift_run", {})
	_check(dir.phase == RaceDirector.Phase.FINISHED and absf(dir.elapsed - limit) < 0.2 and bool(res.get("timed_out", false)), "parked: the run ends when the limit is up (%.1f s)" % dir.elapsed)
	_check(int(main.get("_drift_rank")) == Medals.Rank.GOLD and String(main.get("_split_text")) == Loc.t("%s REACHED") % Loc.t("GOLD"), "reaching a medal is announced while driving")
	_check(int(res.get("points", 0)) == gold + 40 and int(res.get("medal", 0)) == Medals.Rank.GOLD and bool(res.get("new_best", false)), "the banked points still count: gold, new best (%s)" % str(res))
	_check(SaveService.best_drift("TRK-01-DRF", "gt") == gold + 40 and SaveService.best_drift("TRK-01", "gt") == 0 and SaveService.best_ms("TRK-01", "gt") == 0, "best score saved under the mode's own key only")
	hud.queue_redraw()
	await process_frame
	SaveService.wipe()
	GameConfig.set_mode_index(0)
	var ok := fails.is_empty()
	print("%s  drift_attack" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-DRIFT SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
