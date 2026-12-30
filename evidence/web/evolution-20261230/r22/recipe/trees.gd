extends SceneTree

func _initialize() -> void:
	var road := TrackCatalog.build_path(TrackCatalog.MACAU)
	var trees := load(OS.get_environment("VERIFY_WOODS") if OS.has_environment("VERIFY_WOODS") else "res://game/assets/models/trk15_woods.res") as TreeField
	var mesh := (load(Grove.LIBRARY) as MeshLibrary).get_item_mesh(Grove.CROWN) as ArrayMesh
	var v := PackedVector3Array()
	for i in mesh.get_surface_count():
		v.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	print("tree ",mesh.get_aabb()," vertices ",v.size()," count ",trees.instance_count())
	var hits := 0
	var max_depth := 0.0
	for i in trees.instance_count():
		var t := trees.transform_at(i)
		var near := road.nearest_index(t.origin)
		var d := t.origin - road.positions[near]
		if Vector2(d.x,d.z).length() > 28: continue
		var offset := absf(d.dot(road.right(near))) - road.rail(near)
		if offset > maxf(t.basis.x.length(),t.basis.z.length())*.84+1.0: continue
		var intrusion := -100.
		var floor_y := 0.
		for p in v:
			var point := t*p
			for k in range(near-7,near+8):
				var j := posmod(k,road.count()-1)
				var delta := point-road.positions[j]
				if delta.y < -.2 or delta.y > 4.3 or absf(delta.dot(road.forward(j)))>1.26: continue
				var depth := road.rail(j)-absf(delta.dot(road.right(j)))
				if depth > intrusion:
					intrusion = depth
					floor_y = delta.y
		if intrusion > -.10:
			print("%4d   %5.0fm   %5.2f    y%5.2f  %4.1f offset  %5.1f width %5.1f height  base%4.1f" % [i,road.distance_at(near),intrusion,floor_y,offset,t.basis.x.length(),t.basis.y.length(),d.y])
			hits += 1
			max_depth = maxf(max_depth,intrusion)
	print("hits ",hits," max ",max_depth)
	quit()
