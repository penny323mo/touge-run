class_name CameraPanel
extends Control
## Paused live preview. Only APPLY writes the current steps and selects chase view.

signal closed

const TITLES := ["DISTANCE", "HEIGHT", "LOOK AHEAD"]
var rows: Array[AssistStepper] = []
var shake := Button.new()
var defaults := Button.new()
var cancel := Button.new()
var apply := Button.new()
var _title := Label.new()
var _camera: ChaseCamera
var _initial: Vector3i
var _steady: bool
var _hood: bool
var inset := 0.0:
	set(value):
		inset = value
		_layout()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	_title.text = Loc.t("CHASE CAMERA")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 30)
	add_child(_title)
	for i in 3:
		var row := AssistStepper.new()
		rows.append(row)
		_button(row)
		row.level_changed.connect(_change.bind(i))
	for b: Button in [shake, defaults, cancel, apply]:
		_button(b)
	defaults.text = Loc.t("DEFAULTS")
	cancel.text = Loc.t("CANCEL")
	defaults.pressed.connect(func() -> void: _preview(ChaseCamera.DEFAULT_FRAME, false))
	shake.pressed.connect(func() -> void: _preview(_camera.framing, not _camera.steady))
	cancel.pressed.connect(discard)
	apply.pressed.connect(_save)
	resized.connect(_layout)


func _button(b: Button) -> void:
	add_child(b)
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 23)
	UiStyle.plate(b, b == apply)


func _layout() -> void:
	if not visible:
		return
	# Wide phones leave the entire centre of the road clear. On square screens
	# put the apply/cancel controls across the other side of the car.
	var split := size.x < 1200.0
	var width := 252.0 if split else 376.0
	var x := size.x - width - (22.0 if split else 36.0) - inset
	var y := 32.0 if split else size.y * 0.5 - 318.0
	_place(_title, x, y, width, 68)
	for i in 3:
		_place(rows[i], x, y + 84 + i * 100, width, 90)
	if split:
		var i := 0
		for b: Button in [shake, defaults, cancel, apply]:
			_place(b, 28 + inset, y + i * 100, 215, 90)
			i += 1
	else:
		_place(shake, x, y + 384, width, 80)
		_place(defaults, x, y + 474, width, 72)
		_place(cancel, x, y + 556, 180, 80)
		_place(apply, x + 196, y + 556, 180, 80)
	queue_redraw()


func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)


func _draw() -> void:
	var box := _title.get_rect().merge(rows[2].get_rect())
	var actions := shake.get_rect().merge(apply.get_rect()).merge(cancel.get_rect())
	if size.x < 1200.0:
		draw_rect(actions.grow(14), Color(0.03, 0.04, 0.06, 0.94))
	else:
		box = box.merge(actions)
	draw_rect(box.grow(14), Color(0.03, 0.04, 0.06, 0.94))
	draw_rect(Rect2(_title.position + Vector2(0, 66), Vector2(_title.size.x, 4)), UiStyle.AMBER)
	for i in 3:
		var rect := rows[i].get_rect()
		var start := rect.position + Vector2(54, rect.size.y + 3)
		var end := start + Vector2(rect.size.x - 108, 0)
		draw_line(start, end, Color(1, 1, 1, 0.18), 3.0)
		draw_line(start, start.lerp(end, _camera.framing[i] / 10.0), UiStyle.AMBER, 3.0)


func open(camera: ChaseCamera, safe_margin: float) -> void:
	_camera = camera
	_initial = camera.framing
	_steady = camera.steady
	_hood = camera.hood
	inset = safe_margin
	show()
	_layout()
	_preview(_initial, _steady)


func _change(level: int, axis: int) -> void:
	var steps := _camera.framing
	steps[axis] = level
	_preview(steps, _camera.steady)


func _preview(steps: Vector3i, steady: bool) -> void:
	_camera.hood = false
	_camera.set_framing(steps, steady)
	_camera.preview()
	var values := [_camera.distance, _camera.height, _camera.look_ahead]
	for i in 3:
		var label := Loc.t(TITLES[i])
		rows[i].show_level(label, steps[i])
		rows[i].text = label + "\n%.2f m" % values[i]
	shake.text = Loc.t("SHAKE OFF" if steady else "SHAKE ON")
	apply.text = Loc.t("APPLY")
	queue_redraw()


func discard() -> void:
	if not visible:
		return
	_camera.hood = _hood
	_camera.set_framing(_initial, _steady)
	_camera.preview()
	hide()
	closed.emit()


func _save() -> void:
	if not _camera.save_preferences():
		apply.text = Loc.t("RETRY SAVE")
		return
	hide()
	closed.emit()
