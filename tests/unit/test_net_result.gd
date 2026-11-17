extends TestCase
## Two players crossing the line within one second of each other (Penny 2026-11-17: "大家喺一秒內互相衝線，
## 判斷方式有冇問題？"). Simulated in real time: who crosses when, how long each finish message takes,
## and how far apart the two race clocks started. Checks what each card shows when it opens (after the
## FINISH banner) and whether it changes afterwards.

const BANNER := 1.2      ## main.gd NET_BANNER_S: the card opens this long after one's own finish


## One race. a_real / b_real: real crossing times (s). delay: one-way message delay. clock_err: B's
## clock started this much later than A's (so B's own time reads clock_err less). latency: what both
## measured. Returns {a_open, b_open, a_final, b_final, flips}.
func _race(a_real: float, b_real: float, delay: float, clock_err: float, latency: float) -> Dictionary:
	var a_time := a_real
	var b_time := b_real - clock_err
	var out := {"flips": 0}
	for side: String in ["a", "b"]:
		var mine_real := a_real if side == "a" else b_real
		var mine := a_time if side == "a" else b_time
		var theirs := b_time if side == "a" else a_time
		var their_real := b_real if side == "a" else a_real
		var heard_at := their_real + delay                    # real time their finish reaches us
		var open_t := mine_real + BANNER
		var at_open := NetResult.shown(mine, theirs if heard_at <= open_t else -1.0, BANNER, latency)
		var final := NetResult.shown(mine, theirs, 99.0, latency)
		out[side + "_open"] = at_open["state"]
		out[side + "_final"] = final["state"]
		if at_open["state"] != final["state"]:
			out["flips"] += 1
	return out


func test_finishes_within_a_second_are_judged_once_and_agree() -> void:
	var cases := 0
	var flips := 0
	var disagree := 0
	var wrong := 0
	for delay: float in [0.03, 0.08, 0.15, 0.3, 0.5, 0.8, 1.0]:
		for clock_err: float in [-0.04, 0.0, 0.04]:
			var gap := -1.0
			while gap <= 1.0001:
				var r := _race(10.0, 10.0 + gap, delay, clock_err, delay)
				cases += 1
				flips += int(r["flips"])
				var agree: bool = (r["a_final"] == "draw" and r["b_final"] == "draw") or (r["a_final"] == "win") != (r["b_final"] == "win") and r["a_final"] != "draw" and r["b_final"] != "draw"
				if not agree:
					disagree += 1
				# who really crossed first must win whenever the gap is larger than the clock error
				if absf(gap) > absf(clock_err) + 0.001 and (r["a_final"] == "win") != (gap > 0.0):
					wrong += 1
				gap += 0.02
	check(flips == 0, "no card changes its result after opening (message delays up to 1 s): %d of %d races" % [flips, cases])
	check(disagree == 0, "the two cards always agree (one WIN + one LOSE, or both DRAW): %d of %d" % [disagree, cases])
	check(wrong == 0, "the real first across wins whenever the gap is bigger than the clock difference: %d wrong of %d" % [wrong, cases])


func test_dead_heat_inside_the_clock_difference_still_gives_one_winner() -> void:
	# 0.01 s apart, clocks 0.04 s apart: the clocks decide (possibly the 'wrong' car), but never both
	for clock_err: float in [-0.04, 0.04]:
		var r := _race(10.0, 10.01, 0.15, clock_err, 0.15)
		check((r["a_final"] == "win") != (r["b_final"] == "win"), "one winner even inside the clock difference (err %.2f)" % clock_err)
	var tie := _race(10.0, 10.0, 0.15, 0.0, 0.15)
	check(tie["a_final"] == "draw" and tie["b_final"] == "draw", "an exact tie to the millisecond: DRAW on both cards")


func test_only_a_message_slower_than_the_banner_can_change_a_shown_result() -> void:
	var r := _race(10.0, 9.8, 1.5, 0.0, 0.15)     # B 0.2 s ahead, but its finish takes 1.5 s to arrive
	check(r["a_open"] == "win" and r["a_final"] == "lose", "1.5 s delay: A first sees WIN, then LOSE (the known limit)")
