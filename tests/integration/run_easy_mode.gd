extends SceneTree
## T2 easy mode through the real scene, every course: with auto brake + strong steering assist on, a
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
		await _lap(String(def["id"]))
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


func _lap(track_id: String) -> void:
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
	_check(car.spec.assist_strength >= ControlPrefs.STEER_ASSIST_STRENGTH, "%s: strong steering assist applied to the car" % track_id)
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
	_check(car.telemetry.wall_hits == 0 and car.telemetry.resets == 0, "%s: no rail contact, no reset (%d hits, %d resets)" % [track_id, car.telemetry.wall_hits, car.telemetry.resets])
	_check(braked > 30, "%s: the automatic brake did the braking (%d ticks)" % [track_id, braked])
	notes.append("%s: %s in %.1f s, top %d km/h, auto-brake %d ticks, wall hits %d" % [track_id, "finished" if done else "DNF", dir.final_ms() / 1000.0, int(top), braked, car.telemetry.wall_hits])
	GhostRun.wipe(track_id, "gt")
	main.queue_free()
	await process_frame
	await process_frame
