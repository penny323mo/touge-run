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
