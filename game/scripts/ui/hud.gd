class_name Hud
extends Control
## M0 driving HUD: speed, drift state, perf, touch debug, build label, pause/rotate overlays.
## ASCII-only text in M0: no CJK font is bundled yet (gap tracked as R-011 / M3).

var speed_label: Label
var info_label: Label
var build_label: Label
var pause_panel: ColorRect
var rotate_panel: ColorRect
var resume_button: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

	speed_label = _label(64, Vector2(0, 0))
	speed_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.position = Vector2(-160, 12)
	speed_label.size = Vector2(320, 80)
	info_label = _label(20, Vector2(24, 16))
	build_label = _label(16, Vector2(24, 0))
	build_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	build_label.position = Vector2(-200, -28)
	build_label.size = Vector2(400, 24)
	build_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	build_label.modulate = Color(1, 1, 1, 0.6)

	pause_panel = _overlay("PAUSED")
	resume_button = Button.new()
	resume_button.text = "RESUME"
	resume_button.add_theme_font_size_override("font_size", 40)
	resume_button.custom_minimum_size = Vector2(320, 110)
	resume_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	resume_button.position = Vector2(-160, 20)
	resume_button.size = Vector2(320, 110)
	pause_panel.add_child(resume_button)
	rotate_panel = _overlay("Rotate your phone to landscape")


func _label(font_size: int, pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _overlay(text: String) -> ColorRect:
	var p := ColorRect.new()
	p.color = Color(0, 0, 0, 0.6)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.visible = false
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 44)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(-400, -110)
	l.size = Vector2(800, 80)
	p.add_child(l)
	add_child(p)
	return p


func show_state(t: CarTelemetry, perf: Dictionary, touch_dbg: String) -> void:
	speed_label.text = "%d km/h" % roundi(t.speed_kmh)
	info_label.text = "%s  slip %+.0f°\nFPS %s  p95 %s ms\ntouch: %s" % [
		t.drift_state, t.slip_angle_deg,
		str(perf.get("median_fps", "-")), str(perf.get("p95_frame_ms", "-")), touch_dbg]
