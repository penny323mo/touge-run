extends TestCase


func test_roll_angle_from_gravity_in_any_orientation() -> void:
	var g := 9.81
	# Landscape, held level: gravity along the device's x axis, whichever side is up and whichever
	# sign convention the browser uses.
	check(absf(ControlPrefs.roll_deg(g, 0.0, true)) < 0.01 and absf(ControlPrefs.roll_deg(-g, 0.0, true)) < 0.01, "landscape level = 0 deg")
	for d: float in [10.0, 25.0, -25.0, 60.0]:
		var r := deg_to_rad(d)
		# right edge of the device up; reading points up (Android) and its negation (iOS)
		var a := ControlPrefs.roll_deg(g * cos(r), g * sin(r), true)
		var b := ControlPrefs.roll_deg(-g * cos(r), -g * sin(r), true)
		check(absf(a - d) < 0.01 and absf(b - d) < 0.01, "landscape roll %d deg read the same under both conventions (%.1f / %.1f)" % [int(d), a, b])
		# upright (opened foldable): the y axis is the vertical one
		var p := ControlPrefs.roll_deg(-g * sin(r), g * cos(r), false)
		check(absf(p - d) < 0.01, "upright roll %d deg (%.1f)" % [int(d), p])
	check(ControlPrefs.roll_deg(0.4, -0.3, true) == 0.0, "phone lying flat gives no steering")
	check(ControlPrefs.roll_deg(NAN, 1.0, true) == 0.0, "bad reading gives no steering")


func test_tilt_steering_curve_and_levels() -> void:
	for lv in 3:
		check(ControlPrefs.tilt_steer(1.0, lv) == 0.0, "level %d: dead zone around level" % lv)
		check(ControlPrefs.tilt_steer(ControlPrefs.TILT_LOCK_DEG[lv], lv) == 1.0 and ControlPrefs.tilt_steer(-80.0, lv) == -1.0, "level %d: full lock at its angle and beyond" % lv)
		check(ControlPrefs.tilt_steer(8.0, lv) < ControlPrefs.tilt_steer(14.0, lv), "level %d: monotonic" % lv)
	check(ControlPrefs.tilt_steer(12.0, 0) < ControlPrefs.tilt_steer(12.0, 1) and ControlPrefs.tilt_steer(12.0, 1) < ControlPrefs.tilt_steer(12.0, 2), "higher sensitivity steers more for the same roll")
	check(ControlPrefs.tilt_steer(12.0, 99) == ControlPrefs.tilt_steer(12.0, 2), "out-of-range level is clamped")


func test_shell_report_is_parsed() -> void:
	var r := ControlPrefs.parse_report("on,9.2,3.35,1")
	check(r["state"] == "on" and absf(float(r["deg"]) - 20.0) < 0.2, "on + reading -> roll angle (%.1f)" % float(r["deg"]))
	check(ControlPrefs.parse_report("needs_tap,0,0,1")["state"] == "needs_tap" and float(ControlPrefs.parse_report("needs_tap,0,0,1")["deg"]) == 0.0, "state passes through")
	check(ControlPrefs.parse_report("")["state"] == "unsupported", "no browser shell = unsupported")


func test_options_persist_and_status_text() -> void:
	SaveService.wipe()
	ControlPrefs.load_saved(true)
	check(not ControlPrefs.tilt and ControlPrefs.tilt_level == 1 and not ControlPrefs.auto_gas, "defaults: stick, mid, manual gas")
	check(ControlPrefs.status_text("needs_tap") == "", "no status line while tilt is off")
	ControlPrefs.tilt = true
	ControlPrefs.tilt_level = 2
	ControlPrefs.auto_gas = true
	ControlPrefs.save()
	ControlPrefs.tilt = false
	SaveService._loaded = false
	SaveService._data = {}
	ControlPrefs.load_saved(true)
	check(ControlPrefs.tilt and ControlPrefs.tilt_level == 2 and ControlPrefs.auto_gas, "all three survive a reload")
	for st: String in ["on", "needs_tap", "denied", "waiting", "nosensor", "unsupported"]:
		var key := ControlPrefs.status_text(st)
		check(key != "" and Loc.ZH.has(key), "status '%s' has a translated line" % st)
	SaveService.wipe()
	ControlPrefs.load_saved(true)


