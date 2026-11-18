extends TestCase
## Two players crossing the line close together (Penny 2026-11-17, Astra review 2026-11-18): the card
## may only show a result that cannot change later, at any message delay.
## Simulated in real time: who crosses when, the one-way message delay, position reports every 0.1 s.

const REPORT_S := 0.1


## A's view. a_t / b_t: real crossing times (s); delay: one-way delay. Returns the sequence of states
## A's card shows (deduplicated) until B's finish message has arrived.
func _a_sees(a_t: float, b_t: float, delay: float) -> Array:
	var states: Array = []
	var behind_after := -INF
	var t := a_t
	var fin_arrives := b_t + delay
	while t <= fin_arrives + 0.02:
		# reports B sent up to (t - delay)
		var sent := floorf((t - delay) / REPORT_S) * REPORT_S
		if sent > a_t and sent < b_t:
			behind_after = maxf(behind_after, sent - a_t)
		var their := b_t if t >= fin_arrives - 0.0001 else -1.0
		var st: String = NetResult.shown(a_t, their, behind_after)["state"]
		if states.is_empty() or states[-1] != st:
			states.append(st)
		t += 0.01
	return states


func test_a_shown_result_never_changes_at_any_delay() -> void:
	var cases := 0
	var flips := 0
	for delay: float in [0.03, 0.15, 0.5, 1.0, 1.5, 3.0]:
		var gap := -1.0
		while gap <= 1.0001:
			cases += 1
			var seq := _a_sees(10.0, 10.0 + gap, delay)
			var shown := seq.filter(func(x: String) -> bool: return x != "wait")
			if shown.size() > 1:
				flips += 1
			gap += 0.02
	check(flips == 0, "once a result shows it never changes (%d of %d races)" % [flips, cases])


func test_the_delayed_finish_case_from_the_review() -> void:
	# B is 0.2 s ahead but its finish takes 1.5 s to arrive: A must not show WIN first
	var seq := _a_sees(10.0, 9.8, 1.5)
	check(seq == ["wait", "lose"], "A waits, then LOSE (got %s)" % str(seq))


func test_clear_win_shows_without_the_finish_message() -> void:
	# B is 3 s behind: reports sent after A's finish show B short of the line -> WIN well before B finishes
	var seq := _a_sees(10.0, 13.0, 0.15)
	check(seq.size() >= 2 and seq[1] == "win", "a clear win shows early (got %s)" % str(seq))


func test_draw_and_order() -> void:
	check(NetResult.shown(60.0, 60.0)["state"] == "draw", "same millisecond: draw")
	check(NetResult.shown(60.0, 61.0)["state"] == "win" and NetResult.shown(61.0, 60.0)["state"] == "lose", "times decide")
	check(NetResult.shown(60.0, -1.0, 0.05)["state"] == "wait", "a report sent inside the clock margin is not proof")
