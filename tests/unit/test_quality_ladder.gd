extends TestCase

const ALL_ON := {"shadows": true, "msaa_glow": true, "fx": true, "scale": true}


func test_nothing_dropped_at_good_frame_rate() -> void:
	check(QualityLadder.next_step(60.0, ALL_ON) == "", "60 fps keeps everything")
	check(QualityLadder.next_step(40.0, ALL_ON) == "", "exactly 40 fps keeps shadows")


func test_steps_come_in_order() -> void:
	var active := ALL_ON.duplicate()
	var order: Array = []
	for i in 6:
		var s := QualityLadder.next_step(20.0, active)
		if s == "":
			break
		order.append(s)
		active[s] = false
	check(order == ["shadows", "msaa_glow", "fx", "scale"], "order at 20 fps: %s" % str(order))
	check(QualityLadder.next_step(5.0, active) == "", "nothing left to drop")


func test_later_steps_need_lower_frame_rates() -> void:
	var active := ALL_ON.duplicate()
	active["shadows"] = false
	check(QualityLadder.next_step(36.0, active) == "", "36 fps without shadows: keep MSAA")
	check(QualityLadder.next_step(33.0, active) == "msaa_glow", "33 fps: drop MSAA + glow")
	active["msaa_glow"] = false
	check(QualityLadder.next_step(31.0, active) == "", "31 fps: keep effects")
	check(QualityLadder.next_step(29.0, active) == "fx", "29 fps: drop particle effects")


func test_phone_coverage_preserves_existing_effect_and_low_tiers() -> void:
	var tiers := [Viewport.MSAA_4X, Viewport.MSAA_2X, Viewport.MSAA_DISABLED,
			Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED]
	for i in tiers.size():
		check(QualityLadder.phone_msaa(i) == tiers[i], "phone sample coverage at step %d" % i)


func test_phone_pixels_follow_backing_size_and_rotation() -> void:
	for px: Vector2i in [Vector2i(2532, 1170), Vector2i(1170, 2532), Vector2i(2796, 1290), Vector2i(2048, 2732)]:
		var normal := QualityLadder.phone_scale(px, false)
		var low := QualityLadder.phone_scale(px, true)
		var area := px.x * px.y
		check(absf(area * normal * normal - minf(area, 3000000.0)) < 2.0, "Auto resolves up to three megapixels")
		for tier in [1, 2]:
			var scale := QualityLadder.phone_scale(px, false, tier)
			var expected := 1800000.0 if tier == 1 else 920000.0
			check(absf(area * scale * scale - expected) < 2.0, "intermediate pixel budget survives rotation")
		check(px.x * px.y * low * low <= 520001.0 and low < normal, "Low 3D pixel budget")
	check(QualityLadder.phone_scale(Vector2i(844, 390), false) == 1.0, "small buffers are never upscaled")
	check(QualityLadder.phone_scale(Vector2i.ZERO, false) == 1.0, "layout before first size")


func test_phone_pressure_after_a_fast_start_and_brief_jitter() -> void:
	var ladder := QualityLadder.new()
	var drops := 0
	for i in 600:
		if ladder.sample_phone(0.08 if i == 250 else 1.0 / 60.0):
			drops += 1
	check(drops == 0, "isolated stutter does not downgrade a smooth run")
	for i in 100:
		if ladder.sample_phone(1.0 / 24.0):
			drops += 1
	check(drops > 0, "a fast first ten seconds cannot hide sustained late slowdown")


func test_phone_repeated_hitches_even_with_a_fast_median() -> void:
	var ladder := QualityLadder.new()
	var dropped := false
	for i in 220:
		if ladder.sample_phone(0.051 if i % 7 == 0 else 1.0 / 60.0):
			dropped = true
	check(dropped, "persistent frame spikes trigger a drop even at a 60 fps median")
	ladder.reset()
	for i in 160:
		check(not ladder.sample_phone(1.0 / 60.0), "no stale samples after reset")


func test_phone_recovery_needs_uninterrupted_driving() -> void:
	var ladder := QualityLadder.new()
	for i in 1780:
		ladder.sample_phone(1.0 / 60.0)
	check(ladder.next_grid_tier(4) == 4, "less than thirty seconds cannot promote")
	for i in 100:
		ladder.sample_phone(1.0 / 60.0)
	for tier: int in [0, 1, 2, 3, 4]:
		check(ladder.next_grid_tier(tier) == [0, 0, 1, 2, 2][tier], "one tier from %d" % tier)
	ladder.sample_phone(0.041)
	check(ladder.next_grid_tier(2) == 2, "late frame just before the flag")
	ladder.reset()
	for i in 2500:
		ladder.sample_phone(1.0 / 60.0, i != 1600)
	check(ladder.next_grid_tier(2) == 2, "stopped car breaks the driving streak")
	for i in 2200:
		ladder.sample_phone(1.0 / 60.0)
	check(ladder.next_grid_tier(1) == 0, "later steady driving can qualify again")
	ladder.reset()
	check(ladder.next_grid_tier(1) == 1, "pause discards the streak")
	for i in 2600:
		ladder.sample_phone(1.0 / 55.0)
	check(ladder.next_grid_tier(1) == 1, "a steady 55 is still below budget")


func test_recovery_checks_the_unfinished_window_at_the_flag() -> void:
	for end_fps in [45.0, 55.0, 58.0, 60.0]:
		var ladder := QualityLadder.new()
		for i in 1820:
			ladder.sample_phone(1.0 / 60.0)
		for i in int(end_fps):
			ladder.sample_phone(1.0 / end_fps)
		check(ladder.next_grid_tier(2) == (1 if end_fps >= 57 else 2), "final second at %d fps" % end_fps)
