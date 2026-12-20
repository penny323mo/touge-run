extends TestCase


func test_clean_round_and_restart() -> void:
	var run := MountainSeries.new()
	run.rule = MountainSeries.SETS[0].rounds[0]
	run.hits = 1
	check(not run.failure(60000, 0).is_empty(), "wall hit fails the clean round")
	run.reset()
	check(not run.failure(60000, 1).is_empty(), "recovery also fails a clean round")
	check(run.failure(60000, 0).is_empty(), "retry clears contact history")
	check(not run.finish(60000, 0, false, true).passed, "invalid starts cannot pass")


func test_limit_uses_displayed_speed_and_holds_peak() -> void:
	var run := MountainSeries.new()
	run.rule = MountainSeries.SETS[0].rounds[1]
	run.observe(130.4, 0)
	check(run.failure(60000, 0).is_empty(), "a displayed 130 is legal")
	run.observe(130.6, 0)
	run.observe(40.0, 0)
	check(not run.failure(61000, 0).is_empty(), "slowing down does not erase a peak of 131")
	run.reset()
	check(run.peak == 0, "retry clears the peak")


func test_deadline_and_lead_are_strict() -> void:
	var run := MountainSeries.new()
	run.rule = MountainSeries.SETS[0].rounds[2]
	check(run.failure(85000, 0).is_empty() and not run.failure(85001, 0).is_empty(), "penalties count toward the inclusive deadline")
	run.rule = MountainSeries.SETS[1].rounds[2]
	run.observe(120, 1)
	check(not run.finish(60000, 0, true, true).passed, "passing the rival back does not restore a perfect lead")
	run.reset()
	check(not run.finish(60000, 0, true, false).passed and run.finish(60000, 0, true, true).passed, "must win at the line too")


func test_progress_is_ordered_persistent_and_independent() -> void:
	SaveService.wipe()
	SaveService.submit("TRK-01", "gt", 40000)
	SaveService.set_number("versus", 3)
	check(not SaveService.save_round("cup", 1, 10000, "gt"), "locked race cannot be skipped")
	check(SaveService.save_round("licence", 0, 30000, "coupe"), "first round saved")
	check(SaveService.save_round("licence", 0, 40000, "coupe"), "retry cannot advance twice")
	SaveService._loaded = false
	SaveService._data = {}
	check(MountainSeries.progress(0) == [30000] and MountainSeries.resume_index(0) == 1, "fresh load resumes second round")
	check(MountainSeries.progress(1).is_empty() and SaveService.best_ms("TRK-01", "gt") == 40000, "cup and free time unchanged")
	check(SaveService.last_series("licence_car", "") == "coupe", "previous car restored")
	var path := SaveService.PATH
	SaveService.PATH = "user://missing-series-dir/save.json"
	check(not SaveService.save_round("licence", 1, 40000, "gt") and MountainSeries.resume_index(0) == 1, "write failure keeps last successful round")
	SaveService.PATH = path
	check(SaveService.save_round("licence", 1, 70000, "gt") and SaveService.save_round("licence", 2, 66000, "gt"), "all three complete")
	check(MountainSeries.resume_index(0) == 0 and MountainSeries.progress(0).size() == 3, "completed set offers a replay")
	check(SaveService.save_round("licence", 0, 45000, "gt") and MountainSeries.resume_index(0) == 1 and MountainSeries.progress(0) == [30000, 70000, 66000], "replay resumes but retains the badge and bests")
	check(SaveService.clear_records() and MountainSeries.progress(0).is_empty() and SaveService.number("versus", 0) == 3, "clearing records keeps options and removes badges")
	SaveService.wipe()


