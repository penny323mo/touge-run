extends SceneTree
## Use the actual game transforms. Reverse and extra laps need no additional resources.
const Survey := preload("res://game/scripts/core/street_survey.gd")
const DIR := "res://game/assets/models/"
var work := OS.get_environment("STREET_STAGE")


func _initialize() -> void:
	if work.is_empty():
		quit(1)
		return
	var packing := OS.get_environment("STREET_PACK") == "1"
	for course: Dictionary in TrackCatalog.every():
		var key := TrackCatalog.file_key(course)
		if not ResourceLoader.exists(DIR + key + "_buildings.res"):
			continue
		if packing:
			if not _pack(key):
				push_error("Survey roundtrip failed for " + key)
				quit(1)
				return
		else:
			_geometry(key, course)
	quit()


func _geometry(key: String, course: Dictionary) -> void:
	var out := FileAccess.open(work.path_join(key + ".site"), FileAccess.WRITE)
	var path := TrackCatalog.build_path(course)
	for at: String in ["day", "dusk", "dawn"]:
		var light := TrackTheme.with_conditions(course["theme"], at, "")
		out.store_buffer(PackedVector3Array([TrackTheme.sun_direction(light)]).to_byte_array())
	out.store_32(path.count())
	for i in path.count():
		out.store_buffer(PackedVector3Array([path.positions[i], path.right(i)]).to_byte_array())
	var blocks := load(DIR + key + "_buildings.res") as TreeField
	out.store_32(blocks.instance_count())
	out.store_buffer(blocks.transforms.to_byte_array())
	out.store_buffer(blocks.colors.to_byte_array())
	var trees := load(DIR + key + "_trees_b.res") as TreeField
	out.store_32(trees.instance_count())
	out.store_float(trees.mesh.get_aabb().end.y)
	out.store_buffer(trees.transforms.to_byte_array())
	# Get the exact installed poses, including the compressed bays on a bend.
	var block := Node3D.new()
	var theme := TrackTheme.with_conditions(course.theme, "night", "")
	TrackBuilder._road(block, path, TrackCatalog.ROAD_WIDTH * .5, theme, course)
	var kits := TrackBuilder._shopfronts(block, path, key, true)
	var mount := TrackBuilder.shop_mount().affine_inverse()
	var lights := PackedFloat32Array()
	for fit in kits.size():
		for xf: Transform3D in kits[fit]:
			var pose := xf * mount
			lights.append_array(PackedFloat32Array([pose.origin.x, pose.origin.z,
				pose.basis.x.x, pose.basis.x.z, pose.basis.z.x, pose.basis.z.z, float(fit)]))
	block.free()
	out.store_32(lights.size() / 7)
	out.store_buffer(lights.to_byte_array())
	out.close()


func _same(a: Resource, b: Resource) -> bool:
	return a != null and b != null and a.uv == b.uv and a.infill.transforms == b.infill.transforms \
		and a.infill.colors == b.infill.colors and a.pavement.get_data() == b.pavement.get_data() \
		and a.roofs.get_data() == b.roofs.get_data() \
		and a.spill.get_data() == b.spill.get_data()


func _pack(key: String) -> bool:
	var src := FileAccess.open(work.path_join(key + ".atlas"), FileAccess.READ)
	if src == null:
		return false
	var plan := Survey.new()
	plan.uv = Vector4(src.get_float(), src.get_float(), src.get_float(), src.get_float())
	var w := src.get_32()
	var h := src.get_32()
	var count := src.get_32()
	if count < 1 or count > 2048 or w < 1 or w > 4096 or h < 1 or h > 4096:
		return false
	plan.infill = TreeField.new()
	plan.infill.transforms = src.get_buffer(count * 48).to_float32_array()
	var colors := src.get_buffer(count * 16).to_float32_array()
	for i in count:
		plan.infill.colors.append(Color(colors[4*i], colors[4*i+1], colors[4*i+2], colors[4*i+3]))
	plan.pavement = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, src.get_buffer(w*h*4))
	plan.roofs = Image.create_from_data(w/2, h/2, false, Image.FORMAT_RGBA8, src.get_buffer(w*h))
	plan.spill = Image.create_from_data(w/2, h/2, false, Image.FORMAT_RGB8, src.get_buffer(w*h*3/4))
	if src.get_position() != src.get_length() or plan.pavement == null or plan.roofs == null or plan.spill == null:
		return false
	src.close()
	var label := key + "_street.res"
	var file := work.path_join(label)
	if ResourceSaver.save(plan, file, ResourceSaver.FLAG_COMPRESS) != OK or not _same(plan, load(file)):
		return false
	print(key, " parcels ", count, " pavement ", w, "x", h)
	return OS.get_environment("STREET_CHECK") != "1" or _same(plan, load(DIR + label))
