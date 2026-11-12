extends TestCase

const MenuScript := preload("res://game/scripts/ui/menu.gd")


func test_short_text_keeps_the_maximum_size() -> void:
	var f := ThemeDB.fallback_font
	check(MenuScript.fit_font_size(f, "山道", 200.0, 24, 12) == 24, "plenty of room")


func test_long_text_shrinks_until_it_fits() -> void:
	var f := ThemeDB.fallback_font
	var fs: int = MenuScript.fit_font_size(f, "SUNSET HAIRPINS", 90.0, 24, 8)
	check(fs < 24 and fs >= 8, "shrunk (%d)" % fs)
	check(f.get_string_size("SUNSET HAIRPINS", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 90.0 or fs == 8, "fits at the chosen size")


func test_never_below_the_minimum() -> void:
	check(MenuScript.fit_font_size(ThemeDB.fallback_font, "A VERY LONG COURSE NAME INDEED", 10.0, 24, 12) == 12, "floor respected")


func test_every_course_name_fits_the_narrowest_two_column_cell() -> void:
	# narrowest layout: canvas 860 wide -> column 280 -> cell 136, minus margins 10 + 52 + 4
	var f: Font = load("res://game/assets/fonts/ui_tc.ttf")
	for def: Dictionary in TrackCatalog.all():
		var name := Loc.ZH.get(def["name"], def["name"]) as String
		var fs: int = MenuScript.fit_font_size(f, name, 136.0 - 66.0, 24, 12)
		check(f.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= 70.0, "%s fits at size %d" % [name, fs])
