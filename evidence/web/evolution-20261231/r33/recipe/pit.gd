extends SceneTree
## Photograph a live solo session on the Macau start straight. A separate
## tracking camera is used only by this shoot. It never moves the vehicle.
## Pass a car id, time of day and one or more distances in metres.
func _initialize() -> void:
	var dir := OS.get_environment("GARAGE_PHOTOS")
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/") or not DirAccess.dir_exists_absolute(dir):
		quit(2)
		return
	drive.call_deferred(dir)


func place(lens: Camera3D, car: ArcadeCar, side: float) -> void:
	var bike := car.spec.two_wheeler
	var kart := car.spec.car_id == "kart"
	var h := 0.72 if bike else (0.47 if kart else 0.103 * car.spec.length)
	var scale := maxf(car.spec.length, 3.25 if bike else 2.6)
	var look := car.global_transform * Vector3(0.0, h, -0.105 * scale)
	var offset := Vector3(side * 0.57, 0.11 if bike else 0.14, -0.82).normalized()
	lens.global_position = look + car.global_basis * offset * (scale * (1.82 if bike else 1.76))
	lens.look_at(look)
	lens.fov = 23.0


func drive(dir: String) -> void:
	var args := OS.get_cmdline_user_args()
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = args[0]
	GameConfig.weather = "clear"
	GameConfig.time_of_day = args[1]
	GameConfig.reverse = false
	GameConfig.set_mode_index(0)
	var cuts := args.slice(2)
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
	driver.max_speed = 100.0
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls", false)
	var chase := OS.get_environment("GARAGE_VIEW") == "chase"
	var lens := main.get("camera") as Camera3D
	if not chase:
		root.set_canvas_cull_mask_bit(0, false)
		for layer in main.get_children():
			if layer is CanvasLayer:
				layer.visible = false
		var extent := lens.far
		lens = Camera3D.new()
		lens.near = 0.10
		lens.far = extent
		main.add_child(lens)
		lens.current = true
	var shots := []
	var n := 0
	var start := float(cuts[n])
	for tick in range(60 * 65):
		var metres := driver.progress()
		if director.phase == RaceDirector.Phase.RUNNING and director.elapsed > 0.5:
			RenderingServer.render_loop_enabled = metres >= start - 12.0
			root.msaa_3d = Viewport.MSAA_4X
			root.scaling_3d_scale = 1.0
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
		if not chase:
			place(lens, car, -1.0 if n % 2 == 0 else 1.0)
		if driver.progress() >= start and director.phase == RaceDirector.Phase.RUNNING:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			var file := dir.path_join("%04d.webp" % int(start))
			if frame.save_webp(file, true, 0.94) != OK:
				quit(3)
				return
			shots.append({"name":file.get_file(), "tick":tick, "m":driver.progress(), "kmh":car.telemetry.speed_kmh,
				"vehicle":str(car.global_transform), "lens":str(lens.global_transform), "fov":lens.fov, "sha256":FileAccess.get_sha256(file)})
			n += 1
			if n == cuts.size():
				break
			start = float(cuts[n])
	RenderingServer.render_loop_enabled = true
	var data := {"view":"chase" if chase else "trackside", "track":GameConfig.track_id, "id":car.spec.car_id, "model":car.look.body, "controls":[5,5],
		"time":GameConfig.time_of_day, "weather":GameConfig.weather, "photos":shots, "msaa":root.msaa_3d,
		"resolution":str(root.size), "scale":root.scaling_3d_scale, "hits":car.telemetry.wall_hits, "resets":director.resets}
	var f := FileAccess.open(dir.path_join("photo.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data) + "\n")
	f.close()
	var ok := n == cuts.size() and car.spec.car_id == args[0] and car.telemetry.wall_hits == 0 and director.resets == 0
	print("PIT PHOTOS ", n, " ok ", ok)
	for player in main.find_children("*", "AudioStreamPlayer*", true, false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await process_frame
	var until := Time.get_ticks_msec() + 500
	while Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		await process_frame
	quit(0 if ok else 1)
