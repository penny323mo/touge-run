extends "res://tools/guia/hill_mesh.gd"
## Parked vehicles for the PJ forecourt. All sections are baked in metres,
## +Z towards the nose. The hatch chevrons and blue lenses are unlettered.
const ENAMEL := Color("e9eae6",.652)
const ALLOY := Color("a9b3b8",.652)
const ORANGE_BAND := Color("f2641e",.652)
const BLUE_LINE := Color("184798",.652)
const BLUE_LENS := Color("154d97",.95)
const HEAD_LENS := Color("b8ccce",.95)
const TAIL_LENS := Color("ad2324",.95)
const LENS_AMBER := Color("df7927",.95)
const TYRE := Color("1e2125")
const SEAL := Color("10161b")
const RIM := Color("bdc4c7")
const TREAD := Color("181c1e")
const PANES := Color("19323c",.95)
const HIGH_GLASS := Color("304b58",.95)
# Half length, half width, tyre radius and half wheelbase.
const MODELS := [Vector4(2.26,.93,.345,1.335),Vector4(2.43,.935,.351,1.47),
	Vector4(3.45,1.13,.405,1.975),Vector4(2.25,.915,.314,1.345)]
# Half width, height and the two ends of each glazed section. Keep the
# short van bonnet, nearly upright coach and the saloon's separate boot.
const BELTS := [Vector4(.857,1.107,-2.103,1.135),Vector4(.866,1.175,-2.343,1.797),
	Vector4(1.06,1.302,-3.364,3.247),Vector4(.839,.933,-1.558,1.074)]
const HEADS := [Vector4(.719,1.627,-1.797,.536),Vector4(.801,1.942,-2.260,1.186),
	Vector4(.983,2.319,-3.218,2.847),Vector4(.681,1.348,-.811,.426)]
var _origin: Vector3
var _across: Vector3
var _along: Vector3


func parked(batch: SurfaceTool,centre: Vector2,forward: Vector2,ground: float,type: int) -> void:
	assert(type>=0 and type<MODELS.size() and forward.length_squared()>.001)
	st=batch
	_origin=_xyz(centre,ground)
	_along=_xyz(forward.normalized(),0.)
	_across=Vector3.UP.cross(_along)
	var dims: Vector4=MODELS[type]
	var belt: Vector4=BELTS[type]
	var head: Vector4=HEADS[type]
	var paint := ALLOY if type==3 else ENAMEL
	var h := dims.x
	var w := dims.y
	var skin := w-.052
	var sill := belt.y-.075
	var e := .42 if type!=2 else .475
	var low := _section(Vector4(w-.149,.205,-h+.137,h-.147),.24)
	var impact := _section(Vector4(w-.073,e-.092,-h,h),.224)
	var edge := _section(Vector4(skin,e,-h+.041,h-.041),.189)
	var rake: float=[.162,.117,.083,.193][type]
	var waist := _section(Vector4(skin,sill,-h+.069,h-rake),.189)
	# Drop the foremost shoulder under the headlamps. The saloon has a
	# longer bonnet and a steeper air dam than the cab-over coach.
	var fall: float=[.141,.079,.034,.127][type]
	for i in range(4,10):
		waist[i].y-=fall
	var seat := _section(belt,.157)
	var crown := _section(head,.16)
	var roof := _section(Vector4(head.x-.066,head.y+.091,head.z+.112,head.w-.129),.171)
	_contact(h,w)
	_close(low,Vector3.DOWN,TREAD)
	_join(low,impact,SEAL if type!=2 else paint.darkened(.2))
	_join(impact,edge,paint.darkened(.1))
	_join(edge,waist,paint)
	_join(waist,seat,paint)
	_join(seat,crown,paint)
	_join(crown,roof,paint)
	_close(roof,Vector3.UP,paint,.035)
	_fascia(edge,waist,seat,crown,type)
	var bonnet := _frame(waist,seat,7,6)
	var chin := _frame(impact,edge,7,6)
	_inlay(chin,Vector3.BACK,.154,.846,.239,.984,SEAL,.006)
	for s: float in [-1.,1.]:
		if type!=2:
			_inlay(bonnet,Vector3.UP,.5+s*.343,.5+s*.362,.067,.953,paint.darkened(.082),.008)
		_flank(edge,waist,seat,crown,type,s,paint)
		for end: float in [-1.,1.]:
			_wheel(w,dims.z,end*dims.w,s,type)
	if type<2:
		_lightbar(head,type)
	elif type==2:
		var y := head.y+.174
		# Low faired air intake over the passenger area.
		_pod(Vector3(0.,y,-.78),Vector3(1.32,.176,2.16),ENAMEL,.139)
		for i in 5:
			_panel_block(Vector3(0.,y+.091,-1.508+i*.115),Vector3(.94,.014,.062),METAL)


