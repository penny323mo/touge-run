extends TestCase


func _sample_at(run: CarTrial, seconds: float) -> Vector3:
	var tick := seconds * CarTrial.HZ
	var i := floori(tick)
	return run.trace[i].lerp(run.trace[i + 1], tick - i)


func test_full_garage_completes_the_same_course() -> void:
	var road := CarTrial.course()
	check(CarCatalog.all().size() == 16 and TrialBoard.PICKS.size() == 16, "test every car and recommendation")
	for def: Dictionary in CarCatalog.all():
		var run := CarTrial.new(def)
		var id: String = def.id
		check(run.trace[0] == Vector3.ZERO, id + " launches from rest at the start")
		check(run.acceleration > 0 and run.sprint > 0, id + " reaches both independent gates")
		near(_sample_at(run, run.acceleration).z * 3.6, 100, 0.001, id + " interpolated speed threshold")
		near(_sample_at(run, run.sprint).y, -CarTrial.SPLIT, 0.001, id + " interpolated distance threshold")
		check((run.sprint < run.acceleration) == (id in ["sprint", "kart"]), id + " gate order follows the car")
		var exit := _sample_at(run, run.sprint + run.hairpin)
		near(exit.y, -CarTrial.STRAIGHT, 0.001, id + " crosses the exit gate")
		near(exit.z * 3.6, run.exit_kmh, 0.001, id + " exit speed comes from the trace")
		check(run.exit_kmh > 45 and run.exit_kmh < 70 and run.hairpin > 5, id + " has a measured exit")
		check(run.brake_tick > (run.sprint + run.hairpin) * CarTrial.HZ, id + " brakes after the exit")
		near(run.trace[run.brake_tick].z * 3.6, 100, 0.001, id + " exact stopping test speed")
		check(run.trace[-1].z < 0.001 and run.trace.size() < 30 * CarTrial.HZ, id + " stops without reversing")
		check(run.braking > 20 and run.braking < 38, id + " plausible stopping distance")
		check(run.trace[-1].y <= 0.0 and run.trace[-1].y > -CarTrial.STRAIGHT, id + " stays on the return straight")
		near(run.braking, run.trace[-1].y - run.trace[run.brake_tick].y, 0.02, id + " measured on the return straight")
		var peak := 0.0
		var index := 0
		for p in run.trace:
			var at := Vector3(p.x, 0, p.y)
			index = road.nearest_index(at, index, 2, 3)
			peak = maxf(peak, absf((at - road.positions[index]).dot(road.right(index))))
		check(peak < 1, id + " takes the hairpin without cutting the corner")
		var route: String = TrialBoard.PICKS.get(id, "")
		check(not route.is_empty() and TrackCatalog.get_def(route).id == route, id + " has a real suggested course")
		check(not run.advance_straight(120) and run.sprint_400 == 0 and run.flat_kmh == 0, id + " cannot rank pending measurements")
		check(run.advance_straight(), id + " completes the separate straight")
		check(run.sprint_400 > run.sprint and run.sprint_400 < 16, id + " standing 400 m")
		var spec := CarCatalog.make_spec(def)
		if spec.transmission.is_empty():
			check(run.flat_kmh > 150 and run.flat_kmh < spec.max_speed * 3.6, id + " actual equilibrium below the speed scale")
		else:
			near(run.flat_kmh, spec.max_speed * 3.6, 0.1, id + " measured flat-out speed")
		note(JSON.stringify({"id": id, "accel_s": run.acceleration, "exit_kmh": run.exit_kmh, "stop_m": run.braking,
			"sprint_s": run.sprint, "hairpin_s": run.hairpin, "max_offset_m": peak, "route": route,
			"straight_400_s": run.sprint_400, "flat_kmh": run.flat_kmh}))


func test_comparison_ignores_player_assists_and_weather() -> void:
	var before := [ControlPrefs.steer_level, ControlPrefs.brake_level, ControlPrefs.steer_sense, GameConfig.weather, GameConfig.reverse]
	var def := CarCatalog.get_def("tofu")
	var first := CarTrial.new(def)
	ControlPrefs.steer_level = 10 - ControlPrefs.steer_level
	ControlPrefs.brake_level = 10 - ControlPrefs.brake_level
	ControlPrefs.steer_sense = (ControlPrefs.steer_sense + 1) % 3
	GameConfig.weather = "snow"
	GameConfig.reverse = not GameConfig.reverse
	var other := CarTrial.new(def)
	check(first.trace == other.trace, "same physical run across settings")
	first.advance_straight()
	for i in ceili(float(CarTrial.FLAT_TICKS) / 113):
		other.advance_straight(113)
	check(TrialBoard.figures(first) == TrialBoard.figures(other), "batch size, weather and assists do not affect measurements")
	ControlPrefs.steer_level = before[0]
	ControlPrefs.brake_level = before[1]
	ControlPrefs.steer_sense = before[2]
	GameConfig.weather = before[3]
	GameConfig.reverse = before[4]


