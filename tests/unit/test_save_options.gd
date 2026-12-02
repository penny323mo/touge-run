extends TestCase


func test_option_defaults_then_persists() -> void:
	SaveService.wipe()
	check(SaveService.option("music", true), "default returned when unset")
	SaveService.set_option("music", false)
	check(not SaveService.option("music", true), "stored value wins over default")
	SaveService._loaded = false
	SaveService._data = {}
	check(not SaveService.option("music", true), "survives a reload from disk")
	SaveService.wipe()


func test_best_splits_round_trip_and_delta_text() -> void:
	SaveService.wipe()
	check(SaveService.best_splits("TRK-01", "gt").is_empty(), "no splits before any record")
	SaveService.set_best_splits("TRK-01", "gt", [14756, 41200])
	SaveService._loaded = false
	SaveService._data = {}
	var got := SaveService.best_splits("TRK-01", "gt")
	check(got.size() == 2 and int(got[0]) == 14756 and int(got[1]) == 41200, "splits survive a reload (%s)" % str(got))
	check(SaveService.best_splits("TRK-01", "coupe").is_empty(), "other car has none")
	check(SaveService.format_delta(-214) == "-0.214", "faster shows minus")
	check(SaveService.format_delta(321) == "+0.321", "slower shows plus")
	check(SaveService.format_delta(0) == "+0.000", "equal shows +0.000")
	SaveService.wipe()


func test_clear_records_keeps_options() -> void:
	SaveService.wipe()
	SaveService.submit("TRK-01", "gt", 80000)
	SaveService.submit_drift("TRK-01", "gt", 1234)
	SaveService.set_best_splits("TRK-01", "gt", [1, 2])
	SaveService.set_number("rally_best_m", 1234)
	SaveService.set_option("music", false)
	SaveService.clear_records()
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.best_ms("TRK-01", "gt") == 0, "times gone")
	check(SaveService.best_drift("TRK-01", "gt") == 0, "drift scores gone")
	check(SaveService.best_splits("TRK-01", "gt").is_empty(), "checkpoint times gone")
	check(SaveService.number("rally_best_m", 0) == 0, "rally distance gone after reload")
	check(not SaveService.option("music", true), "options kept")
	SaveService.wipe()


func test_number_setting_defaults_then_persists() -> void:
	SaveService.wipe()
	check(SaveService.number("versus", 0) == 0, "default returned when unset")
	SaveService.set_number("versus", 2)
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.number("versus", 0) == 2, "survives a reload from disk")
	check(SaveService.option("music", true), "other options untouched")
	SaveService.wipe()
