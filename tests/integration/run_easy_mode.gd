extends SceneTree
## T2 easy mode through the real scene, every course: with auto brake + maximum steering assist on, a
## "beginner" who pins the accelerator (what auto gas does) and just points the stick at the road
## must get round cleanly; the automatic brake must actually be doing the braking.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_easy_mode.gd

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
	ControlPrefs.set_easy(true)
	GameConfig.versus = 0
	GameConfig.query_applied = true
	for def: Dictionary in TrackCatalog.all():
		var track_id := String(def["id"])
		var max_ms := await _lap(track_id)
		if track_id == "TRK-01":
			ControlPrefs.steer_level = ControlPrefs.NORMAL_LEVEL
			var normal_ms := await _lap(track_id)
			ControlPrefs.steer_level = 0
			ControlPrefs.brake_level = 0
			var rail_ms := await _lap(track_id)
			_check(maxi(normal_ms, max_ms) < rail_ms, "clean 5/10 steering laps must beat the full-throttle rail run (%d / %d vs %d ms)" % [normal_ms, max_ms, rail_ms])
			ControlPrefs.set_easy(true)
	ControlPrefs.set_easy(false)
	SaveService.wipe()
	var ok := fails.is_empty()
	print("%s  easy_mode_all_courses" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-EASY SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	await process_frame
	quit(0 if ok else 1)


func _lap(track_id: String) -> int:
	GhostRun.wipe(track_id, "gt")
	GameConfig.track_id = track_id
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	if ControlPrefs.steer_level == 10:
		_check(is_equal_approx(car.spec.assist_strength, ControlPrefs.MID_ASSIST_STRENGTH), "%s: maximum steering assist applied" % track_id)
	var beginner := PathDriver.new(path)
	beginner.index = path.nearest_index(car.global_position)
	var t := 0.0
	var braked := 0
	var top := 0.0
	while t < 240.0 and dir.phase != RaceDirector.Phase.FINISHED:
		var f := beginner.drive_flat_out(car)          # throttle pinned, never brakes
		main.call("_on_frame", f)
		if car.input_frame.brake > 0.0 and dir.phase == RaceDirector.Phase.RUNNING:
			braked += 1
		top = maxf(top, car.telemetry.speed_kmh)
		await physics_frame
		t += 1.0 / 60.0
	var done := dir.phase == RaceDirector.Phase.FINISHED
	_check(done, "%s: easy-mode beginner finishes" % track_id)
	var lap_ms := dir.final_ms()
	_check(car.telemetry.resets == 0, "%s: no reset" % track_id)
	if ControlPrefs.brake_level > 0:
		_check(car.telemetry.wall_hits == 0, "%s: clean assisted lap (%d wall hits)" % [track_id, car.telemetry.wall_hits])
		_check(braked > 30, "%s: the automatic brake did the braking (%d ticks)" % [track_id, braked])
	else:
		_check(car.telemetry.wall_hits >= 5 and braked == 0, "%s: comparison lap repeatedly hits the rail under full throttle" % track_id)
	notes.append("%s level %d, auto brake %s: %s in %.2f s, top %d km/h, brake %d ticks, wall hits %d" % [track_id, ControlPrefs.steer_level, ControlPrefs.brake_level, "finished" if done else "DNF", lap_ms / 1000.0, int(top), braked, car.telemetry.wall_hits])
	GhostRun.wipe(track_id, "gt")
	main.queue_free()
	await process_frame
	await process_frame
	return lap_ms
