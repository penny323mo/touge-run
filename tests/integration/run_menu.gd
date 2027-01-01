extends SceneTree
## T2 front end: title -> main -> mode -> car -> course, one page at a time, BACK steps back,
## settings toggles are saved, the rally skips the course page.
## godot --headless --path . --script tests/integration/run_menu.gd

const MenuScript := preload("res://game/scripts/ui/menu.gd")

class MenuTextProbe extends MenuScript:
	var card_text: PackedStringArray = []
	var starts: int = 0

	func _on_start() -> void:
		starts += 1

	func _draw_course_card(col_w: float) -> void:
		card_text.clear()
		super._draw_course_card(col_w)

	func _text(s: String, baseline: Vector2, fs: int, col: Color) -> void:
		card_text.append(s)
		super._text(s, baseline, fs, col)


var fails: Array = []
var notes: Array = []


func _initialize() -> void:
	_run()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fails.append(msg)


func _vis(arr: Array) -> int:
	var n := 0
	for b: Button in arr:
		n += 1 if b.visible else 0
	return n


func _run() -> void:
	SaveService.wipe()
	ControlPrefs.load_saved(true)
	GameConfig.query_applied = true
	GameConfig.menu_page = 0
	GameConfig.set_mode_index(0)
	var menu: Control = (load("res://game/scenes/menus/menu.tscn") as PackedScene).instantiate()
	menu.set_script(MenuTextProbe)
	root.add_child(menu)
	await process_frame
	await process_frame
	var P := MenuScript.Page
	var tracks: Array = menu.get("_track_buttons")
	var cars: Array = menu.get("_car_buttons")
	var modes: Array = menu.get("_mode_buttons")
	var mains: Array = menu.get("_main_buttons")
	var sets: Array = menu.get("_set_buttons")
	var start: Button = menu.get("_start")
	var back: Button = menu.get("_back")
	_check(int(menu.get("page")) == P.TITLE and _vis(tracks) + _vis(cars) + _vis(modes) + _vis(mains) + _vis(sets) == 0 and not start.visible and not back.visible, "first screen is the title: no lists, no settings, no START")
	var title_touch := InputEventScreenTouch.new()
	title_touch.pressed = true
	menu.call("_input", title_touch)
	_check(int(menu.get("page")) == P.TITLE, "title touch does not expose the daily button under a held finger")
	title_touch.pressed = false
	menu.call("_input", title_touch)
	await process_frame
	_check(int(menu.get("page")) == P.MAIN and _vis(mains) == 6 and _vis(tracks) + _vis(cars) + _vis(modes) + _vis(sets) == 0, "main menu offers quick play, sunset traffic, custom race, settings, daily rally and series")
	(mains[5] as Button).pressed.emit()
	var board: SeriesBoard = menu.get("_series")
	_check(int(menu.get("page")) == P.SERIES and board.visible and board.routes.size() == 3, "three preview routes on the challenge board")
	board.tabs[1].pressed.emit()
	board.next_car.pressed.emit()
	_check(board.group == 1 and board.car_index == 1 and board.routes.size() == 3, "choose cup and car")
	_check(GameConfig.car_id == "gt" and MountainSeries.current == null, "browsing a series keeps the custom selection")
	back.pressed.emit()
	_check(int(menu.get("page")) == P.MAIN and not board.visible, "back from series returns to the main menu")
	# settings
	(mains[3] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.SETTINGS and _vis(sets) == sets.size() and sets.size() == 18 and _vis(mains) == 0, "settings page (%d options)" % sets.size())
	var normal := sets.filter(func(b: Button) -> bool: return b.get_meta("key", "") == "balanced")
	var feedback := sets.filter(func(b: Button) -> bool: return b.get_meta("key", "") == "corner_feedback")
	_check(normal.size() == 1 and feedback.size() == 1, "separate balanced and corner response choices")
	var auto_before := ControlPrefs.auto_gas
	normal[0].pressed.emit()
	ControlPrefs.load_saved(true)
	_check(ControlPrefs.balanced() and ControlPrefs.auto_gas == auto_before, "standard pair saves 5/5 without changing gas")
	var previous := ControlPrefs.corner_feedback
	feedback[0].pressed.emit()
	ControlPrefs.load_saved(true)
	_check(ControlPrefs.corner_feedback != previous and ControlPrefs.balanced(), "exit effects independent of assistance")
	feedback[0].pressed.emit()
	var line := sets.filter(func(b: Button) -> bool: return b.get_meta("key", "") == "racing_line")
	_check(line.size() == 1, "shared racing line setting")
	if line.size() == 1:
		var on_text: String = line[0].text
		_check(line[0] == sets[1] and is_equal_approx(line[0].position.y, sets[0].position.y), "racing line is directly beside language in the first row")
		_check(on_text == "輔助線：開" and line[0].text == Loc.t("RACING LINE: ON"), "identify the global line and active state")
		var levels := Vector2i(ControlPrefs.steer_level, ControlPrefs.brake_level)
		line[0].pressed.emit()
		ControlPrefs.load_saved(true)
		_check(line[0].text == "輔助線：關" and not ControlPrefs.racing_line, "show the saved off state")
		_check(Vector2i(ControlPrefs.steer_level, ControlPrefs.brake_level) == levels, "line does not change steering or braking")
		_check(not SaveService.option("racing_line", true) and ControlPrefs.corner_cues and on_text != line[0].text, "racing line toggles independently of the speed board")
		line[0].pressed.emit()
		_check(SaveService.option("racing_line", false) and line[0].text == on_text, "restore the line from settings")
	var fade: Button = menu.get("_fade_button")
	_check(fade.visible and fade.text.contains("75%") and not fade.get_rect().intersects(back.get_rect()), "button transparency directly in settings")
	fade.pressed.emit()
	var master: TouchFadePanel = menu.get_node("TouchFadePanel")
	master.increase.pressed.emit()
	_check(not fade.visible and _vis(sets) == 0 and not back.visible and master.preview.fade == 80, "adjust over the actual menu scene")
	master.cancel.pressed.emit()
	_check(fade.visible and TouchControls.saved_fade() == 75 and _vis(sets) == sets.size(), "cancel restores settings grid")
	var preview_key := ControlPrefs.brake_level
	menu.call("_toggle_setting", "pedals")
	var editor: PedalEditor = menu.get_node("PedalEditor")
	editor.hand.pressed.emit()
	editor.cancel.pressed.emit()
	_check(not editor.visible and not SaveService.option("pedals_left", false), "cancel discards touch layout in settings")
	menu.call("_toggle_setting", "brake_test")
	var preview := menu.get_node("BrakePreview")
	_check(preview.get("_current").kmh != preview.get("_trial").kmh, "GT approach compares two different brake levels")
	preview.call("_change", 8)
	_check(ControlPrefs.brake_level == preview_key, "preview does not overwrite settings")
	preview.queue_free()
	await process_frame
	for b: Button in sets:
		var r := Rect2(b.position, b.size)
		_check(r.position.x >= 0.0 and r.end.x <= menu.size.x + 0.5 and r.end.y <= menu.size.y + 0.5 and b.text != "", "setting '%s' is on screen" % b.text)
		match String(b.get_meta("key", "")):
			"music", "quality", "easy", "tilt":
				b.pressed.emit()
	_check(not SaveService.option("music", true) and SaveService.option("quality_low", false) and ControlPrefs.easy() and ControlPrefs.tilt and SaveService.number("brake_level_10", -1) == 10, "settings toggles are applied and saved")
	for b: Button in sets:
		if b.get_meta("key", "") == "quality":
			SaveService.set_number(QualityLadder.AUTO_KEY, 4)
			b.pressed.emit()
			_check(not SaveService.option("quality_low", true) and SaveService.number(QualityLadder.AUTO_KEY, -1) == 0, "menu Auto clears a saved phone fallback")
			b.pressed.emit()
		if b is AssistStepper:
			var row := b as AssistStepper
			row.decrease.pressed.emit()
			var is_brake: bool = b.get_meta("key") == "auto_brake"
			_check((ControlPrefs.brake_level if is_brake else ControlPrefs.steer_level) == 9 and row.text.contains("9/10"), "menu decreases named assist")
			row.increase.pressed.emit()
			_check(row.increase.disabled and row.text.contains("10/10"), "menu stops at 10")
	back.pressed.emit()
	_check(int(menu.get("page")) == P.MAIN, "BACK from settings -> main menu")
	# mode
	(mains[2] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.MODE and _vis(modes) == 8 and modes.size() == MenuScript.MODE_MENU.size(), "mode page lists the 8 kinds of game (racing the computer is one entry; online battle is the 8th)")
	for i in modes.size():
		var b := modes[i] as Button
		_check(b.position.x >= 0.0 and b.position.x + b.size.x <= menu.size.x + 0.5 and b.position.y + b.size.y <= menu.size.y + 0.5, "mode %d is on screen" % i)
		var entry: Array = MenuScript._mode_entry(MenuScript.MODE_MENU[i])
		_check(Loc.ZH.has(entry[0]) and Loc.ZH.has(entry[1]), "mode %d has translated name and description" % i)
	# racing the computer: one entry, then the level
	var levels: Array = menu.get("_level_buttons")
	(modes[1] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.LEVEL and _vis(levels) == 3 and _vis(modes) == 0 and Loc.ZH.has("SELECT DIFFICULTY"), "VS CPU -> difficulty page with three levels")
	for i in levels.size():
		var lb := levels[i] as Button
		_check(lb.position.x >= 0.0 and lb.position.x + lb.size.x <= menu.size.x + 0.5 and lb.position.y + lb.size.y <= menu.size.y + 0.5 and Loc.ZH.has(MenuScript.LEVEL_NOTES[i]), "level %d is on screen and described" % i)
	(levels[2] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.CAR and GameConfig.versus == 3 and not GameConfig.chase and SaveService.number("versus", 0) == 3, "picking HARD sets it and goes to the car page")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.LEVEL, "BACK from the car page -> difficulty page (versus)")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.MODE, "BACK again -> mode page")
	(modes[3] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.CAR and GameConfig.chase and not GameConfig.chase_lead and SaveService.number("versus", 0) == 5, "picking a mode sets it and goes to the car page")
	_check(_vis(cars) == CarCatalog.classics().size() and cars[0].visible and _vis(tracks) == 0 and start.visible and start.text == Loc.t("NEXT"), "car page: car list + NEXT, no course list")
	_check_inspector(menu, P)
	_check_trials(menu, P, back)
	(cars[1] as Button).pressed.emit()
	await _check_paint_fault(menu)
	menu.call("advance")
	_check(int(menu.get("page")) == P.COURSE and _vis(tracks) == tracks.size() and _vis(cars) == 0 and start.text == Loc.t("START"), "course page: course list + START")
	var cells := tracks.duplicate()
	cells.append(menu.get("_random_button"))
	for i in cells.size():
		var cell := (cells[i] as Button).get_rect()
		_check(cell.size.y >= 56.0 and Rect2(Vector2.ZERO, menu.size).encloses(cell), "course button %d fits and keeps its touch height" % i)
		for j in range(i):
			_check(not cell.intersects((cells[j] as Button).get_rect()), "course buttons %d and %d have separate touch targets" % [j, i])
	for i in tracks.size():
		(tracks[i] as Button).pressed.emit()
		var def: Dictionary = TrackCatalog.selectable()[i]
		_check(GameConfig.track_id == def["id"] and Loc.ZH.has(def["name"]) and Loc.ZH.has(def["blurb"]), "course %s is selectable and translated" % def["id"])
	(tracks[0] as Button).pressed.emit()
	_check(GameConfig.car_id == String(CarCatalog.all()[1]["id"]), "the chosen car is kept")
	menu.call("go_back")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.MODE, "BACK twice from the course page -> mode page")
	(modes[2] as Button).pressed.emit()  # traffic
	menu.call("advance")
	var run_key := TrackCatalog.run_key(TrackCatalog.get_def(GameConfig.track_id), GameConfig.reverse)
	var pace := GameConfig.pace_ms(run_key)
	var traffic_ms := Medals.target_ms(Medals.Rank.SILVER, pace)
	SaveService.submit(run_key, GameConfig.car_id, 12345)
	SaveService.submit(GameConfig.mode_key(run_key), GameConfig.car_id, traffic_ms)
	menu.queue_redraw()
	await process_frame
	await process_frame
	var drawn: PackedStringArray = menu.get("card_text")
	_check(drawn.has(SaveService.format_ms(traffic_ms)) and not drawn.has(SaveService.format_ms(12345)), "traffic course card draws the traffic best")
	_check(drawn.has("%s %s" % [Loc.t("GOLD"), SaveService.format_ms(pace)]), "traffic course card draws the traffic gold target")
	menu.call("go_back")
	menu.call("go_back")
	(modes[5] as Button).pressed.emit()
	_check(GameConfig.rally and start.text == Loc.t("START"), "rally: the car page starts the run directly (no course to choose)")
	menu.call("go_back")
	menu.call("go_back")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.TITLE, "BACK all the way -> title")
	menu.call("advance")
	GameConfig.reverse = true
	GameConfig.long_course = true
	GameConfig.track_id = "TRK-06L"
	GameConfig.car_id = "pod"
	GameConfig.time_of_day = "night"
	GameConfig.weather = "rain"
	var saved_mode := SaveService.number("versus", 0)
	(mains[0] as Button).pressed.emit()
	_check(menu.get("starts") == 1 and GameConfig.track_id == "TRK-01" and GameConfig.car_id == "gt", "quick play starts the bundled mountain pass and CONCEPT GT")
	_check(GameConfig.mode_index() == 0 and not GameConfig.online and not GameConfig.reverse and not GameConfig.long_course and GameConfig.time_of_day == "" and GameConfig.weather == "", "quick play clears the previous race conditions")
	_check(not GameConfig.versus_restored and SaveService.number("versus", 0) == saved_mode and ControlPrefs.easy(), "quick play preserves the saved custom mode and driving assists")
	(mains[4] as Button).pressed.emit()
	var day := GameConfig.today_in_macau()
	_check(menu.get("starts") == 2 and GameConfig.rally and GameConfig.daily_date == day and GameConfig.rally_seed == int(day.replace("-", "")), "daily button starts today's fixed challenge")
	(mains[1] as Button).pressed.emit()
	_check(menu.get("starts") == 3 and GameConfig.traffic and GameConfig.time_of_day == "dusk" and GameConfig.weather.is_empty(), "sunset launches a dry traffic run")
	_check(not GameConfig.rally and GameConfig.daily_date.is_empty() and GameConfig.track_id == "TRK-01" and GameConfig.car_id == "gt", "sunset clears daily options")
	_check(not GameConfig.versus_restored and SaveService.number("versus", 0) == saved_mode, "sunset does not overwrite the saved custom mode")
	(mains[0] as Button).pressed.emit()
	_check(not GameConfig.traffic and GameConfig.time_of_day.is_empty(), "subsequent quick play clears traffic and dusk")
	menu.queue_redraw()
	await process_frame
	SaveService.wipe()
	ControlPrefs.load_saved(true)
	GameConfig.set_mode_index(0)
	GameConfig.menu_page = 0
	var ok := fails.is_empty()
	print("%s  menu_flow" % ("PASS" if ok else "FAIL"))
	for x: String in fails: print("      ✗ ", x)
	print("\nT2-MENU SUMMARY: %d PASS / 1 RUN / %d FAIL" % [1 if ok else 0, 0 if ok else 1])
	var out := OS.get_environment("TOUGE_TEST_JSON")
	if out != "":
		FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"pass": ok, "failures": fails, "notes": notes}, "  "))
	menu.queue_free()
	await process_frame
	quit(0 if ok else 1)


