extends "res://tools/guia/hill_mesh.gd"
## Ramal dos Mouros. Position fitted to the mapped boundary, the public
## gate photograph and the kerb. This is not a surveyed door position.
const PAVING := Color("b3ae9f",.795)
const STATION := 3996
const OFFSET := 2.30
const LIME := Color("e5e2d8")
const PLASTER := Color("d2d0c6")
const STONE := Color("978f78")
const GROUT := Color("6e6c5e")
const SHADE := Color("939689")
const CAP := Color("898a77")
const GREEN := Color("087364")
const PATINA := Color("278779")
const OXIDE := Color("184942")
const SILVER := Color("e8e8df")


func build(batch: SurfaceTool) -> void:
	st=batch
	var p: Array=writer.road[STATION/2]
	var centre := _boundary(STATION)
	var u := Vector2(-sin(p[4]),-cos(p[4]))
	var n := Vector2(u.y,-u.x)
	var mid := Vector2(centre.x,centre.z)
	# The walls terminate inside each pier. Keep the iron gate open
	# to the eye, so the actual wooded grade shows through the bars.
	_wall(3990,3994)
	_wall(3998,4114)
	_gate(mid,u,n,centre.y+.28)
	_garden(mid,u,n,centre.y+.28)
	# Short returns down the slope along the two ends of the plot.
	for s: int in [3990,4114]:
		var a := _boundary(s)
		var b := _boundary(s,16.38)
		var start := Vector2(a.x,a.z)
		var end := Vector2(b.x,b.z)
		_beam(start,end,a.y-3.14,b.y-5.21,.39,4.34,STONE)
		_beam(start,end,a.y+1.18,b.y-.89,.48,.15,CAP)


func _boundary(s: int,offset := OFFSET) -> Vector3:
	var p: Array=writer.road[s/2]
	return Vector3(p[0]+cos(p[4])*(p[3]+offset),p[1],p[2]-sin(p[4])*(p[3]+offset))


func _wall(start: int,end: int) -> void:
	# Use common joints rather than intersecting boxes through the
	# abrupt right-hander. The retaining side follows the descending
	# bank. Only the three courses facing the pavement need joints.
	for j in range(start,end,2):
		var a := _boundary(j,OFFSET-.205)
		var b := _boundary(j+2,OFFSET-.205)
		var c := _boundary(j,OFFSET+.205)
		var d := _boundary(j+2,OFFSET+.205)
		var h := Vector3.UP*1.26
		var toe := Vector3.DOWN*3.13
		_quad(a+toe,b+toe,b+h,a+h,GROUT)
		_quad(d+toe,c+toe,c+h,d+h,STONE)
		var top_a := _boundary(j,OFFSET-.28)+h
		var top_b := _boundary(j+2,OFFSET-.28)+h
		var back_a := _boundary(j,OFFSET+.28)+h
		var back_b := _boundary(j+2,OFFSET+.28)+h
		var cap := Vector3.UP*.122
		_quad(top_a,top_b,top_b+cap,top_a+cap,GROUT)
		_quad(top_a+cap,top_b+cap,back_b+cap,back_a+cap,CAP)
		_quad(back_b,back_a,back_a+cap,back_b+cap,STONE)
		var axis := a.direction_to(b)
		var front := Vector3(axis.z,0.,-axis.x).normalized()
		var span := a.distance_to(b)
		for course in 3:
			var count := maxi(1,roundi(span/(.58 if course==1 else .72)))
			for i in count:
				var f := (i+.012)/count
				var g := (i+.982)/count
				var wear := posmod(17*j+i*7+course*5,19)
				var shift := front*(.015+.001*wear)+Vector3.UP*(.124+.38*course)
				var v := a.lerp(b,f)+shift
				var w := a.lerp(b,g)+shift
				var tile := STONE.lightened(.013*wear) if wear>=6 else STONE.darkened(.034*(6-wear))
				_quad(v,w,w+Vector3.UP*.357,v+Vector3.UP*.357,tile)


func _gate(c: Vector2,u: Vector2,n: Vector2,y: float) -> void:
	var spring := y+2.72
	var head := y+4.72
	# Widths use the photograph's paired columns and its two equal
	# door leaves as scale references. The two side piers are solid.
	for side: float in [-1.,1.]:
		var p := c+u*side*2.075
		_beam(p-u*.72,p+u*.72,y-.67,y-.67,.54,5.39,PLASTER)
		_beam(p-u*.734,p+u*.734,y-.56,y-.56,.91,.79,LIME)
		_beam(p-u*.745,p+u*.745,spring,spring,.875,2.,LIME)
		_beam(p-u*.75,p+u*.75,spring-.065,spring-.065,.93,.105,PLASTER)
		for x: float in [-.296,.296]:
			var q := p+u*x+n*.288
			_column(q,y+.215,spring)
		var finial := p+u*side*.024
		_beam(finial-u*.213,finial+u*.213,head,head,.44,.13,GREEN)
		_spire(finial,head+.123)
		var base := c+u*side*2.64+n*.235
		_beam(base,base+n*.49,head-.04,head+.21,.058,.055,OXIDE)
		_beam(base+n*.43,base+n*.66,head+.2,head+.14,.23,.1,METAL)
	_beam(c-u*2.85,c+u*2.85,head-.038,head-.038,.95,.084,GREEN)
	# Cusped opening with a real reveal. The reverse direction sees
	# the same arch, dark green soffit moulding and two finials.
	var out := _xyz(n,.0)
	var top := _xyz(c,head)
	for j in range(-10,10):
		var p := _ogee(c,u,spring,j)
		var q := _ogee(c,u,spring,j+1)
		var tp := Vector3(p.x,top.y,p.z)
		var tq := Vector3(q.x,top.y,q.z)
		_quad(p+out*.438,q+out*.438,tq+out*.438,tp+out*.438,LIME)
		_quad(q-out*.438,p-out*.438,tp-out*.438,tq-out*.438,PLASTER)
		_quad(p-out*.44,q-out*.44,q+out*.44,p+out*.44,SHADE)
		var line := out*.055-Vector3.UP*.009
		_quad(p+line,q+line,q+line+out*.092,p+line+out*.092,GREEN)
	_ironwork(c,u,n,y)


