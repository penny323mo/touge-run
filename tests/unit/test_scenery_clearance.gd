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


func test_panel_clearance_in_both_directions() -> void:
	var panels := 0
	for course: Dictionary in TrackCatalog.every():
		var canonical := TrackCatalog.build_path(course)
		var poles := PackedVector3Array()
		for j: int in PassScenery.posts(course, canonical):
			poles.append(PassScenery.anchor(canonical, j).origin)
		for rev: bool in [false, true]:
			var path := canonical.reversed() if rev else canonical
			var def := TrackCatalog.reversed_def(course, path.length) if rev else course
			var radius := TrackBuilder.chevron_radius(TrackTheme.get_theme(course.theme))
			var track := Node3D.new()
			var signs := TrackBuilder.SignVerge.new()
			TrackBuilder._chevrons(track, path, radius, def, signs)
			var mesh := (track.get_node("Chevrons") as MultiMeshInstance3D).multimesh.mesh as QuadMesh
			var clear := true
			for group: Array in TrackBuilder.chevron_places(path, radius, def).values():
				for board: Transform3D in group:
					panels += 1
					var i := path.nearest_index(board.origin)
					var lateral := absf((board.origin - path.positions[i]).dot(path.right(i)))
					var extent := absf(path.right(i).dot(board.basis.x)) * mesh.size.x * 0.5
					clear = clear and lateral - extent > TrackBuilder.RAIL_OFFSET and lateral + extent < 5.72
					clear = clear and signs.clearance(board.origin) < 0.001
			for pole: Vector3 in poles:
				clear = clear and signs.clearance(pole) > mesh.size.x * 0.5 + 0.16
			check(clear, "%s signs clear rail, bank and feeder shafts" % TrackCatalog.run_key(course, rev))
			track.free()
	note("%d direction panels, forward and reverse" % panels)


func test_sign_verge_preserves_roots_and_distant_plants() -> void:
	var signs := TrackBuilder.SignVerge.new()
	var board := Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-6.1, 1.75, -0.1))
	signs.reserve(board)
	var bush := Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.4, 0.0, 0.2))
	var short := signs.trim(bush)
	check(short.origin == bush.origin and short.basis.y.length() < 0.4, "low cover at the same root across grid boundaries")
	for offset: Vector3 in [Vector3.UP * 10.0, Vector3.BACK * 6.0, Vector3.LEFT * 14.0]:
		var remote := bush.translated(offset)
		check(signs.trim(remote) == remote, "another level, distant verge or behind the panel stays intact")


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
				# the right reads "<" with dir +1)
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


func test_crown_map_places_the_cover_at_the_actual_tree() -> void:
	var tree := TreeField.new()
	tree.mesh = (load("res://game/assets/models/trk01_trees.res") as TreeField).mesh
	tree.transforms = PackedFloat32Array([0.0, 0.0, -0.5, 0.0, 0.48, 0.0, 0.5, 0.0, 0.0, 10.0, 70.0, -20.0])
	var projection := Vector3(-256.0, -256.0, 1.0 / Landscape.MAP_SIZE)
	var mask := Landscape.crown_map([tree], projection).get_image()
	check(mask != null and mask.get_width() == 512 and mask.has_mipmaps(), "bounded filtered canopy texture")
	if mask != null and not mask.is_empty():
		check(mask.get_pixel(266, 236).r > 0.85, "tree rooted at (10,-20) covers its centre")
		check(mask.get_pixel(266, 276).r < 0.01, "opposite side of the road stays open")


func test_grass_window_crosses_negative_cells_and_teleports() -> void:
	var data := TreeField.new()
	for x: float in [-65.0, -0.2, 0.1, 33.0, 67.0, 420.0]:
		data.transforms.append_array([1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, x, 2.5, 0.0])
		data.colors.append(Color.WHITE)
	var grass := VergeGrass.new()
	grass.setup(data, TrackTheme.get_theme("mountain"))
	check(grass.process_mode == Node.PROCESS_MODE_PAUSABLE, "the overhead loading camera cannot replace the grass patch while paused")
	check(grass.multimesh.visible_instance_count > 0, "at least one grass patch is visible before the first process tick for lighting warm-up")
	check(is_equal_approx(data.transform_at(1).origin.x, -0.2), "baked transform survives selection")
	check(VergeGrass.cell_of(Vector3(-0.2, 0, 0)).x == -1, "negative positions floor away from zero")
	grass.select_near(Vector3.ZERO)
	check(grass.multimesh.visible_instance_count == 3, "only adjacent cells selected")
	grass.select_near(Vector3(420, 0, 0))
	check(grass.multimesh.visible_instance_count == 1, "respawn discards the old batch")
	grass.select_near(Vector3(-200, 0, 0))
	check(grass.multimesh.visible_instance_count == 0, "no stale blades in a clearing")
	check(grass.multimesh.mesh.get_faces().size() == 3 * VergeGrass.BLADES, "one triangle per blade")
	grass.free()


