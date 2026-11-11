class_name TouchControls
extends Control
## Landscape mobile driving controls (Master Plan §8.3–8.5). Drawn procedurally (no assets).
## Real multi-touch: every InputEventScreenTouch/Drag carries a finger index; TouchState tracks each.
## Mouse events (incl. touch->mouse emulation) are ignored here so a finger never counts twice.

const Ctl := TouchState.Ctl
const HYSTERESIS := 36.0  ## px a finger may stray outside its button before releasing it

var touch: TouchState
var safe_insets: Rect2 = Rect2()  ## position = (left, top), size = (right, bottom) in canvas px
var _rects: Dictionary = {}       ## Ctl -> Rect2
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
		Ctl.LEFT: Rect2(l, b - big, big, big),
		Ctl.RIGHT: Rect2(l + big + gap, b - big, big, big),
		Ctl.GAS: Rect2(r - big, b - big * 1.35, big, big * 1.35),
		Ctl.BRAKE: Rect2(r - big * 2.0 - gap, b - big * 0.85, big, big * 0.85),
		Ctl.DRIFT: Rect2(r - big * 2.0 - gap, b - big * 1.75 - gap, big, big * 0.8),
		Ctl.PAUSE: Rect2(r - 120.0, t, 120.0, 84.0),
		Ctl.RESET: Rect2(r - 260.0, t, 120.0, 84.0),
	}
	queue_redraw()


func hit_test(p: Vector2) -> int:
	for c: int in _rects:
		if (_rects[c] as Rect2).has_point(p):
			return c
	return Ctl.NONE


func _hit_with_hysteresis(index: int, p: Vector2) -> int:
	var c := hit_test(p)
	if c != Ctl.NONE:
		return c
	# Still close to the button THIS finger was holding? keep it (never another finger's button).
	var held := touch.ctl_of(index)
	if held != Ctl.NONE and (_rects[held] as Rect2).grow(HYSTERESIS).has_point(p):
		return held
	return Ctl.NONE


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
			touch.touch_down(e.index, c)
			if c != Ctl.NONE:
				get_viewport().set_input_as_handled()
		else:
			touch.touch_up(e.index)  # also covers canceled touches
		queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		touch.touch_move(d.index, _hit_with_hysteresis(d.index, d.position))
		queue_redraw()


func _draw() -> void:
	if touch == null:
		return
	var labels := {Ctl.GAS: "GAS", Ctl.BRAKE: "BRAKE", Ctl.DRIFT: "DRIFT", Ctl.PAUSE: "II", Ctl.RESET: "RESET"}
	for c: int in _rects:
		var rect: Rect2 = _rects[c]
		var down := touch.is_down(c)
		var fill := Color(1, 1, 1, 0.34) if down else Color(0, 0, 0, 0.2)
		var sb := StyleBoxFlat.new()
		sb.bg_color = fill
		sb.set_corner_radius_all(int(minf(rect.size.x, rect.size.y) * 0.22))
		sb.set_border_width_all(3)
		sb.border_color = Color(1, 1, 1, 0.8 if down else 0.42)
		draw_style_box(sb, rect)
		var cpos := rect.get_center()
		if c == Ctl.LEFT or c == Ctl.RIGHT:
			var s := rect.size.x * 0.22
			var dir := -1.0 if c == Ctl.LEFT else 1.0
			draw_colored_polygon(PackedVector2Array([
				cpos + Vector2(dir * s, 0), cpos + Vector2(-dir * s * 0.7, -s), cpos + Vector2(-dir * s * 0.7, s)]),
				Color(1, 1, 1, 0.85))
		else:
			var text: String = labels[c]
			var fs := 26
			var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(_font, cpos + Vector2(-sz.x * 0.5, sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1, 1, 1, 0.9))
