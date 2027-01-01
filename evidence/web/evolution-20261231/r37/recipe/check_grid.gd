extends SceneTree
## Offline only. Invoke with --script /.../check_grid.gd -- /absolute/output
## Geometry comes from the district library, with no dependencies on the
## generators. The adjacent Python file uses double precision for clipping.
const DISTRICT := "res://game/assets/models/trk15_district.res"
const SURVEY := "res://web/guia.json"
const PREFIXES := ["GuiaPit","GuiaCrossing","GuiaStand","GuiaOceanus","GuiaJaiAlai","GuiaPalace","GuiaInternational","GuiaTerminal","GuiaSquare"]
var report := ""
var scratch := ""
var errors: Array[String] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or not args[0].begins_with("/"):
		_error("Expected -- /absolute/output-directory")
		return
	if DirAccess.make_dir_recursive_absolute(args[0])!=OK:
		_error("Could not create the evidence directory")
		return
	report=args[0].path_join("grid.json")
	var script := get_script() as Script
	var folder := ProjectSettings.globalize_path(script.resource_path).get_base_dir()
	# Some engine builds rebase the resource path for external scripts.
	var cli := OS.get_cmdline_args()
	for i in range(1,cli.size()):
		if cli[i-1] in ["--script","-s"] and cli[i].begins_with("/"):
			folder=cli[i].get_base_dir()
			break
	var helper := folder.path_join("check_grid.py")
	var tmp := args[0].path_join("tmp")
	if not FileAccess.file_exists(helper) or DirAccess.make_dir_recursive_absolute(tmp)!=OK:
		_error("Missing sibling check_grid.py or cannot create tmp in the output directory")
		return
	if not FileAccess.file_exists(SURVEY) or not FileAccess.file_exists(DISTRICT):
		_error("Missing web/guia.json or trk15_district.res")
		return
	var lib := load(DISTRICT) as MeshLibrary
	if lib==null:
		_error("District did not load as a MeshLibrary")
		return
	var run_id := "%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	scratch=tmp.path_join("faces-"+run_id+".bin")
	var stream := FileAccess.open(scratch,FileAccess.WRITE)
	if not stream:
		_error("Cannot open the temporary geometry stream")
		return
	stream.store_line(JSON.stringify({"schema":1,"run_id":run_id,"district_sha256":FileAccess.get_sha256(DISTRICT),
		"survey_sha256":FileAccess.get_sha256(SURVEY),"godot":Engine.get_version_info().string}))
	for id in lib.get_item_list():
		var label := lib.get_item_name(id)
		for prefix: String in PREFIXES:
			if label.begins_with(prefix):
				_write_cell(stream,lib,id,label)
				break
	stream.store_line(JSON.stringify({"end":true,"errors":errors}))
	stream.flush()
	var good := stream.get_error()==OK
	stream.close()
	if not good:
		_error("Failed writing the temporary geometry stream")
		return
	var lines := []
	var code := OS.execute("/usr/bin/env",["python3","-IB",helper,scratch,
			ProjectSettings.globalize_path(SURVEY),report],lines,true)
	print("".join(lines))
	if code not in [0,1] or not FileAccess.file_exists(report):
		_error("Geometry helper failed to complete, exit "+str(code))
		return
	var result: Variant=JSON.parse_string(FileAccess.get_file_as_string(report))
	if not result is Dictionary or result.get("run_id","")!=run_id or result.get("district_sha256","")!=FileAccess.get_sha256(DISTRICT):
		_error("Report hash mismatch or malformed JSON")
		return
	_clean()
	quit(0 if code==0 and result.get("status","")=="PASS" else 1)


func _write_cell(stream: FileAccess,lib: MeshLibrary,id: int,label: String) -> void:
	var mesh := lib.get_item_mesh(id) as ArrayMesh
	if mesh==null or mesh.get_surface_count()==0:
		errors.append(label+" missing or empty ArrayMesh")
		return
	for index in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(index)!=Mesh.PRIMITIVE_TRIANGLES:
			errors.append(label+" non-triangle surface "+str(index))
			continue
		var data := mesh.surface_get_arrays(index)
		if data.is_empty() or data[Mesh.ARRAY_VERTEX]==null:
			errors.append(label+" missing vertices in surface "+str(index))
			continue
		var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ids := PackedInt32Array()
		if data[Mesh.ARRAY_INDEX]!=null:
			ids=data[Mesh.ARRAY_INDEX]
		var encoded := vertices.to_byte_array()
		if encoded.size()!=vertices.size()*12:
			errors.append(label+" requires a standard float32 Godot build")
			continue
		stream.store_line(JSON.stringify({"cell":label,"library_id":id,"surface":index,
				"vertices":vertices.size(),"indices":ids.size()}))
		stream.store_buffer(encoded)
		if not ids.is_empty():
			stream.store_buffer(ids.to_byte_array())


func _clean() -> void:
	if not scratch.is_empty() and FileAccess.file_exists(scratch):
		if DirAccess.remove_absolute(scratch)!=OK:
			push_warning("Could not remove this run's temporary geometry stream")


func _error(message: String) -> void:
	_clean()
	push_error(message)
	if not report.is_empty():
		var file := FileAccess.open(report,FileAccess.WRITE)
		if file:
			file.store_line(JSON.stringify({"status":"ERROR","errors":[message]}))
			file.close()
	quit(2)
