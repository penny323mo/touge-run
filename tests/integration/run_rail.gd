extends SceneTree
## Full GT on the actual start straight. Reproduce the same handbrake tap to either side,
## release the steering and hold the gas. Sample owned velocity after collision resolution.
var main: Node3D
var car: ArcadeCar
var failures: Array[String] = []
var runs: Array = []
var events: Array = []
var frame := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	GameConfig.query_applied = true
	GameConfig.track_id = "TRK-01"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	ControlPrefs.load_saved(true)
	ControlPrefs.steer_level = 3
	ControlPrefs.brake_level = 0
	ControlPrefs.drift_assist = true
	ControlPrefs.steer_sense = 1
	main = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	car = main.get("car")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	car.wall_hit.connect(func(impact: float) -> void: events.append([frame, snappedf(impact, 0.001)]))
	for side: int in [-1, 1]:
		for duration: int in [12, 18, 23, 26, 32, 60, 260]:
			await _tap(side, duration)
		for start: int in [143, 145, 147]:
			await _tap(side, 25, start)
		await _tap(side, 26, 144)
		await _tap(side, 28, 140)
	print("T2-RAIL %d cases, %d failures" % [runs.size(), failures.size()])
	for f in failures:
		print("FAIL ", f)
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		var report := {"failures": failures, "runs": runs, "hz": 60, "track": GameConfig.track_id,
			"fields": ["tick", "x_m", "kmh", "nose_deg", "slip_deg", "wall", "hits", "grind_load", "crash_s", "chain", "boost"]}
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify(report))
	main.queue_free()
	await process_frame
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _tap(side: int, duration: int, start: int = 141) -> void:
	main.call("restart_run")
	car.set_input(VehicleInputFrame.new())
	var director: RaceDirector = main.get("director")
	while director.input_locked():
		await physics_frame
	var start_hits := car.telemetry.wall_hits
	var first := -1
	var approach := 0.0
	var minimum := INF
	var after := 0.0
	var trace := []
	var steer_end := start + duration
	events = []
	var stopped := 0
	for tick in 381:
		frame = tick
		var turn := tick >= start and tick < steer_end
		var speed := car._vel.length() * 3.6
		main.call("_on_frame", VehicleInputFrame.make(side if turn else 0, 1, 0, turn))
		await physics_frame
		var post := car._vel.length() * 3.6
		if tick >= start:
			trace.append([tick, snappedf(car.position.x, 0.001), snappedf(post, 0.01),
				snappedf(rad_to_deg(car.state.heading), 0.01), snappedf(car.telemetry.slip_angle_deg, 0.01),
				car.is_on_wall(), car.telemetry.wall_hits - start_hits, snappedf(car._rail_load, 0.001),
				snappedf(car._crash_time, 0.001), int(main.get("drift_score").chain), car.telemetry.boost])
		if first < 0 and not events.is_empty():
			first = tick
			approach = speed
		if first >= 0:
			if car.scraping_wall() and (car.state.boost_time > 0.0 or int(main.get("drift_score").chain) > 0):
				failures.append("contact must cancel drift points and boost on tick %d" % tick)
			minimum = minf(minimum, post)
			if tick == first + 60:
				after = post
			if tick >= first + (180 if duration == 260 else 60):
				stopped = tick
				break
	if first < 0:
		minimum = 0.0
	var hits := car.telemetry.wall_hits - start_hits
	var name := "%s %d ticks" % ["left" if side < 0 else "right", duration]
	var summary := "%s from %d: impact %d, events %d, in %.2f, min %.2f, +1s %.2f, last %.2f" % [name, start,
		first, hits, approach, minimum, after, car._vel.length() * 3.6]
	print(summary)
	if duration <= 32:
		if first < 0 or hits != 1 or after < approach * 0.8:
			failures.append(summary)
	if duration == 260 and (first < 0 or stopped != first + 180 or stopped >= steer_end or car._vel.length() * 3.6 > 60):
		failures.append(summary)
	runs.append({"case": name, "start": start, "summary": summary, "events": events, "first": first, "release": steer_end,
		"approach": approach, "min": minimum, "after": after, "trace": trace})
