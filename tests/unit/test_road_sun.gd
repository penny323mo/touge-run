extends TestCase
## The baked mask follows the track, not the player, camera or lap counter.


func test_sun_maps_match_each_course_and_time_of_day() -> void:
	for course: Dictionary in TrackCatalog.every() + TrackCatalog.SPECIAL:
		var key := TrackCatalog.file_key(course)
		var path := TrackCatalog.build_path(course)
		var tile := RoadSun.HONG_KONG if course.get("hong_kong", false) else RoadSun.STANDARD
		for light: String in ["day", "dusk", "dawn"]:
			var image := load("res://game/assets/models/%s_sun_%s.res" % [key, light]) as Image
			check(image != null and image.get_size() == Vector2i(RoadSun.width_for(path.length,tile), tile.y), key + light)
			if image == null:
				continue
			check(image.get_format() == Image.FORMAT_R8 and image.get_width() <= 4096, "single channel, within mobile texture limit")
			var step := tile.x
			for block in range(1, int(image.get_width() / step)):
				var apron := RoadSun.BORDER * 2
				var a := image.get_region(Rect2i((block - 1) * step, tile.y-apron, step, apron))
				var b := image.get_region(Rect2i(block * step, 0, step, apron))
				check(a.get_data() == b.get_data(), "%s same texels at strip %d" % [key, block])


func test_guia_wrap_and_shadow_witnesses() -> void:
	var lap := TrackCatalog.build_path(TrackCatalog.MACAU)
	check(lap.positions[0] == lap.positions[-1], "Guia exports the last segment back to the grid")
	var rows := roundi(lap.length / RoadSun.STEP)
	# Interior intersections from independent day, sunset and sunrise
	# rays at both Alameda decks and the two São Francisco crossings.
	var casts := {
		"day": [1348., 1416., 1928., 2010.],
		"dusk": [1357., 1425., 1883., 1887., 1967.],
		"dawn": [1342., 1411., 1952., 2057.],
	}
	for hour: String in casts:
		var map := RoadSun.new()
		map.length = lap.length
		map.image = load(GuiaScenery.PREFIX + "sun_" + hour + ".res") as Image
		check(map.image != null, "Guia " + hour)
		if map.image == null:
			continue
		var data := map.image.get_data()
		var valid := data.has(0) and data.has(218)
		for shade in data:
			if shade > 218:
				valid = false
				break
		check(valid, "Guia " + hour + " uses the full 0–218 range, with a residual sky fill")
		var width := map.image.get_width()
		# The final block is partial. Verify the real loop end, distinct
		# from the joins between full strips tested above.
		for offset in range(-RoadSun.BORDER, RoadSun.BORDER):
			var first := (RoadSun.BORDER + offset) * width
			var last := (RoadSun.BORDER + posmod(rows + offset, RoadSun.ROWS)) * width
			last += ((rows + offset) / RoadSun.ROWS) * RoadSun.WIDTH
			check(data.slice(first, first + RoadSun.WIDTH) == data.slice(last, last + RoadSun.WIDTH),
				"Guia %s wraps at the start line, row %d" % [hour, offset])
		for s: float in casts[hour]:
			check(map.sample(s, 0.) > .78, "Guia %s deck shadow at %.0f m" % [hour, s])
		if hour == "day":
			check(map.sample(1357., 0.) < .1, "the daytime shadow falls before the first deck")
		if hour == "dawn":
			# At sunrise a ray from 1887 m now meets the upper edge of
			# GuiaBanners1, 14.57 m away. The deck no longer shades either
			# point. Check the open patch and the real pennant transition.
			check(map.sample(1883., 0.) < .05, "western viaduct clears the uphill road at dawn")
			var edge := map.sample(1887., 0.)
			check(edge > .35 and edge < .7, "partial dawn shade on the edge of the Lisboa race board")
			check(map.sample(1890., 0.) > .78, "solid centre of the race board shadow")


func test_road_and_body_share_shadow_in_reverse_and_on_later_laps() -> void:
	var course := TrackCatalog.get_def("TRK-01")
	var path := TrackCatalog.build_path(course)
	var reverse := TrackCatalog.reversed_def(course, path.length)
	var theme := TrackTheme.with_conditions("mountain", "dusk", "")
	var maps: Array[RoadSun] = []
	for d: Dictionary in [course, reverse]:
		var track := Node3D.new()
		var road := ShaderMaterial.new()
		road.shader = load("res://game/assets/shaders/road.gdshader")
		track.set_meta("road_material", road)
		RoadSun.install(track, d, path, theme)
		var map: RoadSun = track.get_meta("road_sun")
		maps.append(map)
		var layout: Vector2 = road.get_shader_parameter("shade_layout")
		check((layout.x < 0.0) == map.reverse and is_equal_approx(layout.y, path.length), "signed stride per direction")
		track.free()
	var min_shade := 1.0
	var max_shade := 0.0
	for i in range(0, path.count(), 3):
		var s := path.distance_at(i)
		var x := sin(i * 0.37) * 3.6
		var shade := maps[0].sample(s, x)
		check(shade == maps[1].sample(path.length - s, -x), "same grade and road side in reverse")
		min_shade = minf(min_shade, shade)
		max_shade = maxf(max_shade, shade)
	check(min_shade < 0.1 and max_shade > 0.9, "both sun and shade in the first course")
	var ring := TrackCatalog.get_def("TRK-09")
	var lap := TrackCatalog.build_path(ring)
	var race := TrackCatalog.build_race_path(ring)
	var loop := RoadSun.new()
	loop.length = lap.length
	loop.image = load("res://game/assets/models/trk09_sun_day.res")
	for i in range(10, lap.count() - 10, 33):
		var next := i + lap.count() - 1
		var pos := lap.positions[i] + lap.right(i) * 1.1
		check(loop.vehicle(race, i, pos) == loop.vehicle(race, next, pos), "repeat positions on the second lap")


