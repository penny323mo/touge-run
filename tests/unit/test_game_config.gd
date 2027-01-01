extends TestCase


func test_daily_link_reproduces_stage_and_car() -> void:
	check(GameConfig.valid_daily_date("2028-02-29") and not GameConfig.valid_daily_date("2026-02-29") and not GameConfig.valid_daily_date("2026-1-005"), "share links require a real, canonical date")
	GameConfig.start_daily("2026-12-02")
	var car := GameConfig.car_id
	var seed_value := GameConfig.rally_seed
	GameConfig.car_id = "grandprix"
	GameConfig.start_daily("2026-12-02")
	check(GameConfig.car_id == car and GameConfig.rally_seed == seed_value and GameConfig.rally and not GameConfig.online, "same date restores the same car and rally")
	for day in ["2026-12-01", "2026-12-02", "2026-12-03", "2028-02-29"]:
		GameConfig.start_daily(day)
		var seed_id := int(day.replace("-", ""))
		check(GameConfig.car_id == ["gt", "tofu", "coupe"][seed_id % 3], day + " unchanged three-car daily schedule")
	GameConfig.set_mode_index(0)
	GameConfig.car_id = "gt"
	GameConfig.rally_seed = 0
	GameConfig.query_applied = false


func test_daily_friend_target_is_optional_and_uses_whole_metres() -> void:
	for invalid: String in ["", "-1", "1e3", "1.5", "+2", "3m", "1000000000"]:
		GameConfig.start_daily("2026-12-02", invalid)
		check(GameConfig.daily_target_m == -1, "plain or invalid link starts the ordinary daily challenge")
	for distance: int in [0, 103, 999999999]:
		GameConfig.start_daily("2026-12-02", str(distance))
		check(GameConfig.daily_target_m == distance, "canonical metre target survives the link")
	check(Hud.rally_gap_text(99, 100) == Loc.t("%d m TO TIE") % 1 and Hud.rally_gap_text(100, 100) == Loc.t("TIED") and Hud.rally_gap_text(101, 100) == Loc.t("AHEAD BY %d m") % 1, "win, tie and loss have distinct whole-metre feedback")
	GameConfig.set_mode_index(0)
	check(GameConfig.daily_target_m == -1, "changing modes discards the friend target")
	GameConfig.rally_seed = 0
	GameConfig.car_id = "gt"
	GameConfig.query_applied = false


func test_practice_compares_individual_sectors_and_excludes_run_up() -> void:
	var d := RaceDirector.new()
	d.start(2000, 22)
	d.splits_ms = PackedInt32Array([9000, 23000])
	d.elapsed = 32.0
	var p := SectorPractice.choose(d, 22, [10000, 20000, 30000])
	check(p.sector == 2 and p.loss_ms == 4000 and p.start_s == d.checkpoints[0] and p.finish_s == d.checkpoints[1], "sector two lost four seconds even though the cumulative delta is three")
	p.set_reference([10000, 20000], 30000)
	check(p.reference_start_ms == 10000 and p.reference_ms == 10000, "personal ghost begins at the matching checkpoint")
	d.start(2000, 500, false, 1)
	d.timing_gate = 540
	d.update(4.0, 525)
	d.update(1.0, 540)
	d.update(0.5, 545)
	check(d.time_ms() == 500, "run-up does not count toward the practice time")


func test_next_course_follows_the_catalog_and_wraps() -> void:
	var all := TrackCatalog.all()
	check(GameConfig.next_track_id(all[0]["id"]) == all[1]["id"], "first -> second")
	check(GameConfig.next_track_id(all[all.size() - 1]["id"]) == all[0]["id"], "last wraps to first")
	check(GameConfig.next_track_id("NOT-A-COURSE") == all[0]["id"], "unknown id falls back to the first course")
	var seen := {}
	var id: String = all[0]["id"]
	for i in all.size():
		seen[id] = true
		id = GameConfig.next_track_id(id)
	check(seen.size() == all.size() and id == all[0]["id"], "one full cycle visits every course once")


func test_local_results_continue_around_the_four_measured_courses() -> void:
	for pair in [["TRK-15", "TRK-16"], ["TRK-16", "TRK-17"], ["TRK-17", "TRK-18"], ["TRK-18", "TRK-15"]]:
		check(GameConfig.next_local_track_id(pair[0]) == pair[1], pair[0] + " continues to " + pair[1])
	for id in ["TRK-01", "TRK-14", TrackCatalog.variant("TRK-14", true), "NOT-A-COURSE"]:
		check(GameConfig.next_local_track_id(id) == GameConfig.next_track_id(id), id + " keeps its existing rotation")
	check(TrackCatalog.all().size() == 14, "the daily and multiplayer course roster stays fixed")


