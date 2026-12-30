extends RefCounted
## Grade the approaches beside Hotel Guia and the reservoir. Never
## raise the existing terrain or edit the road spline, widths or mesh.
const Roads := preload("res://tools/guia/reservoir.gd")
const UPPER := AABB(Vector3(-155.,-100.,-892.),Vector3(141.,330.,141.))
const LOWER := AABB(Vector3(528.,-100.,-1470.),Vector3(239.,330.,492.))
const SIDE_STREETS := [
	[Vector2(-108.5,-793.14),Vector2(-123.95,-832.68),32.72,34.35],
	[Vector2(-105.54,-795.37),Vector2(-73.8,-849.58),32.72,42.1],
]


static func reservoir_corridor(p: Vector2) -> bool:
	if not LOWER.has_point(Vector3(p.x,0.,p.y)):
		return false
	if Roads.near_corridor(p,Roads.LOW,5.78) or Roads.near_corridor(p,Roads.WALK,2.31):
		return true
	for route: Array in [Roads.SOLO,Roads.BOSCO,Roads.INNER,Roads.FORK,Roads.TURN,Roads.OUT,Roads.POST]:
		if Roads.near_corridor(p,route,4.39):
			return true
	return false


static func limit(p: Vector2, previous: float) -> float:
	if LOWER.has_point(Vector3(p.x,0.,p.y)):
		return Roads.grade(p,previous)
	if p.x < -155. or p.x > -14. or p.y > -751. or p.y < -892.:
		return previous
	var h := previous
	for street: Array in SIDE_STREETS:
		var start: Vector2 = street[0]
		var end: Vector2 = street[1]
		var q := Geometry2D.get_closest_point_to_segment(p,start,end)
		var grade := lerpf(street[2],street[3],start.distance_to(q)/start.distance_to(end))
		var cut := maxf(0.,p.distance_to(q)-10.2)
		h = minf(h,grade-.44+cut*1.15)
	# Heritage platform and the nearest return of its garden wall.
	var wall := Geometry2D.get_closest_point_to_segment(p,Vector2(-96.1,-802.25),Vector2(-48.1,-779.))
	var dist := p.distance_to(wall)
	return minf(h,33.6+maxf(0.,dist-8.)*.92)


static func cut(library: MeshLibrary) -> int:
	var moved := 0
	for id in library.get_item_list():
		var original := library.get_item_mesh(id)
		if not (original.get_aabb().intersects(UPPER) or original.get_aabb().intersects(LOWER)):
			continue
		var a := original.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var adjusted := {}
		for j in v.size():
			var old := v[j]
			var y := limit(Vector2(old.x,old.z),old.y)
			if y < old.y-.001:
				v[j]=Vector3(old.x,y,old.z)
				adjusted[j]=true
		if adjusted.is_empty():
			continue
		var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var neighbours := {}
		for i in range(0,faces.size(),3):
			var one := faces[i]
			var two := faces[i+1]
			var three := faces[i+2]
			if adjusted.has(one) or adjusted.has(two) or adjusted.has(three):
				for k: int in [one,two,three]:
					neighbours[k]=Vector3.ZERO
		for i in range(0,faces.size(),3):
			var one := faces[i]
			var two := faces[i+1]
			var three := faces[i+2]
			if not (neighbours.has(one) or neighbours.has(two) or neighbours.has(three)):
				continue
			var n := (v[three]-v[one]).cross(v[two]-v[one])
			if n.y < 0.:
				n = -n
			for k: int in [one,two,three]:
				if neighbours.has(k):
					neighbours[k]+=n
		for j: int in neighbours:
			normal[j]=(neighbours[j] as Vector3).normalized()
		a[Mesh.ARRAY_VERTEX]=v
		a[Mesh.ARRAY_NORMAL]=normal
		var next := ArrayMesh.new()
		next.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		library.set_item_mesh(id,next)
		moved+=adjusted.size()
	print("Graded side street vertices ",moved)
	return moved