func _check_paint_fault(menu: MenuTextProbe) -> void:
	var selected := GameConfig.car_id
	var swatches: Array = menu.get("_paint_buttons")
	var zoom: Button = menu.get("_enlarge")
	var table: Node3D = menu.get("_turntable")
	var before := table.get_child(-1)
	var chosen := CarCatalog.paint_index(selected)
	var other := (chosen + 1) % CarCatalog.paints(selected).size()
	var old_path := SaveService.PATH
	var saved := FileAccess.get_file_as_bytes(old_path)
	for enlarged in [false, true]:
		if enlarged:
			zoom.pressed.emit()
		menu.card_text.clear()
		SaveService.PATH = old_path + "/blocked.json"
		(swatches[other] as Button).pressed.emit()
		SaveService.PATH = old_path
		await process_frame
		await process_frame
		_check(menu.card_text.has(Loc.t("NOT SAVED")), "paint write failure is drawn in both garage views")
		_check(CarCatalog.paint_index(selected) == chosen and table.get_child(-1) == before, "write failure keeps paint and actual car")
		_check(FileAccess.get_file_as_bytes(old_path) == saved, "failed paint preserves records and livery")
	menu.card_text.clear()
	(swatches[other] as Button).pressed.emit()
	await process_frame
	await process_frame
	_check(CarCatalog.paint_index(selected) == other and not menu.card_text.has(Loc.t("NOT SAVED")), "paint retry succeeds and clears the warning")
	(swatches[chosen] as Button).pressed.emit()
	menu.call("go_back")


