extends SceneTree
## Fixed survey views in the real race scene. No camera overlays or HUD.
func _initialize() -> void:
	if OS.get_environment("SHUTO_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	shots.call_deferred()


func shots() -> void:
	var out := OS.get_environment("SHUTO_PHOTO")
	var args := OS.get_cmdline_user_args()
	GameConfig.track_id = args[0]
	GameConfig.car_id = "gt"
	GameConfig.time_of_day = args[1]
	GameConfig.weather = args[2]
	GameConfig.reverse = args[3] == "rev"
	GameConfig.set_mode_index(0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	while paused:
		await process_frame
	await process_frame
	paused = true
	main.process_mode = Node.PROCESS_MODE_DISABLED
	root.set_canvas_cull_mask_bit(0, false)
	for node in main.get_children():
		if node is CanvasLayer:
			node.visible = false
	var car: ArcadeCar = main.get("car")
	var camera: ChaseCamera = main.get("camera")
	var road: TrackPath = main.get("track_path")
	root.msaa_3d = Viewport.MSAA_4X
	root.scaling_3d_scale = 1.0
	for s in args.slice(4):
		var d: float = float(main.get("lap_length")) - float(s) if GameConfig.reverse else float(s)
		car.reset_to_spawn(TrackBuilder.spawn_transform(road,d))
		# A frozen test camera normally leaves weather at the starting
		# grid. Resolve the real tunnel cover, reflections and headlights
		# at this physical bay before holding either side of a comparison.
		var ramp := GameConfig.track_id=="TRK-18"
		if ramp:
			main.set("_progress_index",road.index_at(d))
			paused = false
			for k in 24:
				main.call("_update_run",1./60.)
			paused = true
		camera.snap_to_target()
		camera.fov = camera.chase_fov(0.0)
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var result := root.get_texture().get_image()
		var filename := out.path_join("-".join(args.slice(0,4)) + "-" + s)
		if result.save_png(filename + ".png") != OK:
			quit(1)
			return
		var meta := {"camera":str(camera.global_transform),"fov":camera.fov,"car":str(car.global_transform),
			"road_m":d,"sample":road.index_at(d),"hash":FileAccess.get_sha256(filename+".png"),
			"size":str(result.get_size()),"msaa":root.msaa_3d,"scale":root.scaling_3d_scale,
			"scene":BuildInfo.load_info(),"track":GameConfig.track_id,"reverse":GameConfig.reverse,
			"time":GameConfig.time_of_day,"weather":GameConfig.weather}
		if ramp:
			meta["shelter"] = main.get("_sheltered")
			var coats: Array = car.get("_coats")
			if not coats.is_empty():
				var coat := coats[0] as ShaderMaterial
				var probe = coat.get_shader_parameter("c1_chainage")
				if probe != null:
					meta["station_m"] = probe
					meta["dome_grid"] = str(coat.get_shader_parameter("dome_grid"))
					meta["pitch_m"] = coat.get_shader_parameter("guia_pitch")
					meta["road_right"] = str(coat.get_shader_parameter("road_right"))
					meta["cover"] = car.sun_cover
					if absf(probe-float(s))>1.02 or coat.get_shader_parameter("guia_domes")==null:
						push_error("C1 reflection at wrong physical point")
						quit(1)
						return
		var file := FileAccess.open(filename + ".json",FileAccess.WRITE)
		file.store_line(JSON.stringify(meta,"  "))
		file.close()
		print("CAPTURE ",filename.get_file()," ",result.get_size()," ",camera.global_position)
	for player in main.find_children("*", "AudioStreamPlayer*", true, false):
		if player.has_method("stop"):
			player.stop()
	paused=false
	main.queue_free()
	await create_timer(.32, true).timeout
	quit()
