class_name TrialBoard
extends Control
## The two replays share one clock. Changing either lane only runs that
## car's physics once, regardless of frame rate, paint or downloaded models.

signal chosen(index: int)
const INK := Color("101928f5")
const DIM := Color("bac9dd")
const TINT := [Color("ffbc43"), Color("64e1e0")]
const LABELS := ["0-100 km/h", "HAIRPIN EXIT", "100-0 km/h", "100 m SPRINT", "BRAKE + TURN"]
const FORMATS := ["%.2f s", "%.1f km/h", "%.1f m", "%.3f s", "%.3f s"]
# Garage suggestions, based on handling and the character of each road.
const PICKS := {
	"gt": "TRK-12", "coupe": "TRK-02", "muscle": "TRK-04", "sedan": "TRK-07",
	"tofu": "TRK-05", "hyper": "TRK-09", "pod": "TRK-10", "liner": "TRK-06",
}
var cars := CarCatalog.all()
var pair := [0, 1]
var runs: Array[CarTrial] = []
var arrows: Array[Button] = []
var use: Array[Button] = []
var replay: Button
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
		var pick := _button(Loc.t("USE %s") % ("A" if side == 0 else "B"), _choose.bind(side))
		pick.add_theme_color_override("font_color", TINT[side])
		use.append(pick)
	replay = _button("", toggle)
	resized.connect(_layout)
	_layout()
	set_process(false)


func open(selected: int) -> void:
	pair[0] = selected
	if pair[0] == pair[1]:
		pair[1] = (selected + 1) % cars.size()
	restart()


func cycle(side: int, direction: int) -> void:
	var index := posmod(pair[side] + direction, cars.size())
	if index == pair[1 - side]:
		index = posmod(index + direction, cars.size())
	pair[side] = index
	restart()


func _choose(side: int) -> void:
	chosen.emit(pair[side])


func restart() -> void:
	runs.clear()
	for i: int in pair:
		if not _cache.has(i):
			_cache[i] = CarTrial.new(cars[i])
		runs.append(_cache[i])
	_clock = 0.0
	replay.text = Loc.t("PAUSE RUN")
	set_process(true)
	queue_redraw()


func _finished() -> bool:
	return _clock * CarTrial.HZ >= maxi(runs[0].trace.size(), runs[1].trace.size()) - 1


func toggle() -> void:
	if _finished():
		restart()
	else:
		set_process(not is_processing())
		replay.text = Loc.t("PAUSE RUN" if is_processing() else "RESUME")


func _process(delta: float) -> void:
	_clock += delta * 2.0
	if not visible or _finished():
		replay.text = Loc.t("REPLAY")
		set_process(false)
	queue_redraw()


func _layout() -> void:
	if replay == null:
		return
	_width = minf(1140.0, size.x - 68.0)
	_stretch = clampf((size.y - 100) / 620, 1.0, 1.8)
	_top = (size.y - 620 * _stretch) * 0.5 + 31
	var x := (size.x - _width) * 0.5
	var half := (_width - 18) * 0.5
	var third := (_width - 40) / 3
	for i in 2:
		var left := x + (half + 18) * i
		arrows[2 * i].position = Vector2(left, _top)
		arrows[2 * i + 1].position = Vector2(left + half - 80, _top)
		arrows[2 * i].size = Vector2(80, minf(116, 80 * _stretch))
		arrows[2 * i + 1].size = Vector2(80, minf(116, 80 * _stretch))
		use[i].position = Vector2(x + 2 * (third + 20) * i, _top + 535 * _stretch)
		use[i].size = Vector2(third, 82 * _stretch)
	replay.position = Vector2(x + third + 20, _top + 535 * _stretch)
	replay.size = Vector2(third, 82 * _stretch)
	for b: Button in use + [replay] + arrows:
		b.add_theme_font_size_override("font_size", mini(35, roundi(27 * _stretch)))
	queue_redraw()


