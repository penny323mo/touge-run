extends RefCounted
## The scene stays in survey coordinates when the timed road is reversed.
## No asset lookup for the other Hong Kong event or a different weather pack.

const Walk := preload("res://game/scripts/core/harbour/walk.gd")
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
		rail.set_shader_parameter("harbour_twilight", theme.twilight)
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
		if lamps and theme.get("rain", false):
			ground.set_shader_parameter("rain_sheet", road.get_shader_parameter("puddles"))
		# Match the opposite carriageway to the active road material.
		ground.set_shader_parameter("carriageway", road.get_shader_parameter("albedo_tex"))
		ground.set_shader_parameter("asphalt_tint", road.get_shader_parameter("albedo_tint"))
	else:
		ground.set_shader_parameter("bedrock", _slope_texture(prefix+"granite.res"))
		ground.set_shader_parameter("woodland", _slope_texture(prefix+"canopy.res"))
	warm.append(Scenery.layer(track, prefix, "terrain", ground, 1320.0 if city else 2400.0))
	Scenery.layer(track, prefix, "hills", ground, 6400.0 if city else 3450.0)
	var shell := Scenery.facade_material(track, theme, city)
	if city:
		shell.set_shader_parameter("carriageway", road.get_shader_parameter("albedo_tex"))
		# Two fixed planes across the surveyed openings. Camera movement
		# drives the same gradual adjustment in chase, bonnet and replay.
		var ends: Array = def.tunnels[0]
		var backwards: bool = def.get("reverse_sun",false)
		var a := path.transform_at(ends[1 if backwards else 0]).origin
		var b := path.transform_at(ends[0 if backwards else 1]).origin
		var axis := Vector2(b.x-a.x, b.z-a.z).normalized()
		var openings := Vector4(axis.x,axis.y,-axis.dot(Vector2(a.x,a.z)),axis.dot(Vector2(b.x,b.z)))
		for lining: ShaderMaterial in [road,track.get_meta("rail_material"),shell]:
			lining.set_shader_parameter("salisbury_portals", openings)
		shell.set_shader_parameter("asphalt_tint", road.get_shader_parameter("albedo_tint"))
		Scenery.layer(track, prefix, "structures", shell, 500.)
		Scenery.layer(track, prefix, "viaduct", shell, 810.)
		# The ramp and opposite carriageway are one surveyed mesh. Keep the
		# engine cone off the walls and apply a dipped beam to the lining.
		if theme.get("headlight", false):
			var lining := shell.duplicate() as ShaderMaterial
			track.set_meta("harbour_tunnel_receiver", lining)
			warm.append(Scenery.layer(track, prefix, "tunnel", lining, 340., GuiaScenery.SHELTERED_TIER))
		else:
			Scenery.layer(track, prefix, "tunnel", shell, 340.)
		Scenery.layer(track, prefix, "skyline", shell, 6200.)
	else:
		# The city and mountain routes never share a material instance.
		# Reuse both linear data slots within the mobile sampler budget.
		shell.set_shader_parameter("lights_a", _slope_texture(prefix+"frontage.res"))
		shell.set_shader_parameter("lights_b", _slope_texture(prefix+"skyline.res"))
	# Only the raised district needs the low-beam cut-off. Keep the street,
	# road signs and backing structures on the regular spotlight.
	var houses := shell
	var layers := 1
	if not city and theme.get("headlight", false):
		houses = shell.duplicate() as ShaderMaterial
		layers = GuiaScenery.SHELTERED_TIER
		track.set_meta("twisk_facade_receiver", houses)
	warm.append(Scenery.layer(track, prefix, "district", houses, 840. if city else 1150., layers))
	Scenery.layer(track, prefix, "landmarks", shell, 1080. if city else 490.)
	var street := Scenery.layer(track, prefix, "street", shell, 315. if city else 232.)
	if houses != shell:
		# The sheltered walls never see the engine spotlight. Warm its
		# separate WebGL program on one real street cell before GO.
		warm.append(street)
	var canopy := Scenery.trees_for(track, theme, prefix, "HarbourTree" if city else "TwiskTree", warm)
	if city:
		GuiaScenery.light_canopy(track, canopy)
		canopy.set_shader_parameter("harbour_lamps", lamps)
		Walk.new().install(track, theme, lamps, warm)
		var bus := Scenery.material(track, theme, "sightseeing", true)
		bus.set_shader_parameter("harbour_lamps", lamps)
		var contact := ShaderMaterial.new()
		contact.shader = load("res://game/assets/shaders/standing_shadow.gdshader")
		contact.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
		contact.set_shader_parameter("cast_strength", 0.0 if theme.fill_light else minf(.51, .36 * theme.sun_energy))
		if track.has_meta("guia_light"):
			GuiaScenery._bind_light(track, contact)
		# The parked coach stands across a continuous .85 m race wall.
		# The unshadowed .78 m headlamps must not flash across the bay.
		contact.set_shader_parameter("lamps_on", theme.lamps_lit)
		contact.set_shader_parameter("wet", bool(theme.get("rain", false)))
		warm.append(Scenery.layer(track, prefix, "sightseeing", bus, 380., GuiaScenery.SHELTERED_TIER))
		warm.append(Scenery.layer(track, prefix, "standing_shadow", contact, 380.))
	var materials := [canopy, road]
	if not city:
		# The road and the two cars see the same forest openings. Keep
		# direct sunlight on the separate, grade-aware baked shadow strip.
		var cover := _slope_texture(prefix+"cover.res")
		var uv: Vector3 = cover.get_meta("projection")
		cover.set_meta("leaves", canopy.get_shader_parameter("branch"))
		cover.set_meta("conifer", false)
		track.set_meta("crown_map", cover)
		track.set_meta("crown_uv", uv)
		road.set_shader_parameter("crown_map", cover)
		road.set_shader_parameter("crown_uv", uv)
		canopy.set_shader_parameter("twisk", true)
		if theme.get("headlight", false):
			track.set_meta("twisk_beam_receiver", canopy)
			# The wet road already holds the filtered, mounted lens positions.
			# Avoid a GPU readback of every MultiMesh transform on startup.
			if theme.fill_light and theme.lamps_lit and track.has_meta("wet_lighting"):
				var wet := track.get_meta("wet_lighting") as WetLighting
				_twisk_lamps(wet.lamps, canopy)
				# Reuse the same mounted lenses and the vacant city sampler.
				houses.set_shader_parameter("city_lamps", canopy.get_shader_parameter("street_halo"))
				houses.set_shader_parameter("verge_uv", canopy.get_shader_parameter("halo_uv"))
		var brush := load(prefix+"understory.res") as TreeField
		Grove.cells(track,brush,"Understory",canopy)
		warm.append(track.get_node("Understory").get_child(0))
	track.set_meta("shutter_materials", materials)
	track.set_meta("survey_warm", warm)
	GuiaScenery._road_support(track, path)
	if city:
		GuiaScenery._grid(track, path)


