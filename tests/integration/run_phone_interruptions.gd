extends SceneTree
## Exercise the production quality and retry path with controlled frame gaps.
## Use only with an isolated profile. These are policy checks, not timings.
var failures := 0
var race: Node3D
var clock: RaceDirector
var path: TrackPath


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or DisplayServer.get_name() != "headless":
		push_error("Use a disposable, headless test profile")
		quit(2)
		return
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func verify(live: int, saved: int, reason: String) -> void:
	var step: int = race.get("_phone_step")
	var stored := SaveService.number(QualityLadder.AUTO_KEY, 0)
	print("INTERRUPTION ", reason, " live ", step, " saved ", stored)
	check(step == live and stored == saved, reason)
	check(root.msaa_3d == QualityLadder.phone_msaa(live) and race.get("fx_on") == (live < 3), reason + " rendering")


func frames(n: int, seconds: float) -> void:
	for i in n:
		race.call("_auto_quality", {}, seconds)


func interrupted_window() -> void:
	frames(28, 1.0 / 60.0)
	frames(9, .12)


func retry() -> void:
	(race.get("hud") as Hud).retry_button.pressed.emit()
	clock.start(path.length, 22.0, false)


func run() -> void:
	SaveService.wipe()
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	race = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(race)
	await physics_frame
	race.set_process(false)
	path = race.get("track_path")
	clock = race.get("director")
	race.set("is_phone", true)
	race.call("set_quality_low", false)
	clock.start(path.length, 22.0, false)
	frames(600, 1.0 / 60.0)
	frames(1, .12)
	frames(100, 1.0 / 60.0)
	verify(0, 0, "isolated hitch")
	retry()
	# Two interruptions do not lower the adaptation threshold. Both
	# windows still average over 50 FPS, with very few late frames.
	for repeat in 2:
		frames(2, .10)
		frames(79, 1.0 / 60.0)
	verify(0, 0, "two 100 ms gaps alone do not trigger a reduction")
	retry()
	interrupted_window()
	verify(1, 0, "quick frames broken by long stalls")
	frames(2500, 1.0 / 60.0)
	verify(1, 0, "no resizing to recover while steering")
	retry()
	verify(0, 0, "retry restores previous Auto")
	frames(38, 1.0 / 24.0)
	verify(1, 1, "persistent 24 FPS survives a new grid")
	retry()
	interrupted_window()
	interrupted_window()
	verify(4, 1, "second burst protects the current race only")
	retry()
	verify(1, 1, "restore the previous tier, not necessarily full quality")
	interrupted_window()
	interrupted_window()
	frames(38, 1.0 / 24.0)
	verify(4, 4, "continued real pressure at the floor")
	retry()
	verify(4, 4, "sustained pressure sticks")
	race.call("_toggle_quality")
	frames(2200, 1.0 / 60.0)
	retry()
	verify(4, 4, "manual low stays low")
	race.call("_toggle_quality")
	verify(0, 0, "reselecting Auto still resets the remembered tier")
	for i in 185:
		frames(1, .051 if i % 7 == 0 else 1.0 / 60.0)
	check(SaveService.number(QualityLadder.AUTO_KEY, 0) > 0, "regular hitches are not classed as long interruptions")
	race.queue_free()
	await process_frame
	print("INTERRUPTION errors ", failures)
	quit(1 if failures else 0)
