class_name TrialBoard
extends Control
## The two replays share one clock. Changing either lane only runs that
## car's physics once, regardless of frame rate, paint or downloaded models.

signal chosen(index: int)
const INK := Color("101928f5")
const DIM := Color("bac9dd")
const TINT := [Color("ffbc43"), Color("64e1e0")]
const LABELS := ["0-100 km/h", "HAIRPIN EXIT", "100-0 km/h", "100 m SPRINT", "100 m GATE TO EXIT", "400 m SPRINT", "FLAT TOP SPEED"]
const FORMATS := ["%.2f s", "%.1f km/h", "%.1f m", "%.3f s", "%.3f s", "%.3f s", "%.1f km/h"]
const COLUMNS := 4
const BUTTON_H := 90.0  # 40 px at a 320 px landscape viewport
const ROW_H := 38.0
const LANE := ["A", "B"]
const SPEED_ROWS := [1, 6]  # hairpin exit, flat top speed
# Garage suggestions, based on handling and the character of each road.
const PICKS := {
	"gt": "TRK-12", "coupe": "TRK-02", "muscle": "TRK-04", "sedan": "TRK-07",
	"tofu": "TRK-05", "hyper": "TRK-09", "pod": "TRK-10", "liner": "TRK-06",
	"sprint": "TRK-02", "roadster": "TRK-05", "apex": "TRK-15", "vector": "TRK-10",
	"kart": "TRK-05", "formula": "TRK-09", "grandprix": "TRK-15", "moto": "TRK-06",
}
var cars := CarCatalog.all()
var pair := [0, -1]
var runs: Array[CarTrial] = []
var arrows: Array[Button] = []
var use: Array[Button] = []
var names: Array[Button] = []
var choices: Array[Button] = []
var replay: Button
var _picking := -1
var _cache := {}
var _clock := 0.0
var _stretch := 1.0
var _width := 0.0
var _top := 0.0


func _button(label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.clip_text = true
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 27)
	UiStyle.plate(b)
	b.pressed.connect(action)
	add_child(b)
	return b


func _ready() -> void:
	for side in 2:
		arrows.append(_button("<", cycle.bind(side, -1)))
		arrows.append(_button(">", cycle.bind(side, 1)))
		var title := _button("", _show_picker.bind(side))
		title.draw.connect(_draw_caption.bind(title, side, true))
		title.add_theme_color_override("font_color", TINT[side])
		names.append(title)
		var pick := _button(Loc.t("USE %s") % LANE[side], _choose.bind(side))
		pick.add_theme_color_override("font_color", TINT[side])
		use.append(pick)
	replay = _button("", toggle)
	for i in cars.size():
		var choice := _button(cars[i].name, _pick_car.bind(i))
		choice.draw.connect(_draw_caption.bind(choice, i, false))
		choice.hide()
		choices.append(choice)
	resized.connect(_layout)
	_layout()
	set_process(false)
	set_physics_process(false)


func open(selected: int) -> void:
	if pair[1] == selected:
		# Applying B and returning to the test keeps both cars in view.
		pair[1] = pair[0]
	elif pair[1] < 0 or pair[0] != selected:
		pair[1] = (selected + 1) % cars.size()
		var group := CarCatalog.class_id(cars[selected].id)
		for offset in range(1, cars.size()):
			var other := (selected + offset) % cars.size()
			if CarCatalog.class_id(cars[other].id) == group:
				pair[1] = other
				break
	pair[0] = selected
	restart()


func _show_picker(side: int) -> void:
	_picking = -1 if side == _picking else side
	for b in use:
		b.visible = _picking < 0
	for i in choices.size():
		choices[i].visible = _picking >= 0
		if _picking >= 0:
			var lane := pair.find(i)
			choices[i].add_theme_color_override("font_color", TINT[lane] if lane >= 0 else Color.WHITE)
	for title in names:
		title.queue_redraw()
	replay.text = Loc.t("CANCEL") if _picking >= 0 else _replay_label()
	queue_redraw()


func _pick_car(index: int) -> void:
	if _picking < 0:
		return
	if index == pair[_picking]:
		_show_picker(-1)
		return
	if index == pair[1 - _picking]:
		pair.reverse()
	else:
		pair[_picking] = index
	restart()


