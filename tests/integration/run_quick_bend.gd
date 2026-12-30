extends SceneTree
## Disposable-profile exercise of the real Macau race and pause controls.
## Use --headless --fixed-fps 60. No open-world teleport or dev start.
var errors := 0
var scene: Node3D
var car: ArcadeCar
var driver: PathDriver
var route: TrackPath
var ui: Hud
var clock: RaceDirector


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or DisplayServer.get_name() != "headless":
		push_error("Use an isolated headless test profile")
		quit(2)
		return
	run()


func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		push_error(message)


func drive_to(metres: float, steps: int) -> void:
	driver.index = route.nearest_index(car.global_position)
	for tick in steps:
		if clock.phase == RaceDirector.Phase.FINISHED or route.distance_at(driver.index) >= metres:
			return
		scene.call("_on_frame", driver.drive(car))
		await physics_frame
		await process_frame
	check(false, "timeout driving to %.1f m" % metres)


func pause_here() -> void:
	scene.call("toggle_pause")
	check(paused and ui.pause_panel.visible, "pause is open")


func run() -> void:
	SaveService.PATH = "user://quick_bend_%d.json" % OS.get_process_id()
	GameConfig.track_id = "TRK-15"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.time_of_day = "day"
	GameConfig.set_mode_index(0)
	scene = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(scene)
	await physics_frame
	car = scene.get("car")
	route = scene.get("track_path")
	clock = scene.get("director")
	ui = scene.get("hud")
	driver = PathDriver.new(route)
	(scene.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(scene, "_on_frame"))
	var start := car.global_position
	var gates := clock.checkpoints.duplicate()
	var title := ui.title_text
	var key := String(scene.call("_key"))
	var ghost := GhostRun.path_for(key, "gt")
	var had_ghost := FileAccess.file_exists(ghost)
	var bytes := FileAccess.get_file_as_bytes(ghost) if had_ghost else PackedByteArray()
	pause_here()
	check(not ui.practice_switch.visible, "no drill on countdown")
	ui.resume_button.pressed.emit()
	await drive_to(136.0, 1000)
	pause_here()
	check(not ui.practice_switch.visible, "no drill on the straight")
	ui.resume_button.pressed.emit()

	# First inspect the second half of Lisboa. Resume must leave timing,
	# controls, checkpoints and eligibility untouched.
	await drive_to(1850.0, 4000)
	var elapsed := clock.time_ms()
	pause_here()
	var current := scene.get("_recent_bend") as SectorPractice
	if current == null:
		check(false, "no current corner at Lisboa")
		quit(1)
		return
	check(current.corner == 3 and current.speeds.is_empty() and not current.last_pass, "unfinished T3 has no fabricated exit")
	check(ui.practice_switch.is_visible_in_tree() and not ui.practice_switch.get_rect().intersects(ui.resume_button.get_rect()), "separate buttons")
	var label := ui.practice_switch.text
	ui.practice_switch.pressed.emit()
	await process_frame
	check(ui.practice_switch.text != label and ui.practice_switch.size.x <= 320.1, "confirmation fits the pause panel")
	check(paused and clock.valid and clock.time_ms() == elapsed, "one press preserves the attempt")
	ui.controls_button.pressed.emit()
	ui.controls_back_button.pressed.emit()
	check(ui.practice_switch.text == label, "opening another panel cancels confirmation")
	ui.resume_button.pressed.emit()
	check(not paused and not scene.get("_practising") and clock.valid and clock.time_ms() == elapsed, "resume is lossless")
	await drive_to(1890.0, 300)
	for case in ["auto", "dev", "daily"]:
		match case:
			"auto": scene.set("_auto", driver)
			"dev": scene.set("_run_counts", false)
			"daily": GameConfig.daily_date = "2026-12-18"
		pause_here()
		check(not ui.practice_switch.visible, case + " excluded")
		ui.resume_button.pressed.emit()
		scene.set("_auto", null)
		scene.set("_run_counts", true)
		GameConfig.daily_date = ""
	pause_here()
	var recent := scene.get("_recent_bend") as SectorPractice
	if recent == null:
		check(false, "T3 not offered after exit")
		quit(1)
		return
	var speeds := recent.speeds.duplicate()
	check(recent.corner == 3 and recent.last_pass and speeds.has_all(["entry", "low", "exit"]), "actual speeds after exit")
	ui.practice_switch.pressed.emit()
	check(paused and not scene.get("_practising"), "new pause needs its own confirmation")
	ui.practice_switch.pressed.emit()
	check(not paused and scene.get("_practising") and not clock.valid, "practice separated from full race")
	check(clock.timing_gate == recent.start_s and clock.finish_s == recent.finish_s and clock.checkpoints.is_empty(), "only the bend is timed")
	var launch := route.distance_at(route.nearest_index(car.global_position))
	check(launch <= recent.start_s - 78.0 and launch >= recent.start_s - 153.0, "run-up takes place before the bend")
	await drive_to(recent.start_s - 26.0, 1200)
	check(clock.time_ms() == 0, "cold run-up is untimed")
	# A failed write cannot promote the result to a personal best. If
	# the player repeats instead, the latest completed pass is still known.
	var original_path := SaveService.PATH
	SaveService.PATH += "/unwritable"
	await drive_to(INF, 1400)
	SaveService.PATH = original_path
	check(clock.phase == RaceDirector.Phase.FINISHED and clock.final_ms() > 0, "drill finishes")
	check(ui.results.get("last_pass", false) and ui.results.get("previous", {}) == speeds, "comparison comes from the full lap attempt")
	check(ui.results.get("reference_ms", -1) == 0, "no fake full lap clock")
	var unsaved: Dictionary = ui.results.get("speeds", {}).duplicate()
	check(ui.retry_save.is_visible_in_tree() and ui.results.save_failed and not unsaved.is_empty(), "write failure is presented")
	check(SaveService.best_ms(recent.record_key(key), "gt") == 0, "failed write sets no record")
	ui.retry_button.pressed.emit()
	var normal_pace := driver.max_speed
	driver.max_speed = 11.0
	await drive_to(INF, 1800)
	driver.max_speed = normal_pace
	check(ui.results.get("last_pass", false) and ui.results.get("previous", {}) == unsaved, "compare with the unsaved pass on repeat")
	check(SaveService.best_ms(recent.record_key(key), "gt") == clock.final_ms(), "only the practice best is recorded")
	print("QUICK ", key, " T", recent.corner, " launch ", launch, " gates ", recent.start_s, " ", recent.finish_s, " full attempt ", speeds, " practice ", ui.results.get("speeds", {}), " time ", clock.final_ms())
	# With a slower PB already on disk, lose a faster write. The speed
	# comparison on the next attempt uses that pass, but the clock and
	# saved sample still belong to the slower PB until a commit succeeds.
	var previous_ms := clock.final_ms()
	var on_disk := SaveService.corners(recent.record_key(key), "gt").duplicate(true)
	ui.retry_button.pressed.emit()
	SaveService.PATH += "/unwritable"
	await drive_to(INF, 1800)
	SaveService.PATH = original_path
	check(ui.results.save_failed and clock.final_ms() < previous_ms, "faster pass could not save")
	check(not ui.results.get("last_pass", true) and ui.results.get("previous", {}) == on_disk, "retry uses the best practice sample")
	var faster: Dictionary = ui.results.get("speeds", {}).duplicate()
	check(faster != on_disk and not faster.is_empty(), "different real corner speeds")
	check(SaveService.corners(recent.record_key(key), "gt") == on_disk and ui.results.best_ms == previous_ms, "old PB remains intact")
	ui.retry_button.pressed.emit()
	driver.max_speed = 9.0
	await drive_to(INF, 1800)
	driver.max_speed = normal_pace
	check(clock.final_ms() > previous_ms and not ui.results.save_failed, "next lap is slower than saved best")
	check(ui.results.get("last_pass", false) and ui.results.get("previous", {}) == faster, "faster unsaved speeds take priority for one comparison")
	check(SaveService.corners(recent.record_key(key), "gt") == on_disk, "no accidental promotion of the failed record")
	ui.retry_button.pressed.emit()
	await drive_to(INF, 1800)
	check(not ui.results.get("last_pass", true) and ui.results.get("previous", {}) == on_disk, "return to the stored speed comparison")
	check(ui.results.best_ms == clock.final_ms() and clock.final_ms() < previous_ms, "a later success can still beat the previous best")
	print("PB retained ", previous_ms, " failed ", faster, " new best ", clock.final_ms())
	ui.retry_button.pressed.emit()
	await drive_to(recent.start_s - 26.0, 1200)
	pause_here()
	ui.practice_switch.pressed.emit()
	check(paused and scene.get("_practising"), "one press cannot throw away the drill")
	ui.practice_switch.pressed.emit()
	check(not paused and not scene.get("_practising") and clock.valid, "full race regained")
	check(clock.time_ms() == 0 and clock.checkpoints == gates and clock.timing_gate < 0.0 and clock.splits_ms.is_empty(), "full timing and split gates restored")
	check(car.global_position.distance_to(start) < .1 and ui.title_text == title and ui.timer_label.is_empty() and ui.results.is_empty(), "full grid and HUD restored")
	check(SaveService.best_ms(key, "gt") == 0 and SaveService.best_splits(key, "gt").is_empty() and SaveService.corners(key, "gt").is_empty(), "full run data is clean")
	check(had_ghost == FileAccess.file_exists(ghost) and (not had_ghost or bytes == FileAccess.get_file_as_bytes(ghost)), "full ghost is untouched")
	scene.queue_free()
	await process_frame
	print("QUICK errors ", errors)
	quit(1 if errors else 0)
