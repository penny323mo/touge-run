extends SceneTree
## godot --headless --path . --script tests/integration/run_car_picker.gd
## Drive the real menu up to the scene-change boundary, using a scratch profile.

const Menu := preload("res://game/scripts/ui/menu.gd")
const CAR := Menu.Page.CAR
const COURSE := Menu.Page.COURSE
const TRIAL := Menu.Page.TRIAL


class Probe extends Menu:
	var starts: Array[String] = []

	func _on_start() -> void:
		starts.append(GameConfig.car_id)


var menu: Probe
var cars := CarCatalog.all()
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _tap(b: Button) -> void:
	_check(b.is_visible_in_tree() and not b.disabled, "target available: " + b.text)
	var at := b.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.pressed = down
		event.button_index = MOUSE_BUTTON_LEFT
		root.push_input(event, true)


## Go through the project's touch-to-mouse path rather than emitting pressed.
func _touch(b: Button) -> void:
	var point := root.get_screen_transform() * b.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 0
		event.pressed = down
		event.window_id = root.get_window_id()
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await process_frame


func _selected(i: int) -> void:
	var label := String(cars[i].name)
	_check(menu.page == CAR and menu._car_i == i and GameConfig.car_id == cars[i].id, "selected " + label)
	var b := menu._car_buttons[i]
	_check(b.visible and b.disabled and b.text == label, "visible highlight " + label)
	_check(menu._turntable.get_child(-1).has_node("Visual/Body"), "preview body " + label)
	var tab := 0 if CarCatalog.class_id(cars[i].id) == "classic" else 1
	_check(menu._car_tabs[tab].visible and menu._car_tabs[tab].disabled, "active tab " + label)
	for j in cars.size():
		var classic := CarCatalog.class_id(cars[j].id) == "classic"
		_check(menu._car_buttons[j].visible == (classic == (tab == 0)), "vehicle on matching tab " + str(j))
		_check(menu._car_buttons[j].disabled == (j == i), "single highlight " + str(j))


func _geometry() -> void:
	var original := menu.size
	var limits := [Vector2(860, 720), Vector2(1000, 720), Vector2(1280, 720),
		Vector2(1558, 720), Vector2(1827, 720), Vector2(860, 999),
		Vector2(860, 1000), Vector2(860, 1219), Vector2(860, 1861)]
	for vp: Vector2 in limits:
		menu.size = vp
		menu._layout()
		var bounds := Rect2(Vector2.ZERO, vp)
		var active: Array[Button] = []
		var count := 0
		for b: Button in menu._car_tabs + menu._car_buttons + menu._paint_buttons + [menu._enlarge, menu._compare, menu._start, menu._back]:
			if not b.visible:
				continue
			var r := b.get_rect()
			var note := "%s at %s" % [b.text, vp]
			_check(bounds.encloses(r), "inside " + note)
			if b in menu._car_buttons or b in menu._car_tabs:
				count += 1
				_check(r.size.y >= 80 and r.size.x >= 180, "tap area " + note)
				_check(not r.intersects(menu._orbit.get_rect()), "outside drag surface " + note)
			for other in active:
				_check(not r.intersects(other.get_rect()), "overlap " + note + " / " + other.text)
			var font := b.get_theme_font("font")
			var fs := b.get_theme_font_size("font_size")
			var width := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			_check(width <= r.size.x - 12, "full name " + note)
			active.append(b)
		_check(count == 10, "eight cars and two tabs at %s" % vp)
	menu.size = original
	menu._layout()


func _run() -> void:
	SaveService.PATH = "user://car-picker-%d.json" % OS.get_process_id()
	SaveService.set_options({"music": false, "paint_gt": 3, "steer_lv": 1, "auto_brake": true})
	SaveService.submit("TRK-01", "gt", 55555)
	SaveService.save_round("licence", 0, 77777, "gt")
	var saved := FileAccess.get_file_as_bytes(SaveService.PATH)
	GameConfig.query_applied = true
	GameConfig.car_id = "moto"
	GameConfig.menu_page = CAR
	GameConfig.set_mode_index(0)
	menu = Probe.new()
	root.add_child(menu)
	await process_frame
	await process_frame
	_check(cars.size() == 16 and menu._car_buttons.size() == 16, "all sixteen models")
	_selected(15)
	_geometry()
	_tap(menu._car_tabs[0])
	_selected(0)
	_geometry()
	for i in cars.size():
		if i == 8:
			_tap(menu._car_tabs[1])
		if i != menu._car_i:
			_tap(menu._car_buttons[i])
		_selected(i)
		_tap(menu._start)
		_check(menu.page == COURSE and not menu._car_tabs[0].visible and not menu._car_tabs[1].visible, "advance to course %d" % i)
		_key(KEY_ENTER)
		_check(menu.starts.size() == i + 1 and menu.starts.back() == cars[i].id, "race entry %d" % i)
		_key(KEY_ESCAPE)
		_selected(i)
		await process_frame
	for tab in [1, 0]:
		if tab == 0:
			await _touch(menu._car_tabs[0])
		for slot in [1, 2, 3, 4, 5, 6, 0, 7]:
			var i: int = tab * 8 + slot
			await _touch(menu._car_buttons[i])
			_selected(i)
	_selected(7)
	_tap(menu._car_tabs[1])
	_selected(15)
	_key(KEY_RIGHT)
	_selected(0)
	_key(KEY_LEFT)
	_selected(15)
	for i in [0, 8, 9, 11, 12, 13, 14, 15]:
		_key(KEY_E)
		_selected(i)
	_key(KEY_Q)
	_selected(14)
	_key(KEY_V)
	_check(menu._orbit.enlarged and not menu._car_tabs[1].visible, "inspect hides tabs")
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_ESCAPE)
	_selected(0)
	_tap(menu._compare)
	_check(menu.page == TRIAL and menu._trial.pair[0] == 0, "test drive opens on selected car")
	_tap(menu._trial.names[1])
	_tap(menu._trial.choices[12])
	_tap(menu._trial.use[1])
	_selected(12)
	_key(KEY_T)
	_key(KEY_DOWN)
	_key(KEY_ESCAPE)
	_selected(12)
	_key(KEY_T)
	_tap(menu._trial.names[0])
	_tap(menu._trial.choices[4])
	_key(KEY_A)
	_selected(4)
	_check(FileAccess.get_file_as_bytes(SaveService.PATH) == saved, "browsing preserves old profile byte-for-byte")
	_check(ControlPrefs.steer_level == 5 and ControlPrefs.brake_level == 10, "legacy assists retained")
	GameConfig.set_mode_index(Rival.LEVELS.size() + 5)
	menu.set_page(CAR)
	for i in cars.size():
		menu._select_car(i)
		var drift := CarCatalog.make_spec(cars[i]).can_drift
		_check(menu._start.disabled == (not drift), "drift eligibility %d" % i)
		_key(KEY_ENTER)
		_check(menu.page == (COURSE if drift else CAR), "drift keyboard gate %d" % i)
		if drift:
			_key(KEY_ESCAPE)
		await process_frame
	GameConfig.set_mode_index(0)
	menu.set_page(CAR)
	_tap(menu._paint_buttons[1])
	_check(CarCatalog.paint_index("moto") == 1 and CarCatalog.paint_index("gt") == 3, "paint per vehicle")
	_check(SaveService.best_ms("TRK-01", "gt") == 55555 and MountainSeries.progress(0) == [77777], "old records after paint")
	menu.queue_free()
	await process_frame
	DirAccess.remove_absolute(SaveService.PATH)
	print("CAR PICKER  %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("FAIL ", failure)
	quit(int(not failures.is_empty()))
