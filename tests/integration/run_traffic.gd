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
	ControlPrefs.steer_level = ControlPrefs.NORMAL_LEVEL          # the lane-changing test driver is tuned without road following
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
	var voice := main.get_node_or_null("TrafficSound/Engine") as AudioStreamPlayer2D
	_check(voice != null, "one voice for nearby traffic")
	if voice == null:
		_finish(main)
		return
	var first: Dictionary = traffic.cars[0]
	var s_start := float(first["s"])
	for i in 60:
		main.call("_on_frame", VehicleInputFrame.new())
		await physics_frame
	_check(voice.volume_db <= -60.0, "silent on the starting grid")
	var seen := false
	var heard := false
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
		seen = seen or not hud.nearby.snapshot().is_empty()
		heard = heard or voice.volume_db > -26.0
		for c: Dictionary in traffic.cars:
			var node := c["node"] as Node3D
			var i := path.nearest_index(node.global_position)
			var lat := (node.global_position - path.positions[i]).dot(path.right(i))
			worst_lane = maxf(worst_lane, absf(lat - float(c["lat"])))
	await process_frame
	_check(seen and heard, "a visible pass has a side cue and a moving tyre voice")
	_check(voice.volume_db <= -60.0 and hud.nearby.snapshot().is_empty(), "clear after the flag")
	_check(dir.phase == RaceDirector.Phase.FINISHED, "the run finishes through traffic")
	_check(float(first["s"]) > s_start + 200.0, "traffic drives down the road (first car moved %.0f m)" % (float(first["s"]) - s_start))
	_check(worst_lane < 0.6, "traffic keeps to its lane (worst %.2f m off)" % worst_lane)
	_check(traffic.overtakes >= traffic.total() - 1 and traffic.hits <= 1, "changing lane gets past the traffic cleanly (%d of %d, %d contacts)" % [traffic.overtakes, traffic.total(), traffic.hits])
	_check(car.telemetry.resets == 0, "no reset needed")
	await process_frame
	_check(Hud.race_report(hud.results).delta.is_empty(), "first traffic finish has no invented comparison")
	var tr: Dictionary = hud.results.get("traffic", {})
	_check(not tr.is_empty() and int(tr["total"]) == traffic.total() and int(tr["overtakes"]) == traffic.overtakes, "result card carries the traffic tally")
	_check(SaveService.best_ms("TRK-02-TRF", "gt") > 0 and SaveService.best_ms("TRK-02", "gt") == 0, "the time goes to the traffic records, not the time-attack ones")
	notes.append("TRK-02 traffic, lane-changing driver: %d cars, %d clean passes, %d contacts, %.1f s" % [traffic.total(), traffic.overtakes, traffic.hits, dir.final_ms() / 1000.0])
	hud.queue_redraw()
	await process_frame

	# A following vehicle is still moving after the flag. It must not
	# create an extra overtake or change the result during the run-off.
	var tail: Dictionary = traffic.cars.back()
	var at_flag := [traffic.overtakes, traffic.hits]
	var behind := dir.finish_s - 20.0
	tail["s"] = behind
	tail["passed"] = false
	tail["hit"] = false
	for i in 6:
		await physics_frame
	_check(float(tail["s"]) > behind, "other traffic continues after the flag")
	_check([traffic.overtakes, traffic.hits] == at_flag, "no extra traffic events after the flag")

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
	# 3. Real saved splits from the clean run, then the two independent signals
	# that can arrive while the cumulative clock is still visible.
	var recorded := SaveService.best_splits("TRK-02-TRF", "gt")
	_check(recorded.size() == 2, "the first traffic run recorded both gates")
	if recorded.size() == 2:
		main.call("restart_run")
		for i in 230:
			main.call("_on_frame", VehicleInputFrame.new())
			await physics_frame
		_check(dir.valid and dir.phase == RaceDirector.Phase.RUNNING, "valid traffic retry from the grid")
		for gate in 2:
			var gap := 347 if gate == 0 else -213
			var cumulative := int(recorded[gate]) + gap
			main.call("_on_checkpoint", gate, cumulative)
			await physics_frame
			await process_frame
			_check(hud.live_sector == gate + 1 and hud.split_text == SaveService.format_ms(cumulative), "CP%d uses a cumulative clock beside the map" % (gate + 1))
			_check(hud.split_delta_ms == gap, "CP%d compares cumulative times with the traffic best" % (gate + 1))
			traffic.overtaken.emit(3)
			await physics_frame
			await process_frame
			_check(hud.get("traffic_notice") == Loc.t("OVERTAKE  %d") % 3, "the clean pass has its own readout")
			_check(hud.split_text == SaveService.format_ms(cumulative) and hud.split_delta_ms == gap, "a pass never takes over a timed gate")
			traffic.bumped.emit(2)
			await physics_frame
			await process_frame
			_check(hud.get("traffic_notice") == Loc.t("CONTACT!"), "a contact replaces the pass only")
			_check(hud.split_text == SaveService.format_ms(cumulative) and hud.split_delta_ms == gap, "a contact never takes over a timed gate")
			main.call("set_paused", true)
			for i in 94:
				await process_frame
			main.call("set_paused", false)
			_check(hud.get("traffic_notice") == Loc.t("CONTACT!") and hud.live_sector == gate + 1, "pause holds both timers")
			for i in 78:
				await physics_frame
			_check(hud.get("traffic_notice") == "" and hud.live_sector == gate + 1, "the contact ends before the timed gate")
			for i in 80:
				await physics_frame
			_check(hud.live_sector == 0 and hud.split_text.is_empty() and hud.split_delta_ms == Hud.NO_DELTA, "no old time difference on the next notice")
		traffic.overtaken.emit(4)
		await physics_frame
		main.call("restart_run")
		await physics_frame
		_check(hud.get("traffic_notice") == "" and hud.live_sector == 0 and hud.split_text.is_empty(), "retry clears traffic and clock")
		notes.append("CP1 +347 ms, CP2 -213 ms, pass and contact in each window, pause, expiry and retry")

		# 4. Drive a complete retry without emitting checkpoint signals. The
		# personal reference is pure driving time, even with a reset penalty.
		var elapsed := SaveService.best_elapsed("TRK-02-TRF", "gt")
		driver.index = path.nearest_index(car.global_position)
		driver.lane = 0.0
		driver.lat_accel_budget = 7.8
		t = 0.0
		while t < 240.0 and dir.phase != RaceDirector.Phase.FINISHED:
			if dir.phase == RaceDirector.Phase.RUNNING and dir.penalty_ms == 0:
				dir.add_reset_penalty()
			main.call("_on_frame", driver.drive(car))
			await physics_frame
			t += 1.0 / 60.0
		await process_frame
		_check(dir.phase == RaceDirector.Phase.FINISHED and dir.valid and dir.penalty_ms > 0, "valid second finish including a reset penalty")
		var card := Hud.race_report(hud.results)
		var prior := [recorded[0], recorded[1] - recorded[0], elapsed - recorded[1]]
		_check(card.delta.size() == 3, "second finish compares all sectors with the saved traffic run")
		if card.delta.size() == 3:
			for i in 3:
				_check(card.delta[i] == card.times[i] - prior[i], "S%d compares driving time, not cumulative time" % (i + 1))
			_check(card.delta[0] + card.delta[1] + card.delta[2] == dir.final_ms() - dir.penalty_ms - elapsed, "reset penalty stays outside sector deltas")
			notes.append("traffic personal comparison %s ms, penalty %d ms" % [str(card.delta), dir.penalty_ms])
		_check(not hud.result_action.visible and not main.call("_can_invite_friend"), "no solo actions on the contest card")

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