func test_backdrop_closes_at_the_seam_and_reuses_one_surface() -> void:
	for coast: bool in [false, true]:
		var mesh := Landscape.ranges(Vector3.ZERO, 1500.0, 0.8, 10, coast)
		var rings := 1 if coast else 3
		check(mesh.get_surface_count() == 1, "all ranges in one draw batch")
		var data := mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var rows := floori(float(positions.size()) / (rings * Landscape.SEGMENTS))
		check(rows >= 7 and rows <= 9, "model six to eight slopes between the horizon and crest")
		check(indices.size() == Landscape.SEGMENTS * 6 * rings * (rows - 1), "limited triangle count")
		if rows < 7:
			continue
		var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
		var highest := -INF
		var lowest := INF
		for layer in rings:
			var start := layer * Landscape.SEGMENTS * rows
			var last := start + (Landscape.SEGMENTS - 1) * rows
			var seam := (layer + 1) * Landscape.SEGMENTS * 6 * (rows - 1) - (rows - 1) * 6
			for j in rows - 1:
				var join := PackedInt32Array([last+j, start+j, last+j+1, start+j, start+j+1, last+j+1])
				check(indices.slice(seam + j * 6, seam + j * 6 + 6) == join, "sealed between each pair of contours")
			var left := 0
			var right := 0
			var rising := 0
			for i in Landscape.SEGMENTS:
				var a := start + i * rows
				var base := positions[a]
				var crest := positions[a + rows - 1]
				var depth := Vector2(crest.x, crest.z).length() - Vector2(base.x, base.z).length()
				highest = maxf(highest, crest.y)
				lowest = minf(lowest, crest.y)
				if depth > 170.0 and crest.y > base.y:
					rising += 1
				for row in range(1, rows - 1):
					var n := normals[a + row]
					var tangent := Vector3(-base.z, 0.0, base.x).normalized()
					if n.y > 0.0 and n.dot(tangent) > 0.15:
						left += 1
					if n.y > 0.0 and n.dot(tangent) < -0.15:
						right += 1
			check(rising == Landscape.SEGMENTS, "all faces have horizontal depth, no vertical curtain")
			check(mini(left, right) > 40, "lateral relief lights both sides of the foothills")
		if coast:
			check(highest > 15.0 and lowest < -15.0, "water shows between opposing headlands")


func test_hillside_silhouette_is_not_a_stack_of_boxes() -> void:
	var world := Node3D.new()
	var bounds := AABB(Vector3(-440, -44, -475), Vector3(880, 110, 950))
	Landscape._valley(world, bounds, TrackTheme.with_conditions("coast", "day", ""), 5471)
	var district := world.get_node("Valley")
	check(district.has_node("Quay"), "a physical shore below the waterfront")
	var profiles := {}
	var triangles := 0
	var count := 0
	for child: Node in district.get_children():
		if not child is MultiMeshInstance3D:
			continue
		var batch: MultiMesh = child.multimesh
		var m := batch.mesh
		check(m is ArrayMesh and m.get_surface_count() == 1, "compact skyline profile")
		var faces: PackedInt32Array = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		triangles += batch.instance_count * (faces.size() / 3)
		count += batch.instance_count
		var normals: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var levels := {}
		var angled := false
		for p: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			levels[roundi(p.y * 1000.0)] = true
		for n in normals:
			if n.abs()[n.abs().max_axis_index()] < 0.98:
				angled = true
		check(levels.size() >= 4 and angled, "architectural silhouette including inclined or curved surfaces")
		profiles[m.resource_name] = true
	# The headless rendering server returns identity transforms for MultiMesh.
	# Check the same input poses that feed set_instance_transform instead.
	for group in Landscape.harbour_layout(bounds, 5471, 16.0):
		for item: Dictionary in group:
			var xf: Transform3D = item.pose
			var p := xf.origin - bounds.get_center()
			var clearance := Vector2(p.x, p.z).length() - xf.basis.x.length()
			check(clearance > 0.5 * Vector2(bounds.size.x, bounds.size.z).length() + 150.0, "beyond the driving envelope")
	check(profiles.size() >= 4 and profiles.size() <= 6, "several genuinely different skyline profiles")
	check(count >= 45 and triangles <= 11500, "bounded horizon detail without a sparse skyline")
	world.free()


