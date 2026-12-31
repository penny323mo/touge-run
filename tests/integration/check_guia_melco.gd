extends SceneTree
## Compare cross sections of the actual race road. No player data or renderer needed.

var failed := 0


func check(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ",message)


func offset(path: TrackPath,i: int,sign_side: float,add := 0.) -> Vector3:
	return path.positions[i]+path.right(i)*sign_side*(path.rail(i,sign_side)+add)


func inspect_walls(lap: TrackPath,rev: bool) -> void:
	var track := Node3D.new()
	track.set_meta("runoff", LisboaRunoff.new(lap,rev))
	TrackBuilder._def = {"guia":true, "reverse_sun":rev}
	TrackBuilder._collision(track,lap,false)
	var node := track.get_node("TrackCollision").get_child(0) as CollisionShape3D
	var mesh := TriangleMesh.new()
	mesh.create_from_faces((node.shape as ConcavePolygonShape3D).get_faces())
	track.free()
	# Compare both halves of the visible strip with the collision surface.
	var road := TrackBuilder._ribbon(lap,-4.7,4.7,0.,0.,true,TrackBuilder._def)
	var drawn: PackedVector3Array = road.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var max_grade := 0.
	var max_gap := 0.
	var centres := 0.
	var samples := 0
	for k in range(2284,2312):
		var row := lap.count()-2-k if rev else k
		var start := row*2
		for half in 2:
			var at := start + half
			var a := drawn[at]
			var b := drawn[at+1]
			var c := drawn[at+2]
			var normal := (b-a).cross(c-a).normalized()
			max_grade = maxf(max_grade,rad_to_deg(acos(clampf(absf(normal.y),0.,1.))))
			for w: Vector3 in [Vector3(.33,.33,.34),Vector3(.11,.69,.2),Vector3(.68,.17,.15)]:
				var p := a*w.x + b*w.y + c*w.z
				var hit := mesh.intersect_segment(p+Vector3.UP,p-Vector3.UP)
				if hit.is_empty(): continue
				max_gap = maxf(max_gap,absf(p.y-hit.position.y))
				samples += 1
		var axis := lap.positions[row]
		var frac := (axis-drawn[start]).length() / drawn[start+1].distance_to(drawn[start])
		centres = maxf(centres,drawn[start].lerp(drawn[start+1],frac).distance_to(axis))
	print("GRADE reverse ",rev," rays ",samples," slope degrees ",max_grade," surface error m ",max_gap," centre error m ",centres)
	check(samples==168 and max_grade<8. and max_gap<.003 and centres<.003,"driving surface and survey coincide")
	var err := 0.
	var through := 0
	var rays := 0
	for k in range(2262,2330):
		var i := lap.count()-2-k if rev else k
		var axis := lap.positions[i].lerp(lap.positions[i+1],.5)
		for side: float in [-1.,1.]:
			# Midpoints avoid shared-vertex intersection ambiguities.
			var face := offset(lap,i,side).lerp(offset(lap,i+1,side),.5)
			var outward := (face-axis).normalized()
			var top := Vector3.UP*.55
			var wall := mesh.intersect_segment(axis+top,face+top+outward*.4)
			rays += 1
			check(not wall.is_empty(),"missing collision face %d" % k)
			if not wall.is_empty():
				err = maxf(err,face.distance_to(wall.position-top))
			for d: float in [.16,.90,1.68]:
				var p := face-outward*d
				var ground := mesh.intersect_segment(p+top,p-top)
				rays += 1
				check(not ground.is_empty() and absf(ground.position.y-p.y)<.12,"floor near rail %d" % k)
			if axis.distance_to(face)-lap.rail(i) > 1.6:
				# The previous wall line now runs through open tarmac.
				var old := axis+outward*(lap.rail(i)+.32)
				if mesh.intersect_segment(axis+top,old+top).is_empty(): through += 1
	print("COLLISION reverse ",rev," rays ",rays," pass former wall ",through," max error ",err)
	check(through>=30 and err<.003,"new asphalt usable, steel and collision align")


func _initialize() -> void:
	var f := TrackCatalog.build_path(TrackCatalog.MACAU)
	var r := TrackCatalog.build_path(TrackCatalog.MACAU,true)
	var minimum := INF
	var jumps := 0
	var folds := 0
	var miss := 0.
	for i in range(2250,2340):
		minimum = minf(minimum,f.rail(i,-1.)+f.rail(i,1.))
		for side: float in [-1.,1.]:
			var j := r.count()-1-i
			var edge := offset(f,i,side)
			miss = maxf(miss,edge.distance_to(offset(r,j,-side)))
			if absi(f.nearest_index(offset(f,i,side,-.9),i)-i)>1: jumps += 1
			if absi(r.nearest_index(offset(r,j,-side,-.9),j)-j)>1: jumps += 1
			var a := offset(f,i,side,.15)
			var b := offset(f,i+1,side,.15)
			if (b-a).dot(f.forward(i))<=0. or (b-a).dot(f.forward(i+1))<=0.:
				folds += 1
	var entry := f.rail(2288,-1.) + f.rail(2288,1.)
	var exit := f.rail(2308,-1.) + f.rail(2308,1.)
	var gap := INF
	for i in range(2304,2313):
		var p := offset(f,2288,1.)
		p.y = 0.
		var a := offset(f,i,1.)
		var b := offset(f,i+1,1.)
		a.y = 0.
		b.y = 0.
		gap = minf(gap,p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b)))
	print("MELCO entry ",entry," exit ",exit," minimum ",minimum," gap ",gap," jumps ",jumps," folds ",folds," mismatch ",miss)
	check(absf(minimum-7.)<.02,"retain the narrow section")
	check(entry>=10. and entry<=11.,"entry fan")
	check(exit>8.5 and exit<=9.7 and exit<entry,"exit taper")
	check(gap>=1.2 and gap<=2.0,"narrow divider")
	check(miss<.003 and jumps==0 and folds==0,"reverse parity, projection and edges")
	inspect_walls(f,false)
	inspect_walls(r,true)
	print("MELCO errors ",failed)
	quit(int(failed!=0))
