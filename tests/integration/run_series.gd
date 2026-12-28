extends SceneTree
## Drive all nine races via the real input path. A separate file keeps this
## fixture independent of the regular headless save and of player records.

var failures: Array = []
var laps: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
		print("FAIL  ", message)


func _run() -> void:
	SaveService.PATH = "user://touge_series_headless.json"
	SaveService.wipe()
	SaveService.submit("TRK-01", "gt", 123000)
	GameConfig.car_id = "coupe"
	GameConfig.track_id = "TRK-04"
	GameConfig.reverse = true
	GameConfig.set_mode_index(4)
	GameConfig.weather = "rain"
	for group in MountainSeries.SETS.size():
		MountainSeries.begin(group, "gt")
		change_scene_to_file("res://game/scenes/boot/main.tscn")
		await scene_changed
		for stage in 3:
			var game := current_scene
			var run := MountainSeries.current
			var car: ArcadeCar = game.get("car")
			var director: RaceDirector = game.get("director")
			var hud: Hud = game.get("hud")
			_check(hud.line_button.visible and game.get("_line_road") != null and game.get("_coach") == null, "shared line, no time attack coach")
			var path: TrackPath = game.get("track_path")
			_check(run.group == group and run.index == stage, "correct group and round")
			_check(game.get("track_def").id == run.rule.track and game.get("reverse") == run.rule.reverse, "scheduled course and direction")
			_check(game.get("best_ms") == 0 and game.get("ghost_play") == null, "no free-play record or ghost imported")
			(game.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(game, "_on_frame"))
			if stage == 0 and group == 0:
				director.phase = RaceDirector.Phase.RUNNING
				car.wall_hit.emit(3.0)
				game.call("_on_finished", 71000)
				_check(hud.next_button.disabled and not hud.results.series.passed and run.hits == 1, "collision blocks advancement")
				game.call("next_course")
				_check(run.index == 0 and MountainSeries.progress(group).is_empty(), "failed run cannot unlock next")
				hud.retry_button.pressed.emit()
				_check(run.hits == 0 and hud.results.is_empty(), "retry resets this attempt")
			if group == MountainSeries.WEEKLY:
				if stage == 0:
					game.call("_on_finished", 72000)
					_check(hud.next_button.disabled and not hud.results.series.passed, "missing exits blocks weekly progress")
					_check(hud.results.get("cue", "") == "stage_miss", "unsuccessful finish has its own sound")
					hud.retry_button.pressed.emit()
				if stage == 1:
					_check(game.get("theme").get("rain", false), "rain is active on the weekly road")
			var driver := PathDriver.new(path)
			driver.index = path.nearest_index(car.global_position)
			if run.rule.goal == "lead":
				driver.lat_accel_budget = 8.0
			if run.rule.goal == "limit":
				driver.max_speed = 34.0
			# Let the final weekly race reach the finish normally, but deny its
			# isolated file write until the player uses the visible retry button.
			var save_path := SaveService.PATH
			var fail_once := group == MountainSeries.WEEKLY and stage == 2
			if fail_once:
				SaveService.PATH += "/blocked"
			for frame in 10800:
				if director.phase == RaceDirector.Phase.FINISHED:
					break
				# Isolate the score from the on-road order. Leave both vehicles
				# untouched while charging the standard recovery time once.
				if fail_once and director.elapsed > 20.0 and director.resets == 0:
					director.add_reset_penalty()
				game.call("_on_frame", driver.drive(car))
				await physics_frame
				await process_frame
			SaveService.PATH = save_path
			_check(director.phase == RaceDirector.Phase.FINISHED and hud.results.has("series"), "reach finish")
			if not hud.results.has("series"):
				_finish()
				return
			var result: Dictionary = hud.results.series
			if fail_once:
				_check(game.get("rival_finish_s") < 0.0 and not run.passed_by, "player actually held the lead")
				_check(result.passed and result.final_ms == director.time_ms() + RaceDirector.RESET_PENALTY_MS, "finish order is physical, score still includes penalty")
				_check(hud.results.save_failed and hud.next_button.disabled and hud.retry_save.visible, "blocked write offers retry")
				_check(not result.awarded and not hud.results.has("cue") and SaveService.weekly_badges() == 0, "no premature award or sound")
				_check(MountainSeries.progress(group).size() == 2, "first two races survive failed write")
				hud.retry_save.pressed.emit()
				_check(not hud.retry_save.visible and SaveService.weekly_badges() == 1, "retry commits exactly one badge")
			laps.append({"track": run.rule.track, "reverse": run.rule.reverse, "peak": run.peak, "hits": run.hits, "exits": run.good_exits, "links": run.best_link, "result": result})
			print("Round ", group, "/", stage, "   ", laps.back())
			_check(result.passed and not hud.next_button.disabled and not hud.results.save_failed, "goal reached without save errors")
			_check(result.awarded == (stage == 2), "badge awarded exactly at the end")
			_check(hud.results.get("cue", "") == ("stage_award" if stage == 2 else "stage_pass"), "sound follows actual outcome")
			if stage == 2:
				_check(result.get("stage_bests", []) == MountainSeries.progress(group), "shown times are the saved bests")
			if run.rule.has("target"):
				_check(hud.get("series_ready") == true, "live target cleared at the flag")
			_check(not hud.result_action.visible and game.get("ghost_rec").count() == 0, "no sector or ghost data crosses modes")
			SaveService._loaded = false
			SaveService._data = {}
			_check(MountainSeries.progress(group).size() == stage + 1, "progress survives reload")
			_check(SaveService.best_ms("TRK-01", "gt") == 123000 and SaveService.best_ms("TRK-03-REV", "gt") == 0, "free records preserved")
			if not failures.is_empty():
				_finish()
				return
			if group == 0 and stage == 0:
				hud.results_menu_button.pressed.emit()
				await scene_changed
				var board: SeriesBoard = current_scene.get("_series")
				_check(board.visible and board.group == group and board.times.size() == 1, "return to series and resume")
				board.start.pressed.emit()
			else:
				hud.next_button.pressed.emit()
			await scene_changed
		_check(MountainSeries.current == null and current_scene.get("_series").group == (group + 1) % MountainSeries.SETS.size(), "next set offered")
		_check(GameConfig.car_id == "coupe" and GameConfig.track_id == "TRK-04" and GameConfig.reverse and GameConfig.traffic and GameConfig.weather == "rain", "original custom selection restored")
	_finish()


func _finish() -> void:
	var ok := failures.is_empty() and laps.size() == MountainSeries.ROUNDS * MountainSeries.SETS.size()
	print("T2-SERIES SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": failures, "laps": laps}, "  "))
	SaveService.wipe()
	quit(0 if ok else 1)