func _world(p: Vector3) -> Vector3:
	return _origin+_across*p.x+Vector3.UP*p.y+_along*p.z


func _facet(a: Vector3,b: Vector3,c: Vector3,d: Vector3,paint: Color,n: Vector3) -> void:
	if (d-a).cross(b-a).dot(n)<0.:
		_quad(_world(a),_world(d),_world(c),_world(b),paint)
	else:
		_quad(_world(a),_world(b),_world(c),_world(d),paint)


func _triangle(a: Vector3,b: Vector3,c: Vector3,paint: Color,n: Vector3) -> void:
	var p := _world(a)
	var q := _world(b)
	var r := _world(c)
	var rev := (c-a).cross(b-a).dot(n)<0.
	var normal := (r-p).cross(q-p).normalized()
	st.set_normal(-normal if rev else normal)
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(p)
	st.add_vertex(r if rev else q)
	st.add_vertex(q if rev else r)


# Rounded plan sections with explicit corner tangents. Corresponding edges
# run through the bumper, shoulder, windscreen and pitched roof.
func _section(v: Vector4,r: float) -> PackedVector3Array:
	var x := v.x
	var y := v.y
	var a := v.z
	var b := v.w
	var d := r*.293
	return PackedVector3Array([Vector3(-x+r,y,a),Vector3(x-r,y,a),
		Vector3(x-d,y,a+d),Vector3(x,y,a+r),Vector3(x,y,b-r),Vector3(x-d,y,b-d),
		Vector3(x-r,y,b),Vector3(-x+r,y,b),Vector3(-x+d,y,b-d),Vector3(-x,y,b-r),
		Vector3(-x,y,a+r),Vector3(-x+d,y,a+d)])


func _join(lo: PackedVector3Array,hi: PackedVector3Array,paint: Color) -> void:
	for i in lo.size():
		var j := (i+1)%lo.size()
		_quad(_world(lo[i]),_world(lo[j]),_world(hi[j]),_world(hi[i]),paint)


func _close(loop: PackedVector3Array,n: Vector3,paint: Color,rise := 0.) -> void:
	var p := (loop[0]+loop[6])*.5+Vector3.UP*rise
	for i in loop.size():
		_triangle(p,loop[i],loop[(i+1)%loop.size()],paint,n)


func _contact(h: float,w: float) -> void:
	# Opaque baked occlusion underneath the chassis. No alpha blending or
	# shadow geometry beyond the car's envelope on the pavement.
	var out := _section(Vector4(w-.051,.011,-h+.08,h-.08),.32)
	var inner := _section(Vector4(w-.155,.015,-h+.27,h-.27),.31)
	_join(out,inner,Color("565859"))
	_close(inner,Vector3.UP,Color("25292a"))


func _pod(p: Vector3,size: Vector3,col: Color,r: float) -> void:
	var v := Vector4(size.x*.5,p.y-size.y*.5,p.z-size.z*.5,p.z+size.z*.5)
	var bevel := minf(.036,size.y*.26)
	var a := _section(v,r)
	var b := _section(v+Vector4(0.,size.y-bevel,0.,0.),r)
	var c := _section(v+Vector4(-bevel,size.y,bevel,-bevel),r-bevel*.76)
	for i in a.size():
		a[i].x+=p.x
		b[i].x+=p.x
		c[i].x+=p.x
	_join(a,b,col)
	_join(b,c,col.lightened(.15))
	_close(c,Vector3.UP,col)
	_close(a,Vector3.DOWN,SEAL)


func _panel_block(p: Vector3,size: Vector3,col: Color) -> void:
	var x := Vector3.RIGHT*(size.x*.5)
	var z := Vector3.BACK*(size.z*.5)
	var u := Vector3.UP*(size.y*.5)
	var a := p-x-z
	var b := p+x-z
	var c := p+x+z
	var d := p-x+z
	_facet(a-u,b-u,b+u,a+u,col,Vector3.FORWARD)
	_facet(b-u,c-u,c+u,b+u,col,Vector3.RIGHT)
	_facet(c-u,d-u,d+u,c+u,col,Vector3.BACK)
	_facet(d-u,a-u,a+u,d+u,col,Vector3.LEFT)
	_facet(a+u,b+u,c+u,d+u,col,Vector3.UP)
	_facet(a-u,b-u,c-u,d-u,col.darkened(.25),Vector3.DOWN)


