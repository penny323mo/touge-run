extends TestCase
## TRK-01 centreline spec checks (Master Plan §6.2).


func test_night_guides_follow_lighting_without_extra_draw_batches() -> void:
	var path := TrackPath.from_segments([["S", 120.0, 0.0]])
	for time: String in ["day", "night"]:
		var node := Node3D.new()
		var theme := TrackTheme.with_conditions("night", time, "")
		TrackBuilder._rails(node, path, theme)
		TrackBuilder._road(node, path, 3.5, theme)
		var markers := node.get_node("Reflectors") as MultiMeshInstance3D
		var road := node.get_meta("road_material") as ShaderMaterial
		check((markers.material_override is ShaderMaterial) == (time == "night"), "night-only reflector material")
		check(road.get_shader_parameter("night_markings") == (time == "night"), "paint follows the selected time")
		check(markers.multimesh.instance_count == (32 if time == "night" else 22), "paired markers every 8 m at night, 12 m by day")
		node.free()


func test_city_boards_and_vertical_shop_names() -> void:
	var font: Font = load("res://game/assets/fonts/ui_tc.ttf")
	var signs: ArrayMesh = load(TrackBuilder.SIGN_MESHES)
	check(signs.get_surface_count() == TrackBuilder.SHOP_NAMES.size(), "one baked surface per shop")
	for i in TrackBuilder.SHOP_NAMES.size():
		var shop: String = TrackBuilder.SHOP_NAMES[i]
		check(shop.length() == 4 and signs.surface_get_name(i) == shop, "four complete cells on blade sign " + shop)
		for c in shop:
			check(font.has_char(c.unicode_at(0)), "missing letter on " + shop)
	var node := Node3D.new()
	var theme := TrackTheme.with_conditions("city", "day", "")
	TrackBuilder._street_furniture(node, TrackCatalog.build_path(TrackCatalog.get_def("TRK-04")), int(theme["lamp_step"]), false)
	var boards := node.get_node("AdBoards")
	var positions := {}
	var atlas: Texture2D
	check(boards.get_child_count() == 9, "downtown has nine landmarks")
	for i in boards.get_child_count():
		var brand := i % Loc.AD_BOARDS.size()
		var ad: Array = Loc.AD_BOARDS[brand]
		for line in [ad[0], ad[1]]:
			for c in line:
				check(font.has_char(c.unicode_at(0)), "missing letter in " + str(line))
		var holder := boards.get_child(i)
		check(holder.get_child_count() == 3, "post, frame and printed face only")
		var face := holder.get_child(2) as MeshInstance3D
		var mat := face.material_override as StandardMaterial3D
		check(mat.albedo_texture != null, "printed artwork for " + str(ad[0]))
		if mat.albedo_texture == null:
			continue
		if atlas == null:
			atlas = mat.albedo_texture
		check(mat.albedo_texture == atlas and mat.emission_texture == atlas, "one shared colour and light map")
		check(mat.emission_operator == BaseMaterial3D.EMISSION_OP_MULTIPLY, "preserve ink colour under backlighting")
		var origin := Vector2(mat.uv1_offset.x, mat.uv1_offset.y) * atlas.get_size()
		var extent := Vector2(mat.uv1_scale.x, mat.uv1_scale.y) * atlas.get_size()
		check(extent == Vector2(480, 220), "same proportions as the 7.2 m by 3.3 m face")
		check(origin == Vector2(16 + (brand % 2) * 512, 18 + floori(brand * 0.5) * 256), "safe area and correct brand")
		positions[origin] = true
	check(positions.size() == Loc.AD_BOARDS.size(), "all eight brands represented")
	node.free()