func test_districts_use_real_profiles_inside_each_surveyed_lot() -> void:
	var examined := {}
	for key: String in ["trk04", "trk04l", "trk10"]:
		var field := load("res://game/assets/models/%s_buildings.res" % key) as TreeField
		var world := Node3D.new()
		var track := TrackCatalog.get_def(key.to_upper().insert(3, "-"))
		TrackBuilder._baked(world, key, TrackTheme.with_conditions("city", "day", ""), TrackCatalog.build_path(track))
		var district := world.get_node("Buildings")
		var floors := 0
		var towers := 0
		var count := 0
		for batch: Node in district.get_children():
			if not batch is MultiMeshInstance3D:
				continue
			var mm: MultiMesh = batch.multimesh
			count += mm.instance_count
			check(mm.mesh is ArrayMesh and mm.mesh.get_surface_count() == 1, "one instanced surface per profile")
			var kind := String(mm.mesh.resource_name)
			if kind.begins_with("street_"):
				floors += 1
			if kind.begins_with("tower_"):
				towers += 1
			if examined.has(kind):
				continue
			examined[kind] = true
			var data := mm.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
			var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var inset := false
			var soffit := false
			var contained := true
			for n in vertices.size():
				var v := vertices[n].abs()
				contained = contained and v[v.max_axis_index()] <= 0.501
				inset = inset or (maxf(v.x, v.z) < 0.47 and absf(normals[n].y) < 0.5)
				soffit = soffit or (normals[n].y < -0.9 and v.y < 0.48)
			check(contained and inset and faces.size() >= 90, "visible relief inside footprint " + kind)
			if kind.begins_with("street_"):
				check(soffit, "underside visible at street level " + kind)
		var survey := load("res://game/assets/models/%s_street.res" % key) as StreetSurvey
		check(count == field.instance_count() + survey.infill.instance_count(), key + " every building and plant room accounted for")
		check(floors >= 3 and towers >= 3, key + " multiple street and tower silhouettes without a box proxy")
		world.free()