func _frame(bottom: PackedVector3Array,top: PackedVector3Array,a: int,b: int) -> PackedVector3Array:
	return PackedVector3Array([bottom[a],bottom[b],top[b],top[a]])


func _uvp(f: PackedVector3Array,x: float,y: float) -> Vector3:
	return f[0].lerp(f[1],x).lerp(f[3].lerp(f[2],x),y)


func _inlay(f: PackedVector3Array,n: Vector3,x: float,x2: float,y: float,y2: float,col: Color,depth: float) -> void:
	var d := n*depth
	_facet(_uvp(f,x,y)+d,_uvp(f,x2,y)+d,_uvp(f,x2,y2)+d,_uvp(f,x,y2)+d,col,n)


func _window(f: PackedVector3Array,n: Vector3,lo: float,hi: float,top_lo: float,top_hi: float) -> void:
	# Keep the pane optically continuous and give its top a cooler sky strip.
	var a := _uvp(f,lo,.067)+n*.014
	var b := _uvp(f,hi,.067)+n*.014
	var c := _uvp(f,top_hi,.948)+n*.014
	var d := _uvp(f,top_lo,.948)+n*.014
	var p := a.lerp(d,.738)
	var q := b.lerp(c,.805)
	_facet(a,b,q,p,PANES,n)
	_facet(p,q,c,d,HIGH_GLASS,n)


func _lightbar(head: Vector4,type: int) -> void:
	var z := .068 if type==0 else .784
	var y := head.y+.132
	if type==0:
		for s: float in [-1.,1.]:
			_panel_block(Vector3(s*.59,y-.02,-.594),Vector3(.062,.071,1.925),METAL)
	for s: float in [-1.,1.]:
		_panel_block(Vector3(.453*s,y+.035,z),Vector3(.09,.1,.191),SEAL)
	_panel_block(Vector3(0.,y+.081,z),Vector3(1.197,.036,.274),METAL)
	_pod(Vector3(0.,y+.154,z),Vector3(1.205,.124,.288),BLUE_LENS,.111)
	for d: float in [-1.,1.]:
		for side: float in [-1.,1.]:
			for i in 3:
				var p := Vector3(side*(.174+.126*i),y+.142,z+d*.144)
				_panel_block(p,Vector3(.092,.058,.01),Color("2865a6",.95))


func _flank(edge: PackedVector3Array,waist: PackedVector3Array,seat: PackedVector3Array,crown: PackedVector3Array,type: int,s: float,paint: Color) -> void:
	var a := 3 if s>0 else 10
	var b := 4 if s>0 else 9
	var n := Vector3.RIGHT*s
	var f := _frame(edge,waist,a,b)
	var panes := _frame(seat,crown,a,b)
	_inlay(panes,n,.002,.998,.017,.984,SEAL,.006)
	# Pillars stay nearly vertical between the unequal-length waist and roof.
	var divisions: Array
	match type:
		0: divisions=[.017,.262,.619,.986]
		1: divisions=[.019,.36,.699,.987]
		2: divisions=[.019,.187,.354,.519,.69,.832,.988]
		_: divisions=[.018,.195,.597,.987]
	for i in divisions.size()-1:
		var lo: float=divisions[i]
		var hi: float=divisions[i+1]
		var tlo := lo if i==0 else inverse_lerp(panes[3].z,panes[2].z,lerpf(panes[0].z,panes[1].z,lo))
		var thi := hi if i==divisions.size()-2 else inverse_lerp(panes[3].z,panes[2].z,lerpf(panes[0].z,panes[1].z,hi))
		var gap := .008 if type==2 else .014
		tlo=clampf(tlo,.018+i*.139,.982-(divisions.size()-i-1)*.139)
		thi=clampf(thi,.018+(i+1)*.139,.982-(divisions.size()-i-2)*.139)
		_window(panes,n,lo+gap,hi-gap,tlo+gap,thi-gap)
		if type==2 and i<5:
			_inlay(panes,n,lo,hi,.703,.724,SEAL,.021)
		if i==0 or (type==2 and i<4):
			continue
		var u := inverse_lerp(f[0].z,f[1].z,lerpf(panes[0].z,panes[1].z,lo))
		_inlay(f,n,u-.002,u+.002,.01,.998,Color("60696b"),.022)
		_inlay(f,n,u+.019,u+.065,.749,.826,SEAL,.025)
		_inlay(f,n,u+.021,u+.064,.777,.837,RIM,.029)
	if type<2:
		_inlay(f,n,.0,1.,.413,.986,BLUE_LINE,.006)
		_inlay(f,n,0.,1.,.461,.94,ORANGE_BAND,.013)
		# The band wraps around the pressed return to the lamp clusters.
		for j: int in ([2,4] if s>0 else [8,10]):
			var k := (j+1)%12
			var wrap := _frame(edge,waist,j,k)
			_inlay(wrap,n,.0,1.,.413,.986,BLUE_LINE,.006)
			_inlay(wrap,n,.0,1.,.461,.94,ORANGE_BAND,.013)
	elif type==2:
		_inlay(f,n,.026,.975,.876,.919,METAL,.013)
		_inlay(f,n,.826,.991,.551,.994,SEAL,.018)
		_inlay(f,n,.833,.981,.597,.982,PANES,.022)
		for j in 4:
			_inlay(f,n,.034,.131,.195+.083*j,.24+.083*j,SHUTTER,.019)
	else:
		_inlay(f,n,.025,.984,.51,.544,RIM,.013)
	var p := _uvp(panes,.92,.176)
	var dims: Vector4=MODELS[type]
	_panel_block(Vector3(s*(dims.y-.098),p.y-.056,p.z),Vector3(.114,.066,.108),SEAL)
	_pod(Vector3(s*(dims.y-.065),p.y,p.z),Vector3(.13,.138,.193),paint,.043)
	_panel_block(Vector3(s*(dims.y-.065),p.y-.006,p.z-.096),Vector3(.098,.094,.01),HIGH_GLASS)
	var length := 2.*(dims.w-dims.z)-.083
	_panel_block(Vector3(s*(dims.y-.061),.283,0.),Vector3(.091,.089,length),METAL if type==0 else SEAL)