func test_city_boards_clear_the_carriageway_and_building_fronts() -> void:
	for def: Dictionary in TrackCatalog.every():
		if def["theme"] != "city":
			continue
		for reverse in [false, true]:
			var road := Node3D.new()
			var path := TrackCatalog.build_path(def, reverse)
			var theme := TrackTheme.with_conditions("city", "day", "")
			TrackBuilder._street_furniture(road, path, int(theme["lamp_step"]), bool(def.get("circuit", false)))
			var errors := []
			for item: Node3D in road.get_node("AdBoards").get_children():
				var post := item.get_child(0) as MeshInstance3D
				var frame := item.get_child(1) as MeshInstance3D
				var anchor := item.transform * post.position
				var i := path.nearest_index(anchor)
				var r := path.right(i)
				var position := path.positions[i]
				var lateral := absf((anchor - position).dot(r))
				if not def.get("circuit", false):
					var step := int(theme["lamp_step"])
					var previous := floori(float(i - TrackBuilder.FIRST_LAMP) / step)
					var after := (i - TrackBuilder.FIRST_LAMP) % step
					var lamp_side := -1.0 if previous % 2 == 0 else 1.0
					if after * TrackPath.DS <= 16.0 and (anchor - position).dot(r) * lamp_side > 0.0:
						errors.append("behind lamp at %d" % i)
				var bottom := (item.transform * frame.position).y - frame.mesh.get_aabb().size.y * 0.5
				if lateral < 5.3 or bottom - position.y < 5.4:
					errors.append("clearance at %d" % i)
				for j in 8:
					var corner := item.transform * (frame.transform * frame.mesh.get_aabb().get_endpoint(j))
					if absf((corner - position).dot(r)) >= TrackBuilder.FRONT_LAT:
						errors.append("outside street at %d" % i)
						break
			check(errors.is_empty(), "%s: %s" % [TrackCatalog.run_key(def, reverse), str(errors)])
			road.free()


func test_city_text_fallback_stays_inside_the_frame() -> void:
	for ad: Array in Loc.AD_BOARDS:
		var holder := Node3D.new()
		TrackBuilder._board_labels(holder, ad, 7.2, 9.2)
		check(holder.get_child_count() == 2, "missing print leaves the brand and its caption")
		for line: Label3D in holder.get_children():
			var span := line.font.get_string_size(line.text, HORIZONTAL_ALIGNMENT_LEFT, -1, line.font_size).x
			check(span * line.pixel_size <= 7.2 * 0.901, "fallback fits " + line.text)
		holder.free()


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


func test_road_lighting_normals_follow_the_grade() -> void:
	var path := TrackPath.from_segments([["S", 80.0, 0.08], ["R", 45.0, 90.0, -0.08]])
	for run: TrackPath in [path, path.reversed()]:
		var mesh := TrackBuilder._ribbon(run, -3.5, 3.5, 0.0, 0.0, true)
		var normals: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for i in run.count():
			for n: Vector3 in [normals[2 * i], normals[2 * i + 1]]:
				check(n.y > 0.0 and absf(n.dot(run.forward(i))) < 0.001, "road normal follows grade at sample %d" % i)


func test_bake_matches_centreline_for_every_track() -> void:
	for def: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(def)
		var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/assets/models/%s_bake.json" % key))
		check(info is Dictionary, "%s bake info present" % key)
		if info is Dictionary:
			check(info.get("segments_hash", "") == str(def["segments"]).sha256_text(), "%s baked terrain matches centreline (re-run tools/bake_tracks.gd)" % key)
		check(ResourceLoader.exists("res://game/assets/models/%s_terrain.res" % key), "%s terrain baked" % key)


