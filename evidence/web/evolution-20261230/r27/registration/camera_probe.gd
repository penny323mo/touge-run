extends SceneTree
## Read-only, headless check against the three packed TRK-15 libraries.
## GUIA_MATCH_DIR must contain camera_fit.json. Write the JSON receipt there.
const PREFIX := "res://game/assets/models/trk15_"
var geometry := {}


func _point(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])


func _xyz(p: Vector3) -> Array:
	return [p.x,p.y,p.z]


func _first(a: Vector3,b: Vector3,subset: String="") -> Dictionary:
	var closest := INF
	var hit := {}
	for key: String in geometry:
		if subset!="" and key!=subset:
			continue
		var faces: PackedVector3Array=geometry[key]
		for i in range(0,faces.size(),3):
			var p=Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])
			if p==null or a.distance_to(p)>=closest:
				continue
			closest=a.distance_to(p)
			hit={"mesh":key,"hit":_xyz(p),"distance":closest,
				"face":[_xyz(faces[i]),_xyz(faces[i+1]),_xyz(faces[i+2])]}
	return hit


func _initialize() -> void:
	var dir := OS.get_environment("GUIA_MATCH_DIR")
	if not dir.is_absolute_path() or OS.get_environment("GUIA_TEST_PROFILE")!="isolated" or DisplayServer.get_name()!="headless":
		quit(2)
		return
	var fit: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("camera_fit.json")))
	var receipt := {"sha256":{},"trials":{},"hotel_corner_vertex_distance_m":{},"housing_vertex_distance_m":{}}
	for group in ["landmarks","district","terrain"]:
		var file: String=PREFIX+group+".res"
		var lib := load(file) as MeshLibrary
		receipt.sha256[file.get_file()]=FileAccess.get_sha256(file)
		for id in lib.get_item_list():
			var mesh:=lib.get_item_mesh(id)
			var box:=mesh.get_aabb()
			if box.end.x< -520 or box.position.x> -410 or box.end.z< -340 or box.position.z> -207:
				continue
			var faces:=mesh.get_faces()
			var local:=PackedVector3Array()
			for i in range(0,faces.size(),3):
				var a:=faces[i]
				var b:=faces[i+1]
				var c:=faces[i+2]
				if maxf(maxf(a.x,b.x),c.x)< -520 or minf(minf(a.x,b.x),c.x)> -410 or maxf(maxf(a.z,b.z),c.z)< -340 or minf(minf(a.z,b.z),c.z)> -207:
					continue
				local.append(a)
				local.append(b)
				local.append(c)
			if not local.is_empty():
				geometry[group+"-"+str(id)]=local
			if group=="landmarks" and lib.get_item_name(id)=="president-hotel":
				for key: String in fit.controls_xyz_uv_weight_scale:
					var point:=_point(fit.controls_xyz_uv_weight_scale[key])
					var nearest:=INF
					for v in local:
						nearest=minf(nearest,v.distance_to(point))
					receipt.hotel_corner_vertex_distance_m[key]=nearest
			if group=="district" and id==69:
				for key: String in fit.housing_check_xyz_uv:
					var point:=_point(fit.housing_check_xyz_uv[key])
					# The sign controls are edge midpoints. Verify both vertices.
					var offsets: Array=[-.55,.55] if key.begins_with("fascia") else [0.]
					for offset: float in offsets:
						var nearest:=INF
						for v in local:
							nearest=minf(nearest,v.distance_to(point+Vector3.UP*offset))
						receipt.housing_vertex_distance_m[key+"@"+str(offset)]=nearest
	for name: String in fit.trials:
		var pose: Dictionary=fit.trials[name]
		var eye:=_point(pose.eye)
		var aim:=_point(pose.target)
		var trial:={"centre":_first(eye,eye+eye.direction_to(aim)*140.),
			"floor":_first(eye,eye+Vector3.DOWN*12.),"above":_first(eye,eye+Vector3.UP*200.)}
		receipt.trials[name]=trial
		print(name," centre ",trial.centre.get("mesh","clear")," at ",trial.centre.get("distance",-1.),
			" m, below ",trial.floor.get("distance",-1.)," m, above ",trial.above.get("mesh","clear"))
	var out:=FileAccess.open(dir.path_join("camera_probe.json"),FileAccess.WRITE)
	if out==null:
		quit(1)
		return
	out.store_line(JSON.stringify(receipt,"  "))
	out.close()
	quit()
