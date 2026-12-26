extends TestCase

const MenuScript := preload("res://game/scripts/ui/menu.gd")


func test_plan_is_repeatable_spaced_and_clear_of_both_ends() -> void:
	var a := Traffic.plan(1860.0, 42)
	var b := Traffic.plan(1860.0, 42)
	check(a.size() >= 6 and a.size() <= 12, "a 1.9 km course gets a handful of cars (%d)" % a.size())
	check(str(a) == str(b), "same course and seed = same traffic")
	check(str(a) != str(Traffic.plan(1860.0, 43)), "another seed = other traffic")
	var prev := -999.0
	var left := 0
	for d: Dictionary in a:
		check(float(d["s"]) >= Traffic.FIRST_M and float(d["s"]) < 1860.0 * Traffic.PLACE_SHARE, "car at %.0f m starts where the player can still catch it" % float(d["s"]))
		check(float(d["s"]) - prev >= Traffic.SPACING_MIN_M, "at least %.0f m between cars" % Traffic.SPACING_MIN_M)
		check(is_equal_approx(absf(float(d["lat"])), Traffic.LANE) or is_equal_approx(absf(float(d["lat"])), Traffic.HOG_LAT), "in a lane or straddling the centre line")
		check(float(d["cruise"]) >= Traffic.SPEED_MIN and float(d["cruise"]) <= Traffic.SPEED_MAX, "cruising speed in range")
		check(ResourceLoader.exists("res://game/assets/models/cars/%s.scn" % String(d["body"])), "body %s exists" % String(d["body"]))
		check(a.find(d) == 0 or float(d["cruise"]) >= float(a[a.find(d) - 1]["cruise"]), "no car is faster than the one ahead of it")
		left += 1 if float(d["lat"]) < 0.0 else 0
		prev = float(d["s"])
	check(left > 0 and left < a.size(), "both lanes are used")
	check(Traffic.plan(200.0, 1).is_empty(), "too short a road gets no traffic")


func test_traffic_slows_for_bends() -> void:
	check(Traffic.pace_for(16.0, 0.0) == 16.0, "cruise on the straight")
	check(Traffic.pace_for(16.0, 0.05) < 10.0, "a 20 m radius bend is taken slowly (%.1f m/s)" % Traffic.pace_for(16.0, 0.05))
	check(Traffic.pace_for(16.0, -0.05) == Traffic.pace_for(16.0, 0.05), "left and right bends alike")
	check(Traffic.pace_for(16.0, 0.05, 0.5) < Traffic.pace_for(16.0, 0.05), "slower still on snow")


func test_mode_button_cycle_and_record_key() -> void:
	GameConfig.set_mode_index(0)
	check(GameConfig.versus == 0 and not GameConfig.traffic and GameConfig.mode_key("TRK-01") == "TRK-01", "0 = time attack")
	var seen: Array = []
	for i in 9:
		seen.append([GameConfig.versus, GameConfig.traffic])
		GameConfig.set_mode_index(GameConfig.mode_index() + 1)
	check(str(seen) == str([[0, false], [1, false], [2, false], [3, false], [0, true], [1, false], [2, false], [0, false], [0, false]]), "cycle: time attack, three rivals, traffic, chase, lead, rally, drift (%s)" % str(seen))
	check(GameConfig.mode_index() == 0, "and back to time attack")
	GameConfig.set_mode_index(5)
	check(GameConfig.chase and GameConfig.versus == GameConfig.CHASE_LEVEL and not GameConfig.traffic and GameConfig.mode_index() == 5, "5 = chase battle against the EASY-pace rival")
	check(not GameConfig.chase_lead, "5 is the hunting side")
	GameConfig.set_mode_index(6)
	check(GameConfig.chase and GameConfig.chase_lead and GameConfig.mode_index() == 6 and MenuScript.mode_label(1, false, true, true) != MenuScript.mode_label(1, false, true, false), "6 = lead battle, named on the button")
	check(MenuScript.mode_label(1, false, true) != MenuScript.mode_label(1, false, false) and Loc.ZH.has("MODE:  CHASE"), "the mode button names the chase")
	GameConfig.set_mode_index(4)
	check(GameConfig.traffic and GameConfig.versus == 0 and GameConfig.mode_key("TRK-01-REV") == "TRK-01-REV-TRF", "traffic runs keep their own records")
	check(MenuScript.mode_label(0, true) != MenuScript.mode_label(0, false), "the mode button names it")
	GameConfig.set_mode_index(0)


