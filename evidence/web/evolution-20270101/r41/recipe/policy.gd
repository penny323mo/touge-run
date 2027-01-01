extends SceneTree
## Replay saved display callback gaps through the real quality and retry path.
## These are counterfactual inputs, not engine deltas or measured performance.


func _initialize() -> void:
	if OS.get_environment("GUIA_TEST_PROFILE") != "isolated" or DisplayServer.get_name() != "headless":
		push_error("Requires a disposable headless profile")
		quit(2)
		return
	run.call_deferred()


func run() -> void:
	var root_in := OS.get_environment("TRACES")
	var report := OS.get_environment("OUT_JSON")
	if root_in.is_empty() or report.is_empty() or FileAccess.file_exists(report):
		quit(2)
		return
	SaveService.wipe()
	GameConfig.track_id = "TRK-02"
	GameConfig.car_id = "gt"
	GameConfig.set_mode_index(0)
	var race: Node3D = load("res://game/scenes/boot/main.tscn").instantiate()
	root.add_child(race)
	await physics_frame
	race.set_process(false)
	race.set("is_phone", true)
	var route: TrackPath = race.get("track_path")
	var clock: RaceDirector = race.get("director")
	var hud: Hud = race.get("hud")
	var results := {}
	for leg: String in ["a1", "b1", "b2", "a2", "a3", "b3", "b4", "a4"]:
		var raw := FileAccess.get_file_as_string(root_in.path_join(leg).path_join("twisk.json"))
		var item: Dictionary = JSON.parse_string(raw)
		var dt: Array = item.dt
		assert(item.race.phase == "FINISHED" and item.track == "TRK-17" and dt.size() > 10000)
		for policy: String in ["callback", "cap8"]:
			race.call("set_quality_low", false)
			SaveService.set_number(QualityLadder.AUTO_KEY, 0)
			hud.retry_button.pressed.emit()
			clock.start(route.length, 22.0, false)
			var events := []
			var prev_step := 0
			var prev_saved := 0
			var ms := 0.0
			for i in dt.size():
				var gap := float(dt[i]) * .001
				ms += float(dt[i])
				race.call("_auto_quality", {}, gap if policy == "callback" else minf(gap, 8.0 / 60.0))
				var live: int = race.get("_phone_step")
				var saved := SaveService.number(QualityLadder.AUTO_KEY, 0)
				if prev_step != live or prev_saved != saved:
					events.append({"i": i, "ms": ms, "live": live, "saved": saved})
				prev_step = live
				prev_saved = saved
			hud.retry_button.pressed.emit()
			results[leg + "/" + policy] = {"trace_frames": dt.size(), "changes": events,
				"restarted": race.get("_phone_step"), "saved": SaveService.number(QualityLadder.AUTO_KEY, 0)}
	var stream := FileAccess.open(report, FileAccess.WRITE)
	stream.store_string(JSON.stringify(results, "\t") + "\n")
	stream.close()
	race.queue_free()
	await process_frame
	print("DISPLAY POLICY scenarios ", results.size())
	quit(0)
