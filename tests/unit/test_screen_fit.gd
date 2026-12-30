extends TestCase


func test_chase_settings_keep_the_car_in_frame() -> void:
	var camera := ChaseCamera.new()
	var car := ArcadeCar.new()
	camera.target = car
	camera.set_framing(ChaseCamera.DEFAULT_FRAME, false)
	near(camera.distance, 5.8, 0.001, "original distance")
	near(camera.height, 2.65, 0.001, "original height")
	near(camera.look_ahead, 6.8, 0.001, "original aim")
	camera.set_framing(Vector3i(-2, 99, 200), true)
	check(camera.framing == Vector3i(0, 10, 10), "invalid saved levels are clamped")
	for def: Dictionary in CarCatalog.all():
		car.spec = CarCatalog.make_spec(def)
		var clearance := INF
		for d in 11:
			for h in 11:
				for a in 11:
					camera.set_framing(Vector3i(d, h, a), false)
					var pitch := atan2(camera.height - 0.75, camera.distance + camera.look_ahead)
					var rear := atan2(camera.height - 0.2, camera.distance - car.spec.length * 0.5)
					var angle := rad_to_deg(rear - pitch)
					clearance = minf(clearance, minf(camera.chase_fov(0.0), camera.chase_fov(1.0)) * 0.5 - angle)
		check(clearance > 0.0, "%s rear clears the frame by %.2f degrees or more" % [def.id, clearance])
		near(camera.chase_fov(1.0), camera.fov_max, 0.001, "top-speed view is preserved")
	car.free()
	camera.free()


func test_phone_and_desktop_keep_the_1280_canvas() -> void:
	check(ScreenFit.ref_size(844, 390) == Vector2i(1280, 720), "iPhone landscape")
	check(ScreenFit.ref_size(1920, 1080) == Vector2i(1280, 720), "16:9 desktop")
	check(ScreenFit.ref_size(0, 0) == Vector2i(1280, 720), "degenerate size")


func test_unfolded_foldable_gets_a_narrower_canvas() -> void:
	# iPhone Duo inner display: 2670 x 1878 device px (about 1.42:1)
	var land := ScreenFit.ref_size(2670, 1878)
	check(land.x > 1000 and land.x < 1040 and land.y == 720, "opened, landscape: %s" % str(land))
	var tall := ScreenFit.ref_size(1878, 2670)
	check(tall == Vector2i(860, 720), "opened, upright: clamps to the minimum width (%s)" % str(tall))
	# controls are larger than with a fixed 1280 canvas
	check(2670.0 / land.x > 2670.0 / 1280.0 * 1.2, "UI scale up by more than 20% on the opened display")


func test_rotate_prompt_rules() -> void:
	check(not ScreenFit.needs_rotate(844, 390), "phone landscape plays")
	check(ScreenFit.needs_rotate(390, 844), "phone upright must rotate")
	check(ScreenFit.needs_rotate(382, 540), "folded foldable upright (same 1.42 ratio but narrow) must rotate")
	check(not ScreenFit.needs_rotate(668, 902), "opened foldable upright plays")
	check(not ScreenFit.needs_rotate(951, 640), "opened foldable landscape plays")
	check(ScreenFit.needs_rotate(700, 1400), "wide enough but far too tall must rotate")


func test_camera_widens_only_on_narrow_viewports() -> void:
	near(ScreenFit.fov_for_aspect(58.0, 16.0 / 9.0), 58.0, 0.001, "16:9 unchanged")
	near(ScreenFit.fov_for_aspect(58.0, 1.42), 58.0, 0.001, "opened landscape unchanged")
	var up := ScreenFit.fov_for_aspect(58.0, 0.74)
	check(up > 85.0 and up <= ScreenFit.MAX_FOV, "opened upright widens (%.1f deg)" % up)
	# horizontal view at 0.74 with the widened FOV equals the 1.4 reference
	var h_ref := tan(deg_to_rad(58.0) * 0.5) * 1.4
	var h_now := tan(deg_to_rad(up) * 0.5) * 0.74
	check(absf(h_ref - h_now) < 0.02 or up == ScreenFit.MAX_FOV, "horizontal view preserved")
	check(ScreenFit.fov_for_aspect(77.0, 0.74) == ScreenFit.MAX_FOV, "capped at speed")