func _chevrons(f: PackedVector3Array,n: Vector3) -> void:
	# Three clipped, upward-pointing pairs on a white rear hatch. There are
	# deliberately no unit identifiers, markings, lettering or plate digits.
	for s: float in [-1.,1.]:
		var x := .399*s
		var rows := [[Vector2(0.,.4),Vector2(0.,.12),Vector2(.12,0.),Vector2(.4,0.)],
			[Vector2(0.,1.),Vector2(0.,.72),Vector2(.72,0.),Vector2(1.,0.)],
			[Vector2(.32,1.),Vector2(.6,1.),Vector2(1.,.6),Vector2(1.,.32)]]
		for row: Array in rows:
			var pts := PackedVector3Array()
			for p: Vector2 in row:
				pts.append(_uvp(f,.5+x*p.x,.053+.929*p.y)+n*.014)
			_facet(pts[0],pts[1],pts[2],pts[3],ORANGE_BAND,n)
	_inlay(f,n,.103,.897,.022,.053,BLUE_LINE,.012)


func _fascia(edge: PackedVector3Array,waist: PackedVector3Array,seat: PackedVector3Array,crown: PackedVector3Array,type: int) -> void:
	var tail := _frame(edge,waist,0,1)
	var grille := _frame(edge,waist,7,6)
	var back := Vector3.FORWARD
	var front := Vector3.BACK
	for face: int in [0,1]:
		var n := back if face==0 else front
		var f := _frame(seat,crown,0,1) if face==0 else _frame(seat,crown,7,6)
		_inlay(f,n,.008,.992,.014,.986,SEAL,.006)
		_window(f,n,.022,.978,.033,.967)
		_inlay(f,n,.062,.937,.048,.075,SHUTTER,.02)
		if face==0 and type!=3:
			_inlay(f,n,.354,.646,.925,.984,TAIL_LENS,.024)
			_inlay(f,n,.459,.89,.105,.133,SEAL,.023)
		if type==2 and face==0:
			_inlay(f,n,.482,.518,.036,.949,SEAL,.021)
		if type==2 and face==1:
			_inlay(f,n,.198,.802,.833,.983,DARK,.022)
	# Body-coloured boot return and a full-width shut line behind the car.
	if type<2:
		_chevrons(tail,back)
	elif type==3:
		_inlay(tail,back,.026,.974,.767,.88,Color("742c34",.95),.008)
		_inlay(tail,back,.113,.887,.909,.948,RIM,.012)
	else:
		_inlay(tail,back,.05,.95,.812,.846,METAL,.008)
		_inlay(tail,back,.493,.507,.055,.823,SHUTTER,.014)
	_inlay(tail,back,.347,.653,.383,.604,SEAL,.021)
	_inlay(tail,back,.318,.682,.611,.684,RIM,.024)
	_inlay(grille,front,.194,.806,.173,.801,SEAL,.009)
	for i in 4:
		_inlay(grille,front,.218,.782,.292+i*.13,.326+i*.13,METAL,.015)
	_inlay(grille,front,.183,.817,.776,.831,RIM,.018)
	_inlay(grille,front,.355,.645,.061,.262,SEAL,.021)
	for s: float in [-1.,1.]:
		var n := Vector3.RIGHT*s
		var k := 1 if s>0 else 11
		var j := 6 if s>0 else 7
		var a := _frame(edge,waist,k,(k+1)%12)
		var b := _frame(edge,waist,j-1,j) if s>0 else _frame(edge,waist,j,j+1)
		var x := .5+.498*s
		var y := x-s*(.093 if type<3 else .204)
		var lo := .267 if type==1 or type==2 else .424 if type==0 else .602
		var flank_front := _frame(edge,waist,4,5) if s>0 else _frame(edge,waist,9,8)
		var flank_rear := _frame(edge,waist,3,2) if s>0 else _frame(edge,waist,10,11)
		_inlay(flank_front,n,.0,1.,.507,.837,HEAD_LENS,.022)
		_inlay(flank_rear,n,.0,1.,lo+.102,.99,TAIL_LENS,.022)
		_inlay(a,(n+back).normalized(),.0,1.,lo,.988,TAIL_LENS,.011)
		_inlay(a,(n+back).normalized(),.0,1.,lo+.066,lo+.169,HEAD_LENS,.02)
		_inlay(tail,back,x,y,lo,.984,TAIL_LENS,.019)
		_inlay(tail,back,x,y,lo+.066,lo+.169,HEAD_LENS,.024)
		_inlay(tail,back,x,y,lo+.172,lo+.219,LENS_AMBER,.024)
		_inlay(b,(n+front).normalized(),0.,1.,.504,.835,HEAD_LENS,.014)
		_inlay(b,(n+front).normalized(),0.,1.,.512,.593,LENS_AMBER,.02)
		_inlay(grille,front,x,x-s*.197,.482,.838,SEAL,.021)
		_inlay(grille,front,x,x-s*.178,.526,.801,HEAD_LENS,.026)
		_inlay(grille,front,x,x-s*.167,.752,.806,RIM,.03)
		_inlay(grille,front,x-s*.047,x-s*.124,.109,.213,HEAD_LENS,.018)
		_inlay(tail,back,x-s*.024,x-s*.143,.003,.07,TAIL_LENS,.017)
	if type==1:
		for u: float in [.0,.945]:
			_inlay(_frame(seat,crown,0,1),back,u,u+.055,.054,.912,TAIL_LENS,.023)


