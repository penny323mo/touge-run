class_name Landscape
extends RefCounted
## Scenery derived from the current course. Everything here is render-only and local
## to the track, so loading a different route cannot change a live car's reflections.

const MAP_SIZE := 512
const RELIEF := "res://game/assets/models/hinterland.res"
const SEGMENTS := 512
const BAYS := [0.62, 2.52]

# Basin and azimuth (in SEGMENTS) chosen at design time across both
# directions of each route. An extended road stays in its own valley.
const VALLEYS := {
	"trk01": Vector2i(1, 240), "trk01l": Vector2i(1, 240),
	"trk02": Vector2i(1, 76), "trk02l": Vector2i(1, 76),
	"trk05": Vector2i(1, 380), "trk05l": Vector2i(1, 380),
	"trk07": Vector2i(0, 192), "trk07l": Vector2i(0, 192),
	"trk08": Vector2i(0, 320), "trk09": Vector2i(2, 356),
	"trk11": Vector2i(0, 364), "trk13": Vector2i(2, 476),
}


## Keep the road's near atmosphere on everything, then add only the
## distant scattering within the ridgeline shader. Exponential fog on
## a compressed 800 m background would erase every alpine contour.
static func apply_valley_air(env: Environment, theme: Dictionary) -> void:
	if theme.get("rain", false) or theme.fill_light or theme.sky == "sky_mist.jpg":
		return # Driving visibility in rain, forest mist and darkness is unchanged.
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 0.0
	env.fog_depth_end = 462.0
	env.fog_depth_curve = 0.84
	env.fog_density = 0.35 if theme.sea > 0.0 else 0.383
	if theme.golden_hour:
		env.fog_density = 0.49
		env.fog_depth_curve = 0.72
	if theme.frost > 0.0:
		env.fog_density = 0.465
		env.fog_depth_curve = 0.57
		env.fog_depth_end = 346.0


static func build(track: Node3D, route: TrackPath, theme: Dictionary, trees: Array[TreeField], course_key: String) -> void:
	if theme["bake"]["buildings"]:
		return
	var bounds := AABB(route.positions[0], Vector3.ZERO)
	for point in route.positions:
		bounds = bounds.expand(point)
	var centre := bounds.get_center()
	var extent := maxf(bounds.size.x, bounds.size.z)
	if not trees.is_empty():
		var metres := maxf(512.0, extent + 128.0)
		var corner := Vector2(centre.x, centre.z) - Vector2.ONE * metres * 0.5
		var projection := Vector3(corner.x, corner.y, 1.0 / metres)
		var texture := crown_map(trees, projection)
		track.set_meta("crown_map", texture)
		track.set_meta("crown_uv", projection)
		for key: String in ["terrain_material", "road_material"]:
			if track.has_meta(key):
				var mat: ShaderMaterial = track.get_meta(key)
				mat.set_shader_parameter("crown_map", texture)
				mat.set_shader_parameter("crown_uv", projection)
				mat.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	var ridge := MeshInstance3D.new()
	ridge.name = "Ridgelines"
	var coast := float(theme["sea"]) > 0.0
	var snow := float(theme["frost"]) > 0.0
	var scale_y := 0.98 if snow else 0.8
	var radius := maxf(1450.0, bounds.size.length() * 0.9 + 650.0)
	var field := load(RELIEF)
	var side: int = field.get_meta("tile")
	var folds := Image.create_from_data(side, side, false, Image.FORMAT_RG8, field.get_meta("slope"))
	folds.generate_mipmaps()
	ridge.mesh = ranges(centre, radius, scale_y, course_key.hash(), coast, VALLEYS.get(course_key, Vector2i(-1, 0)))
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/ridgeline.gdshader")
	mat.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	mat.set_shader_parameter("haze", theme["fog_color"])
	mat.set_shader_parameter("mist", clampf((float(theme["fog_density"]) - 0.002) * 90.0, 0.0, 0.62))
	mat.set_shader_parameter("twilight", theme["twilight"])
	mat.set_shader_parameter("night", theme["fill_light"])
	mat.set_shader_parameter("snow", snow)
	mat.set_shader_parameter("coast", coast)
	mat.set_shader_parameter("crags", TrackBuilder.tex("crags"))
	mat.set_shader_parameter("folds", ImageTexture.create_from_image(folds))
	ridge.material_override = mat
	track.add_child(ridge)
	if coast:
		_valley(track, bounds, theme, course_key.hash())


