extends SceneTree
## Drive from the grid. Only draw the passage by the single fixed trackside
## camera. This is a physics comparison, not real-time performance evidence.

func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	race.call_deferred()


func race() -> void:
	var path_out := OS.get_environment("MELCO_FRAMES")
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.weather = "clear"
	GameConfig.time_of_day = "day"
	GameConfig.reverse = false
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	var road: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(road)
	driver.index = road.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls",false)
	var camera := Camera3D.new()
	main.add_child(camera)
	camera.fov = 47.
	camera.look_at_from_position(Vector3(776.86,21.18,-1430.87),Vector3(771.6,20.12,-1431.55))
	camera.current = true
	root.set_canvas_cull_mask_bit(0,false)
	var record := []
	var query := PhysicsRayQueryParameters3D.new()
	query.exclude = [car.get_rid()]
	query.collision_mask = car.collision_mask
	var space := car.get_world_3d().direct_space_state
	var next := 0
	var last := INF
	var peak := 0.
	var peak_frame := -1
	for tick in range(60*230):
		if director.phase == RaceDirector.Phase.RUNNING and director.elapsed > 1.0 and driver.progress() < 4575.:
			RenderingServer.render_loop_enabled = false
		var s := driver.progress()
		if s >= 4575.:
			RenderingServer.render_loop_enabled = true
			root.msaa_3d = Viewport.MSAA_4X
			root.scaling_3d_scale = 1.
			camera.current = true
			for node in main.get_children():
				if node is CanvasLayer:
					node.visible = false
		if s>=4586. and s<4604.:
			query.from = car.global_position + Vector3.UP*.36
			query.to = car.global_position - Vector3.UP*2.
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				quit(4)
				return
			var clearance := car.global_position.y-float(hit.position.y)
			var change := absf(clearance-last) if last != INF else 0.
			if change > peak:
				peak = change
				peak_frame = next
			last = clearance
			var img := root.get_texture().get_image()
			var file := path_out.path_join("%04d.png" % next)
			if img.save_png(file) != OK:
				quit(3)
				return
			record.append([next, tick, s, car.telemetry.speed_kmh, clearance, change, str(car.global_position), FileAccess.get_sha256(file)])
			next += 1
		if s>=4604.:
			break
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
	RenderingServer.render_loop_enabled = true
	var info := {"scene":BuildInfo.load_info(),"camera":str(camera.global_transform),"fov":camera.fov,"track":"TRK-15",
		"fps":60,"assist":[5,5],"car":"gt","time":"day","peak":peak,"peak_frame":peak_frame,
		"hits":car.telemetry.wall_hits,"resets":director.resets,
		"fields":["frame","tick","station_m","kmh","gap_m","step_m","position","sha256"],"samples":record}
	var log := FileAccess.open(path_out.path_join("contact.json"),FileAccess.WRITE)
	log.store_line(JSON.stringify(info,"  "))
	log.close()
	print("PASSAGE frames ",next," peak ",peak," frame ",peak_frame," hits ",car.telemetry.wall_hits)
	var ok := next>=32 and car.telemetry.wall_hits==0 and director.resets==0
	for player in main.find_children("*","AudioStreamPlayer*",true,false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	# --fixed-fps can run 25 frames in less than one wall-clock audio
	# block. Let the dummy mixer return the terminated playback handles.
	await process_frame
	var boundary := Time.get_ticks_msec()+600
	while Time.get_ticks_msec() < boundary:
		OS.delay_msec(20)
		await process_frame
	quit(0 if ok else 1)
