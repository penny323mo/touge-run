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
	if DisplayServer.get_name() != "headless":
		# A foreground evidence run may only use its own disposable profile.
		var profile := OS.get_user_data_dir()
		if not profile.begins_with("/Volumes/Ext/agent-tmp/TougeRun/") or OS.get_environment("TOUGE_RESULT_SHOTS") == "":
			quit(2)
			return
		AudioServer.set_bus_mute(0, true)
		SaveService.PATH = "user://traffic_result_fixture.json"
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
	_check(main.get("_wake") == null, "no wet road resources attached in a dry race")
	_check(main.get("rival") == null and main.get("ghost_play") == null, "no rival and no ghost in traffic mode")
	if traffic == null:
		_finish(main)
		return
	var voice := main.get_node_or_null("TrafficSound/Engine") as AudioStreamPlayer2D
	_check(voice != null, "one voice for nearby traffic")
	if voice == null:
		_finish(main)
		return
	var sound := main.get_node("TrafficSound") as RivalSound
	var confirmation := main.get_node("TrafficSound/Release") as AudioStreamPlayer2D
	_check(traffic.target == 1 and traffic.personal == Vector2i.ZERO and sound.clearance_count == 0, "new driver starts with one clean pass")
	var first: Dictionary = traffic.cars[0]
	var s_start := float(first["s"])
	for i in 60:
		main.call("_on_frame", VehicleInputFrame.new())
		await physics_frame
	_check(voice.volume_db <= -60.0, "silent on the starting grid")
	var vehicle := first["node"] as TrafficBody
	var roll := false
	var brake_frames := 0
	var brake_lit := 0
	var previous_speeds := {}
	var clearance_seen := false
	var seen := false
	var heard := false
	_check(is_equal_approx(float(first["s"]), s_start), "traffic waits during the countdown")

	# 1. a driver who changes lane for every car ahead: all clean passes, no contact
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	# In the optional capture, a slower cornering pace earns a non-gold medal.
	driver.lat_accel_budget = 9.0 if OS.get_environment("TOUGE_RESULT_SHOTS") == "" else 6.0
	var t := 0.0
	var worst_lane := 0.0
	# Force the first real finish through the same failed commit as a full disk.
	var path_before := SaveService.PATH
	SaveService.PATH = path_before + "/blocked"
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
		roll = roll or absf(vehicle.spin_nodes[0].rotation.x) > 0.04
		clearance_seen = clearance_seen or (hud.close_chain > 0 and hud.traffic_notice == Loc.t("CLOSE PASS") and hud.close_gap_m >= 0.35 and hud.close_gap_m <= 1.25)
		heard = heard or voice.volume_db > -26.0
		for c: Dictionary in traffic.cars:
			var node := c["node"] as TrafficBody
			var previous := float(previous_speeds.get(node, c.v))
			previous_speeds[node] = c.v
			if node.visible and previous - float(c.v) > 0.75 / 60.0:
				brake_frames += 1
				if node.stop_light > 0.0 and float(node.finish.get_shader_parameter("stop_light")) > 0.0:
					brake_lit += 1
			var i := path.nearest_index(node.global_position)
			var lat := (node.global_position - path.positions[i]).dot(path.right(i))
			worst_lane = maxf(worst_lane, absf(lat - float(c["lat"])))
	await process_frame
	_check(roll and brake_frames > 0 and brake_lit == brake_frames, "visible cars light the brakes through every real deceleration")
	notes.append("close passes %d, best chain %d, brake lights %d/%d, rolling %s" % [traffic.close_total, traffic.close_best, brake_lit, brake_frames, roll])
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
	_check(hud.results.get("save_failed", false) and hud.retry_save.visible and not hud.results.new_record,
		"failed save shows a retry without claiming a new record")
	_check(not tr.has("record") and not tr.has("next") and SaveService.best_ms("TRK-02-TRF", "gt") == 0
		and SaveService.best_passes("TRK-02-TRF", "gt") == Vector2i.ZERO, "no partial update")
	_check(hud.contest_note() == Loc.t("NOT SAVED"),
		"the contest note must show the failed write, not a gold or first-run label")
	await _capture_result("blocked")
	SaveService.PATH = path_before
	hud.retry_save.pressed.emit()
	await process_frame
	_check(not hud.results.save_failed and not hud.retry_save.visible and hud.results.new_record
		and hud.contest_note() == Loc.t("NEW RECORD"),
		"retry saves the finished run and removes its warning")
	await _capture_result("saved")
	var on_disk := SaveService.best_passes("TRK-02-TRF", "gt")
	_check(tr.clean == traffic.clean_best and tr.clean > 0 and tr.target == 1 and tr.previous == 0, "frozen clean challenge at finish")
	_check(on_disk == Vector2i(tr.clean, tr.best) and tr.record == tr.clean and tr.record_close == tr.best, "both PBs persisted")
	_check(sound.clearance_count == tr.overtakes and not confirmation.playing, "one release per overtake, quiet at the flag")
	notes.append("clean x%d, close x%d, target %d, next %d, sounds %d" % [tr.clean, tr.best, tr.target, tr.next, sound.clearance_count])
	_check(tr.get("close", -1) == traffic.close_total and tr.get("best", -1) == traffic.close_best, "actual traffic skill results")
	_check(traffic.close_total == 0 or clearance_seen, "clean crossover has its own mid-race readout")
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

	# Put a visible car at the old stopping point after the race. It must
	# keep driving away, with no parked obstacle and no change to the score.
	_check(traffic.in_play(dir.finish_s + 6.0) and not traffic.in_play(dir.finish_s + 6.1), "a car straddling the flag can still be reached, a clear one cannot")
	first.s = dir.finish_s + 9.95
	first.v = 14.0
	for tick in 12:
		traffic.step(1.0 / 60.0, car, dir.finish_s, RaceDirector.Phase.FINISHED)
	_check(first.s > dir.finish_s + 11.0 and vehicle.visible and first.v > 0.0, "traffic keeps moving beyond the old queue")
	first.s = dir.finish_s + 28.0
	first.v = 14.0
	traffic.step(1.0 / 60.0, car, dir.finish_s, RaceDirector.Phase.FINISHED)
	var fade: Variant = vehicle.finish.get_shader_parameter("runout_fade")
	_check(vehicle.visible and fade is float and fade > 0.35 and fade < 0.65, "departing body and wheels fade while still on the road")
	_check(fade is float and vehicle.shadow.get_shader_parameter("runout_fade") == fade, "the contact shadow leaves with the car")
	for tick in 120:
		traffic.step(1.0 / 60.0, car, dir.finish_s, RaceDirector.Phase.FINISHED)
	_check(not vehicle.visible and first.s <= path.length - 3.99, "no car left across the finish or off the road")
	_check([traffic.overtakes, traffic.hits] == at_flag, "retiring traffic cannot change the result")

	# 2. retry, then drive straight into the back of the first car
	main.call("restart_run")
	await physics_frame
	_check(main.get("ghost_play") == null and main.get("ghost_node") == null and GhostRun.load_run("TRK-02-TRF", "gt") == null, "personal traffic best never creates a replay on retry")
	_check(traffic.personal == on_disk and traffic.target == tr.next and traffic.clean_chain == 0 and traffic.clean_best == 0, "retry keeps best and advances target")
	_check(sound.clearance_count == 0 and hud.pass_streak == 0 and not confirmation.playing, "retry clears sound and indicator")
	_check(traffic.close_total == 0 and traffic.close_best == 0 and traffic.close_chain == 0 and hud.close_chain == 0, "retry clears close passes")
	_check(vehicle.stop_light == 0.0 and vehicle.spin_nodes[0].rotation.x == 0.0, "retry clears wheel roll and brake lights")
	_check(traffic.overtakes == 0 and traffic.hits == 0 and is_equal_approx(float(first["s"]), s_start), "retry puts the traffic back")
	_check(vehicle.visible and vehicle.finish.get_shader_parameter("runout_fade") == 0.0 and vehicle.shadow.get_shader_parameter("runout_fade") == 0.0 and vehicle.get_node("Visual/Body/ShadowProxy").visible, "retry restores the whole departing vehicle")
	driver.index = path.nearest_index(car.global_position)
	driver.lane = float(first["lat"])
	t = 0.0
	var v_hit := 0.0
	var warning_at := -1.0
	while t < 40.0 and traffic.hits == 0:
		main.call("_on_frame", driver.drive(car))
		if hud.nearby.closing_s > 0.0 and warning_at < 0.0:
			warning_at = t
			ControlPrefs.corner_cues = false
			main.call("_update_proximity", 0.0)
			_check(hud.nearby.closing_s == 0.0, "disabled cues drop the approaching vehicle")
			ControlPrefs.corner_cues = true
			main.call("_update_proximity", 0.0)
			_check(hud.nearby.closing_s > 0.0, "enabled cues restore it in the same situation")
		v_hit = car.state.speed()
		await physics_frame
		t += 1.0 / 60.0
	_check(warning_at >= 0.0 and t - warning_at >= 0.8, "warning before rear contact")
	notes.append("TRK-02 first closing cue %.2f s before contact" % (t - warning_at))
	_check(traffic.hits == 1, "driving into the back of a car is counted (after %.1f s)" % t)
	_check(sound.clearance_count == 0 and traffic.clean_chain == 0 and traffic.clean_best == 0, "contact has no successful release")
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
			traffic.close_pass.emit(0.82, 2)
			await physics_frame
			await process_frame
			_check(hud.close_chain == 2 and is_equal_approx(hud.close_gap_m, 0.82), "gap and chain in the passing strip")
			_check(hud.split_text == SaveService.format_ms(cumulative) and hud.split_delta_ms == gap, "a close pass preserves the timed gate")
			traffic.bumped.emit(2)
			await physics_frame
			await process_frame
			_check(hud.get("traffic_notice") == Loc.t("CONTACT!") and hud.close_chain == 0, "a contact replaces the pass only")
			_check(hud.split_text == SaveService.format_ms(cumulative) and hud.split_delta_ms == gap, "a contact never takes over a timed gate")
			main.call("set_paused", true)
			var released := sound.clearance_count
			sound.confirm_pass(1, true, 3)
			_check(sound.clearance_count == released and voice.volume_db < -60.0 and not confirmation.playing, "silence on pause")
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

	# The banners share a slot. Exercise the real signal connections even if
	# this driver's overtakes happen more than one banner lifetime apart.
	traffic.close_pass.emit(0.61, 2)
	_check(hud.close_chain == 2 and hud.close_gap_m > 0.60, "close banner")
	traffic.overtaken.emit(3)
	_check(hud.close_chain == 0 and hud.close_gap_m == 0.0 and not hud.traffic_contact, "ordinary pass replaces close banner")
	traffic.close_pass.emit(0.42, 1)
	traffic.bumped.emit(1)
	_check(hud.close_chain == 0 and hud.close_gap_m == 0.0 and hud.traffic_contact, "contact replaces close banner")
	_finish(main)


## Optional native capture in an isolated test profile, with --disable-render-loop.
func _capture_result(label: String) -> void:
	var out := OS.get_environment("TOUGE_RESULT_SHOTS")
	if out == "" or DisplayServer.get_name() == "headless":
		return
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	_check(image != null and image.save_png(out.path_join(label + ".png")) == OK, "result card " + label)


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
	if DisplayServer.get_name() != "headless":
		# Let buffered sound retire before tearing down the native render fixture.
		OS.delay_msec(160)
		await process_frame
		RenderingServer.force_draw(false)
	quit(0 if ok else 1)
