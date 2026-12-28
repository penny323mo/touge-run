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


func test_floating_stick_is_analog_and_centres_on_release() -> void:
	var t := TouchState.new()
	t.touch_down(0, C.STICK)
	t.set_stick(0, 0.4)
	check(is_equal_approx(t.steer_value(), 0.4), "partial deflection = partial steering")
	t.set_stick(0, -3.0)
	check(t.steer_value() == -1.0, "clamped to full lock")
	t.set_stick(0, NAN)
	check(t.steer_value() == 0.0, "NaN stick -> centred")
	t.touch_down(1, C.GAS)
	t.set_stick(1, 1.0)
	check(t.steer_value() == 0.0, "only the stick finger can steer")
	t.set_stick(0, 0.8)
	t.touch_move(0, C.NONE)
	check(is_equal_approx(t.steer_value(), 0.8) and t.is_down(C.STICK), "stick finger keeps the stick wherever it drags")
	check(t.is_down(C.GAS), "gas held with the other thumb at the same time")
	t.touch_up(0)
	check(t.steer_value() == 0.0 and t.is_down(C.GAS), "releasing the stick centres steering, gas stays")
	t.touch_down(0, C.STICK)
	t.set_stick(0, 1.0)
	t.clear_all()
	check(t.steer_value() == 0.0, "focus loss centres the stick")


func test_stick_curve_has_deadzone_and_full_lock() -> void:
	var tc := TouchControls.new()
	tc.touch = TouchState.new()
	tc._stick_radius = 100.0
	check(tc.stick_value_for(4.0) == 0.0, "inside dead zone = no steering")
	check(tc.stick_value_for(100.0) == 1.0 and tc.stick_value_for(-250.0) == -1.0, "rim and beyond = full lock")
	var half := tc.stick_value_for(50.0)
	check(half > 0.2 and half < 0.5, "half travel gives gentle steering (%.2f)" % half)
	check(tc.stick_value_for(30.0) < tc.stick_value_for(60.0), "monotonic")
	tc.free()


func test_pedal_layout_bounds_collision_and_notch_swap() -> void:
	for vp: Vector2 in [Vector2(860, 720), Vector2(1280, 720), Vector2(1579, 720), Vector2(1704, 720), Vector2(860, 1080)]:
		for safe: Rect2 in [Rect2(0, 0, 0, 0), Rect2(104, 0, 0, 44), Rect2(0, 0, 104, 44)]:
			for left: bool in [false, true]:
				var layout := PedalLayout.new()
				layout.left = left
				var bounds := layout.area(vp, safe)
				check(bounds.position.x >= safe.position.x and bounds.end.x <= vp.x - safe.size.x, "notch protected")
				check(bounds.position.y >= 264 and bounds.end.y <= vp.y - safe.size.y, "clear HUD and home bar")
				for step: int in [0, 5, 10]:
					layout.sizes = Vector3i.ONE * step
					for dest: Vector2 in [PedalLayout.AUTO, Vector2(0.5, 0.5), Vector2.ZERO, Vector2.ONE]:
						layout.positions.fill(dest)
						var buttons := layout.buttons_for(vp, safe)
						for ctl: int in PedalLayout.PEDALS:
							var b: Dictionary = buttons[ctl]
							var p: Vector2 = b.c
							check(bounds.grow(0.01).encloses(Rect2(p - Vector2.ONE * b.r, Vector2.ONE * 2.0 * b.r)), "pedal fits safe area")
							for other: int in PedalLayout.PEDALS:
								if other > ctl:
									check(p.distance_to(buttons[other].c) >= (b.r + buttons[other].r) * PedalLayout.HIT, "distinct hit targets")


func test_pedal_layout_drag_and_mirror() -> void:
	var layout := PedalLayout.new()
	var vp := Vector2(1579, 720)
	var buttons := layout.buttons_for(vp, Rect2())
	var region := layout.area(vp, Rect2())
	check(buttons[C.GAS].c == Vector2(1441, 588) and buttons[C.GAS].r == 108, "original accelerator preserved")
	layout.move(0, buttons[C.BRAKE].c, region, buttons)
	check(layout.positions[0] == PedalLayout.AUTO, "drag onto another key rejected")
	layout.move(0, Vector2(885, 480), region, buttons)
	layout.left = true
	var mirrored := layout.buttons_for(vp, Rect2())
	check((mirrored[C.GAS].c as Vector2).is_equal_approx(Vector2(694, 480)), "mirrored custom position")
	check(layout.scale_percent(0) == 100 and layout.opacity_percent(0) == 100, "original size and alpha")


func test_touch_fade_changes_only_ink_even_at_maximum_transparency() -> void:
	var pad := TouchControls.new()
	if not pad.has_method("face_alpha"):
		check(false, "missing master transparency for stick and all pedals")
		pad.free()
		return
	var vp := Vector2(1579, 720)
	var original := pad.pedals.buttons_for(vp, Rect2())
	for key in [C.GAS, C.BRAKE, C.DRIFT, C.STICK, C.RESET, C.PAUSE]:
		var previous := 1.01
		for percent in range(0, 101, 5):
			pad.set("fade", percent)
			var ink: float = pad.call("face_alpha", key, false)
			var active: float = pad.call("face_alpha", key, true)
			check(ink >= 0.0 and ink < previous + 0.0001, "predictable visibility")
			check(active >= ink and active >= 0.10, "visible press even while hidden")
			previous = ink
			if percent == 0:
				check(is_equal_approx(ink, 1.0), "original appearance at zero %")
			if key not in [C.RESET, C.PAUSE]:
				if percent == 40:
					check(ink < 0.5, "existing mid-range settings also reveal more road")
				if percent == 75:
					check(ink <= 0.17 and active <= 0.17, "default keeps the road clear even on throttle")
			if percent == 100:
				check(ink > 0.2 if key in [C.RESET, C.PAUSE] else ink == 0.0, "maximum fade retains navigation only")
	check(pad.pedals.buttons_for(vp, Rect2()) == original, "unchanged hit regions")
	pad.free()



func test_pressed_icons_respect_the_existing_per_key_alpha_when_master_is_off() -> void:
	var pad := TouchControls.new()
	if not pad.has_method("mark_alpha"):
		check(false, "no legacy icon policy")
	else:
		pad.fade = 0
		for opacity in [.4, .55, .86, 1.0]:
			check(is_equal_approx(float(pad.call("mark_alpha",opacity,1.0,true)),opacity), "legacy press contrast")
		pad.fade = 100
		check(is_equal_approx(float(pad.call("mark_alpha",.4,.10,true)),.36), "held feedback stays visible without a solid icon")
		check(pad.face_alpha(C.GAS, true) <= .11, "maximum transparency keeps the pressed fill faint")
		check(pad.call("mark_alpha",.4,0.0,false) == 0, "hidden until pressed")
	pad.free()