func test_lanes_fit_the_road_and_leave_the_centre_line_open() -> void:
	var widest := 0.0
	for def: Dictionary in CarCatalog.all():
		widest = maxf(widest, CarCatalog.make_spec(def).width)
	check(Traffic.LANE + widest * 0.5 < TrackBuilder.COLLISION_HALF_WIDTH - 0.3, "a car in its lane is clear of the rail")
	check(Traffic.LANE > widest + 0.3, "a player on the centre line clears a car in its lane (touch width %.2f m)" % (widest + 0.3))
	check(Traffic.HOG_LAT < widest * 0.5, "a centre-line hog really does block the centre line")


func test_close_pass_requires_a_real_running_crossover() -> void:
	for row: Array in [
		[0.35, 15.0, 0.99, true], [1.25, 17.0, 0.88, true],
		[0.349, 17.0, 1.0, false], [1.26, 18.0, 1.0, false],
		[0.6, 14.99, 1.0, false], [0.5, 22.0, 0.53, false],
		[0.4, -20.0, -1.0, false],
	]:
		var c := {"v": 12.0, "gap": -1.0, "approach": false}
		Traffic.crossing(c, -0.1, row[0], row[1], row[2])
		check(c.gap < 0.0, "no entry from behind")
		Traffic.crossing(c, 3.2, row[0], row[1], row[2])
		Traffic.crossing(c, 0.2, row[0], row[1], row[2])
		check(c.gap < 0.0, "not yet alongside")
		Traffic.crossing(c, -0.2, row[0], row[1], row[2])
		check((c.gap >= 0.0) == row[3], "speed, clearance and angle: " + str(row))
		Traffic.crossing(c, 0.3, row[0], row[1], row[2])
		check(c.gap < 0.0, "opponent drew back ahead")
	var slow := {"v": 6.0, "gap": -1.0, "approach": true}
	Traffic.crossing(slow, 0.0, 0.67, 13.8, 1.0)
	check(slow.gap < 0.0, "crawling past a slow car")
	var jump := {"v": 10.0, "gap": -1.0, "approach": true}
	Traffic.crossing(jump, -6.5, 0.67, 24.0, 1.0)
	check(jump.gap < 0.0, "skipped the crossover")


func test_one_close_score_per_vehicle_and_chain_breaks() -> void:
	var traffic := Traffic.new()
	var awards := []
	traffic.close_pass.connect(func(gap: float, chain: int) -> void: awards.append([gap, chain]))
	for j in 6:
		var c := {"passed": false, "hit": false, "gap": -1.0, "approach": false, "v": 13.0}
		traffic.cars.append(c)
		Traffic.line_up(c, 0.2, 2.3)
		Traffic.line_up(c, -0.1, 2.3)
		Traffic.crossing(c, 2.3, 0.6, 24.0, 1.0)
		Traffic.crossing(c, -0.1, 1.8 if j == 2 else 0.6, 24.0, 1.0)
		if j == 4:
			traffic.break_chain()
		if j == 5:
			c.hit = true
		traffic._clear(c)
		traffic._clear(c)
	check(str(awards) == str([[0.6, 1], [0.6, 2], [0.6, 1]]), "wide passes and recovery break the chain: " + str(awards))
	check(traffic.overtakes == 4 and traffic.close_total == 3, "contact and recovery excluded, repeat scoring impossible")
	check(traffic.close_chain == 0 and traffic.close_best == 2, "best survives a broken chain")
	traffic.free()


func test_circuit_uses_race_distance_at_the_lap_seam() -> void:
	var course := TrackCatalog.get_def("TRK-09")
	var lap := TrackCatalog.build_path(course)
	var route := lap.repeated(3)
	var root := (Engine.get_main_loop() as SceneTree).root
	var traffic := Traffic.new()
	var player := ArcadeCar.new()
	root.add_child(traffic)
	root.add_child(player)
	traffic.setup(route, route.length - 40.0, hash("TRK-09f"), 1.0)
	traffic.set_lighting(course, null, Vector3.UP, 0.0, false)
	# Isolate the two forms of contact. Scoring is checked separately.
	traffic.cars.resize(1)
	var target: Dictionary = traffic.cars[0]
	var here := lap.length - 1.5
	player.global_transform = traffic._xf(here, target.lat)
	player.velocity = -player.global_basis.z * 20.0
	# Same world point, but this car is over a lap away and not drawn.
	target.s = lap.length * 2.0 + 1.5
	traffic.close_chain = 2
	traffic.step(1.0 / 60.0, player, here, RaceDirector.Phase.RUNNING)
	var at_seam: Vector3 = target.node.global_position
	check(not target.node.visible and at_seam.distance_to(player.global_position) < 4.0, "other lap overlaps in world space")
	note("remote lap hits %d, chain %d" % [traffic.hits, traffic.close_chain])
	check(traffic.hits == 0 and not target.hit and traffic.close_chain == 2, "hidden traffic cannot bump the driver or break the chain")
	# A genuine contact just across the seam must still work.
	traffic.reset()
	target.s = lap.length + 1.5
	traffic.step(1.0 / 60.0, player, here, RaceDirector.Phase.RUNNING)
	check(target.node.visible and at_seam.distance_to(target.node.global_position) < 0.01, "same point, this lap")
	note("adjacent lap hits %d, touching %s" % [traffic.hits, target.touching])
	check(traffic.hits == 1 and target.hit, "visible traffic can be hit across the lap boundary")
	traffic.free()
	player.free()


