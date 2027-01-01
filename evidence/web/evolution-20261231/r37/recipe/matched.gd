extends SceneTree
## Fixed-clock capture of a scripted drive from the real chase
## gameplay. No timing claims. Run in an empty profile at --fixed-fps 60.
const HZ := 60


func _initialize() -> void:
	var dir := OS.get_environment("GT_FRAMES")
	var home := OS.get_environment("HOME")
	if home.is_empty() or OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(home + "/") or Engine.physics_ticks_per_second != HZ or not DirAccess.dir_exists_absolute(dir):
		quit(2)
		return
	drive.call_deferred(dir)


func drive(dir: String) -> void:
	var args := OS.get_cmdline_user_args()
	SaveService.set_option("music", false)
	GameConfig.track_id = args[0]
	GameConfig.car_id = "gt"
	GameConfig.time_of_day = args[1]
	GameConfig.weather = "" if args[2] == "clear" else args[2]
	if GameConfig.time_of_day not in TrackTheme.TIMES or GameConfig.weather not in TrackTheme.WEATHERS:
		quit(2)
		return
	GameConfig.reverse = args[7] == "rev"
	GameConfig.set_mode_index(0)
	var tint := int(args[3])
	CarCatalog.set_paint_index("gt", tint)
	var start := float(args[4])
	var count := int(args[5])
	var stride := int(args[6])
	if args[0] not in ["TRK-15","TRK-16"] or args[7] not in ["fwd","rev"] or start<0 or stride<=0 or count<1:
		quit(2)
		return
	var main: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(main)
	await physics_frame
	while paused:
		await process_frame
	var road: TrackPath = main.get("track_path")
	var car: ArcadeCar = main.get("car")
	var director: RaceDirector = main.get("director")
	var camera: Camera3D = main.get("camera")
	var driver := PathDriver.new(road)
	driver.index = road.nearest_index(car.global_position)
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main,"_on_frame"))
	ControlPrefs.steer_level = 5
	ControlPrefs.brake_level = 5
	main.call("_apply_controls", false)
	var rows := []
	var step := -1
	var ok := true
	var transitions := []
	var previous := false
	for tick in (ceili(start) + ceili(count * stride / float(HZ)) + 12) * HZ:
		if director.phase == RaceDirector.Phase.RUNNING and director.elapsed >= start:
			step += 1
		var command := driver.drive(car)
		main.call("_on_frame", command)
		await physics_frame
		await process_frame
		root.msaa_3d = Viewport.MSAA_4X
		root.scaling_3d_scale = 1.
		if step < 0:
			continue
		var lit := car.brake_lights_on()
		if lit != previous:
			transitions.append([step, lit])
			previous = lit
		if step % stride:
			continue
		await RenderingServer.frame_post_draw
		var lamp := car.get_meta("tail_material") as StandardMaterial3D
		var trim := car.find_child("RearTrim", true, false) as MeshInstance3D
		var bound := trim != null and trim.get_active_material(1) == lamp
		var power := lamp.emission_energy_multiplier
		var rest := float(car.get_meta("tail_rest"))
		if not bound or not is_equal_approx(power, 1.95 if lit else rest):
			push_error("Rear lens and live pedal state diverged")
			ok = false
		var file := dir.path_join("%04d.png" % rows.size())
		var frame := root.get_texture().get_image()
		if frame.get_size()!=Vector2i(1584,732) or root.msaa_3d!=Viewport.MSAA_4X or not is_equal_approx(root.scaling_3d_scale,1.):
			push_error("Capture quality changed")
			quit(4)
			return
		if frame.save_png(file) != OK:
			quit(3)
			return
		rows.append([step, roundi(1000 * director.elapsed), driver.progress(), car.telemetry.speed_kmh,
			str(car.global_transform), str(car.body_transform()), str(camera.global_transform), camera.fov,
			command.brake, lit, power, bound, FileAccess.get_sha256(file)])
		if rows.size()%10==1:
			print("Rolling ",rows.size()," ",step," ",snappedf(driver.progress(),.1)," m, km/h ",snappedf(car.telemetry.speed_kmh,.1))
		if rows.size() == count:
			break
	var info := {"track":GameConfig.track_id,"time":GameConfig.time_of_day,"weather":GameConfig.weather,
		"build":BuildInfo.load_info(),"car":car.spec.car_id,"paint":CarCatalog.paint_index("gt"),"control":[5,5],"reverse":GameConfig.reverse,
		"start":start,"transitions":transitions,"physics_hz":HZ,"stride":stride,"size":str(root.size),
		"msaa":root.msaa_3d,"scale":root.scaling_3d_scale,"hits":car.telemetry.wall_hits,"resets":director.resets,
		"fields":["step","ms","road_m","kmh","car","body","camera","fov","brake","lit","power","bound","sha256"],
		"frames":rows}
	var receipt := FileAccess.open(dir.path_join("run.json"), FileAccess.WRITE)
	receipt.store_line(JSON.stringify(info))
	receipt.close()
	ok = ok and rows.size() == count and info.hits == 0 and info.resets == 0 and info.paint == tint
	print("GT CHASE ",info.track," ",rows.size()," ",transitions," hits ",info.hits," resets ",info.resets," match ",ok)
	for player in main.find_children("*", "AudioStreamPlayer*", true, false):
		if player.has_method("stop"):
			player.stop()
	main.queue_free()
	await process_frame
	var until := Time.get_ticks_msec() + 600
	while Time.get_ticks_msec() < until:
		OS.delay_msec(20)
		await process_frame
	quit(0 if ok else 1)
