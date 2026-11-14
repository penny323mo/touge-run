extends TestCase


func test_tail_time_and_closest_gap() -> void:
	var c := Chase.new()
	for i in 60:
		c.step(1.0 / 60.0, 40.0)
	check(c.tail_s == 0.0 and is_equal_approx(c.closest_m, 40.0), "40 m back: closing, but not on its tail yet")
	for i in 120:
		c.step(1.0 / 60.0, 9.0)
	check(absf(c.tail_s - 2.0) < 0.02 and is_equal_approx(c.closest_m, 9.0), "2 s within %.0f m counts as tail time (%.2f s)" % [Chase.TAIL_M, c.tail_s])
	check(c.passes == 0 and not c.escaped, "no pass yet")


func test_pass_is_counted_once_per_move() -> void:
	var c := Chase.new()
	c.step(0.1, 5.0)
	c.step(0.1, -1.0)
	c.step(0.1, -8.0)
	check(c.passes == 1, "going from behind to in front is one pass")
	c.step(0.1, 3.0)
	c.step(0.1, -2.0)
	check(c.passes == 2, "passed back and passed again: two")
	var t := c.tail_s
	c.step(1.0, -4.0)
	check(c.tail_s == t, "leading is not tail time")


func test_rival_gets_away_only_after_a_sustained_gap() -> void:
	var c := Chase.new()
	for i in 170:
		c.step(1.0 / 60.0, Chase.ESCAPE_M + 5.0)
	check(not c.escaped, "under %.0f s out of range: still on" % Chase.ESCAPE_HOLD_S)
	c.step(0.1, Chase.ESCAPE_M - 5.0)
	for i in 170:
		c.step(1.0 / 60.0, Chase.ESCAPE_M + 5.0)
	check(not c.escaped, "closing back in restarts the clock")
	for i in 20:
		c.step(1.0 / 60.0, Chase.ESCAPE_M + 5.0)
	check(c.escaped, "%.0f s beyond %.0f m: it got away" % [Chase.ESCAPE_HOLD_S, Chase.ESCAPE_M])
	c.reset()
	check(not c.escaped and c.tail_s == 0.0 and c.passes == 0 and is_equal_approx(c.closest_m, Chase.HEAD_M), "retry starts clean")


func test_warning_ramps_up_before_the_limit() -> void:
	check(Chase.danger(Chase.HEAD_M) == 0.0, "no warning at the starting gap")
	check(Chase.danger(Chase.WARN_M + 1.0) > 0.0 and Chase.danger(Chase.ESCAPE_M) == 1.0, "warning from %.0f m, full at %.0f m" % [Chase.WARN_M, Chase.ESCAPE_M])
	check(Chase.danger(-30.0) == 0.0, "none when leading")
	check(Chase.WARN_M > Chase.HEAD_M + 30.0 and Chase.ESCAPE_M > Chase.WARN_M + 30.0, "the limits leave room after the start")


func test_abort_ends_the_run_without_a_valid_result() -> void:
	var d := RaceDirector.new()
	d.start(1000.0, 22.0, false)
	d.update(1.0, 60.0)
	var got: Array = []
	d.finished.connect(func(ms: int) -> void: got.append(ms))
	d.abort()
	check(d.phase == RaceDirector.Phase.FINISHED and not d.valid and got.size() == 1, "abort: finished, not valid, signal sent once")
	d.abort()
	check(got.size() == 1, "a second abort does nothing")


func test_chase_strings_are_translated() -> void:
	for k: String in ["MODE:  CHASE", "CHASE", "GAP  %d m", "LEADING  %d m", "LOSING THEM!  %d m", "%s got away", "on its tail %.1f s", "battle over - not recorded", "MODE:  LEAD", "LEAD", "ON YOUR TAIL!  %d m", "OVERTAKEN!  %d m", "under pressure %.1f s"]:
		check(Loc.ZH.has(k), "missing translation: %s" % k)


func test_lead_battle_reads_the_gap_from_the_rivals_seat() -> void:
	var c := Chase.new()
	c.lead = true
	c.reset()
	check(is_equal_approx(c.closest_m, Chase.LEAD_HEAD_M), "starts with the rival %.0f m behind" % Chase.LEAD_HEAD_M)
	for i in 60:
		c.step(1.0 / 60.0, -8.0)
	check(absf(c.tail_s - 1.0) < 0.02 and c.passes == 0, "rival 8 m behind for 1 s = 1 s under pressure")
	c.step(0.1, 1.0)
	check(c.passes == 0, "nose ahead is not a pass yet")
	c.step(0.1, 4.0)
	c.step(0.1, 1.0)
	c.step(0.1, 4.0)
	check(c.passes == 1, "rival clear in front = it got by, counted once")
	c.step(0.1, -3.0)
	for i in 200:
		c.step(1.0 / 60.0, -(Chase.ESCAPE_M + 10.0))
	check(c.escaped, "rival left far behind = the player pulled away")
