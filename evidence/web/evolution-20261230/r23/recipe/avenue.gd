extends SceneTree
## Test actual shipped district triangles. This is separate from general road
## clearance and the in-engine views. It cannot see HUD, foliage LOD or fog.
var cells: Array[TriangleMesh] = []
var road: TrackPath
var errors := 0


func _initialize() -> void:
	road = TrackCatalog.build_path(TrackCatalog.MACAU)
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var area := AABB(Vector3(74,-5,-413),Vector3(246,90,167))
	var tags := [0,0,0,0]
	var triangles := 0
	for i in lib.get_item_list():
		var mesh := lib.get_item_mesh(i)
		if not mesh.get_aabb().intersects(area):
			continue
		cells.append(mesh.generate_triangle_mesh())
		for k in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(k)
			var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += index.size()/3
			for j in pts.size():
				if not area.has_point(pts[j]):
					continue
				var a := colours[j].a
				if a > .782 and a <= .805:
					tags[0] += 1
				elif a > .805 and a < .835:
					tags[1] += 1
				elif a >= .835 and a < .88:
					tags[2] += 1
				elif a >= .88 and a <= .91:
					tags[3] += 1
	print("AVENUE cells ",cells.size()," triangles in cell bounds ",triangles," stone, lamps, glazing, relief vertices ",tags)
	if tags.min() == 0:
		errors += 1
	# A set-back south facade beside a projecting east wing. Check that
	# both letter centres on the new panel face the driver's approach.
	for x: float in [217.67,221.76]:
		frontage(944, Vector3(x,13.98,-310.27),"Lapa")
	# Approach-facing Waldo panel and street corner with the turned face.
	frontage(889,Vector3(230.68,20.2,-379.37),"Waldo")
	frontage(932,Vector3(231.94,16.6,-365.75),"Waldo return")
	var trees := load("res://game/assets/models/trk15_woods.res") as TreeField
	for base: Vector2 in [Vector2(255.5,-350.2),Vector2(245.9,-342.9),Vector2(226.5,-328.7),
		Vector2(215.4,-323.8),Vector2(205.5,-317.1),Vector2(195.,-311.1)]:
		var old_tree := false
		for i in trees.instance_count():
			var p := trees.transform_at(i).origin
			if Vector2(p.x,p.z).distance_to(base)<.16:
				old_tree = true
		var centre := Vector3(base.x,5.0,base.y)
		var trunk := false
		for axis in [Vector3.RIGHT,Vector3.BACK]:
			for cell in cells:
				if not cell.intersect_segment(centre-axis*.6,centre+axis*.6).is_empty():
					trunk = true
		print("PALM ",base," trunk ",trunk," duplicate ",old_tree)
		if not trunk or old_tree:
			errors += 1
	print("AVENUE errors ",errors)
	quit(1 if errors else 0)


func frontage(s: float, target: Vector3, label: String) -> void:
	var start := road.positions[road.index_at(s)] + 2.9 * Vector3.UP
	var end := target + start.direction_to(target) * 1.8
	var first := INF
	for mesh in cells:
		var hit := mesh.intersect_segment(start,end)
		if not hit.is_empty():
			first = minf(first,start.distance_to(hit.position))
	var delta := first-start.distance_to(target)
	print("SIGHT ",label," ",s," m offset ",snappedf(delta,.01))
	if absf(delta)>.52:
		errors += 1
