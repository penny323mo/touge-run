extends SceneTree
## Read back the shipped walls. Survey footprints run clockwise in XZ.
## The two front blocks share a wall, not a dark seam down the arcade.
const FAI := [Vector2(-598.20,-320.87),Vector2(-579.64,-320.65),Vector2(-580.12,-308.03),Vector2(-597.90,-308.47)]
const WA := [Vector2(-579.64,-320.65),Vector2(-562.19,-319.99),Vector2(-562.34,-307.90),Vector2(-580.12,-308.03)]
const PIK := [Vector2(-572.43,-342.81),Vector2(-555.82,-342.54),Vector2(-555.96,-331.22),Vector2(-572.56,-331.49)]
const POU := [Vector2(-598.45,-342.48),Vector2(-581.25,-342.79),Vector2(-581.48,-330.77),Vector2(-598.46,-330.47)]
var blocks: Array[TriangleMesh] = []
var tints: Array[PackedColorArray] = []
var checks := 0
var failures := 0


func _expect(ok: bool,message: String) -> void:
	checks+=1
	if not ok:
		print("FAIL ",message)
		failures+=1


func _wall(a: Vector2,b: Vector2,t: float,h: float,material := false) -> float:
	var u := a.direction_to(b)
	var dir := Vector3(u.y,0.,-u.x)
	var pos := a.lerp(b,t)
	var at := Vector3(pos.x,h,pos.y)
	var result := -INF
	var code := -1.
	for j in blocks.size():
		var hit := blocks[j].intersect_segment(at+dir*2.1,at-dir*.07)
		if hit.is_empty():
			continue
		var depth := dir.dot(hit.position-at)
		if depth>result:
			code=tints[j][hit.face_index].a
			result=depth
	return code if material else result


func _roof(ring: Array,t: float) -> float:
	var p: Vector2 = ring[0].lerp(ring[3],t).lerp(ring[1].lerp(ring[2],t),.5)
	var at := Vector3(p.x,75.,p.y)
	var height := -INF
	for block in blocks:
		var hit := block.intersect_segment(at,at-Vector3.UP*15.)
		if not hit.is_empty():
			height=maxf(height,hit.position.y)
	return height


func _initialize() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var area := AABB(Vector3(-601.,12.,-345.),Vector3(48.,61.,41.))
	for id in lib.get_item_list():
		var mesh := lib.get_item_mesh(id)
		if not mesh.get_aabb().intersects(area):
			continue
		var colours := PackedColorArray()
		for s in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(s)
			var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			for k in range(0,order.size(),3):
				colours.append(paint[order[k]])
		blocks.append(mesh.generate_triangle_mesh())
		tints.append(colours)
	_expect(not blocks.is_empty(),"missing district")
	for tower in [[FAI,71.19,68.12],[WA,65.76,65.03],[PIK,71.23,68.12],[POU,71.06,68.12]]:
		var roof := _roof(tower[0],.35)
		var terrace := _roof(tower[0],.82)
		print("Kam lift head ",roof," terrace ",terrace)
		_expect(absf(roof-tower[1])<.015,"lift head not within surveyed height")
		_expect(absf(terrace-tower[2])<.015,"roof terrace absent")
	# Count projecting balcony rows, including the last parapet.
	for edge in [[FAI[2],FAI[3],18],[WA[2],WA[3],17],[PIK[1],PIK[2],18]]:
		var rows := 0
		var previous := false
		for j in 552:
			var next := _wall(edge[0],edge[1],.47,14.32+j*.1)>.78
			if next and not previous:
				rows+=1
			previous=next
		print("Kam balconies ",rows)
		_expect(rows==edge[2],"wrong number of balcony returns")
	# Enclosed gallery crosses Wa on the middle storey only.
	for row in [[10,true,false],[11,true,true],[12,false,true],[15,false,false]]:
		for j in 2:
			var depth := _wall(WA[1],WA[2],.33 if j==0 else .83,16.44+3.09*row[0])
			_expect(depth>-.04 and (depth>.69)==row[j+1],"missing or repeated east gallery")
	# At the rear Pou's side windows look into the courtyard. Inspect
	# the window tag at the sill and each intervening opaque pier.
	for y: float in [19.41,34.86,50.31]:
		for t: float in [.102,.294,.605,.812]:
			var glass := _wall(POU[1],POU[2],t,y,true)
			_expect(absf(glass-.86)<.012,"missing Pou court window")
		for t: float in [.22,.45,.745]:
			_expect(absf(_wall(POU[1],POU[2],t,y,true)-.604)<.012,"missing Pou pier")
		var reveal := _wall(PIK[2],PIK[3],.42,y-.98)
		_expect(is_finite(reveal) and reveal<.25,"east balcony wrapped across the whole court")
	print("Guia Kam ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