func test_no_double_exposure_when_direct_sun_is_absent() -> void:
	for name: String in ["city", "mountain", "forest", "coast", "night"]:
		for time: String in ["day", "dusk", "night", "dawn"]:
			var clear := TrackTheme.with_conditions(name, time, "")
			var wet := TrackTheme.with_conditions(name, time, "rain")
			check(RoadSun.available(clear) == (time != "night"), "only daylight on " + name)
			check(not RoadSun.available(wet), "clouds occlude the sun")
	var track := Node3D.new()
	track.set_meta("road_material", ShaderMaterial.new())
	RoadSun.install(track, {"id": "TRK-99"}, TrackPath.new(), TrackTheme.get_theme("mountain"))
	check(not track.has_meta("road_sun"), "unbaked roads fall back to the canopy")
	track.free()


func test_dawn_keeps_saved_choices_and_uses_an_independent_low_sun() -> void:
	check(TrackTheme.TIMES.slice(0, 4) == ["", "day", "dusk", "night"], "existing save IDs stay stable")
	check(TrackTheme.TIMES.find("dawn") == 4, "new dawn after existing choices")
	for look: String in ["mountain", "forest", "city", "snow", "night"]:
		var sunrise := TrackTheme.with_conditions(look, "dawn", "")
		check(RoadSun.light_key(sunrise) == "dawn", "use the correct shadow map")
		var low := TrackTheme.sun_direction(sunrise)
		var setting := TrackTheme.sun_direction(TrackTheme.with_conditions(look, "dusk", ""))
		check(sunrise["golden_hour"] and low.y > 0.10 and low.y < 0.23 and low.dot(setting) < -0.3, look + " sunrise faces the other side")
		check(sunrise["twilight"] > 0.75 and sunrise["twilight"] < 0.95, "dawn has its own daylight sky")
		if look != "snow":
			var rain := TrackTheme.with_conditions(look, "dawn", "rain")
			check(not rain["golden_hour"] and not RoadSun.available(rain), "overcast blocks the morning disc")



func test_one_celestial_frame_for_sky_water_glass_and_traffic() -> void:
	var original := TrackTheme.get_theme("mountain")
	var sky := TrackBuilder.ph(original.sky)
	for look: String in ["mountain", "city", "forest", "snow", "sakura"]:
		for time: String in ["day", "dusk", "dawn", "night"]:
			for weather: String in ["", "rain"]:
				var theme := TrackTheme.with_conditions(look, time, weather)
				var background := TrackTheme.sky_material(theme, sky) as ShaderMaterial
				check(background != null, "common sky for " + look + time + weather)
				if background == null:
					continue
				var mapping: Variant = background.get_shader_parameter("celestial")
				check(mapping is Vector4, "the panorama has a sun bearing and elevation")
				if not mapping is Vector4:
					continue
				var sun := TrackTheme.sun_direction(theme)
				var direct: bool = theme.sky == "sky_day.jpg"
				check(background.get_shader_parameter("direct_sun") == direct, "disc only in clear light")
				check((mapping.w > 0.0) == direct, "daytime aureole agrees with cloud cover")
				if direct:
					var u := fposmod(atan2(sun.x, -sun.z) / TAU + mapping.x, 1.0)
					check(absf(u - 0.6005) < 0.001, "source of light aligned to the road sun")
					check(is_equal_approx(atan2(mapping.z, mapping.y) + PI * 0.2360, acos(sun.y)), "sky elevation agrees with the key")
				CarVisualBuilder.set_environment(theme, sky)
				var paint := CarVisualBuilder.coat(1.0, 0.05, 1.0)
				var car := Node3D.new()
				var traffic := CarVisualBuilder._street_finish(car, Color.BLUE)
				for mat: ShaderMaterial in [paint, traffic]:
					check(mat.get_shader_parameter("celestial") == mapping, "same sun on each car")
					check(mat.get_shader_parameter("to_sun") == sun, "one directional light")
				car.free()
				if theme.get("rain", false):
					var track := Node3D.new()
					var road := TrackCatalog.build_path(TrackCatalog.get_def("TRK-01"))
					TrackBuilder._road(track, road, 4.0, theme)
					var wet: ShaderMaterial = track.get_meta("road_material")
					check(wet.get_shader_parameter("celestial") == mapping, "same clouds on water and glass")
					track.free()
	CarVisualBuilder.set_environment(original, sky)
