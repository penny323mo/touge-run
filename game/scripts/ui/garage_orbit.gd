class_name GarageOrbit
extends Control
## The drag surface is a sibling *behind* every button. Godot assigns it
## only contacts that began on the preview, even if a drag crosses a button.
signal changed

const FREE := -2
const MOUSE := -1
const HOME_ELEVATION := 0.108
const VIEWS := [0.0, PI * 0.5, PI]
var enlarged := false
var manual := false
var angle := 0.0
var elevation := HOME_ELEVATION
var preset := -1
var _owner := FREE
var _previous := Vector2.ZERO


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	visibility_changed.connect(cancel)
	resized.connect(cancel)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		cancel()


func cancel() -> void:
	_owner = FREE


func reset() -> void:
	cancel()
	enlarged = false
	manual = false
	preset = -1
	elevation = HOME_ELEVATION


func choose(index: int) -> void:
	cancel()
	manual = true
	preset = index
	changed.emit()


func update_view(dt: float, parked_angle: float) -> void:
	if not manual:
		angle = parked_angle
	elif preset == VIEWS.size():
		angle = wrapf(angle + dt * 0.41, -PI, PI)
	elif preset >= 0:
		var amount := 1.0 - exp(-11.0 * dt)
		angle = lerp_angle(angle, VIEWS[preset], amount)
		elevation = lerpf(elevation, HOME_ELEVATION, amount)


func _contact(id: int, at: Vector2, pressed: bool) -> void:
	if not pressed:
		if _owner == id:
			cancel()
	elif _owner == FREE:
		_previous = at
		_owner = id


func _move(id: int, at: Vector2) -> void:
	if _owner != id or size.x <= 0.0 or size.y <= 0.0:
		return
	var move := at - _previous
	if move.length_squared() < 1.0:
		return
	_previous = at
	var notify := not manual or preset >= 0
	manual = true
	preset = -1
	angle = wrapf(angle - move.x * TAU / minf(size.x, 1030.0), -PI, PI)
	elevation = clampf(elevation - move.y * 0.92 / size.y, 0.015, 0.55)
	if notify:
		changed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_contact(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag:
		_move(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != InputEvent.DEVICE_ID_EMULATION:
			_contact(MOUSE, event.position, event.pressed and not event.canceled)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_move(MOUSE, event.position)
		elif _owner == MOUSE:
			cancel()
	else:
		return
	accept_event()