func test_weekly_route_changes_on_monday_in_macau() -> void:
	var w := MountainSeries.week_number("2026-12-14")
	check(MountainSeries.week_number("2026-12-20") == w, "Sunday is still this week")
	check(MountainSeries.week_number("2026-12-21") == w + 1, "new Monday")
	check(MountainSeries.week_number("2026-12-31") == MountainSeries.week_number("2027-01-01"), "New Year is not a second reset")
	var seen := {}
	for k in 60:
		var card := MountainSeries.lineup(MountainSeries.WEEKLY, w + k)
		var roads := {}
		check(card.rounds.size() == 3 and card != MountainSeries.lineup(MountainSeries.WEEKLY, w + k + 1), "changes across weeks")
		for stage: Dictionary in card.rounds:
			var road := TrackCatalog.get_def(stage.track)
			roads[stage.track] = true
			check(road.id == stage.track, "all scheduled tracks exist")
			if stage.goal == "wet":
				check(stage.weather == "rain" and TrackTheme.with_conditions(road.theme, stage.time, stage.weather).get("rain", false), "real wet stage")
			var key := TrackCatalog.run_key(road, stage.reverse)
			if stage.has("target") and not seen.has(key):
				var path := TrackCatalog.build_path(road, stage.reverse)
				var flow := CornerFlow.new(path, CarSpec.new())
				seen[key] = flow.available(path.index_at(22), path.index_at(path.length - 40))
			if stage.has("target"):
				check(seen[key] > stage.target, "room for a missed group on %s" % key)
		check(roads.size() == 3, "three distinct courses")
	check(MountainSeries.lineup(2, w).rounds == MountainSeries.lineup(2, w).rounds, "stable across board loads")


func test_week_stays_attached_to_the_started_run_and_awards_once() -> void:
	SaveService.wipe()
	SaveService.save_round("cup", 0, 95000, "coupe")
	var w := MountainSeries.week_number("2026-12-14")
	MountainSeries.begin(MountainSeries.WEEKLY, "gt", w)
	var run := MountainSeries.current
	check(not run.finish(10000, 0, true, true).passed, "missing link fails")
	run.observe(100, 0, 2, 2)
	var r := run.finish(92000, 0, true, true)
	check(r.passed and run.store(r) and not r.awarded, "first stage")
	run.prepare(1)
	check(GameConfig.weather == "rain" and not run.finish(88000, 0, true, true).passed, "rain asks for its own clean corners")
	run.observe(90, 0, 1, 3)
	r = run.finish(88000, 0, true, true)
	check(r.passed and run.store(r), "total exits can be apart")
	run.prepare(2)
	check(GameConfig.chase and GameConfig.chase_lead and GameConfig.weather == "", "clear-weather defender")
	check(not run.finish(80000, 0, true, false).passed, "must actually beat rival")
	check(not run.finish(80000, 0, false, true).passed, "unranked run cannot earn the badge")
	r = run.finish(80000, 0, true, true)
	var path := SaveService.PATH
	SaveService.PATH += "/blocked"
	check(not run.store(r) and not r.awarded, "no award after failed write")
	SaveService.PATH = path
	check(run.store(r) and r.awarded and SaveService.weekly_badges() == 1, "one weekly badge")
	check(r.get("stage_bests", []) == [92000, 88000, 80000], "award shows the three committed times")
	check(r.get("roads", []) == ["TRK-01", "TRK-04", "TRK-12"], "original event order")
	check(run.store(r) and not r.awarded and SaveService.weekly_badges() == 1, "no duplicate badge")
	r = run.finish(83000, 0, true, true)
	check(run.store(r) and not r.awarded and r.get("stage_bests", []) == [92000, 88000, 80000] and r.final_ms == 83000, "separate current time and historical bests")
	MountainSeries.leave()
	MountainSeries.returning = -1
	SaveService._data = {}
	SaveService._loaded = false
	check(MountainSeries.progress(2, w + 1).is_empty() and MountainSeries.progress(2, w).size() == 3, "clean new week, preserved old week")
	check(MountainSeries.progress(1) == [95000] and SaveService.weekly_badges() == 1, "cup and historic badge survive")
	check(not SaveService.save_round("weekly_other", 0, 200, "gt"), "no arbitrary save key")
	check(SaveService.clear_records() and SaveService.weekly_badges() == 0, "clear includes the weekly record")
	SaveService.wipe()