func cycle(side: int, direction: int) -> void:
	var index := posmod(pair[side] + direction, cars.size())
	if index == pair[1 - side]:
		index = posmod(index + direction, cars.size())
	pair[side] = index
	restart()


func _choose(side: int) -> void:
	if _picking >= 0:
		_show_picker(side)
	else:
		chosen.emit(pair[side])


func restart() -> void:
	runs.clear()
	for i: int in pair:
		if not _cache.has(i):
			_cache[i] = CarTrial.new(cars[i])
		runs.append(_cache[i])
	_clock = 0.0
	set_process(true)
	set_physics_process(runs[0].flat_kmh == 0.0 or runs[1].flat_kmh == 0.0)
	for side in 2:
		names[side].text = "%s  /  %s" % [LANE[side], cars[pair[side]].name]
		_fit_title(names[side], 29, 52)
	_show_picker(-1)


## Separate from the replay clock: a paused animation can still finish measuring.
func _physics_process(_delta: float) -> void:
	if not visible:
		set_physics_process(false)
		return
	var done := true
	for run in runs:
		var pending := run.sprint_400 == 0.0
		if not run.advance_straight(120):
			done = false
		if pending and run.sprint_400 > 0.0:
			queue_redraw()
	if done:
		set_physics_process(false)
		queue_redraw()


func _finished() -> bool:
	return _clock * CarTrial.HZ >= maxi(runs[0].trace.size(), runs[1].trace.size()) - 1


func _replay_label() -> String:
	if _finished():
		return Loc.t("REPLAY")
	return Loc.t("PAUSE RUN" if is_processing() else "RESUME")


func toggle() -> void:
	if _picking >= 0:
		_show_picker(-1)
	elif _finished():
		restart()
	else:
		set_process(not is_processing())
		replay.text = _replay_label()


func _process(delta: float) -> void:
	if _picking >= 0 and visible:
		return
	_clock += delta * 2.0
	if not visible or _finished():
		replay.text = Loc.t("REPLAY")
		set_process(false)
	queue_redraw()


func _layout() -> void:
	if replay == null:
		return
	_width = minf(1340.0, size.x - 68.0)
	_stretch = clampf((size.y - 100) / 620, 1.0, 1.8)
	_top = (size.y - 620 * _stretch) * 0.5 + 31
	var x := (size.x - _width) * 0.5
	var half := (_width - 18) * 0.5
	var third := (_width - 40) / 3
	for b: Button in names + choices:
		for state: String in ["normal", "hover", "pressed"]:
			b.get_theme_stylebox(state).content_margin_bottom = 32 * _stretch
	for i in 2:
		var left := x + (half + 18) * i
		arrows[2 * i].position = Vector2(left, _top)
		var arrow := BUTTON_H
		arrows[2 * i + 1].position = Vector2(left + half - arrow, _top)
		arrows[2 * i].size = Vector2(arrow, BUTTON_H * _stretch)
		arrows[2 * i + 1].size = arrows[2 * i].size
		names[i].position = Vector2(left + arrow + 9, _top)
		names[i].size = Vector2(half - 2 * (arrow + 9), BUTTON_H * _stretch)
		_fit_title(names[i], 29, 52)
		use[i].position = Vector2(x + 2 * (third + 20) * i, _top + 529 * _stretch)
		use[i].size = Vector2(third, BUTTON_H * _stretch)
	replay.position = Vector2(x + third + 20, _top + 529 * _stretch)
	replay.size = Vector2(third, BUTTON_H * _stretch)
	for b: Button in use + [replay] + arrows:
		b.add_theme_font_size_override("font_size", mini(35, roundi(27 * _stretch)))
	var cell_w := (_width + 18) / COLUMNS
	var cell_h := 392.0 / ceilf(float(cars.size()) / COLUMNS)
	var title_size := 34
	for i in choices.size():
		var b := choices[i]
		b.position = Vector2(x + cell_w * (i % COLUMNS), _top + (135 + floorf(float(i) / COLUMNS) * cell_h) * _stretch)
		b.size = Vector2(cell_w - 18, (cell_h - 8) * _stretch)
		_fit_title(b, 29, 20)
		title_size = mini(title_size, b.get_theme_font_size("font_size"))
	for b in choices:
		b.add_theme_font_size_override("font_size", title_size)
	queue_redraw()


