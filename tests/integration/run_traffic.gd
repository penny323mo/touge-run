extends SceneTree
## T2 traffic mode through the real scene: cars are placed, keep to their lanes and move; passing
## them counts, touching one is a soft shove (no dead stop) and is counted; the run finishes and its
## time goes to the traffic records only.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_traffic.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _run() -> void:
	await process_frame
	SaveService.wipe()
	ControlPrefs.load_saved(true)
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.set_mode_index(4)
	GameConfig.query_applied = true
	ControlPrefs.load_saved()
	ControlPrefs.steer_level = ControlPrefs.WEAK_LEVEL          # the lane-changing test driver is tuned without road following
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	var traffic: Traffic = main.get("traffic")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	_check(traffic != null and traffic.total() >= 5, "traffic mode puts cars on the course")
	_check(main.get("rival") == null and main.get("ghost_play") == null, "no rival and no ghost in traffic mode")
	if traffic == null:
		_finish(main)
		return
	var first: Dictionary = traffic.cars[0]
	var s_start := float(first["s"])
	for i in 60:
		main.call("_on_frame", VehicleInputFrame.new())
		await physics_frame
	_check(is_equal_approx(float(first["s"]), s_start), "traffic waits during the countdown")

	# 1. a driver who changes lane for every car ahead: all clean passes, no contact
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 9.0
	var t := 0.0
	var worst_lane := 0.0
	while t < 240.0 and dir.phase != RaceDirector.Phase.FINISHED:
		var me := path.distance_at(driver.index)
		var want := 0.0
		for c: Dictionary in traffic.cars:
			var gap := float(c["s"]) - me
			if gap > -8.0 and gap < 70.0:
				want = -signf(float(c["lat"])) * (2.7 if absf(float(c["lat"])) < 1.0 else 1.0)      # right round a centre-line hog
				break
		driver.lane = move_toward(driver.lane, want, 4.0 / 60.0)
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		t += 1.0 / 60.0
		for c: Dictionary in traffic.cars:
			var node := c["node"] as Node3D
			var i := path.nearest_index(node.global_position)
			var lat := (node.global_position - path.positions[i]).dot(path.right(i))
			worst_lane = maxf(worst_lane, absf(lat - float(c["lat"])))
	_check(dir.phase == RaceDirector.Phase.FINISHED, "the run finishes through traffic")
	_check(float(first["s"]) > s_start + 200.0, "traffic drives down the road (first car moved %.0f m)" % (float(first["s"]) - s_start))
	_check(worst_lane < 0.6, "traffic keeps to its lane (worst %.2f m off)" % worst_lane)
	_check(traffic.overtakes >= traffic.total() - 1 and traffic.hits <= 1, "changing lane gets past the traffic cleanly (%d of %d, %d contacts)" % [traffic.overtakes, traffic.total(), traffic.hits])
	_check(car.telemetry.resets == 0, "no reset needed")
	await process_frame
	var tr: Dictionary = hud.results.get("traffic", {})
	_check(not tr.is_empty() and int(tr["total"]) == traffic.total() and int(tr["overtakes"]) == traffic.overtakes, "result card carries the traffic tally")
	_check(SaveService.best_ms("TRK-02-TRF", "gt") > 0 and SaveService.best_ms("TRK-02", "gt") == 0, "the time goes to the traffic records, not the time-attack ones")
	notes.append("TRK-02 traffic, lane-changing driver: %d cars, %d clean passes, %d contacts, %.1f s" % [traffic.total(), traffic.overtakes, traffic.hits, dir.final_ms() / 1000.0])
	hud.queue_redraw()
	await process_frame

	# 2. retry, then drive straight into the back of the first car
	main.call("restart_run")
	await physics_frame
	_check(main.get("ghost_play") == null and main.get("ghost_node") == null and GhostRun.load_run("TRK-02-TRF", "gt") == null, "personal traffic best never creates a replay on retry")
	_check(traffic.overtakes == 0 and traffic.hits == 0 and is_equal_approx(float(first["s"]), s_start), "retry puts the traffic back")
	driver.index = path.nearest_index(car.global_position)
	driver.lane = float(first["lat"])
	t = 0.0
	var v_hit := 0.0
	while t < 40.0 and traffic.hits == 0:
		main.call("_on_frame", driver.drive(car))
		v_hit = car.state.speed()
		await physics_frame
		t += 1.0 / 60.0
	_check(traffic.hits == 1, "driving into the back of a car is counted (after %.1f s)" % t)
	var walls0 := car.telemetry.wall_hits
	var v_min := 999.0
	for k in 45:
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		if car.telemetry.wall_hits > walls0:
			break                              # knocked into the rail: from here on it is the rail's toll (since 2026-11-18 a heavy one)
		v_min = minf(v_min, car.state.speed())
	var v_car := float(first["v"])
	notes.append("after the bump: %d rail hit(s) in 0.75 s" % (car.telemetry.wall_hits - walls0))
	_check(v_min < v_hit - 5.0 and v_min > v_car * 0.6, "a bump knocks real speed off but never stops the car dead (%.1f -> %.1f m/s, traffic car %.1f)" % [v_hit, v_min, v_car])
	_check(traffic.hits == 1, "one contact is counted once while the cars stay together (%d)" % traffic.hits)
	driver.lane = -float(first["lat"])
	t = 0.0
	while t < 12.0 and not bool(first["passed"]):
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		t += 1.0 / 60.0
	_check(bool(first["passed"]) and traffic.overtakes == 0, "pulling out gets past, but a car that was hit is not a clean pass")
	notes.append("rear-end bump: %.1f m/s -> %.1f m/s (traffic car at %.1f)" % [v_hit, v_min, v_car])
	_finish(main)


func _finish(main: Node) -> void:
	SaveService.wipe()
	GhostRun.wipe("TRK-02-TRF", "gt")
	GameConfig.set_mode_index(0)
	var ok := fails.is_empty()
	print("%s  traffic_trk02" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-TRAFFIC SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