func test_tall_bias_only_for_upright_screens() -> void:
	check(ScreenFit.tall_bias(2.16) == 0.0 and ScreenFit.tall_bias(1.42) == 0.0, "landscape phone and opened landscape: no change")
	near(ScreenFit.tall_bias(0.74), 1.0, 0.001, "opened upright: full")
	check(ScreenFit.tall_bias(1.0) > 0.2 and ScreenFit.tall_bias(1.0) < 0.6, "square: partial")


func test_help_card_stays_clear_of_touch_controls() -> void:
	# canvas sizes: phone 1280x720, opened landscape 1027x720, opened upright 860x1161
	for vp: Vector2 in [Vector2(1280, 720), Vector2(1027, 720)]:
		var r := Hud.help_rect(vp, true, 3)
		check(r.end.y < 150.0, "landscape touch: card in the top row (%s)" % str(r))
		check(r.position.x >= 300.0 and r.end.x <= vp.x - 420.0 + 0.01, "between the timer and the dial")
		check(r.size.x >= 280.0, "still wide enough to read (%.0f)" % r.size.x)
	var t := Hud.help_rect(Vector2(860, 1161), true, 3)
	check(t.position.y > 1161 * 0.46 and t.end.y < 1161 * 0.62, "upright touch: between the digit and the buttons (%s)" % str(t))
	var k := Hud.help_rect(Vector2(1280, 720), false, 3)
	check(k.position.y > 720 * 0.6 and absf(k.get_center().x - 640.0) < 1.0, "keyboard: low centre")


func test_corner_advice_clears_the_instruments() -> void:
	for width: float in [860.0, 1027.0, 1180.0, 1280.0, 1558.0]:
		for inset: float in [0.0, 78.0]:
			var plate := Hud.cue_rect(Vector2(width, 720), true, inset, inset)
			check(not plate.intersects(Rect2(inset + 22, 14, 240, 105)), "turn clear of timer")
			# The tachometer is 222 x 117 at k=1. Buttons occupy the rightmost 226.
			var k := 0.83 if width - inset*2 < 1110.0 else 1.0
			check(not plate.intersects(Rect2(width-inset-226-222*k,14,222*k,117*k).grow(4)), "entry speed clear of dial")
			check(not plate.intersects(Rect2(width-inset-226,10,226,107)), "pause and reset clear")
			check(not plate.intersects(Rect2(inset + 22, 124, 240, 140)), "turn clear of map and score")
			check(plate.end.x <= width - inset, "cue remains inside the safe area")
			check(plate.end.y <= 180.0 and plate.size.x >= 148, "advice stays clear of the road")
			check(plate.get_area() <= 376.0 * 70.0 * 0.75, "advice uses at most three quarters of the old footprint")
			if width - 2 * inset >= 843:
				check(plate.end.y <= 80, "ordinary cue belongs in the dash row")
	var desktop := Hud.cue_rect(Vector2(1280, 720), false, 0, 0)
	near(desktop.get_center().x, 640, 0.1, "centred on desktop")


func test_chase_aim_follows_motion_and_resets() -> void:
	var camera := ChaseCamera.new()
	var car := ArcadeCar.new()
	camera.target = car
	for hz in [30, 60, 120]:
		car.state.v_fwd = 30.0
		car.state.yaw_rate = 0.85
		camera.set_framing(ChaseCamera.DEFAULT_FRAME, false)
		for tick in hz:
			car.state.v_fwd = 30.0 - (tick + 1) * 14.0 / hz
			camera._update_aim(1.0 / hz)
		near(camera._aim.x, -0.46 * (1.0 - exp(-5.5)), 0.001, "look left at %d Hz" % hz)
		near(camera._aim.y, -0.16 * (1.0 - exp(-5.5)), 0.001, "bounded braking dip at %d Hz" % hz)
	car.state.yaw_rate = -0.7
	for tick in 30:
		car.state.v_fwd += 0.1
		camera._update_aim(1.0 / 60.0)
	check(camera._aim.x > 0.0 and camera._aim.y > 0.0, "accelerating into a right turn")
	camera.set_framing(ChaseCamera.DEFAULT_FRAME, true)
	camera._update_aim(0.1)
	check(camera._aim == Vector2.ZERO, "steady mode removes any residual movement immediately")
	camera.steady = false
	camera.hood = true
	camera._update_aim(0.1)
	check(camera._aim == Vector2.ZERO, "bonnet view is unchanged")
	camera.hood = false
	camera.orbit_deg = 45.0
	camera._update_aim(0.1)
	check(camera._aim == Vector2.ZERO, "photo framing stays fixed")
	camera.orbit_deg = 0.0
	car.state.v_fwd = -6.0
	camera._update_aim(0.1)
	check(camera._aim == Vector2.ZERO, "no lean in reverse")
	camera.free()
	car.free()


