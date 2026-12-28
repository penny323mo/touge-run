class_name TouchControls
extends Control
## Landscape mobile driving controls (Master Plan §8.3–8.5). Drawn procedurally (no assets).
## Steering side: floating analog steering stick (appears where the thumb lands, MOBA-style).
## Pedal side: GAS / BRAKE / DRIFT. Top right: RESET / pause.
## Real multi-touch: every InputEventScreenTouch/Drag carries a finger index; TouchState tracks each.
## Mouse events (incl. touch->mouse emulation) are ignored here so a finger never counts twice.

const Ctl := TouchState.Ctl
const HYSTERESIS := 36.0   ## px a finger may stray outside its button before releasing it
const STICK_DEADZONE := 0.07
const STICK_CURVE := 1.35  ## > 1 = finer control near the centre

var touch: TouchState
const FADE_KEY := "touch_transparency"
const DEFAULT_FADE := 75
var fade := DEFAULT_FADE
var snow_contrast := false
var pedals := PedalLayout.new()
var preview := false
## True while a full-screen panel (pause, results, rotate prompt) is up: the driving controls are
## neither drawn nor pressable, so they cannot sit on top of the panel's buttons.
var suppressed: bool = false:
	set(v):
		if v != suppressed:
			suppressed = v
			clear_input()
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
	pedals.load_saved()
	fade = saved_fade()
	visible = preview or DisplayServer.is_touchscreen_available()   # keyboard-only desktops get a clean screen
	get_viewport().size_changed.connect(_resize)
	_layout()


func set_safe_insets(left: float, top: float, right: float, bottom: float) -> void:
	safe_insets = Rect2(left, top, right, bottom)
	_resize()


func clear_input() -> void:
	if touch != null:
		touch.clear_all()
	_stick_finger = -1
	queue_redraw()


func _resize() -> void:
	clear_input()
	_layout()


func _layout() -> void:
	var vp := get_viewport_rect().size
	var l := safe_insets.position.x + 24.0
	var t := safe_insets.position.y + 16.0
	var r := vp.x - safe_insets.size.x - 24.0
	var b := vp.y - safe_insets.size.y - 20.0
	_btn = pedals.buttons_for(vp, safe_insets)
	if not preview:
		_btn[Ctl.PAUSE] = {"c": Vector2(r - 44.0, t + 44.0), "r": 42.0}
		_btn[Ctl.RESET] = {"c": Vector2(r - 150.0, t + 44.0), "r": 42.0}
	_stick_radius = clampf(vp.y * 0.135, 78.0, 120.0)
	var width := vp.x * PedalLayout.STICK_WIDTH
	_stick_zone = Rect2(vp.x - width if pedals.left else 0.0, vp.y * 0.24, width, vp.y * 0.76)
	var home := r - _stick_radius * 1.55 if pedals.left else l + _stick_radius * 1.55
	_stick_home = Vector2(home, b - _stick_radius * 1.35)
	queue_redraw()


func _in_button(c: int, p: Vector2, grow: float = 0.0) -> bool:
	var d: Dictionary = _btn[c]
	return p.distance_to(d["c"]) <= float(d["r"]) * PedalLayout.HIT + grow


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
	return signf(v) * pow((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), ControlPrefs.SENSE_CURVE[ControlPrefs.steer_sense])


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


static func saved_fade() -> int:
	# Migrating an already dimmed pedal layout must not dim it a second time.
	var saved := WebBridge.touch_fade(SaveService.number(FADE_KEY, -1))
	if saved == -1:
		for key: String in PedalLayout.KEYS:
			if SaveService.number("pedal_%s_alpha" % key, 10) < 10:
				return 0
		return DEFAULT_FADE
	return clampi(saved, 0, 100)


static func visibility_label(percent: int) -> String:
	return "%s   %d%%" % [Loc.t("BUTTON TRANSPARENCY"), percent]


func face_alpha(ctl: int, down: bool) -> float:
	var ink := clampf(1.0 - fade * 0.01, 0.0, 1.0)
	if ctl in TouchState.EDGE_CONTROLS:
		return maxf(ink, 0.5)
	# Fade the large discs faster than their outlines, including for saved
	# slider positions. A held pedal should still reveal the road beneath it.
	var fill := ink * (0.5 + 0.5 * ink)
	return maxf(fill, 0.10) if down else fill


func mark_alpha(local: float, strength: float, held: bool) -> float:
	# At zero master transparency retain every original pedal's contrast.
	# Leave a light press cue as the fill disappears, even at 100%.
	var mark := local * sqrt(strength)
	if held:
		mark = maxf(mark, lerpf(local, .36, fade * .01))
	return mark