func test_adapter_adds_tilt_and_auto_gas() -> void:
	InputAdapter.register_actions()
	var a := InputAdapter.new()
	a.tilt_steer = 0.4
	check(is_equal_approx(a.sample().steer, 0.4), "tilt steers on its own")
	a.touch.touch_down(1, TouchState.Ctl.LEFT)
	check(a.sample().steer < 0.0, "the on-screen control still works with tilt on")
	a.touch.clear_all()
	a.tilt_steer = 3.0
	check(a.sample().steer == 1.0, "combined steering is clamped")
	a.tilt_steer = 0.0
	check(a.sample().throttle == 0.0, "manual gas by default")
	a.auto_gas = true
	check(a.sample().throttle == 1.0 and a.sample().brake == 0.0, "auto gas holds the accelerator")
	a.touch.touch_down(0, TouchState.Ctl.BRAKE)
	var f := a.sample()
	check(f.throttle == 0.0 and f.brake == 1.0, "BRAKE lifts the automatic accelerator")
	a.tilt_steer = 0.5
	a.release_all()
	check(a.tilt_steer == 0.0, "release_all centres tilt steering")
	a.free()


func test_easy_mode_is_the_three_assists_together() -> void:
	SaveService.wipe()
	ControlPrefs.load_saved(true)
	check(not ControlPrefs.easy() and ControlPrefs.brake_level == 0 and ControlPrefs.steer_level == ControlPrefs.DEFAULT_STEER, "assists off by default")
	ControlPrefs.set_easy(true)
	check(ControlPrefs.auto_gas and ControlPrefs.brake_level == 10 and ControlPrefs.steer_level == 10 and ControlPrefs.easy(), "easy mode switches all three on")
	ControlPrefs.brake_level = 0
	check(not ControlPrefs.easy(), "one assist off = no longer easy mode")
	ControlPrefs.brake_level = 10
	ControlPrefs.save()
	ControlPrefs.set_easy(false)
	SaveService._loaded = false
	SaveService._data = {}
	ControlPrefs.load_saved(true)
	check(ControlPrefs.easy(), "easy mode survives a reload")
	SaveService.wipe()
	ControlPrefs.load_saved(true)


func test_auto_brake_overrides_the_accelerator_only_when_needed() -> void:
	var saved := ControlPrefs.brake_level
	ControlPrefs.brake_level = 10
	var f := ControlPrefs.with_auto_brake(VehicleInputFrame.make(0.3, 1.0, 0.0), VehicleInputFrame.make(0.0, 1.0, 0.0))
	check(f.throttle == 1.0 and f.brake == 0.0 and is_equal_approx(f.steer, 0.3), "no braking planned: the frame is untouched")
	f = ControlPrefs.with_auto_brake(VehicleInputFrame.make(0.3, 1.0, 0.0), VehicleInputFrame.make(0.0, 0.35, 0.0))
	check(is_equal_approx(f.throttle, 0.35) and f.brake == 0.0, "near the corner target, lift before braking")
	f = ControlPrefs.with_auto_brake(VehicleInputFrame.make(0.3, 1.0, 0.0), VehicleInputFrame.make(0.0, 0.0, 0.6))
	check(f.throttle == 0.0 and is_equal_approx(f.brake, 0.6) and is_equal_approx(f.steer, 0.3), "braking planned: brake on, accelerator off, steering kept")
	f = ControlPrefs.with_auto_brake(VehicleInputFrame.make(0.0, 0.0, 1.0), VehicleInputFrame.make(0.0, 0.0, 0.4))
	check(f.brake == 1.0, "the player's own harder braking wins")

	var prev_lift := -1.0
	for level in 11:
		ControlPrefs.brake_level = level
		var player := VehicleInputFrame.make(-0.4, 1.0, 0.0)
		var stop := VehicleInputFrame.make(0, 0, 1)
		f = ControlPrefs.with_auto_brake(player, stop)
		var response := 1.0 - f.throttle + f.brake
		var weight := 0.068 * level if level <= 5 else 0.34 + 0.132 * (level - 5)
		check(response > prev_lift and (f.brake > 0.0) == (level > 0), "progressive pedal response %d" % level)
		check(is_equal_approx(f.steer, -0.4), "assisted pedals preserve steering")
		var lift := 0.142 * level if level <= 5 else 0.71 + 0.058 * (level - 5)
		near(f.throttle, 1.0 - lift, 0.00001, "two linear throttle ranges")
		near(f.brake, weight, 0.00001, "two linear braking ranges")
		prev_lift = response
		f = ControlPrefs.with_auto_brake(VehicleInputFrame.make(0, 0, 0), stop)
		check(is_equal_approx(f.brake, weight), "proportional when coasting %d" % level)
		f = ControlPrefs.with_auto_brake(VehicleInputFrame.make(0, 0, 1), stop)
		check(f.brake == 1.0, "manual full brake always wins")
	ControlPrefs.brake_level = saved