func _check_studio_controls(menu: Control) -> void:
	var original := menu.size
	var views: Array = menu.get("_angles")
	var swatches: Array = menu.get("_paint_buttons")
	var dimensions: Array[Vector2] = [Vector2(1025, 720), Vector2(860, 1375), Vector2(860, 1376), Vector2(860, 1861)]
	for width in range(860, 1281):
		dimensions.append(Vector2(width, 720))
	var overlap := ""
	for vp: Vector2 in dimensions:
		menu.size = vp
		menu.call("_view_layout")
		menu.call("_refresh_paints")
		var last := (views.back() as Button).get_rect()
		var first := (swatches.front() as Button).get_rect()
		if last.grow(6).intersects(first.grow(6)) and overlap.is_empty():
			overlap = "at %s ORBIT %s vs paint %s" % [vp, last, first]
		for i in views.size():
			var view := (views[i] as Button).get_rect()
			if i > 0:
				_check(not (views[i-1] as Button).get_rect().intersects(view), "adjacent view buttons are disjoint")
			_check(Rect2(Vector2.ZERO, vp).encloses(view), "view inside %s" % vp)
	_check(overlap.is_empty(), "angle controls leave room for slanted paint swatches " + overlap)
	menu.size = original
	menu.call("_layout")


func _check_finish_view(menu: Control, bay: GarageStudio, model: Node3D) -> void:
	var selection := GameConfig.car_id
	var holder := model.get_child_count()
	var scene := bay._world.environment
	var preview := bay.get_viewport().get_camera_3d()
	bay.browse(true)
	bay._process(0.016)
	_check(bay.is_processing() and bay._sample_view == null, "opening the selector leaves the first frames to the player")
	bay._earliest = 0
	var drag := InputEventScreenDrag.new()
	menu.call("_input", drag)
	bay._process(0.016)
	_check(bay._next == GarageStudio.Sample.PAINT, "dragging a car defers preparation")
	bay.inspect(model)
	_check(bay._opening == model and not bay.visible and bay._stage.visible, "early inspection hands over the live road camera")
	var due := bay._earliest
	menu.call("_input", drag)
	_check(bay._earliest == due, "turning the car doesn't stall the light change")
	bay.set_active(false, model)
	_check(bay._opening == null and not bay.visible, "choosing Road cancels a pending switch even before the first room frame")
	bay.inspect(model)
	bay.browse(false)
	_check(bay._opening == null and not bay.is_processing(), "leaving the page cancels a pending switch")
	bay.browse(true)
	for i in 4:
		bay._earliest = 0
		bay._process(0.016)
	var sample := bay._sample_view
	_check(sample != null and sample.get_parent() == bay.get_viewport(), "use the existing preview light rig")
	_check(sample != null and sample.get_camera_3d() == sample.camera and preview == bay.get_viewport().get_camera_3d(), "preparing a finish keeps the player's camera")
	_check(GameConfig.car_id == selection and model.get_child_count() == holder and not bay.visible and bay._world.environment == scene, "preparation leaves the showroom, room and selected car unchanged")
	bay.browse(false)
	_check(not bay.is_processing() and bay._sample_view == null and sample != null and sample.is_queued_for_deletion(), "leaving the selector releases the offscreen target")
	# Load a real fleet car between outdoor paint and indoor glass.
	# This releases both temporary finishes before the room draws them.
	var coupe := CarCatalog.get_def("coupe")
	var parked := Node3D.new()
	CarVisualBuilder.build_visual(parked, CarCatalog.make_spec(coupe), CarCatalog.player_look(coupe))
	bay.retain_finishes("coupe", parked)
	parked.free()
	# The owner can inspect the GT while the other car is still loading.
	# A visible room alone does not mean it has drawn the fleet materials.
	bay.set_active(true, model)
	bay.browse(true)
	for kind in ["paint", "glass"]:
		bay._earliest = 0
		bay._process(0.016)
		var view := bay._sample_view
		var mat := view.tile.material_override as StandardMaterial3D if view != null else null
		var drawn := mat != null and view.camera.environment == bay._bay
		_check(drawn and (mat.clearcoat_enabled if kind == "paint" else mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA), "finish a partial room preview after loading " + kind)
	bay.set_active(false, model)
	bay.inspect(model)
	for i in 5:
		bay._earliest = 0
		bay._process(0.016)
	_check(bay._opening == null and bay.visible and bay._world.environment == bay._bay and not bay._stage.visible, "a pending room opens on the actual selected car once")
	bay.set_active(false, model)
	bay.browse(true)
	_check(not bay.is_processing() and bay._sample_view == null and bay._next == GarageStudio.Sample.DONE, "finishes are prepared once per visit, without restarting on the next page")