func _fit_title(b: Button, fs: int, padding: float) -> void:
	var font := ThemeDB.fallback_font
	fs = roundi(fs * minf(1.25, _stretch))
	while fs > 12 and font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > b.size.x - padding:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)


func _draw_caption(b: Button, index: int, header: bool) -> void:
	if runs.is_empty():
		return
	var i: int = pair[index] if header else index
	var side := index if header else pair.find(i)
	var group := CarCatalog.class_id(cars[i].id)
	var label := Loc.t(CarCatalog.class_label(group))
	var ink: Color = TINT[side] if side >= 0 else DIM
	if header:
		label += "   ·   %02d / %02d" % [i + 1, cars.size()]
		var tip := Vector2(b.size.x - 21, b.size.y * 0.5)
		var h := -6 if _picking == side else 6
		b.draw_colored_polygon(PackedVector2Array([tip + Vector2(-9, -h), tip + Vector2(9, -h), tip + Vector2(0, h)]), ink)
	elif side >= 0:
		label = "%s   /   %s" % [LANE[side], label]
	if side >= 0:
		b.draw_rect(Rect2(6, 0, b.size.x - 8, 4), ink)
	var fs := roundi(23 * minf(1.25, _stretch))
	var room := b.size.x - (44 if header else 12)
	var font := ThemeDB.fallback_font
	while fs > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.draw_string(font, Vector2((b.size.x - room) * 0.5, b.size.y * 0.82), label, HORIZONTAL_ALIGNMENT_CENTER, room, fs, DIM if header else ink)


