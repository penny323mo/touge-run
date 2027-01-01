extends SceneTree
## One binary stream per layer, sorted by physical grid location in cells.py.
var failed := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or not args[0] in ["trk16", "trk17", "trk18"] or not args[1].is_absolute_path():
		push_error("Supply route, absolute work directory and layer names")
		quit(2)
		return
	for layer in args.slice(2):
		var folder := args[1]
		var prefix := "res://game/assets/models/%s_" % args[0]
		if layer in ["woods","understory"]:
			_woods(folder.path_join("trees.csv" if layer == "woods" else "understory.csv"), prefix+layer,layer=="understory")
		elif layer == "boards" and args[0] == "trk18":
			var atlas := Image.new()
			if atlas.load_png_from_buffer(FileAccess.get_file_as_bytes(folder.path_join("atlas.png"))) != OK or atlas.get_size() != Vector2i(2048,2048):
				push_error("Invalid C1 sign atlas")
				failed = true
				continue
			_save(atlas, prefix + layer)
		elif layer == "markings":
			_markings(folder.path_join(layer + ".hkm"), prefix)
		else:
			_cells(folder.path_join(layer + ".hkm"), prefix + layer)
	quit(1 if failed else 0)


func _save(asset: Resource, key: String) -> void:
	var file := key + ".res"
	if ResourceSaver.save(asset, file, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("Cannot save " + file)
		failed = true
		return
	var readback := ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	if not readback or readback.get_class() != asset.get_class():
		push_error("Invalid readback for " + file)
		failed = true


func _markings(filename: String, prefix: String) -> void:
	var file := FileAccess.open(filename, FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "HKP1":
		push_error("Missing road paint")
		failed = true
		return
	var w := file.get_32()
	var h := file.get_32()
	var count := file.get_32()
	if mini(w,h)<1 or maxi(w,h)>4096 or count not in [2,4] or file.get_length() != 16+w*h*count:
		push_error("Invalid road paint")
		failed = true
		return
	var format := Image.FORMAT_RG8 if count == 2 else Image.FORMAT_RGBA8
	var mask := Image.create_from_data(w,h,false,format,file.get_buffer(w*h*count))
	_save(mask, prefix+"markings")
	print("Road paint ", mask.get_size())


func _cells(filename: String, name: String) -> void:
	var f := FileAccess.open(filename, FileAccess.READ)
	if not f or f.get_buffer(4).get_string_from_ascii() != "HKM1":
		failed = true
		push_error("Missing or invalid " + filename.get_file())
		return
	var lib := MeshLibrary.new()
	var cells := f.get_32()
	var triangles := 0
	for group in cells:
		var nv := f.get_32()
		var ni := f.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = f.get_buffer(nv * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = f.get_buffer(nv * 12).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = f.get_buffer(nv * 8).to_vector2_array()
		arrays[Mesh.ARRAY_COLOR] = f.get_buffer(nv * 16).to_color_array()
		arrays[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		if mesh.get_surface_count() != 1 or mesh.surface_get_array_index_len(0) != ni:
			failed = true
			push_error("Lost mesh in " + name)
			return
		lib.create_item(group)
		lib.set_item_mesh(group,mesh)
		triangles += ni / 3
	if cells == 0 or f.get_position() != f.get_length():
		failed = true
		push_error("Empty scene or invalid length for " + name)
		return
	print(name.get_file()," cells ",cells," triangles ",triangles)
	_save(lib,name)


func _woods(filename: String, key: String, shrubs: bool) -> void:
	var f := FileAccess.open(filename,FileAccess.READ)
	var spill := key == "res://game/assets/models/trk18_woods"
	var columns := 10 if spill else 9
	if not f or f.get_csv_line().size() != columns:
		failed = true
		push_error("Missing tree field")
		return
	var field := TreeField.new()
	var twisk := key.begins_with("res://game/assets/models/trk17_")
	var bounds: AABB
	if twisk:
		field.mesh = preload("res://tools/hk/twisk/foliage.gd").new().build(shrubs)
		bounds = field.mesh.get_aabb()
	elif shrubs:
		bounds = (load("res://game/assets/models/trk01_bushes.res") as TreeField).mesh.get_aabb()
	else:
		bounds = (load(Grove.LIBRARY) as MeshLibrary).get_item_mesh(Grove.CROWN).get_aabb()
	var spread := maxf(bounds.size.x,bounds.size.z)
	print("Crown ",bounds," width ",spread)
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and row[0].is_empty():
			continue
		if row.size() != columns:
			failed = true
			push_error("Incorrect tree field")
			return
		var height := row[3].to_float()/bounds.size.y
		var width := row[4].to_float()/spread
		var base := Vector3(row[0].to_float(), row[1].to_float()-bounds.position.y*height, row[2].to_float())
		if shrubs and twisk:
			# Ground the common fork under the downhill side of the fan.
			base.y -= minf(.29,.14*row[3].to_float())
		elif shrubs:
			# The crossed foliage image has a transparent lower margin.
			base.y -= .34*row[3].to_float()
		else:
			# Seat the downhill half of the root collar on a sloped bank.
			base.y -= clampf(width * .034, .16, .32)
		var axes := Basis(Vector3.UP,row[5].to_float()).scaled_local(Vector3(width,height,width))
		for v: Vector3 in [axes.x,axes.y,axes.z,base]:
			field.transforms.append_array([v.x,v.y,v.z])
		var wash := row[9].to_float() if spill else 1.
		if wash < 0. or wash > 1.:
			failed = true
			push_error("Invalid canopy lamp intensity")
			return
		field.colors.append(Color(row[6].to_float(),row[7].to_float(),row[8].to_float(),wash))
	if field.instance_count() == 0:
		failed = true
		return
	print("Woods ",field.instance_count())
	_save(field, key)
