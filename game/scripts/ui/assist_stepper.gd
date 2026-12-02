class_name AssistStepper
extends Button
## A labelled pair of independent touch targets in the same panel slot as a settings button.

signal level_changed(level: int)

var decrease := Button.new()
var increase := Button.new()
var _level := 0


func _ready() -> void:
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	for b: Button in [decrease, increase]:
		var plus := b == increase
		b.text = "+" if plus else "-"
		b.flat = true
		b.add_theme_font_size_override("font_size", 32)
		add_child(b)
		b.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE if plus else Control.PRESET_LEFT_WIDE)
		b.offset_left = -76.0 if plus else 0.0
		b.offset_right = 0.0 if plus else 76.0
		b.pressed.connect(_step.bind(1 if plus else -1))


func _step(delta: int) -> void:
	var next := clampi(_level + delta, 0, ControlPrefs.MAX_LEVEL)
	if not disabled and next != _level:
		level_changed.emit(next)


func show_level(title: String, level: int) -> void:
	_level = level
	text = "%s\n%d/%d%s" % [title, level, ControlPrefs.MAX_LEVEL, "  " + Loc.t("OFF") if level == 0 else ""]
	decrease.disabled = disabled or level == 0
	increase.disabled = disabled or level == ControlPrefs.MAX_LEVEL
	decrease.accessibility_name = "%s −" % title
	increase.accessibility_name = "%s +" % title