func test_measurements_follow_the_spec_not_the_model_name() -> void:
	var def := CarCatalog.get_def("gt")
	var normal := CarTrial.new(def)
	def.spec.engine_accel *= 0.95
	def.spec.brake_force *= 0.95
	def.spec.max_lateral_accel *= 0.95
	var changed := CarTrial.new(def)
	check(changed.acceleration > normal.acceleration and changed.braking > normal.braking, "less force takes longer")
	check(changed.exit_kmh < normal.exit_kmh and changed.hairpin > normal.hairpin, "less grip costs hairpin speed and time")


func test_winners_use_correct_units_and_visible_precision() -> void:
	for row in TrialBoard.LABELS.size():
		check(TrialBoard.winner(row, 2.0, 1.0) == (0 if row in [1, 6] else 1), "only speed rows favour larger values")
		check(TrialBoard.winner(row, 0.0, 1.0) == -1 and TrialBoard.winner(row, 2.0, 0.0) == -1, "pending results cannot win")
	check(TrialBoard.winner(2, 33.204, 33.206) == -1, "identical displayed distances tie")
	check(TrialBoard.winner(1, 57.17, 57.19) == -1, "identical displayed speeds tie")
	check(TrialBoard.winner(3, 5.091, 5.088) == 1, "milliseconds distinguish close splits")
	check(TrialBoard.winner(6, 279.96, 280.01) == -1, "equal displayed straight speeds tie")


func test_straight_measures_power_and_drag_not_the_speed_scale() -> void:
	var def := CarCatalog.get_def("apex")
	var normal := CarTrial.new(def)
	def.spec.wheel_kw *= 0.85
	var changed := CarTrial.new(def)
	normal.advance_straight()
	changed.advance_straight()
	near(normal.sprint_400, 11.025, 0.002, "400 m interpolated full-throttle reference")
	check(changed.sprint_400 > normal.sprint_400 and changed.flat_kmh < normal.flat_kmh, "less power changes both straight results")
	var classic := CarTrial.new(CarCatalog.get_def("gt"))
	classic.advance_straight()
	near(classic.flat_kmh, 180.63, 0.05, "classic GT does not reach its 190.8 km/h speed scale")


func test_all_pairs_direct_selection_and_replay_state() -> void:
	var board := TrialBoard.new()
	board.size = Vector2(1280, 720)
	(Engine.get_main_loop() as SceneTree).root.add_child(board)
	board.open(10)
	check(board.pair == [10, 11], "the two new GTs open together")
	board.replay.pressed.emit()
	var paused := board._clock
	board.names[1].pressed.emit()
	board._process(0.25)
	check(board._clock == paused and board._picking == 1 and not board.use[1].visible, "picker preserves the replay")
	board.replay.pressed.emit()
	check(not board.is_processing() and board._picking == -1 and board.replay.text == Loc.t("RESUME"), "cancel restores pause")
	for i in 60:
		board._physics_process(CarTrial.DT)
	check(not board.is_physics_processing() and board.runs[0].flat_kmh > 0 and board.runs[1].flat_kmh > 0, "measurements finish even when paused")
	var cached := board.runs[0]
	board.names[0].pressed.emit()
	board.choices[11].pressed.emit()
	check(board.pair == [11, 10] and board.runs[1] == cached, "picking the other lane swaps the cars without rerunning")
	var pairs := {}
	for i in board.cars.size():
		board.open(i)
		for j in board.cars.size() - 1:
			board.arrows[3].pressed.emit()
			check(board.pair[0] == i and board.pair[1] != i, "cycle skips the other lane")
			pairs[str(board.pair)] = true
		for j in board.cars.size():
			if j != i:
				board.names[1].pressed.emit()
				board.choices[j].pressed.emit()
				check(board.pair == [i, j] and board._picking == -1, "direct choice from all models")
	check(pairs.size() == 240 and board._cache.size() == 16, "240 ordered pairs share 16 physical runs")
	board.free()
