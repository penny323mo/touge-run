extends TestCase


func test_stage_is_seeded_and_never_turns_back() -> void:
	var a := RallyGen.new(7)
	var b := RallyGen.new(7)
	var c := RallyGen.new(8)
	var same := true
	var differs := false
	for n in 60:
		var sa := a.next_chunk()
		same = same and str(sa) == str(b.next_chunk())
		differs = differs or str(sa) != str(c.next_chunk())
		check(absf(a.heading_deg) <= RallyGen.HEADING_LIMIT_DEG + 0.01, "chunk %d: heading %.0f stays within +-%.0f of the start direction" % [n, a.heading_deg, RallyGen.HEADING_LIMIT_DEG])
		check(sa[0][0] == "S" and sa[sa.size() - 1][0] == "S" and float(sa[sa.size() - 1][1]) >= RallyGen.SEAM_M, "chunk %d starts and ends on a straight" % n)
		var ln := RallyGen.length_of(sa)
		check(ln > 150.0 and ln < 1100.0, "chunk %d is a sensible length (%.0f m)" % [n, ln])
		check(absf(a.height) < RallyGen.HEIGHT_BAND_M + 60.0, "chunk %d: height stays near the start level (%.0f m)" % [n, a.height])
	check(same, "same seed = same stage")
	check(differs, "another seed = another stage")


func test_chunks_join_smoothly_and_the_road_always_gains_ground() -> void:
	var gen := RallyGen.new(21)
	var path := TrackPath.new()
	var prev_grade := 0.0
	var joins: Array = []
	for n in 40:
		var segs := gen.next_chunk()
		check(is_equal_approx(float(segs[0][2]), prev_grade), "chunk %d starts at the grade the last one ended on" % n)
		prev_grade = float(segs[segs.size() - 1][2])
		var first := path.count() == 0
		var cp := TrackPath.from_segments(segs, Vector3(0, 60, 0) if first else path.positions[path.count() - 1], 0.0 if first else path.end_heading())
		if not first:
			joins.append(path.count() - 1)
		path.append_from(cp)
	check(path.length > 10000.0, "40 chunks make a long stage (%.1f km)" % (path.length / 1000.0))
	var worst_step := 0.0
	var worst_turn := 0.0
	var worst_kink := 0.0
	var min_north := INF
	for i in range(1, path.count()):
		var d := path.positions[i] - path.positions[i - 1]
		worst_step = maxf(worst_step, absf(Vector2(d.x, d.z).length() - TrackPath.DS))
		worst_turn = maxf(worst_turn, absf(angle_difference(path.headings[i], path.headings[i - 1])))
		min_north = minf(min_north, -d.z)
	for j: int in joins:
		var g0 := (path.positions[j].y - path.positions[j - 1].y) / TrackPath.DS
		var g1 := (path.positions[j + 1].y - path.positions[j].y) / TrackPath.DS
		worst_kink = maxf(worst_kink, absf(g1 - g0))
	check(worst_step < 0.2, "samples stay about %.0f m apart across the joins (worst %.2f m off)" % [TrackPath.DS, worst_step])
	check(worst_turn < 0.1, "no sudden change of direction anywhere (worst %.3f rad per sample)" % worst_turn)
	check(worst_kink < 0.004, "no kink in the slope at a join (worst %.4f)" % worst_kink)
	check(min_north > 0.0, "every step makes ground in the start direction, so the road cannot cross itself (least %.2f m)" % min_north)


func test_difficulty_ramps_up() -> void:
	check(RallyGen.difficulty(0) == 0.0 and RallyGen.difficulty(RallyGen.HARD_AT_CHUNK) == 1.0 and RallyGen.difficulty(500) == 1.0, "0 at the start, 1 from chunk %d on" % RallyGen.HARD_AT_CHUNK)
	var early := RallyGen.new(3)
	var tight_early := 0
	for n in 4:
		for s: Array in early.next_chunk():
			if s[0] != "S" and float(s[1]) < 35.0:
				tight_early += 1
	check(tight_early == 0, "no tight bends in the first chunks")
	check(RallyGen.STRAIGHTS.size() == 6 and RallyGen.BENDS.size() == 6, "six straights and six bends to draw from")


