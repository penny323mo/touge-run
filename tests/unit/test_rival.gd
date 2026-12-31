extends TestCase


func test_rival_shares_performance_within_the_same_vehicle_class() -> void:
	var garage := CarCatalog.all()
	for def: Dictionary in garage:
		var eligible := {}
		for candidate: Dictionary in garage:
			if candidate.id != def.id and CarCatalog.class_id(candidate.id) == CarCatalog.class_id(def.id):
				eligible[candidate.id] = true
		if eligible.is_empty():
			eligible[def.id] = true
		var mine := CarCatalog.make_spec(def)
		var seen := {}
		for roll in garage.size():
			var r := Rival.pick_def(def, roll)
			var pair := "%s vs %s (roll %d)" % [def.id, r.id, roll]
			check(eligible.has(r.id), pair + " in the same class")
			seen[r.id] = true
			var theirs := CarCatalog.make_spec(r)
			check(is_equal_approx(theirs.max_speed, mine.max_speed) and is_equal_approx(theirs.engine_accel, mine.engine_accel)
				and is_equal_approx(theirs.max_lateral_accel, mine.max_lateral_accel), pair + " same speed, power and grip")
			check(theirs.transmission == mine.transmission and theirs.redline_rpm == mine.redline_rpm and theirs.can_drift == mine.can_drift,
				pair + " same gearbox, redline and drift rules")
			var own := CarCatalog.make_spec(CarCatalog.get_def(r.id))
			check(theirs.two_wheeler == own.two_wheeler and is_equal_approx(theirs.width, own.width)
				and is_equal_approx(theirs.wheelbase, own.wheelbase) and is_equal_approx(theirs.wheel_radius, own.wheel_radius),
				pair + " keeps its own chassis")
		check(seen == eligible, def.id + " meets every eligible rival")
	check(not CarCatalog.get_def("gt")["spec"].has("width"), "the catalogue entry itself is left untouched")


func test_single_model_classes_have_a_contrasting_opponent() -> void:
	var count := 0
	for def: Dictionary in CarCatalog.expansion():
		var rival := Rival.pick_def(def, 0)
		if rival.id != def.id:
			continue
		count += 1
		for paint in CarCatalog.paints(def.id).size():
			var player_colour: Color = CarCatalog.look(def, paint).paint
			var contrast := Rival.contrast_paint(def.id, player_colour)
			var opponent: Color = CarCatalog.look(rival, contrast).paint
			check(contrast >= 0 and contrast < CarCatalog.paints(def.id).size(), def.id + " has a valid opposing colour")
			check(absf(player_colour.r - opponent.r) + absf(player_colour.g - opponent.g) + absf(player_colour.b - opponent.b) > .75,
				def.id + " identifiable single-make opponent")
	check(count == 6, "one class each for the street car, roadster, kart, two formulae and motorbike")


func test_versus_preloads_the_actual_rival_without_changing_the_schedule() -> void:
	var prior := [GameConfig.car_id, GameConfig.track_id, GameConfig.reverse, GameConfig.versus, GameConfig.online, GameConfig.rally]
	GameConfig.online = false
	GameConfig.rally = false
	GameConfig.versus = 2
	var classic := CarCatalog.classics()
	var courses := TrackCatalog.all()
	for def: Dictionary in CarCatalog.all():
		GameConfig.car_id = def.id
		for i in [0, 1, courses.size() - 1]:
			GameConfig.track_id = courses[i].id
			for rev in [false, true]:
				GameConfig.reverse = rev
				var roll: int = i + int(rev)
				var expected := String(Rival.pick_def(def, roll).id)
				check(ContentPacks.other_car_id() == expected, def.id + " loads the selected opponent")
				var k := classic.find(def)
				if k >= 0:
					check(expected == classic[GameConfig.random_other_index(classic.size(), k, roll)].id, "same opponents as before expansion")
	GameConfig.car_id = prior[0]
	GameConfig.track_id = prior[1]
	GameConfig.reverse = prior[2]
	GameConfig.versus = prior[3]
	GameConfig.online = prior[4]
	GameConfig.rally = prior[5]


func test_pace_follows_the_gap_and_the_level() -> void:
	for lv in [1, 2, 3]:
		var level := Rival.level(lv)
		check(is_equal_approx(Rival.budget_for(0.0, lv), level["base"]), "level %d: base pace when level" % lv)
		check(is_equal_approx(Rival.budget_for(10.0, lv), level["base"]), "no change inside the dead band")
		check(is_equal_approx(Rival.budget_for(300.0, lv), level["ahead"]) and level["ahead"] < level["base"], "far ahead: eases off")
		check(is_equal_approx(Rival.budget_for(-300.0, lv), level["behind"]) and level["behind"] > level["base"], "far behind: pushes")
		check(Rival.budget_for(60.0, lv) < level["base"] and Rival.budget_for(60.0, lv) > level["ahead"], "in between: partly")
	check(Rival.budget_for(0.0, 1) < Rival.budget_for(0.0, 2) and Rival.budget_for(0.0, 2) < Rival.budget_for(0.0, 3), "easy < normal < hard")
	check(Rival.level(0)["name"] == "EASY" and Rival.level(99)["name"] == "HARD", "out-of-range levels clamp")
	check(Rival.speed_share_for(300.0) < Rival.speed_share_for(0.0) and Rival.speed_share_for(-300.0) > Rival.speed_share_for(0.0), "top speed follows the gap too")
	check(Rival.speed_share_for(-300.0) <= 1.0, "never beyond the car's own top speed")


