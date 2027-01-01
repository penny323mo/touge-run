extends SceneTree
## Diagnostic bark identification only. Never use as gameplay footage.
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
	# Diagnostic only, never a photographed result. Keep the native depth
	# buffer, cutouts and transforms. A second opposite colour rules out
	# tail lamps or neon being counted as bark. Only store the sample index.
	var woods := main.get_node("Track/HarbourTree")
	var map := (woods.get_child(0) as MultiMeshInstance3D).material_override as ShaderMaterial
	var shader := map.shader
	var original := shader.code
	if not original.contains("ALBEDO = result;"):
		push_error("Canopy shader marker missing")
		quit(1)
		return
	var paints := [Vector3(1.,0.,1.), Vector3(0.,1.,0.)]
	for s in args.slice(4):
		var d: float = float(main.get("lap_length")) - float(s) if GameConfig.reverse else float(s)
		car.reset_to_spawn(TrackBuilder.spawn_transform(road,d))
		camera.snap_to_target()
		camera.fov = camera.chase_fov(0.0)
		var shots := []
		for paint: Vector3 in paints:
			var replacement := "ALBEDO = mix(vec3%s,vec3(0.),leaf);" % str(paint)
			shader.code = original.replace("ALBEDO = result;", replacement)
			for k in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			shots.append(root.get_texture().get_image())
		var file_name := out.path_join("-".join(args.slice(0,4)) + "-" + s)
		var meta := {"camera":str(camera.global_transform),"fov":camera.fov,"car":str(car.global_transform),
			"road_m":d,"size":str(shots.front().get_size()),"msaa":root.msaa_3d,"scale":root.scaling_3d_scale,
			"track":GameConfig.track_id,"reverse":GameConfig.reverse,"time":GameConfig.time_of_day,
			"weather":GameConfig.weather,"scene":BuildInfo.load_info(),"usage":"diagnostic indices only"}
		for channel in 2:
			if shots[channel].save_png(file_name+"-id"+str(channel)+".png") != OK:
				quit(1)
				return
		FileAccess.open(file_name+".json",FileAccess.WRITE).store_string(JSON.stringify(meta,"  ")+"\n")
		print("ID PASS ",file_name.get_file())
	shader.code = original
	for player in main.find_children("*", "AudioStreamPlayer*", true, false):
		if player.has_method("stop"):
			player.stop()
	paused=false
	main.queue_free()
	await process_frame
	var until := Time.get_ticks_msec()+600
	while Time.get_ticks_msec()<until:
		OS.delay_msec(20)
		await process_frame
	quit()
