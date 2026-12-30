extends SceneTree
## Run with --fixed-fps 60 and a fresh disposable HOME. Tests stay outside the shipping game.
const HZ := 60
const DT := 1.0 / HZ
var failed := false

func _initialize() -> void:
	var folder := OS.get_environment("GUIA_SAMPLE_DIR")
	var scratch := OS.get_environment("TMPDIR").simplify_path()
	if not scratch.is_absolute_path() or not "/agent-tmp/TougeRun/" in scratch or OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or not (folder.simplify_path() + "/").begins_with(scratch + "/") or not OS.get_user_data_dir().begins_with(folder + "/") or Engine.physics_ticks_per_second != HZ:
		push_error("Needs an isolated external test profile and 60 Hz physics")
		quit(2)
		return
	call_deferred("measure")


func measure() -> void:
	var results := {"engine": Engine.get_version_info().string, "hz": HZ, "flat": [], "laps": []}
	for def: Dictionary in CarCatalog.all():
		results.flat.append(flat(def))
	for fast in [false, true]:
		for def: Dictionary in CarCatalog.all():
			results.laps.append(await drive(def.id, fast))
	var file := FileAccess.open("user://fleet.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results,"\t")+"\n")
	file.close()
	quit(1 if failed else 0)


func flat(def: Dictionary) -> Dictionary:
	var spec := CarCatalog.make_spec(def)
	var car := CarState.new()
	var frame := VehicleInputFrame.new()
	frame.throttle = 1.0
	var distance := 0.0
	var last := 0.0
	var values := {"id":def.id,"name":def.name,"curve":spec.max_speed * 3.6,"cap":spec.max_speed * spec.overspeed_cap * 3.6}
	var points := []
	for tick in HZ * 60:
		CarDynamics.step(car, spec, frame, DT)
		distance += car.v_fwd * DT
		var kmh := car.speed() * 3.6
		if tick % HZ == HZ - 1:
			points.append(snappedf(kmh,0.01))
		if kmh >= 100.0 and not values.has("to100_s"):
			values.to100_s = (tick + 1) * DT
		if distance >= 400.0 and not values.has("at400"):
			values.at400 = [kmh,(tick + 1) * DT]
		if tick + 1 == 59 * HZ:
			last = kmh
		if roundi(kmh) == 181 and not values.has("first181_m"):
			values.first181_m = distance
	values.kmh = car.speed() * 3.6
	values.delta = values.kmh - last
	values.points = points
	car = CarState.new()
	car.v_fwd = 100.0 / 3.6
	frame.throttle = 0.0
	frame.brake = 1.0
	distance = 0.0
	for tick in HZ * 10:
		CarDynamics.step(car, spec, frame, DT)
		distance += maxf(0.0, car.v_fwd) * DT
		if car.v_fwd < 0.001:
			values.stop100_m = distance
			break
	if absf(values.delta) > 0.01 or not values.has("stop100_m"):
		failed = true
	print("FLAT ",def.id," ",values.kmh," km/h")
	return values


func drive(id: String, fast: bool) -> Dictionary:
	GameConfig.track_id = "TRK-15"
	GameConfig.reverse = false
	GameConfig.time_of_day = "dusk"
	GameConfig.weather = "clear"
	GameConfig.car_id = id
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var path: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	if fast:
		driver.max_speed = 100.0 # Only the test driver's straight-line request, in m/s.
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var result := {"id":id, "straight_request":driver.max_speed, "steer":ControlPrefs.steer_level, "brake":ControlPrefs.brake_level}
	var records := []
	var worst := 0
	var peak := 0.0
	var streaks := [0,0]
	var longest := [0,0]
	var run_at := [-1.0,-1.0]
	for step in HZ * 350:
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		var prev := driver.index
		var input := driver.drive(car)
		main.call("_on_frame", input)
		worst = maxi(worst, absi(driver.index - prev))
		var s := driver.progress()
		var kmh := car.telemetry.speed_kmh
		peak = maxf(kmh, peak)
		if s > 250.0 and s < 1830.0:
			var area := 0 if s <= 1050.0 else 1
			if roundi(kmh) == 181 and input.throttle == 1.0 and input.brake == 0.0:
				streaks[area] += 1
				if run_at[area] == -1.0:
					run_at[area] = s
				longest[area] = maxi(longest[area], streaks[area])
			else:
				streaks[area] = 0
			if step % 6 == 0:
				records.append([roundi(director.elapsed*1000.0),roundi(s),snappedf(kmh,.01),snappedf(input.throttle,.01),snappedf(input.brake,.01)])
		await physics_frame
		await process_frame
	result.merge({"max_kmh":peak, "ms":director.final_ms(), "splits":Array(director.splits_ms),
		"hits":car.telemetry.wall_hits, "resets":director.resets, "max_step":worst, "valid":director.valid,
		"finish":director.phase==RaceDirector.Phase.FINISHED, "first181_m":run_at, "longest181_ticks":longest})
	if not result.finish or not result.valid or result.hits or result.resets or worst > 2 or result.splits.size() != 2 or result.brake != 0 or car.spec.car_id != id:
		failed = true
	print("LAP ", result)
	result.samples = records
	main.queue_free()
	await process_frame
	return result
