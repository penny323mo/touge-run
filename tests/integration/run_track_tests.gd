extends SceneTree
## T2 track end-to-end: EVERY track in TrackCatalog driven start->finish by PathDriver (headless, real
## physics), plus rail containment and wedge-recovery on TRK-01.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_track_tests.gd

var results: Array = []
var failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	for def: Dictionary in TrackCatalog.all():
		await _track(def, false)
		await _track(def, true)
	for car_id: String in ["coupe", "muscle", "sedan", "tofu"]:
		await _car_lap(car_id)
	# the newer courses with the other bodies too (tight hairpins / flat-out sweepers)
	await _car_lap("coupe", "TRK-05")
	await _car_lap("muscle", "TRK-06")
	await _car_lap("sedan", "TRK-06")
	await _car_lap("tofu", "TRK-05")
	print("\nT2-TRACK SUMMARY: %d PASS / %d RUN / %d FAIL" % [results.size() - failed, results.size(), failed])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"total": results.size(), "failed": failed, "results": results}, "  "))
	quit(1 if failed > 0 else 0)


func _track(def: Dictionary, rev: bool) -> void:
	GameConfig.track_id = def["id"]
	GameConfig.reverse = rev
	GameConfig.car_id = "gt"
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	var theme: Dictionary = main.get("theme")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var fails: Array = []
	var notes: Array = []

	for i in 60:
		car.set_input(VehicleInputFrame.new())
		await physics_frame
	var i0 := path.nearest_index(car.global_position)
	if not car.is_on_floor(): fails.append("not on floor at spawn")
	if absf(car.global_position.y - path.positions[i0].y) > 0.3: fails.append("spawn height off road by %.2f" % (car.global_position.y - path.positions[i0].y))

	var driver := PathDriver.new(path)
	driver.index = i0
	driver.lat_accel_budget = 7.5 * float(theme["grip"])
	driver.brake_decel = 6.5 * float(theme["grip"])
	var finish_s := path.length - 40.0
	var t := 0.0
	var max_dev := 0.0
	var max_below := 0.0
	var air := 0
	var top := 0.0
	var stuck_t := 0.0
	var finished := false
	while t < 300.0:
		car.set_input(driver.drive(car))
		await physics_frame
		t += 1.0 / 60.0
		var i := driver.index
		var d := car.global_position - path.positions[i]
		max_dev = maxf(max_dev, absf(d.dot(path.right(i))))
		max_below = maxf(max_below, path.positions[i].y - car.global_position.y)
		if not car.is_on_floor(): air += 1
		top = maxf(top, car.telemetry.speed_kmh)
		stuck_t = stuck_t + 1.0 / 60.0 if car.state.speed() < 1.0 else 0.0
		if stuck_t > 5.0:
			fails.append("stuck at s=%.0f m" % driver.progress())
			break
		if driver.progress() >= finish_s:
			finished = true
			break
	notes.append("finished=%s time=%.1f s, avg %.0f km/h, top %.0f km/h, max lateral dev %.2f m, wall hits %d, airborne frames %d, max below road %.2f m, grip %.2f" % [
		finished, t, (finish_s - path.distance_at(i0)) / t * 3.6, top, max_dev, car.telemetry.wall_hits, air, max_below, float(theme["grip"])])
	if not finished: fails.append("did not reach finish (s=%.0f / %.0f)" % [driver.progress(), finish_s])
	if finished and bool(def.get("circuit", false)):
		# past the flag the game brings the car to rest by itself; on a circuit the lap carries on round
		# with no wall at the end, so nothing else would stop it
		for k in 420:
			car.set_input(VehicleInputFrame.new())
			await physics_frame
		notes.append("7 s after the flag: %.1f km/h" % car.telemetry.speed_kmh)
		if car.state.speed() > 1.5: fails.append("circuit: car still rolling at %.0f km/h 7 s after the flag" % car.telemetry.speed_kmh)
	if t < 50.0 or t > 240.0: fails.append("run time %.1f s outside 50..240 s" % t)
	if max_below > 1.5: fails.append("fell through road")
	if car.telemetry.resets > 0: fails.append("fell out of world (auto reset)")
	if max_dev > 4.4: fails.append("left the road corridor")
	if car.telemetry.wall_hits > 3: fails.append("autopilot hit walls %d times" % car.telemetry.wall_hits)

	if def["id"] == "TRK-01" and not rev:
		# rail containment at speed on the long straight
		car.reset_to_spawn(path.transform_at(1150.0, 0.0, 0.05))
		var hits0 := car.telemetry.wall_hits
		var worst := 0.0
		for k in 60 * 6:
			car.set_input(VehicleInputFrame.make(0.5 if k < 150 else -0.5, 1.0, 0.0))
			await physics_frame
			var j := path.nearest_index(car.global_position)
			worst = maxf(worst, absf((car.global_position - path.positions[j]).dot(path.right(j))))
		notes.append("rail test: wall hits %d, worst lateral %.2f m (rail at %.2f)" % [car.telemetry.wall_hits - hits0, worst, TrackBuilder.RAIL_OFFSET])
		if car.telemetry.wall_hits == hits0: fails.append("rail never hit")
		if worst > TrackBuilder.RAIL_OFFSET: fails.append("car centre passed the rail")
		# wedged nose-first into the outside rail of hairpin 1
		var wedge := path.transform_at(690.0, -2.6, 0.05)
		wedge.basis = wedge.basis.rotated(Vector3.UP, deg_to_rad(40.0))
		car.reset_to_spawn(wedge)
		var i_start := path.nearest_index(car.global_position)
		for k in 60 * 5:
			car.set_input(VehicleInputFrame.make(0.6, 1.0, 0.0))
			await physics_frame
		var gained := (path.nearest_index(car.global_position, i_start) - i_start) * TrackPath.DS
		notes.append("wedge test: after 5 s progress %.0f m, speed %.0f km/h" % [gained, car.telemetry.speed_kmh])
		# rails cost real speed since 2026-11-18 (Penny: riding the rail to the finish must not pay): the
		# point here is only that the car gets off the rail and on its way
		if gained < 20.0 or car.telemetry.speed_kmh < 10.0: fails.append("stays pinned on the rail (progress %.0f m, %.0f km/h)" % [gained, car.telemetry.speed_kmh])

	# Beginner run: throttle pinned, no braking, full-stick steering, with STEER ASSIST: STRONG (the
	# setting offered to beginners; the default assist is deliberately lighter since 2026-11-17, Penny:
	# "assists too strong, default too easy"). The car must still get round without being pinned on a wall.
	if not rev:
		ControlPrefs.steer_assist = true
		main.call("_apply_controls", false)
		main.call("restart_run")              # as the player does (RETRY): back on the grid with the race re-armed
		for i in 30:
			car.set_input(VehicleInputFrame.new())
			await physics_frame
		var nov := PathDriver.new(path)
		nov.index = path.nearest_index(car.global_position)
		var hits0n := car.telemetry.wall_hits
		var tn := 0.0
		var drift_frames := 0
		var slow_t := 0.0
		var done := false
		while tn < 200.0:
			car.set_input(nov.drive_flat_out(car))
			await physics_frame
			tn += 1.0 / 60.0
			if car.telemetry.drift_state == "DRIFTING": drift_frames += 1
			slow_t = slow_t + 1.0 / 60.0 if car.state.speed() < 3.0 and tn > 3.0 else 0.0
			if slow_t > 3.0: break
			if nov.progress() >= finish_s:
				done = true
				break
		var nh := car.telemetry.wall_hits - hits0n
		notes.append("beginner flat-out run: finished=%s time=%.1f s, wall hits %d, drifting %.0f%% of the time" % [done, tn, nh, drift_frames / (tn * 60.0) * 100.0])
		if not done: fails.append("beginner flat-out run got stuck at s=%.0f" % nov.progress())
		if nh > 6: fails.append("beginner flat-out run hit walls %d times (limit 6)" % nh)
		ControlPrefs.steer_assist = false
		main.call("_apply_controls", false)

	# Riding the rail must not pay (Penny 2026-11-18): flat out, steering held into the outside rail.
	if def["id"] == "TRK-01" and not rev:
		for side: float in [-1.0, 1.0]:
			var xf0 := path.transform_at(150.0, side * 3.7, 0.05)
			car.reset_to_spawn(xf0)
			car.nudge(-xf0.basis.z * 30.0)
			var h0 := car.telemetry.wall_hits
			for k in 60 * 3:
				car.set_input(VehicleInputFrame.make(side, 1.0, 0.0))
				await physics_frame
			var kmh := car.telemetry.speed_kmh
			notes.append("rail riding (%s rail, flat out, 3 s): %.0f km/h, %d hit(s)" % ["right" if side > 0.0 else "left", kmh, car.telemetry.wall_hits - h0])
			if kmh > 60.0: fails.append("leaning on the rail flat out still runs at %.0f km/h after 3 s (limit 60)" % kmh)

	# Keyboard-style hairpin: throttle pinned, steering either centred or held at FULL lock, never braking.
	# Run with the default assist (since 2026-11-17 deliberately light: not braking costs wall hits) and
	# with STEER ASSIST: STRONG (must still get round cleanly).
	if def["id"] == "TRK-01" and not rev:
		var hits_by_mode := {}
		for strong: bool in [false, true]:
			ControlPrefs.steer_assist = strong
			main.call("_apply_controls", false)
			car.reset_to_spawn(path.transform_at(560.0, 0.0, 0.05))
			var h0 := car.telemetry.wall_hits
			var kd := PathDriver.new(path)
			var saw_drift := false
			var min_kmh := 999.0
			for k in 60 * 12:
				kd.index = path.nearest_index(car.global_position, kd.index)
				var sdist := kd.progress()
				car.set_input(VehicleInputFrame.make(1.0 if sdist > 657.0 and sdist < 706.0 else 0.0, 1.0, 0.0))
				await physics_frame
				if sdist > 657.0 and sdist < 712.0:
					saw_drift = saw_drift or car.telemetry.drift_state == "DRIFTING"
					min_kmh = minf(min_kmh, car.telemetry.speed_kmh)
				if sdist > 740.0: break
			var hh := car.telemetry.wall_hits - h0
			var mode := "strong assist" if strong else "default assist"
			hits_by_mode[strong] = hh
			notes.append("full-lock hairpin, %s (digital steer, no brake): wall hits %d, drifted=%s, min speed %.0f km/h, reached s=%.0f" % [mode, hh, saw_drift, min_kmh, kd.progress()])
			# default assist: never braking into a hairpin at full lock ends on the rail (realistic, Penny
			# 2026-11-18); getting off it again is the wedge test. The strong assist must still get round.
			if strong and kd.progress() <= 740.0: fails.append("full-lock hairpin, %s: did not get through (s=%.0f)" % [mode, kd.progress()])
			if strong and hh > 2: fails.append("full-lock hairpin, strong assist, hit walls %d times (limit 2)" % hh)
			if strong and not saw_drift: fails.append("full-lock hairpin, strong assist, did not drift")
		ControlPrefs.steer_assist = false
		main.call("_apply_controls", false)
		if hits_by_mode[false] < hits_by_mode[true]: fails.append("default assist should not be more forgiving than the strong one")

	var ok := fails.is_empty()
	if not ok: failed += 1
	results.append({"test": "%s%s_end_to_end" % [def["id"], "_rev" if rev else ""], "pass": ok, "failures": fails, "notes": notes})
	print("%s  %s %s %s end_to_end" % ["PASS" if ok else "FAIL", def["id"], def["name"], "REVERSE" if rev else "FORWARD"])
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	main.queue_free()
	await physics_frame
	await physics_frame