static func _slope_texture(path: String) -> ImageTexture:
	var image := load(path) as Image
	if not image.has_mipmaps():
		image.generate_mipmaps()
	var tex := ImageTexture.create_from_image(image)
	if image.has_meta("projection"):
		tex.set_meta("projection", image.get_meta("projection"))
	return tex


## One local light field from the mounted lenses, after signs have reserved
## their clearance. R = falloff, GB = azimuth, A = lens altitude in mPD/512.
## Extend the border beyond the falloff for bilinear filtering at height.
static func _twisk_lamps(heads: PackedVector3Array, canopy: ShaderMaterial) -> void:
	var size := Vector2i(512,1536)
	var origin := Vector2(-2048.,-6336.)
	var pitch := 4.25
	var field := Image.create(size.x,size.y,false,Image.FORMAT_RGBA8)
	field.fill(Color(0,0,0,0))
	for lens: Vector3 in heads:
		var grid := (Vector2(lens.x,lens.z)-origin)/pitch-Vector2(.5,.5)
		var cell := Vector2i(grid.round())
		for y in range(maxi(0,cell.y-5),mini(size.y,cell.y+6)):
			for x in range(maxi(0,cell.x-5),mini(size.x,cell.x+6)):
				var d := grid-Vector2(x,y)
				var power := maxf(.005,1.-smoothstep(.6,3.9,d.length()))
				if power > field.get_pixel(x,y).r:
					var angle := d.normalized()*.5+Vector2(.5,.5)
					field.set_pixel(x,y,Color(power,angle.x,angle.y,lens.y/512.))
	canopy.set_shader_parameter("street_halo",ImageTexture.create_from_image(field))
	canopy.set_shader_parameter("halo_uv",Vector4(origin.x,origin.y,1./(size.x*pitch),1./(size.y*pitch)))
