extends "res://tools/guia/street_mesh.gd"
## Oceanus, relation 10387812. Its upper front overlaps the widened road.
## Keep both surveyed bridge nodes. Pull the front back behind the rail
## along the two short walls. The double-height arcade is deeper still.
const PIER := Color("d5d3cc",.795)
const FRAME := Color("8b9cab",.652)
const SOFFIT := Color("8c8d8c",.692)
const MIDNIGHT := Color("18273d")
const WALL := Color("778896",.652)
const METAL_BLUE := Color("495e71",.652)
const POST := Color("383d45")
const LOW := 2.4
const SEAL := 10.65
const TOP := LOW+23.2
const TERMINAL := Vector2(664.77237,-666.56257)
const INNER := Vector2(611.41667,-694.27920)
const HOTEL := Vector2(593.78380,-721.53914)
const PLAN := [
	Vector2(677.78,-645.93),Vector2(603.26,-597.75),
	Vector2(561.64516,-661.59837),Vector2(635.88719,-709.7604)
]


func _start(cells: Dictionary, k: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(113,k)]=st


func build(cells: Dictionary) -> void:
	var ring := PackedVector2Array(PLAN)
	_start(cells,0)
	writer._block(st,ring,9.28,TOP-.09,WALL)
	var core := Geometry2D.offset_polygon(ring,-5.2)[0] as PackedVector2Array
	writer._block(st,core,LOW-.3,9.29,LOBBY)
	for i in Geometry2D.triangulate_polygon(ring):
		st.set_normal(Vector3.DOWN)
		st.set_color(SOFFIT)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(_xyz(ring[i],9.28))
	for k in 4:
		var a: Vector2 = ring[k]
		var b: Vector2 = ring[(k+1)%4]
		_colonnade(a,b,k)
	# Group the ground-level pillars together. Keep the illuminated upper
	# skin in separate cells, above the moving headlamp cut-off.
	for k in 4:
		_start(cells,k+1)
		_envelope(ring[k],ring[(k+1)%4],k)
	_start(cells,5)
	_bridge()
	_landing(TERMINAL,PLAN[3].direction_to(PLAN[0]))
	_landing(INNER,PLAN[2].direction_to(PLAN[3]))
	_crown()


