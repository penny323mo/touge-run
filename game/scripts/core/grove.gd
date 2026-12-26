class_name Grove
extends RefCounted
## Survey transforms are shared by rendering, vehicle reflections and the
## road shadow compiler. Foliage in each cell has its own culling bounds.

const LIBRARY := "res://game/assets/models/grove.res"
const METRES := 156.0
const LAST_TIP := 391.0  # End of the soft fade in grove.gdshader.
# The canopy shader supplies its own sunlight, street wash and bounced
# window light. Do not compile variants for lights it never samples.
const CANOPY_LAYER := 1 << 1
const CROWN := 0
const GROVE := 1
const CEDAR := 2
const FIR := 3


static func species(course: String, big: bool) -> int:
	match course:
		"trk03", "trk03l", "trk14": return FIR if big else CEDAR
		"trk13": return CEDAR if big else FIR
		"trk02", "trk02l": return CROWN if big else CEDAR
		_: return CROWN if big else GROVE


static func survey(catalog: MeshLibrary, source: TreeField, course: String, big: bool) -> TreeField:
	var kind := species(course, big)
	var rows: Dictionary = catalog.get_meta("spreads")
	var widths: PackedByteArray = rows[course + ("_trees" if big else "_trees_b")]
	var out := TreeField.new()
	out.mesh = catalog.get_item_mesh(kind)
	out.colors = source.colors
	out.transforms = source.transforms.duplicate()
	# The original scan was vertically centred on its real foliage height.
	# Portrait card margins are not part of the tree.
	var scale := source.mesh.get_aabb().get_center().y * 2.0
	for i in out.instance_count():
		var offset := i * 12
		for axis in 9:
			out.transforms[offset + axis] *= scale
		if widths[i * 2] == 255:
			continue
		# Retain branch length along the verge. Only the cross-road dimension
		# is shortened and the trunk stays at the same surveyed origin.
		var theta := float(widths[i * 2 + 1]) * TAU / 256.0
		var side := Vector2(cos(theta), sin(theta))
		var trim := 1.0 - float(widths[i * 2]) / 255.0
		for a in range(offset, offset + 9, 3):
			var xz := Vector2(out.transforms[a], out.transforms[a + 2])
			xz -= side * (side.dot(xz) * trim)
			out.transforms[a] = xz.x
			out.transforms[a + 2] = xz.y
	return out


static func cells(track: Node3D, field: TreeField, label: String, material: ShaderMaterial) -> void:
	var buckets := {}
	for i in field.instance_count():
		var offset := i*12
		var cell := Vector2i(floori(field.transforms[offset+9]/METRES), floori(field.transforms[offset+11]/METRES))
		if not buckets.has(cell):
			buckets[cell] = [] as Array[int]
		buckets[cell].append(i)
	var parent := Node3D.new()
	parent.name = label
	track.add_child(parent)
	var mesh_bounds := field.mesh.get_aabb()
	for cell: Vector2i in buckets:
		var indices: Array[int] = buckets[cell]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = field.mesh
		batch.use_colors = true
		batch.instance_count = indices.size()
		var bounds := AABB()
		for j in indices.size():
			var k := indices[j]
			var pose := field.transform_at(k)
			var box := pose * mesh_bounds
			bounds = box if j == 0 else bounds.merge(box)
			batch.set_instance_transform(j, pose)
			batch.set_instance_color(j, field.colors[k])
		batch.custom_aabb = bounds.grow(.55)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Stand_%d_%d" % [cell.x, cell.y]
		mi.multimesh = batch
		mi.layers = CANOPY_LAYER
		mi.material_override = material
		# The shader eases into the haze before a whole stand can drop out.
		# Visibility is measured to the bounding-box centre. A large
		# stand may have a tree much nearer than that centre.
		mi.visibility_range_end_margin = 12.0
		mi.visibility_range_end = ceilf(LAST_TIP + batch.custom_aabb.size.length() * .5 + mi.visibility_range_end_margin)
		parent.add_child(mi)


static func canopy(catalog: MeshLibrary, theme: Dictionary, dapple: ImageTexture, shadow: float) -> ShaderMaterial:
	var image := Image.new()
	if image.load_png_from_buffer(catalog.get_meta("atlas_png")) != OK:
		push_error("Invalid tree atlas")
		return null
	image.generate_mipmaps()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/grove.gdshader")
	mat.set_shader_parameter("branch", ImageTexture.create_from_image(image))
	mat.set_shader_parameter("sun_dir", TrackTheme.sun_direction(theme))
	mat.set_shader_parameter("dapple", dapple)
	mat.set_shader_parameter("cloud_shadow", shadow)
	mat.set_shader_parameter("night", bool(theme.fill_light))
	mat.set_shader_parameter("rain", bool(theme.get("rain", false)))
	mat.set_shader_parameter("snow", float(theme.frost) > 0.0)
	mat.set_shader_parameter("blossom", float(theme.get("blossom",0.0)))
	mat.set_shader_parameter("twilight", float(theme.twilight))
	var tone: Color = theme.foliage_tone
	mat.set_shader_parameter("tone", Vector3(tone.r,tone.g,tone.b))
	return mat
