extends SceneTree
## Compare equivalent tiled surveys vertex for vertex. No road samples
## are moved. Neighbouring triangle normals may change at the new cuts.
const Terraces := preload("res://tools/guia/guia_terraces.gd")

func _initialize() -> void:
	var reference := load(OS.get_environment("REFERENCE_TERRAIN")) as MeshLibrary
	var actual := load("res://game/assets/models/trk15_terrain.res") as MeshLibrary
	if not actual or not reference or actual.get_item_list()!=reference.get_item_list():
		quit(2)
		return
	var all_points := {}
	var moved := {}
	var seams := 0
	var worst := 0.
	var height_drop := 0.
	var errors := 0
	var face_count := 0
	for id in actual.get_item_list():
		var old := reference.get_item_mesh(id)
		var current := actual.get_item_mesh(id)
		var a := old.surface_get_arrays(0)
		var b := current.surface_get_arrays(0)
		if (current.get_surface_count()!=1 or old.get_surface_count()!=1
				or a[Mesh.ARRAY_INDEX]!=b[Mesh.ARRAY_INDEX] or a[Mesh.ARRAY_COLOR]!=b[Mesh.ARRAY_COLOR]
				or a[Mesh.ARRAY_VERTEX].size()!=b[Mesh.ARRAY_VERTEX].size()):
			errors += 1
			continue
		var old_v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var v: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = b[Mesh.ARRAY_INDEX]
		face_count+=index.size()/3
		var changes := {}
		for i in v.size():
			var p := old_v[i]
			var xy := Vector2(p.x,p.z)
			var lim := Terraces.limit(xy,p.y)
			var should_drop := lim < p.y-.001
			if v[i].x!=p.x or v[i].z!=p.z or not v[i].is_finite() or not normals[i].is_finite() or absf(normals[i].length()-1.)>.001:
				errors+=1
			if absf(v[i].y-(lim if should_drop else p.y))>.0001:
				errors+=1
			if should_drop:
				changes[i]=true
				moved[p]=true
				height_drop=maxf(height_drop,p.y-v[i].y)
			if all_points.has(p):
				seams+=1
				if all_points[p]!=v[i]:
					errors+=1
			all_points[p]=v[i]
		var adjacent := {}
		for j in range(0,index.size(),3):
			if changes.has(index[j]) or changes.has(index[j+1]) or changes.has(index[j+2]):
				for k in 3:
					adjacent[index[j+k]]=true
		for i in normals.size():
			if not adjacent.has(i):
				worst=maxf(worst,normals[i].distance_to(a[Mesh.ARRAY_NORMAL][i]))
	print("Ground cells ",actual.get_item_list().size()," triangles ",face_count," unique ",all_points.size(),
		" seams ",seams," moved ",moved.size()," largest cut ",height_drop," metres, outside normal delta ",worst," errors ",errors)
	quit(1 if errors or moved.is_empty() or seams==0 or worst>.002 else 0)
