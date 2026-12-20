extends SceneTree
## Physical GT on the first right of TRK-01. The thumb starts the slide, then
## feeds back a little steering. Leave another half second to catch late hits.
var runs: Array = []
var failures: Array[String] = []
var main: Node3D
var car: ArcadeCar
var path: TrackPath
var flow: CornerFlow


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
	path = main.get("track_path")
	flow = main.get("_flow")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	for start: int in [352, 358, 364, 370]:
		for duration: int in [19, 23, 26]:
			for lock: float in [0.025, 0.05, 0.08, 0.11]:
				await _drive(start, duration, lock)
	var received := runs.filter(func(row: Dictionary) -> bool: return row.accepted).size()
	if received < 12 or runs.size() - received < 12:
		failures.append("insufficient variety in the physical samples")
	print("T2-EXIT %d cases, %d drift awards, %d failures" % [runs.size(), received, failures.size()])
	for reason in failures:
		print("FAIL ", reason)
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"cases": runs, "failures": failures}, "  "))
	main.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)


func _drive(start: int, duration: int, lock: float) -> void:
	main.call("restart_run")
	var director: RaceDirector = main.get("director")
	director.start(path.length, 22.0, false)
	var hits := car.telemetry.wall_hits
	var gate := -1
	var impact := -1
	var peak := 0.0
	if flow.best != 0 or flow.chain != 0:
		failures.append("restart retained a previous chain")
	for tick in 558:
		var hand := tick >= start and tick < start + duration
		var steer := lock if tick >= start + duration + 12 and tick < 465 else 0.0
		var gas := 1.0 if tick < 210 or tick > 444 or hand else 0.0
		main.call("_on_frame", VehicleInputFrame.make(0.38 if hand else steer, gas, 0.0, hand))
		await physics_frame
		peak = maxf(peak, absf(car.telemetry.slip_angle_deg))
		if flow._next == 1 and gate < 0:
			gate = tick
		if car.scraping_wall() and impact < 0:
			impact = tick
		if gate >= 0 and tick - gate >= 31:
			break
	var clear := car.telemetry.wall_hits == hits and impact < 0
	var accepted := flow.slides == 1 and flow.clean == 0 and flow.best == 1
	var row := {"start_tick": start, "hold_ticks": duration, "return_lock": lock, "exit_tick": gate,
		"impact_tick": impact, "peak_slip": peak, "clear": clear, "accepted": accepted, "exit_kmh": flow.kmh}
	runs.append(row)
	if gate < 0 or peak < 8.0 or accepted != clear or (not clear and flow.best > 0):
		failures.append(str(row))
