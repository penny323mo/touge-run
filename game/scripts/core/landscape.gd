class_name Landscape
extends RefCounted
## Scenery derived from the current course. Everything here is render-only and local
## to the track, so loading a different route cannot change a live car's reflections.

const MAP_SIZE := 512
const SEGMENTS := 512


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
	ridge.mesh = ranges(centre, radius, scale_y, course_key.hash(), coast)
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
	mat.set_shader_parameter("dapple", TrackBuilder.tex("dapple"))
	ridge.material_override = mat
	track.add_child(ridge)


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


## Three mountain profiles, or a single row of offshore islands. At most
## 3,072 triangles in one batch. UV.x identifies the depth layer.
static func ranges(centre: Vector3, radius: float, scale_y: float, seed_value: int, coast: bool) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.0
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.49
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in (1 if coast else 3):
		var distance := radius * (1.0 + layer * 0.57)
		var start := layer * SEGMENTS * 2
		for i in SEGMENTS:
			var angle := TAU * i / SEGMENTS
			var radial := Vector2(cos(angle), sin(angle))
			var p := radial * (1.55 + layer * 0.23) + Vector2(19, 41) * layer
			var relief := noise.get_noise_2dv(p) * 0.10 + noise.get_noise_2dv(p * 5.0) * 0.012
			var peak := maxf(0.015, 0.083 + 0.043 * layer + relief) * scale_y
			if coast:
				# Leave gaps below the sea horizon and round off the headlands.
				peak = noise.get_noise_2dv(radial * 2.7) * 0.09 + relief * 0.38 - 0.022
			var base := centre + Vector3(radial.x, 0, radial.y) * distance
			st.set_uv(Vector2(layer, 0.0))
			st.add_vertex(base - Vector3.UP * distance * 0.24)
			st.set_uv(Vector2(layer, 1.0))
			st.add_vertex(base + Vector3.UP * distance * peak)
			var a := start + 2 * i
			var b := start + 2 * ((i + 1) % SEGMENTS)
			for idx: int in [a, b, a + 1, b, b + 1, a + 1]:
				st.add_index(idx)
	return st.commit()
