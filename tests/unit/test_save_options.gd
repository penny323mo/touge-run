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


func test_expanded_garage_times_do_not_overwrite_classic_records() -> void:
	SaveService.wipe()
	SaveService.save_result("TRK-15", "gt", 200000, 1250, [57000, 125000])
	var next_ms := 195000
	for car: Dictionary in CarCatalog.expansion():
		var result := SaveService.save_result("TRK-15", car.id, next_ms, 0, [50000, 115000])
		check(result.ok and result.time, car.id + " separate personal best")
		next_ms -= 1000
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.best_ms("TRK-15", "gt") == 200000 and SaveService.best_drift("TRK-15", "gt") == 1250,
		"faster models leave the original GT records intact")
	check(int(SaveService.best_splits("TRK-15", "gt")[0]) == 57000, "GT sectors still belong to the GT")
	next_ms = 195000
	for car: Dictionary in CarCatalog.expansion():
		check(SaveService.best_ms("TRK-15", car.id) == next_ms, car.id + " has a unique key after reload")
		next_ms -= 1000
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


func test_record_write_failure_preserves_previous_data() -> void:
	SaveService.wipe()
	SaveService.submit("TRK-01", "gt", 89000)
	SaveService.submit_drift("TRK-01", "gt", 22)
	var original := SaveService.PATH
	SaveService.PATH = original + "/unwritable.json"
	check(not SaveService.submit("TRK-01", "gt", 81000), "no false time record")
	check(not SaveService.submit_drift("TRK-01", "gt", 100), "no false drift record")
	check(SaveService.best_ms("TRK-01", "gt") == 89000 and SaveService.best_drift("TRK-01", "gt") == 22, "failed writes preserve cache")
	SaveService.PATH = original
	SaveService.set_option("music", true)
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.best_ms("TRK-01", "gt") == 89000, "later options cannot publish a rejected time")
	SaveService.wipe()


func test_replay_and_splits_switch_only_with_the_complete_record() -> void:
	SaveService.wipe()
	var key := "probe"
	var ghost := GhostRun.new()
	ghost.record(0.0, Vector3.ZERO, 0.0)
	var first := SaveService.save_result(key, "gt", 90000, 70, [30000, 60000], 90000, ghost, {"1": {"ms": 4000}})
	check(first.time and first.drift, "initial record bundle")
	ghost.record(0.1, Vector3.ONE, 0.0)
	var path := SaveService.PATH
	SaveService.PATH = path + "/blocked.json"
	var failed := SaveService.save_result(key, "gt", 84000, 81, [29000, 54000], 82000, ghost)
	SaveService.PATH = path
	check(not failed.ok and not failed.time and not failed.drift, "rejected the entire replacement")
	SaveService._data = {}
	SaveService._loaded = false
	check(GhostRun.load_run(key, "gt").count() == 1 and SaveService.best_ms(key, "gt") == 90000, "old replay and time survive")
	check(SaveService.best_splits(key, "gt")[0] == 30000 and SaveService.corners(key, "gt")["1"].ms == 4000, "old timing data survive")
	var retried := SaveService.save_result(key, "gt", 84000, 81, [29000, 54000], 82000, ghost)
	check(retried.time and retried.drift and GhostRun.load_run(key, "gt").count() == 2 and SaveService.best_elapsed(key, "gt") == 82000, "retry promotes the complete new run")
	GhostRun.wipe(key, "gt")
	SaveService.wipe()


