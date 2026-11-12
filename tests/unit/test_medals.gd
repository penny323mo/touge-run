extends TestCase


func test_ranks_at_thresholds() -> void:
	var pace := 80000
	check(Medals.rank_for(80000, pace) == Medals.Rank.GOLD, "equal to pace = gold")
	check(Medals.rank_for(80001, pace) == Medals.Rank.SILVER, "just slower than pace = silver")
	check(Medals.rank_for(86400, pace) == Medals.Rank.SILVER, "8% slower = silver")
	check(Medals.rank_for(86401, pace) == Medals.Rank.BRONZE, "just past 8% = bronze")
	check(Medals.rank_for(96000, pace) == Medals.Rank.BRONZE, "20% slower = bronze")
	check(Medals.rank_for(96001, pace) == Medals.Rank.NONE, "slower than 20% = no medal")


func test_no_time_or_no_pace_gives_nothing() -> void:
	check(Medals.rank_for(0, 80000) == Medals.Rank.NONE, "no time")
	check(Medals.rank_for(70000, 0) == Medals.Rank.NONE, "no pace lap")
	check(Medals.target_ms(Medals.Rank.GOLD, 0) == 0, "no target without pace")


func test_next_rank_ladder() -> void:
	check(Medals.next_rank(Medals.Rank.NONE) == Medals.Rank.BRONZE, "none -> bronze")
	check(Medals.next_rank(Medals.Rank.SILVER) == Medals.Rank.GOLD, "silver -> gold")
	check(Medals.next_rank(Medals.Rank.GOLD) == Medals.Rank.NONE, "gold is the top")


func test_every_course_has_a_pace_lap() -> void:
	for def: Dictionary in TrackCatalog.all():
		for rev: bool in [false, true]:
			var key := TrackCatalog.run_key(def, rev)
			var ms := Medals.pace_ms(key)
			check(ms > 50000 and ms < 120000, "%s pace lap %d ms" % [key, ms])


func test_badge_pop_animation() -> void:
	check(Medals.pop_scale(0.0) == 0.0 and Medals.pop_scale(0.3) == 0.0, "hidden before the delay")
	var peak := 0.0
	var prev_ok := true
	for i in 60:
		var v := Medals.pop_scale(0.35 + i * 0.0075)
		peak = maxf(peak, v)
		prev_ok = prev_ok and v >= 0.0 and v < 1.5
	check(prev_ok, "stays within 0..1.5")
	check(peak > 1.05, "overshoots full size (peak %.2f)" % peak)
	near(Medals.pop_scale(0.8), 1.0, 0.001, "settled at full size")
	near(Medals.pop_scale(5.0), 1.0, 0.001, "stays at full size")
