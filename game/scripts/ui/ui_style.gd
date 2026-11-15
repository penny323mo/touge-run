class_name UiStyle
extends RefCounted
## The look shared by the front end and the in-race panels: slanted plates on dusk-asphalt ink,
## signal red for the main action, centre-line amber as the second colour.

const ACCENT := Color(0.86, 0.12, 0.1)
const AMBER := Color(0.95, 0.64, 0.07)
const INK := Color(0.045, 0.055, 0.075)
const SLANT := 0.14


## Dress `b` as a slanted plate. `primary` = the panel's main action (red, amber under-edge).
static func plate(b: Button, primary: bool = false) -> void:
	var normal := StyleBoxFlat.new()
	normal.skew = Vector2(SLANT, 0.0)
	normal.set_content_margin_all(6)
	if primary:
		normal.bg_color = ACCENT
		normal.border_width_bottom = 5
		normal.border_color = AMBER
	else:
		normal.bg_color = Color(0.1, 0.115, 0.15, 0.9)
		normal.border_width_left = 4
		normal.border_color = Color(1, 1, 1, 0.22)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = ACCENT.lightened(0.15) if primary else Color(0.17, 0.19, 0.24, 0.95)
	if not primary:
		hover.border_color = AMBER
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = ACCENT.darkened(0.15) if primary else Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.85)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.1, 0.115, 0.15, 0.45)
	disabled.border_color = Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