func _check_inspector(menu: Control, pages: Dictionary) -> void:
	var orbit: GarageOrbit = menu.get("_orbit")
	var camera: Camera3D = menu.get("_cam")
	var model: Node3D = menu.get("_turntable")
	var zoom: Button = menu.get("_enlarge")
	var start: Button = menu.get("_start")
	var buttons: Array = menu.get("_car_buttons")
	var angles: Array = menu.get("_angles")
	var bay: GarageStudio = menu.get("_bay")
	var room: Button = menu.get("_bay_button")
	var detail: Button = menu.get("_detail_button")
	var selected: int = menu.get("_car_i")
	_check_finish_view(menu, bay, model)
	var before := model.basis
	var prefs := [GameConfig.track_id, GameConfig.mode_index(), ControlPrefs.steer_level, ControlPrefs.brake_level]
	_check(not orbit.enlarged and orbit.visible and zoom.visible and not orbit.manual, "car preview starts in parked view")
	_check(not orbit.get_rect().intersects(start.get_rect()), "drag surface leaves the race action free")
	zoom.pressed.emit()
	_check(orbit.enlarged and not start.visible and _vis(buttons) == 0 and _vis(angles) == 4, "inspector replaces the car list, never the selection")
	_check(bay.visible and room.visible and not bay._stage.visible and bay._world.environment == bay._bay, "studio only replaces the preview room")
	_check(detail.visible == (CarCatalog.supports_livery(GameConfig.car_id) or GameConfig.car_id == "tofu"), "the selected model determines livery availability")
	(angles[1] as Button).pressed.emit()
	menu.call("_process", 1.0)
	_check(absf(orbit.angle - PI * 0.5) < 0.001 and not model.basis.is_equal_approx(before), "side key rotates the actual 3D model")
	_check(is_zero_approx(camera.h_offset), "full view has no list offset")
	var side := orbit.angle
	orbit._contact(4, Vector2(260, 200), true)
	orbit._contact(7, Vector2(200, 195), true)
	orbit._move(7, Vector2(170, 300))
	_check(orbit.angle == side, "second touch cannot take over")
	orbit._move(4, Vector2(335, 102))
	orbit._contact(4, Vector2(335, 102), false)
	var held := orbit.angle
	orbit._move(4, Vector2(434, 100))
	menu.call("_process", 0.5)
	_check(held != side and held == orbit.angle and orbit.elevation > GarageOrbit.HOME_ELEVATION, "manual horizontal and vertical movement stops on release")
	var elevation := orbit.elevation
	var parked := model.get_child(-1)
	var originals := bay._passes.duplicate()
	_check_studio_controls(menu)
	_check(not bay._key.shadow_enabled, "bay has its own floor contact without a sun shadow pass")
	_check(not originals.is_empty() and bay._floor.get_shader_parameter("parked") == true, "light panels and ground contact applied to actual car")
	for material: Material in originals:
		_check(material.next_pass != originals[material], "only the showroom uses studio reflections")
	room.pressed.emit()
	_check(not bay.visible and bay._stage.visible and bay._world.environment == bay._day, "open road restores original environment")
	_check(bay._passes.is_empty() and bay._key.light_energy == bay._strength.x and bay._rim.light_energy == bay._strength.y, "road lights restored")
	for material: Material in originals:
		_check(material.next_pass == originals[material], "road restores each original material")
	_check(bay._key.shadow_enabled == bay._road_shadows, "road recovers the original sun shadow")
	room.pressed.emit()
	_check(bay.visible and model.get_child(-1) == parked and held == orbit.angle and elevation == orbit.elevation, "switching lights keeps the actual car and its pose")
	orbit._contact(9, Vector2.ZERO, true)
	orbit.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	orbit._move(9, Vector2(100, 100))
	_check(held == orbit.angle, "focus loss cancels a held contact")
	menu.call("_cycle_car", 1)
	_check(menu.get("_car_i") != selected and orbit.angle == held, "next car at the same angle")
	_check(detail.visible == (CarCatalog.supports_livery(GameConfig.car_id) or GameConfig.car_id == "tofu"), "livery action follows cycling")
	menu.call("_cycle_car", -1)
	for i in buttons.size():
		menu.call("_cycle_car", 1)
		if GameConfig.car_id == "tofu":
			_check(bay._finishes.has("fleet") and detail.visible and not CarCatalog.supports_livery("tofu"), "delivery hatch uses fleet finishes without racing vinyl")
			var lamp_car := model.get_child(-1)
			_check(lamp_car.has_node("Visual/Body/Popups") and detail.text == Loc.t("LAMPS UP"), "hinged light control starts raised")
			detail.pressed.emit()
			_check(detail.text == Loc.t("LAMPS DOWN") and model.get_child(-1) == lamp_car, "fold lights without replacing the car")
			detail.pressed.emit()
			_check(detail.text == Loc.t("LAMPS UP") and model.get_child(-1) == lamp_car, "reverse during movement without replacing the car")
	_check(bay._finishes.size() == 2 and bay._finishes.has_all(["gt", "fleet"]), "one set per showroom finish family")
	var retained := bay._finishes.duplicate(true)
	for family in retained:
		_check(not retained[family].is_empty(), "finish cache has no empty placeholders")
		for mat in retained[family]:
			_check(mat is Material, "only keep material resources, not inactive cars")
	for i in buttons.size():
		menu.call("_cycle_car", 1)
	_check(retained == bay._finishes and orbit.angle == held, "another tour reuses the same bounded set at the same angle")
	menu.call("go_back")
	_check(not bay.visible and not room.visible and not detail.visible and bay._world.environment == bay._day and bay._passes.is_empty(), "close removes studio controls and lighting")
	_check(orbit.angle == held and orbit.elevation == elevation, "close keeps both inspection axes")
	zoom.pressed.emit()
	(angles[3] as Button).pressed.emit()
	menu.call("_process", 0.2)
	_check(orbit.angle != held, "automatic orbit runs only by request")
	menu.call("go_back")
	_check(int(menu.get("page")) == pages.CAR and start.visible and not orbit.enlarged and _vis(buttons) == CarCatalog.classics().size() and buttons[selected].visible, "back returns to car choice with original actions")
	zoom.pressed.emit()
	menu.call("advance")
	_check(int(menu.get("page")) == pages.CAR and not orbit.enlarged, "enter never starts a race from the enlarged view")
	menu.call("set_page", pages.MODE)
	_check(not orbit.visible and not orbit.manual and model.basis.is_equal_approx(before), "leaving car choice resets the actual turntable")
	menu.call("set_page", pages.CAR)
	_check(menu.get("_car_i") == selected and prefs == [GameConfig.track_id, GameConfig.mode_index(), ControlPrefs.steer_level, ControlPrefs.brake_level], "inspection preserves race, car and assists")


