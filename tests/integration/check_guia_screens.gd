extends SceneTree
## Verify the actual district batch in both directions. The existing
## concrete parapets and tubes cannot satisfy the outer skin probes.
var misses := 0
var probes := 0


func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var mesh := lib.get_item_mesh(lib.find_item_by_name("Alameda"))
	var tri := mesh.generate_triangle_mesh()
	var spec := GuiaScenery.DECK
	var pair := GuiaScenery.CROSSINGS
	var axis := Vector3(spec.y,0.,1.).normalized()
	var road: Array = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json")).samples
	for k: int in [0,2]:
		var c := Vector3(pair[k],pair[k+1],spec.x)
		var near := Vector3.ZERO
		var closest := INF
		for entry: Array in road:
			var p := Vector3(entry[0],entry[1],entry[2])
			if p.distance_squared_to(c)<closest:
				near=p
				closest=p.distance_squared_to(c)
		var minimum := INF
		for side: float in [1.,-1.]:
			var normal := Vector3.UP.cross(axis)*side
			_check_ink(mesh,c,normal,spec.z*.5,k==0)
			for i in range(-101,102):
				var at := c+axis*(i*.25)
				var grade := tri.intersect_segment(at+Vector3.UP*2.5,at-Vector3.UP*1.5)
				_expect(not grade.is_empty(),"missing cross street at "+str(at))
				if grade.is_empty():
					continue
				for y: float in [-.34,.15,1.2,2.4,2.82]:
					var start: Vector3 = grade.position+normal*(spec.z*.5)+Vector3.UP*y
					var hit := tri.intersect_segment(start+normal*.5,start+normal*.075)
					_expect(hit.is_empty()==(y>2.5),"hoarding coverage "+str(start))
			# Include both lower ribs, the outer edge and the unimpeded
			# road below the slightly wider screen and retaining channels.
			for line in range(-7,8):
				for j in range(31):
					var p := c+axis*line+normal*(j*.1)
					p.y=near.y
					var up := tri.intersect_segment(p,p+Vector3.UP*10.)
					if up.is_empty():
						_expect(j>22,"absent deck "+str(p))
					else:
						var clear: float = up.position.y-p.y
						minimum=minf(minimum,clear)
						_expect(clear>5.55 and (j<27 or clear>6.4),"low fixture "+str(p))
		print("Alameda ",c.x," minimum ",snappedf(minimum,.001)," m above nearest road sample")
	print("Guia race screens ",probes," checks, ",misses," failed")
	quit(1 if misses else 0)


func _check_ink(mesh: Mesh,c: Vector3,n: Vector3,half_width: float,east: bool) -> void:
	var a := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var right := Vector3.UP.cross(n)
	var count := 0
	var left := INF
	var end := -INF
	for j in range(0,ids.size(),3):
		var d := pts[ids[j]]-c
		if absf(d.dot(n)-half_width-.207)>.0015 or absf(d.dot(right))>15.:
			continue
		var b := pts[ids[j+1]]-c
		var f := pts[ids[j+2]]-c
		_expect(normals[ids[j]].dot(n)>.995 and (f-d).cross(b-d).dot(n)>-1.e-6,"ink faces away")
		for v: Vector3 in [d,b,f]:
			left=minf(left,v.dot(right))
			end=maxf(end,v.dot(right))
			_expect(v.y>.82 and v.y<3.6,"letter outside trim")
		count+=1
	_expect(count>300 and end>9. and end<11.5 and (left>-4. and left< -2. if east else left< -9.),"missing or mirrored print")


func _expect(ok: bool,why: String) -> void:
	probes+=1
	if not ok:
		misses+=1
		if misses<6:
			print(why)