func _draw() -> void:
	if touch == null or suppressed:
		return
	for c: int in _btn:
		var centre: Vector2 = _btn[c]["c"]
		var rad: float = _btn[c]["r"]
		var down := touch.is_down(c)
		var acc: Color = ACCENT[c]
		var i := PedalLayout.PEDALS.find(c)
		var global := face_alpha(c, down)
		if global <= 0.0:
			continue
		var local := pedals.opacity_percent(i) / 100.0 if i >= 0 else 1.0
		var a := local * global
		var mark := mark_alpha(local, global, down)
		# The visual face moves inside the same hit circle. Keep the pressed
		# fill and the icon change readable even when colour is hard to see.
		var face := rad * (0.94 if down else 1.0)
		var rim := Color(acc, (1.0 if down else 0.84) * mark)
		var ink := Color(0.026, 0.069, 0.115, (0.57 if i >= 0 else 0.62) * a)
		if down:
			ink = Color(acc, 0.82 * a)
		elif i >= 0:
			ink = Color(ink.lerp(acc, 0.105), ink.a)
		# Two overlapping fills otherwise hide more scenery than requested.
		# Match their combined opacity to the chosen fill, including on snow.
		var key_alpha := (0.80 if snow_contrast else 0.54) * local * (global - ink.a) / (1.0 - ink.a)
		draw_circle(centre, rad + (5.0 if snow_contrast else 3.0), Color(0.02, 0.04, 0.07, key_alpha))
		draw_circle(centre, face, ink)
		draw_arc(centre, face, 0.0, TAU, 56, Color(rim, mark * (0.85 if i < 0 else 0.63)), 2.3, true)
		if i >= 0:
			draw_arc(centre, face - 3.0, -2.39, -0.75, 22, rim, 6.0 if down else 4.2, true)
			draw_arc(centre, face - 3.0, 0.94, 2.20, 18, rim, 4.0, true)
		var fg := Color(0.018, 0.045, 0.068, mark) if down and a > 0.5 else Color(1, 1, 1, mark)
		_draw_icon(c, centre, face, fg)
	_draw_stick()


## Procedural icons (no font glyphs, no image assets).
func _draw_icon(c: int, o: Vector2, r: float, col: Color) -> void:
	var w := maxf(r * 0.085, 3.0)
	match c:
		Ctl.GAS:      # double chevron up
			for k in 2:
				var y := o.y + r * (0.2 - k * 0.34)
				draw_polyline(PackedVector2Array([Vector2(o.x - r * 0.34, y), Vector2(o.x, y - r * 0.3), Vector2(o.x + r * 0.34, y)]), col, w * 1.25, true)
			_label(Loc.t("GAS"), o + Vector2(0, r * 0.62), int(r * 0.235), col)
		Ctl.BRAKE:    # brake warning symbol: disc between two shoes
			var co := o + Vector2(0, -r * 0.1)
			draw_arc(co, r * 0.26, 0.0, TAU, 32, col, w, true)
			draw_arc(co, r * 0.44, deg_to_rad(-48), deg_to_rad(48), 16, col, w, true)
			draw_arc(co, r * 0.44, deg_to_rad(132), deg_to_rad(228), 16, col, w, true)
			draw_line(co + Vector2(0, -r * 0.12), co + Vector2(0, r * 0.03), col, w, true)
			draw_circle(co + Vector2(0, r * 0.12), w * 0.55, col)
			_label(Loc.t("BRAKE"), o + Vector2(0, r * 0.66), int(r * 0.27), col)
		Ctl.DRIFT:    # sliding-car swoosh: arc with an arrow head
			var cd := o + Vector2(-r * 0.02, r * 0.02)
			draw_arc(cd, r * 0.36, deg_to_rad(150), deg_to_rad(330), 24, col, w, true)
			var tip := cd + Vector2(cos(deg_to_rad(330)), sin(deg_to_rad(330))) * r * 0.36
			draw_colored_polygon(PackedVector2Array([tip + Vector2(r * 0.18, r * 0.2), tip + Vector2(-r * 0.2, r * 0.06), tip + Vector2(r * 0.12, -r * 0.18)]), col)
			_label(Loc.t("DRIFT"), o + Vector2(0, r * 0.68), int(r * 0.28), col)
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
	draw_string(_font, centre + Vector2(-sz.x * 0.5, sz.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(col.r, col.g, col.b, col.a * 0.96))


func _draw_stick() -> void:
	var active := _stick_finger != -1
	var origin := _stick_origin if active else _stick_home
	var knob := _stick_knob if active else _stick_home
	var strength := face_alpha(Ctl.STICK, active)
	if strength <= 0.0:
		return
	var a := (1.0 if active or snow_contrast else 0.82) * sqrt(strength)
	var r := _stick_radius
	draw_circle(origin, r + (5.0 if snow_contrast else 2.0), Color(0.016, 0.042, 0.074, 0.70 * a * sqrt(strength)))
	draw_arc(origin, r, 0.0, TAU, 48, Color(0.8, 0.91, 1, 0.68 * a), 2.5, true)
	var amount := (knob.x - origin.x) / r
	for j in range(-4, 5):
		var v := Vector2.UP.rotated(j * 0.235)
		var hot := j != 0 and signf(amount) == signf(j) and absf(amount) * 4.0 >= absf(j) - 0.5
		var mark := Color(Color("58efcf"), a) if hot else Color(0.86, 0.93, 1, 0.48 * a)
		draw_line(origin + v * r * (0.75 if j == 0 else 0.81), origin + v * r * 0.91, mark, 4.0, true)
	for side: float in [-1.0, 1.0]:
		var c := origin + Vector2(side * r * 0.73, 0)
		var s := r * 0.118
		var tint := Color(Color("63f5cd"), a) if amount * side > 0.08 else Color(1, 1, 1, 0.84 * a)
		draw_polyline(PackedVector2Array([c + Vector2(-side*s*0.4, -s), c + Vector2(side*s*0.48, 0), c + Vector2(-side*s*0.4, s)]), tint, 4.0, true)
	if active:
		draw_line(origin, knob, Color(Color("60e5cc"), 0.6 * a), 9, true)
	draw_circle(knob, r * 0.44, Color(Color("c5f7ee"), 0.87 * a) if active else Color(Color("c0d7ed"), 0.22 * strength))
	draw_arc(knob, r * 0.44, 0.0, TAU, 40, Color(0.89, 0.96, 1.0, 0.95 * a), 3.0, true)
