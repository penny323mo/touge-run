extends RefCounted
## C1 event on the outside carriageway. In reverse the same buildings,
## curb faces and tunnel lights remain fixed in survey space.
const Scenery := preload("res://game/scripts/core/survey_scenery.gd")
const PREFIX := "res://game/assets/models/trk18_"
const HEIGHT := .92


static func install(track: Node3D, path: TrackPath, theme: Dictionary, course: Dictionary) -> void:
	var road: ShaderMaterial = track.get_meta("road_material")
	road.set_shader_parameter("grid_metres", 22.)
	road.set_shader_parameter("hk_route", 3)
	var portals: Array = TrackCatalog.SHUTO.tunnels
	road.set_shader_parameter("c1_portals_a", Vector3(portals[0][0],portals[1][0],portals[2][0]))
	road.set_shader_parameter("c1_portals_b", Vector3(portals[3][0],portals[4][0],portals[5][0]))
	var warm := []
	var works := Scenery.material(track, theme, "c1_infrastructure", true)
	works.set_shader_parameter("aggregate", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	works.set_shader_parameter("noise_map", TrackBuilder.tex("dapple"))
	var sealed := PackedVector2Array()
	for span: Array in portals:
		sealed.append(Vector2(span[0],span[1]))
	works.set_shader_parameter("tubes", sealed)
	var boards := ShaderMaterial.new()
	boards.shader = load("res://game/assets/shaders/c1_signs.gdshader")
	if track.has_meta("road_sun"):
		var uv: Vector2 = road.get_shader_parameter("shade_layout")
		for material: ShaderMaterial in [works, boards]:
			material.set_shader_parameter("shade_layout", uv.abs())
			for field: String in ["shade_tile", "road_shade"]:
				material.set_shader_parameter(field, road.get_shader_parameter(field))
	warm.append(Scenery.layer(track, PREFIX, "deck", works, 550.))
	Scenery.layer(track, PREFIX, "bores", works, 560.)
	var key := "lit" if theme.fill_light else RoadSun.light_key(theme)
	var dome := "facets" if key=="day" else key+"_facets"
	var image := GuiaScenery.reflection_image(PREFIX+dome+".res")
	if image != null:
		track.set_meta("c1_domes", ImageTexture.create_from_image(image))
	var ground := Scenery.ground_material(track, theme, true, "c1_ground")
	warm.append(Scenery.layer(track, PREFIX, "terrain", ground, 1550.))
	var shell := Scenery.material(track, theme, "c1_building", true)
	var chart := solar_image(PREFIX+"solar.res")
	if chart != null:
		var solar := ImageTexture.create_from_image(chart)
		var uv := Vector4(-2368.,-4896.,1./(1856.*2.75),1./(1984.*2.75))
		var channel := Vector3.ZERO
		if RoadSun.available(theme):
			channel = {"day": Vector3.RIGHT, "dusk": Vector3.UP, "dawn": Vector3.BACK}[key]
		for layer: ShaderMaterial in [shell,ground]:
			layer.set_shader_parameter("solar",solar)
			layer.set_shader_parameter("solar_uv",uv)
			layer.set_shader_parameter("solar_channel",channel)
	shell.set_shader_parameter("aggregate", TrackBuilder.ph("asphalt_02_rough_1k.jpg"))
	var reverse: bool = course.get("reverse_sun", false)
	var atlas := load(PREFIX+"boards.res") as Image
	if not atlas.has_mipmaps():
		atlas.generate_mipmaps()
	boards.set_shader_parameter("atlas", ImageTexture.create_from_image(atlas))
	boards.set_shader_parameter("wet", theme.get("rain", false))
	boards.set_shader_parameter("lit", theme.lamps_lit)
	warm.append(Scenery.layer(track, PREFIX, "return" if reverse else "guidance", boards, 432.))
	track.set_meta("c1_reverse", reverse)
	warm.append(Scenery.layer(track, PREFIX, "district", shell, 1090.))
	Scenery.layer(track, PREFIX, "landmarks", shell, 2200.)
	Scenery.layer(track, PREFIX, "skyline", shell, 6200.)
	var canopy := Scenery.trees_for(track, theme, PREFIX, "TokyoTree", warm)
	canopy.set_shader_parameter("viaduct_lamps", true)
	track.set_meta("shutter_materials", [canopy, road])
	track.set_meta("survey_warm", warm)
	GuiaScenery._grid(track, path)


static func solar_image(filename: String) -> Image:
	if not ResourceLoader.exists(filename):
		return null
	var res := load(filename)
	if res == null or not res.has_meta("solar_png"):
		return null
	var image := Image.new()
	if image.load_png_from_buffer(res.get_meta("solar_png")) != OK:
		return null
	if image.get_size()!=Vector2i(1856,1984) or image.get_format()!=Image.FORMAT_RGBA8:
		return null
	return image