func test_every_assist_switches_off_and_has_a_strength() -> void:
	var base := CarCatalog.make_spec(CarCatalog.get_def("gt"))
	var spec := base.duplicate() as CarSpec
	var keep := [ControlPrefs.steer_level, ControlPrefs.drift_assist, ControlPrefs.steer_sense]
	var previous := -1.0
	for level in 11:
		ControlPrefs.steer_level = level
		ControlPrefs.apply_to_spec(spec, base)
		check(spec.assist_strength > previous and spec.drift_corner_brake == 0.0, "steering increases without braking at %d" % level)
		var expected := 0.071 * level / 5.0 if level <= 5 else 0.071 + 0.069 * (level - 5) / 5.0
		near(spec.assist_strength, expected, 0.000001, "two linear steering ranges")
		if level == 5:
			near(spec.auto_drift_steer, 0.76, 0.000001, "former 7 drift threshold")
		if level == 10:
			check(is_equal_approx(spec.assist_strength, 0.14) and is_equal_approx(spec.auto_drift_steer, minf(base.auto_drift_steer, 0.7)), "maximum exactly matches the old middle setting")
		previous = spec.assist_strength
	ControlPrefs.drift_assist = false
	ControlPrefs.apply_to_spec(spec, base)
	check(not spec.auto_drift, "drift assist OFF: steering hard does not start a slide by itself")
	ControlPrefs.drift_assist = true
	var locks: Array[float] = []
	for s in 3:
		ControlPrefs.steer_sense = s
		ControlPrefs.apply_to_spec(spec, base)
		locks.append(spec.steering_limit_high_speed)
	check(locks[0] < locks[1] and locks[1] < locks[2], "sensitivity LOW < MID < HIGH lock at speed (%s)" % str(locks))
	check(ControlPrefs.SENSE_CURVE[0] > ControlPrefs.SENSE_CURVE[2], "HIGH sensitivity: a straighter stick curve")
	ControlPrefs.steer_level = keep[0]
	ControlPrefs.drift_assist = keep[1]
	ControlPrefs.steer_sense = keep[2]


func test_numeric_assist_saves_and_older_settings() -> void:
	for enabled: bool in [false, true]:
		SaveService.wipe()
		SaveService.set_option("steer_assist", enabled)
		ControlPrefs.load_saved(true)
		check(ControlPrefs.steer_level == 10, "boolean-only saves retain the capped former middle/strong choice")
	for key: String in ["steer_level", "steer_lv"]:
		for old in (3 if key == "steer_level" else 4):
			SaveService.wipe()
			SaveService.set_number(key, old)
			SaveService.set_option("auto_brake", old > 0)
			ControlPrefs.load_saved(true)
			check(ControlPrefs.steer_level == [0, 5, 10, 10][old] and ControlPrefs.brake_level == (10 if old > 0 else 0), "migrate %s=%d" % [key, old])
	for level in 11:
		ControlPrefs.steer_level = level
		ControlPrefs.brake_level = 10 - level
		ControlPrefs.save()
		SaveService._loaded = false
		ControlPrefs.load_saved(true)
		check(ControlPrefs.steer_level == level and ControlPrefs.brake_level == 10 - level, "independent levels survive reload %d" % level)
	SaveService.wipe()
	ControlPrefs.load_saved(true)


func test_lift_warning_uses_speed_direction_and_grip() -> void:
	var path := TrackPath.from_segments([["S", 120.0, 0.0], ["L", 30.0, 90.0, 0.0], ["S", 120.0, 0.0]])
	var plan := PathDriver.new(path)
	check(plan.corner_cue(20, 12, path.length).is_empty(), "no cue below corner speed")
	var fast := plan.corner_cue(25, 30, path.length)
	check(fast.left and fast.tight and fast.lift, "fast approach calls for an earlier lift")
	check(not plan.corner_cue(25, 26, path.length).lift, "slower approach gives direction before lift")
	check(plan.corner_cue(25, 30, 90).is_empty(), "no advice beyond a practice finish")
	check(not PathDriver.new(path.reversed()).corner_cue(25, 30, path.length).left, "reverse direction mirrors the turn")
	plan.lat_accel_budget *= 0.7
	check(plan.corner_cue(25, 30, path.length).target < fast.target, "less grip lowers the advised entry speed")
	var drift := VehicleInputFrame.make(0.8, 1, 0)
	drift.drift = true
	ControlPrefs.with_auto_brake(drift, VehicleInputFrame.make(0, 0, 1), 10)
	check(drift.throttle == 1.0 and drift.brake == 0.0, "manual drift entry stays under player control")


