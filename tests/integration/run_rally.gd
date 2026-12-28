extends SceneTree
## T2 endless rally through the real scene: road laid ahead and removed behind while the autopilot
## drives several kilometres, checkpoints top the clock up, a parked car runs out of time, the result
## card shows the distance, and retry gives the same stage again.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_rally.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _run() -> void:
	SaveService.wipe()
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = true                 # must be ignored by the rally
	GameConfig.set_mode_index(7)
	GameConfig.rally_seed = 4242
	GameConfig.query_applied = true
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var hud: Hud = main.get("hud")
	var stage: RallyStage = main.get("stage")
	var rules: RallyRules = main.get("rally")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var feed := func(f: VehicleInputFrame) -> void: main.call("_on_frame", f)
	_check(stage != null and rules != null and path == stage.path, "rally mode builds an endless stage")
	if stage == null:
		_finish(main)
		return
	_check(main.get("rival") == null and main.get("traffic") == null and main.get("ghost_play") == null and not bool(main.get("reverse")), "no rival, traffic, ghost or reverse in the rally")
	_check(path.length >= RallyStage.AHEAD_M and stage.chunks.size() >= 1, "road is laid ahead before the start (%.0f m, %d chunks)" % [path.length, stage.chunks.size()])
	var material: ShaderMaterial = main.get("_line_road")
	_check(material != null and hud.line_button.visible, "rally offers the shared racing line")
	var first_positions := path.positions.slice(0, 200)

	# 1. drive: the stage keeps coming, old chunks go, checkpoints pay out
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 7.0 * 0.9
	var t := 0.0
	var max_live := 0
	var min_ahead := INF
	var min_left := INF
	var fell := false
	var guided_after_gate := false
	while t < 170.0 and dir.phase != RaceDirector.Phase.FINISHED:
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		max_live = maxi(max_live, stage.chunks.size())
		if dir.phase == RaceDirector.Phase.RUNNING:
			if rules.gates >= 2 and material != null:
				var window: Vector4 = main.get("_line_window")
				guided_after_gate = guided_after_gate or (window.x > 500.0 and window.w > 0.0 and material.get_shader_parameter("guide") == window)
			min_ahead = minf(min_ahead, path.length - path.distance_at(driver.index))
			min_left = minf(min_left, rules.time_left)
		fell = fell or car.global_position.y < path.positions[driver.index].y - 3.0
	_check(dir.phase == RaceDirector.Phase.RUNNING, "a tidy drive is still going after %.0f s (clock %.1f s)" % [t, rules.time_left])
	_check(guided_after_gate, "line uses absolute stage distance across multiple sections")
	for chunk: Dictionary in stage.chunks:
		var mesh := chunk.node.get_node("Road") as MeshInstance3D
		var samples: PackedColorArray = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		_check(mesh.material_override == material and not samples.is_empty(), "streamed rally road carries guide data")
		if not samples.is_empty():
			_check(samples[0].g == 0.0 and samples[-1].g == 0.0, "line fades at straights on both sides of a join")
			var visible := false
			for sample in samples:
				visible = visible or (sample.g > .8 and absf(sample.r - .5) > .05)
			_check(visible, "streamed bends carry visible lateral guidance")
	_check(rules.distance_m > 3000.0, "covered well over 3 km (%.0f m)" % rules.distance_m)
	_check(stage.chunks_built >= 9 and max_live <= 6, "chunks are added ahead and removed behind (%d built, at most %d alive)" % [stage.chunks_built, max_live])
	_check(min_ahead > 300.0, "always plenty of road in front (least %.0f m)" % min_ahead)
	_check(not fell and car.telemetry.wall_hits <= 2, "the car stays on the road across every join (%d rail hits)" % car.telemetry.wall_hits)
	_check(rules.gates >= 7 and rules.gates == _gates_behind(stage, driver.index), "one checkpoint per section passed (%d)" % rules.gates)
	_check(not is_nan(hud.rally_left_s) and hud._route_pts.size() > 20, "HUD shows the clock and a local route map")
	_check(stage.get_child_count() <= 7, "old chunks are really gone from the scene (%d children)" % stage.get_child_count())
	notes.append("autopilot (budget 6.3) for %.0f s: %.2f km, %d checkpoints, clock never below %.1f s, %d chunks built, max %d alive, rail hits %d" % [t, rules.distance_m / 1000.0, rules.gates, min_left, stage.chunks_built, max_live, car.telemetry.wall_hits])
	hud.queue_redraw()
	await process_frame

	# 2. park: the clock runs out, the run ends, the distance is the result
	var d_stop := 0.0
	t = 0.0
	while t < RallyRules.MAX_S * 2.0 and dir.phase != RaceDirector.Phase.FINISHED:
		feed.call(VehicleInputFrame.make(0, 0, 0))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
	d_stop = rules.distance_m
	_check(dir.phase == RaceDirector.Phase.FINISHED and rules.over, "parked: time runs out and the run ends")
	await process_frame
	var res: Dictionary = hud.results.get("rally", {})
	_check(not res.is_empty() and absi(int(res["distance_m"]) - int(d_stop)) <= 1 and bool(res["new_best"]) and int(res["seed"]) == 4242, "result card: distance, new best, stage number (%s)" % str(res))
	_check(SaveService.number("rally_best_m", 0) == int(res.get("distance_m", -1)) and SaveService.best_ms("RALLY", "gt") == 0, "best distance saved; no lap time recorded")
	hud.queue_redraw()
	await process_frame

	# 3. retry: the same stage from the start
	main.call("restart_run")
	await physics_frame
	await process_frame
	var same := path.count() >= 200
	for i in mini(200, path.count()):
		same = same and path.positions[i].is_equal_approx(first_positions[i])
	_check(same, "retry lays the same stage again")
	_check(not rules.over and rules.gates == 0 and is_equal_approx(rules.time_left, RallyRules.START_S) and hud.results.is_empty(), "retry: clock, checkpoints and result cleared")
	_check(car.global_position.distance_to(path.positions[11]) < 3.0 and dir.phase == RaceDirector.Phase.COUNTDOWN and is_inf(dir.finish_s), "car back on the start line, countdown running, still no finish line")
	for i in 240:
		feed.call(driver.drive(car))
		await physics_frame
		await process_frame
	_check(car.global_position.y > path.positions[0].y - 2.0, "the rebuilt road holds the car")
	_check(String((main.get("track_def") as Dictionary)["theme"]) == "rally" and is_equal_approx(rules.pace, 1.0), "stage 4242 is a woods stage at reference pace")
	# An autopilot practice run can travel farther without earning a personal record.
	var saved_best := SaveService.number("rally_best_m", 0)
	main.set("_auto", PathDriver.new(path))
	main.call("restart_run")
	dir.update(RaceDirector.COUNTDOWN_S + 0.1, 0.0)
	rules.distance_m = saved_best + 1234.0
	dir.abort()
	var practice: Dictionary = hud.results["rally"]
	_check(int(practice["distance_m"]) > saved_best and not practice["new_best"] and int(practice["best_m"]) == saved_best, "practice result keeps the previous best")
	_check(SaveService.number("rally_best_m", 0) == saved_best, "autopilot rally leaves the saved distance alone")
	GameConfig.start_daily("2026-12-02", "1000", "21000")
	main.queue_free()
	await process_frame
	main = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	dir = main.get("director")
	rules = main.get("rally")
	var invited_hud := main.get("hud") as Hud
	main.call("_update_rally", 0.0, 22.0, false)
	_check(invited_hud.rally_split == Loc.t("FIRST CHECKPOINT AHEAD"), "first checkpoint has not been reached")
	rules.pass_gate(500, 20500)
	main.call("_update_rally", 0.0, 522.0, false)
	_check(invited_hud.rally_split == Hud.split_gap(1, -500), "live checkpoint gap uses the friend's same gate")
	rules.distance_m = 1234.0
	dir.update(4.0, 22.0)
	dir.abort()
	_check(SaveService.number("daily_rally_2026-12-02", 0) == 1234 and SaveService.number("rally_best_m", 0) == saved_best, "daily distance is saved independently of free rally")
	var daily_hud := main.get("hud") as Hud
	_check(daily_hud.rally_target_m == 1000 and daily_hud.results.rally.target_m == 1000 and daily_hud.results.rally.distance_m == 1234, "result compares the run to the invited target")
	main.call("restart_run")
	_check(rules.checkpoint_ms.is_empty() and GameConfig.daily_splits.size() == 1, "rematch resets own clock only")
	_check((main.get("stage") as RallyStage).stage_seed == 20261202 and (main.get("car_def") as Dictionary).id == GameConfig.car_id, "daily retry retains date, course and car")
	main.call("restart_run")
	dir.update(4.0, 22.0)
	rules.distance_m = 500.0
	dir.abort()
	_check(daily_hud.results.rally.best_m == 1234 and daily_hud.results.rally.target_m == 1000 and daily_hud.results.rally.distance_m == 500, "shorter retry keeps the personal best and the friend's target distinct")
	GameConfig.clear_daily()
	main.queue_free()
	await process_frame
	await physics_frame
	# 4. the other looks: each one builds, is drivable and keeps a tidy driver on the clock
	for pair: Array in [[4241, "rally_snow"], [4243, "rally_night"], [4240, "rally_dusk"]]:
		main = await _look_run(int(pair[0]), String(pair[1]))
		main.queue_free()
		await process_frame
		await physics_frame
	SaveService.wipe()
	GameConfig.set_mode_index(0)
	GameConfig.reverse = false
	GameConfig.rally_seed = 0
	_finish(null)