func test_every_track_is_valid() -> void:
	for def: Dictionary in TrackCatalog.every():
		var p := TrackCatalog.build_path(def)
		var min_sep := INF
		var circuit := bool(def.get("circuit", false))
		for i in range(0, p.count(), 2):
			for j in range(i + 40, p.count(), 2):
				if circuit and i < 45 and j > p.count() - 90 + i:
					continue                      # a circuit's end meets its start
				min_sep = minf(min_sep, Vector2(p.positions[i].x - p.positions[j].x, p.positions[i].z - p.positions[j].z).length())
		if circuit:
			var last := p.count() - 1
			check(p.positions[0].distance_to(p.positions[last]) < 0.05 and absf(angle_difference(p.headings[0], p.headings[last])) < 0.002, "%s lap closes on itself (gap %.3f m)" % [def["id"], p.positions[0].distance_to(p.positions[last])])
			var race := TrackCatalog.build_race_path(def)
			check(is_equal_approx(race.length, p.length * int(def["laps"])) and race.count() == (p.count() - 1) * int(def["laps"]) + 1, "%s race path = laps x lap" % def["id"])
		var corners := 0
		for seg: Array in def["segments"]:
			if seg[0] != "S":
				corners += 1
		note("%s %s: %.0f m, %d corners, min separation %.1f m" % [def["id"], def["name"], p.length, corners, min_sep])
		if bool(def.get("long", false)):
			check(p.length >= 3500.0 and p.length <= 4600.0, "%s (long stage) length 3.5–4.6 km" % def["id"])
		else:
			check(p.length >= 1500.0 and p.length <= 2300.0, "%s length 1.5–2.3 km" % def["id"])
		for t: Array in def.get("tunnels", []):
			check(float(t[0]) > 100.0 and float(t[1]) < p.length - 100.0 and float(t[1]) - float(t[0]) >= 80.0, "%s tunnel lies inside the course" % def["id"])
		check(min_sep >= 24.0, "%s does not cross itself" % def["id"])
		check(corners * int(def.get("laps", 1)) >= 8, "%s has ≥8 corners over the race" % def["id"])
		check(TrackTheme.get_theme(def["theme"]).has("bake"), "%s theme defined" % def["id"])


func test_car_catalog_specs_are_sane() -> void:
	var targets := {"sprint": 198, "roadster": 242, "apex": 280, "vector": 273,
		"kart": 130, "formula": 300, "grandprix": 345, "moto": 295}
	for def: Dictionary in CarCatalog.all():
		for grip: float in [1.0, 0.72]:
			var s := CarCatalog.make_spec(def, grip)
			if targets.has(def.id):
				near(s.max_speed * 3.6, targets[def.id], 0.01, def.id + " matching speed envelope")
			else:
				check(s.max_speed > 30.0 and s.max_speed < 60.0, "%s classic top speed sane" % def.id)
			check(s.drift_grip < s.normal_grip, "%s drift grip below normal grip" % def["id"])
			check(s.max_lateral_accel > 5.0, "%s can corner (grip %.2f)" % [def["id"], grip])
	check(CarCatalog.make_spec(CarCatalog.get_def("gt"), 0.72).brake_force < CarCatalog.make_spec(CarCatalog.get_def("gt")).brake_force, "snow reduces braking")


func test_reversed_path_mirrors_the_forward_one() -> void:
	for def: Dictionary in TrackCatalog.every():
		var f := TrackCatalog.build_path(def)
		var r := TrackCatalog.build_path(def, true)
		var n := f.count()
		check(r.count() == n and is_equal_approx(r.length, f.length), "%s same length reversed" % def["id"])
		check(r.positions[0].is_equal_approx(f.positions[n - 1]) and r.positions[n - 1].is_equal_approx(f.positions[0]), "%s start/finish swapped" % def["id"])
		var mid := n / 2
		check(r.forward(n - 1 - mid).dot(f.forward(mid)) < -0.99, "%s travel direction flipped" % def["id"])
		check(r.right(n - 1 - mid).dot(f.right(mid)) < -0.99, "%s right-hand side flipped" % def["id"])
		check(is_equal_approx(r.curvature[n - 1 - mid], -f.curvature[mid]), "%s lefts become rights" % def["id"])
	check(TrackCatalog.run_key(TrackCatalog.all()[0], true) != TrackCatalog.run_key(TrackCatalog.all()[0], false), "direction has its own best-time key")