func test_corner_coach_selects_measured_loss() -> void:
	var p := TrackPath.from_segments([["S", 100.0, 0.0], ["L", 30.0, 90.0, 0.0], ["S", 55.0, 0.0], ["R", 60.0, 90.0, 0.0], ["S", 100.0, 0.0]])
	var coach := CornerCoach.new(p, 22, p.length - 40)
	var sector := SectorPractice.new()
	sector.sector = 1
	sector.start_s = 22
	sector.finish_s = 170
	for i in range(11, p.count()):
		coach.observe(p.distance_at(i), i * 100, 90.0 if i != 56 else 61.0)
	var best := coach.samples.duplicate(true)
	best["2"].ms -= 520
	var pick := coach.select_bend(sector, best)
	check(pick.corner == 2 and not pick.left and pick.loss_ms == 520, "actual time loss wins over sector fallback")
	check(coach.samples["1"].low == 61 and coach.samples["1"].exit == 90, "minimum and exit speed are separate")
	pick = coach.select_bend(sector, {})
	check(pick.corner == 1 and pick.loss_ms == 0, "no invented first-lap loss")
	check(pick.approach_s(p, 22.0) < pick.start_s and pick.record_key("TRK-01") != sector.record_key("TRK-01"), "dedicated approach and record")

func test_midpoint_upgrade_is_applied_once() -> void:
	SaveService.wipe()
	SaveService.set_options({"steer_level_10": 7, "brake_level_10": 7})
	ControlPrefs.load_saved(true)
	check(ControlPrefs.steer_level == 5 and ControlPrefs.brake_level == 5, "old normal becomes new midpoint")
	ControlPrefs.brake_level = 7
	ControlPrefs.steer_level = 0
	ControlPrefs.save()
	ControlPrefs.load_saved(true)
	check(ControlPrefs.steer_level == 0 and ControlPrefs.brake_level == 7, "new levels persist unchanged")
	SaveService.wipe()
	ControlPrefs.load_saved(true)


func test_racing_line_respects_old_saves_then_stays_independent() -> void:
	SaveService.wipe()
	SaveService.set_option("corner_cues", false)
	ControlPrefs.load_saved(true)
	check(not ControlPrefs.racing_line, "keep the road clear for a player who opted out of guidance")
	ControlPrefs.racing_line = true
	ControlPrefs.save()
	SaveService._loaded = false
	SaveService._data = {}
	ControlPrefs.load_saved(true)
	check(ControlPrefs.racing_line and not ControlPrefs.corner_cues, "line alone survives reload")
	SaveService.wipe()
	ControlPrefs.load_saved(true)


func test_corner_coach_uses_real_sector_and_observed_contact() -> void:
	var path := TrackPath.from_segments([["S", 100.0, 0.0], ["L", 30.0, 90.0, 0.0], ["S", 55.0, 0.0], ["R", 60.0, 90.0, 0.0], ["S", 100.0, 0.0]])
	var coach := CornerCoach.new(path, 22, path.length - 40)
	var sector := SectorPractice.new()
	sector.sector = 1
	sector.start_s = 22
	sector.finish_s = 170
	var gates := PackedFloat32Array([170.0, 300.0])
	for i in range(11, path.count()):
		coach.observe(path.distance_at(i), i * 85, 89, i == 110)
	var bend := coach.select_bend(sector, {}, gates)
	check(bend.corner == 2 and bend.sector == 2 and bend.contact and bend.loss_ms == 0, "no reference: show the actual rub and sector")
	var best := coach.samples.duplicate(true)
	best["1"].ms -= 210
	bend = coach.select_bend(sector, best, gates)
	check(bend.corner == 1 and bend.sector == 1 and bend.loss_ms == 210 and not bend.contact, "actual lost time takes precedence")
	best["2"].ms -= 410
	bend = coach.select_bend(sector, best, gates)
	check(bend.corner == 2 and bend.sector == 2 and bend.loss_ms == 410, "two independent practice actions point at the right location")
	coach.reset(22)
	check(coach.select_bend(sector, {}, gates) == null, "new race forgets the old contact")
