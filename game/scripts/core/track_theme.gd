class_name TrackTheme
extends RefCounted
## Look + surface presets per track theme. Everything a theme changes lives here (data, not code).

static func get_theme(name: String) -> Dictionary:
	var t := {
		"sky": "sky_day.jpg", "sky_energy": 1.0, "sun_euler": Vector3(-50, -35, 0), "sun_energy": 1.3,
		"sun_color": Color(1.0, 0.95, 0.86), "shadows": true, "ambient_energy": 1.0, "ambient_color": Color(0, 0, 0, 0),
		"fog_color": Color(0.74, 0.83, 0.93), "fog_density": 0.0014, "exposure": 1.0,
		"road_albedo": "asphalt_02_diffuse_1k.jpg", "road_tint": Color(1, 1, 1), "centre_color": Color(0.86, 0.5, 0.08), "centre_dash": 0.0, "rough_scale": 1.0,
		"grass_tex": "leafy_grass_diffuse_1k.jpg", "ground_tex": "forrest_ground_01_diffuse_1k.jpg", "green_tint": Color(0.5, 0.74, 0.36),
		"foliage_tone": Color(1, 1, 1), "frost": 0.0, "rail": "steel", "lamp_step": 60, "lamps_lit": false,
		"headlight": false, "fill_light": false, "grip": 1.0, "sea": 0.0,
		"bake": {"tree_count": 1000, "tree_lat_min": 9.0, "tree_big_ratio": 0.45, "bush_rows": [[5.9, 7.6, 0.55], [7.8, 10.5, 0.3]],
			"tufts": true, "noise_amp": 1.0, "far_rise": 34.0, "buildings": false},
	}
	match name:
		"forest":
			t.merge({"sky": "sky_mist.jpg", "sun_euler": Vector3(-34, 40, 0), "sun_energy": 0.95, "sun_color": Color(1.0, 0.93, 0.8),
				"ambient_energy": 0.95, "fog_color": Color(0.66, 0.72, 0.7), "fog_density": 0.0075,
				"grass_tex": "forest_floor_diffuse_1k.jpg", "green_tint": Color(0.62, 0.7, 0.45), "foliage_tone": Color(0.8, 0.88, 0.76), "dry": 0.2,
				"bake": {"tree_count": 2600, "tree_lat_min": 6.8, "tree_big_ratio": 0.7, "bush_rows": [[5.6, 7.4, 0.95], [7.4, 10.5, 0.8]],
					"tufts": true, "noise_amp": 0.8, "far_rise": 22.0, "buildings": false}}, true)
		"snow":
			t.merge({"sky": "sky_overcast.jpg", "sky_energy": 1.15, "sun_euler": Vector3(-38, -60, 0), "sun_energy": 0.55, "sun_color": Color(0.9, 0.94, 1.0),
				"ambient_energy": 1.35, "fog_color": Color(0.86, 0.89, 0.93), "fog_density": 0.0048,
				"road_albedo": "asphalt_snow_diffuse_1k.jpg", "road_tint": Color(1.25, 1.27, 1.3), "centre_color": Color(0.8, 0.5, 0.15),
				"grass_tex": "snow_02_diffuse_1k.jpg", "ground_tex": "snow_02_diffuse_1k.jpg", "green_tint": Color(1.2, 1.24, 1.32),
				"foliage_tone": Color(0.82, 0.9, 0.95), "frost": 0.5, "dry": 0.0, "grip": 0.72,
				"bake": {"tree_count": 1300, "tree_lat_min": 8.5, "tree_big_ratio": 0.35, "bush_rows": [[6.2, 9.5, 0.35]],
					"tufts": false, "noise_amp": 1.3, "far_rise": 46.0, "buildings": false}}, true)
		"sunset":
			# Mountain road in the last light: low orange sun, long shadows, warm haze.
			t.merge({"sky": "sky_dusk.jpg", "sky_energy": 1.15, "sun_euler": Vector3(-16, 62, 0), "sun_energy": 1.25, "sun_color": Color(1.0, 0.66, 0.4),
				"ambient_energy": 1.05, "fog_color": Color(0.78, 0.6, 0.52), "fog_density": 0.0026,
				"road_tint": Color(1.02, 0.94, 0.88), "green_tint": Color(0.62, 0.66, 0.3), "foliage_tone": Color(1.0, 0.86, 0.66),
				"bake": {"tree_count": 1400, "tree_lat_min": 8.5, "tree_big_ratio": 0.5, "bush_rows": [[5.9, 7.6, 0.6], [7.8, 10.5, 0.4]],
					"tufts": true, "noise_amp": 1.0, "far_rise": 30.0, "buildings": false}}, true)
		"coast":
			# Cliff road above the sea on a clear day: sea on the right (forward), bluff on the left.
			t.merge({"sun_euler": Vector3(-46, 150, 0), "sun_energy": 1.4, "fog_color": Color(0.72, 0.85, 0.95), "fog_density": 0.0017,
				"green_tint": Color(0.6, 0.72, 0.38), "sea": 16.0,
				"bake": {"tree_count": 500, "tree_lat_min": 10.0, "tree_big_ratio": 0.25, "bush_rows": [[5.9, 7.6, 0.45]],
					"tufts": true, "noise_amp": 0.7, "far_rise": 0.0, "sea_drop": 30.0, "sea_side_clear": 0.9, "buildings": false}}, true)
		"night":
			# Unlit mountain road at night: faint moonlight, the car's headlights do the work.
			t.merge({"sky": "sky_dusk.jpg", "sky_energy": 0.09, "sun_euler": Vector3(-52, -140, 0), "sun_energy": 0.16, "sun_color": Color(0.62, 0.72, 1.0),
				"shadows": false, "ambient_energy": 0.5, "fog_color": Color(0.02, 0.03, 0.05), "fog_density": 0.006,
				"road_tint": Color(0.85, 0.87, 0.95), "green_tint": Color(0.4, 0.55, 0.42), "foliage_tone": Color(0.42, 0.5, 0.56),
				"headlight": true, "fill_light": true, "fill_energy": 2.6, "chevron_radius": 75.0, "reflector_scale": 1.8,
				"bake": {"tree_count": 1300, "tree_lat_min": 8.5, "tree_big_ratio": 0.5, "bush_rows": [[5.9, 7.6, 0.55], [7.8, 10.5, 0.35]],
					"tufts": true, "noise_amp": 1.0, "far_rise": 36.0, "buildings": false}}, true)
		"rally":
			# Endless rally stage: unmarked gravel through misty woods (the mist also hides the stage being laid ahead).
			t.merge({"sky": "sky_mist.jpg", "sun_euler": Vector3(-36, 35, 0), "sun_energy": 1.1, "sun_color": Color(1.0, 0.94, 0.82),
				"ambient_energy": 1.0, "fog_color": Color(0.7, 0.73, 0.69), "fog_density": 0.006,
				"road_albedo": "forrest_ground_01_diffuse_1k.jpg", "road_tint": Color(1.02, 0.92, 0.78), "paint": 0.0,
				"grass_tex": "forest_floor_diffuse_1k.jpg", "green_tint": Color(0.62, 0.7, 0.45), "foliage_tone": Color(0.85, 0.9, 0.76),
				"dry": 0.3, "grip": 0.9, "chevron_radius": 60.0}, true)
		"rally_snow":
			# Rally stage in falling snow: packed snow road, slippery, white woods.
			t = get_theme("rally")
			t.merge({"sky": "sky_overcast.jpg", "sky_energy": 1.15, "sun_euler": Vector3(-38, -60, 0), "sun_energy": 0.55, "sun_color": Color(0.9, 0.94, 1.0),
				"ambient_energy": 1.35, "fog_color": Color(0.86, 0.89, 0.93), "fog_density": 0.0062,
				"road_albedo": "asphalt_snow_diffuse_1k.jpg", "road_tint": Color(1.25, 1.27, 1.3),
				"grass_tex": "snow_02_diffuse_1k.jpg", "ground_tex": "snow_02_diffuse_1k.jpg", "green_tint": Color(1.2, 1.24, 1.32),
				"foliage_tone": Color(0.82, 0.9, 0.95), "frost": 0.5, "dry": 0.0, "grip": 0.78}, true)
		"rally_dusk":
			# Rally stage in the last light: low orange sun through the trees, warm haze.
			t = get_theme("rally")
			t.merge({"sky": "sky_dusk.jpg", "sky_energy": 1.15, "sun_euler": Vector3(-16, 62, 0), "sun_energy": 1.25, "sun_color": Color(1.0, 0.66, 0.4),
				"ambient_energy": 1.05, "fog_color": Color(0.74, 0.58, 0.5), "fog_density": 0.0055,
				"road_tint": Color(1.04, 0.88, 0.72), "green_tint": Color(0.62, 0.66, 0.3), "foliage_tone": Color(1.0, 0.86, 0.66)}, true)
		"rally_night":
			# Rally stage at night: headlights on gravel, black woods.
			t = get_theme("rally")
			t.merge({"sky": "sky_dusk.jpg", "sky_energy": 0.09, "sun_euler": Vector3(-52, -140, 0), "sun_energy": 0.16, "sun_color": Color(0.62, 0.72, 1.0),
				"shadows": false, "ambient_energy": 0.5, "fog_color": Color(0.02, 0.03, 0.05), "fog_density": 0.006,
				"road_tint": Color(0.9, 0.84, 0.78), "green_tint": Color(0.4, 0.55, 0.42), "foliage_tone": Color(0.42, 0.5, 0.56),
				"headlight": true, "fill_light": true, "fill_energy": 2.6, "chevron_radius": 75.0, "reflector_scale": 1.8}, true)
		"sakura":
			# Spring morning on a mountain road lined with cherry trees in full bloom; petals in the air.
			t.merge({"sky": "sky_day.jpg", "sun_euler": Vector3(-40, 55, 0), "sun_energy": 1.25, "sun_color": Color(1.0, 0.95, 0.9),
				"ambient_energy": 1.1, "fog_color": Color(0.9, 0.84, 0.88), "fog_density": 0.0022,
				"green_tint": Color(0.56, 0.76, 0.4), "foliage_tone": Color(1, 1, 1), "blossom": 1.0, "petals": true, "dry": 0.15,
				"bake": {"tree_count": 2600, "tree_lat_min": 7.2, "tree_big_ratio": 0.85, "bush_rows": [[5.9, 7.6, 0.4]],
					"tufts": true, "noise_amp": 1.0, "far_rise": 30.0, "buildings": false}}, true)
		"city":
			# Downtown street circuit at dusk: low warm sun, glass reflecting the sky, shop fronts lit.
			t.merge({"sky": "sky_dusk.jpg", "sky_energy": 1.25, "sun_euler": Vector3(-13, 118, 0), "sun_energy": 0.95, "sun_color": Color(1.0, 0.68, 0.45),
				"shadows": true, "ambient_energy": 1.15, "fog_color": Color(0.62, 0.52, 0.56), "fog_density": 0.0021,
				"road_tint": Color(0.72, 0.73, 0.78), "rough_scale": 0.52, "puddles": 0.42, "centre_color": Color(0.85, 0.85, 0.8), "centre_dash": 1.0,
				"grass_tex": "concrete_pavement_diffuse_1k.jpg", "ground_tex": "concrete_pavement_diffuse_1k.jpg", "green_tint": Color(0.8, 0.8, 0.82),
				"foliage_tone": Color(0.85, 0.82, 0.7), "rail": "concrete", "dry": 0.0, "lamp_step": 14, "lamps_lit": true, "headlight": true,
				"bake": {"tree_count": 0, "tree_lat_min": 9.0, "tree_big_ratio": 0.0, "bush_rows": [], "tufts": false,
					"noise_amp": 0.0, "far_rise": 0.0, "buildings": true}}, true)
	return t


