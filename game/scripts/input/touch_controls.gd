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
## True while a full-screen panel (pause, results, rotate prompt) is up: the driving controls are
## neither drawn nor pressable, so they cannot sit on top of the panel's buttons.
var suppressed: bool = false:
	set(v):
		if v != suppressed:
			suppressed = v
			queue_redraw()
## Pedals on the left and the steering stick on the right (ControlPrefs.mirrored).
var mirrored: bool = false:
	set(v):
		if v != mirrored:
			mirrored = v
			if is_inside_tree():
				_layout()
var safe_insets: Rect2 = Rect2()  ## position = (left, top), size = (right, bottom) in canvas px
var _btn: Dictionary = {}         ## Ctl -> {"c": Vector2 centre, "r": float radius}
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
	# Right thumb cluster: one big accelerator with brake and drift on an arc around it.
	var gr := clampf(vp.y * 0.15, 86.0, 124.0)
	var gas_c := Vector2(r - gr - 6.0, b - gr - 4.0)
	_btn = {
		Ctl.GAS: {"c": gas_c, "r": gr},
		Ctl.BRAKE: {"c": gas_c + Vector2(-gr * 1.95, gr * 0.2), "r": gr * 0.74},
		Ctl.DRIFT: {"c": gas_c + Vector2(-gr * 1.2, -gr * 1.55), "r": gr * 0.66},
		Ctl.PAUSE: {"c": Vector2(r - 44.0, t + 44.0), "r": 42.0},
		Ctl.RESET: {"c": Vector2(r - 150.0, t + 44.0), "r": 42.0},
	}
	_stick_radius = clampf(vp.y * 0.135, 78.0, 120.0)
	# Whole left 46% of the screen below the top HUD strip starts the stick.
	_stick_zone = Rect2(0.0, vp.y * 0.24, vp.x * 0.46, vp.y * 0.76)
	_stick_home = Vector2(l + _stick_radius * 1.55, b - _stick_radius * 1.35)
	if mirrored:
		for c: int in [Ctl.GAS, Ctl.BRAKE, Ctl.DRIFT]:
			_btn[c]["c"] = Vector2(vp.x - (_btn[c]["c"] as Vector2).x, (_btn[c]["c"] as Vector2).y)
		_stick_zone.position.x = vp.x - _stick_zone.size.x
		_stick_home.x = vp.x - _stick_home.x
	queue_redraw()


func _in_button(c: int, p: Vector2, grow: float = 0.0) -> bool:
	var d: Dictionary = _btn[c]
	return p.distance_to(d["c"]) <= float(d["r"]) * 1.08 + grow


func hit_test(p: Vector2) -> int:
	for c: int in _btn:
		if _in_button(c, p):
			return c
	if _stick_zone.has_point(p):
		return Ctl.STICK
	return Ctl.NONE


func _hit_with_hysteresis(index: int, p: Vector2) -> int:
	for c: int in _btn:
		if _in_button(c, p):
			return c
	# Still close to the button THIS finger was holding? keep it (never another finger's button).
	var held := touch.ctl_of(index)
	if _btn.has(held) and _in_button(held, p, HYSTERESIS):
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
	if suppressed:
		return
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


const ACCENT := {
	TouchState.Ctl.GAS: Color(0.25, 0.9, 0.5),
	TouchState.Ctl.BRAKE: Color(1.0, 0.3, 0.25),
	TouchState.Ctl.DRIFT: Color(1.0, 0.78, 0.2),
	TouchState.Ctl.PAUSE: Color(1, 1, 1),
	TouchState.Ctl.RESET: Color(1, 1, 1),
}


func _draw() -> void:
	if touch == null or suppressed:
		return
	for c: int in _btn:
		var centre: Vector2 = _btn[c]["c"]
		var rad: float = _btn[c]["r"]
		var down := touch.is_down(c)
		var acc: Color = ACCENT[c]
		draw_circle(centre, rad, Color(acc.r, acc.g, acc.b, 0.5) if down else Color(0.02, 0.03, 0.04, 0.34))
		draw_arc(centre, rad, 0.0, TAU, 56, Color(acc.r, acc.g, acc.b, 1.0 if down else 0.75), 3.5 if rad > 60.0 else 2.5, true)
		draw_arc(centre, rad * 0.86, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.5, true)
		_draw_icon(c, centre, rad, Color(1, 1, 1, 1.0 if down else 0.88))
	_draw_stick()


## Procedural icons (no font glyphs, no image assets).
func _draw_icon(c: int, o: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.085, 3.0)
	match c:
		Ctl.GAS:      # double chevron up
			for k in 2:
				var y := o.y + r * (0.2 - k * 0.34)
				draw_polyline(PackedVector2Array([Vector2(o.x - r * 0.34, y), Vector2(o.x, y - r * 0.3), Vector2(o.x + r * 0.34, y)]), col, w * 1.25, true)
			_label(Loc.t("GAS"), o + Vector2(0, r * 0.62), int(r * 0.2), col)
		Ctl.BRAKE:    # brake warning symbol: disc between two shoes
			var co := o + Vector2(0, -r * 0.1)
			draw_arc(co, r * 0.26, 0.0, TAU, 32, col, w, true)
			draw_arc(co, r * 0.44, deg_to_rad(-48), deg_to_rad(48), 16, col, w, true)
			draw_arc(co, r * 0.44, deg_to_rad(132), deg_to_rad(228), 16, col, w, true)
			draw_line(co + Vector2(0, -r * 0.12), co + Vector2(0, r * 0.03), col, w, true)
			draw_circle(co + Vector2(0, r * 0.12), w * 0.55, col)
			_label(Loc.t("BRAKE"), o + Vector2(0, r * 0.66), int(r * 0.22), col)
		Ctl.DRIFT:    # sliding-car swoosh: arc with an arrow head
			var cd := o + Vector2(-r * 0.02, r * 0.02)
			draw_arc(cd, r * 0.36, deg_to_rad(150), deg_to_rad(330), 24, col, w, true)
			var tip := cd + Vector2(cos(deg_to_rad(330)), sin(deg_to_rad(330))) * r * 0.36
			draw_colored_polygon(PackedVector2Array([tip + Vector2(r * 0.18, r * 0.2), tip + Vector2(-r * 0.2, r * 0.06), tip + Vector2(r * 0.12, -r * 0.18)]), col)
			_label(Loc.t("DRIFT"), o + Vector2(0, r * 0.68), int(r * 0.24), col)
		Ctl.PAUSE:
			for dx: float in [-0.2, 0.2]:
				draw_line(o + Vector2(r * dx, -r * 0.3), o + Vector2(r * dx, r * 0.3), col, w * 1.6, true)
		Ctl.RESET:    # circular arrow
			draw_arc(o, r * 0.36, deg_to_rad(-60), deg_to_rad(230), 28, col, w, true)
			var tp := o + Vector2(cos(deg_to_rad(-60)), sin(deg_to_rad(-60))) * r * 0.36
			draw_colored_polygon(PackedVector2Array([tp + Vector2(r * 0.22, r * 0.02), tp + Vector2(-r * 0.12, -r * 0.2), tp + Vector2(-r * 0.1, r * 0.18)]), col)


func _label(text: String, centre: Vector2, fs: int, col: Color) -> void:
	var size_px := maxi(fs, 12)
	var sz := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	draw_string(_font, centre + Vector2(-sz.x * 0.5, sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(col.r, col.g, col.b, col.a * 0.8))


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
