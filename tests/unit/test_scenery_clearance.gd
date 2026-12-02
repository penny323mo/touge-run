extends TestCase
## Every baked building on every course, both directions share one bake: no part of its footprint may
## stand on the road or the pavement (Penny 2026-11-18: buildings poking through the city road).

const CLEAR_M := 7.6          ## road half width (5.0) + barrier + pavement


static func corners(xf: Transform3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for sx: float in [-0.5, 0.0, 0.5]:
		for sz: float in [-0.5, 0.0, 0.5]:
			out.append(xf * Vector3(sx, 0.0, sz))
	return out


static func intrusions(def: Dictionary) -> Array:
	var key := TrackCatalog.file_key(def)
	var file := "res://game/assets/models/%s_buildings.res" % key
	if not ResourceLoader.exists(file):
		return []
	var tf := load(file) as TreeField
	var path := TrackCatalog.build_path(def)
	var bad: Array = []
	for i in tf.instance_count():
		var o := i * 12
		var t := tf.transforms
		var xf := Transform3D(Basis(Vector3(t[o], t[o + 1], t[o + 2]), Vector3(t[o + 3], t[o + 4], t[o + 5]), Vector3(t[o + 6], t[o + 7], t[o + 8])), Vector3(t[o + 9], t[o + 10], t[o + 11]))
		for p: Vector3 in corners(xf):
			var k := path.nearest_index(p)
			var q := path.positions[k]
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < CLEAR_M and absf(p.y - q.y) < 30.0:
				bad.append("%s building %d: %.1f m from the centreline at s=%.0f" % [def["id"], i, d, path.distance_at(k)])
				break
	return bad


func test_no_building_stands_on_any_road() -> void:
	var all_bad: Array = []
	for def: Dictionary in TrackCatalog.every():
		all_bad.append_array(intrusions(def))
	check(all_bad.is_empty(), "%d building(s) on the road: %s" % [all_bad.size(), str(all_bad.slice(0, 8))])


## Trees and bushes: their trunk / base point must be off the road surface (half width 3.5 m + kerb).
func test_no_tree_or_bush_grows_on_any_road() -> void:
	var bad: Array = []
	var counted := 0
	for def: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(def)
		var path := TrackCatalog.build_path(def)
		for kind: String in ["trees", "trees_b", "bushes"]:
			var file := "res://game/assets/models/%s_%s.res" % [key, kind]
			if not ResourceLoader.exists(file):
				continue
			var tf := load(file) as TreeField
			var t := tf.transforms
			for i in tf.instance_count():
				var o := i * 12
				var p := Vector3(t[o + 9], t[o + 10], t[o + 11])
				var k := path.nearest_index(p)
				var q := path.positions[k]
				counted += 1
				if Vector2(p.x - q.x, p.z - q.z).length() < 4.4 and absf(p.y - q.y) < 6.0:
					bad.append("%s %s %d at s=%.0f" % [def["id"], kind, i, path.distance_at(k)])
	check(bad.is_empty(), "%d of %d plants on the road: %s" % [bad.size(), counted, str(bad.slice(0, 8))])


func test_tight_corners_get_brake_boards() -> void:
	for id: String in ["TRK-01", "TRK-03", "TRK-05"]:
		var n := TrackBuilder.brake_corners(TrackCatalog.build_path(TrackCatalog.get_def(id))).size()
		check(n >= 2, "%s: brake boards before several corners (%d)" % [id, n])


## Review 2026-11-18 (B139): every board stood on the corner's inside. The outside is the side away from
## the bend's centre (the circle through three points of the corner), checked on every course, with
## left and right corners both present.
func test_brake_boards_stand_on_the_outside() -> void:
	var lefts := 0
	var rights := 0
	var bad: Array = []
	for def: Dictionary in TrackCatalog.all():
		var path := TrackCatalog.build_path(def)
		var step := int(8.0 / TrackPath.DS)
		for bc: Vector2i in TrackBuilder.brake_corners(path):
			var ci := bc.x
			if ci + 2 * step >= path.count():
				continue
			var a := Vector2(path.positions[ci].x, path.positions[ci].z)
			var b := Vector2(path.positions[ci + step].x, path.positions[ci + step].z)
			var c := Vector2(path.positions[ci + 2 * step].x, path.positions[ci + 2 * step].z)
			# circumcentre of a, b, c
			var d := 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
			if absf(d) < 1e-6:
				continue
			var ux := (a.length_squared() * (b.y - c.y) + b.length_squared() * (c.y - a.y) + c.length_squared() * (a.y - b.y)) / d
			var uy := (a.length_squared() * (c.x - b.x) + b.length_squared() * (a.x - c.x) + c.length_squared() * (b.x - a.x)) / d
			var to_centre := Vector3(ux, 0.0, uy) - Vector3(a.x, 0.0, a.y)
			var side := TrackBuilder.brake_board_side(path, ci)
			if to_centre.dot(path.right(ci)) > 0.0:
				rights += 1                      # the centre is on the right: a right-hander
			else:
				lefts += 1
			if to_centre.dot(path.right(ci) * side) >= 0.0:
				bad.append("%s s=%.0f" % [def["id"], path.distance_at(ci)])
	check(bad.is_empty(), "boards on the inside: %s" % str(bad))
	check(lefts >= 2 and rights >= 2, "both left (%d) and right (%d) corners checked" % [lefts, rights])


## Review 2026-11-23: the chevron boards stood on the corner's inside (the same sign slip as the brake
## boards). Every chevron must be on the outside of the bend it marks, on every course.
func test_chevrons_face_the_approach_in_both_directions() -> void:
	var counts := {}
	for def: Dictionary in TrackCatalog.every():
		var radius := TrackBuilder.chevron_radius(TrackTheme.get_theme(def.theme))
		for rev: bool in [false, true]:
			var path := TrackCatalog.build_path(def, rev)
			var course := TrackCatalog.reversed_def(def, path.length) if rev else def
			var n := 0
			for boards: Array in TrackBuilder.chevron_places(path, radius, course).values():
				for xf: Transform3D in boards:
					n += 1
					var i := path.nearest_index(xf.origin)
					var s := path.distance_at(i)
					var toward := path.positions[path.index_at(s - 35)] - xf.origin
					check(xf.basis.z.dot(toward.normalized()) > 0.94 and not TrackCatalog.in_tunnel(course, s, 6.0), "%s sign at %.1f m faces the approach and clears tunnel portals" % [def.id, s])
			counts[TrackCatalog.run_key(def, rev)] = n
			check(n > 0, "%s has bend guidance" % TrackCatalog.run_key(def, rev))
	note("snow descent forward / reverse: %d / %d boards; long midnight forward / reverse: %d / %d" % [counts["TRK-14"], counts["TRK-14-REV"], counts["TRK-07L"], counts["TRK-07L-REV"]])


func test_chevrons_stand_on_the_outside() -> void:
	var bad: Array = []
	var n := 0
	for def: Dictionary in TrackCatalog.all():
		var path := TrackCatalog.build_path(def)
		var groups := TrackBuilder.chevron_places(path, 40.0)
		for dir: float in groups:
			for xf: Transform3D in groups[dir]:
				var i := path.nearest_index(xf.origin)
				var lat := (xf.origin - path.positions[i]).dot(path.right(i))
				n += 1
				# outside, and the arrows toward the inside (the board faces back across the road, so
				# the shader's dir is mirrored: checked on screen 2026-11-23, a left-hander's board on
				# the right reads "<<" with dir +1)
				# the local turn, from the road's own direction either side of the board
				var turn_left := path.forward(maxi(i - 3, 0)).cross(path.forward(mini(i + 3, path.count() - 1))).y > 0.0
				if signf(lat) != (1.0 if turn_left else -1.0) or dir != signf(lat):
					bad.append("%s s=%.0f" % [def["id"], path.distance_at(i)])
	check(n > 50 and bad.is_empty(), "%d chevrons, on the inside: %s" % [n, str(bad.slice(0, 8))])


## Corner landmarks (2026-11-23): every non-city course has them, each one is off every road on the
## course (a hairpin's other leg included), and neighbouring corners do not get the same kind.
func test_corner_landmarks_clear_of_every_road() -> void:
	var bad: Array = []
	var total := 0
	for def: Dictionary in TrackCatalog.all():
		if bool((TrackTheme.get_theme(def["theme"])["bake"] as Dictionary).get("buildings", false)):
			continue
		var path := TrackCatalog.build_path(def)
		var places := TrackBuilder.landmark_places(path)
		if TrackBuilder.brake_corners(path).size() >= 3 and places.size() < 3:
			bad.append("%s: only %d landmarks" % [def["id"], places.size()])
		for k in places.size():
			var lm: Dictionary = places[k]
			var i := int(lm["i"])
			total += 1
			if k > 0 and int(places[k - 1]["kind"]) == int(lm["kind"]):
				bad.append("%s s=%.0f: same kind as the corner before" % [def["id"], path.distance_at(i)])
			# the landmark's footprint: from its front edge to its back (shrine 2.5 m deep), 1.6 m either side
			for depth: float in [-0.4, 0.8, 2.6]:
				for along: float in [-1.6, 0.0, 1.6]:
					var p := path.positions[i] + path.right(i) * float(lm["side"]) * (float(lm["lat"]) + depth) + path.forward(i) * along
					var j := path.nearest_index(p)
					var d := Vector2(p.x - path.positions[j].x, p.z - path.positions[j].z).length()
					if d < TrackBuilder.RAIL_OFFSET + 0.4 and absf(p.y - path.positions[j].y) < 6.0:
						bad.append("%s s=%.0f kind %d: %.1f m from the road at s=%.0f" % [def["id"], path.distance_at(i), lm["kind"], d, path.distance_at(j)])
	check(total > 20 and bad.is_empty(), "%d landmarks; problems: %s" % [total, str(bad.slice(0, 8))])
