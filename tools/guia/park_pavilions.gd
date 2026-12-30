extends "res://tools/guia/hill_mesh.gd"
## Jardim das Artes, from the three low drums and the longer JM22 parcel.
## Photos 2, 9 and 17 show the aluminium skin, narrow shadow joints,
## raking braces and rolled eaves. No height tag was present on these lots.
const GRADE := 2.77
const PLINTH := Color("a39f94",.795)
const JOINT := Color("313538")
const STRUT := Color("444b4e",.652)
const RECESS := Color("23292b")
const SOFFIT := Color("5e6262")
const ALUMINIUM := Color("b4b8b8",.652)
const EDGE := Color("ced1ce",.652)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,_base: float,_roof: float) -> bool:
	match id:
		405596035,405596040,405596045,405596046:
			st=batch
			_pavilion(ring,id)
			return true
		_:
			return false


# Keep each measured corner, interpolating the long chords between them.
# A single circle would erase the separate widths and skew of the four lots.
func _curve(ring: PackedVector2Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var start := (ring[i-1].direction_to(a)+u).normalized()
		var end := (u+b.direction_to(ring[(i+2)%ring.size()])).normalized()
		var span := a.distance_to(b)
		var steps := maxi(1,roundi(span/1.65))
		for j in steps:
			var t := float(j)/steps
			var slope := span*t*(1.-t)*(start*(1.-t)-end*t)
			path.append(a.lerp(b,t*t*(3.-2.*t))+slope)
	return path


# The survey marks the outside of the eave. Both the wall and feet stay
# under it, with the upper vent set back a second time below the roof.
func _inside(path: PackedVector2Array,d: float) -> PackedVector2Array:
	var inner := PackedVector2Array()
	for i in path.size():
		var v := path[i-1].direction_to(path[i])
		var w := path[i].direction_to(path[(i+1)%path.size()])
		var turn := (v+w)*(d/(1.+v.dot(w)))
		inner.append(path[i]+Vector2(-turn.y,turn.x))
	return inner


func _face(path: PackedVector2Array,looking: Vector2) -> int:
	var best := -2.
	var index := 0
	for i in path.size():
		var u := path[i].direction_to(path[(i+1)%path.size()])
		var score := Vector2(u.y,-u.x).dot(looking.normalized())
		if score>best:
			best=score
			index=i
	return index


# Smooth vertex normals across the curved sheets. Changes in pitch at
# the coping, vent and underside retain their own independent normals.
func _skin(low: PackedVector2Array,high: PackedVector2Array,y0: float,y1: float,paint: Color,joints := false,cut := PackedInt32Array()) -> void:
	var normals := PackedVector3Array()
	for i in low.size():
		var rise := _xyz(high[i]-low[i],y1-y0)
		var u := low[(i+1)%low.size()]-low[i-1]
		normals.append(rise.cross(_xyz(u,0.)).normalized())
	st.set_uv(Vector2.ZERO)
	for i in low.size():
		if i in cut:
			continue
		var j := (i+1)%low.size()
		var a := _xyz(low[i],GRADE+y0)
		var b := _xyz(low[j],GRADE+y0)
		var c := _xyz(high[j],GRADE+y1)
		var d := _xyz(high[i],GRADE+y1)
		var tone := paint
		if joints and i%2==0:
			var left := a.move_toward(b,.033)
			var right := d.move_toward(c,.033)
			_quad(a,left,right,d,JOINT)
			a=left
			d=right
		if joints and i%6 in [2,3]:
			tone=paint.darkened(.045)
		st.set_color(tone)
		for k: int in [0,1,2,0,2,3]:
			st.set_normal(normals[i if k in [0,3] else j])
			st.add_vertex([a,b,c,d][k])


func _pavilion(ring: PackedVector2Array,id: int) -> void:
	var toilet := id==405596040
	var eave := _curve(ring)
	var wall := _inside(eave,.78)
	var vent := _inside(eave,.96)
	var lip := _inside(eave,.13)
	var roundover := _inside(eave,.035)
	var centre := Vector2.ZERO
	for p in eave:
		centre+=p
	centre/=eave.size()
	var crown := PackedVector2Array()
	for p in eave:
		crown.append(centre.lerp(p,.54 if toilet else .46))
	# Openings are estimates. Only the west and playground returns are
	# clear in the reference views. Do not infer tenant or facility signs.
	var front := Vector2(.38,.92) if id==405596035 else Vector2(-.64,-.75)
	if toilet:
		front=Vector2(-.48,-.88)
	if id==405596046:
		front=Vector2(.55,.84)
	var door := _face(wall,front)
	var grille := _face(wall,front.rotated(-.84))
	var cut := PackedInt32Array([door,grille])
	_skin(wall,wall,-.77,.59,PLINTH,false,cut)
	# Four metal courses. Horizontal and vertical seams replace the skin
	# at their positions instead of sitting on top of a second shell.
	for k in 4:
		var y := .59+k*.59
		_skin(wall,wall,y,y+.036,JOINT,false,cut)
		_skin(wall,wall,y+.036,y+.59,ALUMINIUM,true,cut)
	_opening(wall,door,false)
	_opening(wall,grille,true)
	_skin(wall,wall,2.95,3.015,EDGE)
	_skin(wall,vent,3.015,3.055,STRUT)
	_skin(vent,vent,3.055,3.665,RECESS,true)
	_skin(vent,lip,3.665,3.73,SOFFIT)
	_skin(lip,roundover,3.73,3.785,Color("7b8080",.652))
	_skin(roundover,eave,3.785,3.86,ALUMINIUM)
	_skin(eave,roundover,3.86,3.955,EDGE,true)
	_skin(roundover,lip,3.955,4.00,ALUMINIUM)
	_skin(lip,crown,4.00,4.035,Color("929799",.652))
	var peak := 4.55 if toilet else (4.85 if id==405596035 else 4.72)
	_skin(crown,crown,4.035,peak-.045,ALUMINIUM,true)
	_skin(crown,crown,peak-.045,peak,STRUT)
	st.set_normal(Vector3.UP)
	st.set_color(Color("8a9193",.652))
	for i in Geometry2D.triangulate_polygon(crown):
		st.set_uv(crown[i])
		st.add_vertex(_xyz(crown[i],GRADE+peak))
	_braces(wall,lip,door,grille)


func _sheet(p: Vector2,q: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(p,GRADE+lo),_xyz(q,GRADE+lo),_xyz(q,GRADE+hi),_xyz(p,GRADE+hi),paint)


func _opening(wall: PackedVector2Array,i: int,grille: bool) -> void:
	var a := wall[i]
	var b := wall[(i+1)%wall.size()]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var p := a.lerp(b,.12)
	var q := a.lerp(b,.88)
	var low := .66 if grille else .047
	var high := 2.32
	var depth := .145 if grille else .38
	var r := p-n*depth
	var s := q-n*depth
	_sheet(a,b,-.77,low,PLINTH)
	_sheet(a,p,low,high,ALUMINIUM)
	_sheet(q,b,low,high,ALUMINIUM)
	_sheet(a,b,high,high+.04,JOINT)
	_sheet(a,b,high+.04,2.95,ALUMINIUM)
	_sheet(p,r,low,high,SOFFIT)
	_sheet(s,q,low,high,SOFFIT)
	_quad(_xyz(p,GRADE+low),_xyz(q,GRADE+low),_xyz(s,GRADE+low),_xyz(r,GRADE+low),PLINTH)
	_quad(_xyz(r,GRADE+high),_xyz(s,GRADE+high),_xyz(q,GRADE+high),_xyz(p,GRADE+high),STRUT)
	_sheet(r,s,low,high,RECESS)
	if grille:
		for k in 14:
			var h := GRADE+low+.045+k*.112
			_quad(_xyz(r+n*.106,h),_xyz(s+n*.106,h),_xyz(s,h+.062),_xyz(r,h+.062),Color("838986",.652))
	else:
		var centre := r.lerp(s,.5)
		_rib(centre-u*.034,centre+u*.034,GRADE+low,GRADE+high,.062,STRUT)


# Steel pairs emerge from stone shoes and enter the roof from below.
# Neither their apertures nor their concrete feet straddle a doorway.
func _braces(wall: PackedVector2Array,lip: PackedVector2Array,door: int,grille: int) -> void:
	var size := wall.size()
	var pairs := roundi(size/2.4)
	for k in pairs:
		var i := roundi(k*float(size)/pairs)
		if i in [door,(door+1)%size,grille,(grille+1)%size]:
			continue
		var u := wall[i-1].direction_to(wall[(i+1)%size])
		var n := Vector2(u.y,-u.x)
		var c := wall[i]+n*.143
		_beam(c-u*.154,c+u*.154,GRADE-.12,GRADE-.12,.37,.72,Color("878479",.795))
		for sign_x: int in [-1,1]:
			var j := posmod(i+sign_x,size)
			var target := lip[j].lerp(lip[posmod(j+sign_x,size)],.27)
			var top := target.lerp(wall[j],.15)
			writer._tube(st,_xyz(c+u*(sign_x*.061),GRADE+.514),_xyz(top,GRADE+3.811),.079,STRUT)