func test_city_ground_contact_sun_and_reflectors_come_from_one_survey() -> void:
	for key: String in ["trk04", "trk04l", "trk10"]:
		var base := "res://game/assets/models/%s_" % key
		if not ResourceLoader.exists(base + "street.res"):
			check(false, "missing street survey " + key)
			continue
		var survey := load(base + "street.res")
		var annex: TreeField = survey.infill
		var buildings := load(base + "buildings.res") as TreeField
		check(annex.instance_count() >= 40, "continuous side streets " + key)
		var route := TrackCatalog.get_def(key.to_upper().insert(3, "-"))
		var path := TrackCatalog.build_path(route)
		var pavement: Image = survey.pavement
		var roofs: Image = survey.roofs
		check(pavement.get_size() == roofs.get_size() * 2 and pavement.get_height() < 4096, "survey dimensions")
		var transform: Vector4 = survey.uv
		var n := 0
		var planted := 0
		var morning := 0
		var afternoon := 0
		var contact := 0
		for i in range(0, path.count(), 3):
			for side: float in [-1.0, 1.0]:
				var pt := path.positions[i] + path.right(i) * 7.5 * side
				var texel := Vector2i(Vector2((pt.x-transform.x)*transform.z, (pt.z-transform.y)*transform.w) * Vector2(pavement.get_size()))
				var f := pavement.get_pixelv(texel)
				contact += int(f.r > 0.05)
				afternoon += int(f.b > f.a + 0.1)
				morning += int(f.a > f.b + 0.1)
				n += 1
		for j in annex.instance_count():
			var p := annex.transform_at(j).origin
			var uv := Vector2((p.x-transform.x)*transform.z, (p.z-transform.y)*transform.w)
			var pixel := roofs.get_pixelv(Vector2i(uv * Vector2(roofs.get_size())))
			planted += int(pixel.r * 200.0 > p.y)
		check(contact > 0 and morning > 0 and afternoon > 0 and contact < n, key + " time-local shadows and contact")
		check(planted == annex.instance_count(), "reflections cover infill footprints")
		for weather: String in ["", "rain"]:
			var world := Node3D.new()
			var theme := TrackTheme.with_conditions("city", "dawn", weather)
			TrackBuilder._road(world, path, 3.5, theme)
			TrackBuilder._baked(world, key, theme, path)
			var ground: ShaderMaterial = world.get_meta("terrain_material")
			var road: ShaderMaterial = world.get_meta("road_material")
			check(ground.get_shader_parameter("street_uv") == transform, "ground registered")
			check(road.get_shader_parameter("street_uv") == transform, "road registered")
			check(ground.get_shader_parameter("street_sun") == (3 if weather.is_empty() else 0), "no sunrise through cloud deck")
			check(world.get_meta("street_roofs", null) != null and road.get_shader_parameter("street_roofs") == world.get_meta("street_roofs", null), "vehicle and road share height source")
			var rendered := 0
			for batch: MultiMeshInstance3D in world.get_node("Buildings").get_children():
				rendered += batch.multimesh.instance_count
			check(rendered == buildings.instance_count() + annex.instance_count(), "both layers drawn")
			world.free()



func test_steel_and_precast_sit_on_the_original_collision_edge_in_both_directions() -> void:
	var saved := TrackBuilder._def
	for key: String in ["TRK-02", "TRK-03", "TRK-04", "TRK-10"]:
		var course := TrackCatalog.get_def(key)
		TrackBuilder._def = course
		for reverse in [false, true]:
			var path := TrackCatalog.build_path(course, reverse)
			var theme := TrackTheme.with_conditions(course.theme, "dawn", "")
			var group := Node3D.new()
			TrackBuilder._road(group, path, 3.5, theme, course)
			var source := course.duplicate()
			source["reverse_sun"] = reverse
			RoadSun.install(group, source, path, theme)
			TrackBuilder._rails(group, path, theme)
			if not group.has_meta("rail_material"):
				check(false, key + " missing rail light binding")
				group.free()
				continue
			var mat: ShaderMaterial = group.get_meta("rail_material")
			var road: ShaderMaterial = group.get_meta("road_material")
			var solid: bool = theme.rail == "concrete"
			check(mat.get_shader_parameter("road_shade") == road.get_shader_parameter("road_shade"), key + " one baked light map")
			check(mat.get_shader_parameter("shade_layout") == road.get_shader_parameter("shade_layout"), key + " direction preserved")
			check(mat.get_shader_parameter("to_sun") == TrackTheme.sun_direction(theme), key + " sun direction")
			check(mat.get_shader_parameter("precast") == solid, key + " material type")
			check(mat.get_shader_parameter("circuit") == course.get("circuit", false), key + " retain circuit markings")
			var sides := 0
			for child in group.get_children():
				if not child is MeshInstance3D or child.material_override != mat:
					continue
				sides += 1
				var a: Array = child.mesh.surface_get_arrays(0)
				var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
				var step := vertices.size() / path.count()
				var good := uv.size() == vertices.size()
				# generate_normals() indexes triangles, reordering the first
				# two stations. Verify every station by geometry and distance.
				var histogram := PackedInt32Array()
				histogram.resize(path.count())
				for idx in uv.size():
					var i := path.index_at(uv[idx].x)
					histogram[i] += 1
					var offset := vertices[idx] - path.positions[i]
					var lateral := offset.dot(path.right(i))
					good = good and is_equal_approx(uv[idx].x, path.distance_at(i)) and absf(uv[idx].y - lateral) < 0.16
					good = good and absf(lateral) > 4.19 and absf(lateral) < 4.36 and offset.y <= 0.86 and offset.y >= -0.01
					good = good and Vector2(offset.x, offset.z).length() < 4.36
				good = good and histogram.count(step) == path.count()
				check(good, key + " profile stays on the barrier outside the driving line")
			check(sides == 2, "left and right in two draws")
			group.free()
	TrackBuilder._def = saved



