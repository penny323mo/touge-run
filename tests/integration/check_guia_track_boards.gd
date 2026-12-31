extends SceneTree
## Inspect only the actual printed meshes. Existing wire, hotel signs and
## gantries cannot satisfy an advertising probe or invalidate an opening.
var route := TrackCatalog.build_path(TrackCatalog.get_def("TRK-15"))
var groups: Array[TriangleMesh] = []
var paint: Array[PackedColorArray] = []
var tests := 0
var failed := 0
var count := 0


func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	for k in 4:
		var id := lib.find_item_by_name("GuiaBanners"+str(k))
		_check(id>=0,"missing printed group "+str(k))
		if id<0:
			continue
		var mesh := lib.get_item_mesh(id)
		_check(mesh.get_surface_count()==1,"extra material")
		groups.append(mesh.generate_triangle_mesh())
		var a := mesh.surface_get_arrays(0)
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var colours: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var faces := PackedColorArray()
		for i in range(0,ids.size(),3):
			faces.append(colours[ids[i]])
		paint.append(faces)
	if groups.size()!=4:
		quit(1)
		return
	for span: Vector2i in [Vector2i(0,64),Vector2i(80,120),Vector2i(136,160)]:
		_row(0,span.x,span.y,-1.,.88,1.72)
	for span: Vector2i in [Vector2i(1704,1728),Vector2i(1744,1768),Vector2i(1776,1800)]:
		_row(1,span.x,span.y,1.,.98,2.04)
	_row(1,1872,1880,-1.,1.21,2.52)
	_row(1,1880,1904,-1.,1.39,2.32)
	_row(2,2056,2072,1.,1.02,2.05)
	_row(2,2080,2096,1.,1.02,2.05)
	_row(3,4612,4636,-1.,1.62,2.81)
	# Extended open intervals include the grid, stands, runoff, bridge
	# approaches, school and shared hairpin divider. Probe both sides.
	for gap: Vector2i in [Vector2i(65,79),Vector2i(121,135),Vector2i(161,254),
			Vector2i(1729,1743),Vector2i(1769,1775),Vector2i(1801,1871),
			Vector2i(1905,2055),Vector2i(2073,2079),Vector2i(2097,2226),
			Vector2i(4568,4611),Vector2i(4637,4664)]:
		for s in range(gap.x,gap.y+1):
			for side: float in [-1.,1.]:
				for h: float in [1.08,1.55,2.,2.68]:
					for tri in groups:
						_check(_hit(tri,s,side,h).is_empty(),"closed opening "+str(s))
	_check(count==36,"missing 8 m panels")
	print("Guia banners ",count," panels in ",groups.size()," cells, ",tests," probes, ",failed," failed")
	quit(1 if failed else 0)


func _edge(i: int,side: float) -> Vector3:
	return route.positions[i]+route.right(i)*(side*route.rail(i,side))


func _hit(tri: TriangleMesh,s: float,side: float,h: float) -> Dictionary:
	# s is the nominal two-metre survey station, including for reverse runs.
	var i := floori(s*.5)
	var p := _edge(i,side).lerp(_edge(i+1,side),s*.5-i)+Vector3.UP*h
	var n := route.right(i)*side
	var hit := tri.intersect_segment(p-n*.28,p+n*.36)
	if not hit.is_empty():
		var depth: float = (hit.position-p).dot(n)
		_check(depth>.025 and depth<.155,"print intersects lane or wire "+str(s))
	return hit


func _row(k: int,start: int,end: int,side: float,low: float,high: float) -> void:
	for at in range(start,end,8):
		count+=1
		var colours := {}
		for j in 24:
			var s := at+(j+.5)/3.
			for f: float in [.015,.15,.28,.43,.56,.67,.8,.98]:
				var h := lerpf(low,high,f)
				var hit := _hit(groups[k],s,side,h)
				_check(not hit.is_empty(),"missing face "+str(Vector2(s,h)))
				if not hit.is_empty():
					colours[paint[k][hit.face_index].to_html(false)]=true
			for h: float in [.79,low-.06,high+.06,2.92,3.50]:
				_check(_hit(groups[k],s,side,h).is_empty(),"blocked sightline "+str(s))
			_check(_hit(groups[k],s,-side,(low+high)*.5).is_empty(),"duplicate across road "+str(s))
			for h: float in [low+.03,(low+high)*.5,high-.03]:
				var i := floori(s*.5)
				var a := _edge(i,-1.).lerp(_edge(i+1,-1.),s*.5-i)+Vector3.UP*h
				var b := _edge(i,1.).lerp(_edge(i+1,1.),s*.5-i)+Vector3.UP*h
				_check(groups[k].intersect_segment(a,b).is_empty(),"lane blocked "+str(s))
		_check(colours.size()>=2,"blank print "+str(at))


func _check(ok: bool,reason: String) -> void:
	tests+=1
	if not ok:
		failed+=1
		if failed<6:
			print(reason)