func test_link_record_can_improve_without_replacing_any_lap_data() -> void:
	SaveService.wipe()
	var key := "probe"
	var ghost := GhostRun.new()
	ghost.record(0.0, Vector3.ZERO, 0.0)
	SaveService.save_result(key, "gt", 81000, 56, [25000, 53000], 81000, ghost, {"2":{"ms": 2401}})
	check(SaveService.best_link(key, "gt") == 0, "legacy saves have no linked corners")
	var old_slot := SaveService.replay_slot(key, "gt")
	ghost.record(0.1, Vector3.ONE, 0.1)
	var improved := SaveService.save_result(key, "gt", 90000, 32, [], 90000, ghost, {}, 4)
	check(improved.link and not improved.time and not improved.drift, "improve links on slower lap")
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.best_link(key, "gt") == 4 and SaveService.best_ms(key, "gt") == 81000, "separate PB on disk")
	check(SaveService.best_link(key + "-REV", "gt") == 0 and SaveService.best_link(key, "tofu") == 0, "key includes direction and car")
	check(SaveService.corners(key, "gt")["2"].ms == 2401 and SaveService.best_splits(key, "gt")[1] == 53000, "no replacement timing")
	check(SaveService.replay_slot(key, "gt") == old_slot and GhostRun.load_run(key, "gt").count() == 1, "no replacement ghost")
	var original := SaveService.PATH
	SaveService.PATH += "/not-a-folder"
	var failed := SaveService.save_result(key, "gt", 80000, 66, [], 80000, ghost, {}, 5)
	SaveService.PATH = original
	check(not failed.ok and not failed.link and not failed.time and not failed.drift, "whole candidate refused")
	check(SaveService.best_link(key, "gt") == 4 and GhostRun.load_run(key, "gt").count() == 1, "no phantom link")
	var retry := SaveService.save_result(key, "gt", 80000, 66, [], 80000, ghost, {}, 5)
	check(retry.link and retry.time and retry.drift and SaveService.best_link(key, "gt") == 5, "whole bundle made visible on retry")
	check(not SaveService.save_result(key, "gt", 0, 0, [], 0, null, {}, 6).link, "no time cannot set a streak")
	SaveService._data.links = "broken"
	check(SaveService.best_link(key, "gt") == 0, "missing or invalid group is safe")
	SaveService.save_result(key, "gt", 82000, 0, [], 0, null, {}, 2)
	check(SaveService.best_link(key, "gt") == 2, "repair on a subsequent valid run")
	SaveService.set_option("corner_feedback", false)
	check(SaveService.clear_records() and SaveService.best_link(key, "gt") == 0, "clear covers link records")
	check(not SaveService.option("corner_feedback", true), "clearing records keeps preferences")
	GhostRun.wipe(key, "gt")
	SaveService.wipe()


func test_driver_liveries_preserve_existing_paint_and_results() -> void:
	SaveService.wipe()
	var coupe := CarCatalog.get_def("coupe")
	var sedan := CarCatalog.get_def("sedan")
	SaveService.set_number("paint_coupe", 2)
	SaveService.submit("TRK-01", "coupe", 83115)
	var before := SaveService._data.duplicate(true)
	check(not CarCatalog.player_look(coupe).livery, "existing custom paint stays plain")
	check(CarCatalog.player_look(sedan).livery, "factory colour can preview its team graphics")
	check(SaveService._data == before, "looking does not rewrite the old profile")
	check(not CarCatalog.look(sedan, 0).get("livery", false), "rivals use their own look")
	for id: String in ["gt", "tofu", "unknown", "../not-a-car"]:
		check(not CarCatalog.livery_enabled(id), id + " no additional graphics")
	CarCatalog.set_paint_index("coupe", 0)
	CarCatalog.set_paint_index("sedan", 3)
	check(not CarCatalog.player_look(coupe).livery and CarCatalog.player_look(sedan).livery, "changing paint retains both prior choices")
	check(SaveService.set_option("livery_sedan", false), "choose plain")
	check(SaveService.set_option("livery_coupe", true), "choose graphics")
	SaveService._loaded = false
	SaveService._data = {}
	check(CarCatalog.player_look(coupe).livery and not CarCatalog.player_look(sedan).livery, "livery saved per car")
	check(CarCatalog.paint_index("sedan") == 3 and CarCatalog.paint_index("coupe") == 0, "colours remain independent")
	check(SaveService.best_ms("TRK-01", "coupe") == 83115, "personal record survives")
	SaveService.wipe()


