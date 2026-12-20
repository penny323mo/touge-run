class_name SeriesBoard
extends Control
## Three route cards drawn from the same centrelines used by the races.

signal start_requested(group: int, car_id: String)
const GOLD := Color("ffbc43")
const MUTED := Color("acbdd1")
var group := 0
var week := -1
var _lineup: Dictionary
var _badge_count := 0
var _upcoming := 0
var car_index := 0
var cars := CarCatalog.all()
var tabs: Array[Button] = []
var previous_car: Button
var next_car: Button
var start: Button
var routes: Array[PackedVector2Array] = []
var times: Array = []
var _width := 0.0
var _top := 0.0


func _button(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = label
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 29)
	b.pressed.connect(action)
	add_child(b)
	return b


func _ready() -> void:
	for i in MountainSeries.SETS.size():
		tabs.append(_button("", select.bind(i)))
	previous_car = _button("<", cycle.bind(-1))
	next_car = _button(">", cycle.bind(1))
	UiStyle.plate(previous_car)
	UiStyle.plate(next_car)
	start = _button("", launch)
	UiStyle.plate(start, true)
	resized.connect(_layout)
	_layout()


func open() -> void:
	# Freeze what was advertised, even if Monday arrives during selection.
	week = MountainSeries.week_number()
	var which := MountainSeries.returning
	MountainSeries.returning = -1
	if which < 0:
		match SaveService.last_series("last", ""):
			"cup": which = 1
			"licence": which = 0
			_: which = MountainSeries.WEEKLY
	select(which)


func select(which: int) -> void:
	group = which
	times = MountainSeries.progress(group, week)
	_lineup = MountainSeries.lineup(group, week)
	_badge_count = SaveService.weekly_badges()
	var choice := SaveService.last_series(_lineup.id + "_car", GameConfig.car_id)
	car_index = 0
	for i in cars.size():
		if cars[i].id == choice:
			car_index = i
	for i in tabs.size():
		var n := MountainSeries.progress(i, week).size()
		tabs[i].text = Loc.t(MountainSeries.SETS[i].name) + "    %d/3" % n
		UiStyle.plate(tabs[i], i == group)
	routes.clear()
	for rule: Dictionary in _lineup.rounds:
		var path := TrackCatalog.build_path(TrackCatalog.get_def(rule.track), rule.reverse)
		var line := PackedVector2Array()
		for i in range(0, path.count(), 4):
			var pt := path.positions[i]
			line.append(Vector2(pt.x, pt.z))
		routes.append(line)
	_upcoming = MountainSeries.resume_index(group, week)
	start.text = Loc.t("RACE AGAIN") if times.size() == MountainSeries.ROUNDS and _upcoming == 0 else Loc.t("START ROUND %d") % (_upcoming + 1)
	queue_redraw()


func cycle(direction: int) -> void:
	car_index = posmod(car_index + direction, cars.size())
	queue_redraw()


func launch() -> void:
	start_requested.emit(group, cars[car_index].id)


func _layout() -> void:
	if start == null:
		return
	_width = minf(size.x - 84.0, 1140.0)
	_top = maxf(83.0, (size.y - 526.0) * 0.5 + 28.0)
	var x := (size.x - _width) * 0.5
	var tab_width := (_width - 40.0) / 3.0
	for i in tabs.size():
		var col := (i + 1) % tabs.size()
		tabs[i].position = Vector2(x + col * (tab_width + 20.0), _top)
		tabs[i].size = Vector2(tab_width, 76)
		tabs[i].add_theme_font_size_override("font_size", clampi(int(tab_width / 13.8), 16, 26))
	var y := _top + 449.0
	previous_car.position = Vector2(x, y)
	next_car.position = Vector2(x + _width * 0.56 - 80, y)
	previous_car.size = Vector2(80, 82)
	next_car.size = previous_car.size
	start.position = Vector2(x + _width * 0.56 + 24, y)
	start.size = Vector2(_width * 0.44 - 24, 82)
	queue_redraw()


func _line(label: String, pos: Vector2, width: float, font_size: int, col: Color) -> void:
	var font := ThemeDB.fallback_font
	while font_size > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, col)


