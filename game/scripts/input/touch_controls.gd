class_name TouchControls
extends Control
## Landscape mobile driving controls (Master Plan §8.3–8.5). Drawn procedurally (no assets).
## Left half: floating analog steering stick (appears where the thumb lands, MOBA-style).
## Right side: GAS / BRAKE / DRIFT. Top right: RESET / pause.
## Real multi-touch: every InputEventScreenTouch/Drag carries a finger index; TouchState tracks each.
## Mouse events (incl. touch->mouse emulation) are ignored here so a finger never counts twice.

const Ctl := TouchState.Ctl
const HYSTERESIS := 36.0   ## px a finger may stray outside its button before releasing it
const STICK_DEADZONE := 0.07
const STICK_CURVE := 1.35  ## > 1 = finer control near the centre

var touch: TouchState
var safe_insets: Rect2 = Rect2()  ## position = (left, top), size = (right, bottom) in canvas px
var _rects: Dictionary = {}       ## Ctl -> Rect2 (buttons)
var _stick_zone: Rect2 = Rect2()  ## where a touch starts the floating stick
var _stick_radius: float = 96.0
var _stick_home: Vector2 = Vector2.ZERO   ## where the idle hint is drawn
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_knob: Vector2 = Vector2.ZERO
var _stick_finger: int = -1
var _font: Font

## Emitted the first time a touch arrives on a device that did not report a touchscreen.
signal touch_detected


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	visible = DisplayServer.is_touchscreen_available()   # keyboard-only desktops get a clean screen
	get_viewport().size_changed.connect(_layout)
	_layout()


func set_safe_insets(left: float, top: float, right: float, bottom: float) -> void:
	safe_insets = Rect2(left, top, right, bottom)
	_layout()


func _layout() -> void:
	var vp := get_viewport_rect().size
	var l := safe_insets.position.x + 24.0
	var t := safe_insets.position.y + 16.0
	var r := vp.x - safe_insets.size.x - 24.0
	var b := vp.y - safe_insets.size.y - 20.0
	var big := clampf(vp.y * 0.24, 120.0, 200.0)
	var gap := big * 0.14
	_rects = {
		Ctl.GAS: Rect2(r - big, b - big * 1.35, big, big * 1.35),
		Ctl.BRAKE: Rect2(r - big * 2.0 - gap, b - big * 0.85, big, big * 0.85),
		Ctl.DRIFT: Rect2(r - big * 2.0 - gap, b - big * 1.75 - gap, big, big * 0.8),
		Ctl.PAUSE: Rect2(r - 120.0, t, 120.0, 84.0),
		Ctl.RESET: Rect2(r - 260.0, t, 120.0, 84.0),
	}
	_stick_radius = clampf(vp.y * 0.135, 78.0, 120.0)
	# Whole left 46% of the screen below the top HUD strip starts the stick.
	_stick_zone = Rect2(0.0, vp.y * 0.24, vp.x * 0.46, vp.y * 0.76)
	_stick_home = Vector2(l + _stick_radius * 1.55, b - _stick_radius * 1.35)
	queue_redraw()


func hit_test(p: Vector2) -> int:
	for c: int in _rects:
		if (_rects[c] as Rect2).has_point(p):
			return c
	if _stick_zone.has_point(p):
		return Ctl.STICK
	return Ctl.NONE


func _hit_with_hysteresis(index: int, p: Vector2) -> int:
	for c: int in _rects:
		if (_rects[c] as Rect2).has_point(p):
			return c
	# Still close to the button THIS finger was holding? keep it (never another finger's button).
	var held := touch.ctl_of(index)
	if _rects.has(held) and (_rects[held] as Rect2).grow(HYSTERESIS).has_point(p):
		return held
	return Ctl.NONE


## -1..+1 from the knob offset: dead zone in the centre, then a soft curve up to full lock at the rim.
func stick_value_for(offset_x: float) -> float:
	var v := clampf(offset_x / _stick_radius, -1.0, 1.0)
	var mag := absf(v)
	if mag < STICK_DEADZONE:
		return 0.0
	return signf(v) * pow((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), STICK_CURVE)


