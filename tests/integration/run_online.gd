extends SceneTree
## T2 online battle through the real race scene. This process is PLAYER 1; a second NetLink in the same
## process plays PLAYER 2 by hand (off the web the links share an in-process bus).
## Seats, the hold until both are loaded, GO, the other car placed from its reports, our reports sent,
## its finish time, and the "left" notice.
## godot --headless --fixed-fps 60 --path . --script tests/integration/run_online.gd

var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		await process_frame
		t += 1.0 / 60.0


func _run() -> void:
	SaveService.wipe()
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.reverse = false
	GameConfig.long_course = false
	GameConfig.versus = 0
	GameConfig.query_applied = true
	var me := NetLink.ensure(self)
	var other := NetLink.new()
	other.name = "OtherPlayer"
	other.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(other)
	me.join(0)
	await _wait(2.2)
	_check(me.room.seat == NetRoom.Seat.ONE, "first in the room: PLAYER 1 (got %d)" % me.room.seat)
	other.join(0)
	other.room.car = "pod"
	other.room.paint = 2
	await _wait(2.5)
	_check(other.room.seat == NetRoom.Seat.TWO, "second in: PLAYER 2 (got %d)" % other.room.seat)
	_check(me.room.has_peer() and me.room.peer.get("car", "") == "pod", "PLAYER 1 sees PLAYER 2 and its car")
	if not fails.is_empty():
		_finish(null)
		return

	GameConfig.online = true
	GameConfig.online_nonce = 42
	SaveService.set_number("steer_level_10", 8)
	SaveService.set_number("brake_level_10", 3)
	SaveService.set_option("racing_line", true)
	ControlPrefs.load_saved(true)
	var main: Node3D = (load("res://game/scenes/boot/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	var car: ArcadeCar = main.get("car")
	var rival: ArcadeCar = main.get("rival")
	var path: TrackPath = main.get("track_path")
	var dir: RaceDirector = main.get("director")
	_check(main.get("_line_road") == null and not (main.get("hud") as Hud).line_button.visible, "no racing line in a network battle")
	_check(ControlPrefs.racing_line and SaveService.option("racing_line", false), "online preserves the solo line preference")
	_check(rival != null and (main.get("rival_def") as Dictionary).get("id", "") == "pod", "the other car is PLAYER 2's own (pod)")
	_check(ControlPrefs.steer_level == 5 and ControlPrefs.brake_level == 0 and not ControlPrefs.auto_gas, "...but online both race with the normal driving help")
	_check(is_equal_approx(car.spec.assist_strength, 0.071), "the car carries the normal assist (%.2f)" % car.spec.assist_strength)
	_check(SaveService.number("steer_level_10", -1) == 8, "the player's own setting is kept for later")
	# changing phone tilt online saves only tilt (review 2026-11-18, B139: it wrote WEAK / OFF over STRONG / ON)
	var tilt_before := ControlPrefs.tilt
	(main.get("hud") as Hud).tilt_button.pressed.emit()
	(main.get("hud") as Hud).tilt_level_button.pressed.emit()
	_check(SaveService.option("tilt", false) != tilt_before, "the tilt change is saved")
	_check(SaveService.number("steer_level_10", -1) == 8 and SaveService.number("brake_level_10", -1) == 3,
		"...and the single-player assist levels are untouched")
	(main.get("hud") as Hud).tilt_button.pressed.emit()
	if rival == null:
		_finish(main)
		return
	var side := (rival.global_position - car.global_position).dot(car.global_transform.basis.x)
	_check(absf(side - 2.0 * Rival.GRID_LATERAL) < 0.3, "PLAYER 1 on the left, PLAYER 2 on the right (%.2f m)" % side)
	await _wait(1.5)
	_check(paused, "the race is held until PLAYER 2 has loaded")
	var c0 := dir.countdown_number()
	# PLAYER 2: takes the start, says it has loaded
	var got_start := false
	var got_go := false
	var t := 0.0
	while t < 4.0 and not got_go:
		for e: Dictionary in other.take_events():
			got_start = got_start or (e["t"] == "start" and int(e.get("n", 0)) == 42)
			got_go = got_go or (e["t"] == "go" and int(e.get("n", 0)) == 42)
		other.room.send({"t": "ld", "n": 42})
		await _wait(0.25)
		t += 0.25
	_check(got_start, "PLAYER 1 repeats the start for PLAYER 2")
	_check(got_go, "PLAYER 1 says GO once both have loaded")
	await _wait(0.5)
	_check(not paused, "the countdown runs after GO (paused=%s, countdown %d -> %d)" % [paused, c0, dir.countdown_number()])

	# wait for the green light, then PLAYER 2 reports a position 120 m down the road
	t = 0.0
	while dir.phase == RaceDirector.Phase.COUNTDOWN and t < 6.0:
		await _wait(0.1)
		t += 0.1
	var target := path.transform_at(120.0, 0.0, 0.05)
	var q := target.basis.get_rotation_quaternion()
	var fwd := -target.basis.z
	var my_reports := 0
	for k in 20:
		other.room.send({"t": "st", "n": 42, "p": [target.origin.x, target.origin.y, target.origin.z], "q": [q.x, q.y, q.z, q.w], "v": [0, 0, 0]})
		await _wait(0.1)
		for e: Dictionary in other.take_events():
			if e["t"] == "st" and int(e.get("n", 0)) == 42:
				my_reports += 1
	var off := rival.global_position.distance_to(target.origin)
	_check(off < 1.0, "the other car is drawn where PLAYER 2 reported it (%.2f m off)" % off)
	_check(my_reports >= 12, "PLAYER 1 reports its own car about 10 times a second (%d in 2 s)" % my_reports)
	notes.append("rival %.2f m from its report; %d own reports in 2 s; fwd check %.2f" % [off, my_reports, (-rival.global_basis.z).dot(fwd)])
	_check((-rival.global_basis.z).dot(fwd) > 0.95, "...and pointing the way it reported")
	_check(float(main.call("rival_gap_m")) > 50.0, "the HUD gap uses the other car's place on the road (%.0f m)" % float(main.call("rival_gap_m")))

	# The race clock does not stop for one player (review 2026-11-18): the pause menu (and a phone going
	# to the background, which opens it) leaves the race running.
	var t_before := dir.elapsed
	var opponent := main.get("_opponent_audio") as RivalSound
	main.call("set_paused", true)
	# Keep the network feed fresh. The normal stale-packet timeout must not be the reason for silence.
	var packet := {"t": "st", "n": 42, "p": [target.origin.x, target.origin.y, target.origin.z], "q": [q.x, q.y, q.z, q.w], "v": [0, 0, 0]}
	other.room.send(packet)
	await _wait(0.15)
	_check(opponent._engine.volume_db <= -79.0 and float(main.get("_net_age")) < 0.5, "pause menu silences a fresh opponent")
	await _wait(0.85)
	_check(not paused and dir.elapsed > t_before + 0.8, "online pause menu: the race clock runs on (%.2f -> %.2f s)" % [t_before, dir.elapsed])
	main.call("_on_interrupted", "visibility_hidden")
	await _wait(0.5)
	_check(not paused and car.input_frame.throttle == 0.0, "going to the background: inputs released, race not stopped")
	other.room.send(packet)
	await _wait(0.1)
	_check(float(main.get("_net_age")) < 0.4, "position received while the menu was open")
	main.call("set_paused", false)
	var old_packet := packet.duplicate()
	old_packet["n"] = 41
	other.room.send(old_packet)
	await _wait(0.15)
	_check(opponent.stale and opponent._engine.volume_db <= -79.0, "neither the paused packet nor an earlier race may restart the sound")
	other.room.send(packet)
	await _wait(0.15)
	_check(opponent._engine.volume_db > -79.0 and not opponent.stale, "new position after resuming restores opponent sound")
	other.room.send({"t": "fin", "n": 42, "ms": 61234})
	await _wait(0.3)
	_check(is_equal_approx(float(main.get("rival_finish_s")), 61.234), "PLAYER 2's finish time is taken as reported (%.3f)" % float(main.get("rival_finish_s")))

	other.take_events()
	other.room.send({"t": "ld", "n": 42})
	await _wait(0.2)
	var replayed := other.take_events().any(func(e: Dictionary) -> bool: return e.t == "go" and e.n == 42 and e.has("elapsed_ms"))
	_check(replayed, "a repeated load after a dropped GO includes the missed time")

	# result card: decided by both finish times, never by a guess while PLAYER 2's time is on its way
	var hud: Hud = main.get("hud")
	var keep := float(main.get("rival_finish_s"))
	main.set("rival_finish_s", -1.0)
	hud.results = {"final_ms": 61300, "versus": {"win": true, "gap_s": 0.5, "rival": "x"}}
	main.call("_net_result")
	_check(bool(hud.results["versus"].get("pending", false)), "own finish first: wait until it is certain")
	# with reset penalties this player's time runs out 3 s after the car crossed the line: the other car
	# short of the line before then may still beat it (review 2026-11-18, B139: WIN, then LOSE)
	main.set("_net_fin_ms", Time.get_ticks_msec() + 3000)
	other.room.send({"t": "st", "n": 42, "p": [target.origin.x, target.origin.y, target.origin.z], "q": [q.x, q.y, q.z, q.w], "v": [0, 0, 0]})
	await _wait(0.4)
	_check(bool(hud.results["versus"].get("pending", false)), "other car short of the line before this player's penalised time ran out: still waiting (%s)" % str(hud.results["versus"]))
	# this player crossed the line at tick 1 ms (headless runs are fast: the process may be < 0.5 s old)
	main.set("_net_fin_ms", 1)
	other.room.send({"t": "st", "n": 42, "p": [target.origin.x, target.origin.y, target.origin.z], "q": [q.x, q.y, q.z, q.w], "v": [0, 0, 0]})
	await _wait(0.4)
	var first: Dictionary = hud.results["versus"]
	_check(not first.get("pending", false) and first["win"] and first.get("ahead", false), "PLAYER 2 seen short of the line after the finish: YOU WIN (%s, behind_after %s, latency %s, phase %s)" % [str(first), str(main.get("_net_behind_after")), str((main.get("net") as NetLink).room.latency), str(dir.phase)])
	main.set("rival_finish_s", keep)
	main.call("_net_result")
	var vs: Dictionary = hud.results["versus"]
	_check(not vs.get("pending", false) and not vs["win"] and absf(float(vs["gap_s"]) - 0.066) < 0.001, "61.300 vs 61.234: PLAYER 1 loses by 0.066 s (%s)" % str(vs))
	hud.results = {}
	other.leave()
	await _wait(0.4)
	_check(String(main.get("_split_text")) == Loc.t("The other player has left"), "PLAYER 1 is told the other player left ('%s')" % String(main.get("_split_text")))
	_finish(main)


func _finish(main: Node) -> void:
	var ok := fails.is_empty()
	print("%s  online_battle" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	for x: String in notes: print("      · ", x)
	print("\nT2-ONLINE SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	GameConfig.online = false
	if main != null:
		main.queue_free()
	await process_frame
	quit(0 if ok else 1)
