extends TestCase
## The classic dial derives gears from speed. Powered cars report the actual transmission.


func test_gear_and_rpm_ranges() -> void:
	var prev_gear := 1
	for kmh in range(0, 181):
		var g := GearDisplay.gear_for(float(kmh))
		var rpm := GearDisplay.rpm_for(float(kmh))
		check(g >= 1 and g <= 5, "gear in 1..5 at %d km/h" % kmh)
		check(g >= prev_gear, "gear never drops as speed rises (%d km/h)" % kmh)
		check(rpm >= GearDisplay.IDLE_RPM and rpm <= GearDisplay.REDLINE_RPM, "rpm in range at %d km/h (%.0f)" % [kmh, rpm])
		prev_gear = g
	check(GearDisplay.gear_for(0.0) == 1 and GearDisplay.gear_for(155.0) == 5, "1st at rest, 5th at top speed")
	check(GearDisplay.rpm_for(47.0) > GearDisplay.rpm_for(49.0), "revs drop on the 1->2 upshift")
	check(GearDisplay.rpm_for(10.0, true) < 5000.0, "reverse rpm bounded")


func _hud() -> Hud:
	var hud := Hud.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func test_classic_dial_preserves_the_seven_argument_readout() -> void:
	var old := _hud()
	var hud := _hud()
	var t := CarTelemetry.new()
	var state := CarState.new()
	state.gear = 8
	state.rpm = 14000.0
	state.shift_left = 0.1
	var rpm := 900.0
	for def: Dictionary in CarCatalog.classics():
		var spec := CarCatalog.make_spec(def)
		for speed: float in [0.0, 47.9, 48.0, 78.0, 108.0, 136.0, 180.0, 19.0, 1.8, 0.0]:
			t.speed_kmh = speed
			t.forward_speed_mps = -speed / 3.6 if speed <= 19.0 else speed / 3.6
			var reverse := t.forward_speed_mps < -0.5
			hud.free_rev_rpm = CarFx.free_rev_rpm(1.0 if speed == 0.0 else 0.0, spec)
			old.free_rev_rpm = 6800.0 if speed == 0.0 else 0.0
			rpm = lerpf(rpm, maxf(GearDisplay.rpm_for(speed, reverse), old.free_rev_rpm), 0.25)
			old.show_state(t, {}, "", 0.0, false, 0.0, "")
			hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
			var label := "R" if reverse else str(GearDisplay.gear_for(speed))
			check(hud._gear_text == label and old._gear_text == label, def.id + " classic forward and reverse")
			check(hud._rpm == rpm and old._rpm == rpm, def.id + " unchanged smoothing and free revs")
			check(hud._rev_lights() == ceili(15.0 * (rpm / 9000.0)), def.id + " classic dial scale")
	t.speed_kmh = 200.0
	t.forward_speed_mps = 55.0
	for i in 20:
		hud.show_state(t, {}, "", 0.0, false, 0.0, "")
	check(hud._gear_color == Color("ff6047") and hud._gear_text == "5", "classic red warning still applies in fifth")
	old.free()
	hud.free()


func test_countdown_tracks_the_motor_target_and_releases_immediately() -> void:
	var hud := _hud()
	var t := CarTelemetry.new()
	var state := CarState.new()
	for def: Dictionary in CarCatalog.expansion():
		var spec := CarCatalog.make_spec(def)
		hud.countdown = 3
		for gas: float in [0.0, 0.5, 1.0, 0.0, 1.0]:
			hud.free_rev_rpm = CarFx.free_rev_rpm(gas, spec)
			hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
			var target := lerpf(spec.idle_rpm, 0.85 * spec.redline_rpm, gas)
			near(hud._rpm, target, 0.001, def.id + " line throttle " + str(gas))
			near(CarFx.step_motor_rpm(hud._rpm, 0.1, state, spec, gas), target, 0.001, def.id + " steady audio target")
			check(hud._rev_lights() == ceili(15.0 * (target / spec.redline_rpm)), def.id + " redline scale")
		hud.countdown = 0
		hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
		check(hud._rpm == spec.idle_rpm, def.id + " stale throttle cannot survive GO")
	hud.free()


