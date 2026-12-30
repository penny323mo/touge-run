extends SceneTree
## Research only. Fresh filesystem profile and unmodified build, with a spec change on the scene instance.
const HZ := 60
const DT := 1.0 / HZ
const PROGRAMS := ["stock", "limit", "power"]

func _initialize() -> void:
	var folder := OS.get_environment("GUIA_SAMPLE_DIR")
	var scratch := OS.get_environment("TMPDIR").simplify_path()
	if not scratch.is_absolute_path() or not "/agent-tmp/TougeRun/" in scratch or OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or not (folder.simplify_path() + "/").begins_with(scratch + "/") or not OS.get_user_data_dir().begins_with(folder + "/") or Engine.physics_ticks_per_second != HZ:
		push_error("Needs an isolated external test profile and 60 Hz physics")
		quit(2)
		return
	call_deferred("measure")


func measure() -> void:
	var results := {"engine":Engine.get_version_info().string, "hz":HZ, "laps":[]}
	for opts in [[3,0,false],[5,5,false],[7,7,false],[5,5,true]]:
		for program: String in PROGRAMS:
			results.laps.append(await drive(program,opts[0],opts[1],opts[2]))
	var file := FileAccess.open("user://fleet.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(results)+"\n")
	file.close()
	quit()


func apply_tune(spec: CarSpec, program: String) -> void:
	if program == "limit":
		spec.max_speed = 300.0 / 3.6
	if program != "power":
		return
	var multiplier := spec.engine_accel / 9.6 # preserve the existing surface multiplier
	var nominal := 280.0 / 3.6
	spec.engine_accel = 8.65 * multiplier
	spec.max_speed = nominal
	spec.drag = (237.0 / nominal - spec.rolling_resistance) / (nominal * nominal)
	var curve := Curve.new()
	curve.bake_resolution = 241
	for i in 121:
		var x := float(i) / 120.0
		var y := minf(1.0,237.0 / (maxf(x * nominal,.5) * 8.65))
		curve.add_point(Vector2(x,y),0,0,Curve.TANGENT_LINEAR,Curve.TANGENT_LINEAR)
	spec.acceleration_curve = curve


func drive(program: String, steer: int, brake: int, wet: bool) -> Dictionary:
	GameConfig.track_id = "TRK-15"
	GameConfig.reverse = false
	GameConfig.time_of_day = "dusk"
	GameConfig.weather = "rain" if wet else "clear"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var path: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.max_speed = 100.0
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = steer
	ControlPrefs.brake_level = brake
	apply_tune(car.spec,program)
	main.call("_apply_controls",false)
	var rows := []
	var worst := 0
	var peak := 0.0
	var t100 := -1.0
	var result := {"model":program,"steer":steer,"brake":brake,"wet":wet,"engine_accel":car.spec.engine_accel,
		"drag":car.spec.drag,"brake_force":car.spec.brake_force,"lateral":car.spec.max_lateral_accel}
	for step in HZ * 350:
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		var prev := driver.index
		var command := driver.drive(car)
		main.call("_on_frame",command)
		worst = maxi(worst, absi(driver.index - prev))
		var s := driver.progress()
		var kmh := car.telemetry.speed_kmh
		if kmh >= 100.0 and t100 < 0:
			t100 = director.elapsed
		peak = maxf(kmh, peak)
		if s > 250.0 and s < 1830.0 and step % 3 == 0:
			rows.append([roundi(director.elapsed*1000.0),roundi(s),snappedf(kmh,.01),snappedf(car.input_frame.throttle,.01),
				snappedf(car.input_frame.brake,.01)])
		await physics_frame
		await process_frame
	result.merge({"max_kmh":peak,"t100":t100,"ms":director.final_ms(),"splits":Array(director.splits_ms),
		"hits":car.telemetry.wall_hits,"resets":director.resets,"max_step":worst,"valid":director.valid,
		"finish":director.phase==RaceDirector.Phase.FINISHED})
	print("LAP ", result)
	result.samples = rows
	main.queue_free()
	await process_frame
	return result
