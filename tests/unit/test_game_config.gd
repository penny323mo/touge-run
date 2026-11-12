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
