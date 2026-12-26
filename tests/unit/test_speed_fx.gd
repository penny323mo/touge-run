extends TestCase


func test_no_effect_at_cruising_speed() -> void:
	check(SpeedFx.level_for(0.0) == 0.0 and SpeedFx.level_for(80.0) == 0.0, "nothing at town speed")


func test_level_rises_to_full_near_top_speed() -> void:
	var prev := 0.0
	for i in 21:
		var v := SpeedFx.level_for(i * 10.0)
		check(v >= prev, "monotonic at %d km/h" % (i * 10))
		prev = v
	near(SpeedFx.level_for(190.0), 1.0, 0.001, "full at top speed")
	check(SpeedFx.level_for(125.0) > 0.2 and SpeedFx.level_for(125.0) < 0.8, "partial at 125 km/h")


func test_impact_trauma_is_bounded() -> void:
	check(SpeedFx.trauma_for(0.5) >= 0.15, "light scrape still felt")
	near(SpeedFx.trauma_for(100.0), 1.0, 0.001, "capped")
	check(SpeedFx.trauma_for(7.0) < SpeedFx.trauma_for(12.0), "harder hit shakes more")


func test_shutter_is_bounded_and_independent_of_refresh_rate() -> void:
	check(SpeedFx.shutter_for(0.0) == 0.0 and SpeedFx.shutter_for(8.0) == 0.0, "clear at low speed")
	check(is_equal_approx(SpeedFx.shutter_for(25.0), 0.25), "one hundredth of a second travel")
	check(is_equal_approx(SpeedFx.shutter_for(105.0), 0.43), "high speed bound")