## Hillside port, seen from the pass. The district faces vary with
## the coastline. Five instanced shapes share one distance/atmosphere shader.
static func harbour_layout(bounds: AABB, seed_value: int, sea: float) -> Array[Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var radius := maxf(700.0, Vector2(bounds.size.x, bounds.size.z).length() * 0.53 + 350.0)
	var centre := bounds.get_center()
	var groups: Array[Array] = [[], [], [], [], []]
	var cluster := 0
	for bearing: float in BAYS:
		var along := Vector3(sin(bearing), 0, -cos(bearing))
		var across := Vector3(-along.z, 0, along.x)
		var hub := rng.randf_range(-0.21, 0.21)
		var base_yaw := bearing + rng.randf_range(-0.43, 0.43)
		for k in range(-12, 13):
			var lane := k * 0.041 + rng.randf_range(-0.005, 0.005)
			# Offset the waterfront, service row and hillside terrace. Put
			# the tallest buildings around one centre in each neighbourhood.
			var stand := 1.02 + 0.112 * ((k + 12) % 3) + rng.randf_range(-0.02, 0.02)
			var plot := centre + radius * (along * stand + across * lane)
			var width := rng.randf_range(0.029, 0.068) * radius
			var density := 1.0 - smoothstep(0.02, 0.61, absf(lane - hub))
			var roof := radius * (0.021 + rng.randf_range(0.045, 0.161) * density)
			var kind := rng.randi_range(0, 3)
			if k == -4 + cluster * 2:
				kind = (cluster + 2) % 4
				width = 0.078 * radius
				roof = radius * (0.247 if cluster % 2 == 0 else 0.214)
			if cluster == 1 and k == 6:
				kind = 4
				width = radius * 0.044
				roof = radius * 0.323
			var floor_y := bounds.position.y - sea + 1.0
			var height := maxf(15.0, roof * 0.685 + 4.0)
			var yaw := Basis(Vector3.UP, base_yaw + 0.047 * float(k))
			var tint := Color(rng.randf(), (stand - 0.98) * 3.0, rng.randf())
			plot.y = floor_y + height * 0.5
			var block := Transform3D(yaw * Basis.from_scale(Vector3(width, height, width * 0.78)), plot)
			groups[kind].append({"pose": block, "colour": tint})
		cluster += 1
	return groups


static func _valley(track: Node3D, bounds: AABB, theme: Dictionary, seed_value: int) -> void:
	var library := load("res://game/assets/models/harbour.res") as MeshLibrary
	var groups := harbour_layout(bounds, seed_value, theme["sea"])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/valley.gdshader")
	mat.set_shader_parameter("sun_direction", TrackTheme.sun_direction(theme))
	mat.set_shader_parameter("haze", theme["fog_color"])
	mat.set_shader_parameter("night", theme["fill_light"])
	mat.set_shader_parameter("dusk", theme["twilight"])
	mat.set_shader_parameter("mist", clampf((float(theme["fog_density"]) - 0.002) * 140.0, 0.0, 1.0))
	var city := Node3D.new()
	city.name = "Valley"
	track.add_child(city)
	_foreshore(city, bounds, theme["sea"], mat)
	for kind in groups.size():
		if groups[kind].is_empty():
			continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.mesh = library.get_item_mesh(kind)
		mesh.instance_count = groups[kind].size()
		for i in mesh.instance_count:
			mesh.set_instance_transform(i, groups[kind][i].pose)
			mesh.set_instance_color(i, groups[kind][i].colour)
		var row := MultiMeshInstance3D.new()
		row.name = mesh.mesh.resource_name
		row.multimesh = mesh
		row.material_override = mat
		row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(row)


## Rasterise the two actual tree fields once. An alpha stamp is shared by all
## crowns of a given radius. No per-frame search or reflection camera.
static func crown_map(fields: Array[TreeField], projection: Vector3) -> ImageTexture:
	var cover := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGBA8)
	cover.fill(Color.BLACK)
	var stamps := {}
	for field in fields:
		var width := field.mesh.get_aabb().size.x
		var data := field.transforms
		for i in field.instance_count():
			var offset := i * 12
			var point := Vector2(data[offset + 9], data[offset + 11])
			var pixel := Vector2i((point - Vector2(projection.x, projection.y)) * (MAP_SIZE * projection.z))
			var size_x := Vector2(data[offset], data[offset + 2]).length()
			var radius := clampi(roundi(width * size_x * 0.48 * MAP_SIZE * projection.z), 1, 12)
			if not stamps.has(radius):
				var side := radius * 2 + 1
				var stamp := Image.create(side, side, false, Image.FORMAT_RGBA8)
				for y in side:
					for x in side:
						var dist := Vector2(x - radius, y - radius).length() / (radius + 0.5)
						var a := 0.94 * (1.0 - smoothstep(0.24, 1.0, dist))
						stamp.set_pixel(x, y, Color(1, 1, 1, a))
				stamps[radius] = stamp
			var brush: Image = stamps[radius]
			cover.blend_rect(brush, Rect2i(Vector2i.ZERO, brush.get_size()), pixel - Vector2i(radius, radius))
	# A single channel on the GPU, with mips for oblique rays.
	cover.convert(Image.FORMAT_R8)
	cover.generate_mipmaps()
	var texture := ImageTexture.create_from_image(cover)
	# Retain the R8 source for the cars, never read a texture back from WebGL.
	texture.set_meta("coverage", cover)
	return texture


