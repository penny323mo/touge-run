extends RefCounted
## The scene stays in survey coordinates when the timed road is reversed.
## No asset lookup for the other Hong Kong event or a different weather pack.

const Scenery := preload("res://game/scripts/core/survey_scenery.gd")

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
	var lamps := false
	var ground := Scenery.ground_material(track, theme, city)
	if city:
		var lighting: Dictionary = track.get_meta("guia_light", {})
		var field := lighting.get("city_lamps") as ImageTexture
		lamps = theme.fill_light and field != null and field.get_format() == Image.FORMAT_RGBA8
		ground.set_shader_parameter("harbour_lamps", lamps)
		# Match the opposite carriageway to the active road material.
		ground.set_shader_parameter("carriageway", road.get_shader_parameter("albedo_tex"))
		ground.set_shader_parameter("asphalt_tint", road.get_shader_parameter("albedo_tint"))
	warm.append(Scenery.layer(track, prefix, "terrain", ground, 1320.0 if city else 2400.0))
	Scenery.layer(track, prefix, "hills", ground, 6400.0 if city else 3450.0)
	var shell := Scenery.facade_material(track, theme, city)
	if city:
		shell.set_shader_parameter("carriageway", road.get_shader_parameter("albedo_tex"))
		shell.set_shader_parameter("asphalt_tint", road.get_shader_parameter("albedo_tint"))
		Scenery.layer(track, prefix, "structures", shell, 500.)
		Scenery.layer(track, prefix, "viaduct", shell, 810.)
		Scenery.layer(track, prefix, "tunnel", shell, 340.)
		Scenery.layer(track, prefix, "skyline", shell, 6200.)
	warm.append(Scenery.layer(track, prefix, "district", shell, 840. if city else 1150.))
	Scenery.layer(track, prefix, "landmarks", shell, 1080. if city else 490.)
	Scenery.layer(track, prefix, "street", shell, 315. if city else 232.)
	var canopy := Scenery.trees_for(track, theme, prefix, "HarbourTree" if city else "TwiskTree", warm)
	if city:
		GuiaScenery.light_canopy(track, canopy)
		canopy.set_shader_parameter("harbour_lamps", lamps)
	var materials := [canopy, road]
	if not city:
		var brush := (load(prefix+"understory.res") as TreeField).duplicate() as TreeField
		brush.mesh = (load("res://game/assets/models/trk01_bushes.res") as TreeField).mesh
		var small := TrackBuilder._cutout(TrackBuilder.ph("imp_island_tree_02.png"), .74, .38, theme)
		Grove.cells(track,brush,"Understory",small)
		warm.append(track.get_node("Understory").get_child(0))
		materials.append(small)
	track.set_meta("shutter_materials", materials)
	track.set_meta("survey_warm", warm)
	GuiaScenery._road_support(track, path)
	if city:
		GuiaScenery._grid(track, path)