func _route(line: PackedVector2Array, rect: Rect2, tint: Color) -> void:
	var bounds := Rect2(line[0], Vector2.ZERO)
	for p in line:
		bounds = bounds.expand(p)
	var zoom := minf(rect.size.x / maxf(1, bounds.size.x), rect.size.y / maxf(1, bounds.size.y))
	var projected := PackedVector2Array()
	for p in line:
		projected.append(rect.get_center() + (p - bounds.get_center()) * zoom)
	draw_polyline(projected, Color("040914"), 10.0, true)
	draw_polyline(projected, tint, 4.0, true)
	draw_circle(projected[0], 6, Color("ff5142"), true, -1, true)
	draw_circle(projected[-1], 6, Color.WHITE, true, -1, true)


func _draw() -> void:
	if routes.is_empty():
		return
	var left := (size.x - _width) * 0.5
	var w := (_width - 28.0) / 3.0
	var data := _lineup
	var complete := times.size() == MountainSeries.ROUNDS
	for i in MountainSeries.ROUNDS:
		var rule: Dictionary = data.rounds[i]
		var done := i < times.size()
		var active := i == _upcoming
		var ink := GOLD if active else (Color("67e2be") if done else MUTED)
		var at := Vector2(left + (w + 14) * i, _top + 94)
		draw_rect(Rect2(at, Vector2(w, 278)), Color("1c2737f5") if active else Color("0c1321ea"))
		draw_rect(Rect2(at, Vector2(w, 5)), ink if active or done else Color("43526a"))
		var heading := "%02d   /   %s" % [i + 1, Loc.t("REVERSE" if rule.reverse else "FORWARD")]
		if group == MountainSeries.WEEKLY:
			heading += "   /   " + Loc.t(String(rule.time).to_upper())
		_line(heading, at + Vector2(8, 35), w - 16, 20, ink)
		draw_rect(Rect2(at + Vector2(12, 45), Vector2(w - 24, 112)), Color("091323cd"))
		for tick in range(1, 6):
			var across := at + Vector2(12 + (w - 24) * tick / 6.0, 45)
			draw_line(across, across + Vector2(0, 112), Color("1a2e43"), 1.5)
		for tick in range(1, 3):
			var across := at + Vector2(12, 45 + 112.0 * tick / 3.0)
			draw_line(across, across + Vector2(w - 24, 0), Color("1a2e43"), 1.5)
		_route(routes[i], Rect2(at + Vector2(25, 57), Vector2(w - 50, 88)), ink)
		_line(Loc.t(TrackCatalog.get_def(rule.track).name), at + Vector2(12, 189), w - 24, 27, Color.WHITE)
		_line(MountainSeries.description(rule), at + Vector2(9, 223), w - 18, 22, MUTED)
		var status := SaveService.format_ms(times[i]) if done else Loc.t("UP NEXT" if active else "LOCKED")
		_line(status, at + Vector2(10, 260), w - 20, 22, ink)
	var badge := Loc.t("BADGE" if complete else "WIN ALL 3") + "   /   " + Loc.t(data.badge)
	if group == MountainSeries.WEEKLY:
		badge = (Loc.t("WEEK OF %s") % data.monday) + "     /     " + badge + "     /     " + (Loc.t("BADGES  %d") % _badge_count)
	var width := minf(_width - 90, ThemeDB.fallback_font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 10)
	var center := Vector2((size.x - width) * 0.5 - 15, _top + 409)
	var color := GOLD if complete else MUTED
	if complete:
		SeriesEmblem.draw(self, center, group, 26.0)
	else:
		var shield := PackedVector2Array()
		for v: Vector2 in [Vector2(-15,-14), Vector2(15,-14), Vector2(13,6), Vector2(0,17), Vector2(-13,6), Vector2(-15,-14)]:
			shield.append(center + v)
		draw_polyline(shield, color, 3.0, true)
	_line(badge, center + Vector2(28, 8), width, 24, color)
	var panel := Rect2(previous_car.position + Vector2(80, 0), Vector2(_width * 0.56 - 160, 82))
	draw_rect(panel, Color("0c1321ee"))
	_line(cars[car_index].name, panel.position + Vector2(10, 51), panel.size.x - 20, 28, Color.WHITE)
