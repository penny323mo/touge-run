extends RefCounted
## The scene stays in survey coordinates when the timed road is reversed.
## No asset lookup for the other Hong Kong event or a different weather pack.

const SHADERS := "res://game/assets/shaders/"

## Outward distance from the surveyed edge and top of the event barrier.
## The gutter in front of the low concrete upstand can take a tyre.
const UPSTAND := Vector2(.22, .49)
const STEEL := Vector2(-.055, .73)


static func paint(track: Node3D, def: Dictionary, road: ShaderMaterial) -> void:
	var key := TrackCatalog.file_key(def)
	var ink := load("res://game/assets/models/%s_markings.res" % key) as Image
	if not ink.has_mipmaps():
		ink.generate_mipmaps()
	if not def.get("circuit",false):
		track.set_meta("twisk", ink)
	road.set_shader_parameter("hk_ink", ImageTexture.create_from_image(ink))


## Traffic infrastructure is stored in one-metre rows facing Shek Kong.
## Reverse races see the same verge on the opposite side.
static func edge(image: Image, s: float, side: float) -> int:
	var m := maxi(0, floori(s))
	var kind := image.get_pixel(m%1024, m/1024).g8
	return kind & 3 if side < 0. else (kind >> 2) & 3


static func profile(ink: Image, path: TrackPath, index: int, side: float, rev: bool) -> Vector2:
	var s := path.distance_at(index)
	var kind := edge(ink, path.length-s if rev else s, -side if rev else side)
	return STEEL if kind==1 else UPSTAND


static func _layer(track: Node3D, prefix: String, key: String, mat: ShaderMaterial, distance: float) -> GeometryInstance3D:
	var cells := load(prefix + key + ".res") as MeshLibrary
	var first: MeshInstance3D
	for id in cells.get_item_list():
		var part := MeshInstance3D.new()
		part.name = key + str(id)
		part.mesh = cells.get_item_mesh(id)
		part.material_override = mat
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = distance + .5 * part.mesh.get_aabb().size.length()
		part.visibility_range_end_margin = 20.
		track.add_child(part)
		if not first:
			first = part
	return first


static func _material(track: Node3D, theme: Dictionary, file: String, city: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADERS + file + ".gdshader")
	mat.set_shader_parameter("wet", theme.get("rain", false))
	mat.set_shader_parameter("lit", theme.lamps_lit)
	mat.set_shader_parameter("night", theme.fill_light)
	mat.set_shader_parameter("urban", city)
	mat.set_shader_parameter("deck", TrackBuilder.ph(theme.sky))
	mat.set_shader_parameter("celestial", TrackTheme.sky_frame(theme))
	mat.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	mat.set_shader_parameter("twilight", theme.twilight)
	mat.set_shader_parameter("sky_energy", theme.sky_energy)
	if track.has_meta("guia_light"):
		GuiaScenery._bind_light(track, mat)
	return mat


static func install(track: Node3D, path: TrackPath, theme: Dictionary, def: Dictionary) -> void:
	var city := path.closed_survey
	var prefix := "res://game/assets/models/%s_" % TrackCatalog.file_key(def)
	var road: ShaderMaterial = track.get_meta("road_material")
	road.set_shader_parameter("grid_metres", 22.0 if city else path.length - TrackBuilder.FINISH_BEFORE_END_M)
	road.set_shader_parameter("hk_route", 1 if city else 2)
	if city:
		var rail: ShaderMaterial = track.get_meta("rail_material")
		var span := Vector2(TrackCatalog.HARBOUR.tunnels[0][0], TrackCatalog.HARBOUR.tunnels[0][1])
		rail.set_shader_parameter("harbour_span", span)
		road.set_shader_parameter("harbour_span", span)
		if ResourceLoader.exists(prefix + "light.res"):
			GuiaScenery._install_light(track, theme, prefix)
	var warm := []
	var ground := _material(track, theme, "hk_ground", city)
	ground.set_shader_parameter("paving", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	ground.set_shader_parameter("grass", TrackBuilder.ph("leafy_grass_diffuse_1k.jpg"))
	ground.set_shader_parameter("earth", TrackBuilder.ph("forrest_ground_01_diffuse_1k.jpg"))
	ground.set_shader_parameter("grain", TrackBuilder.tex("dapple"))
	ground.set_shader_parameter("crags", TrackBuilder.tex("crags"))
	warm.append(_layer(track, prefix, "terrain", ground, 1320.0 if city else 2400.0))
	_layer(track, prefix, "hills", ground, 6400.0 if city else 3450.0)
	var shell := _material(track, theme, "hk_building", city)
	shell.set_shader_parameter("aggregate", TrackBuilder.ph("asphalt_02_rough_1k.jpg"))
	shell.set_shader_parameter("crags", TrackBuilder.tex("crags"))
	if city:
		var surfaces := {"glass_a":"002_color", "glass_b":"003_color", "housing":"006_color",
				"lights_a":"002_emission", "lights_b":"003_emission"}
		for field: String in surfaces:
			shell.set_shader_parameter(field, load(TrackBuilder.TEX_DIR + "acg/facade" + surfaces[field] + ".jpg"))
		_layer(track, prefix, "structures", shell, 500.)
		_layer(track, prefix, "viaduct", shell, 810.)
		_layer(track, prefix, "tunnel", shell, 340.)
		_layer(track, prefix, "skyline", shell, 6200.)
	warm.append(_layer(track, prefix, "district", shell, 840. if city else 1150.))
	_layer(track, prefix, "landmarks", shell, 1080. if city else 490.)
	_layer(track, prefix, "street", shell, 315. if city else 232.)
	var grove := load(Grove.LIBRARY) as MeshLibrary
	var canopy := Grove.canopy(grove, theme, TrackBuilder.tex("dapple"), TrackBuilder._cloud_shadow(theme))
	var field := (load(prefix + "woods.res") as TreeField).duplicate() as TreeField
	field.mesh = grove.get_item_mesh(Grove.CROWN) as ArrayMesh
	Grove.cells(track, field, "HarbourTree" if city else "TwiskTree", canopy)
	var trees := track.get_node("HarbourTree" if city else "TwiskTree")
	warm.append(trees.get_child(0))
	var materials := [canopy, road]
	if not city:
		var brush := (load(prefix+"understory.res") as TreeField).duplicate() as TreeField
		brush.mesh = (load("res://game/assets/models/trk01_bushes.res") as TreeField).mesh
		var small := TrackBuilder._cutout(TrackBuilder.ph("imp_island_tree_02.png"), .74, .38, theme)
		Grove.cells(track,brush,"Understory",small)
		warm.append(track.get_node("Understory").get_child(0))
		materials.append(small)
	track.set_meta("shutter_materials", materials)
	track.set_meta("hk_warm", warm)
	GuiaScenery._road_support(track, path)
	if city:
		GuiaScenery._grid(track, path)
