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
	GhostRun.wipe("TRK-02", "gt")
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
	var road: ShaderMaterial = main.get_node("Track").get_meta("road_material")
	_check(hud.line_button.visible and not hud.line_button.text.is_empty(), "time attack offers the line in pause controls")
	hud.cues_button.pressed.emit()
	_check(not ControlPrefs.corner_cues and SaveService.option("racing_line", false), "first board toggle preserves the independent line setting")
	hud.cues_button.pressed.emit()
	hud.line_button.pressed.emit()
	_check(not ControlPrefs.racing_line and ControlPrefs.corner_cues, "switching off the line leaves the speed board alone")
	hud.line_button.pressed.emit()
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
	# quality toggle (pause menu): Low applies the whole ladder and locks it, Auto restores everything
	main.call("set_quality_low", true)
	var vp := main.get_viewport()
	var card: ShaderMaterial = car.get_node("Visual/ContactShadow").material_override
	var sun: DirectionalLight3D = main.get("sun")
	_check(float(card.get_shader_parameter("cast_strength")) > 0.0 and (card.get_shader_parameter("to_sun") as Vector3).is_equal_approx(sun.global_basis.z),
		"low detail projects the daylight shadow from the actual sun")
	_check(not bool(main.get("shadows_on")) and not bool(main.get("fx_on")) and is_equal_approx(vp.scaling_3d_scale, 0.75)
		and vp.msaa_3d == Viewport.MSAA_DISABLED and bool(main.get("_quality_locked")), "Low: every ladder step applied and locked")
	_check(hud.quality_button.text == Loc.t("QUALITY: LOW"), "button label follows (%s)" % hud.quality_button.text)
	main.call("set_quality_low", false)
	_check(bool(main.get("shadows_on")) and bool(main.get("fx_on")) and is_equal_approx(vp.scaling_3d_scale, 1.0)
		and vp.msaa_3d != Viewport.MSAA_DISABLED and not bool(main.get("_quality_locked")), "Auto: full quality restored, ladder free again")
	_check(card.get_shader_parameter("cast_strength") == 0.0, "restoring real shadows avoids a second cast shadow")
	# Simulate the phone pause menu returning to Auto on the real race viewport.
	main.set("is_phone", true)
	main.call("set_quality_low", true)
	_check(vp.msaa_3d == Viewport.MSAA_DISABLED and not main.get("fx_on"), "phone Low releases the multisample buffers")
	main.call("set_quality_low", false)
	_check(not main.get("shadows_on") and not main.get("world_env").glow_enabled and vp.msaa_3d == Viewport.MSAA_4X,
		"phone Auto smooths edges without dynamic shadows or bloom")
	_check(main.get("fx_on") and not main.get("_quality_locked"), "phone Auto keeps scenery and keeps monitoring")
	for step in [1, 2, 3, 4]:
		SaveService.set_number(QualityLadder.AUTO_KEY, step)
		main.call("_apply_saved_quality")
		main.call("_update_phone_scale")
		_check(main.get("_phone_step") == step and main.get("fx_on") == (step < 3), "restore saved phone effects %d" % step)
		_check(vp.msaa_3d == (Viewport.MSAA_2X if step == 1 else Viewport.MSAA_DISABLED), "restore saved phone samples %d" % step)
		_check(is_equal_approx(vp.scaling_3d_scale, QualityLadder.phone_scale(DisplayServer.window_get_size(), step >= 3, step)), "restore size %d" % step)
	main.call("_toggle_quality")
	main.call("_toggle_quality")
	_check(SaveService.number(QualityLadder.AUTO_KEY, -1) == 0 and vp.msaa_3d == Viewport.MSAA_4X and main.get("fx_on"), "pause Auto retries full resolution")
	main.set("is_phone", false)
	main.call("set_quality_low", false)
	_check(hud.show_help, "how-to-drive card shown on a first run")
	var fx: CarFx = main.get("car_fx")
	_check(fx.rev_throttle > 0.9, "throttle on the line revs the engine (rev %.2f)" % fx.rev_throttle)
	_check(fx.rpm() > 5000.0 and hud.free_rev_rpm > 5000.0, "engine note and tachometer rise while held (%.0f rpm)" % fx.rpm())

	# 2. drive with the autopilot; recover once mid-run
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	var t := 0.0
	var recovered := false
	var saw_line := false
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
		if not saw_line:
			var guide: Vector4 = main.get("_line_window")
			saw_line = guide.w > 0.0 and road.get_shader_parameter("guide") == guide
		if recovered and off_after == 0.0:
			var i := path.nearest_index(car.global_position)
			off_after = absf(path.distance_at(i) - s_before) + 0.001
			_check(off_after < 15.0, "recovery keeps the car where it was on the track (moved %.1f m along)" % off_after)
			_check(car.state.speed() < 1.0, "recovery stops the car")
			_check(absf((car.global_position - path.positions[i]).dot(path.right(i))) < 0.5, "recovery puts the car on the centreline")
			driver.index = i
		t += 1.0 / 60.0
	_check(fx.rev_throttle == 0.0, "free-rev cleared once the race is running")
	_check(dir.phase == RaceDirector.Phase.FINISHED, "race finished (phase %s)" % RaceDirector.Phase.keys()[dir.phase])
	_check(dir.splits_ms.size() == 2, "both sector splits recorded")
	_check(dir.penalty_ms == RaceDirector.RESET_PENALTY_MS, "one reset penalty applied")
	_check(dir.valid, "run from the start line is valid")
	notes.append("finish: time %s + penalty %d ms = %s; sim time %.1f s incl. 3 s countdown" % [SaveService.format_ms(dir.time_ms()), dir.penalty_ms, SaveService.format_ms(dir.final_ms()), t + 2.5])
	_check(absf(dir.time_ms() / 1000.0 - (t - 0.5)) < 1.0, "race time = driving time, countdown excluded")

	# 3. results + record
	await process_frame
	_check(saw_line and road.get_shader_parameter("guide") == Vector4.ZERO, "road guidance runs during the race and clears at the finish")
	_check(hud.results_panel.visible and not hud.results.is_empty(), "results panel shown")
	_check(hud.results.get("final_ms", 0) == dir.final_ms(), "results show the final time")
	_check(hud.results.get("new_record", false), "first valid run is a new record")
	var link_data: Dictionary = hud.results.get("links", {})
	var full_links := SaveService.best_link("TRK-02", "gt")
	_check(full_links > 0 and link_data.get("run", -1) == full_links and link_data.get("new", false), "full valid race stores real corner streak")
	_check(hud.results.get("goal", {}) == Medals.next_goal(dir.final_ms(), 0, int(hud.results.pace_ms)), "timing goal includes penalty")
	var first_sections: Dictionary = hud.results.get("sectors", {})
	_check(first_sections.get("times", []) == [dir.splits_ms[0], dir.splits_ms[1] - dir.splits_ms[0], dir.time_ms() - dir.splits_ms[1]],
		"sector durations sum to elapsed time without the reset penalty")
	_check(first_sections.get("delta", [0]).is_empty(), "first run cannot compare against its own record")
	_check(not hud.show_help and SaveService.option("help_done", false), "how-to-drive card retired after the first finish")
	var stored := SaveService.best_splits(TrackCatalog.run_key(TrackCatalog.get_def(GameConfig.track_id), GameConfig.reverse), GameConfig.car_id)
	_check(stored.size() == dir.splits_ms.size() and int(stored[0]) == int(dir.splits_ms[0]), "record run's checkpoint times stored for later comparison")
	_check(hud.split_delta_ms == Hud.NO_DELTA, "no split delta shown on the first run (nothing to compare with)")
	# The friend link also contains the finish, unlike the two stored
	# checkpoints. It should still compare individual sectors while racing.
	hud.friend_lap = LapChallenge.parse("TRK-02", "gt", "97000", "30000.62000.97000")
	for i in 2:
		main.call("_on_checkpoint", i, dir.splits_ms[i])
		var wanted := int(first_sections.times[i]) - int(hud.friend_lap.sectors[i])
		_check(hud.live_sector == i + 1 and hud.split_delta_ms == wanted, "live sector %d compares with the friend" % (i + 1))
	hud.friend_lap = null
	var pace_ms := int(hud.results.get("pace_ms", 0))
	_check(pace_ms > 0, "results carry the course pace lap")
	_check(int(hud.results.get("medal", -1)) == Medals.rank_for(dir.final_ms(), pace_ms), "medal matches the final time (rank %d)" % int(hud.results.get("medal", -1)))
	hud.queue_redraw()
	await process_frame          # the result card (medal line included) draws without script errors
	_check(SaveService.best_ms("TRK-02", "gt") == dir.final_ms(), "best time saved")
	var stop_p := car.global_position
	for i in 240:
		feed.call(VehicleInputFrame.make(0, 1, 0))
		await physics_frame
	_check(car.state.speed() < 1.0, "car is held (braked) after the finish despite throttle")

	var full_best := SaveService.best_ms("TRK-02", "gt")
	var full_ghost := FileAccess.get_file_as_bytes(GhostRun.path_for("TRK-02", "gt"))
	_check(hud.result_action.is_visible_in_tree(), "time attack offers sector practice after the first personal lap")
	hud.result_action.pressed.emit()
	var drill: SectorPractice = main.get("_practice")
	driver.index = int(main.get("_progress_index"))
	_check(not dir.valid and dir.finish_s == drill.finish_s, "practice uses its own timing gates")
	for tick in 6000:
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
		if dir.phase == RaceDirector.Phase.FINISHED:
			break
	_check(SaveService.best_link("TRK-02", "gt") == full_links and not hud.results.has("links"), "sector practice excluded from link PB")
	_check(hud.results.get("practice", 0) == drill.sector and hud.results.get("best_ms", 0) == dir.final_ms(), "practice result stores the sector time")
	_check(SaveService.best_ms("TRK-02", "gt") == full_best and FileAccess.get_file_as_bytes(GhostRun.path_for("TRK-02", "gt")) == full_ghost and SaveService.best_splits("TRK-02", "gt") == stored, "practice preserves full-run record, splits and ghost bytes")
	hud.retry_button.pressed.emit()
	_check(not dir.valid and dir.finish_s == drill.finish_s, "retry repeats the same drill")
	hud.next_button.pressed.emit()
	_check(dir.valid and dir.checkpoints.size() == 2 and dir.finish_s > path.length - 41, "full race restores its original gates and record eligibility")

	# 4. retry: back at the start, countdown again, clock cleared, record kept
	hud.retry_button.pressed.emit()
	await physics_frame
	await process_frame
	_check(dir.phase == RaceDirector.Phase.COUNTDOWN and dir.time_ms() == 0 and dir.penalty_ms == 0, "retry restarts the countdown with a clean clock")
	_check(car.global_position.distance_to(p0) < 1.0, "retry puts the car back on the start line")
	_check(not hud.results_panel.visible, "results hidden after retry")
	_check(SaveService.best_ms("TRK-02", "gt") > 0, "record survives a retry")

	# An older session left Auto at its lowest resolution. Raising the
	# budget mid-race would reallocate the viewport in front of the player.
	main.set("is_phone", true)
	main.call("set_quality_low", false)
	SaveService.set_number(QualityLadder.AUTO_KEY, 4)
	main.call("_apply_saved_quality")
	var low_scale := vp.scaling_3d_scale
	_check(not main.get("_quality_locked") and not main.get("fx_on"), "cached Auto tier is distinct from manual Low")

	# 5. ghost: the record run was saved and replays from GO on the next attempt
	var ghost: GhostRun = main.get("ghost_play")
	_check(ghost != null and ghost.count() > 100, "record run kept as the ghost (%d samples)" % (ghost.count() if ghost != null else 0))
	_check(GhostRun.load_run("TRK-02", "gt") != null, "ghost saved to disk")
	for i in 400:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
	var gnode: Node3D = main.get("ghost_node")
	_check(gnode != null and gnode.visible, "ghost car visible after GO")
	if gnode != null:
		var loose := 0
		for n: Node in gnode.find_children("*", "Label3D", true, false):
			if (n as Label3D).visible: loose += 1
		_check(loose == 0, "ghost shows no opaque lettering (%d visible labels)" % loose)
	if gnode != null:
		_check(gnode.global_position.distance_to(car.global_position) > 20.0, "ghost drives away from a parked player (%.0f m)" % gnode.global_position.distance_to(car.global_position))
		_check(absf(path.positions[path.nearest_index(gnode.global_position)].distance_to(gnode.global_position)) < 6.0, "ghost is on the road")
	_check(float(main.call("_ghost_gap")) < -0.5, "gap shows the player behind the ghost")
	# 6. second attempt: at the first checkpoint the HUD compares against the record run
	var d2 := PathDriver.new(path)
	d2.index = path.nearest_index(car.global_position)
	var t2 := 0.0
	while t2 < 60.0 and dir.splits_ms.size() < 1:
		feed.call(d2.drive(car))
		await physics_frame
		await process_frame
		t2 += 1.0 / 60.0
	_check(dir.splits_ms.size() >= 1, "second attempt reached the first checkpoint")
	if dir.splits_ms.size() >= 1:
		var want := int(dir.splits_ms[0]) - int(stored[0])
		_check(hud.split_delta_ms == want, "split delta vs the record shown (%s, want %d ms)" % [str(hud.split_delta_ms), want])
		# Parked for a few seconds after GO; the record run lost time too (its mid-run recovery), so only the sign is asserted.
		_check(hud.split_delta_ms > 500, "slower than the record at checkpoint 1 after a parked start (%s)" % SaveService.format_delta(hud.split_delta_ms))
		notes.append("second attempt, checkpoint 1: %s vs record" % SaveService.format_delta(hud.split_delta_ms))
	notes.append("drift score of the autopilot run: %d" % int(hud.results.get("drift", 0)) if false else "ghost samples: %d" % (ghost.count() if ghost != null else 0))
	# Finish again, then repeat the offered bend from exactly the same standing start.
	var second_split := ""
	var second_gap := Hud.NO_DELTA
	for tick in 8400:
		feed.call(d2.drive(car))
		await physics_frame
		await process_frame
		if dir.splits_ms.size() == 2 and second_split.is_empty():
			second_split = hud.split_text
			second_gap = hud.split_delta_ms
		if dir.phase == RaceDirector.Phase.FINISHED:
			break
	_check(hud.corner_action.is_visible_in_tree() and hud.result_action.visible, "one bend and the whole sector are both available")
	var again: Dictionary = hud.results.get("sectors", {})
	var differences: Array = again.get("delta", [])
	_check(differences.size() == 3 and differences[0] == int(dir.splits_ms[0]) - int(stored[0])
		and differences[1] == int(dir.splits_ms[1]) - int(dir.splits_ms[0]) - int(stored[1]) + int(stored[0])
		and differences[0] + differences[1] + differences[2] == dir.time_ms() - (full_best - RaceDirector.RESET_PENALTY_MS),
		"compare three independent sectors against the previous record before any replacement")
	_check(differences.size() == 3 and second_split == SaveService.format_ms(again.times[1])
		and second_gap == differences[1], "live S2 time and gap match the independent result row")
	_check(again.get("practice", -1) == (main.get("_practice") as SectorPractice).sector, "marked row and practice launch agree")
	_check(main.get("_phone_step") == 4 and is_equal_approx(vp.scaling_3d_scale, low_scale), "the flag never changes render targets")
	_check(SaveService.number(QualityLadder.AUTO_KEY, -1) == 2, "one stable full race earns one higher tier for the next start")
	var reference := SaveService.best_ms("TRK-02", "gt")
	var snapshot := SaveService.corners("TRK-02", "gt").duplicate(true)
	var ghost_bytes := FileAccess.get_file_as_bytes(GhostRun.path_for("TRK-02", "gt"))
	hud.corner_action.pressed.emit()
	_check(main.get("_phone_step") == 2 and main.get("fx_on") and vp.scaling_3d_scale > low_scale, "the next start uses the recovered resolution")
	var bend: SectorPractice = main.get("_practice")
	var first_pos := car.global_position
	for attempt in 3:
		if attempt > 0:
			hud.retry_button.pressed.emit()
		_check(not dir.valid and dir.timing_gate == bend.start_s and bend.corner > 0, "single bend is an untimed run-up")
		_check(first_pos.is_equal_approx(car.global_position) and car.state.speed() == 0, "same standing start on attempt %d" % attempt)
		d2.index = int(main.get("_progress_index"))
		var save_path := SaveService.PATH
		if attempt == 0:
			SaveService.PATH = save_path + "/unwritable"
		for tick in 2400:
			feed.call(d2.drive(car))
			await physics_frame
			await process_frame
			if dir.phase == RaceDirector.Phase.FINISHED:
				break
		if attempt == 0:
			SaveService.PATH = save_path
			_check(hud.retry_save.is_visible_in_tree() and hud.results.get("save_failed", false), "failed write offers a retry")
			_check(SaveService.best_ms(bend.record_key("TRK-02"), "gt") == 0, "failed write never updates the personal best")
			hud.retry_save.pressed.emit()
			_check(not hud.retry_save.visible and SaveService.best_ms(bend.record_key("TRK-02"), "gt") == dir.final_ms(), "retry stores the original finish")
		var speeds: Dictionary = hud.results.get("speeds", {})
		_check(speeds.has_all(["entry", "low", "exit"]) and int(speeds.low) <= mini(speeds.entry, speeds.exit), "entry, minimum and exit are measured")
		_check(not hud.results.get("previous", {}).is_empty() and hud.results.get("best_ms", 0) > 0, "practice compares with a personal run")
	_check(reference == SaveService.best_ms("TRK-02", "gt") and snapshot == SaveService.corners("TRK-02", "gt") and ghost_bytes == FileAccess.get_file_as_bytes(GhostRun.path_for("TRK-02", "gt")), "three drills preserve the lap, sectors and replay")
	hud.next_button.pressed.emit()
	_check(SaveService.number(QualityLadder.AUTO_KEY, -1) == 2, "practice does not change the quality budget")
	main.set("is_phone", false)
	main.call("set_quality_low", false)
	SaveService.set_number(QualityLadder.AUTO_KEY, 0)
	# The in-race shortcut must use the saved lap's timing and ghost, even
	# after a slower restart. It cannot replace the full record with a drill.
	d2.index = int(main.get("_progress_index"))
	for tick in 2100:
		feed.call(d2.drive(car))
		await physics_frame
		await process_frame
		if (main.get("_coach") as CornerCoach).samples.has("1"):
			break
	main.call("toggle_pause")
	var quick: SectorPractice = main.get("_recent_bend")
	var pb: Dictionary = snapshot.get("1", {})
	_check(paused and dir.valid and quick != null and quick.corner == 1 and not pb.is_empty(), "T1 from a new attempt with an existing record")
	if quick != null and not pb.is_empty():
		var last := quick.speeds.duplicate()
		var personal := SaveService.corners(quick.record_key("TRK-02"), "gt")
		hud.practice_switch.pressed.emit()
		hud.practice_switch.pressed.emit()
		_check(not paused and not dir.valid and quick.reference_start_ms == int(pb.begin) and quick.reference_ms == int(pb.ms), "time and offset come from the fastest complete lap")
		_check(float(main.call("_ghost_time")) < 0.0, "no ghost before the start gate")
		d2.index = int(main.get("_progress_index"))
		var synced := false
		for tick in 2400:
			feed.call(d2.drive(car))
			await physics_frame
			await process_frame
			if dir.phase == RaceDirector.Phase.RUNNING and dir.timing_gate < 0.0:
				synced = is_equal_approx(float(main.call("_ghost_time")), int(pb.begin) / 1000.0 + dir.elapsed)
			if dir.phase == RaceDirector.Phase.FINISHED:
				break
		_check(synced and dir.phase == RaceDirector.Phase.FINISHED, "ghost starts at the recorded T1 offset")
		_check(hud.results.get("reference_ms", 0) == int(pb.ms) and hud.results.get("previous", {}) == (last if personal.is_empty() else personal), "lap timing and speed source retain independent origins")
		_check(reference == SaveService.best_ms("TRK-02", "gt") and snapshot == SaveService.corners("TRK-02", "gt") and ghost_bytes == FileAccess.get_file_as_bytes(GhostRun.path_for("TRK-02", "gt")), "pause drill preserves lap data and ghost bytes")
		hud.next_button.pressed.emit()
	elif paused:
		hud.resume_button.pressed.emit()
	# 7. the browser test autopilot (?auto=1) never writes records (review 2026-11-18)
	main.set("_auto", PathDriver.new(path))
	main.call("restart_run")
	await physics_frame
	_check(not dir.valid, "an autopilot run is a practice run: nothing is saved")
	main.set("_auto", null)
	main.call("restart_run")
	await physics_frame
	_check(dir.valid, "...and the player's next run counts again")
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")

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
