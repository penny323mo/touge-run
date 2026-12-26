class_name TouchFadePanel
extends Control
## Preview in the actual scene with a private input state. The slider never
## writes to storage until Apply and preview fingers cannot reach the car.
signal closed

var preview := TouchControls.new()
var slider := HSlider.new()
var apply := Button.new()
var cancel := Button.new()
var decrease := Button.new()
var increase := Button.new()
var _caption := Label.new()
var _web: WebBridge
var _board := Rect2()
var _fingers := {}


func open_on(parent: Control, bridge: WebBridge, snow := false) -> void:
	_web = bridge
	preview.snow_contrast = snow
	parent.add_child(self)


func _ready() -> void:
	name = "TouchFadePanel"
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	preview.preview = true
	preview.touch = TouchState.new()
	add_child(preview)
	preview.set_process_input(false)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_caption)
	for b: Button in [cancel, apply, decrease, increase]:
		add_child(b)
		b.focus_mode = FOCUS_NONE
		UiStyle.plate(b, b == apply)
	cancel.text = Loc.t("CANCEL")
	apply.text = Loc.t("APPLY")
	decrease.text = "-"
	increase.text = "+"
	var title := Loc.t("BUTTON TRANSPARENCY")
	decrease.accessibility_name = title + " -"
	increase.accessibility_name = title + " +"
	slider.accessibility_name = title
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.value = preview.fade
	slider.tick_count = 11
	slider.ticks_on_borders = false
	slider.scrollable = false
	for key: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		var bar := StyleBoxFlat.new()
		bar.set_corner_radius_all(6)
		bar.content_margin_top = 6
		bar.content_margin_bottom = 6
		bar.bg_color = Color("384a61") if key == "slider" else UiStyle.AMBER
		slider.add_theme_stylebox_override(key, bar)
	# A physical-size thumb on narrow landscape screens. Keep the entire
	# 86-unit slider row interactive, including the space above the track.
	for key: String in ["grabber", "grabber_highlight"]:
		var thumb := GradientTexture2D.new()
		thumb.fill = GradientTexture2D.FILL_RADIAL
		thumb.fill_from = Vector2(0.5, 0.5)
		thumb.fill_to = Vector2(1.0, 0.5)
		thumb.width = 42
		thumb.height = 42
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.34, 0.40, 0.77, 0.87, 0.98])
		ramp.colors = PackedColorArray([UiStyle.AMBER, UiStyle.AMBER, Color.WHITE, Color.WHITE, UiStyle.INK, Color(UiStyle.INK, 0.0)])
		thumb.gradient = ramp
		slider.add_theme_icon_override(key, thumb)
	add_child(slider)
	decrease.pressed.connect(func() -> void: slider.value -= slider.step)
	increase.pressed.connect(func() -> void: slider.value += slider.step)
	slider.value_changed.connect(_refresh)
	apply.pressed.connect(_save)
	cancel.pressed.connect(discard)
	resized.connect(_layout)
	_web.layout_changed.connect(_layout)
	_web.interrupted.connect(_clear)
	_refresh(slider.value)
	_layout()


func _refresh(value: float) -> void:
	preview.fade = roundi(value)
	preview.queue_redraw()
	_caption.text = TouchControls.visibility_label(preview.fade)
	decrease.disabled = preview.fade <= 0
	increase.disabled = preview.fade >= 100
	apply.text = Loc.t("APPLY")


func _layout() -> void:
	if not is_node_ready() and not slider.is_inside_tree():
		return
	_clear()
	var safe := _web.safe_area_css()
	var k := size.x / maxf(float(safe.get("innerWidth", size.x)), 1.0)
	var l := float(safe.get("left", 0)) * k
	var r := float(safe.get("right", 0)) * k
	var top := float(safe.get("top", 0)) * k
	preview.set_safe_insets(l, top, r, float(safe.get("bottom", 0)) * k)
	var w := minf(1080.0, size.x - l - r - 64.0)
	var x := l + (size.x - l - r - w) * 0.5
	var y := top + 18.0
	var side := clampf(w * 0.19, 135.0, 208.0)
	var fs := clampi(int(w / 38), 16, 26)
	_board = Rect2(x - 18.0, y - 12.0, w + 36.0, 206.0)
	for b: Button in [cancel, apply, decrease, increase]:
		b.add_theme_font_size_override("font_size", fs if b in [apply,cancel] else 40)
	cancel.position = Vector2(x, y)
	apply.position = Vector2(x + w - side, y)
	cancel.size = Vector2(side, 82)
	apply.size = cancel.size
	_caption.add_theme_font_size_override("font_size", fs + 1)
	_caption.position = Vector2(x + side, y)
	_caption.size = Vector2(w - 2*side, 82)
	decrease.position = Vector2(x, y + 96)
	increase.position = Vector2(x + w - 102, y + 96)
	decrease.size = Vector2(102, 86)
	increase.size = decrease.size
	slider.position = Vector2(x + 132, y + 96)
	slider.size = Vector2(w - 264, 86)
	queue_redraw()


func _draw() -> void:
	draw_rect(_board, Color("09131ef5"))
	draw_rect(Rect2(_board.position.x, _board.end.y, _board.size.x, 3), Color("e6a328"))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE, KEY_BACKSPACE]:
		get_viewport().set_input_as_handled()
		discard()
		return
	# A slider drag may cross the board edge. Only forward gestures
	# that started on the driving surface, including their release.
	if event is InputEventScreenTouch:
		if event.pressed and event.position.y > _board.end.y:
			_fingers[event.index] = true
		if _fingers.has(event.index):
			preview._input(event)
			if not event.pressed:
				_fingers.erase(event.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		preview._input(event)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and is_node_ready():
		_clear()


func _clear(_reason := "") -> void:
	_fingers.clear()
	preview.clear_input()


func _save() -> void:
	if SaveService.set_number(TouchControls.FADE_KEY, preview.fade):
		WebBridge.remember_touch_fade(preview.fade)
		discard()
	else:
		apply.text = Loc.t("RETRY SAVE")


func discard() -> void:
	if is_queued_for_deletion():
		return
	_clear()
	hide()
	queue_free()
	closed.emit()
