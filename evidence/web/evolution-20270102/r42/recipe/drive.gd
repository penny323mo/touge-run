extends SceneTree
## Fixed-clock capture of the production chase camera. Drive from the grid,
## render just the selected passages and save every second physics frame.
## This is footage, not a measure of the display frame rate.

func _initialize() -> void:
	var dir := OS.get_environment("HARBOUR_FRAMES")
	if OS.get_environment("HK_TEST_PROFILE")!="isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME")+"/") or not DirAccess.dir_exists_absolute(dir):
		quit(2)
		return
	drive.call_deferred(dir)


func drive(dir: String) -> void:
	var args := OS.get_cmdline_user_args()
	SaveService.set_option("music",false)
	var target := OS.get_environment("FILM_COURSE")
	if target.is_empty():
		target = "TRK-16"
	if target not in ["TRK-15","TRK-16"]:
		quit(2)
		return
	GameConfig.track_id=target
	GameConfig.car_id=args[0]
	GameConfig.weather="" if args[1]=="clear" else args[1]
	GameConfig.time_of_day="night" if args[1]=="rain" else "day"
	GameConfig.reverse=args[2]=="rev"
	GameConfig.set_mode_index(0)
	CarCatalog.set_paint_index("gt",0)
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	seed(4100) # Match animated weather in paired fixed-clock captures.
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var road: TrackPath = main.get("track_path")
	var camera: Camera3D = main.get("camera")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var driver := PathDriver.new(road)
	driver.index=road.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls",false)
	var mode := args[3]
	if mode == "survey":
		driver.max_speed = 8.33
	var count := int(args[4])
	var starts := args.slice(5)
	var pedestrians := main.get_node_or_null("Track/HarbourWalk")
	var appearances := []
	var frames := []
	var section := 0
	var first := -1
	var within := 0
	root.set_canvas_cull_mask_bit(0,false)
	for layer in main.get_children():
		if layer is CanvasLayer:
			layer.visible=false
	for tick in range(60*750):
		var command := driver.drive(car)
		main.call("_on_frame",command)
		await physics_frame
		await process_frame
		var s := driver.progress()
		var start := float(starts[section])
		if director.phase==RaceDirector.Phase.RUNNING and director.elapsed>1.:
			RenderingServer.render_loop_enabled = s>=start-55.
			root.msaa_3d=Viewport.MSAA_4X
			root.scaling_3d_scale=1.
		if s>=start and director.phase==RaceDirector.Phase.RUNNING:
			if first<0:
				first=tick
				print("HARBOUR MOTION ",starts[section]," at ",s," time ",director.elapsed)
			if (tick-first)%2==0:
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				if shot.get_size()!=Vector2i(1584,732) or root.msaa_3d!=Viewport.MSAA_4X or root.scaling_3d_scale!=1.:
					quit(4)
					return
				if pedestrians != null:
					appearances.append(on_pavement(pedestrians, camera))
				var file := dir.path_join("%04d.png" % frames.size())
				if shot.save_png(file)!=OK:
					quit(3)
					return
				frames.append([frames.size(),tick,starts[section],s,car.telemetry.speed_kmh,
					str(car.global_transform),str(camera.global_transform),camera.fov,command.brake,str(car.body_transform()),FileAccess.get_sha256(file)])
				within+=1
				if within==count:
					section+=1
					if section==starts.size():
						break
					first=-1
					within=0
		if director.phase==RaceDirector.Phase.FINISHED:
			break
	RenderingServer.render_loop_enabled=true
	var meta := {"scene":BuildInfo.load_info(),"track":GameConfig.track_id,"car":GameConfig.car_id,
		"weather":GameConfig.weather,"time":GameConfig.time_of_day,"fps":30,"physics_hz":60,
		"control":[ControlPrefs.steer_level,ControlPrefs.brake_level],"paint":CarCatalog.paint_index("gt"),
		"size":str(root.size),"render_scale":root.scaling_3d_scale,"msaa":root.msaa_3d,
		"fields":["frame","tick","cut","progress_m","kmh","vehicle","camera","fov","brake","body","sha256"],
		"mode":mode,"reverse":GameConfig.reverse,"walkers":appearances,
		"samples":frames,"hits":car.telemetry.wall_hits,"resets":director.resets}
	var output := FileAccess.open(dir.path_join("run.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(meta)+"\n")
	output.close()
	var ok := frames.size()==count*starts.size() and car.telemetry.wall_hits==0 and director.resets==0
	print("HARBOUR MOVIE ",frames.size()," hits ",car.telemetry.wall_hits," resets ",director.resets," ok ",ok)
	for player in main.find_children("*","AudioStreamPlayer*",true,false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await process_frame
	var until := Time.get_ticks_msec()+600
	while Time.get_ticks_msec()<until:
		OS.delay_msec(20)
		await process_frame
	quit(0 if ok else 1)


## Geometric candidates, not a visibility claim. A kerb, shop or tree
## can occlude a projected position. Use the paired frames to check.
func on_pavement(group: Node3D, camera: Camera3D) -> Array:
	var actors := []
	for child in group.get_children():
		var batch := child as MultiMeshInstance3D
		if batch == null or not batch.is_visible_in_tree():
			continue
		for i in batch.multimesh.instance_count:
			var xform := batch.global_transform * batch.multimesh.get_instance_transform(i)
			var feet := xform.origin
			if camera.is_position_behind(feet):
				continue
			var a := camera.unproject_position(feet)
			var b := camera.unproject_position(feet + Vector3.UP * 1.70)
			if a.x < -20. or a.x > 1604. or a.y < 0. or b.y > 732.:
				continue
			var gait := batch.multimesh.get_instance_custom_data(i)
			actors.append([str(batch.name),i,snappedf(a.x,.01),snappedf(a.y,.01),
				snappedf(b.x,.01),snappedf(b.y,.01),snappedf(gait.r,.0001),
				snappedf(gait.g,.0001),snappedf(gait.a,.0001)])
	return actors