func test_clean_line_and_close_line_are_different_goals() -> void:
	var race := Traffic.new()
	var wide := {"passed": false, "hit": false, "gap": -1.0, "side": -1}
	var tight := {"passed": false, "hit": false, "gap": 0.53, "side": 1}
	var touched := {"passed": false, "hit": true, "gap": 0.72}
	race.cars = [wide, tight, touched]
	race.set_target(Vector2i(1, 1))
	var commits: Array = []
	race.overtaken.connect(func(count: int) -> void: commits.append([count, race.clean_chain, race.pass_side, race.close_chain]))
	race._clear(wide)
	race._clear(wide)
	race._clear(tight)
	race._clear(touched)
	check(commits == [[1, 1, -1, 0], [2, 2, 1, 1]], "count each unspoiled vehicle once, after committing both streaks")
	check(race.target == 2 and race.clean_best == 2, "target fixed throughout the run")
	race._break_close()
	check(race.close_chain == 0 and race.clean_chain == 2, "light pressure cancels a close approach, not clean progress")
	var final := race.result()
	race.break_chain()
	check(race.clean_chain == 0 and race.clean_best == 2 and final.best == 1 and final.clean == 2, "a break never rewrites the best")
	race.free()


func test_clean_target_is_attainable_and_repeatable() -> void:
	for pair in [[0,1],[1,2],[2,3],[3,3],[6,6],[9,9],[14,1]]:
		check(Traffic.next_target(pair[0], 9) == pair[1], "next target from %d" % pair[0])
	check(Traffic.next_target(0, 0) == 0 and Traffic.next_target(1, 1) == 1, "never require more cars than exist")


func test_score_requires_a_local_pass_before_clearance() -> void:
	var course := TrackCatalog.get_def("TRK-09")
	var lap := TrackCatalog.build_path(course)
	var route := lap.repeated(3)
	var root := (Engine.get_main_loop() as SceneTree).root
	var traffic := Traffic.new()
	var player := ArcadeCar.new()
	root.add_child(traffic)
	root.add_child(player)
	traffic.setup(route, route.length - 40.0, hash("TRK-09f"), 1.0)
	traffic.set_lighting(course, null, Vector3.UP, 0.0, false)
	traffic.cars.resize(1)
	var other: Dictionary = traffic.cars[0]
	other.lat = -Traffic.LANE
	var events: Array = []
	traffic.overtaken.connect(func(n: int) -> void: events.append([n, traffic.pass_side]))
	# These cars occupy the same strip of tarmac, separated by an entire lap.
	other.s = lap.length + 20.0
	traffic.clean_chain = 2
	traffic.close_chain = 1
	var far := lap.length * 2.0 + 20.0
	player.global_transform = traffic._xf(far, 0.0)
	traffic.step(1.0 / 60.0, player, far, RaceDirector.Phase.RUNNING)
	check(traffic.overtakes == 0 and traffic.clean_chain == 2 and traffic.close_chain == 1 and events.is_empty(),
		"a car a lap behind cannot pay out or interrupt either streak")
	traffic.reset()
	other.s = 148.0
	for s: float in [145.0, 155.0]:
		player.global_transform = traffic._xf(s, 1.0)
		player.velocity = -player.global_basis.z * 22.0
		traffic.step(1.0 / 60.0, player, s, RaceDirector.Phase.RUNNING)
	check(traffic.overtakes == 0 and traffic.clean_best == 0 and events.is_empty(), "no award for skipping the crossover")
	# The same approach in real increments, on the other side of the road.
	# Cross the stripe while passing. A reset after drawing level voids it.
	for reset: bool in [true, false]:
		traffic.reset()
		events.clear()
		other.s = lap.length - 0.6
		other.v = 11.0
		for i in 44:
			var s := float(other.s) - 3.5 + i * 0.25
			player.global_transform = traffic._xf(s, 3.8)
			player.velocity = -player.global_basis.z * 26.0
			traffic.step(1.0 / 60.0, player, s, RaceDirector.Phase.RUNNING)
			if reset and i == 22:
				traffic.break_chain()
		if reset:
			check(traffic.overtakes == 0 and events.is_empty(), "recovery voids the unconfirmed pass")
		else:
			check(traffic.overtakes == 1 and traffic.clean_best == 1 and traffic.close_best == 0 and events == [[1, -1]],
				"a genuine wide pass across the start line confirms once, on the correct side")
	traffic.free()
	player.free()