func test_real_gear_changes_and_shift_lights() -> void:
	var hud := _hud()
	var t := CarTelemetry.new()
	var gas := VehicleInputFrame.make(0.0, 1.0, 0.0)
	for def: Dictionary in CarCatalog.expansion():
		var spec := CarCatalog.make_spec(def)
		var state := CarState.new()
		var gears := spec.transmission.size()
		for index in gears:
			var label: String = def.id + " gear " + str(index + 1)
			state.v_fwd = spec.transmission[index] * 0.96
			CarDynamics.step(state, spec, gas, 1.0 / 60.0)
			t.speed_kmh = state.speed() * 3.6
			hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
			check(hud._gear_text == str(index + 1) and hud._rpm == state.rpm, label + " follows the crank")
			check(hud._speed_kmh == t.speed_kmh and hud._rev_lights() == 15, label + " full dial near redline")
			var top := index == gears - 1
			check(hud._gear_color == Color("ffc14f" if top else "ff6047"), label + " warn only before an upshift")
			if top:
				continue
			state.v_fwd = spec.transmission[index] * 0.99
			CarDynamics.step(state, spec, gas, 1.0 / 60.0)
			hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
			check(hud._gear_text == str(index + 2) and hud._rpm == state.rpm, label + " immediate shift and rev drop")
			check(state.shift_left > 0.0 and hud._gear_color == Color("e4f5ff"), label + " shift in progress")
			CarDynamics.step(state, spec, gas, spec.shift_time)
			hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
			check(state.shift_left == 0.0 and hud._gear_color == Color("ffc14f"), label + " shift has ended")
	hud.free()


func test_drift_skip_reverse_recovery_and_vehicle_switches() -> void:
	var hud := _hud()
	var t := CarTelemetry.new()
	var spec := CarCatalog.make_spec(CarCatalog.get_def("grandprix"))
	var state := CarState.new()
	var coast := VehicleInputFrame.new()
	state.v_fwd = spec.transmission[6]
	CarDynamics.step(state, spec, coast, 1.0 / 60.0)
	t.speed_kmh = 67.0
	t.drift_state = "DRIFTING"
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_text == "8" and hud._rpm == state.rpm and hud._speed_kmh == 67.0, "rolling start skips gears independently of slide speed")
	state.v_fwd = -0.4
	CarDynamics.step(state, spec, coast, 1.0 / 60.0)
	t.forward_speed_mps = state.v_fwd
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_text == "R" and hud._rpm == state.rpm and hud._gear_color == Color("ffc14f"), "slow reverse follows physics")
	state.reset()
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_text == "1" and hud._rpm == spec.idle_rpm and hud._gear_color == Color("ffc14f"), "recovery goes straight to first and idle")
	state.shift_left = 0.04
	state.rpm = 14500.0
	var kart := CarCatalog.make_spec(CarCatalog.get_def("kart"))
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, kart)
	check(hud._gear_text == "1" and hud._rev_lights() == 15 and hud._gear_color == Color("ffc14f"), "single gear has no shift or warning")
	t.speed_kmh = 0.0
	hud.show_state(t, {}, "", 0.0, false, 0.0, "")
	check(hud._rpm == 900.0 and hud._rev_lights() == 2 and hud._gear_color == Color("ffc14f"), "classic scale and smoothing reset after a high-rev car")
	hud.free()


func test_same_speed_can_have_two_gears_and_a_downshift() -> void:
	var hud := _hud()
	var t := CarTelemetry.new()
	var spec := CarCatalog.make_spec(CarCatalog.get_def("sprint"))
	var state := CarState.new()
	var coast := VehicleInputFrame.new()
	for gear: int in [1, 2]:
		state.gear = gear
		state.v_fwd = spec.transmission[0] * 0.90
		CarDynamics.step(state, spec, coast, 1.0 / 60.0)
		t.speed_kmh = state.speed() * 3.6
		hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
		check(hud._gear_text == str(gear) and hud._rpm == state.rpm, "hysteresis holds gear " + str(gear))
	state.v_fwd = spec.transmission[0] * 0.82
	CarDynamics.step(state, spec, coast, 1.0 / 60.0)
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_text == "1" and hud._gear_color == Color("e4f5ff") and hud._rpm == state.rpm, "downshift reports its own revs and cut")
	state.shift_left = 0.0
	state.rpm = spec.redline_rpm * 0.95 - 1.0
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_color == Color("ffc14f"), "one rpm below the warning")
	state.rpm += 1.0
	hud.show_state(t, {}, "", 0.0, false, 0.0, "", state, spec)
	check(hud._gear_color == Color("ff6047"), "warning begins at 95 percent")
	hud.free()
