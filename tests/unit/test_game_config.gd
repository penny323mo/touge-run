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