func test_random_course_is_never_the_current_one() -> void:
	var seen := {}
	for roll in 50:
		var i := GameConfig.random_other_index(7, 3, roll)
		check(i != 3 and i >= 0 and i < 7, "roll %d gave %d" % [roll, i])
		seen[i] = true
	check(seen.size() == 6, "every other course is reachable")
	check(GameConfig.random_other_index(1, 0, 5) == 0, "single course stays")


func test_every_car_comes_in_several_colours_and_the_choice_is_saved() -> void:
	SaveService.wipe()
	for def: Dictionary in CarCatalog.all():
		var id := String(def["id"])
		var list := CarCatalog.paints(id)
		check(list.size() >= 3 and list.size() <= 5, "%s: 3-5 colours (%d)" % [id, list.size()])
		check((list[0][1] as Color).is_equal_approx(def["paint"]), "%s: the first colour is the default" % id)
		check(CarCatalog.paint_index(id) == 0 and (CarCatalog.look(def)["paint"] as Color).is_equal_approx(def["paint"]), "%s: default until chosen; rivals keep the default" % id)
		for p: Array in list:
			check(Loc.ZH.has(String(p[0])), "%s: colour name translated (%s)" % [id, p[0]])
	CarCatalog.set_paint_index("coupe", 2)
	check(CarCatalog.paint_index("coupe") == 2 and CarCatalog.paint_index("gt") == 0, "the choice is kept per car")
	check((CarCatalog.look(CarCatalog.get_def("coupe"), 2)["paint"] as Color).is_equal_approx(CarCatalog.paints("coupe")[2][1]), "and used for the player's car")
	CarCatalog.set_paint_index("coupe", 7)
	check(CarCatalog.paint_index("coupe") == 2, "past the end wraps round")
	SaveService.wipe()


func test_long_versions_of_the_point_to_point_courses() -> void:
	var listed := TrackCatalog.all().size()
	check(TrackCatalog.every().size() == listed + TrackLong.EXT.size() and TrackLong.EXT.size() == 7, "seven courses have a LONG version (%d)" % TrackLong.EXT.size())
	var long_def := TrackCatalog.get_def("TRK-02L")
	var short_def := TrackCatalog.get_def("TRK-02")
	check(long_def["id"] == "TRK-02L" and long_def["base"] == "TRK-02" and bool(long_def["long"]), "TRK-02L is the long version of TRK-02")
	var lp := TrackCatalog.build_path(long_def)
	var sp := TrackCatalog.build_path(short_def)
	check(lp.length > sp.length * 1.8 and lp.positions[40].is_equal_approx(sp.positions[40]), "same road, carried on to about twice the distance (%.0f m vs %.0f m)" % [lp.length, sp.length])
	check(TrackCatalog.run_key(long_def, false) != TrackCatalog.run_key(short_def, false) and TrackCatalog.file_key(long_def) == "trk02l", "own records and own baked scenery")
	check(TrackCatalog.variant("TRK-02", true) == "TRK-02L" and TrackCatalog.variant("TRK-02L", false) == "TRK-02", "switching length")
	check(TrackCatalog.variant("TRK-09", true) == "TRK-09" and TrackCatalog.variant("TRK-08", true) == "TRK-08", "circuits and the sakura stage have one length")
	check(GameConfig.next_track_id("TRK-01L") == "TRK-02L" and GameConfig.next_track_id("TRK-07L") == "TRK-08", "next course keeps to long versions where they exist")
	for k: String in ["LENGTH:  SHORT", "LENGTH:  LONG", "LENGTH:  FIXED", " (LONG)"]:
		check(Loc.ZH.has(k), "translated: " + k)


func test_bonnet_camera_sits_at_eye_height_over_the_bonnet() -> void:
	const LOW_SEATS := {"kart": 0.78, "formula": 0.95, "grandprix": 0.92, "vector": 0.99}
	for def: Dictionary in CarCatalog.all():
		var spec := CarCatalog.make_spec(def)
		var o := ChaseCamera.hood_offset(spec)
		if LOW_SEATS.has(spec.car_id):
			near(o.y, LOW_SEATS[spec.car_id], 0.001, spec.car_id + " camera at the measured seat height")
		else:
			check(o.y >= 1.0 and o.y <= 1.45, "%s: camera %.2f m above the road (driver's eye, not bumper)" % [def["id"], o.y])
		check(o.z < 0.0 and -o.z < spec.length * 0.5, "%s: camera over the bonnet, inside the car's length" % def["id"])


