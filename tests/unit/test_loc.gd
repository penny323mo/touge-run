extends TestCase


func _specs(s: String) -> Array:
	var re := RegEx.new()
	re.compile("%[-+0-9.]*[dsf]")
	var out: Array = []
	for m in re.search_all(s):
		out.append(m.get_string().right(1))
	return out


func test_translations_keep_format_placeholders() -> void:
	for k: String in Loc.ZH:
		check(_specs(k) == _specs(Loc.ZH[k]), "placeholders differ for '%s'" % k)


func test_language_switch_and_passthrough() -> void:
	Loc.lang = "zh"
	check(Loc.t("START") == "開始", "zh by default")
	check(Loc.t("CONCEPT GT") == "CONCEPT GT", "unknown strings pass through")
	Loc.lang = "en"
	check(Loc.t("START") == "START", "en returns the source string")
	Loc.lang = "zh"


func test_catalog_text_is_translated() -> void:
	for d: Dictionary in TrackCatalog.all():
		check(Loc.ZH.has(d["name"]) and Loc.ZH.has(d["blurb"]), "course text missing: %s" % d["name"])
	for d: Dictionary in CarCatalog.all():
		check(Loc.ZH.has(d["tag"]), "car tag missing: %s" % d["tag"])
		var group := CarCatalog.class_label(CarCatalog.class_id(d.id))
		check(Loc.ZH.has(group), "car class missing: %s" % group)


func test_help_card_lines_are_translated() -> void:
	for touch: bool in [true, false]:
		var lines := Hud.help_lines(touch)
		check(lines.size() == 3, "three lines for %s" % ("touch" if touch else "keyboard"))
		for l: String in lines:
			check(Loc.ZH.has(l), "missing translation: %s" % l)


func test_language_resolution() -> void:
	check(Loc.resolve("", false) == "zh", "default is Traditional Chinese")
	check(Loc.resolve("", true) == "en", "saved choice is used")
	check(Loc.resolve("en", false) == "en", "URL forces English")
	check(Loc.resolve("zh", true) == "zh", "URL forces Chinese over a saved English choice")
	check(Loc.resolve("xx", true) == "en", "unknown URL value falls back to the saved choice")


# The bundled font is a subset: a character used in the UI but missing from it renders as a box
# (this happened with the language button). tools/subset_font.sh must be re-run after adding text.
func test_bundled_font_has_every_ui_character() -> void:
	var font: FontFile = load("res://game/assets/fonts/ui_tc.ttf")
	var text := Loc.NAME_ZH + Loc.NAME_GAME_ZH
	for k: String in Loc.ZH:
		text += k + String(Loc.ZH[k])
	for d: Dictionary in CarCatalog.all():
		text += String(d["name"]) + String(d.get("door_text", ""))
	text += Hud.CREDITS + "0123456789'\"+-.:/%()!? "
	var missing := {}
	for i in text.length():
		var c := text.unicode_at(i)
		if c > 32 and not font.has_char(c):
			missing[text[i]] = true
	check(missing.is_empty(), "characters missing from ui_tc.ttf: %s" % "".join(missing.keys()))
