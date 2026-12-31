extends SceneTree
## Godot Movie Writer capture of an actual flat-pedal launch. This proof uses
## a throwaway save with the music switch off, the normal HUD and chase rig.


func _initialize() -> void:
	var home := OS.get_environment("HOME")
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(home + "/") or Engine.physics_ticks_per_second != 60:
		quit(2)
		return
	run.call_deferred()


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := args[0]
	var duration := float(args[1])
	SaveService.set_option("music", false)
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = id
	GameConfig.time_of_day = "day"
	GameConfig.weather = "clear"
	GameConfig.reverse = false
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var road: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(road)
	driver.index = road.nearest_index(car.global_position)
	driver.max_speed = 100.
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	ControlPrefs.steer_level = 10
	ControlPrefs.brake_level = 10
	main.call("_apply_controls", false)
	var rows := []
	var mute := not (main.get("_music") as AudioStreamPlayer).playing
	for tick in range(60 * 45):
		main.call("_on_frame", driver.drive_flat_out(car))
		await physics_frame
		await process_frame
		root.msaa_3d = Viewport.MSAA_4X
		root.scaling_3d_scale = 1.0
		mute = mute and not (main.get("_music") as AudioStreamPlayer).playing
		if director.phase == RaceDirector.Phase.RUNNING:
			rows.append([Engine.get_process_frames(), roundi(director.elapsed * 1000), driver.progress(), car.telemetry.speed_kmh, car.state.gear])
			if director.elapsed >= duration:
				break
	var sample := {"track":GameConfig.track_id,"time":GameConfig.time_of_day,"weather":GameConfig.weather,
		"build":BuildInfo.load_info(),"car":car.spec.car_id,"control":[10,10],"pilot":"flat","msaa":root.msaa_3d,
		"size":str(root.size),"scale":root.scaling_3d_scale,"music_off":mute,"fps":60,"hits":car.telemetry.wall_hits,
		"resets":director.resets,"fields":["frame","time_ms","road_m","kmh","gear"],"frames":rows}
	var f := FileAccess.open(OS.get_environment("GARAGE_TICKS"),FileAccess.WRITE)
	f.store_string(JSON.stringify(sample) + "\n")
	f.close()
	var ok := mute and car.spec.car_id == id and director.elapsed >= duration and not car.telemetry.wall_hits and not director.resets
	print("LAUNCH ", id, " frames ", rows.size(), " s ", director.elapsed, " ok ", ok)
	for player in main.find_children("*","AudioStreamPlayer*",true,false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await process_frame
	for i in 12:
		await process_frame
	quit(0 if ok else 1)