func test_lane_gives_the_player_room_only_when_close() -> void:
	check(Rival.lane_for(60.0, 0.0, 0.0) == 0.0, "alone: the middle of the road")
	check(Rival.lane_for(3.0, -1.0, 1.0) > 1.0, "player on the left: rival keeps right")
	check(Rival.lane_for(-3.0, 1.0, -1.0) < -1.0, "player on the right: rival keeps left")
	check(Rival.lane_for(3.0, 0.5, 0.5) != 0.0, "dead level: it still picks a side")
	check(absf(Rival.lane_for(3.0, -1.0, 1.0, 0.05)) < absf(Rival.lane_for(3.0, -1.0, 1.0, 0.0)), "tighter to the middle in a bend")
	check(absf(Rival.lane_for(16.0, -1.0, 1.0)) < absf(Rival.lane_for(3.0, -1.0, 1.0)), "fades with distance")
	check(Rival.should_yield(2.0, 2.8) and not Rival.should_yield(2.0, 1.0) and not Rival.should_yield(30.0, 2.8), "lifts only when squeezed towards a rail door to door")


func test_soft_contact() -> void:
	check(Rival.contact(10.0, 0.0, 5.0) == Vector2.ZERO and Rival.contact(0.0, 3.0, 0.0) == Vector2.ZERO, "apart: nothing")
	var side := Rival.contact(0.5, 1.5, 0.0)
	check(side.x > 0.0 and side.y == 0.0, "rival on the right: pushed further right")
	check(Rival.contact(0.5, -1.5, 0.0).x < 0.0, "rival on the left: pushed left")
	check(absf(Rival.contact(0.0, 0.2, 0.0, 1.9, 4.3, 50.0).x) <= 34.0, "push is capped")
	check(Rival.contact(0.5, 1.5, 0.0, 1.9, 4.3, 2.0).x > side.x, "harder while still moving together")
	check(Rival.contact(0.5, 1.8, 0.0, 1.7) == Vector2.ZERO and Rival.contact(0.5, 1.8, 0.0, 2.0) != Vector2.ZERO, "touch distance follows the two cars' widths")
	var tail := Rival.contact(4.0, 0.2, 6.0)
	check(tail.x == 0.0 and tail.y > 0.0, "player runs into the rival's tail: rival shoved forward (player held back)")
	check(Rival.contact(-4.0, 0.2, 6.0).y < 0.0, "rival runs into the player's tail: rival held back")
	check(Rival.contact(4.0, 0.2, 6.0).y > Rival.contact(4.0, 0.2, 0.0).y, "harder the faster they close")


func test_result_gap() -> void:
	check(is_equal_approx(Rival.result_gap(80.0, 78.5, 0.0, 0.0), -1.5), "rival home first: lost by the difference")
	check(Rival.result_gap(80.0, -1.0, 60.0, 30.0) > 1.9 and Rival.result_gap(80.0, -1.0, 60.0, 30.0) < 2.1, "rival 60 m short at 30 m/s: won by about 2 s")
	check(Rival.result_gap(80.0, -1.0, 0.0, 0.0) > 0.0, "player first is always a win")
	check(Rival.result_gap(80.0, -1.0, 60.0, 0.0) < 6.0, "a parked rival does not give an absurd margin")


func test_menu_mode_labels_are_translated() -> void:
	for v in Rival.LEVELS.size() + 1:
		var key := "MODE:  TIME ATTACK" if v == 0 else "MODE:  VS CPU  %s" % Rival.level(v)["name"]
		check(Loc.ZH.has(key), "missing translation: %s" % key)
	for k: String in ["LEADING  %.1f s", "BEHIND  %.1f s", "RIVAL FINISHED", "YOU WIN", "YOU LOSE", "beat %s by %.2f s", "%s was %.2f s ahead"]:
		check(Loc.ZH.has(k), "missing translation: %s" % k)


