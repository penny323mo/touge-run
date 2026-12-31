extends SceneTree
## Melco driving view, vertical plan and trackside angle.
func _initialize() -> void:
	if OS.get_environment("HK_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/"):
		quit(2)
		return
	shots.call_deferred()


func shots() -> void:
	var out := OS.get_environment("HK_PHOTO")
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
		var station := 4595. if not s.is_valid_float() else float(s)
		var d: float = float(main.get("lap_length")) - station if GameConfig.reverse else station
		car.reset_to_spawn(TrackBuilder.spawn_transform(road,d))
		camera.snap_to_target()
		camera.fov = camera.chase_fov(0.0)
		var centre := Vector3(778.,19.4,-1431.)
		var inbound := Vector3(-sin(.94),0.,-cos(.94))
		var cross_axis := Vector3(cos(.94),0.,-sin(.94))
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		if s == "plan":
			camera.set_orthogonal(33., .25, 950.)
			var mid := centre - inbound * 12.
			camera.look_at_from_position(mid + Vector3.UP*60.,mid,cross_axis)
		elif s == "nose":
			camera.set_orthogonal(27., .25, 950.)
			var mid := centre - inbound*1.5
			camera.look_at_from_position(mid+Vector3.UP*43.,mid,-inbound)
		elif s == "approach":
			camera.fov = 48.
			camera.look_at_from_position(centre+inbound*25.5+Vector3.UP*15.8-cross_axis*3.2,
				centre-inbound*12.-cross_axis*.4)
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
