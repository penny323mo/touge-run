extends SceneTree
## Native fixed-clock drive. Only the input provider and the capture interval
## are replaced. No teleports, hidden HUD, edited time or modified race logic.
const HZ := 60
const SIZE := Vector2i(1584,732)
const SHOTS := [280.,200.,150.,117.,94.,74.,60.,48.,39.,32.,24.,16.,8.]


func _initialize() -> void:
	var path := OS.get_environment("HOME")
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or path.is_empty() or not OS.get_user_data_dir().begins_with(path+"/") or Engine.physics_ticks_per_second != HZ:
		quit(2)
		return
	_drive.call_deferred()


func _drive() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=5 or args[0] not in ["TRK-15","TRK-16"] or args[1] not in ["fwd","rev"] or not args[4].is_absolute_path() or not DirAccess.dir_exists_absolute(args[4]):
		quit(2)
		return
	SaveService.set_option("music",false)
	GameConfig.track_id = args[0]
	GameConfig.car_id = "gt"
	GameConfig.reverse = args[1]=="rev"
	GameConfig.time_of_day = args[2]
	GameConfig.weather = "" if args[3] == "clear" else args[3]
	GameConfig.set_mode_index(0)
	if GameConfig.time_of_day not in TrackTheme.TIMES or GameConfig.weather not in TrackTheme.WEATHERS:
		quit(2)
		return
	CarCatalog.set_paint_index("gt",0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var car: ArcadeCar = main.get("car")
	var road: TrackPath = main.get("track_path")
	var director: RaceDirector = main.get("director")
	var camera: Camera3D = main.get("camera")
	var driver := PathDriver.new(road)
	driver.index = road.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls",false)
	var frames := []
	var recorder := HashingContext.new()
	recorder.start(HashingContext.HASH_SHA256)
	var peak := 0.
	var ticks := 0
	var next := 0
	var draw := DisplayServer.get_name()!="headless"
	for tick in (HZ*460):
		if director.phase == RaceDirector.Phase.FINISHED:
			break
		var cmd := driver.drive(car)
		main.call("_on_frame",cmd)
		await physics_frame
		await process_frame
		if draw:
			root.msaa_3d = Viewport.MSAA_4X
			root.scaling_3d_scale = 1.
		if director.phase == RaceDirector.Phase.COUNTDOWN:
			continue
		var pose := car.global_transform
		var v := car.telemetry.speed_kmh
		peak = maxf(peak,v)
		var sample := PackedFloat64Array([tick,driver.progress(),director.elapsed,
			cmd.steer,cmd.throttle,cmd.brake,int(cmd.drift),int(cmd.reset),int(cmd.pause),
			pose.origin.x,pose.origin.y,pose.origin.z,
			pose.basis.x.x,pose.basis.x.y,pose.basis.x.z,
			pose.basis.y.x,pose.basis.y.y,pose.basis.y.z,
			pose.basis.z.x,pose.basis.z.y,pose.basis.z.z,
			v,int(car.brake_lights_on()),car.telemetry.wall_hits,director.resets])
		recorder.update(sample.to_byte_array())
		ticks += 1
		if tick%1800==0:
			print("DRIVE ",tick," ",roundi(driver.progress())," ",roundi(v))
		if not draw or next>=SHOTS.size() or director.finish_s-driver.progress()>SHOTS[next]:
			continue
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var file := args[4].path_join("%03d.png"%int(SHOTS[next]))
		if image.get_size()!=SIZE or root.msaa_3d!=Viewport.MSAA_4X or root.scaling_3d_scale!=1. or image.save_png(file)!=OK:
			quit(3)
			return
		frames.append({"name":file.get_file(),"camera":str(camera.global_transform),"fov":camera.fov,
			"tick":tick,"elapsed":director.elapsed,"s":driver.progress(),"v":v,"hash":FileAccess.get_sha256(file)})
		next += 1
	var passed := director.phase==RaceDirector.Phase.FINISHED and director.valid and car.telemetry.wall_hits==0 and director.resets==0
	var info := {"track":GameConfig.track_id,"reverse":GameConfig.reverse,"car":car.spec.car_id,"paint":CarCatalog.paint_index("gt"),
		"assistance":[5,5],"time":GameConfig.time_of_day,"weather":GameConfig.weather,
		"build":BuildInfo.load_info(),"ms":director.final_ms(),"splits":Array(director.splits_ms),"valid":director.valid,
		"hits":car.telemetry.wall_hits,"resets":director.resets,"finish_s":director.finish_s,"peak_kmh":peak,
		"physics_hz":HZ,"ticks":ticks,"trace_sha256":recorder.finish().hex_encode(),"frames":frames,
		"finished":director.phase==RaceDirector.Phase.FINISHED,"pass":passed}
	var record := FileAccess.open(args[4].path_join("result.json"),FileAccess.WRITE)
	record.store_line(JSON.stringify(info,"  "))
	record.close()
	print("FINISH ",GameConfig.track_id," ",director.final_ms()," ms, frames ",frames.size()," pass ",passed)
	for player in main.find_children("*","AudioStreamPlayer*",true,false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await process_frame
	# Fixed simulation time can run faster than the dummy mixer. Let
	# AudioServer drain its retained playbacks in actual wall time.
	var until := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		await process_frame
	quit(0 if passed and (not draw or frames.size()==SHOTS.size()) else 1)