## Closed mountain chains. Each profile has eight bands from the valley
## floor to the summit. Coast uses the same mesh with gaps below sea level.
static func ranges(centre: Vector3, radius: float, scale_y: float, seed_value: int, coast: bool, valley := Vector2i(-1, 0)) -> ArrayMesh:
	const ROWS := 9
	# The source has three low valleys, two alpine basins and one set of
	# headlands. There is no light, weather or camera input in this selection.
	var alpine := scale_y > 0.9
	var view := 5 if coast else (3 + posmod(seed_value, 2) if alpine else posmod(seed_value, 3))
	var yaw := posmod(seed_value * 43, SEGMENTS)
	if valley.x >= 0 and not alpine and not coast:
		view = valley.x
		yaw = valley.y
	var resource := load(RELIEF)
	var samples: PackedByteArray = resource.get_meta("grades")
	var widths := PackedFloat32Array([0.82, 1.63, 2.84, 4.64])
	var rings := 1 if coast else 3
	var count := rings * ROWS * SEGMENTS
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var contours := PackedVector2Array()
	var geology := PackedVector2Array()
	var indices := PackedInt32Array()
	points.resize(count)
	normals.resize(count)
	contours.resize(count)
	geology.resize(count)
	indices.resize(rings * SEGMENTS * 6 * (ROWS - 1))
	var cursor := 0
	for layer in rings:
		var start := layer * SEGMENTS * ROWS
		var offset := (view * 3 + layer) * SEGMENTS * (ROWS - 1)
		for i in SEGMENTS:
			var angle := TAU * i / SEGMENTS
			var radial := Vector2(cos(angle), sin(angle))
			var a := start + i * ROWS
			var b := start + ((i + 1) % SEGMENTS) * ROWS
			var station := (i + yaw) % SEGMENTS
			for row in ROWS:
				var t := maxf(0.0, float(row - 1) / float(ROWS - 2))
				var depth := lerpf(widths[layer], widths[layer + 1] - 0.018, t)
				var grade := -0.252
				if row == 0:
					depth -= 0.044
				else:
					var addr := offset + (row - 1) * SEGMENTS + station
					grade = float(samples.decode_s16(addr * 2)) / 64000.0
					if not alpine and not coast:
						grade = clampf(grade * (0.88 + 0.12 * layer) + 0.012 * (layer - 1), -0.182, 0.185)
				points[a + row] = centre + Vector3(radial.x, grade, radial.y) * depth * radius
				contours[a + row] = Vector2(layer, t)
				geology[a + row] = Vector2(grade, depth)
				if row < ROWS - 1:
					indices[cursor] = a + row
					indices[cursor + 1] = b + row
					indices[cursor + 2] = a + row + 1
					indices[cursor + 3] = b + row
					indices[cursor + 4] = b + row + 1
					indices[cursor + 5] = a + row + 1
					cursor += 6
		for i in SEGMENTS:
			var a := start + i * ROWS
			var prev := start + ((i + SEGMENTS - 1) % SEGMENTS) * ROWS
			var next := start + ((i + 1) % SEGMENTS) * ROWS
			for j in ROWS:
				var across := points[next + j] - points[prev + j]
				var slope := points[a + mini(j + 1, ROWS - 1)] - points[a + maxi(0, j - 1)]
				normals[a + j] = across.cross(slope).normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = contours
	arrays[Mesh.ARRAY_TEX_UV2] = geology
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


## A small planted peninsula and sea wall, not a shelf of towers in water.
## Use the same far-depth projection as the structures resting on it.
static func _foreshore(parent: Node3D, bounds: AABB, sea: float, material: ShaderMaterial) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := maxf(700.0, Vector2(bounds.size.x, bounds.size.z).length() * 0.53 + 350.0)
	var centre := bounds.get_center()
	centre.y = bounds.position.y - sea
	var base := 0
	for bearing: float in BAYS:
		var along := Vector3(sin(bearing), 0, -cos(bearing))
		var across := Vector3(-along.z, 0, along.x)
		for i in range(-18, 19):
			var lane := i * 0.04
			var edge := smoothstep(0.54, 0.72, absf(lane))
			var crest := 0.50 + 0.28 * cos(lane * 19.0) + 0.15 * sin(lane * 32.0)
			var outline := 0.89 + 0.036 * crest
			var tapers := [outline - 0.1, outline, outline + 0.021, 1.31, 1.38, 1.55]
			var levels := [-radius * 0.125, 1.2, 5.2 + crest * 3.0, 5.9, radius * (0.032 + 0.052 * crest), -radius * 0.15]
			for row in 6:
				var lift := lerpf(levels[row], -radius * 0.11, edge)
				st.set_uv2(Vector2(19.0 if row < 2 else 18.0, 1.0))
				st.set_color(Color(crest, 0.22, 0.18))
				st.add_vertex(centre + radius * (along * float(tapers[row]) + across * lane) + Vector3.UP * lift)
		for i in 36:
			for j in 5:
				var a := base + i * 6 + j
				for id: int in [a, a + 6, a + 1, a + 1, a + 6, a + 7]:
					st.add_index(id)
		base += 37 * 6
	st.generate_normals()
	var land := MeshInstance3D.new()
	land.name = "Quay"
	land.mesh = st.commit()
	land.material_override = material
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(land)