## Time of day and weather are the player's choice, not the course's (Penny 2026-11-17). The course
## keeps its scenery (trees, ground, snow, sea, city); the light comes from a preset.
const TIMES: Array[String] = ["", "day", "dusk", "night"]       ## "" = the course's own look
const WEATHERS: Array[String] = ["", "rain"]                   ## "" = clear
const LIGHT_KEYS: Array[String] = ["sky", "sky_energy", "sun_euler", "sun_energy", "sun_color", "shadows", "ambient_energy",
	"fog_color", "fog_density", "headlight", "fill_light", "fill_energy", "chevron_radius", "reflector_scale"]
## Theme each time preset borrows its light from, and the time each course theme is authored at.
const LIGHT_PRESET := {"day": "mountain", "dusk": "sunset", "night": "night"}
const NATIVE_TIME := {"sunset": "dusk", "night": "night", "city": "dusk", "rally_dusk": "dusk", "rally_night": "night"}
## Scenery colours are authored under their own light; these move them to another light (x mountain day).
const TINT := {"day": [Color(1, 1, 1), Color(1, 1, 1), Color(1, 1, 1)],
	"dusk": [Color(1.0, 0.86, 0.66), Color(1.24, 0.89, 0.83), Color(1.02, 0.94, 0.88)],
	"night": [Color(0.42, 0.5, 0.56), Color(0.8, 0.74, 1.17), Color(0.85, 0.87, 0.95)]}