func _ogee(c: Vector2,u: Vector2,y: float,j: int) -> Vector3:
	var t := absf(j)*.1
	var p := Vector2(0.,1.45).bezier_interpolate(Vector2(.23,.32),Vector2(1.28,1.29),Vector2(1.364,0.),t)
	return _xyz(c+u*(signf(j)*p.x),y+p.y)


func _column(p: Vector2,lo: float,hi: float) -> void:
	var ring := [_xyz(p,lo),_xyz(p,lo+.08),_xyz(p,lo+.145),_xyz(p,hi-.108),_xyz(p,hi-.042),_xyz(p,hi)]
	var widths := [.249,.249,.192,.192,.251,.251]
	for k in 8:
		var a := _xyz(Vector2.from_angle(k*PI*.25),0.)
		var b := _xyz(Vector2.from_angle((k+1)*PI*.25),0.)
		for i in 5:
			_quad(ring[i]+a*widths[i],ring[i]+b*widths[i],ring[i+1]+b*widths[i+1],ring[i+1]+a*widths[i+1],LIME if i==2 else PLASTER)


func _spire(p: Vector2,y: float) -> void:
	var profile := [Vector2(.168,.0),Vector2(.133,.12),Vector2(.046,.177),
		Vector2(.078,.291),Vector2(.017,.443)]
	for k in 8:
		var a := Vector2.from_angle(k*PI*.25)
		var b := Vector2.from_angle((k+1)*PI*.25)
		for j in profile.size()-1:
			var m: Vector2=profile[j]
			var q: Vector2=profile[j+1]
			_quad(_xyz(p+a*m.x,y+m.y),_xyz(p+b*m.x,y+m.y),_xyz(p+b*q.x,y+q.y),_xyz(p+a*q.x,y+q.y),PATINA)


func _ironwork(c: Vector2,u: Vector2,n: Vector2,y: float) -> void:
	var a := c-u*1.37
	var b := c+u*1.37
	_beam(a,b,y-.23,y-.23,.83,.23,PAVING)
	_beam(a,b,y,y,.095,.51,GREEN)
	for j in 23:
		var p := c+u*((j-11)*.121)
		var half := .032 if j in [0,11,22] else .012
		_rib(p-u*half,p+u*half,y+.5,y+2.73,.057,GREEN)
	for h: float in [.48,.86,1.39,1.67,2.37,2.69]:
		_rib(a,b,y+h,y+h+.049,.069,GREEN)
	for side: float in [-1.,1.]:
		var p := c+u*side*.68
		_rib(p-u*.495,p+u*.495,y+.15,y+.39,.052,OXIDE)
		_rib(p-u*.474,p+u*.474,y+.17,y+.37,.058,PATINA)
		writer._tube(st,_xyz(c,y+2.72),_ogee(c,u,y+2.72,int(side*5)),.019,OXIDE)
		writer._tube(st,_xyz(p,y+2.72),_ogee(c,u,y+2.72,int(side*8)),.015,OXIDE)
	var crest := _xyz(c+n*.097,y+3.03)
	# A pierced crescent and small five-point star in the iron frame.
	var moon := PackedVector2Array()
	for j in 17:
		moon.append(Vector2.from_angle(lerpf(1.044,TAU-1.044,j/16.))*.176)
	for j in 13:
		moon.append(Vector2(.071,0.)+Vector2.from_angle(lerpf(TAU-1.516,1.516,j/12.))*.145)
	var star := PackedVector2Array()
	for j in 10:
		star.append(Vector2(.059,0.)+Vector2.from_angle(PI*.5+PI*.2*j)*(.103 if j%2==0 else .044))
	st.set_uv(Vector2.ZERO)
	st.set_color(SILVER)
	st.set_normal(_xyz(n,0.))
	for ring: PackedVector2Array in [moon,star]:
		for i in Geometry2D.triangulate_polygon(ring):
			st.add_vertex(crest-_xyz(u*ring[i].x,0.)+Vector3.UP*ring[i].y)


func _garden(c: Vector2,u: Vector2,n: Vector2,y: float) -> void:
	# The bank falls by 1.3 m immediately behind the door. Meet the
	# path at the terrain grade and leave the stand of trees intact.
	for j in 8:
		var p := c-n*(.6+j*.362)
		_beam(p-u*1.18,p+u*1.18,y-2.,y-2.,.363,2.-.159*j,PAVING)
	for side: float in [-1.,1.]:
		var p := c+u*side*1.293
		_beam(p-n*.39,p-n*3.43,y-1.22,y-2.52,.226,1.49,CAP)
		_beam(p-n*.39,p-n*3.43,y+.224,y-1.076,.258,.121,PLASTER)
	var start := c-n*3.31
	var bend := c-n*12.11
	var end := c-n*22.+u*2.41
	_beam(start,bend,y-1.94,y-2.38,2.34,.67,PAVING)
	_beam(bend+n*.33,end,y-2.37,y-3.41,2.29,.67,PAVING)
