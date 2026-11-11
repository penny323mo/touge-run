class_name Hud
extends Control
## Arcade driving HUD (original design): tachometer with gear + digital speed, minimap, run timer,
## distance bar. Two layouts: desktop (gauge bottom-right, map bottom-left) and touch (both moved to
## the top so they never sit under the thumbs — Master Plan §10.3).
## ASCII-only text for now: no CJK font is bundled yet (R-011, M3).

const CREDITS := "Car model: \"Car Concept\" by Eric Chadwick, (c) 2024 Darmstadt Graphics Group GmbH, CC BY 4.0 (modified).\nTextures, sky and tree sources: Poly Haven (CC0).  Engine: Godot (MIT)."

var touch_layout: bool = false: set = _set_touch_layout
var pause_panel: ColorRect
var rotate_panel: ColorRect
var resume_button: Button
var menu_button: Button
var restart_button: Button
var best_ms: int = 0
var new_record: bool = false
var title_text: String = ""
var debug_label: Label

var _font: Font
var _speed_kmh: float = 0.0
var _rpm: float = 900.0
var _gear_text: String = "1"
var _drift: bool = false
var _time_s: float = 0.0
var _finished: bool = false
var _progress: float = 0.0       # 0..1 along the track
var _track_len: float = 0.0
var _map_pts: PackedVector2Array = PackedVector2Array()  # normalised 0..1
var _map_aspect: float = 1.0
var _car_map: Vector2 = Vector2.ZERO
var safe_left: float = 0.0
var safe_right: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	debug_label = Label.new()
	debug_label.add_theme_font_size_override("font_size", 14)
	debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	debug_label.add_theme_constant_override("outline_size", 4)
	debug_label.modulate = Color(1, 1, 1, 0.75)
	debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(debug_label)
	_place(debug_label, Control.PRESET_CENTER_BOTTOM, Rect2(-330, -24, 660, 20))

	pause_panel = _overlay("PAUSED")
	resume_button = Button.new()
	resume_button.text = "RESUME"
	resume_button.add_theme_font_size_override("font_size", 40)
	pause_panel.add_child(resume_button)
	_place(resume_button, Control.PRESET_CENTER, Rect2(-160, -20, 320, 96))
	restart_button = Button.new()
	restart_button.text = "RESTART"
	restart_button.add_theme_font_size_override("font_size", 30)
	pause_panel.add_child(restart_button)
	_place(restart_button, Control.PRESET_CENTER, Rect2(-330, 96, 320, 80))
	menu_button = Button.new()
	menu_button.text = "MENU"
	menu_button.add_theme_font_size_override("font_size", 30)
	pause_panel.add_child(menu_button)
	_place(menu_button, Control.PRESET_CENTER, Rect2(10, 96, 320, 80))
	var credits := Label.new()
	credits.text = CREDITS
	credits.add_theme_font_size_override("font_size", 15)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.modulate = Color(1, 1, 1, 0.8)
	pause_panel.add_child(credits)
	_place(credits, Control.PRESET_CENTER_BOTTOM, Rect2(-520, -96, 1040, 70))
	rotate_panel = _overlay("Rotate your phone to landscape")
	get_viewport().size_changed.connect(queue_redraw)


func _set_touch_layout(v: bool) -> void:
	touch_layout = v
	queue_redraw()


func set_track(path: TrackPath) -> void:
	if path == null:
		return
	_track_len = path.length
	var mn := Vector2(INF, INF)
	var mx := -mn
	for p in path.positions:
		mn = mn.min(Vector2(p.x, p.z))
		mx = mx.max(Vector2(p.x, p.z))
	var span := maxf(mx.x - mn.x, mx.y - mn.y)
	_map_aspect = (mx.x - mn.x) / maxf(mx.y - mn.y, 1.0)
	_map_pts.clear()
	for i in range(0, path.count(), 3):
		var p := path.positions[i]
		_map_pts.append((Vector2(p.x, p.z) - mn) / span)
	set_meta("map_min", mn)
	set_meta("map_span", span)


func show_state(t: CarTelemetry, perf: Dictionary, touch_dbg: String, run_time: float, finished: bool, progress: float, build_text: String) -> void:
	_speed_kmh = t.speed_kmh
	var reverse := t.forward_speed_mps < -0.5
	_rpm = lerpf(_rpm, GearDisplay.rpm_for(t.speed_kmh, reverse), 0.25)
	_gear_text = "R" if reverse else str(GearDisplay.gear_for(t.speed_kmh))
	_drift = t.drift_state == "DRIFTING" or t.drift_state == "INITIATING"
	_time_s = run_time
	_finished = finished
	_progress = progress
	if has_meta("map_min"):
		_car_map = (Vector2(t.position.x, t.position.z) - (get_meta("map_min") as Vector2)) / float(get_meta("map_span"))
	debug_label.text = "%s  |  FPS %s  p95 %s ms  |  %s  slip %+.0f  |  touch: %s" % [
		build_text, str(perf.get("median_fps", "-")), str(perf.get("p95_frame_ms", "-")), t.drift_state, t.slip_angle_deg, touch_dbg]
	queue_redraw()


# ---------- drawing ----------
func _draw() -> void:
	var vp := size
	if touch_layout:
		_draw_timer(Vector2(safe_left + 22, 14), 0.8)
		_draw_minimap(Rect2(safe_left + 22, 124, 140, 140))
		_draw_tacho(Vector2(vp.x - safe_right - 300, 84), 70.0)
	else:
		_draw_timer(Vector2(26, 18), 1.0)
		_draw_minimap(Rect2(26, vp.y - 236, 200, 200))
		_draw_tacho(Vector2(vp.x - 178, vp.y - 176), 138.0)
	if _drift:
		_text("DRIFT", Vector2(vp.x * 0.5 - 62, 92 if not touch_layout else 60), 40, Color(1.0, 0.8, 0.15))


