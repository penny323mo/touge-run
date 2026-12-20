extends TestCase


func test_eight_cars_complete_the_same_course() -> void:
	var road := CarTrial.course()
	check(CarCatalog.all().size() == 8, "test the full garage")
	for def: Dictionary in CarCatalog.all():
		var run := CarTrial.new(def)
		var id: String = def.id
		check(run.trace[0] == Vector3.ZERO, id + " launches from rest at the start")
		check(run.acceleration > 0 and run.acceleration < run.sprint and run.sprint < 6.0, id + " reaches 100 before the first gate")
		check(run.exit_kmh > 45 and run.exit_kmh < 70 and run.hairpin > 5, id + " has a measured exit")
		check(run.brake_tick > (run.sprint + run.hairpin) * CarTrial.HZ, id + " brakes after the exit")
		near(run.trace[run.brake_tick].z * 3.6, 100, 0.001, id + " exact stopping test speed")
		check(run.trace[-1].z < 0.001 and run.trace.size() < 20 * CarTrial.HZ, id + " stops without reversing")
		check(run.braking > 27 and run.braking < 36, id + " plausible stopping distance")
		near(run.braking, run.trace[-1].y - run.trace[run.brake_tick].y, 0.02, id + " measured on the return straight")
		var peak := 0.0
		var index := 0
		for p in run.trace:
			var at := Vector3(p.x, 0, p.y)
			index = road.nearest_index(at, index, 2, 3)
			peak = maxf(peak, absf((at - road.positions[index]).dot(road.right(index))))
		check(peak < 1, id + " takes the hairpin without cutting the corner")
		var route: String = TrialBoard.PICKS[id]
		check(TrackCatalog.get_def(route).id == route, id + " has a real suggested course")
		note(JSON.stringify({"id": id, "accel_s": run.acceleration, "exit_kmh": run.exit_kmh, "stop_m": run.braking,
			"sprint_s": run.sprint, "hairpin_s": run.hairpin, "max_offset_m": peak, "route": route}))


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
		check(TrialBoard.winner(row, 2.0, 1.0) == (0 if row == 1 else 1), "only exit speed favours larger values")
	check(TrialBoard.winner(2, 33.204, 33.206) == -1, "identical displayed distances tie")
	check(TrialBoard.winner(1, 57.17, 57.19) == -1, "identical displayed speeds tie")
	check(TrialBoard.winner(3, 5.091, 5.088) == 1, "milliseconds distinguish close splits")
