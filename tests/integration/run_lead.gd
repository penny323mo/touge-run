extends SceneTree
## T2 lead battle through the real scene: the rival starts right behind the player; a parked player
## is passed and loses; a pace-car lap keeps it behind and wins.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_lead.gd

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
	GameConfig.set_mode_index(6)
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
	_check(rival != null and chase != null and chase.lead, "lead mode adds a rival and the lead rules")
	if rival == null or chase == null:
		_finish(main)
		return
	var gap0 := float(main.call("rival_gap_m"))
	_check(absf(gap0 + Chase.LEAD_HEAD_M) < 3.0, "rival starts %.0f m behind (%.1f m)" % [Chase.LEAD_HEAD_M, gap0])
	_check(dir.valid, "the player starts from the usual line: the time counts")

	# 1. parked player: the rival goes round and wins; the run is not cut short
	var t := 0.0
	while t < 12.0:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
	_check(chase.passes == 1 and float(main.call("rival_gap_m")) > 10.0, "a parked player is passed (passes %d, gap %.0f m)" % [chase.passes, float(main.call("rival_gap_m"))])
	_check(dir.phase == RaceDirector.Phase.RUNNING and rival.telemetry.wall_hits == 0, "the race goes on, and the rival got by without hitting the rail (%d hits)" % rival.telemetry.wall_hits)
	_check(hud.chase_lead and not is_nan(hud.chase_gap_m), "HUD shows the lead battle gap")
	hud.queue_redraw()
	await process_frame

	# 2. retry, pace-car lap: stays in front and wins
	main.call("restart_run")
	await physics_frame
	await process_frame
	_check(chase.passes == 0 and absf(float(main.call("rival_gap_m")) + Chase.LEAD_HEAD_M) < 3.0, "retry: rival back behind, chase reset")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 8.0          # a little quicker than the pace car (7.5 wins by only 0.3 s)
	t = 0.0
	while t < 200.0 and dir.phase != RaceDirector.Phase.FINISHED:
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
	_check(dir.phase == RaceDirector.Phase.FINISHED, "the leading player reaches the flag")
	await process_frame
	var vs: Dictionary = hud.results.get("versus", {})
	_check(not vs.is_empty() and bool(vs.get("win", false)) and bool(vs.get("lead", false)), "result card: lead battle won (%s)" % str(vs))
	_check(bool(hud.results.get("valid", false)) and SaveService.best_ms("TRK-02", "gt") > 0, "the time is recorded")
	notes.append("quick lap (budget 8.0; pace-car 7.5 won by 0.34 s with the rival on the tail 60 s): finished %.2f s, margin %.2f s, rival on the tail %.1f s, passed %d times" % [dir.elapsed, float(vs.get("gap_s", 0.0)), chase.tail_s, chase.passes])
	hud.queue_redraw()
	await process_frame
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")
	GameConfig.set_mode_index(0)
	_finish(main)


func _finish(main: Node) -> void:
	var ok := fails.is_empty()
	print("%s  lead_trk02" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-LEAD SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
