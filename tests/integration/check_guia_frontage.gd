extends SceneTree
## Check the packed street mesh, not just the source polygons. These
## lanes are outside the race barriers. They give Xin Hua its depth.
var cells: Array[TriangleMesh] = []
var misses := 0
var probes := 0


func _initialize() -> void:
	var library := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var area := AABB(Vector3(-74.,2.,-326.),Vector3(94.,19.,24.))
	for id in library.get_item_list():
		var mesh := library.get_item_mesh(id)
		if area.intersects(mesh.get_aabb()):
			cells.append(mesh.generate_triangle_mesh())
	# OSM ways 408278865, 1113048054. Leave the turnouts at each end
	# out of the straight section. At least 3.2 m clear between kerbs.
	for z: float in [-311.405,-317.88]:
		for y: float in [4.26,5.44,6.07,7.38]:
			for line in range(-8,9):
				var a := Vector3(10.1,y,z+line*.20)
				var hit := _first_hit(a,Vector3(-54.6,y,a.z))
				_expect(hit.is_empty(),"lane obstructed "+str(a)+" "+str(hit.get("position")))
	for x: float in [-52.,-37.,-24.,-11.,1.]:
		var ceiling := _first_hit(Vector3(x,5.,-317.88),Vector3(x,15.,-317.88))
		var sky := _first_hit(Vector3(x,5.,-311.4),Vector3(x,16.,-311.4))
		_expect(not ceiling.is_empty() and ceiling.position.y>7.4 and ceiling.position.y<11.5,"missing undercroft "+str(x))
		_expect(sky.is_empty(),"blocked outer drive "+str(x))
		for z: float in [-317.88,-311.4]:
			var ground := _first_hit(Vector3(x,5.,z),Vector3(x,1.,z))
			_expect(not ground.is_empty() and ground.position.y>3.82 and ground.position.y<4.25,"missing carriageway "+str(Vector2(x,z)))
	# Step past the drop-off lane and into the actual entrance recess.
	for x: float in [-25.4,-24.5,-23.1,-22.2]:
		var wall := _first_hit(Vector3(x,6.2,-316.),Vector3(x,6.2,-329.))
		_expect(not wall.is_empty() and wall.position.z < -321.3 and wall.position.z > -326.2,"lobby depth "+str(x))
	print("Guia PJ frontage ",probes," checks, ",misses," failed, ",cells.size()," street batches")
	quit(1 if misses>0 else 0)


func _first_hit(a: Vector3,b: Vector3) -> Dictionary:
	var found := {}
	var d := INF
	for tri in cells:
		var hit := tri.intersect_segment(a,b)
		if not hit.is_empty() and a.distance_squared_to(hit.position)<d:
			d=a.distance_squared_to(hit.position)
			found=hit
	return found


func _expect(test: bool,reason: String) -> void:
	probes+=1
	if not test:
		misses+=1
		if misses<6:
			print(reason)