func test_shared_packs_follow_course_and_traffic() -> void:
	check(ContentPacks.extras("mountain", false, false, 0).is_empty(), "quick play needs no optional content")
	for course: Dictionary in TrackCatalog.every():
		var name := String(course["theme"])
		var normal := ContentPacks.extras(name, false, false, 0)
		var with_traffic := ContentPacks.extras(name, true, false, 0)
		check(with_traffic.has("traffic") and not normal.has("traffic"), "traffic only with moving cars")
		check(normal.has("city") == bool(TrackTheme.get_theme(name)["bake"]["buildings"]), "city services every baked street scene")
		check(normal.has("snow") == (name == "snow"), "snow only on snowy tracks")


func test_rally_packs_follow_forecast_not_last_course() -> void:
	for seed_value in range(1, 13):
		var need := ContentPacks.extras("city", false, true, seed_value)
		check(not need.has("city") and need.has("snow") == (RallyStage.look_for(seed_value) == "rally_snow"), "stage forecast replaces previous course")
	check(ContentPacks.extras("mountain", false, true, 0).has("snow"), "unknown stage can still roll snow")


func test_friend_checkpoint_round_trip_and_fallbacks() -> void:
	var rules := RallyRules.new()
	rules.pass_gate(520, 20500)
	rules.pass_gate(540, 45120)
	GameConfig.start_daily("2026-12-02", "1200", rules.share_splits())
	check(GameConfig.daily_splits == rules.checkpoint_ms and not GameConfig.daily_invalid, "cumulative times survive sharing")
	check(Hud.split_gap(2, 0).contains(Loc.t("TIED")) and Hud.split_gap(2, -1) != Hud.split_gap(2, 1), "gate ties and either side of one millisecond")
	rules.reset()
	check(rules.share_splits().is_empty(), "retry clears the previous attempt")
	for bad: String in ["0", "100.100", "20.10", "1..3", "1.2.", "+2", "04", "-1", "45001", "20000.95001", "2.".repeat(101) + "4", "999999999999999"]:
		GameConfig.start_daily("2026-12-02", "1200", bad)
		check(GameConfig.daily_target_m == 1200 and GameConfig.daily_splits.is_empty() and GameConfig.daily_invalid, "bad split series keeps distance only: " + bad)
	GameConfig.start_daily("2026-12-02", "1200")
	check(not GameConfig.daily_invalid and GameConfig.daily_splits.is_empty(), "legacy link needs no gate times")
	GameConfig.start_daily("2026-02-31", "1200", "16000")
	check(GameConfig.daily_invalid and GameConfig.daily_date == GameConfig.today_in_macau() and GameConfig.daily_target_m < 0, "bad day falls back to today's stage with a warning")
	GameConfig.set_mode_index(0)
	GameConfig.rally_seed = 0
	GameConfig.query_applied = false


func test_timing_card_uses_elapsed_and_complete_reference_only() -> void:
	var d := RaceDirector.new()
	d.start(2000, 22)
	d.splits_ms = PackedInt32Array([9000, 23000])
	d.elapsed = 32.0
	d.penalty_ms = 2000
	var card := SectorPractice.breakdown(d, [10000.0, 20000.0, 29000.0])
	check(card.times == [9000, 14000, 9000] and card.delta == [-1000, 4000, 0], "each sector stands on its own, penalties stay in the total")
	for previous: Array in [[], [10000, 20000], [10000, 20000, 0], [10000, 5000, 35000], [10000, null, 35000]]:
		check(SectorPractice.breakdown(d, previous).delta.is_empty(), "no comparison with absent or reversed gates")
	var drill := SectorPractice.new()
	drill.sector = 1
	drill.set_reference([], 32000)
	check(drill.reference_ms == 0, "a legacy whole-run record is not a valid first sector target")
	drill.set_reference([10000, 20000], 32000)
	check(drill.reference_ms == 10000, "complete record sets a sector target")
	var original: Array = card.times.duplicate()
	d.splits_ms.clear()
	check(card.times == original, "retry cannot change the captured sector times")
