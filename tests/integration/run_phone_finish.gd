extends SceneTree
## Drive through the finish with the production update path. Only the last
## render delta is synthetic. Run with a disposable profile and fixed fps.
var failures := 0


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or DisplayServer.get_name() != "headless":
		push_error("Use an isolated headless test profile")
		quit(2)
		return
	run()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func run() -> void:
	SaveService.wipe()
	GhostRun.wipe("TRK-02", "gt")
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.set_mode_index(0)
	var scene: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	var route: TrackPath = scene.get("track_path")
	var car: ArcadeCar = scene.get("car")
	var clock: RaceDirector = scene.get("director")
	var hud: Hud = scene.get("hud")
	(scene.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(scene, "_on_frame"))
	scene.set_process(false)
	scene.set("is_phone", true)
	scene.call("set_quality_low", false)
	SaveService.set_number(QualityLadder.AUTO_KEY, 4)
	scene.call("_apply_saved_quality")
	var ladder: QualityLadder = scene.get("_phone_pacing")
	for case in ["hitch", "pause", "dropped", "smooth"]:
		if case != "hitch":
			hud.retry_button.pressed.emit()
		var driver := PathDriver.new(route)
		driver.index = route.nearest_index(car.global_position)
		var crossed := false
		for frame in 8400:
			scene.call("_on_frame", driver.drive(car))
			await physics_frame
			await process_frame
			var next := route.nearest_index(car.global_position, int(scene.get("_progress_index")))
			var delta := 1.0 / 60.0
			if route.distance_at(next) >= clock.finish_s:
				check(not crossed and clock.phase == RaceDirector.Phase.RUNNING, "one crossing")
				check(ladder.next_grid_tier(4) == 2, "eligible before the final frame")
				crossed = true
				if case == "smooth":
					# Probe exclusions with a complete, otherwise eligible streak.
					for reason in ["manual", "invalid", "auto", "test", "failed", "daily"]:
						match reason:
							"manual": scene.set("_quality_locked", true)
							"invalid": clock.valid = false
							"auto": scene.set("_auto", driver)
							"test": scene.set("_run_counts", false)
							"failed": hud.results["save_failed"] = true
							"daily": GameConfig.daily_date = "2026-12-10"
						scene.call("_remember_phone_recovery")
						check(SaveService.number(QualityLadder.AUTO_KEY, -1) == 4, "blocked for " + reason)
						scene.set("_quality_locked", false)
						clock.valid = true
						scene.set("_auto", null)
						scene.set("_run_counts", true)
						hud.results.erase("save_failed")
						GameConfig.daily_date = ""
				match case:
					"hitch": delta = 0.05
					"pause":
						scene.call("set_paused", true)
						scene.call("set_paused", false)
					"dropped": scene.set("_phone_dropped", true)
			scene.call("_process", delta)
			if clock.phase == RaceDirector.Phase.FINISHED:
				break
		var tier := SaveService.number(QualityLadder.AUTO_KEY, -1)
		check(crossed and clock.valid and clock.phase == RaceDirector.Phase.FINISHED, "full race")
		check(scene.get("_phone_step") == 4, "no resizing at finish")
		check(tier == (2 if case == "smooth" else 4), "saved tier after " + case)
		print("PHONE ", case, " ", clock.final_ms(), " tier ", tier)
		if tier != 4 and case != "smooth":
			SaveService.set_number(QualityLadder.AUTO_KEY, 4)
	hud.retry_button.pressed.emit()
	check(scene.get("_phone_step") == 2 and scene.get("fx_on"), "next grid uses the new tier")
	scene.queue_free()
	await process_frame
	print("PHONE errors ", failures)
	quit(1 if failures else 0)
