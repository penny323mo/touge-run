extends SceneTree
func _initialize() -> void:
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/"):
		quit(2)
		return
	_run.call_deferred()


func _run() -> void:
	SaveService.PATH = "user://garage-opponent-%d.json" % OS.get_process_id()
	GameConfig.query_applied = true
	GameConfig.online = false
	var args := OS.get_cmdline_user_args()
	GameConfig.track_id = args[0]
	GameConfig.reverse = "rev" in args
	GameConfig.weather = "rain" if "rain" in args else ""
	GameConfig.time_of_day = "night" if "rain" in args else "day"
	var fails := 0
	for def: Dictionary in CarCatalog.expansion():
		GameConfig.set_mode_index(2)
		GameConfig.car_id = def.id
		var expected := ContentPacks.other_car_id()
		var scene := load("res://game/scenes/boot/main.tscn") as PackedScene
		var game := scene.instantiate() as Node3D
		root.add_child(game)
		await physics_frame
		var rival := game.get("rival") as ArcadeCar
		var driver := game.get("rival_driver") as PathDriver
		var path := game.get("track_path") as TrackPath
		var last := 0
		var distance := 0.
		var amax := 0.
		var max_step := 0
		var finish := -1.
		(game.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(game, "_on_frame"))
		for tick in 60*950:
			game.call("_on_frame",VehicleInputFrame.make(0,0,0))
			await physics_frame
			await process_frame
			distance = path.distance_at(driver.index)
			if last>0:
				max_step = maxi(max_step,absi(last-driver.index))
			last = driver.index
			amax=maxf(amax,rival.state.speed()*3.6)
			finish=game.get("rival_finish_s")
			if finish > 0:break
		var passed := rival.spec.car_id == expected and finish > 0 and rival.telemetry.wall_hits == 0 and max_step <= 2
		print("OPPONENT ",def.id," ",expected," ",GameConfig.track_id," rev ", GameConfig.reverse, " ",GameConfig.weather, " seconds ",finish," speed ",amax," hits ",rival.telemetry.wall_hits," maxStep ",max_step," distance ",distance," passed ",passed)
		if not passed:fails+=1
		game.queue_free()
		await process_frame
		await process_frame
	print("OPPONENT failures ",fails)
	quit(0 if fails==0 else 1)