func test_each_frontage_has_one_fitted_shop_and_a_tinted_door() -> void:
	var catalog := load("res://game/assets/models/city_forms.res") as MeshLibrary
	if catalog == null or catalog.get_item_list().size() != 13:
		check(false, "missing the four fitted shop meshes")
		return
	for slot in range(9, 13):
		var mesh := catalog.get_item_mesh(slot)
		var bounds := mesh.get_aabb()
		check(bounds.size.z * 5.2 > 0.96 and bounds.size.x * 5.2 > 4.0, "physical canopy depth")
		check(bounds.position.y >= -.5001 and bounds.size.y * 5.2 <= 3.56, "doorstep and canopy bounds")
		check(bounds.end.z * 5.2 + .7 <= 1.55, "stays inside the walkway")
	for key: String in ["TRK-04", "TRK-04L", "TRK-10"]:
		var course := TrackCatalog.get_def(key)
		for reverse in [false, true]:
			var path := TrackCatalog.build_path(course, reverse)
			var group := Node3D.new()
			var theme := TrackTheme.with_conditions(course.theme, "night", "rain")
			TrackBuilder._road(group, path, 3.5, theme, course)
			TrackBuilder._shopfronts(group, path, TrackCatalog.file_key(course), true, reverse)
			var signs := (group.get_node("ShopSign") as MultiMeshInstance3D).multimesh.instance_count
			var windows := (group.get_node("ShopWindow") as MultiMeshInstance3D).multimesh
			var count := 0
			for item: MultiMeshInstance3D in group.get_node("ShopFittings").get_children():
				count += item.multimesh.instance_count
				check(item.multimesh.use_colors, "shopfront matches the light strip")
			check(count == signs and count > 0, key + " one fitted frontage per sign")
			check(windows.use_custom_data and windows.instance_count >= signs*2, "doors and window interiors in the same draw")
			group.free()