func test_corner_cue_leaves_room_for_the_gap_on_a_foldable() -> void:
	var bad := 0
	for width in range(860, 1559):
		var vp := Vector2(width, 720)
		for insets: Vector2 in [Vector2.ZERO, Vector2(78, 0), Vector2(0, 78), Vector2(78, 78)]:
			var left := insets.x
			var right := insets.y
			var plate := Hud.cue_rect(vp, true, left, right, true)
			var gap_y := Hud.readout_baseline(vp, left, right)
			var k := 0.83 if width - left - right < 1110.0 else 1.0
			var cluster := Rect2(width-right-226-222*k,14,222*k,117*k).grow(4)
			if not (plate.end.y <= gap_y - 30 or plate.position.y >= gap_y + 15) or plate.intersects(cluster) \
					or plate.position.x < left + 274 or plate.end.x > width-right or plate.end.y > 180:
				bad += 1
	check(bad == 0, "all 2,796 layouts separate live gap, driver advice and instruments")


func test_contest_card_keeps_elapsed_separate_from_penalty_and_pending() -> void:
	var r := {"time_ms": 86000, "final_ms": 91000, "penalty_ms": 5000, "splits": [25000, 54000]}
	check(Hud.race_report(r).times == [25000, 29000, 32000], "all three sector times exclude the reset penalty")
	var opponent := {"win": false, "gap_s": 1.23, "rival": "RIVAL", "pending": true}
	check(Hud.battle_title(opponent) == Loc.t("FINISH") and Hud.battle_detail(opponent).contains("RIVAL"), "pending race is not a loss")
	opponent.erase("pending")
	check(Hud.battle_title(opponent) == Loc.t("YOU LOSE") and Hud.battle_detail(opponent).contains("1.23"), "completed gap and result")
	opponent.draw = true
	check(Hud.battle_title(opponent) == Loc.t("DRAW"), "exact tie")
	r.versus = {"escaped": true}
	check(Hud.race_report(r).times == [25000, 29000], "escaping rival cannot create an uncompleted sector")
	r.splits = []
	check(Hud.race_report(r).times.is_empty(), "a race can end before checkpoint one")


func test_leader_can_pull_away_and_finish_normally() -> void:
	var vs := {"lead": true, "chase": true, "escaped": true, "win": true, "rival": "R", "gap_s": 9.5}
	check(Hud.race_report({"time_ms": 90000, "splits": [30000, 55000], "versus": vs}).times == [30000, 25000, 35000], "leader still completes the last sector")
	check(Hud.battle_detail(vs) == Loc.t("beat %s by %.2f s") % ["R", 9.5], "the winner did not lose contact")


func test_time_trial_reference_belongs_with_the_clock() -> void:
	var clock := Hud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(clock)
	check(not clock._timer_gap_visible(), "missing ghosts do not reserve space")
	clock.ghost_label = "PACE"
	clock.ghost_gap_s = -0.254
	check(clock._timer_gap_visible() and clock._ghost_text() == Loc.t("PACE") + "  +0.25", "time behind a pace car")
	clock.ghost_label = "BEST"
	clock.ghost_gap_s = 0.426
	check(clock._ghost_text() == Loc.t("BEST") + "  -0.43", "faster than the personal best")
	clock.ghost_gap_s = -0.002
	check(clock._ghost_text().ends_with("  0.00"), "never display positive zero")
	clock.go_flash = true
	check(not clock._timer_gap_visible(), "launch has priority")
	clock.go_flash = false
	clock.versus = true
	check(not clock._timer_gap_visible(), "leave rival warnings centred")
	clock.versus = false
	clock.timer_label = "1/3"
	check(not clock._timer_gap_visible(), "never truncate event names")
	clock.timer_label = ""
	clock.drift_left_s = 31
	check(not clock._timer_gap_visible(), "drift target stays separate")
	clock.free()
