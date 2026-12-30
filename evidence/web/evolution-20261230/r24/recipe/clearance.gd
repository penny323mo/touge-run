extends SceneTree
## Intersect the actual packed district, including the sloped flyovers.
## Check every 0.5 m, full paved width. Independently prove four overhead
## crossings with 5 longitudinal traces instead of just inferring from misses.
func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var road: Array = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json")).samples
	var probes := 0
	var hits := 0
	var sky := 0
	var rows := {}
	var minimum := 100.
	for id in lib.get_item_list():
		var name := lib.get_item_name(id)
		var span := name in ["Alameda","SaoFrancisco"]
		var mesh := lib.get_item_mesh(id)
		var bounds := mesh.get_aabb().grow(18.)
		var tri := mesh.generate_triangle_mesh()
		for i in range(road.size()-1):
			var a: Array = road[i]
			var b: Array = road[i+1]
			var p := Vector3(a[0],a[1],a[2])
			if not bounds.has_point(p):
				continue
			var q := Vector3(b[0],b[1],b[2])
			var side := (q-p).cross(Vector3.UP).normalized()*minf(a[3],b[3])
			for step in 4:
				var origin := p.lerp(q,step*.25)
				var station := i*2.+step*.5
				for h: float in [.45,1.5,2.5,3.85,4.55]:
					var c := origin+Vector3.UP*h
					probes += 1
					var hit := tri.intersect_segment(c-side,c+side)
					if not hit.is_empty():
						hits += 1
						if hits <= 8:
							print("intrusion ",id," ",station," m at ",h," ",hit.position)
				if not span:
					continue
				for lat: float in [-1.,-.5,0.,.5,1.]:
					var point := origin+side*lat
					var overhead := tri.intersect_segment(point,point+Vector3.UP*18.)
					sky += 1
					if overhead.is_empty():
						continue
					var clear: float = overhead.position.y - origin.y
					minimum = minf(minimum,clear)
					var key := 1356 if station < 1390 else 1424 if station < 1650 else 1923 if station < 1970 else 2007
					if not rows.has(key):
						rows[key]=[station,station,clear,{}]
					var row: Array=rows[key]
					row[0]=minf(row[0],station)
					row[1]=maxf(row[1],station)
					row[2]=minf(row[2],clear)
					row[3][lat]=true
	var ok := rows.size()==4 and probes>0 and not hits and minimum>=4.6
	for k in rows:
		var row: Array=rows[k]
		print("span ",k," m: ",row[0]," to ",row[1]," min clearance ",snappedf(row[2],.01)," m, lines ",row[3].size())
		ok = ok and row[3].size()==5 and absf((row[0]+row[1])*.5-k)<3.
	print("district mesh probes ",probes," hits ",hits," upward probes ",sky)
	quit(0 if ok else 1)
