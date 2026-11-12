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