func test_reversed_course_keeps_its_tunnels_under_their_hills() -> void:
	for def: Dictionary in TrackCatalog.every():
		if (def.get("tunnels", []) as Array).is_empty():
			continue
		var fwd := TrackCatalog.build_path(def)
		var rev := TrackCatalog.build_path(def, true)
		var rdef := TrackCatalog.reversed_def(def, rev.length)
		for k in (def["tunnels"] as Array).size():
			var a: Array = def["tunnels"][k]
			var b: Array = rdef["tunnels"][k]
			var p_fwd := fwd.positions[fwd.index_at(float(a[0]))]
			var p_rev := rev.positions[rev.index_at(float(b[1]))]
			check(p_fwd.distance_to(p_rev) < 3.0, "%s tunnel %d: reverse mouth %.1f m from the forward one" % [def["id"], k, p_fwd.distance_to(p_rev)])


func test_time_of_day_and_weather_are_choices_not_part_of_the_course() -> void:
	var night_pass := TrackTheme.with_conditions("night", "day", "")
	check(not bool(night_pass["headlight"]) and night_pass["sky"] == "sky_day.jpg", "the night course can be driven by day")
	var day_pass := TrackTheme.with_conditions("mountain", "night", "")
	check(bool(day_pass["headlight"]) and float(day_pass["sun_energy"]) < 0.3, "a day course can be driven at night, headlights on")
	var own := TrackTheme.with_conditions("sunset", "", "")
	check(own == TrackTheme.get_theme("sunset"), "course default: the authored look, untouched")
	var wet := TrackTheme.with_conditions("mountain", "", "rain")
	check(bool(wet.get("rain", false)) and float(wet["grip"]) < 1.0 and float(wet["puddles"]) > 0.0, "rain: wet road, less grip")
	var snow := TrackTheme.with_conditions("snow", "", "rain")
	check(not snow.has("rain"), "no rain on the snow course: it snows there")
	check(TrackTheme.with_conditions("snow", "day", "")["grass_tex"] == "snow_02_diffuse_1k.jpg", "the scenery stays the course's own")


func test_city_wetness_follows_weather_but_lights_follow_time() -> void:
	var path := TrackPath.from_segments([["S", 180.0, 0.0]])
	for time: String in ["", "day", "dusk", "night"]:
		var dry := TrackTheme.with_conditions("city", time, "")
		var wet := TrackTheme.with_conditions("city", time, "rain")
		check(float(dry.get("puddles", 0.0)) == 0.0 and dry["rough_scale"] >= 0.85, "dry street has no standing water at %s" % time)
		check(wet["puddles"] >= 0.6 and wet["rough_scale"] <= 0.5, "rain restores the water layer at %s" % time)
		check(is_equal_approx(dry["grip"], 1.0) and is_equal_approx(wet["grip"], 0.86), "dry and rain handling preserved")
		for theme: Dictionary in [dry, wet]:
			var track := Node3D.new()
			TrackBuilder._road(track, path, 3.5, theme)
			TrackBuilder._lamps(track, path, theme)
			var mat: ShaderMaterial = track.get_meta("road_material")
			check((float(mat.get_shader_parameter("puddles")) > 0.0) == bool(theme.get("rain", false)), "only wet streets reflect rear lamps")
			if time != "day":
				var lighting := track.get_meta("wet_lighting", null) as WetLighting
				check(lighting != null and not lighting.lamps.is_empty(), "dry city paint still catches the lit street lamps")
			track.free()