func test_rival_engine_is_heard_by_distance_and_throttle() -> void:
	var near := RivalSound.volume_db_for(2.0, 1.0)
	check(is_equal_approx(near, RivalSound.PEAK_DB), "alongside on throttle: full level (%.1f dB)" % near)
	check(near < -6.0, "never louder than the player's own engine")
	var prev := near
	for d: float in [10.0, 25.0, 45.0, 65.0]:
		var v := RivalSound.volume_db_for(d, 1.0)
		check(v < prev, "quieter at %d m (%.1f dB)" % [int(d), v])
		prev = v
	check(RivalSound.volume_db_for(RivalSound.SILENT_M, 1.0) <= -60.0 and RivalSound.volume_db_for(300.0, 1.0) <= -60.0, "silent when far away")
	check(RivalSound.volume_db_for(10.0, 0.0) < RivalSound.volume_db_for(10.0, 1.0), "off the throttle it is quieter")
	check(RivalSound.pitch_for(4800.0, 0.0) > RivalSound.pitch_for(2400.0, 0.0), "pitch rises with revs")
	check(RivalSound.pitch_for(3000.0, 20.0) > RivalSound.pitch_for(3000.0, 0.0) and RivalSound.pitch_for(3000.0, -20.0) < RivalSound.pitch_for(3000.0, 0.0), "closing raises the note, pulling away lowers it")
	check(RivalSound.pitch_for(3000.0, 500.0) <= RivalSound.pitch_for(3000.0, 0.0) * 1.1 + 0.001, "pitch shift is bounded")


func test_blind_spot_side_limits_and_nearest_per_side() -> void:
	var radar := Proximity.new()
	radar.include(Vector3(2.1, 0.0, 4.0))
	radar.include(Vector3(3.0, 0.0, 8.0))
	radar.include(Vector3(-2.2, 0.0, -1.8))
	radar.include(Vector3(0.25, 0.0, 6.0))
	near(radar.at(1).y, 4.0, 0.01, "right rear keeps the nearest car")
	near(radar.at(-1).y, -1.8, 0.01, "another car on the left")
	near(radar.at(0).y, 6.0, 0.01, "straight behind")
	radar.clear()
	check(radar.snapshot().is_empty(), "no stale alert left at reset")
	for pos in [Vector3(0, 0, -2), Vector3(2, 0, -3.1), Vector3(2, 0, 12.1), Vector3(6.1, 0, 4), Vector3(-2, 3, 1)]:
		radar.include(pos)
	check(radar.snapshot().is_empty(), "in view, too far, or on another road")
	radar.include(Vector3(2.1, 0.1, 0.0))
	check(radar.at(1).x > 2.0 and radar.at(-1) == Vector2.ZERO, "right side by side only")


func test_engine_stereo_tracks_position_without_hard_pan() -> void:
	near(RivalSound.pan_for(0, 6), 0, 0.001, "straight ahead")
	var right := RivalSound.pan_for(3, 3.2)
	check(right > 0.25 and right < 0.8, "distinct, not hard panned")
	near(RivalSound.pan_for(-3, 3.2), -right, 0.001, "left and right symmetry")
	check(RivalSound.pan_for(3, 25) < right * 0.35, "distant opponent is centred")

	near(RivalSound.near_pan_db(0.0, 2), 0, 0.001, "no extra gain to the rear")
	near(RivalSound.near_pan_db(0.6, 15), 0, 0.001, "no extra gain at range")
	near(RivalSound.near_pan_db(-0.7, 2), RivalSound.near_pan_db(0.7, 2), 0.001, "same gain on both sides")


func test_passing_tyres_need_relative_motion_and_real_range() -> void:
	var quick := RivalSound.pass_gain(2.0, 15.0)
	check(quick > 0.15 and quick <= 0.42, "present at the door")
	near(RivalSound.pass_gain(2.0, 0.0), 0, 0.001, "no rush when following at the same speed")
	near(RivalSound.pass_gain(19.0, 15.0), 0, 0.001, "out of earshot")
	check(RivalSound.pass_gain(10.0, 15.0) < quick and RivalSound.pass_gain(2.0, 5.0) < quick, "slower and further are softer")


func test_traffic_stereo_and_valve_lifetime() -> void:
	var pos := RivalSound.pass_pan(2.6, -2.0)
	near(pos, -RivalSound.pass_pan(-2.6, 2.0), 0.0001, "mirror both travel directions")
	check(pos > 0.6 and pos < 1.0 and RivalSound.pass_pan(2.6, -18.0) < pos * 0.4, "spread near the door, converge when distant")
	var sound := RivalSound.new()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(sound)
	var rush := sound.get_node("Engine") as AudioStreamPlayer2D
	var tail := sound.get_node("Release") as AudioStreamPlayer2D
	check((rush.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "wake is continuous")
	check((tail.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED and tail.stream.get_length() < 0.35, "one short release")
	sound.confirm_pass(-1, false, 1)
	var x := tail.position.x
	var pitch := tail.pitch_scale
	sound.confirm_pass(1, true, 2)
	check(x < tail.position.x and tail.pitch_scale > pitch and sound.clearance_count == 2, "side and timbre change with the pass")
	sound.after_flag = true
	sound.confirm_pass(1, true, 3)
	sound.quiet()
	check(sound.clearance_count == 2 and rush.volume_db <= -70.0 and not tail.playing, "no post-flag reward or residual noise")
	sound.free()
