extends TestCase

const MenuScript := preload("res://game/scripts/ui/menu.gd")


func test_plan_is_repeatable_spaced_and_clear_of_both_ends() -> void:
	var a := Traffic.plan(1860.0, 42)
	var b := Traffic.plan(1860.0, 42)
	check(a.size() >= 6 and a.size() <= 12, "a 1.9 km course gets a handful of cars (%d)" % a.size())
	check(str(a) == str(b), "same course and seed = same traffic")
	check(str(a) != str(Traffic.plan(1860.0, 43)), "another seed = other traffic")
	var prev := -999.0
	var left := 0
	for d: Dictionary in a:
		check(float(d["s"]) >= Traffic.FIRST_M and float(d["s"]) < 1860.0 * Traffic.PLACE_SHARE, "car at %.0f m starts where the player can still catch it" % float(d["s"]))
		check(float(d["s"]) - prev >= Traffic.SPACING_MIN_M, "at least %.0f m between cars" % Traffic.SPACING_MIN_M)
		check(is_equal_approx(absf(float(d["lat"])), Traffic.LANE) or is_equal_approx(absf(float(d["lat"])), Traffic.HOG_LAT), "in a lane or straddling the centre line")
		check(float(d["cruise"]) >= Traffic.SPEED_MIN and float(d["cruise"]) <= Traffic.SPEED_MAX, "cruising speed in range")
		check(ResourceLoader.exists("res://game/assets/models/cars/%s.scn" % String(d["body"])), "body %s exists" % String(d["body"]))
		check(a.find(d) == 0 or float(d["cruise"]) >= float(a[a.find(d) - 1]["cruise"]), "no car is faster than the one ahead of it")
		left += 1 if float(d["lat"]) < 0.0 else 0
		prev = float(d["s"])
	check(left > 0 and left < a.size(), "both lanes are used")
	check(Traffic.plan(200.0, 1).is_empty(), "too short a road gets no traffic")


func test_traffic_slows_for_bends() -> void:
	check(Traffic.pace_for(16.0, 0.0) == 16.0, "cruise on the straight")
	check(Traffic.pace_for(16.0, 0.05) < 10.0, "a 20 m radius bend is taken slowly (%.1f m/s)" % Traffic.pace_for(16.0, 0.05))
	check(Traffic.pace_for(16.0, -0.05) == Traffic.pace_for(16.0, 0.05), "left and right bends alike")
	check(Traffic.pace_for(16.0, 0.05, 0.5) < Traffic.pace_for(16.0, 0.05), "slower still on snow")


func test_mode_button_cycle_and_record_key() -> void:
	GameConfig.set_mode_index(0)
	check(GameConfig.versus == 0 and not GameConfig.traffic and GameConfig.mode_key("TRK-01") == "TRK-01", "0 = time attack")
	var seen: Array = []
	for i in 9:
		seen.append([GameConfig.versus, GameConfig.traffic])
		GameConfig.set_mode_index(GameConfig.mode_index() + 1)
	check(str(seen) == str([[0, false], [1, false], [2, false], [3, false], [0, true], [1, false], [2, false], [0, false], [0, false]]), "cycle: time attack, three rivals, traffic, chase, lead, rally, drift (%s)" % str(seen))
	check(GameConfig.mode_index() == 0, "and back to time attack")
	GameConfig.set_mode_index(5)
	check(GameConfig.chase and GameConfig.versus == GameConfig.CHASE_LEVEL and not GameConfig.traffic and GameConfig.mode_index() == 5, "5 = chase battle against the EASY-pace rival")
	check(not GameConfig.chase_lead, "5 is the hunting side")
	GameConfig.set_mode_index(6)
	check(GameConfig.chase and GameConfig.chase_lead and GameConfig.mode_index() == 6 and MenuScript.mode_label(1, false, true, true) != MenuScript.mode_label(1, false, true, false), "6 = lead battle, named on the button")
	check(MenuScript.mode_label(1, false, true) != MenuScript.mode_label(1, false, false) and Loc.ZH.has("MODE:  CHASE"), "the mode button names the chase")
	GameConfig.set_mode_index(4)
	check(GameConfig.traffic and GameConfig.versus == 0 and GameConfig.mode_key("TRK-01-REV") == "TRK-01-REV-TRF", "traffic runs keep their own records")
	check(MenuScript.mode_label(0, true) != MenuScript.mode_label(0, false), "the mode button names it")
	GameConfig.set_mode_index(0)


func test_lanes_fit_the_road_and_leave_the_centre_line_open() -> void:
	var widest := 0.0
	for def: Dictionary in CarCatalog.all():
		widest = maxf(widest, CarCatalog.make_spec(def).width)
	check(Traffic.LANE + widest * 0.5 < TrackBuilder.COLLISION_HALF_WIDTH - 0.3, "a car in its lane is clear of the rail")
	check(Traffic.LANE > widest + 0.3, "a player on the centre line clears a car in its lane (touch width %.2f m)" % (widest + 0.3))
	check(Traffic.HOG_LAT < widest * 0.5, "a centre-line hog really does block the centre line")
