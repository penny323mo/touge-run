extends SceneTree
# Sample the actual collision triangles, including the asymmetric running
# surface, independently from the mesh used for the street-clearance test.
func _physics(lap: TrackPath, bay: LisboaRunoff) -> TriangleMesh:
	var track:=Node3D.new()
	track.set_meta("runoff",bay)
	TrackBuilder._def={"reverse_sun":bay.reverse}
	TrackBuilder._collision(track,lap,false)
	var node:=track.get_node("TrackCollision").get_child(0) as CollisionShape3D
	var shape:=node.shape as ConcavePolygonShape3D
	var mesh:=TriangleMesh.new()
	mesh.create_from_faces(shape.get_faces())
	track.free()
	return mesh


func _initialize() -> void:
	var lap:=TrackCatalog.build_path(TrackCatalog.get_def("TRK-15"))
	var bay:=LisboaRunoff.new(lap,false)
	var physical:=_physics(lap,bay)
	var back:=lap.reversed()
	var reverse:=LisboaRunoff.new(back,true)
	var returning:=_physics(back,reverse)
	var mismatch:=.0
	var worst:=0.
	var missing:=0
	var ground:=TriangleMesh.new()
	var faces:=bay._floor()
	# Include the widened timed road as far as its normal section.
	for i in range(LisboaRunoff.FIRST,LisboaRunoff.FIRST+LisboaRunoff.EXTRA.size()-1):
		var a:=lap.positions[i]
		var b:=lap.positions[i+1]
		var x:=a-lap.right(i)*lap.rail(i,-1.)
		var y:=b-lap.right(i+1)*lap.rail(i+1,-1.)
		faces.append_array([x,y,a,a,y,b])
	var down:=0
	for i in range(0,faces.size(),3):
		var y:=(faces[i+1]-faces[i]).cross(faces[i+2]-faces[i]).y
		if y>=-.0001: down+=1
	ground.create_from_faces(faces)
	var obstructions: Array[TriangleMesh]=[]
	var names: Array[String]=[]
	var area:=AABB(Vector3(-771,2.,-342),Vector3(142.,8.,62.))
	for layer in ["district","landmarks"]:
		var lib:=load("res://game/assets/models/trk15_"+layer+".res") as MeshLibrary
		for id in lib.get_item_list():
			var mesh:=lib.get_item_mesh(id)
			if not mesh.get_aabb().intersects(area):continue
			names.append(layer+str(id)+lib.get_item_name(id))
			obstructions.append(mesh.generate_triangle_mesh())
	var samples:=0
	var hits:=0
	var counts:={}
	for xi in range(-3849,-3165):
		for zi in range(-1710,-1410):
			var pos:=Vector3(xi*.2,6.3,zi*.2)
			var support:=ground.intersect_segment(pos,pos+Vector3.DOWN*4.)
			if support.is_empty():continue
			var floor_pt: Vector3=support.position
			samples+=1
			var actual:=physical.intersect_segment(pos,pos+Vector3.DOWN*4.)
			var other:=returning.intersect_segment(pos,pos+Vector3.DOWN*4.)
			if actual.is_empty() or other.is_empty():
				missing+=1
			else:
				worst=maxf(worst,absf(floor_pt.y-actual.position.y))
				mismatch=maxf(mismatch,absf(actual.position.y-other.position.y))
			for j in obstructions.size():
				var hit:=obstructions[j].intersect_segment(floor_pt+Vector3.UP*3.32,floor_pt+Vector3.UP*.006)
				if not hit.is_empty():
					hits+=1
					var name:=names[j]
					if counts.get(name,0)<3:print("Hit ",name," ",hit.position," floor ",floor_pt.y)
					counts[name]=counts.get(name,0)+1
	print("Missing support ",missing," worst surface deviation m ",worst)
	print("Triangle errors ",down," samples ",samples," near-ground intersections ",hits," groups ",counts)
	var left:=bay.sides[1][1]-bay.sides[1][0]
	var approach:=lap.positions[LisboaRunoff.LAST+1]-lap.right(LisboaRunoff.LAST+1)*lap.rail(LisboaRunoff.LAST+1,-1.)
	var right:=bay.sides[1][0]-approach
	left.y=0.
	right.y=0.
	var angle:=rad_to_deg(left.angle_to(right))
	var f:=bay._floor()
	var r:=reverse._floor()
	if f.size()!=r.size(): missing+=1
	for i in mini(f.size(),r.size()):
		mismatch=maxf(mismatch,f[i].distance_to(r[i]))
		if i%3==0 and (f[i+1]-f[i]).cross(f[i+2]-f[i]).y>=-.0001: down+=1
	for j in bay.courses.size():
		for k in bay.courses[j].size():
			mismatch=maxf(mismatch,bay.courses[j][k].distance_to(reverse.courses[j][k]))
	print("Join degrees ",angle," max reverse error m ",mismatch)
	print("Widths at former edge, crossing, exit")
	for i in [928,930,932,936,946]:
		print("Section ",i," m ",lap.distance_at(i)," old ",lap.rail(i)*2," new ",lap.rail(i,-1.)+lap.rail(i,1.))
	var width_ok:=lap.rail(928,-1.)-lap.rail(928,1.)>5. and lap.rail(930,-1.)-lap.rail(930,1.)>4. and lap.rail(946,-1.)==lap.rail(946,1.)
	quit(int(missing>0 or worst>.01 or hits>0 or down>0 or angle>=8. or mismatch>.001 or samples<43000 or not width_ok))