## Every other car body: built from the catalog, driven start to finish on a course by the autopilot.
func _car_lap(car_id: String, track_id: String = "TRK-01") -> void:
	GameConfig.track_id = track_id
	GameConfig.reverse = false
	GameConfig.car_id = car_id
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var path: TrackPath = main.get("track_path")
	(main.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(main, "_on_frame"))
	var fails: Array = []
	var notes: Array = []
	if car.spec.car_id != car_id: fails.append("spawned %s instead of %s" % [car.spec.car_id, car_id])
	for w: String in ["FL", "FR", "RL", "RR"]:
		if car.get_node_or_null("Visual/Wheels/%s/Spin" % w) == null: fails.append("wheel %s missing" % w)
	if car.get_node_or_null("Visual/Body") == null: fails.append("body missing")
	for i in 60:
		car.set_input(VehicleInputFrame.new())
		await physics_frame
	if not car.is_on_floor(): fails.append("not on floor at spawn")
	var driver := PathDriver.new(path)
	driver.index = path.nearest_index(car.global_position)
	var finish_s := path.length - 40.0
	var t := 0.0
	var top := 0.0
	while t < 240.0 and driver.progress() < finish_s:
		car.set_input(driver.drive(car))
		await physics_frame
		t += 1.0 / 60.0
		top = maxf(top, car.telemetry.speed_kmh)
	var finished := driver.progress() >= finish_s
	notes.append("finished=%s time=%.1f s, top %.0f km/h, wall hits %d" % [finished, t, top, car.telemetry.wall_hits])
	if not finished: fails.append("did not reach finish (s=%.0f / %.0f)" % [driver.progress(), finish_s])
	if car.telemetry.wall_hits > 3: fails.append("autopilot hit walls %d times" % car.telemetry.wall_hits)
	if car.telemetry.resets > 0: fails.append("fell out of world (auto reset)")
	var ok := fails.is_empty()
	if not ok: failed += 1
	results.append({"test": "car_%s_%s_lap" % [car_id, track_id], "pass": ok, "failures": fails, "notes": notes})
	print("%s  car %s %s lap" % ["PASS" if ok else "FAIL", car_id, track_id])
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	main.queue_free()
	await physics_frame
	await physics_frame