func _label(label: String, x: float, y: float, w: float, fs: int, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	fs = roundi(fs * minf(1.25, _stretch))
	while fs > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	draw_string(font, Vector2(x, _top + y * _stretch), label, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ink)


func _lane(side: int, x: float, w: float) -> void:
	var run := runs[side]
	var ink: Color = TINT[side]
	draw_rect(Rect2(x, _top, w, 177 * _stretch), INK)
	var tick := mini(int(_clock * CarTrial.HZ), run.trace.size() - 1)
	var space := w * 0.62
	var zoom := minf((space - 48) / (CarTrial.STRAIGHT + CarTrial.RADIUS), 1.14 * _stretch)
	var centre := Vector2(x + space * 0.5, _top + 134 * _stretch)
	var origin := centre - Vector2((CarTrial.STRAIGHT + CarTrial.RADIUS) * 0.5, CarTrial.RADIUS) * zoom
	_draw_route(run, tick, origin, zoom, ink, CarCatalog.class_id(cars[pair[side]].id))
	var value := "%.3f" % (run.sprint + run.hairpin) if _finished() else "%d" % roundi(run.trace[tick].z * 3.6)
	var unit := Loc.t("TO EXIT (s)") if _finished() else "km/h"
	_label(value, x + space, 132, w - space - 10, 42, Color.WHITE)
	_label(unit, x + space, 161, w - space - 10, 21, DIM)


## The road and gates stay fixed, even when cars come to rest at different spots.
func _draw_route(run: CarTrial, tick: int, origin: Vector2, zoom: float, ink: Color, group: String) -> void:
	var start := origin + Vector2.RIGHT * CarTrial.STRAIGHT * zoom
	var radius := CarTrial.RADIUS * zoom
	var course := PackedVector2Array([origin])
	for i in 25:
		var angle := PI * i / 24
		course.append(start + Vector2(sin(angle), 1.0 - cos(angle)) * radius)
	var exit_gate := course[-1]
	course.append(exit_gate - Vector2.RIGHT * CarTrial.STRAIGHT * zoom)
	draw_polyline(course, Color("3f5068"), 20, true)
	draw_polyline(course, Color("8798ae"), 2, true)
	for gate: Vector2 in [origin, origin + Vector2.RIGHT * CarTrial.SPLIT * zoom, exit_gate]:
		draw_line(gate - Vector2(0, 11), gate + Vector2(0, 11), Color.WHITE, 3)
	var travelled := PackedVector2Array()
	for i in range(0, tick, 6):
		var p := run.trace[i]
		travelled.append(origin + Vector2(-p.y, p.x) * zoom)
	var sample := run.trace[tick]
	var here := origin + Vector2(-sample.y, sample.x) * zoom
	travelled.append(here)
	if tick > 0:
		draw_polyline(travelled, ink, 5, true)
	if tick > run.brake_tick and run.brake_tick >= 0:
		var brake := run.trace[run.brake_tick]
		draw_line(origin + Vector2(-brake.y, brake.x) * zoom, here, Color("ff5c51"), 6, true)
	# Heading from the recorded motion, including when paused on the bend.
	var motion := sample - run.trace[maxi(0, tick - 3)]
	draw_set_transform(here, Vector2(-motion.y, motion.x).angle() if motion.length_squared() > 0 else 0.0)
	var outline := Color("060c16")
	if group == "moto":
		draw_rect(Rect2(-15, -4, 30, 8), outline)
		draw_rect(Rect2(-10, -5, 20, 10), ink)
		draw_rect(Rect2(5, -9, 4, 18), ink)
		draw_circle(Vector2(1, 0), 4, outline)
	elif group in ["kart", "formula", "grandprix"]:
		var length := 10 if group == "kart" else 15
		draw_rect(Rect2(-length, -6, 2 * length, 12), ink)
		for axle in [-1, 1]:
			for wheel in [-1, 1]:
				draw_rect(Rect2(axle * (length - 5) - 4, wheel * 7 - 3, 8, 6), outline)
		draw_rect(Rect2(-5, -4, 7, 8), INK)
		if group != "kart":
			draw_rect(Rect2(-15, -10, 4, 20), ink)
			draw_rect(Rect2(12, -9, 3, 18), ink)
	else:
		draw_rect(Rect2(-15, -9, 30, 18), outline)
		draw_rect(Rect2(-13, -7, 26, 14), ink)
		draw_rect(Rect2(2, -5, 5, 10), INK)
		draw_rect(Rect2(-9, -5, 3, 10), INK)
	draw_set_transform(Vector2.ZERO)


static func figures(run: CarTrial) -> Array:
	return [run.acceleration, run.exit_kmh, run.braking, run.sprint, run.hairpin, run.sprint_400, run.flat_kmh]


## Rank at the displayed precision. A tie must look like a tie.
static func winner(row: int, a: float, b: float) -> int:
	if a <= 0 or b <= 0 or FORMATS[row] % a == FORMATS[row] % b:
		return -1
	return 0 if (a > b if row in SPEED_ROWS else a < b) else 1


func _draw() -> void:
	if runs.is_empty():
		return
	var x := (size.x - _width) * 0.5
	var half := (_width - 18) * 0.5
	var third := _width / 3
	if _picking >= 0:
		draw_rect(Rect2(x, _top, _width, 524 * _stretch), INK)
		_label(Loc.t("CHOOSE %s") % LANE[_picking], x, 120, _width, 26, TINT[_picking])
		return
	for side in 2:
		_lane(side, x + side * (half + 18), half)
	draw_rect(Rect2(x, _top + 180 * _stretch, _width, 342 * _stretch), INK)
	_label(Loc.t("DRY  /  FIXED STEERING  /  AUTO RUN 2×  /  UNRANKED"), x + 10, 205, _width - 20, 22, DIM)
	var a := figures(runs[0])
	var b := figures(runs[1])
	for row in LABELS.size():
		var y := 214.0 + ROW_H * row
		var best := winner(row, a[row], b[row])
		draw_rect(Rect2(x, _top + y * _stretch, _width, 1), Color("334157"))
		_label(Loc.t(LABELS[row]), x + third, y + 28, third - 10, 24, DIM)
		for side in 2:
			var left := x + side * 2 * third
			var measured: float = a[row] if side == 0 else b[row]
			var value: String = FORMATS[row] % measured if measured > 0 else "..."
			if best == side:
				draw_rect(Rect2(left, _top + y * _stretch, third, ROW_H * _stretch), Color(TINT[side], 0.10))
				draw_rect(Rect2(left + (third - 5 if side else 0.0), _top + y * _stretch, 5, ROW_H * _stretch), TINT[side])
			_label(value, left, y + 29, third, 27, TINT[side] if best == side else Color.WHITE)
	draw_rect(Rect2(x, _top + 480 * _stretch, _width, 42 * _stretch), Color("233049"))
	_label(Loc.t("BEST FIT"), x + third, 509, third, 24, DIM)
	for side in 2:
		var route: String = PICKS.get(cars[pair[side]].id, "")
		if not route.is_empty():
			_label(Loc.t(TrackCatalog.get_def(route).name), x + side * 2 * third + 8, 510, third - 16, 25, TINT[side])
