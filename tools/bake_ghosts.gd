extends SceneTree
## Bakes one "pace" ghost: the grip autopilot drives the real scene start to finish and the recorded
## run is stored under game/resources/ghosts/. One track + direction per process:
##   GHOST_TRACK=TRK-01 GHOST_DIR=fwd godot --headless --fixed-fps 60 --path . --script tools/bake_ghosts.gd

func _initialize() -> void:
	_run()


func _run() -> void:
	var track := OS.get_environment("GHOST_TRACK")
	var rev := OS.get_environment("GHOST_DIR") == "rev"
	var def := TrackCatalog.get_def(track)
	var key := TrackCatalog.run_key(def, rev)
	SaveService.wipe()
	GhostRun.wipe(key, "gt")
	GameConfig.track_id = track
	GameConfig.car_id = "gt"
	GameConfig.reverse = rev
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	var t := 0.0
	# The complete Twisk climb and descent needs more than seven minutes.
	var timeout := maxf(330.0, path.length / 15.0)
	while t < timeout and dir.phase != RaceDirector.Phase.FINISHED:
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
	var ghost: GhostRun = main.get("ghost_play")
	var ok := dir.phase == RaceDirector.Phase.FINISHED and ghost != null and car.telemetry.wall_hits == 0
	if ok:
		var res := GhostData.new()
		res.data = ghost.data
		res.time_ms = dir.final_ms()
		ok = ResourceSaver.save(res, "res://game/resources/ghosts/%s.res" % key.to_lower()) == OK
	print("%s  ghost %s  time %s  samples %d  wall hits %d" % ["BAKED" if ok else "FAILED", key,
		SaveService.format_ms(dir.final_ms()), ghost.count() if ghost != null else 0, car.telemetry.wall_hits])
	SaveService.wipe()
	GhostRun.wipe(key, "gt")
	main.queue_free()
	await process_frame
	quit(0 if ok else 1)
