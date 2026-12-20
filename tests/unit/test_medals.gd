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
	for def: Dictionary in TrackCatalog.every():
		for rev: bool in [false, true]:
			var key := TrackCatalog.run_key(def, rev)
			var ms := Medals.pace_ms(key)
			var cap := 200000 if bool(def.get("long", false)) else 120000 * int(def.get("laps", 1))      # long stages run about two and a half minutes
			check(ms > 50000 and ms < cap, "%s pace lap %d ms" % [key, ms])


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


func test_medal_upgrade_detection() -> void:
	var pace := 80000
	check(Medals.upgraded(0, 95000, pace), "first medal counts as new (none -> bronze)")
	check(Medals.upgraded(95000, 85000, pace), "bronze -> silver")
	check(Medals.upgraded(85000, 79000, pace), "silver -> gold")
	check(not Medals.upgraded(85000, 84000, pace), "faster but still silver: not new")
	check(not Medals.upgraded(79000, 78000, pace), "gold stays gold")
	check(not Medals.upgraded(0, 120000, pace), "no medal earned")
	check(not Medals.upgraded(79000, 90000, pace), "a slower run never upgrades")


func test_next_challenge_uses_the_nearest_unearned_medal_or_best() -> void:
	var g := Medals.next_goal(89497, 0, 82349)
	check(g.rank == Medals.Rank.SILVER and g.target == 88937 and g.gap == 560, "exact gap to silver from the observed finish")
	g = Medals.next_goal(98600, 88937, 82349)
	check(g.rank == Medals.Rank.GOLD and g.gap == 16251, "do not suggest a medal already earned")
	g = Medals.next_goal(84300, 79000, 82349)
	check(g.rank == 0 and g.target == 79000 and g.gap == 5300, "already gold: compare PB")
	check(Medals.next_goal(80100, 82349, 82349).gap == -2249, "improved PB after gold")
	check(Medals.next_goal(80200, 0, 0).is_empty(), "no fictional reference")
	check(Medals.next_goal(0, 89210, 82349).is_empty(), "unranked run has no target")
	check(Medals.next_goal(88937, 0, 82349).rank == Medals.Rank.GOLD, "exact silver earns next target")
