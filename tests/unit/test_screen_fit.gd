extends TestCase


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
