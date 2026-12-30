extends SceneTree
## Cast against the packed game, including any overlapping original blocks.
## Each target is a roof elevation in game metres, not a ground survey.
var cells: Array[TriangleMesh] = []
var boxes: Array[AABB] = []
var failed := 0


func vertical(label: String,p: Vector2,target: float) -> void:
	var a := Vector3(p.x,206.,p.y)
	var b := Vector3(p.x,-10.,p.y)
	var roof := -99.
	for i in boxes.size():
		if not boxes[i].grow(.001).intersects_segment(a,b):
			continue
		if cells[i]==null:
			continue
		var hit := cells[i].intersect_segment(a,b)
		if not hit.is_empty():
			roof=maxf(roof,hit.position.y)
	print(label," ",p," Y ",roof," target ",target)
	if absf(roof-target)>.22:
		failed+=1


# Heights reported by the project include parapets and roof screens.
# A top-down ray at the centre of a roof only measures the slab.
func peak(lib: MeshLibrary,label: String,box: Rect2,expected: float) -> void:
	var top := Vector3(0.,-99.,0.)
	for id in lib.get_item_list():
		var m:=lib.get_item_mesh(id)
		var b:=m.get_aabb()
		if not box.intersects(Rect2(b.position.x,b.position.z,b.size.x,b.size.z)):
			continue
		var vertices: PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for v in vertices:
			if v.y>top.y and box.has_point(Vector2(v.x,v.z)):
				top=v
	print(label," maximum ",top," expected ",expected)
	if absf(top.y-expected)>.12:
		failed+=1


func _initialize() -> void:
	var district := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	for i in district.get_item_list():
		var mesh := district.get_item_mesh(i)
		if mesh.get_aabb().end.x < -510 or mesh.get_aabb().position.x>330:
			continue
		boxes.append(mesh.get_aabb())
		cells.append(mesh.generate_triangle_mesh())
	var axis := Vector2(.99777,.06667).normalized()
	var n := Vector2(axis.y,-axis.x)
	for probe: Vector2 in [Vector2(-23.,45.),Vector2(0.,45.),Vector2(23.,45.),Vector2(0.,70.)]:
		var point := Vector2(-408.14,-265.19)+axis*probe.x-n*probe.y
		vertical("StarWorld",point,90.59 if probe==Vector2(0.,45.) else 164.09)
	vertical("Xin Hua roof slab",Vector2(-8.,-338.),77.739-1.42)
	peak(district,"Xin Hua ribs",Rect2(-19.,-319.,26.,9.),77.739)
	vertical("Landmark main slab",Vector2(-302.,-368.),74.54)
	vertical("Landmark stone grille",Vector2(-289.23,-360.),80.09)
	vertical("Waldo roof slab",Vector2(216.,-378.),64.188-2.28)
	peak(district,"Waldo screen",Rect2(214.,-393.,16.,21.),64.188)
	print("ROOF errors ",failed)
	quit(1 if failed else 0)
