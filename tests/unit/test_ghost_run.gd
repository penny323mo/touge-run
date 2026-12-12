extends TestCase


func test_record_at_fixed_rate_and_interpolate() -> void:
	var g := GhostRun.new()
	for i in 121:
		var t := i / 60.0
		g.record(t, Vector3(t * 10.0, 0, 0), t)
	check(g.count() == 21, "21 samples for 2 s at 10 Hz (got %d)" % g.count())
	var s := g.sample(0.55)
	check(absf((s["pos"] as Vector3).x - 5.5) < 0.2, "interpolated x ~5.5 (got %.2f)" % (s["pos"] as Vector3).x)
	check(absf((g.sample(99.0)["pos"] as Vector3).x - 20.0) < 0.2, "clamps at the end")
	check(GhostRun.new().sample(1.0).is_empty(), "empty run gives no pose")


func test_heading_interpolates_across_wrap() -> void:
	var g := GhostRun.new()
	g.record(0.0, Vector3.ZERO, PI - 0.1)
	g.record(0.1, Vector3.ZERO, -PI + 0.1)
	var h: float = g.sample(0.05)["heading"]
	check(absf(absf(h) - PI) < 0.02, "takes the short way round (got %.3f)" % h)


func test_save_and_load_round_trip() -> void:
	var g := GhostRun.new()
	for i in 50:
		g.record(i * 0.1, Vector3(i, 2.0, -i), 0.01 * i)
	check(g.save("UNIT|fwd", "gt"), "saved")
	var l := GhostRun.load_run("UNIT|fwd", "gt")
	check(l != null and l.count() == 50, "loaded 50 samples")
	if l != null:
		check((l.sample(4.9)["pos"] as Vector3).distance_to(Vector3(49, 2, -49)) < 0.01, "last sample intact")
	GhostRun.wipe("UNIT|fwd", "gt")
	check(GhostRun.load_run("UNIT|fwd", "gt") == null, "wiped")


func test_wipe_all_removes_every_saved_ghost() -> void:
	GhostRun.wipe_all()
	var g := GhostRun.new()
	for i in 30:
		g.record(i * 0.1, Vector3(i, 0, 0), 0.0)
	check(g.save("TRK-05-REV", "muscle") and g.save("TRK-01", "gt"), "two ghosts saved")
	check(GhostRun.load_run("TRK-05-REV", "muscle") != null, "saved ghost loads")
	check(GhostRun.wipe_all() == 2, "both files removed")
	check(GhostRun.load_run("TRK-05-REV", "muscle") == null and GhostRun.load_run("TRK-01", "gt") == null, "nothing left to load")
	check(GhostRun.wipe_all() == 0, "second call finds nothing")


func test_wipe_includes_previously_saved_traffic_ghosts() -> void:
	var g := GhostRun.new()
	g.record(0.0, Vector3.ZERO, 0.0)
	check(g.save("TRK-02-TRF", "gt"), "legacy traffic file seeded")
	GhostRun.wipe_all()
	check(GhostRun.load_run("TRK-02-TRF", "gt") == null, "clear removes legacy traffic ghosts")
	GhostRun.wipe("TRK-02-TRF", "gt")