func test_goal_reached_once_even_after_a_chain_break() -> void:
	var race := Traffic.new()
	for i in 5:
		race.cars.append({"passed": false, "hit": false, "side": 1, "gap": -1.0})
	race.set_target(Vector2i(1, 0))
	var notifications: Array = []
	race.goal_reached.connect(func() -> void: notifications.append([race.clean_chain, race.overtakes]))
	for i in 5:
		if i == 2:
			race.break_chain()
		var car: Dictionary = race.cars[i]
		car.side = 1
		race._clear(car)
	check(notifications == [[2, 2]], "one notification on first reaching the fixed goal")
	check(race.clean_chain == 3 and race.clean_best == 3, "continue toward a better clean streak")
	race.free()


func test_clean_result_reports_a_saved_change_only() -> void:
	var tr := {"previous": 4, "clean": 6}
	check(Hud.clean_report(tr).is_empty(), "no personal record claim after a failed save")
	tr.record = 6
	check(Hud.clean_report(tr) == Loc.t("PB +%d") % 2, "show the gain over the previous streak")
	tr.previous = 0
	check(Hud.clean_report(tr) == Loc.t("FIRST PB"), "first streak has no comparison yet")
	tr.previous = 6
	check(Hud.clean_report(tr) == Loc.t("TIED PB"), "a tie keeps its own label")
	tr.clean = 3
	check(Hud.clean_report(tr) == Loc.t("BEST x%d") % 6, "show the previous best when behind")
	tr.clean = 0
	tr.previous = 0
	tr.record = 0
	check(Hud.clean_report(tr).is_empty(), "zero is not a personal best")


func test_personal_improvement_waits_for_save() -> void:
	var tr := {"close": 4, "best": 3, "previous_close": 1}
	var simple := Loc.t("Close %d    best x%d") % [4, 3]
	check(Hud.close_report(tr) == simple, "unsaved results report this run only")
	tr.record_close = 3
	check(Hud.close_report(tr) == Loc.t("Close %d    NEW x%d    WAS x%d") % [4, 3, 1], "improved streak names old and new")
	tr.previous_close = 3
	check(Hud.close_report(tr) == simple, "matched PB isn't repeated")
	tr.best = 2
	check(Hud.close_report(tr) == Loc.t("Close %d    x%d    PB x%d") % [4, 2, 3], "recover the stronger record for comparison")


func test_touch_at_the_door_cancels_a_pending_clearance() -> void:
	var course := TrackCatalog.get_def("TRK-02")
	var route := TrackCatalog.build_path(course)
	var root := (Engine.get_main_loop() as SceneTree).root
	var traffic := Traffic.new()
	var player := ArcadeCar.new()
	root.add_child(traffic)
	root.add_child(player)
	traffic.setup(route, route.length - 40.0, hash("TRK-02f"), 1.0)
	traffic.set_lighting(course, null, Vector3.UP, 0.0, false)
	traffic.cars.resize(1)
	var other: Dictionary = traffic.cars[0]
	other.lat = -Traffic.LANE
	other.s = 150.0
	other.v = 12.0
	traffic.clean_chain = 2
	traffic.clean_best = 2
	var approvals: Array = []
	traffic.overtaken.connect(func(n: int) -> void: approvals.append(n))
	var alongside := false
	var spoiled := false
	for i in 52:
		var s := float(other.s) - 4.0 + 0.25 * i
		var lat := -1.15 if i >= 23 and i <= 26 else 0.4
		player.global_transform = traffic._xf(s, lat)
		player.velocity = -player.global_basis.z * 27.0
		traffic.step(1.0 / 60.0, player, s, RaceDirector.Phase.RUNNING)
		alongside = alongside or (other.side == -1 and not other.hit and not other.passed)
		spoiled = spoiled or (other.touching and other.hit and not other.passed and other.side == 0)
	check(alongside and spoiled and other.passed, "cross, make side contact, then fully clear the same car")
	check(traffic.hits == 1 and traffic.clean_chain == 0 and traffic.clean_best == 2, "one contact, best retained")
	check(traffic.overtakes == 0 and traffic.close_total == 0 and approvals.is_empty(), "no award or confirmation")
	traffic.free()
	player.free()