static func native_time(theme_name: String) -> String:
	return String(NATIVE_TIME.get(theme_name, "day"))


## The theme as the player asked for it: time "" / day / dusk / night, weather "" / rain.
static func with_conditions(theme_name: String, time: String, weather: String) -> Dictionary:
	var t := get_theme(theme_name)
	var native := native_time(theme_name)
	if time != "" and time != native and LIGHT_PRESET.has(time):
		var light := get_theme(LIGHT_PRESET[time])
		for k: String in LIGHT_KEYS:
			if light.has(k):
				t[k] = light[k]
			elif t.has(k) and k in ["fill_light", "headlight"]:
				t[k] = false
		# scenery colours: back to daylight values, then into the new light
		var from: Array = TINT[native]
		var to: Array = TINT[time]
		for j in 3:
			var key: String = ["foliage_tone", "green_tint", "road_tint"][j]
			var c: Color = t[key]
			var f: Color = from[j]
			var g: Color = to[j]
			t[key] = Color(c.r / f.r * g.r, c.g / f.g * g.g, c.b / f.b * g.b)
		if time == "night" and bool((t["bake"] as Dictionary).get("buildings", false)):
			t["lamps_lit"] = true
		if time != "night" and theme_name == "city":
			t["headlight"] = false
	if weather == "rain" and float(t["frost"]) <= 0.0:
		var night := String(time if time != "" else native) == "night"
		if not night:
			t["sky"] = "sky_overcast.jpg"
			t["sky_energy"] = 0.8
			t["fog_color"] = Color(0.6, 0.63, 0.66)
		t["sun_energy"] = float(t["sun_energy"]) * 0.4
		t["fog_density"] = maxf(float(t["fog_density"]) * 1.8, 0.004)
		t["puddles"] = maxf(float(t.get("puddles", 0.0)), 0.6)
		t["rough_scale"] = minf(float(t["rough_scale"]), 0.5)
		t["road_tint"] = (t["road_tint"] as Color) * 0.82
		t["grip"] = float(t["grip"]) * 0.86
		t["rain"] = true
		t["headlight"] = true
	return t