func _colonnade(a: Vector2,b: Vector2,k: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var count := roundi(a.distance_to(b)/6.5)
	_beam(a-n*1.26,b-n*1.26,LOW-.46,LOW-.46,6.43,.47,METAL)
	_beam(a-n*2.05,b-n*2.05,9.02,9.02,3.81,.28,SOFFIT)
	_beam(a,b,9.17,9.17,.54,1.5,POST)
	for i in 5:
		_beam(a+n*.28,b+n*.28,9.25+i*.27,9.25+i*.27,.25,.084,FRAME)
	_beam(a,b,TOP-.41,TOP-.41,.24,.41,FRAME)
	for i in count:
		var p := a.lerp(b,(i+.5)/count)
		var front := p-n*1.37
		_beam(front-u*.39,front+u*.39,LOW-.17,LOW-.17,.86,6.98,PIER)
		_beam(front-u*.43,front+u*.43,LOW,LOW,.91,.57,METAL_BLUE)
		_beam(front-u*.53,front+u*.53,8.61,8.61,1.47,.43,SOFFIT)
		_beam(p-u*.29-n*5.17,p+u*.29-n*5.17,LOW,LOW,.19,6.8,FRAME)
		# Light at the base of the fascia. The vertical diffusers
		# are not themselves duplicate sources in the lighting bake.
		if k==0 or k==3:
			var cheek := front+n*.445
			_beam(cheek-u*.26,cheek+u*.26,LOW+.83,LOW+.83,.062,4.59,POST)
			_beam(cheek-u*.19+n*.04,cheek+u*.19+n*.04,LOW+.99,LOW+.99,.046,4.27,Color("cbad81",.82))
			_lamp(front-n*.61-u*.48,front-n*.61+u*.48,8.57,8.57,.25,.10,DOWNLIGHT)
		var r := p-n*3.11
		_lamp(r-u*.94,r+u*.94,8.978,8.978,.23,.108)
		var q := p-n*5.08
		_beam(q-u*3.31,q+u*3.31,6.98,6.98,.29,.19,PIER)
		if k == 0 or k == 3:
			for sign_side: float in [-1.,1.]:
				var x := q+u*sign_side*1.24
				_beam(x-u*.054,x+u*.054,LOW,LOW,.19,4.59,FRAME)


# Clip each membrane to the perpendicular bisector of every neighbour.
# Evaluate only at bake time. The non-grid seams are actual recessed edges.
func _cut(poly: PackedVector2Array, p: Vector2, other: Vector2) -> PackedVector2Array:
	var next := PackedVector2Array()
	var n := other-p
	var mid := (p+other)*.5
	var a := poly[-1]
	var da := n.dot(a-mid)
	for b in poly:
		var db := n.dot(b-mid)
		if (da<0.) != (db<0.):
			next.append(a.lerp(b,da/(da-db)))
		if db<0.:
			next.append(b)
		da=db
		a=b
	return next


func _envelope(a: Vector2,b: Vector2,k: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var width := a.distance_to(b)
	var height := TOP-SEAL-.17
	# Deduct the screen from the track-facing membrane.
	var high := width-17.92 if k==0 else width-.06
	var cuts := PackedFloat32Array([.06,high])
	if k==0:
		_screen(a+u*high,b,u,n)
	var door := TERMINAL if k==3 else INNER
	if k>=2:
		var x := (door-a).dot(u)
		cuts.insert(1,x-2.42)
		cuts.insert(2,x+2.42)
	var rng := RandomNumberGenerator.new()
	rng.seed=21037+k
	for j in range(1,cuts.size()):
		var lo := cuts[j-1]
		var hi := cuts[j]
		var y := 13.77-SEAL if j == 2 else 0.
		var count := maxi(1,roundi((hi-lo)/5.43))
		var rows := 3 if j==2 else 4
		var seeds := PackedVector2Array()
		for row in rows:
			for i in count:
				var s := lerpf(lo,hi,(i+rng.randf_range(.17,.83))/count)
				var t := lerpf(y,height,(row+rng.randf_range(.17,.83))/rows)
				seeds.append(Vector2(s,t))
		for p in seeds:
			var poly := PackedVector2Array([Vector2(lo,y),Vector2(hi,y),Vector2(hi,height),Vector2(lo,height)])
			for other in seeds:
				if p!=other and p.distance_squared_to(other)<243.:
					poly=_cut(poly,p,other)
			var c := Color("6a9bca").lerp(Color("adc6dc"),rng.randf_range(.06,.70))
			c.a=134./255.
			_cushion(a,u,n,poly,c,rng.randf_range(.30,.49))
	_beam(a,b,SEAL-.068,SEAL-.068,.58,.123,FRAME)
	_beam(a,b,TOP-.17,TOP-.17,.41,.174,FRAME)
	_box(a,.23,.23,SEAL,TOP,FRAME)


# Interpolate the curved normals within each skin, leaving the curved
# highlight and the sun response on the same surface as the silhouette.
func _cushion(a: Vector2,u: Vector2,n: Vector2,poly: PackedVector2Array,c: Color,depth: float) -> void:
	var mid := Vector2.ZERO
	for p in poly:
		mid+=p
	mid/=poly.size()
	var half_height := .01
	for p in poly:
		half_height = maxf(half_height,absf(p.y-mid.y))
	var face := _xyz(n,0.)
	var base := _xyz(a+mid.x*u,SEAL+mid.y)+face*.052
	var centre := base+face*depth
	var rim := PackedVector3Array()
	var inner := PackedVector3Array()
	var normals := PackedVector3Array()
	for p in poly:
		var offset := _xyz(u*(p.x-mid.x),p.y-mid.y)
		rim.append(base+offset*.978)
		inner.append(base+offset*.716+face*depth*.66)
		normals.append(offset.normalized())
	st.set_uv(Vector2.ZERO)
	for i in poly.size():
		var j := (i+1)%poly.size()
		var na := normals[i]
		var nb := normals[j]
		var r := (face+na*.76).normalized()
		var s := (face+nb*.76).normalized()
		var t := (face+na*.23).normalized()
		var v := (face+nb*.23).normalized()
		# UV.x measures how far the surface is from the perimeter.
		# UV.y keeps each lower wash local to this individual cell.
		var yi := (poly[i].y-mid.y)/half_height
		var yj := (poly[j].y-mid.y)/half_height
		var edge := c.darkened(.12)
		st.set_color(edge)
		st.set_normal(r)
		st.set_uv(Vector2(0.,yi))
		st.add_vertex(rim[i])
		st.set_normal(s)
		st.set_uv(Vector2(0.,yj))
		st.add_vertex(rim[j])
		st.set_color(c)
		st.set_normal(v)
		st.set_uv(Vector2(.27,yj*.716))
		st.add_vertex(inner[j])
		st.set_color(edge)
		st.set_normal(r)
		st.set_uv(Vector2(0.,yi))
		st.add_vertex(rim[i])
		st.set_color(c)
		st.set_normal(v)
		st.set_uv(Vector2(.27,yj*.716))
		st.add_vertex(inner[j])
		st.set_normal(t)
		st.set_uv(Vector2(.27,yi*.716))
		st.add_vertex(inner[i])
		st.add_vertex(inner[i])
		st.set_normal(v)
		st.set_uv(Vector2(.27,yj*.716))
		st.add_vertex(inner[j])
		st.set_normal(face)
		st.set_uv(Vector2(1.,0.))
		st.add_vertex(centre)


# Original graphic on the harbour screen, drawn in the same batch.
func _screen(a: Vector2,b: Vector2,u: Vector2,n: Vector2) -> void:
	var c := (a+b)*.5
	_beam(a,b,SEAL,SEAL,.48,TOP-SEAL,POST)
	_beam(a+u*.20+n*.22,b-u*.20+n*.22,SEAL+.37,SEAL+.37,.14,TOP-SEAL-.76,Color("241c2b"))
	var o := c+n*.34
	for i in 3:
		var e := o+u*(6.81-2.25*i)
		_beam(e,e-u*6.13,SEAL+.81,TOP-2.14,.056,1.27,[Color("a34a36",.82),Color("de733c",.82),Color("c5a077",.82)][i])
	_beam(o-u*8.24,o+u*8.24,SEAL+3.96,SEAL+3.96,.22,4.96,Color("162234"))
	_raised_letters(o+n*.17,n,SEAL+6.41,14.13,2.56,.07,"G U I A",Color("e4ceac",.82),744,POST)


func _bridge() -> void:
	var u := INNER.direction_to(HOTEL)
	var n := Vector2(u.y,-u.x)
	_beam(INNER,HOTEL,9.61,9.61,3.6,.57,METAL_BLUE)
	_beam(INNER,HOTEL,13.09,13.09,3.76,.15,FRAME)
	for dm: float in [-1.73,1.73]:
		var a := INNER+n*dm
		var b := HOTEL+n*dm
		_beam(a,b,10.14,10.14,.1,1.03,PIER)
		_beam(a,b,11.17,11.17,.125,.1,FRAME)
		for i in 12:
			var x := a.lerp(b,i/12.)
			var y := a.lerp(b,(i+1)/12.)
			_box(x,.12,.12,10.18,13.12,FRAME)
			_beam(x,y,11.14 if i%2 else 12.99,12.99 if i%2 else 11.14,.085,.125,FRAME)
	for t: float in [.28,.72]:
		var p := INNER.lerp(HOTEL,t)
		_beam(p-n*1.27,p+n*1.27,LOW-.41,LOW-.41,.72,7.66,PIER)
	for i in 7:
		var p := INNER.lerp(HOTEL,(i+.5)/7.)
		_lamp(p-n,p+n,12.972,12.972,.16,.12)


func _landing(p: Vector2,u: Vector2) -> void:
	var n := Vector2(u.y,-u.x)
	var q := p+n*.29
	_beam(p-u*2.45,p+u*2.45,9.61,9.61,1.51,.57,METAL_BLUE)
	_beam(q-u*2.34,q+u*2.34,10.18,10.18,.23,3.1,LOBBY)
	_beam(p-u*2.45,p+u*2.45,13.25,13.25,1.44,.48,PIER)
	for sign_side: float in [-1.,1.]:
		var a := q+u*2.27*sign_side
		_beam(a-u*.16,a+u*.16,10.18,10.18,.74,3.46,PIER)
		var b := q+u*1.04*sign_side+n*.17
		_box(b,.13,.13,10.18,13.22,FRAME)
	_beam(q-u*1.9+n*.2,q+u*1.9+n*.2,12.72,12.72,.12,.21,WARM)


func _crown() -> void:
	var a: Vector2 = PLAN[0]
	var b: Vector2 = PLAN[1]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := a.lerp(b,.41)-n*1.18
	for i in range(-4,5):
		var p := c+u*i*1.94
		_box(p,.14,.14,TOP-.32,TOP+3.68,METAL_BLUE)
		_beam(p-n*2.36,p,TOP-.31,TOP+3.41,.14,.15,METAL_BLUE)
	_beam(c-u*7.94,c+u*7.94,TOP+.27,TOP+.27,.18,.23,FRAME)
	_beam(c-u*7.94,c+u*7.94,TOP+3.18,TOP+3.18,.14,.13,METAL_BLUE)
	_raised_letters(c+n*.26,n,TOP+2.03,15.42,3.86,.19,"海 立 方",BLUE,740,MIDNIGHT)
