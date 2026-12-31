extends SceneTree
## Run with an isolated HOME and GARAGE_TEST_PROFILE=isolated, --headless
## --fixed-fps 60. Tests menu-independent mode selection and both cars
## from the actual start grid. Browser pack requests are tested separately.
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	if OS.get_environment("GARAGE_TEST_PROFILE") != "isolated" or not OS.get_user_data_dir().begins_with(OS.get_environment("HOME") + "/"):
		push_error("Use a disposable garage profile")
		quit(2)
		return
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _run() -> void:
	SaveService.PATH = "user://garage-grid-%d.json" % OS.get_process_id()
	GameConfig.query_applied = true
	GameConfig.online = false
	GameConfig.track_id = "TRK-02"
	for def: Dictionary in CarCatalog.all():
		await _open(def, false)
		await _open(def, true)
	for reason in failures:
		print("FAIL ", reason)
	print("GARAGE GRID ", checks, " checks, ", failures.size(), " failures")
	quit(0 if failures.is_empty() else 1)


func _open(def: Dictionary, drift: bool) -> void:
	GameConfig.set_mode_index(-1 if drift else 2)
	GameConfig.car_id = def.id
	GameConfig.reverse = drift
	var expected := ContentPacks.other_car_id()
	var scene := load("res://game/scenes/boot/main.tscn") as PackedScene
	var game := scene.instantiate() as Node3D
	root.add_child(game)
	await physics_frame
	var car := game.get("car") as ArcadeCar
	var rival := game.get("rival") as ArcadeCar
	var dir := game.get("director") as RaceDirector
	check(car.spec.car_id == def.id and car.look.body == def.body, def.id + " correct player")
	check(car.has_node("Visual/Body") and car.has_node("Visual/Wheels"), def.id + " body and wheels")
	check(dir.phase == RaceDirector.Phase.COUNTDOWN, def.id + " on the grid")
	if drift:
		# Bypass the car-page gate as a direct link could do.
		var allowed := car.spec.can_drift
		check(GameConfig.drift == allowed and game.get("drift_run") == allowed, def.id + " drift eligibility")
		check(GameConfig.mode_key("TRK-02-REV") == ("TRK-02-REV-DRF" if allowed else "TRK-02-REV"),
			def.id + " unsupported mode keeps time-trial record key")
		check(expected.is_empty() and rival == null, def.id + " no opponent in solo")
		print("SOLO ", def.id, " drift ", allowed)
	else:
		check(rival != null and not expected.is_empty(), def.id + " opponent")
		if rival != null:
			check(rival.spec.car_id == expected and rival.look.body == CarCatalog.get_def(expected).body,
				def.id + " loaded opponent matches pack request")
			check(rival.spec.two_wheeler == car.spec.two_wheeler and rival.spec.transmission == car.spec.transmission,
				def.id + " compatible drivetrain")
			check(rival.look.paint != car.look.paint or rival.spec.car_id != def.id, def.id + " distinguishable opponent")
			var spacing := rival.global_position.distance_to(car.global_position)
			check(spacing > .5 * (car.spec.width + rival.spec.width), def.id + " separated grid slots")
			var snd := game.get_node_or_null("RivalSound") as RivalSound
			check(snd != null and snd.rival == rival and snd.listener == car, def.id + " rival audio")
			(game.get("input_adapter") as InputAdapter).frame_ready.disconnect(Callable(game, "_on_frame"))
			for tick in 292:
				game.call("_on_frame", VehicleInputFrame.make(0, 1, 0))
				await physics_frame
				await process_frame
			check(dir.phase == RaceDirector.Phase.RUNNING, def.id + " started")
			check(car.state.speed() > 2. and rival.state.speed() > 2., def.id + " both driving")
			check(car.telemetry.wall_hits == 0 and rival.telemetry.wall_hits == 0 and dir.resets == 0,
				def.id + " clean start")
			print("PAIR ", def.id, " ", expected, " kph ", car.state.speed()*3.6, " ", rival.state.speed()*3.6)
		game.call("set_paused", false)
	game.queue_free()
	await process_frame
	await process_frame
