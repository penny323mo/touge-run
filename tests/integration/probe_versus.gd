extends SceneTree
## Dev probe (not part of tools/test.sh): versus race on every course, player driven by the test
## autopilot at a given cornering budget. Prints who wins and by how much, and how tidy the rival was.
## godot --headless --fixed-fps 60 --path . --script tests/integration/probe_versus.gd -- <budget> [car] [track]

func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var budget := float(args[0]) if args.size() > 0 else 7.5
	var car_id := String(args[1]) if args.size() > 1 else "gt"
	for def: Dictionary in TrackCatalog.all():
		if args.size() > 2 and args[2] != "all" and def["id"] != args[2]:
			continue
		for rev: bool in [false, true]:
			SaveService.wipe()
			GameConfig.track_id = def["id"]
			GameConfig.car_id = car_id
			GameConfig.reverse = rev
			GameConfig.versus = int(args[3]) if args.size() > 3 else 2
			GameConfig.query_applied = true
			var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
			root.add_child(main)
			await physics_frame
			var car: ArcadeCar = main.get("car")
			var rival: ArcadeCar = main.get("rival")
			var dir: RaceDirector = main.get("director")
			(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
			var driver := PathDriver.new(main.get("track_path"))
			driver.index = driver.path.nearest_index(car.global_position)
			driver.lat_accel_budget = budget
			rival.wall_hit.connect(func(imp: float) -> void:
				var rd := main.get('rival_driver') as PathDriver
				var c := rival.get_last_slide_collision()
				print('   rival wall hit s=%.0f m t=%.1f impact %.1f lat %.2f v %.1f collider %s normal %s' % [rd.progress(), dir.elapsed, imp,
					float(main.call('_lateral', rival, rd.index)), rival.state.speed(), str(c.get_collider()) if c != null else '-', str(c.get_normal()) if c != null else '-']))
			var t := 0.0
			var min_gap := 1e9
			var max_gap := -1e9
			while t < 400.0 and dir.phase != RaceDirector.Phase.FINISHED:
				var f := driver.drive(car) if budget > 0.0 else VehicleInputFrame.new()
				main.call("_on_frame", f)
				await physics_frame
				await process_frame
				t += 1.0 / 60.0
				if dir.phase == RaceDirector.Phase.RUNNING:
					var g: float = main.call("rival_gap_m")
					min_gap = minf(min_gap, g)
					max_gap = maxf(max_gap, g)
				if budget <= 0.0 and float(main.get("rival_finish_s")) >= 0.0:
					break
			var hud: Hud = main.get("hud")
			print("%s %s  rival %-6s  player %.2f s  rival_finish %.2f  result %s  gap range %.0f..%.0f m  player hits %d  rival hits %d resets %d" % [
				def["id"], "R" if rev else "F", (main.get("rival_def") as Dictionary)["id"], dir.elapsed, float(main.get("rival_finish_s")),
				str(hud.results.get("versus", {})), min_gap, max_gap, car.telemetry.wall_hits, rival.telemetry.wall_hits, rival.telemetry.resets - 0])
			main.queue_free()
			await process_frame
			await process_frame
	quit(0)
