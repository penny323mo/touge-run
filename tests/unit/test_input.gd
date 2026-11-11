extends TestCase
## SPEC-M0-001 §4: VehicleInputFrame legality + TouchState multi-finger behaviour (AC-002/AC-010 logic level).

const C := TouchState.Ctl


func test_frame_sanitizes_out_of_range_and_nan() -> void:
	var f := VehicleInputFrame.new()
	f.steer = 3.0
	f.throttle = -2.0
	f.brake = NAN
	var s := f.sanitized()
	check(s.steer == 1.0, "steer clamped to 1")
	check(s.throttle == 0.0, "throttle clamped to 0")
	check(s.brake == 0.0, "NaN brake -> 0")


func test_multi_finger_combos() -> void:
	for combo: Array in [[C.LEFT, C.GAS], [C.RIGHT, C.GAS], [C.LEFT, C.GAS, C.DRIFT], [C.RIGHT, C.GAS, C.DRIFT], [C.BRAKE, C.LEFT], [C.BRAKE, C.RIGHT]]:
		var t := TouchState.new()
		for i in combo.size():
			t.touch_down(i, combo[i])
		for c: int in combo:
			check(t.is_down(c), "combo %s: %s held" % [str(combo), C.keys()[c]])
		check(t.finger_count() == combo.size(), "combo finger count")
		for i in combo.size():
			t.touch_up(i)
		check(t.finger_count() == 0, "all released after lifting")


func test_release_one_finger_keeps_others() -> void:
	var t := TouchState.new()
	t.touch_down(0, C.LEFT)
	t.touch_down(1, C.GAS)
	t.touch_up(0)
	check(not t.is_down(C.LEFT) and t.is_down(C.GAS), "lifting steer finger keeps gas")


func test_slide_between_and_off_controls() -> void:
	var t := TouchState.new()
	t.touch_down(0, C.LEFT)
	t.touch_move(0, C.RIGHT)
	check(t.steer_value() == 1.0, "slide LEFT->RIGHT steers right")
	t.touch_move(0, C.NONE)
	check(t.steer_value() == 0.0 and t.finger_count() == 0, "slide off releases")
	t.touch_move(0, C.GAS)
	check(not t.is_down(C.GAS), "a released finger dragging back in does not press")


func test_edge_buttons_fire_once_and_never_latch() -> void:
	var t := TouchState.new()
	var fired: Array[int] = []
	t.edge_pressed.connect(func(c: int) -> void: fired.append(c))
	t.touch_down(0, C.RESET)
	t.touch_down(1, C.GAS)
	t.touch_move(1, C.PAUSE)
	check(fired == [C.RESET], "only RESET fired (slide onto PAUSE ignored)")
	check(t.finger_count() == 0, "edge buttons never held; sliding onto PAUSE released gas")


func test_clear_all_prevents_stuck_throttle() -> void:
	var t := TouchState.new()
	t.touch_down(0, C.GAS)
	t.touch_down(1, C.RIGHT)
	t.clear_all()  # blur / visibility hidden / orientation change
	check(t.finger_count() == 0 and not t.is_down(C.GAS), "clear_all drops everything")
	t.touch_up(0)  # late touchend after clear must not crash or re-press
	check(not t.is_down(C.GAS), "late touchend harmless")


func test_adapter_merges_touch_and_releases() -> void:
	InputAdapter.register_actions()
	var a := InputAdapter.new()
	a.touch.touch_down(0, C.GAS)
	a.touch.touch_down(1, C.LEFT)
	a.touch.touch_down(2, C.DRIFT)
	var f := a.sample()
	check(f.throttle == 1.0 and f.steer == -1.0 and f.drift, "touch -> frame (gas+left+drift)")
	var f2 := a.sample()
	check(f2.frame_id == f.frame_id + 1, "frame_id increments")
	a.release_all()
	var f3 := a.sample()
	check(f3.throttle == 0.0 and f3.steer == 0.0 and not f3.drift, "release_all -> neutral frame")
	a.free()


func test_ctl_of_tracks_each_finger_separately() -> void:
	var t := TouchState.new()
	t.touch_down(0, C.GAS)
	t.touch_down(1, C.LEFT)
	check(t.ctl_of(0) == C.GAS and t.ctl_of(1) == C.LEFT, "per-finger ownership")
	t.touch_move(1, C.NONE)
	check(t.ctl_of(1) == C.NONE and t.is_down(C.GAS), "finger 1 sliding off never affects finger 0's GAS")
	check(t.ctl_of(99) == C.NONE, "unknown finger owns nothing")