func _move_stick(index: int, p: Vector2) -> void:
	var off := p - _stick_origin
	# Floating base: if the thumb travels past the rim, the base is dragged along so the player
	# never has to re-centre (and a small reverse movement immediately steers back).
	if off.length() > _stick_radius:
		_stick_origin = p - off.normalized() * _stick_radius
		off = p - _stick_origin
	_stick_knob = _stick_origin + off
	touch.set_stick(index, stick_value_for(off.x))


func _input(event: InputEvent) -> void:
	if touch == null:
		return
	if not visible and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		visible = true            # first real touch reveals the on-screen controls
		touch_detected.emit()
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			var c := hit_test(e.position)
			if c == Ctl.STICK and _stick_finger != -1:
				c = Ctl.NONE      # one stick at a time; a second thumb in the zone does nothing
			touch.touch_down(e.index, c)
			if c == Ctl.STICK:
				_stick_finger = e.index
				_stick_origin = e.position
				_stick_knob = e.position
				touch.set_stick(e.index, 0.0)
			if c != Ctl.NONE:
				get_viewport().set_input_as_handled()
		else:
			if e.index == _stick_finger:
				_stick_finger = -1
			touch.touch_up(e.index)  # also covers canceled touches
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stick_finger:
			_move_stick(d.index, d.position)
		else:
			touch.touch_move(d.index, _hit_with_hysteresis(d.index, d.position))
		queue_redraw()


func _process(_delta: float) -> void:
	# Focus loss / pause clears TouchState behind our back: drop the stick visual too.
	if _stick_finger != -1 and touch != null and touch.ctl_of(_stick_finger) != Ctl.STICK:
		_stick_finger = -1
		queue_redraw()


func _draw() -> void:
	if touch == null:
		return
	var labels := {Ctl.GAS: "GAS", Ctl.BRAKE: "BRAKE", Ctl.DRIFT: "DRIFT", Ctl.PAUSE: "II", Ctl.RESET: "RESET"}
	for c: int in _rects:
		var rect: Rect2 = _rects[c]
		var down := touch.is_down(c)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.34) if down else Color(0, 0, 0, 0.2)
		sb.set_corner_radius_all(int(minf(rect.size.x, rect.size.y) * 0.22))
		sb.set_border_width_all(3)
		sb.border_color = Color(1, 1, 1, 0.8 if down else 0.42)
		draw_style_box(sb, rect)
		var text: String = labels[c]
		var fs := 26
		var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		draw_string(_font, rect.get_center() + Vector2(-sz.x * 0.5, sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1, 1, 1, 0.9))
	_draw_stick()


func _draw_stick() -> void:
	var active := _stick_finger != -1
	var origin := _stick_origin if active else _stick_home
	var knob := _stick_knob if active else _stick_home
	var a := 1.0 if active else 0.45
	draw_circle(origin, _stick_radius, Color(0, 0, 0, 0.22 * a))
	draw_arc(origin, _stick_radius, 0.0, TAU, 48, Color(1, 1, 1, 0.55 * a), 3.0, true)
	# left / right chevrons on the rim
	for dir: float in [-1.0, 1.0]:
		var c := origin + Vector2(dir * _stick_radius * 0.72, 0)
		var s := _stick_radius * 0.14
		draw_colored_polygon(PackedVector2Array([c + Vector2(dir * s, 0), c + Vector2(-dir * s * 0.6, -s), c + Vector2(-dir * s * 0.6, s)]), Color(1, 1, 1, 0.6 * a))
	draw_circle(knob, _stick_radius * 0.42, Color(1, 1, 1, 0.5 if active else 0.22))
	draw_arc(knob, _stick_radius * 0.42, 0.0, TAU, 32, Color(1, 1, 1, 0.9 * a), 3.0, true)