func _wheel(w: float,r: float,z: float,s: float,type: int) -> void:
	var normal := Vector3.RIGHT*s
	var o := Vector3(0.,r,z)
	var center := o+normal*(w-.003)
	var radius := .574 if type==2 else .655
	const STEPS := 20
	for i in STEPS:
		var t := TAU*i/STEPS
		var u := TAU*(i+1)/STEPS
		var a := Vector3(0.,cos(t),sin(t))*r
		var b := Vector3(0.,cos(u),sin(u))*r
		var radial := (a+b).normalized()
		var inner := o+normal*(w-.221)
		var shoulder := o+normal*(w-.038)
		var lip := o+normal*(w-.009)
		var recess := o+normal*(w-.019)
		_facet(inner+a,inner+b,shoulder+b,shoulder+a,TREAD,radial)
		_facet(shoulder+a,shoulder+b,center+b*.914,center+a*.914,TYRE,radial+normal)
		_facet(center+a*.914,center+b*.914,lip+b*radius,lip+a*radius,TYRE,normal)
		_facet(lip+a*radius,lip+b*radius,recess+b*(radius-.075),recess+a*(radius-.075),RIM,normal)
		_triangle(recess,recess+a*(radius-.075),recess+b*(radius-.075),DARK,normal)
		_triangle(inner,inner+a,inner+b,TREAD,-normal)
		# Five paired spokes on the two passenger cars, pressed steel half
		# discs with a dark ventilation gap on the van and minibus.
		if i%2==0:
			var step := .59 if type==3 or type==0 else .91
			var c := a.lerp(b,step)*(radius-.067)
			var d := b.lerp(a,.8)*(radius-.067)
			_facet(center+a*.157,center+b*.157,lip+c,lip+d,RIM,normal)
			if type==3 or type==0:
				var end := Vector3(0.,cos(u+.149),sin(u+.149))*r
				_facet(center+a*.157,center+b*.157,lip+end*(radius-.075),lip+b*(radius-.069),METAL,normal)
		_triangle(center,center+a*.157,center+b*.157,METAL,normal)
		if radial.y>0.:
			var arch := o+normal*(w-.03)
			_facet(arch+a*1.115,arch+b*1.115,arch+b*.956,arch+a*.956,SEAL,normal)