func test_roadside_stops_short_of_a_bends_centre() -> void:
	var cp := TrackPath.from_segments([["S", 60.0, 0.0], ["L", 24.0, 120.0, 0.0], ["S", 60.0, 0.0]])
	var mid := cp.count() / 2
	check(RallyStage.reach(cp, mid, -1.0, 44.0) < 24.0, "inside of a 24 m left-hander: the verge stops before the centre (%.1f m)" % RallyStage.reach(cp, mid, -1.0, 44.0))
	check(RallyStage.reach(cp, mid, 1.0, 44.0) == 44.0, "outside: full width")
	check(RallyStage.reach(cp, 2, -1.0, 44.0) == 44.0, "on the straight well before it: full width")


func test_clock_runs_down_and_checkpoints_top_it_up() -> void:
	var r := RallyRules.new()
	r.step(10.0, 250.0)
	check(is_equal_approx(r.time_left, RallyRules.START_S - 10.0) and is_equal_approx(r.distance_m, 250.0) and not r.over, "10 s gone, 250 m covered")
	var got := r.pass_gate(425.0)
	check(is_equal_approx(got, 425.0 / RallyRules.REF_SPEED_START) and r.gates == 1, "first checkpoint: %.1f s for a 425 m section" % got)
	check(RallyRules.bonus_for(425.0, RallyRules.RAMP_GATES) < RallyRules.bonus_for(425.0, 0) * 0.7, "later checkpoints give less")
	for i in 20:
		r.pass_gate(900.0)
	check(is_equal_approx(r.time_left, RallyRules.MAX_S), "the clock is capped at %.0f s" % RallyRules.MAX_S)
	r.step(5.0, 100.0)
	check(is_equal_approx(r.distance_m, 250.0), "going backwards does not shorten the distance")
	r.step(RallyRules.MAX_S, 400.0)
	check(r.over and r.time_left == 0.0, "clock at zero = run over")
	check(r.pass_gate(400.0) == 0.0 and r.gates == 21, "nothing more after that")
	r.reset()
	check(not r.over and r.gates == 0 and r.distance_m == 0.0 and is_equal_approx(r.time_left, RallyRules.START_S), "retry starts clean")
	check(RallyRules.is_new_best(1200.0, 1000.0) and not RallyRules.is_new_best(1000.0, 1000.0), "best distance only improves")


func test_stage_looks_follow_the_stage_number() -> void:
	var seen := {}
	for s in range(100, 108):
		var look := RallyStage.look_for(s)
		seen[look] = true
		check(look == RallyStage.look_for(s + 4) and RallyStage.LOOK_NAMES.has(look), "stage %d: fixed, named look" % s)
		var th := TrackTheme.get_theme(look)
		check(float(th["paint"]) == 0.0 and float(th["grip"]) <= 0.9, "%s: unmarked loose road" % look)
	check(seen.size() == 4, "four looks in rotation")
	check(float(TrackTheme.get_theme("rally_snow")["grip"]) < float(TrackTheme.get_theme("rally")["grip"]), "snow is the slippery one")
	check(RallyRules.bonus_for(400.0, 5, 0.9) > RallyRules.bonus_for(400.0, 5), "a slower stage pays more per checkpoint")
	var r := RallyRules.new()
	r.pace = 0.9
	r.time_left = 10.0
	check(is_equal_approx(r.pass_gate(400.0), RallyRules.bonus_for(400.0, 0, 0.9)), "the rules use the stage pace")


func test_rally_is_the_last_mode_and_named() -> void:
	GameConfig.set_mode_index(7)
	check(GameConfig.rally and GameConfig.versus == 0 and not GameConfig.traffic and not GameConfig.chase and GameConfig.mode_index() == 7, "7 = endless rally, nothing else on")
	check(preload("res://game/scripts/ui/menu.gd").mode_label(0) == Loc.t("MODE:  RALLY"), "the mode button names it")
	GameConfig.set_mode_index(8)
	check(not GameConfig.rally and GameConfig.mode_index() == 0, "and round to time attack")
	for k: String in ["MODE:  RALLY", "ENDLESS RALLY", "TIME  %.1f     %.2f km", "CHECKPOINT  +%.1f s", "TIME UP", "BEST  %.2f km", "NEW BEST DISTANCE", "checkpoints %d     stage %d", "%.2f km"]:
		check(Loc.ZH.has(k), "missing translation: %s" % k)
	check(TrackTheme.get_theme("rally")["paint"] == 0.0 and float(TrackTheme.get_theme("rally")["grip"]) < 1.0, "rally theme: unmarked, loose road")
