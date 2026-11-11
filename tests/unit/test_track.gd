extends TestCase
## TRK-01 centreline spec checks (Master Plan §6.2).


func test_trk01_meets_layout_spec() -> void:
	var p := Trk01.build()
	var corners := 0
	var hairpins := 0
	var longest_straight := 0.0
	for seg: Array in Trk01.SEGMENTS:
		if seg[0] == "S":
			longest_straight = maxf(longest_straight, seg[1])
		else:
			corners += 1
			if float(seg[2]) >= 170.0:
				hairpins += 1
	var drop := p.positions[0].y - p.positions[p.count() - 1].y
	note("length %.0f m, corners %d, hairpins %d, longest straight %.0f m, drop %.1f m" % [p.length, corners, hairpins, longest_straight, drop])
	check(p.length >= 1800.0 and p.length <= 2300.0, "length 1.8–2.3 km")
	check(corners >= 12, "≥12 corners")
	check(hairpins >= 3, "≥3 hairpins")
	check(longest_straight >= 200.0, "≥1 long straight")
	check(drop > 50.0, "clear elevation change")
	check(Trk01.ROAD_WIDTH == 7.0, "road width 7 m")


func test_trk01_does_not_cross_itself() -> void:
	var p := Trk01.build()
	var min_sep := INF
	for i in range(0, p.count(), 2):
		for j in range(i + 40, p.count(), 2):
			min_sep = minf(min_sep, Vector2(p.positions[i].x - p.positions[j].x, p.positions[i].z - p.positions[j].z).length())
	note("min separation %.1f m" % min_sep)
	check(min_sep >= 24.0, "non-adjacent road sections ≥24 m apart (verge 12 m each side)")


func test_grade_is_smooth_and_drivable() -> void:
	var p := Trk01.build()
	var max_grade := 0.0
	var max_dgrade := 0.0
	var prev := 0.0
	for i in p.count() - 1:
		var a := p.positions[i]
		var b := p.positions[i + 1]
		var g := (b.y - a.y) / Vector2(b.x - a.x, b.z - a.z).length()
		max_grade = maxf(max_grade, absf(g))
		if i > 0:
			max_dgrade = maxf(max_dgrade, absf(g - prev))
		prev = g
	note("max grade %.1f%%, max grade change per 2 m %.2f%%" % [max_grade * 100.0, max_dgrade * 100.0])
	check(max_grade <= 0.10, "grade ≤10%")
	check(max_dgrade <= 0.004, "no sharp crests/dips")


func test_bake_matches_centreline() -> void:
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/assets/models/trk01_bake.json"))
	check(info is Dictionary, "bake info present")
	if info is Dictionary:
		check(info.get("segments_hash", "") == str(Trk01.SEGMENTS).sha256_text(), "baked terrain is from the current centreline (re-run tools/bake_trk01.gd)")
