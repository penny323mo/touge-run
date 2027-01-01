extends TestCase


func test_kwong_pan_tin_is_an_along_road_target_not_a_fraction_of_the_clock() -> void:
	var guide := CourseGuide.for_course("TRK-17", 11384.38, false)
	guide.seek(22.0, 11344.38)
	check(guide.current == Loc.t("Tsuen Wan"), "on the Tsuen Wan grid")
	check(guide.upcoming == Loc.t("Kwong Pan Tin"), "the next village")
	check(guide.metres == 910 and guide.target_m == 927.0, "905 m rounded up to a ten")
	guide.seek(926.5, 11344.38)
	check(guide.metres == 10 and guide.target_m == 927.0, "never show zero in the approach")
	guide.seek(927.0, 11344.38)
	check(guide.current == Loc.t("Kwong Pan Tin") and guide.upcoming == Loc.t("Tso Kung Tam"), "at the boundary")
	guide.seek(22.0, 11344.38)
	check(guide.current == Loc.t("Tsuen Wan") and guide.metres == 910, "restart can rewind past any number of places")
	guide.seek(11050.0, 11344.38)
	check(guide.current == Loc.t("Shek Kong") and guide.upcoming == Loc.t("Finish line"), "final approach")
	check(guide.target_m == 11344.38 and guide.metres == 300, "distance to actual flag, not end of run-out")
	check(CourseGuide.for_course("TRK-01", 6000.0, false) == null, "no invented localities on other courses")


func test_both_driving_directions_name_the_actual_street() -> void:
	var saved := Loc.lang
	Loc.lang = "zh"
	var east := CourseGuide.for_course("TRK-16", 2678.94, false)
	var west := CourseGuide.for_course("TRK-16", 2678.94, true)
	east.seek(242.0, 2700.94)
	west.seek(2436.94, 2700.94)
	check(east.current == "梳士巴利下通道" and west.current == east.current, "the same physical tunnel in both directions")
	check(east.upcoming == "尖東海旁" and east.metres == 120, "east towards the waterfront")
	check(west.upcoming == "梳士巴利道" and west.metres == 20, "west towards Salisbury Road")
	west.seek(22.0, 2700.94)
	check(west.current == "彌敦道" and west.upcoming == "加拿分道", "reverse TST start")
	var uphill := CourseGuide.for_course("TRK-17", 11384.38, true)
	uphill.seek(4844.16, 11344.38)
	check(uphill.current == "荃錦山坳" and uphill.upcoming == "大帽山道口", "reverse from the summit")
	Loc.lang = "en"
	var guia := CourseGuide.for_course("TRK-15", 6097.01, false)
	guia.seek(1850.0, 6119.01)
	check(guia.current == "Lisboa Bend" and guia.upcoming == "S. Francisco Hill", "Lisboa apex")
	guia.seek(4595.0, 6119.01)
	check(guia.current == "Melco Hairpin" and guia.upcoming == "Fisherman's St", "Melco apex")
	guia.seek(6080.0, 6119.01)
	check(guia.current == "Pit Straight" and guia.metres == 40, "the pit straight goes to the timing line")
	guia.seek(6110.0, 6119.01)
	check(guia.current == "Grandstand" and guia.upcoming == "Finish line" and guia.metres == 10, "survey seam does not restart the count")
	var shuto := CourseGuide.for_course("TRK-18", 13846.59, true)
	shuto.seek(22.0, 13868.59)
	check(shuto.current == "Hamazakibashi JCT" and shuto.upcoming == "Shiodome", "reverse C1 start")
	Loc.lang = saved