func test_traffic_bests_survive_a_slower_clock_and_failed_write() -> void:
	SaveService.wipe()
	const KEY := "TRK-01-TRF"
	var none := Vector2i.ZERO
	SaveService.set_option("music", false)
	SaveService.save_result(KEY, "gt", 90602, 52, [28000,61000], 90602)
	check(SaveService.best_passes(KEY, "gt") == none, "earlier saves have no made-up streaks")
	var first := SaveService.save_result(KEY, "gt", 93000, 14, [], 93000, null, {}, 0, Vector2i(5, 1))
	check(first.ok and not first.time and SaveService.best_passes(KEY, "gt") == Vector2i(5, 1), "slower drive still establishes a clean personal best")
	SaveService.save_result(KEY, "gt", 94000, 14, [], 94000, null, {}, 0, Vector2i(2, 2))
	SaveService._loaded = false
	SaveService._data = {}
	check(SaveService.best_passes(KEY, "gt") == Vector2i(5, 2), "separate clean and close bests on disk")
	check(SaveService.best_ms(KEY, "gt") == 90602 and SaveService.best_splits(KEY, "gt")[1] == 61000, "slow drive leaves reference sectors alone")
	for k: String in ["TRK-01", "TRK-01-REV-TRF", "TRK-02-TRF"]:
		check(SaveService.best_passes(k, "gt") == none, "different key " + k)
	check(SaveService.best_passes(KEY, "tofu") == none, "car isolation")
	SaveService.save_result(KEY, "gt", 0, 0, [], 0, null, {}, 0, Vector2i(9, 3))
	SaveService.save_result("TRK-01", "gt", 79000, 0, [], 79000, null, {}, 0, Vector2i(9, 3))
	check(SaveService.best_passes(KEY, "gt") == Vector2i(5, 2) and not SaveService._data.passes.has("TRK-01|gt"), "only positive traffic results can set a record")
	var original := SaveService.PATH
	SaveService.PATH += "/not-a-folder"
	var failed := SaveService.save_result(KEY, "gt", 89000, 60, [27000,60000], 89000, null, {}, 0, Vector2i(6, 3))
	SaveService.PATH = original
	check(not failed.ok and SaveService.best_passes(KEY, "gt") == Vector2i(5, 2) and SaveService.best_ms(KEY, "gt") == 90602, "atomic failure")
	var retry := SaveService.save_result(KEY, "gt", 89000, 60, [27000,60000], 89000, null, {}, 0, Vector2i(6, 3))
	check(retry.ok and retry.time and SaveService.best_passes(KEY, "gt") == Vector2i(6, 3), "retry publishes the stored result together")
	for invalid in [0, "str", null, {}, {"clean": 2, "close": 5}, {"clean": 3.25, "close": 1}, {"clean": -1, "close": 0}]:
		SaveService._data.passes[KEY + "|gt"] = invalid
		check(SaveService.best_passes(KEY, "gt") == none, "invalid data has no badge")
	SaveService._data.passes = "broken"
	SaveService.save_result(KEY, "gt", 95000, 60, [], 95000, null, {}, 0, Vector2i(4, 1))
	check(SaveService.best_passes(KEY, "gt") == Vector2i(4, 1), "repair malformed section")
	check(SaveService.clear_records() and SaveService.best_passes(KEY, "gt") == none and not SaveService.option("music", true), "clear includes both streaks and respects options")
	SaveService.wipe()


func test_legacy_per_pedal_transparency_and_independent_master() -> void:
	SaveService.wipe()
	check(TouchControls.saved_fade() == 75, "idle background visible by default")
	SaveService.set_number("pedal_drift_alpha", 3)
	check(TouchControls.saved_fade() == 0, "legacy adjusted layout stays at original contrast")
	var layout := PedalLayout.new()
	layout.load_saved()
	SaveService.set_number(TouchControls.FADE_KEY, 65)
	layout.sizes.y = 6
	check(layout.save(), "local adjustment saves")
	SaveService._loaded = false
	layout.load_saved()
	check(TouchControls.saved_fade() == 65 and layout.alphas.z == 3 and layout.sizes.y == 6, "master and old per-key trim are independent")
	SaveService.wipe()
	layout = PedalLayout.new()
	layout.alphas.x = 1
	check(layout.save() and TouchControls.saved_fade() == 75, "first new fine adjustment preserves effective master")
	SaveService.wipe()