func _look_run(seed_value: int, look: String) -> Node3D:
	GameConfig.set_mode_index(7)
	GameConfig.rally_seed = seed_value
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	var rules: RallyRules = main.get("rally")
	var theme: Dictionary = main.get("theme")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	_check(String((main.get("track_def") as Dictionary)["theme"]) == look, "stage %d is a %s stage" % [seed_value, look])
	_check(float(theme["paint"]) == 0.0, "%s: still an unmarked road" % look)
	if look == "rally_snow":
		_check(rules.pace < 0.97 and float(theme["frost"]) > 0.0 and main.get("_snowfall") != null, "snow stage: slippery, snowing, checkpoints pay more (pace %.2f)" % rules.pace)
	if look == "rally_dusk":
		var sky := (main.get("world_env") as Environment).sky.sky_material as ShaderMaterial
		var sun := main.get("sun") as DirectionalLight3D
		_check(sky != null and (sky.get_shader_parameter("to_sun") as Vector3).is_equal_approx(sun.global_basis.z), "the visible sunset matches the light casting the shadows")
	if look == "rally_night":
		var beam := car.visual_root.get_node_or_null("Headlight") as SpotLight3D
		_check(bool(theme["headlight"]) and beam != null, "night stage has a real headlight")
		if beam != null:
			_check(beam.spot_range >= 70.0 and beam.spot_attenuation < 0.5 and beam.spot_angle_attenuation < 1.0, "night beam has reach and a soft edge")
		var env: Environment = main.get("world_env")
		_check(env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and env.ambient_light_sky_contribution == 0.0, "night fill is independent of the dusk panorama")
		main.call("set_quality_low", true)
		var road := main.get_node("Track/Chunk0/Road") as MeshInstance3D
		var mat := road.material_override as ShaderMaterial
		_check(not env.glow_enabled and is_zero_approx(float(mat.get_shader_parameter("shade_strength"))), "low quality keeps headlit roads clear of leaf shadows")
		main.call("set_quality_low", false)
		_check(env.glow_enabled and not bool(main.get("shadows_on")), "back to automatic quality preserves the night preset")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	driver.lat_accel_budget = 7.0 * float(theme["grip"])
	var t := 0.0
	var min_left := INF
	var fell := false
	var guided_after_gate := false
	while t < 100.0 and dir.phase != RaceDirector.Phase.FINISHED:
		main.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
		t += 1.0 / 60.0
		if dir.phase == RaceDirector.Phase.RUNNING:
			min_left = minf(min_left, rules.time_left)
		fell = fell or car.global_position.y < path.positions[driver.index].y - 3.0
	_check(dir.phase == RaceDirector.Phase.RUNNING and not fell and car.telemetry.wall_hits <= 2, "%s: a tidy drive is still going after %.0f s (clock %.1f s, rail hits %d)" % [look, t, rules.time_left, car.telemetry.wall_hits])
	_check(min_left > 12.0, "%s: the clock stays fair (never below %.1f s)" % [look, min_left])
	notes.append("%s (stage %d): %.2f km in %.0f s, %d checkpoints, clock never below %.1f s, rail hits %d" % [look, seed_value, rules.distance_m / 1000.0, t, rules.gates, min_left, car.telemetry.wall_hits])
	return main


## Checkpoints laid so far that the car has gone through.
func _gates_behind(stage: RallyStage, index: int) -> int:
	var n := 0
	for g: int in stage.gates:
		if g <= index:
			n += 1
	return n


func _finish(main: Node) -> void:
	var ok := fails.is_empty()
	print("%s  rally_endless" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-RALLY SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	if main != null:
		main.queue_free()
	await process_frame
	quit(0 if ok else 1)
