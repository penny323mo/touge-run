extends TestCase
## Master Plan §9 / AC-007, AC-008, AC-009 at logic level.


func _run_to(d: RaceDirector, from_s: float, to_s: float, speed: float = 30.0, dt: float = 1.0 / 60.0) -> float:
	var s := from_s
	while s < to_s:
		s += speed * dt
		d.update(dt, s)
	return s


func test_countdown_locks_input_and_is_not_timed() -> void:
	var d := RaceDirector.new()
	var ticks: Array[int] = []
	d.countdown_tick.connect(func(n: int) -> void: ticks.append(n))
	d.start(2000.0, 22.0)
	check(d.input_locked() and d.countdown_number() == 3, "starts locked at 3")
	for i in 170:
		d.update(1.0 / 60.0, 22.0)
	check(d.input_locked() and d.countdown_number() == 1, "still locked at 2.83 s")
	check(d.elapsed == 0.0, "timer does not run during the countdown")
	for i in 15:
		d.update(1.0 / 60.0, 22.0)
	check(not d.input_locked(), "unlocked after 3 s")
	check(ticks == [2, 1, 0], "ticks 2, 1, GO (got %s)" % str(ticks))
	check(d.elapsed < 0.1, "timer starts at GO")


func test_full_run_takes_checkpoints_in_order_and_finishes() -> void:
	var d := RaceDirector.new()
	var done: Array[int] = []
	d.finished.connect(func(ms: int) -> void: done.append(ms))
	d.start(2000.0, 22.0, false)
	check(d.checkpoints.size() == 2, "3 sectors = 2 checkpoints")
	_run_to(d, 22.0, 1965.0)
	check(d.phase == RaceDirector.Phase.FINISHED, "finished")
	check(d.splits_ms.size() == 2 and d.splits_ms[0] < d.splits_ms[1], "two ascending splits")
	check(done.size() == 1 and done[0] == d.final_ms(), "finished signal once with the final time")
	near(d.final_ms() / 1000.0, (1960.0 - 22.0) / 30.0, 0.2, "time matches distance / speed")
	var frozen := d.final_ms()
	d.update(1.0, 1990.0)
	check(d.final_ms() == frozen, "time frozen after the finish")


func test_cannot_finish_by_skipping_checkpoints() -> void:
	var d := RaceDirector.new()
	d.start(2000.0, 22.0, false)
	d.update(0.016, 30.0)
	d.update(0.016, 1975.0)                     # teleport straight to the finish
	check(d.phase == RaceDirector.Phase.RUNNING, "teleporting to the finish does not finish the race")
	check(d.next_checkpoint == 0, "no checkpoint credited for the jump")
	_run_to(d, 1975.0, 1990.0)
	check(d.phase == RaceDirector.Phase.RUNNING, "driving over the line without the checkpoints still does not finish")


func test_driving_backwards_gives_nothing() -> void:
	var d := RaceDirector.new()
	d.start(2000.0, 22.0, false)
	var s := 700.0
	d.update(0.016, 30.0)
	for i in 600:
		s -= 0.5
		d.update(1.0 / 60.0, s)
	check(d.next_checkpoint == 0 and d.phase == RaceDirector.Phase.RUNNING, "reverse driving passes no checkpoint")


func test_reset_penalty_adds_to_final_time_only_while_running() -> void:
	var d := RaceDirector.new()
	d.start(2000.0, 22.0)
	d.add_reset_penalty()
	check(d.penalty_ms == 0, "no penalty during the countdown")
	for i in 200:
		d.update(1.0 / 60.0, 22.0)
	d.add_reset_penalty()
	d.add_reset_penalty()
	check(d.penalty_ms == 2 * RaceDirector.RESET_PENALTY_MS and d.resets == 2, "two penalties")
	check(d.final_ms() == d.time_ms() + d.penalty_ms, "final = time + penalty")


func test_dev_start_is_not_a_valid_record_run() -> void:
	var d := RaceDirector.new()
	d.start(2000.0, 640.0, false)
	check(not d.valid, "starting mid-track is not valid for records")
	d.start(2000.0, 22.0)
	check(d.valid, "starting at the line is valid")


func test_teleport_past_finish_requires_a_real_forward_crossing() -> void:
	var d := RaceDirector.new()
	d.start(1000.0, 22.0, false)
	_run_to(d, 22.0, 672.0)
	check(d.next_checkpoint == 2, "passed both splits before jump")
	for s: float in [965.0, 965.0, 968.0, 952.0]:
		d.update(0.016, s)
		check(d.phase == RaceDirector.Phase.RUNNING, "no finish by teleport, waiting or reversing")
	d.update(0.016, 967.0)
	check(d.phase == RaceDirector.Phase.FINISHED, "a real forward crossing finishes")


func test_finish_progress_excludes_both_grid_and_runoff() -> void:
	var d := RaceDirector.new()
	d.start(1040.0, 20.0, false)
	near(d.timed_progress(), 0.0, 0.001, "zero on grid")
	_run_to(d, 20.0, 510.0)
	near(d.timed_progress(), 0.5, 0.001, "half from grid to flag")
	d.abort()
	near(d.timed_progress(), 0.5, 0.001, "early abort cannot claim the remaining course")
	d.start(1040.0, 20.0, false)
	_run_to(d, 20.0, 1004.0)
	near(d.timed_progress(), 1.0, 0.001, "100 percent at the finish, not the end of the runoff")
