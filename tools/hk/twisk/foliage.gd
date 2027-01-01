extends RefCounted
## Local broadleaf forms for the surveyed tree and understory transforms.
## The branch atlas is shared with Grove. Shapes are made offline and saved
## in the two TreeFields, not rebuilt per instance or per race.
var pos := PackedVector3Array()
var normals := PackedVector3Array()
var uv := PackedVector2Array()
var kind := PackedVector2Array()
var indices := PackedInt32Array()
var rng := RandomNumberGenerator.new()


func _radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0.,sin(angle))


func _branch(a: Vector3, b: Vector3, radius: float, tip: float, faces: int) -> void:
	var axis := (b-a).normalized()
	var u := axis.cross(Vector3.BACK).normalized()
	var v := u.cross(axis)
	var start := pos.size()
	for end in 2:
		for k in faces+1:
			var t := float(k)/faces
			var n := u*cos(TAU*t)+v*sin(TAU*t)
			pos.append(b+n*tip if end else a+n*radius)
			normals.append(n)
			uv.append(Vector2((773.+244.*t)/1024.,.06 if end else .98))
			kind.append(Vector2(0.,.84 if end else .72))
			if not end and k<faces:
				var i := start+k
				var j := i+faces+1
				indices.append_array([i,j,i+1,i+1,j,j+1])


func _spray(p: Vector3, angle: float, width: float, height: float, rake: float, light: float) -> void:
	var out := _radial(angle)
	var side := _radial(angle+PI*.5)
	var axis := (Vector3.UP+rake*out+side*rng.randf_range(-.34,.34)).normalized()
	var start := pos.size()
	var mirror := 1. if rng.randf()>.5 else -1.
	for j: int in [-1,1]:
		for k: int in [-1,1]:
			var offset := .5*(side*width*j+axis*height*k)
			pos.append(p+offset)
			var n := offset*(1.07/width)+p-Vector3.UP*.41+out*.22
			normals.append(n.normalized())
			uv.append(Vector2((1.5+.486*mirror*j)*.375,.5-.488*k))
			kind.append(Vector2(1.,light*(1.+.132*k)))
	indices.append_array([start,start+2,start+1,start+1,start+2,start+3])


func _broadleaf() -> void:
	# A crooked trunk opens into the long side branches of each crown.
	var fork := Vector3(.033,.232,-.029)
	var crook := Vector3(-.044,.395,-.031)
	var peak := Vector3(.02,.68,-.066)
	_branch(Vector3(0.,-.035,0.),Vector3.UP*.069,.029,.017,7)
	_branch(Vector3.UP*.069,fork,.018,.015,7)
	_branch(fork,crook,.016,.012,6)
	_branch(crook,peak,.012,.005,5)
	for j in 9:
		var a := j*2.39996+.19
		var out := _radial(a)
		var side := _radial(a+PI*.5)
		var start := fork.lerp(crook,.08+j*.108)
		var lift := .461+.043*j+rng.randf_range(-.049,.051)
		var span := rng.randf_range(.28,.395)-.017*j
		var end := out*span + Vector3.UP*lift
		if j==8:
			start = peak
			end = peak+Vector3.UP*.142+side*.05
		var knee := start.lerp(end,.55)+Vector3.UP*.045+side*rng.randf_range(-.081,.045)
		var tip := knee.lerp(end,.65)+side*.116-Vector3.UP*.042
		_branch(start,knee,.0108,.0064,4)
		_branch(knee,end,.0066,.0018,3)
		_branch(knee,tip,.0054,.0015,3)
		# Layers of foliage along the branch, not a circle around the trunk.
		for k in 10:
			var angle := a+2.39996*k+rng.randf_range(-.49,.49)
			var q := end if k<5 else tip if k<8 else knee.lerp(end,.47)
			q += _radial(angle)*rng.randf_range(.035,.118)
			q.y += rng.randf_range(-.043,.062)
			var w := rng.randf_range(.249,.37)
			_spray(q,angle+.37,w,w*rng.randf_range(.55,.83),
					rng.randf_range(-.76,1.),.77+.38*q.y)


func _thicket() -> void:
	# Low fans spring from ground level. Cross two leaf clusters at each
	# fork so the uphill and downhill views both show depth.
	for j in 5:
		var a := j*2.39996+.17
		var axis := _radial(a)
		var fork := axis*rng.randf_range(.115,.25)+Vector3.UP*(.235+.06*j)
		_branch(Vector3(0.,-.105,0.),fork,.018,.005,3)
		_spray(fork,a+.17,.562,.568,.67,.93)
		_spray(fork-Vector3.UP*.088,a+1.83,.566,.465,-.47,.87)
		_spray(fork*.63+axis*.062,a-.91,.382,.524,.21,.88)
	_spray(Vector3.UP*.619,.69,.572,.494,-.34,1.03)
	_spray(Vector3.UP*.63,2.31,.43,.531,.24,1.02)


func build(small: bool) -> ArrayMesh:
	rng.seed = 170197 if small else 171036
	if small:
		_thicket()
		# Keep oblique tips inside the surveyed wind envelope, including
		# diagonal rays where the bounding-box corners overestimate the fan.
		for i in pos.size():
			var p := pos[i]
			var edge := Vector2(p.x,p.z).limit_length(.562)
			pos[i] = Vector3(edge.x,p.y,edge.y)
	else:
		_broadleaf()
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = pos
	surface[Mesh.ARRAY_NORMAL] = normals
	surface[Mesh.ARRAY_TEX_UV] = uv
	surface[Mesh.ARRAY_TEX_UV2] = kind
	surface[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	mesh.resource_name = "TwiskBrush" if small else "TwiskBroadleaf"
	print(mesh.resource_name," ",indices.size()/3," triangles")
	return mesh