func test_all_districts_fit_the_map_slot_in_both_languages() -> void:
	var font: FontFile = load("res://game/assets/fonts/ui_tc.ttf")
	var counts := {"TRK-15": 15, "TRK-16": 9, "TRK-17": 12, "TRK-18": 15}
	var saved := Loc.lang
	for lang: String in ["zh", "en"]:
		Loc.lang = lang
		var english := lang == "en"
		var panel := Hud.guide_rect(Vector2(1558, 720), true, 44, 0, english)
		for track: Dictionary in TrackCatalog.SPECIAL:
			var id: String = track.id
			check(int(track.get("laps", 1)) == 1, "extend the place marker before adding multi-lap special courses")
			var path := TrackCatalog.build_path(track)
			var guide := CourseGuide.for_course(id, path.length, false)
			check(guide.labels.size() == counts[id], "all named sections of " + id)
			var last := -1.0
			for section: Array in CourseGuide.ROUTES[id]:
				check(Loc.ZH.has(section[1]), "translation for " + section[1])
				check(section[0] > last and section[0] < path.length, "ordered forward metres for " + id)
				last = section[0]
			var names := guide.labels.duplicate()
			names.append(Loc.t("Finish line"))
			for label in names:
				var primary := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22 if english else 26)
				var secondary := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if english else 22)
				check(primary.x <= panel.size.x - 20 and secondary.x <= panel.size.x - 38, label + " fits on one line")
			var destination := TrackCatalog.get_def(GameConfig.next_local_track_id(id))
			var caption := Loc.t("NEXT COURSE") + "\n" + Loc.t(destination.name)
			var text_size := font.get_multiline_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
			check(text_size.x <= 186 and text_size.y <= 72, caption + " fits the results button")
	Loc.lang = saved


func test_guide_stays_clear_of_cues_on_phone_and_tablet() -> void:
	for vp: Vector2 in [Vector2(1558, 720), Vector2(1110, 720), Vector2(1024, 720), Vector2(860, 960)]:
		for inset: float in [0.0, 64.0]:
			var box := Hud.guide_rect(vp, true, inset, inset, true)
			check(not box.intersects(Rect2(inset + 22, 124, 140, 140)), "minimap remains visible")
			check(not box.intersects(Rect2(inset + 22, 14, 240, 104)), "does not cover the clock")
			check(box.end.x < vp.x * .5 and box.end.y < vp.y * .53, "left of the vanishing point and above pedals")
			for message: bool in [true, false]:
				check(not box.intersects(Hud.cue_rect(vp, true, inset, inset, message)), "corner directions have priority")


func test_desktop_guide_leaves_the_car_and_instruments_clear() -> void:
	for screen: Vector2 in [Vector2(640, 480), Vector2(560, 540), Vector2(720, 920), Vector2(1280, 720), Vector2(1920, 810)]:
		# The HUD uses the expanded canvas. A CSS pixel is not a reference unit.
		var ref := Vector2(ScreenFit.ref_size(screen.x, screen.y))
		var vp := screen / minf(screen.x / ref.x, screen.y / ref.y)
		for english: bool in [false, true]:
			var box := Hud.guide_rect(vp, false, 0., 0., english)
			check(box.end.x <= vp.x / 3., "clear of the chase car at %s" % screen)
			check(not box.intersects(Rect2(26, vp.y - 236, 200, 200)), "map stays readable")
			check(not box.intersects(Rect2(vp.x - 320, vp.y - 186, 300, 162)), "speed and gear stay readable")
			check(box.position.y > 300. and box.end.y <= vp.y, "below timing and on screen")
			check(not box.intersects(Hud.cue_rect(vp, false, 0, 0, true)), "clear of corner advice")


func test_survey_zero_and_the_finish_extension_in_both_directions() -> void:
	for track: Dictionary in TrackCatalog.SPECIAL:
		var road := TrackCatalog.build_path(track)
		var length_m: float = road.length
		var end_m: float = road.for_race(1).length - 40.0
		var forward := CourseGuide.for_course(track.id, length_m, false)
		var backward := CourseGuide.for_course(track.id, length_m, true)
		for entry: Array in CourseGuide.ROUTES[track.id]:
			for shift: float in [-0.25, 0.0, 0.25]:
				var s := float(entry[0]) + shift
				if s <= 0.0 or s >= length_m:
					continue
				forward.seek(s, end_m)
				backward.seek(length_m - s, end_m)
				check(backward.current == forward.current, "same point from both sides " + track.id)
		if end_m > length_m:
			forward.seek(0.0, end_m)
			backward.seek(0.0, end_m)
			check(forward.current == backward.current, "both directions share survey zero " + track.id)
			backward.seek(length_m + 1.0, end_m)
			check(backward.current == backward.labels[-1] and backward.upcoming == Loc.t("Finish line"), "reverse run-out")
		else:
			backward.seek(0.0, end_m)
			check(backward.current == backward.labels[-1], "point-to-point roads have no wrap")