func _check_trials(menu: Control, pages: Dictionary, back: Button) -> void:
	var trial: TrialBoard = menu.get("_trial")
	var compare: Button = menu.get("_compare")
	var start: Button = menu.get("_start")
	_check(compare.visible and not compare.get_rect().intersects(start.get_rect()), "test drive beside NEXT in garage")
	SaveService.submit("TRK-01", "gt", 55555)
	SaveService.save_round("licence", 0, 77777, "gt")
	var saved := FileAccess.get_file_as_bytes(SaveService.PATH)
	var original := GameConfig.car_id
	var previous := [GameConfig.track_id, GameConfig.mode_index(), ControlPrefs.steer_level, ControlPrefs.brake_level]
	compare.pressed.emit()
	_check(int(menu.get("page")) == pages.TRIAL and trial.visible and not start.visible and not compare.visible, "test drive outside normal race flow")
	_check(trial.cars[trial.pair[0]].id == original and trial.is_processing(), "current car in lane A, running")
	trial.replay.pressed.emit()
	_check(not trial.is_processing() and trial.replay.text == Loc.t("RESUME"), "pause both lanes")
	trial.replay.pressed.emit()
	_check(trial.is_processing(), "resume both lanes")
	trial._process(15)
	_check(not trial.is_processing() and trial.replay.text == Loc.t("REPLAY"), "stay on the final comparison")
	trial.replay.pressed.emit()
	_check(trial.is_processing() and trial._clock == 0.0, "replay from start")
	var pairs := {}
	for i in trial.cars.size():
		trial.open(i)
		for j in trial.cars.size() - 1:
			trial.arrows[3].pressed.emit()
			_check(trial.pair[0] == i and trial.pair[1] != i, "B skips A")
			pairs[str(trial.pair)] = true
	_check(pairs.size() == trial.cars.size() * (trial.cars.size() - 1), "all distinct A/B pairs reachable")
	trial.arrows[0].pressed.emit()
	trial.arrows[1].pressed.emit()
	_check(trial.pair[0] == trial.cars.size() - 1 and trial.pair[1] != trial.pair[0], "lane A cycles in both directions")
	_check(FileAccess.get_file_as_bytes(SaveService.PATH) == saved and SaveService.best_ms("TRK-01", "gt") == 55555 and MountainSeries.progress(0) == [77777], "free records and series unchanged")
	back.pressed.emit()
	_check(int(menu.get("page")) == pages.CAR and not trial.visible and GameConfig.car_id == original, "return to original showroom without applying")
	compare.pressed.emit()
	trial.arrows[2].pressed.emit()
	var selected: String = trial.cars[trial.pair[1]].id
	trial.use[1].pressed.emit()
	_check(int(menu.get("page")) == pages.CAR and GameConfig.car_id == selected and not trial.visible, "apply lane B to garage")
	_check([GameConfig.track_id, GameConfig.mode_index(), ControlPrefs.steer_level, ControlPrefs.brake_level] == previous and FileAccess.get_file_as_bytes(SaveService.PATH) == saved, "choice keeps mode, course, assists and file")
	notes.append("All %d ordered car pairs, replay, back and apply checked" % pairs.size())
