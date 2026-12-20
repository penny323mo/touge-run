extends TestCase


func _slide(d: DriftScore, seconds: float, slip := 30.0, kmh := 100.0) -> void:
	for i in int(seconds * 60.0):
		d.update(1.0 / 60.0, true, slip, kmh, false)


func test_chain_grows_then_banks_after_grip() -> void:
	var d := DriftScore.new()
	_slide(d, 1.0)
	check(d.chain > 100.0 and d.total == 0, "chain builds, nothing banked yet (chain %.0f)" % d.chain)
	var c := int(d.chain)
	for i in 30:
		d.update(1.0 / 60.0, false, 2.0, 100.0, false)
	check(d.total == 0, "not banked after 0.5 s of grip (linking window)")
	for i in 20:
		d.update(1.0 / 60.0, false, 2.0, 100.0, false)
	check(d.total == c and d.chain == 0.0 and d.last_banked == c, "banked %d (total %d)" % [c, d.total])


func test_wall_hit_loses_chain() -> void:
	var d := DriftScore.new()
	_slide(d, 1.0)
	d.update(1.0 / 60.0, true, 30.0, 100.0, true)
	check(d.chain == 0.0 and d.total == 0 and d.lost_age < 0.1, "chain lost on wall hit")


func test_multiplier_builds_and_caps() -> void:
	var d := DriftScore.new()
	_slide(d, 1.0)
	check(is_equal_approx(d.multiplier(), 1.0), "x1 in the first 1.5 s")
	_slide(d, 1.0)
	check(is_equal_approx(d.multiplier(), 1.5), "x1.5 after 2 s (got %.1f)" % d.multiplier())
	_slide(d, 20.0)
	check(is_equal_approx(d.multiplier(), DriftScore.MAX_MULT), "capped")


func test_slow_or_straight_does_not_score() -> void:
	var d := DriftScore.new()
	_slide(d, 2.0, 30.0, 20.0)
	_slide(d, 2.0, 3.0, 120.0)
	check(d.chain == 0.0, "no points below min speed / slip")


func test_close_to_the_rail_scores_more() -> void:
	var far := DriftScore.new()
	var near_rail := DriftScore.new()
	for i in 60:
		far.update(1.0 / 60.0, true, 30.0, 100.0, false, 2.5)
		near_rail.update(1.0 / 60.0, true, 30.0, 100.0, false, 0.4)
	check(near_rail.close and not far.close, "close flag only near the rail")
	near(near_rail.chain / far.chain, DriftScore.CLOSE_BONUS, 0.01, "bonus factor applied")
	near(near_rail.close_time, 1.0, 0.02, "close time counted")
	near_rail.update(1.0 / 60.0, true, 30.0, 100.0, true, 0.0)
	check(near_rail.chain == 0.0 and near_rail.close_time == 0.0, "touching the rail still loses everything")


func test_unknown_gap_gives_no_bonus() -> void:
	var a := DriftScore.new()
	var b := DriftScore.new()
	for i in 60:
		a.update(1.0 / 60.0, true, 30.0, 100.0, false)
		b.update(1.0 / 60.0, true, 30.0, 100.0, false, 3.0)
	near(a.chain, b.chain, 0.001, "default gap = no bonus")


func test_close_state_is_local_to_the_chain() -> void:
	var score := DriftScore.new()
	for end: String in ["reset", "bank"]:
		score.update(0.2, true, 24, 110, false, 0.28)
		check(score.close and score.close_time > 0.0, "near-rail chain underway")
		score.call(end)
		check(not score.close and score.close_time == 0.0, "%s clears near-rail state" % end)


func test_contact_and_impact_events_are_separate() -> void:
	var c := ArcadeCar.new()
	c.spec = CarSpec.new()
	const DT := 1.0 / 60.0
	check(not c._register_wall(0.12, Vector3.RIGHT, DT) and c.scraping_wall(), "sub-threshold pressure prevents farming without a crash sound")
	check(c._register_wall(1.4, Vector3.RIGHT, DT), "first impact on left")
	for tick in 17:
		c._register_wall(0.0, Vector3.ZERO, DT)
	check(not c._register_wall(2.3, Vector3.RIGHT, DT), "tyres regripping against the same barrier do not retrigger")
	check(c._register_wall(8.5, Vector3.RIGHT, DT), "a genuine crash after a graze is audible")
	check(not c._register_wall(8.7, Vector3.RIGHT, DT), "one heavy event")
	check(c._register_wall(15, Vector3.RIGHT, DT), "a second much harder impact is resolved")
	check(c._register_wall(1.8, Vector3.LEFT, DT), "an opposite side impact is immediately distinct")
	for tick in 21:
		c._register_wall(0.0, Vector3.ZERO, DT)
	check(not c.scraping_wall() and c._register_wall(1.8, Vector3.LEFT, DT), "real clearance starts another episode")
	check(c.telemetry.wall_hits == 5, "one event per genuine strike")
	c.free()