func _draw_timer(pos: Vector2, k: float) -> void:
	var w := 300.0 * k
	_plate(Rect2(pos, Vector2(w, 34 * k)), Color(0.75, 0.08, 0.08, 0.9))
	_text("FINISH" if _finished else "TIME", pos + Vector2(12 * k, 26 * k), int(24 * k), Color.WHITE)
	var total_ms := int(_time_s * 1000.0)
	var txt := "%d'%02d\"%03d" % [total_ms / 60000, (total_ms / 1000) % 60, total_ms % 1000]
	_text(txt, pos + Vector2(4 * k, 84 * k), int(50 * k), Color(1.0, 0.92, 0.3) if _finished else Color.WHITE)
	# distance bar
	var bar := Rect2(pos + Vector2(0, 96 * k), Vector2(w, 9 * k))
	draw_rect(bar, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(_progress, 0.0, 1.0), bar.size.y)), Color(1.0, 0.75, 0.1))
	var best_col := Color(0.4, 1.0, 0.5) if new_record else Color(1, 1, 1, 0.9)
	_text(("NEW RECORD  " if new_record else "BEST  ") + SaveService.format_ms(best_ms), pos + Vector2(0, 128 * k), int(20 * k), best_col)
	if not touch_layout:
		_text("%.2f / %.2f km   %s" % [_progress * _track_len / 1000.0, _track_len / 1000.0, title_text], pos + Vector2(0, 154), 16, Color(1, 1, 1, 0.8))


func _draw_minimap(r: Rect2) -> void:
	draw_rect(r, Color(0.05, 0.12, 0.08, 0.6))
	draw_rect(r, Color(1, 1, 1, 0.5), false, 2.0)
	if _map_pts.size() < 2:
		return
	var inner := r.grow(-14)
	var pts := PackedVector2Array()
	for p in _map_pts:
		pts.append(inner.position + p * inner.size.x)
	draw_polyline(pts, Color(0, 0, 0, 0.8), 7.0, true)
	draw_polyline(pts, Color(0.95, 0.95, 0.95), 3.5, true)
	draw_circle(pts[0], 4.0, Color(0.3, 0.9, 0.4))
	draw_circle(pts[pts.size() - 1], 4.0, Color(0.95, 0.3, 0.25))
	var c := inner.position + _car_map * inner.size.x
	draw_circle(c, 7.0, Color(0, 0, 0, 0.9))
	draw_circle(c, 5.0, Color(0.25, 0.75, 1.0))


func _draw_tacho(c: Vector2, radius: float) -> void:
	var a0 := deg_to_rad(140.0)      # 0 rpm
	var a1 := deg_to_rad(400.0)      # 9000 rpm
	draw_circle(c, radius, Color(0.03, 0.03, 0.05, 0.72))
	draw_arc(c, radius, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	var red0 := lerpf(a0, a1, GearDisplay.SHIFT_RPM / GearDisplay.MAX_RPM)
	draw_arc(c, radius * 0.9, red0, a1, 24, Color(0.9, 0.1, 0.1), radius * 0.09, true)
	for i in 10:
		var a := lerpf(a0, a1, i / 9.0)
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * radius * 0.78, c + dir * radius * 0.95, Color.WHITE, 3.0, true)
		if radius > 100.0:
			_text(str(i), c + dir * radius * 0.63 - Vector2(6, -8), 20, Color(1, 1, 1, 0.95))
	var an := lerpf(a0, a1, clampf(_rpm / GearDisplay.MAX_RPM, 0.0, 1.0))
	var nd := Vector2(cos(an), sin(an))
	draw_line(c - nd * radius * 0.12, c + nd * radius * 0.86, Color(1.0, 0.25, 0.1), maxf(radius * 0.035, 3.0), true)
	draw_circle(c, radius * 0.09, Color(0.85, 0.85, 0.88))
	# gear + speed
	var gs := int(radius * 0.38)
	_text(_gear_text, c + Vector2(-radius * 0.12, -radius * 0.2), gs, Color(1.0, 0.85, 0.2))
	var box := Rect2(c + Vector2(-radius * 0.18, radius * 0.3), Vector2(radius * 1.12, radius * 0.42))
	_plate(box, Color(0.9, 0.35, 0.05, 0.92))
	var sp := "%d" % roundi(_speed_kmh)
	var fs := int(radius * 0.36)
	var w := _font.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(sp, box.position + Vector2(box.size.x * 0.62 - w, box.size.y * 0.8), fs, Color.WHITE)
	_text("km/h", box.position + Vector2(box.size.x * 0.66, box.size.y * 0.8), int(radius * 0.15), Color.WHITE)


func _plate(r: Rect2, col: Color) -> void:
	draw_rect(r, col)
	draw_rect(r, Color(1, 1, 1, 0.7), false, 2.0)


func _text(s: String, baseline: Vector2, fs: int, col: Color) -> void:
	draw_string_outline(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(fs / 6, 3), Color(0, 0, 0, 0.85))
	draw_string(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _overlay(text: String) -> ColorRect:
	var p := ColorRect.new()
	p.color = Color(0, 0, 0, 0.6)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.visible = false
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 44)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	_place(l, Control.PRESET_CENTER, Rect2(-420, -110, 840, 80))
	add_child(p)
	return p


## Anchor to `preset` and set offsets relative to that anchor.
static func _place(c: Control, preset: int, r: Rect2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y
