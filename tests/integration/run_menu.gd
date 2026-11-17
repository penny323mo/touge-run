extends SceneTree
## T2 front end: title -> main -> mode -> car -> course, one page at a time, BACK steps back,
## settings toggles are saved, the rally skips the course page.
## godot --headless --path . --script tests/integration/run_menu.gd

const MenuScript := preload("res://game/scripts/ui/menu.gd")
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
	menu.call("advance")
	_check(int(menu.get("page")) == P.MAIN and _vis(mains) == 2 and _vis(tracks) + _vis(cars) + _vis(modes) + _vis(sets) == 0, "main menu: START GAME and SETTINGS only")
	# settings
	(mains[1] as Button).pressed.emit()
	_check(int(menu.get("page")) == P.SETTINGS and _vis(sets) == sets.size() and sets.size() == 12 and _vis(mains) == 0, "settings page (%d options)" % sets.size())
	for b: Button in sets:
		var r := Rect2(b.position, b.size)
		_check(r.position.x >= 0.0 and r.end.x <= menu.size.x + 0.5 and r.end.y <= menu.size.y + 0.5 and b.text != "", "setting '%s' is on screen" % b.text)
		match String(b.get_meta("key", "")):
			"music", "quality", "easy", "tilt":
				b.pressed.emit()
	_check(not SaveService.option("music", true) and SaveService.option("quality_low", false) and ControlPrefs.easy() and ControlPrefs.tilt and SaveService.option("auto_brake", false), "settings toggles are applied and saved")
	back.pressed.emit()
	_check(int(menu.get("page")) == P.MAIN, "BACK from settings -> main menu")
	# mode
	(mains[0] as Button).pressed.emit()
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
	_check(_vis(cars) == cars.size() and _vis(tracks) == 0 and start.visible and start.text == Loc.t("NEXT"), "car page: car list + NEXT, no course list")
	(cars[1] as Button).pressed.emit()
	menu.call("advance")
	_check(int(menu.get("page")) == P.COURSE and _vis(tracks) == tracks.size() and _vis(cars) == 0 and start.text == Loc.t("START"), "course page: course list + START")
	_check(GameConfig.car_id == String(CarCatalog.all()[1]["id"]), "the chosen car is kept")
	menu.call("go_back")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.MODE, "BACK twice from the course page -> mode page")
	(modes[5] as Button).pressed.emit()
	_check(GameConfig.rally and start.text == Loc.t("START"), "rally: the car page starts the run directly (no course to choose)")
	menu.call("go_back")
	menu.call("go_back")
	menu.call("go_back")
	_check(int(menu.get("page")) == P.TITLE, "BACK all the way -> title")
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
