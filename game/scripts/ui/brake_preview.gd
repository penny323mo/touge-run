extends Control
## Compare two brake settings on a fixed, flat GT approach. Reuse the driving
## model up to turn-in so no steering policy or wall contact biases either run.

signal applied(level: int)
const APPROACH := 90.0
const RADIUS := 35.0
const HZ := 60.0
const TRIAL := Color(1.0, 0.69, 0.12)
const CURRENT := Color(0.43, 0.86, 1.0)

var _level := 0
var _current: Dictionary
var _trial: Dictionary
var _adjust := AssistStepper.new()
var _clock := 0.0


static func simulate(level: int) -> Dictionary:
	var path := TrackPath.from_segments([["S", APPROACH, 0.0], ["R", RADIUS, 90.0, 0.0]])
	var driver := PathDriver.new(path)
	var spec := CarCatalog.make_spec(CarCatalog.get_def("gt"))
	ControlPrefs.apply_to_spec(spec, spec.duplicate())
	driver.configure_assist(spec, level)
	var state := CarState.new()
	state.v_fwd = 120.0 / 3.6
	var metres := 0.0
	var trace := PackedVector2Array()
	for i in 600:
		var plan := driver.assist_pedals(path.index_at(metres), state.v_fwd)
		var pedal := ControlPrefs.with_auto_brake(VehicleInputFrame.make(0, 1, 0), plan, level)
		trace.append(Vector2(metres, pedal.brake))
		CarDynamics.step(state, spec, pedal, 1.0 / HZ)
		metres += state.v_fwd / HZ
		if metres >= APPROACH:
			break
	return {"trace": trace, "kmh": roundi(state.v_fwd * 3.6), "level": level}


func _ready() -> void:
	name = "BrakePreview"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_current = simulate(ControlPrefs.brake_level)
	var back := Button.new()
	var apply := Button.new()
	back.text = Loc.t("BACK")
	back.pressed.connect(queue_free)
	apply.text = Loc.t("APPLY")
	apply.pressed.connect(func() -> void:
		applied.emit(_level)
		queue_free())
	_adjust.level_changed.connect(_change)
	for b: Button in [back, _adjust, apply]:
		add_child(b)
		b.focus_mode = FOCUS_NONE
		UiStyle.plate(b, b == apply)
		b.add_theme_font_size_override("font_size", 24)
		b.set_anchors_preset(Control.PRESET_CENTER)
		var x := -379.0 if b == back else (-162.0 if b == _adjust else 179.0)
		b.offset_left = x
		b.offset_top = 178
		b.offset_right = x + (324 if b == _adjust else 200)
		b.offset_bottom = 266
	_change(5 if ControlPrefs.brake_level != 5 else 10)


func _change(value: int) -> void:
	_level = value
	_adjust.show_level(Loc.t("BRAKE LEVEL"), value)
	_trial = simulate(value)
	_clock = 0.0


func _process(delta: float) -> void:
	_clock = fmod(_clock + delta, 5.2)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			queue_free()
		elif event.keycode in [KEY_RIGHT, KEY_LEFT]:
			_change(clampi(_level + (1 if event.keycode == KEY_RIGHT else -1), 0, 10))


func _label(text: String, at: Vector2, font_size: int, ink: Color) -> void:
	draw_string(ThemeDB.fallback_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.025, 0.035, 0.055, 0.96))
	var c := size * 0.5
	_label(Loc.t("BRAKE TEST"), c + Vector2(-380, -232), 42, Color.WHITE)
	_label(Loc.t("GT  /  120 km/h  /  35 m radius"), c + Vector2(-380, -184), 23, Color(0.8, 0.85, 0.92))
	_label(Loc.t("Approach simulation"), c + Vector2(-380, -145), 22, Color(0.8, 0.85, 0.92))
	_label(Loc.t("ENTRY SPEED"), c + Vector2(183, -145), 22, Color.WHITE)
	for i in 2:
		var row := _current if i == 0 else _trial
		var colour := CURRENT if i == 0 else TRIAL
		var start := c + Vector2(-183, -47 + 135 * i)
		var finish := start + Vector2(260, 0)
		var road := PackedVector2Array([start])
		for n in 17:
			var angle := n * PI / 32.0
			road.append(finish + Vector2(sin(angle), cos(angle) - 1.0) * 72)
		draw_polyline(road, Color(0.17,0.20,0.25), 37, true)
		draw_polyline(road, Color(0.45,0.5,0.6), 2, true)
		draw_line(finish - Vector2(0,21), finish + Vector2(0,21), Color.WHITE, 4)
		var trace: PackedVector2Array = row.trace
		var tick := mini(int(_clock * HZ), trace.size() - 1)
		var here := start + Vector2(260.0 * trace[tick].x / APPROACH, 0)
		draw_line(start, here, colour, 6)
		draw_circle(here, 12, colour)
		if trace[tick].y > 0:
			draw_circle(here, 7, UiStyle.ACCENT)
		_label(Loc.t("CURRENT" if i == 0 else "TRIAL") + "  %d/10" % row.level, start + Vector2(-197,8), 23, colour)
		_label("%d km/h" % row.kmh, finish + Vector2(106,10), 32, colour)
