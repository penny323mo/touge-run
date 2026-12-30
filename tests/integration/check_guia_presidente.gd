extends SceneTree
## Read the same indexed mesh that the driver sees, independently of the
## procedural baker. Count the recesses on a continuous ray section.
const CENTRE := Vector3(-493.41625,0.,-308.68)
const RIGHT := Vector3(.99999139,0.,-.00414957)
const OUT := Vector3(.00414957,0.,.99999139)
var failures := 0
var checks := 0
var hotel: TriangleMesh


func _expect(condition: bool,reason: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FAIL ",reason)


func _front(x: float,y: float) -> float:
	var at := CENTRE+RIGHT*x+Vector3.UP*y
	var hit := hotel.intersect_segment(at+OUT*9.,at-OUT*6.)
	return OUT.dot(hit.position-at) if not hit.is_empty() else -99.


func _runs(a: float,b: float,fixed: float,across: bool) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var start := -INF
	for i in ceili((b-a)/.025)+1:
		var v := a+i*.025
		var depth := _front(v,fixed) if across else _front(fixed,v)
		var occupied := depth>=-1.17
		if not occupied or v>=b:
			if v-start>=.23 and start!=-INF:
				result.append((start+v)*.5)
			start=-INF
		elif start==-INF:
			start=v
	return result


func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_landmarks.res") as MeshLibrary
	var id := lib.find_item_by_name("president-hotel")
	if id<0:
		print("FAIL no named hotel")
		quit(1)
		return
	var mesh := lib.get_item_mesh(id)
	_expect(mesh.get_surface_count()==1,"landmark split into multiple draws")
	_expect(absf(mesh.get_aabb().end.y-79.9)<.002,"hotel roof moved")
	hotel=mesh.generate_triangle_mesh()
	# The original street level and the east/west corners of the coping.
	for corner in [Vector3(-517.3893,22.15,-301.2901),Vector3(-471.3273,22.15,-301.4299),
			Vector3(-517.168,9.95,-301.512),Vector3(-471.5522,9.95,-301.652)]:
		var distance := INF
		for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			distance=minf(distance,v.distance_to(corner))
		_expect(distance<.003,"podium anchor missing "+str(corner))
	for h: float in [31.02,39.27,58.50,66.75]:
		var piers := _runs(-20.,20.,h,true)
		print("Presidente piers ",h," ",piers.size())
		_expect(piers.size()==12,"expected twelve ribs surrounding eleven reveals")
		if piers.size()==12:
			_expect(piers[0]<-18.45 and piers[-1]>18.45,"tower still too narrow")
			for j in 11:
				_expect(_front((piers[j]+piers[j+1])*.5,h)>-1.60,"hole or missing glazing")
	for x: float in [-13.77,.17,13.64]:
		var bands := _runs(24.75,67.6,x,false)
		print("Presidente gold transoms ",x," ",bands)
		_expect(bands.size()==5,"expected five main transoms")
		if bands.size()==5:
			for j in 5:
				_expect(absf(bands[j]-(29.61+8.26*j))<.23,"wrong window grouping")
		_expect(_front(x,67.4)<-1.22 and _front(x,68.42)>-1.05,"wrong start of crown")
	# East return. The overhang turns back with separate curved brackets.
	var count := 0
	var above := false
	for j in 409:
		var p := CENTRE-OUT*(.5+.05*j)+Vector3.UP*78.12
		var hit := hotel.intersect_segment(p+RIGHT*23.,p+RIGHT*15.)
		var proud := not hit.is_empty() and RIGHT.dot(hit.position-p)>19.20
		if proud and not above:
			count+=1
		above=proud
	print("Presidente return brackets ",count)
	_expect(count>=5 and count<=7,"missing curved bracket row")
	print("Presidente ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
