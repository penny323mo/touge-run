extends RefCounted
## Baked resource batches for surveyed routes. The visibility radius is
## measured from the edge of each cell, not the route's world origin.

const SHADERS := "res://game/assets/shaders/"


static func layer(track: Node3D, prefix: String, key: String, mat: ShaderMaterial, distance: float, layers := 1) -> GeometryInstance3D:
	var cells := load(prefix + key + ".res") as MeshLibrary
	var first: MeshInstance3D
	for id in cells.get_item_list():
		var part := MeshInstance3D.new()
		part.name = key + str(id)
		part.mesh = cells.get_item_mesh(id)
		part.material_override = mat
		part.layers = layers
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.visibility_range_end = distance + .5 * part.mesh.get_aabb().size.length()
		part.visibility_range_end_margin = 20.
		track.add_child(part)
		if not first:
			first = part
	return first


static func material(track: Node3D, theme: Dictionary, file: String, city: bool) -> ShaderMaterial:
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



static func ground_material(track: Node3D, theme: Dictionary, city: bool, shader := "hk_ground") -> ShaderMaterial:
	var ground := material(track, theme, shader, city)
	ground.set_shader_parameter("paving", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	ground.set_shader_parameter("grass", TrackBuilder.ph("leafy_grass_diffuse_1k.jpg"))
	ground.set_shader_parameter("earth", TrackBuilder.ph("forrest_ground_01_diffuse_1k.jpg"))
	ground.set_shader_parameter("grain", TrackBuilder.tex("dapple"))
	ground.set_shader_parameter("crags", TrackBuilder.tex("crags"))
	return ground


static func facade_material(track: Node3D, theme: Dictionary, city: bool) -> ShaderMaterial:
	var shell := material(track, theme, "hk_building", city)
	shell.set_shader_parameter("aggregate", TrackBuilder.ph("asphalt_02_rough_1k.jpg"))
	shell.set_shader_parameter("crags", TrackBuilder.tex("crags"))
	if city:
		var surfaces := {"glass_a":"002_color", "glass_b":"003_color", "housing":"006_color",
				"lights_a":"002_emission", "lights_b":"003_emission"}
		for field: String in surfaces:
			shell.set_shader_parameter(field, load(TrackBuilder.TEX_DIR + "acg/facade" + surfaces[field] + ".jpg"))
	return shell


static func trees_for(track: Node3D, theme: Dictionary, prefix: String, name: String, warm: Array) -> ShaderMaterial:
	var grove := load(Grove.LIBRARY) as MeshLibrary
	var canopy := Grove.canopy(grove, theme, TrackBuilder.tex("dapple"), TrackBuilder._cloud_shadow(theme))
	var field := (load(prefix + "woods.res") as TreeField).duplicate() as TreeField
	if field.mesh == null:
		field.mesh = grove.get_item_mesh(Grove.CROWN) as ArrayMesh
	Grove.cells(track, field, name, canopy)
	var trees := track.get_node(name)
	warm.append(trees.get_child(0))
	return canopy
