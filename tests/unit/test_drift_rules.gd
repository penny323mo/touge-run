extends TestCase


func test_targets_follow_the_pace_lap() -> void:
	var pace := 80000
	var b := DriftRules.target(Medals.Rank.BRONZE, pace)
	var s := DriftRules.target(Medals.Rank.SILVER, pace)
	var g := DriftRules.target(Medals.Rank.GOLD, pace)
	check(b > 0 and b < s and s < g, "bronze < silver < gold (%d / %d / %d)" % [b, s, g])
	check(b % 50 == 0 and s % 50 == 0 and g % 50 == 0, "targets are round numbers")
	check(DriftRules.target(Medals.Rank.GOLD, 120000) > g, "a longer course asks for more")
	check(DriftRules.target(Medals.Rank.NONE, pace) == 0 and DriftRules.target(Medals.Rank.GOLD, 0) == 0, "no target without a rank or a pace lap")


func test_rank_and_goal() -> void:
	var pace := 80000
	var s := DriftRules.target(Medals.Rank.SILVER, pace)
	var g := DriftRules.target(Medals.Rank.GOLD, pace)
	check(DriftRules.rank_for(0, pace) == Medals.Rank.NONE and DriftRules.rank_for(s - 1, pace) == Medals.Rank.BRONZE, "just short of silver is bronze")
	check(DriftRules.rank_for(s, pace) == Medals.Rank.SILVER and DriftRules.rank_for(g + 500, pace) == Medals.Rank.GOLD, "reaching the target earns the medal")
	check(DriftRules.rank_for(99999, 0) == Medals.Rank.NONE, "no medals without a pace lap")
	check(DriftRules.goal(0, pace) == DriftRules.target(Medals.Rank.BRONZE, pace) and DriftRules.goal(s, pace) == g and DriftRules.goal(g + 1, pace) == g, "the HUD goal is the next medal up, then stays on gold")


func test_time_limit() -> void:
	check(is_equal_approx(DriftRules.limit_s(80000), 80.0 * DriftRules.TIME_FACTOR) and DriftRules.TIME_FACTOR > 1.2, "more time than a tidy lap needs")
	check(DriftRules.limit_s(0) == DriftRules.FALLBACK_LIMIT_S, "a course without a pace lap still has a limit")


func test_drift_attack_is_a_mode_with_its_own_records() -> void:
	GameConfig.set_mode_index(8)
	check(GameConfig.drift and not GameConfig.rally and GameConfig.versus == 0 and not GameConfig.traffic and not GameConfig.chase and GameConfig.mode_index() == 8, "8 = drift attack, nothing else on")
	check(GameConfig.mode_key("TRK-01") == "TRK-01-DRF", "own records key")
	check(preload("res://game/scripts/ui/menu.gd").mode_label(0) == Loc.t("MODE:  DRIFT"), "the mode button names it")
	var menu := preload("res://game/scripts/ui/menu.gd")
	var pace := Medals.pace_ms("TRK-01")
	SaveService.wipe()
	SaveService.submit_drift("TRK-01-DRF", "gt", DriftRules.target(Medals.Rank.SILVER, pace))
	check(menu.course_medal("TRK-01", "gt") == Medals.Rank.SILVER, "course list shows the drift attack medal in this mode")
	GameConfig.set_mode_index(0)
	check(menu.course_medal("TRK-01", "gt") == Medals.Rank.NONE, "and the lap medal (none yet) in time attack")
	SaveService.wipe()
	GameConfig.set_mode_index(7)
	check(GameConfig.rally and not GameConfig.drift, "7 is still the rally")
	GameConfig.set_mode_index(0)
	check(not GameConfig.drift and GameConfig.mode_key("TRK-01") == "TRK-01", "back to time attack")
	for k: String in ["%s REACHED", "DRIFT ATTACK", "MODE:  DRIFT", "%d / %d     TIME  %.1f", "%d pts", "NEW BEST SCORE", "BEST  %d pts", "best chain %d"]:
		check(Loc.ZH.has(k), "translated: " + k)


func test_traffic_course_list_reads_the_traffic_records() -> void:
	# Review 2026-11-18: a time-attack gold showed as gold in the traffic course list, while the race
	# itself had no best time there.
	var menu := preload("res://game/scripts/ui/menu.gd")
	var pace := Medals.pace_ms("TRK-02")
	SaveService.wipe()
	SaveService.submit("TRK-02", "gt", int(pace * 0.9))        # a time-attack gold
	GameConfig.set_mode_index(Rival.LEVELS.size() + 1)         # traffic
	check(GameConfig.traffic, "traffic mode selected")
	check(menu.course_medal("TRK-02", "gt") == Medals.Rank.NONE, "traffic list: no medal from the time-attack record")
	SaveService.submit("TRK-02-TRF", "gt", int(pace * GameConfig.TRAFFIC_PACE_FACTOR * 0.99))
	check(menu.course_medal("TRK-02", "gt") == Medals.rank_for(int(pace * GameConfig.TRAFFIC_PACE_FACTOR * 0.99), GameConfig.pace_ms("TRK-02")), "traffic list: the traffic record against the traffic targets")
	GameConfig.set_mode_index(0)
	check(menu.course_medal("TRK-02", "gt") == Medals.rank_for(int(pace * 0.9), pace), "time attack list: its own record")
	SaveService.wipe()
