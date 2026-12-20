class_name PedalEditor
extends Control
## A private TouchState keeps test presses out of the live race. Only Apply commits a draft.

signal applied

var preview := TouchControls.new()
var hand := Button.new()
var test := Button.new()
var defaults := Button.new()
var cancel := Button.new()
var apply := Button.new()
var scale_row := AssistStepper.new()
var opacity_row := AssistStepper.new()
var _caption := Label.new()
var _web: WebBridge
var _selected := 0
var _testing := false
var _drag := -1
var _offset := Vector2.ZERO
var _header := 0.0


func open_on(parent: Control, bridge: WebBridge) -> void:
	_web = bridge
	parent.add_child(self)


func _ready() -> void:
	name = "PedalEditor"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	preview.preview = true
	preview.touch = TouchState.new()
	add_child(preview)
	preview.set_process_input(false)
	for b: Button in [hand, test, defaults, cancel, apply, scale_row, opacity_row]:
		add_child(b)
		b.focus_mode = FOCUS_NONE
		UiStyle.plate(b, b == apply)
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_caption)
	defaults.text = Loc.t("DEFAULTS")
	cancel.text = Loc.t("CANCEL")
	apply.text = Loc.t("APPLY")
	hand.pressed.connect(func() -> void:
		preview.pedals.left = not preview.pedals.left
		_refresh())
	defaults.pressed.connect(func() -> void:
		preview.pedals = PedalLayout.new()
		_selected = 0
		_refresh())
	test.pressed.connect(func() -> void:
		_testing = not _testing
		_refresh())
	scale_row.level_changed.connect(func(level: int) -> void:
		preview.pedals.sizes[_selected] = level
		_refresh())
	opacity_row.level_changed.connect(func(level: int) -> void:
		preview.pedals.alphas[_selected] = level
		_refresh())
	cancel.pressed.connect(discard)
	apply.pressed.connect(_save)
	_web.interrupted.connect(_clear)
	_web.layout_changed.connect(_resize)
	resized.connect(_resize)
	_resize()


func discard() -> void:
	_clear()
	hide()
	queue_free()


func _save() -> void:
	if not preview.pedals.save():
		apply.text = Loc.t("RETRY SAVE")
		return
	applied.emit()
	discard()


func _clear(_reason := "") -> void:
	_drag = -1
	preview.clear_input()
	if _testing:
		_test_status()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		_clear()


func _resize() -> void:
	var css := _web.safe_area_css()
	var k := size.x / maxf(float(css.get("innerWidth", size.x)), 1.0)
	preview.set_safe_insets(float(css.get("left", 0)) * k, float(css.get("top", 0)) * k,
		float(css.get("right", 0)) * k, float(css.get("bottom", 0)) * k)
	var safe := preview.safe_insets
	var width := minf(1300, size.x - safe.position.x - safe.size.x - 56.0)
	var x := safe.position.x + (size.x - safe.position.x - safe.size.x - width) * 0.5
	var y := safe.position.y + 18.0
	var slot := (width + 12.0) / 5.0
	var fs := clampi(int(width / 50.0), 16, 25)
	var i := 0
	for b: Button in [hand, test, defaults, cancel, apply]:
		b.add_theme_font_size_override("font_size", fs)
		b.position = Vector2(x + slot * i, y)
		b.size = Vector2(slot - 12.0, 84)
		i += 1
	var row_w := (width + 14.0) * 0.36
	for b: AssistStepper in [scale_row, opacity_row]:
		b.add_theme_font_size_override("font_size", fs)
		b.position = Vector2(x + width - row_w * (2 if b == scale_row else 1) + 14.0, y + 100)
		b.size = Vector2(row_w - 14, 88)
	_caption.add_theme_font_size_override("font_size", fs)
	_caption.position = Vector2(x, y + 100)
	_header = y + 206.0
	_refresh()


func _refresh() -> void:
	_clear()
	var layout := preview.pedals
	preview._layout()
	hand.text = Loc.t("LEFT HAND" if layout.left else "RIGHT HAND")
	test.text = Loc.t("EDIT" if _testing else "TEST")
	scale_row.visible = not _testing
	opacity_row.visible = not _testing
	hand.disabled = _testing
	defaults.disabled = _testing
	var right := apply.position.x + apply.size.x if _testing else scale_row.position.x - 14
	_caption.size = Vector2(right - _caption.position.x, 88)
	if not _testing:
		var ctl: int = PedalLayout.PEDALS[_selected]
		_caption.modulate = TouchControls.ACCENT[ctl]
		_caption.text = Loc.t(PedalLayout.KEYS[_selected].to_upper()) + "\n" + Loc.t("Drag a pedal to move")
		scale_row.show_level(Loc.t("SIZE"), layout.sizes[_selected])
		scale_row.text = "%s\n%d%%" % [Loc.t("SIZE"), layout.scale_percent(_selected)]
		opacity_row.show_level(Loc.t("OPACITY"), layout.alphas[_selected])
		opacity_row.text = "%s\n%d%%" % [Loc.t("OPACITY"), layout.opacity_percent(_selected)]
	queue_redraw()


func _test_status() -> void:
	_caption.modulate = UiStyle.AMBER
	_caption.text = Loc.t("Steer and press the pedals   /   %d touches") % preview.touch.finger_count()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
			discard()
		return
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var tap := InputEventScreenTouch.new()
		tap.position = event.position
		tap.pressed = event.pressed
		_pointer(tap)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var drag := InputEventScreenDrag.new()
		drag.position = event.position
		_pointer(drag)
	elif event is InputEventScreenTouch or event is InputEventScreenDrag:
		_pointer(event)


func _pointer(e: InputEvent) -> void:
	var finger: int = e.index
	var point: Vector2 = e.position
	var down: bool = e is InputEventScreenTouch and e.pressed
	if down and point.y < _header:
		return
	if _testing:
		if not down and preview.touch.ctl_of(finger) == TouchState.Ctl.NONE:
			return
		preview._input(e)
		_test_status()
	elif down and _drag < 0:
		var ctl := preview.hit_test(point)
		if ctl not in PedalLayout.PEDALS:
			return
		_selected = PedalLayout.PEDALS.find(ctl)
		_refresh()
		_drag = finger
		_offset = preview._btn[ctl].c - point
	elif _drag == finger:
		if e is InputEventScreenDrag:
			preview.pedals.move(_selected, point + _offset, preview.pedals.area(size, preview.safe_insets), preview._btn)
			preview._layout()
			queue_redraw()
		else:
			_drag = -1
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.INK)
	draw_rect(Rect2(0, _header, size.x, 2), Color(1, 1, 1, 0.12))
	if _testing:
		return
	var region := preview.pedals.area(size, preview.safe_insets)
	draw_rect(region, Color(0.12, 0.17, 0.24, 0.42))
	for x in range(1, 12):
		var a := region.position + Vector2(region.size.x * x / 12.0, 0)
		draw_line(a, a + Vector2(0, region.size.y), Color(1, 1, 1, 0.06), 1.5)
	for y in range(1, 7):
		var a := region.position + Vector2(0, region.size.y * y / 7.0)
		draw_line(a, a + Vector2(region.size.x, 0), Color(1, 1, 1, 0.06), 1.5)
	var ctl: int = PedalLayout.PEDALS[_selected]
	var button: Dictionary = preview._btn[ctl]
	for quadrant in 4:
		var angle := quadrant * PI * 0.5
		draw_arc(button.c, button.r + 12, angle - 0.42, angle + 0.42, 24, TouchControls.ACCENT[ctl], 5, true)
