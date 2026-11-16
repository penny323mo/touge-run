extends TestCase


func test_next_course_follows_the_catalog_and_wraps() -> void:
	var all := TrackCatalog.all()
	check(GameConfig.next_track_id(all[0]["id"]) == all[1]["id"], "first -> second")
	check(GameConfig.next_track_id(all[all.size() - 1]["id"]) == all[0]["id"], "last wraps to first")
	check(GameConfig.next_track_id("NOT-A-COURSE") == all[0]["id"], "unknown id falls back to the first course")
	var seen := {}
	var id: String = all[0]["id"]
	for i in all.size():
		seen[id] = true
		id = GameConfig.next_track_id(id)
	check(seen.size() == all.size() and id == all[0]["id"], "one full cycle visits every course once")


func test_random_course_is_never_the_current_one() -> void:
	var seen := {}
	for roll in 50:
		var i := GameConfig.random_other_index(7, 3, roll)
		check(i != 3 and i >= 0 and i < 7, "roll %d gave %d" % [roll, i])
		seen[i] = true
	check(seen.size() == 6, "every other course is reachable")
	check(GameConfig.random_other_index(1, 0, 5) == 0, "single course stays")


func test_every_car_comes_in_several_colours_and_the_choice_is_saved() -> void:
	SaveService.wipe()
	for def: Dictionary in CarCatalog.all():
		var id := String(def["id"])
		var list := CarCatalog.paints(id)
		check(list.size() >= 3 and list.size() <= 5, "%s: 3-5 colours (%d)" % [id, list.size()])
		check((list[0][1] as Color).is_equal_approx(def["paint"]), "%s: the first colour is the default" % id)
		check(CarCatalog.paint_index(id) == 0 and (CarCatalog.look(def)["paint"] as Color).is_equal_approx(def["paint"]), "%s: default until chosen; rivals keep the default" % id)
		for p: Array in list:
			check(Loc.ZH.has(String(p[0])), "%s: colour name translated (%s)" % [id, p[0]])
	CarCatalog.set_paint_index("coupe", 2)
	check(CarCatalog.paint_index("coupe") == 2 and CarCatalog.paint_index("gt") == 0, "the choice is kept per car")
	check((CarCatalog.look(CarCatalog.get_def("coupe"), 2)["paint"] as Color).is_equal_approx(CarCatalog.paints("coupe")[2][1]), "and used for the player's car")
	CarCatalog.set_paint_index("coupe", 7)
	check(CarCatalog.paint_index("coupe") == 2, "past the end wraps round")
	SaveService.wipe()