func test_field_geometry_preserves_every_living_tree_and_has_bent_lighting_surfaces() -> void:
	var file := "res://game/assets/models/grove.res"
	if not ResourceLoader.exists(file):
		check(false, "missing grove geometry")
		return
	var grove := load(file) as MeshLibrary
	var atlas := Image.new()
	var png: PackedByteArray = grove.get_meta("atlas_png", PackedByteArray())
	check(atlas.load_png_from_buffer(png) == OK and atlas.get_size() == Vector2i(1024, 512), "bounded single texture")
	check(FileAccess.get_file_as_bytes(file).size() < 1048576, "web grove under one MiB")
	check(grove.get_item_list().size() == 4, "canopy, understory, cedar, fir")
	for id in grove.get_item_list():
		var mesh := grove.get_item_mesh(id)
		var arrays := mesh.surface_get_arrays(0)
		var face: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var data: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var stem := 0
		var branch := 0
		var directions := {}
		var too_low := 0
		for i in vertices.size():
			var p := vertices[i]
			if data[i].x < .5:
				stem += 1
				branch += int(p.y > .32 and p.x*p.x + p.z*p.z > .044*.044)
			else:
				var n := normals[i]
				directions[Vector3i((n*4).round())] = true
				too_low += int(p.y < .10)
		check(face.size() <= 1260 and face.size() > 210, "bounded tree complexity")
		check(stem > 30 and branch > 5, "rooted, branching stem")
		check(directions.size() >= 12 and too_low == 0, "distinct leaf directions and raised crown")
	for key: String in ["trk01", "trk02", "trk03", "trk04", "trk13", "trk14"]:
		var def := TrackCatalog.get_def(key.to_upper().insert(3, "-"))
		var theme := TrackTheme.with_conditions(def.theme, "dawn", "")
		var path := TrackCatalog.build_path(def)
		var group := Node3D.new()
		TrackBuilder._road(group, path, 3.5, theme, def)
		TrackBuilder._baked(group, key, theme, path)
		var target := 0
		for kind in ["trees","trees_b"]:
			var source := "res://game/assets/models/%s_%s.res" % [key, kind]
			if ResourceLoader.exists(source):
				target += (load(source) as TreeField).instance_count()
		var actual := 0
		var partitions := 0
		for node in group.find_children("Stand_*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = node.multimesh
			var name: String = mm.mesh.resource_name
			if def.theme == "snow":
				check(name in ["Fir", "Cedar"], "different geometry on snow")
			check(mm.custom_aabb.size.x < 190.0 and mm.custom_aabb.size.z < 190.0, "local culling bounds")
			var available: float = node.visibility_range_end - node.visibility_range_end_margin
			check(available >= 391.0 + mm.custom_aabb.size.length()*.5, "no cell drops out before the final tree fades")
			actual += mm.instance_count
			partitions += 1
		check(partitions > 1 and actual == target, key + " all surveyed trees exactly once")
		group.free()


func test_true_coast_and_alpine_horizons_only_on_their_own_courses() -> void:
	for d: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(d)
		var theme := TrackTheme.with_conditions(d.theme, "dawn", "")
		var scene := Node3D.new()
		Landscape.build(scene, TrackCatalog.build_path(d), theme, [], key)
		var port := scene.has_node("Valley")
		check(port == (d.theme == "coast"), key + " no skyline behind a green pass")
		var ridge := scene.get_node_or_null("Ridgelines") as MeshInstance3D
		if d.theme != "city":
			check(ridge != null, key + " route must have its own relief")
			if ridge:
				var mat := ridge.material_override as ShaderMaterial
				check(mat.get_shader_parameter("snow") == (d.theme == "snow"), key + " snow on alpine routes only")
				var folds := mat.get_shader_parameter("folds") as Texture2D
				check(folds != null and folds.get_size() == Vector2(208, 208), key + " surveyed flank normals")
				if d.theme != "coast" and d.theme != "snow":
					var short_name := key.trim_suffix("l")
					var views: Dictionary = Landscape.VALLEYS
					check(views.has(key) and views[key] == views.get(short_name), key + " same catchment in the extension")
				var extent := 0.0
				for vertex: Vector2 in ridge.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
					extent = maxf(extent, vertex.x)
				if not d.theme in ["coast", "snow"]:
					check(extent > 0.052 and extent <= 0.188, key + " lower wooded relief, no ice spires")
				elif d.theme == "snow":
					check(extent > 0.22 and extent < 0.396, key + " irregular high alpine shelf")
		scene.free()


func test_city_light_reaches_the_actual_doors_but_not_the_race_line() -> void:
	var total := 0
	for id: String in ["TRK-04", "TRK-04L", "TRK-10"]:
		var course := TrackCatalog.get_def(id)
		var key := TrackCatalog.file_key(course)
		var survey := load("res://game/assets/models/%s_street.res" % key)
		var data: Variant = survey.get("spill_png")
		if not data is PackedByteArray or data.is_empty():
			check(false, "missing pavement lighting " + id)
			continue
		var spill := Image.new()
		check(spill.load_png_from_buffer(data) == OK, "decode shop lighting")
		var uv: Vector4 = survey.uv
		var pitch := Vector2(uv.z, uv.w) * Vector2(spill.get_size())
		check(spill.get_size() == survey.roofs.get_size(), "shared parcel grid")
		var origin := Vector2(uv.x, uv.y)
		for reverse in [false, true]:
			var group := Node3D.new()
			var path := TrackCatalog.build_path(course, reverse)
			var theme := TrackTheme.with_conditions("city", "night", "rain")
			TrackBuilder._road(group, path, 3.5, theme)
			var kits := TrackBuilder._shopfronts(group, path, key, true, reverse)
			TrackBuilder._baked(group, key, theme, path)
			var ground: ShaderMaterial = group.get_meta("terrain_material")
			var facade: ShaderMaterial = group.get_meta("facade_material")
			check(ground.get_shader_parameter("shop_spill") != null, "shop spill bound on a wet night")
			check(facade.get_shader_parameter("celestial") == TrackTheme.sky_frame(theme), "same sky frame on shop glass")
			var dark := 0
			var missed := 0
			for kind in kits.size():
				if not reverse:
					total += kits[kind].size()
				for pose: Transform3D in kits[kind]:
					var p := pose.origin + pose.basis.z.normalized() * .54
					var colour := spill.get_pixelv(Vector2i((Vector2(p.x,p.z) - origin) * pitch))
					if colour.v < .12:
						dark += 1
					if (colour.b > colour.r) != (kind == 2):
						missed += 1
			check(dark == 0 and missed == 0, "%s unlit %d, wrong colour %d" % [id, dark, missed])
			for p: Vector3 in path.positions:
				if spill.get_pixelv(Vector2i((Vector2(p.x,p.z) - origin) * pitch)).v > 0.0:
					check(false, "stray light on race line " + id)
					break
			group.free()
		var day := Node3D.new()
		var light := TrackTheme.with_conditions("city", "day", "")
		TrackBuilder._baked(day, key, light, TrackCatalog.build_path(course))
		check(day.get_meta("terrain_material").get_shader_parameter("shop_spill") == null, "no daytime lamp upload")
		check(day.get_meta("terrain_material").get_shader_parameter("street_halo") == null, "no daytime lamp chart")
		day.free()
	check(total == 988, "all fitted shops surveyed once")


func test_valley_fog_closes_the_gap_without_flattening_bad_weather() -> void:
	for look: String in ["mountain", "snow", "forest", "coast"]:
		for at: String in ["day", "night", "dawn", "dusk"]:
			for weather: String in ["", "rain"]:
				var theme := TrackTheme.with_conditions(look, at, weather)
				var env := Environment.new()
				env.fog_density = .014
				Landscape.apply_valley_air(env, theme)
				if theme.get("rain", false) or theme.fill_light or theme.sky == "sky_mist.jpg":
					check(env.fog_mode == Environment.FOG_MODE_EXPONENTIAL and is_equal_approx(env.fog_density,.014), "preserve driving visibility")
				else:
					check(env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_depth_begin == 0.0, "same air from the road to the hills")
					check(env.fog_depth_end >= 320.0 and env.fog_depth_end < 600.0 and env.fog_density < .5, "distant relief remains visible")


func test_lanterns_reregister_on_reverse_and_stadium_runs() -> void:
	var original := TrackBuilder._def
	for id: String in ["TRK-04", "TRK-04L", "TRK-10"]:
		var course := TrackCatalog.get_def(id)
		for reverse in [false, true]:
			var path := TrackCatalog.build_path(course, reverse)
			TrackBuilder._def = TrackCatalog.reversed_def(course,path.length) if reverse else course
			var theme := TrackTheme.with_conditions("city", "night", "")
			var group := Node3D.new()
			TrackBuilder._road(group, path, 3.5, theme)
			TrackBuilder._lamps(group, path, theme)
			TrackBuilder._baked(group, TrackCatalog.file_key(course), theme, path)
			var lights: WetLighting = group.get_meta("wet_lighting")
			var ground: ShaderMaterial = group.get_meta("terrain_material")
			var facade: ShaderMaterial = group.get_meta("facade_material")
			var canopy: ShaderMaterial = group.get_meta("shutter_materials")[0]
			check(ground.get_shader_parameter("shop_spill") == canopy.get_shader_parameter("shop_spill"), "share the shop spill with the nearby leaves")
			var map: Texture2D = ground.get_shader_parameter("street_halo")
			if not map:
				check(false, "no kerb lighting at night " + id)
				group.free()
				continue
			check(map == facade.get_shader_parameter("street_halo") and map == canopy.get_shader_parameter("street_halo"), "one light field for all receivers")
			check(map.get_width()*map.get_height() <= 320*1024, "bounded ground lighting")
			var uv: Vector4 = group.get_meta("street_uv")
			var survey := load("res://game/assets/models/%s_street.res" % TrackCatalog.file_key(course)) as StreetSurvey
			var chart: Image = survey.lamp_chart(lights, Vector2i(map.get_width(),map.get_height()))
			var reached := 0
			for head: Vector3 in lights.lamps:
				var coord := Vector2((head.x-uv.x)*uv.z,(head.z-uv.y)*uv.w)
				if chart.get_pixelv(Vector2i(coord * Vector2(chart.get_size()))).r > .80:
					reached += 1
			check(chart.get_format() == Image.FORMAT_L8 and chart.get_pixel(0,0).r == 0, "distant parcels stay dark")
			check(reached == lights.lamps.size() and reached > 20, "actual lamp centres remain bright")
			group.free()
	TrackBuilder._def = original