func _label(label: String, x: float, y: float, w: float, fs: int, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	fs = roundi(fs * minf(1.25, _stretch))
	while fs > 12 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		fs -= 1
	draw_string(font, Vector2(x, _top + y * _stretch), label, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ink)


func _lane(side: int, x: float, w: float) -> void:
	var run := runs[side]
	var ink: Color = TINT[side]
	var nameplate := ("A" if side == 0 else "B") + "   /   " + String(cars[pair[side]].name)
	draw_rect(Rect2(x, _top, w, 198 * _stretch), INK)
	draw_rect(Rect2(x + 80, _top, w - 160, 5), ink)
	var tall := _stretch > 1.4
	_label(nameplate, x + 88, 39 if tall else 51, w - 176, 30, ink)
	var tick := mini(int(_clock * CarTrial.HZ), run.trace.size() - 1)
	var space := w if tall else w * 0.62
	var zoom := minf((space - 48) / (CarTrial.STRAIGHT + CarTrial.RADIUS), 1.65)
	var origin := Vector2(x + 24, _top + (105 if tall else 140) * _stretch - CarTrial.RADIUS * zoom)
	_draw_route(run, tick, origin, zoom, ink)
	var value := "%.2f" % (run.sprint + run.hairpin) if _finished() else "%d" % roundi(run.trace[tick].z * 3.6)
	var unit := Loc.t("TO EXIT (s)") if _finished() else "km/h"
	if tall:
		_label(value + "  " + unit, x + 8, 179, w - 16, 30, Color.WHITE)
	else:
		_label(value, x + space, 140, w - space - 10, 42, Color.WHITE)
		_label(unit, x + space, 172, w - space - 10, 20, DIM)


## The road and gates stay fixed, even when cars come to rest at different spots.
func _draw_route(run: CarTrial, tick: int, origin: Vector2, zoom: float, ink: Color) -> void:
	var start := origin + Vector2.RIGHT * CarTrial.STRAIGHT * zoom
	var radius := CarTrial.RADIUS * zoom
	var course := PackedVector2Array([origin])
	for i in 25:
		var angle := PI * i / 24
		course.append(start + Vector2(sin(angle), 1.0 - cos(angle)) * radius)
	var exit_gate := course[-1]
	course.append(exit_gate - Vector2.RIGHT * 110 * zoom)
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
	draw_rect(Rect2(-15, -9, 30, 18), Color("060c16"))
	draw_rect(Rect2(-13, -7, 26, 14), ink)
	draw_rect(Rect2(2, -5, 5, 10), INK)
	draw_rect(Rect2(-9, -5, 3, 10), INK)
	draw_set_transform(Vector2.ZERO)


static func figures(run: CarTrial) -> Array:
	return [run.acceleration, run.exit_kmh, run.braking, run.sprint, run.hairpin]


## Rank at the displayed precision. A tie must look like a tie.
static func winner(row: int, a: float, b: float) -> int:
	if FORMATS[row] % a == FORMATS[row] % b:
		return -1
	return 0 if (a > b if row == 1 else a < b) else 1


func _draw() -> void:
	if runs.is_empty():
		return
	var x := (size.x - _width) * 0.5
	var half := (_width - 18) * 0.5
	var third := _width / 3
	for side in 2:
		_lane(side, x + side * (half + 18), half)
	draw_rect(Rect2(x, _top + 202 * _stretch, _width, 320 * _stretch), INK)
	_label(Loc.t("DRY  /  FIXED STEERING  /  AUTO RUN 2×  /  UNRANKED"), x + 10, 229, _width - 20, 20, DIM)
	var a := figures(runs[0])
	var b := figures(runs[1])
	for row in LABELS.size():
		var y := 240.0 + 46.0 * row
		var best := winner(row, a[row], b[row])
		draw_rect(Rect2(x, _top + y * _stretch, _width, 1), Color("334157"))
		_label(Loc.t(LABELS[row]), x + third, y + 31, third - 2, 22, DIM)
		for side in 2:
			var left := x + side * 2 * third
			var value: String = FORMATS[row] % (a[row] if side == 0 else b[row])
			if best == side:
				draw_rect(Rect2(left, _top + y * _stretch, third, 46 * _stretch), Color(TINT[side], 0.10))
				draw_rect(Rect2(left + (third - 5 if side else 0.0), _top + y * _stretch, 5, 46 * _stretch), TINT[side])
			_label(value, left, y + 33, third, 28, TINT[side] if best == side else Color.WHITE)
	draw_rect(Rect2(x, _top + 470 * _stretch, _width, 52 * _stretch), Color("233049"))
	_label(Loc.t("BEST FIT"), x + third, 504, third, 22, DIM)
	for side in 2:
		var route := TrackCatalog.get_def(PICKS[cars[pair[side]].id])
		_label(Loc.t(route.name), x + side * 2 * third + 8, 505, third - 16, 25, TINT[side])