func test_lighting_changes_with_time_without_leaking_night_options() -> void:
	for def: Dictionary in TrackCatalog.every():
		var name := String(def["theme"])
		var day := TrackTheme.with_conditions(name, "day", "")
		var night := TrackTheme.with_conditions(name, "night", "")
		check(bool(day["shadows"]) and not bool(day["fill_light"]), "%s daytime uses sunlight" % name)
		check(not bool(night["shadows"]) and bool(night["headlight"]) and bool(night["fill_light"]), "%s nighttime lights" % name)
		check(is_equal_approx(float(day["grip"]), float(night["grip"])), "%s lighting leaves grip unchanged" % name)
		check((night["ambient_color"] as Color).a > 0 and (day["ambient_color"] as Color).a == 0, "%s separates night fill from daylight" % name)
	var day_pass := TrackTheme.with_conditions("night", "day", "")
	check(not day_pass.has("fill_energy") and not day_pass.has("reflector_scale"), "night-only overrides reset in daylight")
	check(not TrackTheme.with_conditions("city", "day", "")["lamps_lit"], "daytime street lamps are off")
	check(TrackTheme.with_conditions("city", "night", "")["lamps_lit"], "night city keeps street lamps on")


func test_rain_and_snow_keep_their_own_lighting() -> void:
	var wet := TrackTheme.with_conditions("mountain", "night", "rain")
	check(wet["headlight"] and wet["fill_light"] and wet["rain"], "rain retains night visibility aids")
	check(wet["sun_scatter"] == 0.0 and float(wet["puddles"]) > 0.0, "overcast sky has no sun haze")
	var snow := TrackTheme.get_theme("snow")
	var snow_night := TrackTheme.with_conditions("snow", "night", "rain")
	var tint: Color = snow_night["green_tint"]
	check(not snow_night.has("rain") and tint.b / tint.r < 1.2, "moonlight is not doubled by a blue snow tint")
	check(float(snow["exposure"]) < float(TrackTheme.get_theme("mountain")["exposure"]), "snow has highlight headroom")
	check(TrackTheme.get_theme("rally_snow")["exposure"] == snow["exposure"], "snow rally shares exposure with snow courses")


func test_dusk_light_follows_the_sky_and_weather() -> void:
	for name: String in ["sunset", "city", "rally_dusk", "mountain"]:
		var dusk := TrackTheme.with_conditions(name, "dusk", "")
		var dir := TrackTheme.sun_direction(dusk)
		check(dusk["golden_hour"] and dir.is_normalized() and dir.y > 0.1 and dir.y < 0.25, "%s has a low sun at dusk" % name)
		check(not TrackTheme.with_conditions(name, "dusk", "rain")["golden_hour"], "%s clouds hide the sun" % name)
		check(not TrackTheme.with_conditions(name, "night", "")["golden_hour"], "%s no sunset disc at night" % name)


func test_racing_line_uses_the_outside_then_the_apex() -> void:
	var p := TrackPath.from_segments([["S", 120.0, 0.0], ["L", 30.0, 90.0, 0.0], ["S", 120.0, 0.0]])
	for reverse: bool in [false, true]:
		var run := p.reversed() if reverse else p
		var line := RacingLine.profile(run, false)
		var side := -1.0 if reverse else 1.0
		check(line[0].y == 0.0 and line[-1].y == 0.0, "long straights stay clear")
		check(line[run.index_at(110)].x * side > 0.8 and line[run.index_at(144)].x * side < -1.2
			and line[run.index_at(170)].x * side > 0.7, "outside, inside, outside (reverse %s)" % reverse)


func test_racing_line_clearance_and_lap_seam() -> void:
	var runs := 0
	var max_step := 0.0
	for def: Dictionary in TrackCatalog.every():
		var circuit := bool(def.get("circuit", false))
		for reverse: bool in [false, true]:
			var path := TrackCatalog.build_path(def, reverse)
			var line := RacingLine.profile(path, circuit)
			var bounded := line.size() == path.count()
			var visible := false
			for i in line.size():
				bounded = bounded and absf(line[i].x) <= 1.551 and line[i].y >= 0.0 and line[i].y <= 1.0
				visible = visible or line[i].y > 0.9
				if i > 0:
					max_step = maxf(max_step, absf(line[i].x - line[i - 1].x))
			check(bounded and visible and (not circuit or line[0] == line[-1]), "%s safe and continuous (reverse %s)" % [def.id, reverse])
			runs += 1
	note("%d routes, biggest lateral step %.3f m" % [runs, max_step])
	check(max_step < 0.45, "no abrupt jumps across the road")


