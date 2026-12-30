extends SceneTree
## Seng Vo, OSM way 205784482. Probe the shipped geometry independently
## of frontages.json. Distances use the continuous edge of the raceway.
const EAST := Vector2(-424.56,-305.46)
const WEST := Vector2(-458.91,-305.32)
const CORNERS := [Vector2(-424.29,-316.89), EAST, WEST, Vector2(-458.62,-317.61)]
const BASE := 3.30
const ROOF := 66.0
var checks := 0
var failures := 0


func _initialize() -> void:
	var district := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var owners: Array[int] = []
	var area := AABB(Vector3(-458.,4.,-316.),Vector3(33.,59.,10.))
	for id in district.get_item_list():
		var mesh := district.get_item_mesh(id)
		if not mesh.get_aabb().encloses(area):
			continue
		var points := PackedVector2Array()
		var footing := PackedVector2Array()
		for surface in mesh.get_surface_count():
			var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				var p := Vector2(v.x,v.z)
				points.append(p)
				if v.y<BASE and p in CORNERS and not footing.has(p):
					footing.append(p)
		if footing.size()!=4:
			continue
		owners.append(id)
		_expect(mesh.get_surface_count()==1,"more than one material batch")
		var body := Geometry2D.convex_hull(footing)
		var envelope := Geometry2D.convex_hull(points)
		_street(body,envelope)
		_elevation(mesh.generate_triangle_mesh())
		_canopies(mesh.get_aabb(),envelope)
	_neighbors(district,area,owners)
	_neighbors(load("res://game/assets/models/trk15_landmarks.res") as MeshLibrary,area,[])
	_expect(owners.size()==1,"expected one Seng Vo block, found "+str(owners.size()))
	print("Guia Seng Vo ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)


# The original background housing and hotel must stay outside the interior.
# The box sits just inside the four walls, above the pavement and below the roof.
func _neighbors(library: MeshLibrary,area: AABB,skip: Array[int]) -> void:
	var planes := [Plane(Vector3.RIGHT,area.end.x),Plane(Vector3.LEFT,-area.position.x),
		Plane(Vector3.UP,area.end.y),Plane(Vector3.DOWN,-area.position.y),
		Plane(Vector3.BACK,area.end.z),Plane(Vector3.FORWARD,-area.position.z)]
	var count := 0
	for id in library.get_item_list():
		var mesh := library.get_item_mesh(id)
		if id in skip or not mesh.get_aabb().intersects(area):
			continue
		var faces := mesh.get_faces()
		for i in range(0,faces.size(),3):
			var bounds := AABB(faces[i],Vector3.ZERO).expand(faces[i+1]).expand(faces[i+2])
			if not bounds.intersects(area):
				continue
			var face := faces.slice(i,i+3)
			for plane: Plane in planes:
				face=Geometry3D.clip_polygon(face,plane)
				if face.is_empty():
					break
			if not face.is_empty():
				count+=1
	_expect(count==0,"other mesh faces inside Seng Vo "+str(count))


func _street(body: PackedVector2Array,envelope: PackedVector2Array) -> void:
	var road: Array = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json")).samples
	var edge := PackedVector2Array()
	# Both sides, plus the ends of a continuous strip surrounding station 1644.
	for k in range(790,856):
		var sample: Array=road[k]
		var p := Vector2(sample[0],sample[2])
		var span := Vector2(cos(sample[4]),-sin(sample[4]))*float(sample[3])
		edge.append(p+span)
		edge.insert(0,p-span)
	edge.append(edge[0])
	var wall_gap := _distance(body,edge)
	var ornament_gap := _distance(envelope,edge)
	_expect(wall_gap>=2.46,"inadequate main wall setback")
	_expect(ornament_gap>.001,"projection on the road")
	print("Seng Vo kerb to wall ",snappedf(wall_gap,.001)," m, to projected hull ",snappedf(ornament_gap,.001)," m")


# Godot returns a closed outline for convex_hull. Testing the whole hull
# catches a crossing between vertices, including any projecting fittings.
func _distance(a: PackedVector2Array,b: PackedVector2Array) -> float:
	if Geometry2D.is_point_in_polygon(a[0],b) or Geometry2D.is_point_in_polygon(b[0],a):
		return 0.
	var d := INF
	for i in range(1,a.size()):
		for j in range(1,b.size()):
			var pair := Geometry2D.get_closest_points_between_segments(a[i-1],a[i],b[j-1],b[j])
			d=minf(d,pair[0].distance_to(pair[1]))
	return d


func _elevation(tri: TriangleMesh) -> void:
	var axis := EAST.direction_to(WEST)
	var out := Vector2(axis.y,-axis.x)
	for offset: float in [6.88,27.61]:
		var p := EAST+axis*offset
		var head := _depth(tri,p,out,BASE+3.71)
		var door := _depth(tri,p,out,BASE+1.62)
		_expect(door>=0. and head-door>.76,"missing recessed shopfront at "+str(offset))
		# Count actual openings between proud spandrels, allowing changes
		# in storey pitch or headroom. Ignore fine joints below 60 cm.
		var openings := 0
		var run := 0
		for i in range(76,661):
			var d := _depth(tri,p,out,i*.1)
			if d>=.01 and d<.14:
				run+=1
				if run==6:
					openings+=1
			else:
				run=0
		_expect(openings==19,"upper window rows at "+str(offset)+" m: "+str(openings))
	var tops := PackedFloat32Array()
	for f: float in [.15,.51,.85]:
		var p := EAST.lerp(WEST,f)-out*5.8
		var start := Vector3(p.x,ROOF+6.,p.y)
		var hit := tri.intersect_segment(start,start-Vector3.UP*12.)
		tops.append(hit.position.y if not hit.is_empty() else 0.)
	_expect(absf(tops[0]-tops[2])<.1 and tops[0]>=ROOF-2.5 and tops[0]<=ROOF+.1,"missing flat roof")
	_expect(tops[1]>tops[0]+.6 and absf(tops[1]-ROOF)<2.,"missing or oversize lift head")
	print("Seng Vo roof levels ",tops)


func _depth(tri: TriangleMesh,p: Vector2,out: Vector2,y: float) -> float:
	var origin := Vector3(p.x,y,p.y)
	var n := Vector3(out.x,0.,out.y)
	var hit := tri.intersect_segment(origin+n*2.,origin-n*.1)
	return n.dot(hit.position-origin) if not hit.is_empty() else -1.


func _canopies(bounds: AABB,envelope: PackedVector2Array) -> void:
	var trees := load("res://game/assets/models/trk15_woods.res") as TreeField
	var crown := (load(Grove.LIBRARY) as MeshLibrary).get_item_mesh(Grove.CROWN)
	_expect(trees.instance_count()>0,"empty tree field")
	var nearest := INF
	for i in trees.instance_count():
		var xf := trees.transform_at(i)
		if not bounds.grow(3.).intersects(xf*crown.get_aabb()):
			continue
		var points := PackedVector2Array()
		for surface in crown.get_surface_count():
			var vertices: PackedVector3Array = crown.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				var point := xf*v
				points.append(Vector2(point.x,point.z))
		var gap := _distance(Geometry2D.convex_hull(points),envelope)
		nearest=minf(nearest,gap)
		_expect(gap>.32,"tree or wind envelope intersects building at "+str(xf.origin))
	print("Seng Vo crowns checked ",trees.instance_count(),", closest in 3 m search ",str(snappedf(nearest,.01)) if is_finite(nearest) else "none")


func _expect(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print(reason)
