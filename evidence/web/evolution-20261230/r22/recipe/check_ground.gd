extends SceneTree
## Match by the original vertex in metres, including every seam and triangle.
func _initialize() -> void:
	var reference := load(OS.get_environment("REFERENCE_TERRAIN")) as ArrayMesh
	var cells := load("res://game/assets/models/trk15_terrain.res") as MeshLibrary
	if cells == null or reference == null or cells.get_item_list().size() < 2:
		push_error("Expected original terrain and a tiled candidate")
		quit(1)
		return
	var old := reference.surface_get_arrays(0)
	var points: PackedVector3Array = old[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = old[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = old[Mesh.ARRAY_NORMAL]
	var order: PackedInt32Array = old[Mesh.ARRAY_INDEX]
	var by_point := {}
	var triangles := {}
	for i in points.size():
		by_point[points[i]] = i
	for i in range(0,order.size(),3):
		triangles[Vector3i(order[i],order[i+1],order[i+2])] = true
	var errors := 0
	if triangles.size()*3 != order.size() or by_point.size() != points.size():
		errors += 1
	var count := 0
	var worst := 0.
	for id in cells.get_item_list():
		var mesh := cells.get_item_mesh(id) as ArrayMesh
		if mesh.get_surface_count() != 1 or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES:
			errors += 1
			continue
		var arr := mesh.surface_get_arrays(0)
		var xyz: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var ids := PackedInt32Array()
		for j in xyz.size():
			var k: int = by_point.get(xyz[j],-1)
			ids.append(k)
			if k<0 or colours[k] != cs[j]:
				errors += 1
			else:
				worst = maxf(worst,ns[j].distance_to(normals[k]))
		count += xyz.size()
		for j in range(0,indices.size(),3):
			if not triangles.erase(Vector3i(ids[indices[j]],ids[indices[j+1]],ids[indices[j+2]])):
				errors += 1
	print("ground cells ",cells.get_item_list().size()," unique ",points.size()," seam copies ",count-points.size(),
		" triangles ",order.size()/3," unmatched ",triangles.size()," max normal delta ",worst," errors ",errors)
	quit(1 if errors or triangles.size() or worst > .0001 else 0)
