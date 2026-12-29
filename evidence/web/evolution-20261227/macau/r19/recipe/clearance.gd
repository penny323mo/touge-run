extends SceneTree
# Sample visible district mesh across the full width at sill and driver height.
func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var road: Array = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json")).samples
	var probes := 0
	var hits := 0
	for id in lib.get_item_list():
		var mesh := lib.get_item_mesh(id)
		var bounds := mesh.get_aabb().grow(12.0)
		var tri := mesh.generate_triangle_mesh()
		for i in range(road.size()-1):
			var a: Array = road[i]
			var b: Array = road[i+1]
			var p := Vector3(a[0],a[1],a[2])
			if not bounds.has_point(p): continue
			var q := Vector3(b[0],b[1],b[2])
			var side := (q-p).cross(Vector3.UP).normalized()*minf(a[3],b[3])
			for step in 4:
				for h: float in [.45,1.5,2.5]:
					var c := p.lerp(q,step*.25)+Vector3.UP*h
					probes += 1
					var hit := tri.intersect_segment(c-side,c+side)
					if not hit.is_empty():
						hits += 1
						if hits <= 8: print(id," ",i*2," ",hit)
	print("district mesh probes ",probes," hits ",hits)
	quit(1 if hits or not probes else 0)
