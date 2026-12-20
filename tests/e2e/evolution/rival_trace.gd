extends SceneTree
## Measure line changes on complete, uninterrupted races. No warps or overlaps.
var reports := []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveService.PATH = "user://touge_trace_headless.json"
	for track: String in ["TRK-01", "TRK-02", "TRK-04", "TRK-12"]:
		for level in [1, 2, 3]:
			await _run_race(track, level)
	SaveService.wipe()
	var file := FileAccess.open(OS.get_environment("TOUGE_TEST_JSON"), FileAccess.WRITE)
	file.store_string(JSON.stringify(reports, "  "))
	file.close()
	quit(0)


func _run_race(track: String, level: int) -> void:
	GameConfig.track_id = track
	GameConfig.car_id = "gt"
	GameConfig.reverse = track == "TRK-12"
	GameConfig.set_mode_index(level)
	GameConfig.query_applied = true
	change_scene_to_file("res://game/scenes/boot/main.tscn")
	await scene_changed
	var game := current_scene
	game.set("_run_counts", false)
	var path: TrackPath = game.get("track_path")
	var car: ArcadeCar = game.get("car")
	var rival: ArcadeCar = game.get("rival")
	var cpu: PathDriver = game.get("rival_driver")
	var director: RaceDirector = game.get("director")
	(game.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(game, "_on_frame"))
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 7.5
	var last_side := 0
	var last_change := -300
	var flips := []
	var overlap := 0
	var near := 0
	var ahead := 0
	var behind := 0
	var samples := []
	for tick in 9600:
		game.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		if director.phase != RaceDirector.Phase.RUNNING:
			continue
		var d := rival.global_position - car.global_position
		var lat := d.dot(car.global_basis.x)
		var lon := d.dot(-car.global_basis.z)
		if d.length_squared() < 144 and lon < 3.0:
			near += 1
			if tick % 12 == 0:
				samples.append([tick, snappedf(lat, 0.01), snappedf(lon, 0.01), snappedf(cpu.lane, 0.01)])
		if absf(lon) < 4.3 and absf(lat) < 1.95:
			overlap += 1
		if lon > 4.5:
			ahead += 1
		elif lon < -4.5:
			behind += 1
		if absf(cpu.lane) < 0.12:
			continue
		var side := int(signf(cpu.lane))
		if last_side != 0 and side != last_side:
			if tick - last_change < 30:
				flips.append(tick)
			last_change = tick
		last_side = side
	var report := {"course": track, "level": level, "done": director.phase == RaceDirector.Phase.FINISHED,
		"near": near, "overlap": overlap, "ahead": ahead, "behind": behind, "rapid_reversals": flips,
		"rival_hits": rival.telemetry.wall_hits, "rival_resets": rival.telemetry.resets}
	print("Trace ", report)
	report.samples = samples
	reports.append(report)