func test_racing_line_responds_to_speed_grip_and_finish() -> void:
	var path := TrackPath.from_segments([["S", 120.0, 0.0], ["L", 30.0, 90.0, 0.0], ["S", 120.0, 0.0]])
	var plan := PathDriver.new(path)
	var at := path.index_at(50.0)
	for v: float in [26.0, 30.0, 38.0]:
		var cue := plan.corner_cue(at, v, path.length)
		var expected := 0.0 if v == 26.0 else (0.5 if v == 30.0 else 1.0)
		check(RacingLine.pressure(plan, at, v, cue) == expected, "bend warning at %.0f m/s" % v)
	plan.lat_accel_budget *= 0.6
	plan.brake_decel *= 0.6
	check(RacingLine.pressure(plan, at, 30.0, plan.corner_cue(at, 30.0, path.length)) == 1.0, "same speed needs earlier braking on low grip")
	check(RacingLine.window(1023, 1000, 2000, 30, 0.5) == Vector4(23, 58, 0.5, 1), "second lap reuses the road")
	check(RacingLine.window(980, 1000, 1000, 30, 0).y == 20, "never point past a practice finish")
	check(RacingLine.window(996, 1000, 1000, 30, 0) == Vector4.ZERO and RacingLine.window(10, 0, 500, 0, 0) == Vector4.ZERO, "clear when finished or stopped")


func test_twilight_survives_rain_without_a_direct_sun() -> void:
	for name: String in ["mountain", "city", "coast", "sunset", "night"]:
		var wet := TrackTheme.with_conditions(name, "dusk", "rain")
		var clear := TrackTheme.with_conditions(name, "dusk", "")
		var light := float(wet.get("twilight", 0.0))
		check(light > 0.0 and light < float(clear.get("twilight", 0.0)), "%s rain keeps a softer sunset" % name)
		check(not wet["golden_hour"] and wet["sun_scatter"] == 0.0 and wet["sky"] == "sky_overcast.jpg", "clouds cover the disc")
		check(is_equal_approx(float(wet["grip"]), float(clear["grip"]) * 0.86), "same wet grip")
		for time: String in ["day", "night"]:
			check(TrackTheme.with_conditions(name, time, "rain").get("twilight", 0.0) == 0.0, "no dusk palette after a time change")
		var road := Node3D.new()
		TrackBuilder._road(road, TrackPath.from_segments([["S", 100.0, 0.0]]), 3.5, wet)
		var mat := road.get_meta("road_material") as ShaderMaterial
		check(mat.get_shader_parameter("twilight") == light and mat.get_shader_parameter("to_sun") == TrackTheme.sun_direction(wet),
			"%s road shares the sky direction even without a canopy" % name)
		road.free()


func test_shoulder_uses_road_metres_without_changing_painted_or_collision_width() -> void:
	var path := TrackPath.from_segments([["S", 80.0, 0.08]])
	path.uv_offset = 123.5
	var node := Node3D.new()
	TrackBuilder._road(node, path, 3.5, TrackTheme.with_conditions("night", "day", ""))
	var road := node.get_meta("road_material") as ShaderMaterial
	var mesh := (node.get_node("Road") as MeshInstance3D).mesh
	var uv: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	check(uv[0].is_equal_approx(Vector2(4.7, 123.5)) and uv[1].is_equal_approx(Vector2(-4.7, 123.5)), "both gutters have continuous road UVs")
	check(is_equal_approx(road.get_shader_parameter("half_width"), 3.5) and is_equal_approx(road.get_shader_parameter("rail_offset"), 4.35), "paint and steel keep their positions")
	check(road.get_shader_parameter("post_spacing") == 4.0 and road.get_shader_parameter("post_origin") == 123.5, "no drifting post shadow on streamed sections")
	node.free()
