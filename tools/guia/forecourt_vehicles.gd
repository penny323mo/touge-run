extends "res://tools/guia/hill_mesh.gd"
## Parked vehicles for the PJ forecourt. All sections are baked in metres,
## +Z towards the nose. The hatch chevrons and blue lenses are unlettered.
const ENAMEL := Color("e9eae6",.652)
const ALLOY := Color("a9b3b8",.652)
const ORANGE_BAND := Color("f15e20",.652)
const BLUE_LINE := Color("143686",.652)
const BLUE_LENS := Color("154d97",.95)
const HEAD_LENS := Color("b8ccce",.95)
const TAIL_LENS := Color("a61720",.652)
const LENS_AMBER := Color("f6841d",.652)
const REFLECTOR := Color("e8352d",.652)
const RUBBER := Color("25292b")
const SCRAPER := Color("404247")
const PEARL := Color("d6dad8",.652)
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
const BELTS := [Vector4(.867,1.107,-2.142,1.135),Vector4(.876,1.147,-2.343,1.797),
	Vector4(1.06,1.302,-3.364,3.247),Vector4(.839,.933,-1.558,1.074)]
const HEADS := [Vector4(.729,1.606,-1.889,.498),Vector4(.799,1.936,-2.246,1.165),
	Vector4(.983,2.319,-3.218,2.847),Vector4(.697,1.348,-.831,.431)]
# Two distinct silhouettes in the centre apron. The other sites using
# this fleet, including the silver saloons outside WTC, have no fittings.
const SPARE_BAY := Vector2(-27.54,-306.85)
const LOW_VAN_BAY := Vector2(-22.41,-306.93)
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
	var spare := type==0 and centre.distance_squared_to(SPARE_BAY)<.01
	if spare:
		belt.z+=.151
		belt.y+=.041
		head.z+=.078
		head.y+=.056
	elif type==1 and centre.distance_squared_to(LOW_VAN_BAY)<.01:
		head.y-=.162
		head.w-=.08
		belt.y-=.031
	var paint := ALLOY if type==3 else ENAMEL
	var h := dims.x
	var w := dims.y
	var skin := w-.048
	var sill := belt.y-.043
	var e := .42 if type!=2 else .475
	# Shorten just the rear overhang to keep the spare wheel inside
	# the original kerb-side parking envelope. Axles do not move.
	var rear := -h+(.184 if spare else 0.)
	var low := _section(Vector4(w-.149,.205,rear+.128,h-.147),.17 if spare else .24)
	var impact := _section(Vector4(w-.073,e-.092,rear,h),.224)
	var edge := _section(Vector4(skin,e,rear+.041,h-.041),.189)
	var rake: float=[.162,.117,.083,.193][type]
	var waist := _section(Vector4(skin,sill,rear+.069,h-rake),.189)
	# Drop the foremost shoulder under the headlamps. The saloon has a
	# longer bonnet and a steeper air dam than the cab-over coach.
	var fall: float=[.191,.122,.054,.161][type]
	for i in range(4,10):
		var profile: float=[.41,.74,1.,1.,.74,.41][i-4]
		waist[i].y-=fall*profile
	var seat := _section(belt,.147 if type<2 else .16)
	var crown := _section(head,.128)
	var roof := _section(Vector4(head.x-.076,head.y+.089,head.z+.095,head.w-.125),.17)
	var shoulder := _section(Vector4(head.x-.021,head.y+.052,head.z+.041,head.w-.051),.16)
	_contact(h,w)
	_close(low,Vector3.DOWN,TREAD)
	_join(low,impact,SEAL if type!=2 else paint.darkened(.2),true)
	_join(impact,edge,paint.darkened(.1),true)
	_join(edge,waist,paint,true)
	_shoulder(waist,seat,paint,type)
	_join(seat,crown,paint)
	_join(crown,shoulder,paint)
	_join(shoulder,roof,paint)
	_close(roof,Vector3.UP,paint,.035)
	_fascia(edge,waist,seat,crown,type,spare)
	var chin := _frame(impact,edge,7,6)
	_inlay(chin,Vector3.BACK,.154,.846,.239,.984,SEAL,.006)
	for s: float in [-1.,1.]:
		_archways(low,impact,edge,waist,type,s,paint)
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


func _join(lo: PackedVector3Array,hi: PackedVector3Array,paint: Color,cut_sides := false) -> void:
	for i in lo.size():
		if cut_sides and (i==3 or i==9):
			continue
		var j := (i+1)%lo.size()
		_quad(_world(lo[i]),_world(lo[j]),_world(hi[j]),_world(hi[i]),paint)


# Roll the bonnet into its front lip. The cab-over minibus has only
# a shallow cowl between windscreen and lamps.
func _shoulder(waist: PackedVector3Array,seat: PackedVector3Array,paint: Color,type: int) -> void:
	var lip := PackedVector3Array()
	var rise: float=[.068,.043,.012,.061][type]
	for i in waist.size():
		var p := waist[i].lerp(seat[i],.21)
		if i==6 or i==7:
			p.y+=rise
		elif i==5 or i==8:
			p.y+=rise*.67
		lip.append(p)
	for i in waist.size():
		var j := (i+1)%waist.size()
		if i>=4 and i<9:
			_quad(_world(waist[i]),_world(waist[j]),_world(lip[j]),_world(lip[i]),paint.darkened(.047))
			_quad(_world(lip[i]),_world(lip[j]),_world(seat[j]),_world(seat[i]),paint)
		else:
			_quad(_world(waist[i]),_world(waist[j]),_world(seat[j]),_world(seat[i]),paint)
	if type!=2:
		var hood := _frame(lip,seat,7,6)
		for s: float in [-1.,1.]:
			_inlay(hood,Vector3.UP,.5+s*.343,.5+s*.357,.034,.97,paint.darkened(.14),.005)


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


# Chamfered glass and recessed rubber seals, with physical corner radii
# kept independent of the aperture's width and roof rake.
func _pane(f: PackedVector3Array,n: Vector3,base: Vector2,top: Vector2,low: float,high: float,radius: float,depth: float,glass: bool) -> void:
	var offset := n*depth
	var a := _uvp(f,base.x,low)+offset
	var b := _uvp(f,base.y,low)+offset
	var c := _uvp(f,top.y,high)+offset
	var d := _uvp(f,top.x,high)+offset
	var cut := minf(radius,minf(a.distance_to(b),d.distance_to(c))*.21)
	cut=minf(cut,minf(a.distance_to(d),b.distance_to(c))*.167)
	var left := a.direction_to(d)*cut
	var right := b.direction_to(c)*cut
	var sill := a.direction_to(b)*cut
	var rail := d.direction_to(c)*cut
	var down := PANES if glass else SEAL
	var up := HIGH_GLASS if glass else SEAL
	_facet(a+sill,b-sill,b+right,a+left,down,n)
	if glass:
		var p := a.lerp(d,.718)
		var q := b.lerp(c,.804)
		_facet(a+left,b+right,q,p,down,n)
		_facet(p,q,c-right,d-left,up,n)
	else:
		_facet(a+left,b+right,c-right,d-left,down,n)
	_facet(d-left,c-right,c-rail,d+rail,up,n)


func _window(f: PackedVector3Array,n: Vector3,lo: float,hi: float,top_lo: float,top_hi: float,cut := .044) -> void:
	_pane(f,n,Vector2(lo,hi),Vector2(top_lo,top_hi),.056,.936,cut,.014,true)


func _lightbar(head: Vector4,type: int) -> void:
	var z := .211 if type==0 else .784
	var y := head.y+.104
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
				var p := Vector3(side*(.174+.126*i),y+.142,z+d*.146)
				var u := Vector3.RIGHT*.046
				var v := Vector3.UP*.029
				_facet(p-u-v,p+u-v,p+u+v,p-u+v,Color("3378bc",.652),Vector3.BACK*d)


func _flank(edge: PackedVector3Array,waist: PackedVector3Array,seat: PackedVector3Array,crown: PackedVector3Array,type: int,s: float,paint: Color) -> void:
	var a := 3 if s>0 else 10
	var b := 4 if s>0 else 9
	var n := Vector3.RIGHT*s
	var f := _frame(edge,waist,a,b)
	var panes := _frame(seat,crown,a,b)
	var cut := .115 if type==0 else .079
	_pane(panes,n,Vector2(.002,.998),Vector2(.002,.998),.011,.977,cut,.006,false)
	_inlay(panes,n,.016,.984,.0,.028,METAL,.012)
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
		_window(panes,n,lo+gap,hi-gap,tlo+gap,thi-gap,cut*.62 if i==0 or i==divisions.size()-2 else .031)
		if type==2 and i<5:
			_inlay(panes,n,lo,hi,.703,.724,SEAL,.021)
		if i==0 or (type==2 and i<4):
			continue
		var z := lerpf(panes[0].z,panes[1].z,lo)
		var u := inverse_lerp(f[0].z,f[1].z,z)
		# Stop each shut line at its own wheel arch or rocker.
		var car: Vector4=MODELS[type]
		var dz := absf(absf(z)-car.w)
		var end := 0.
		if dz<car.z+.091:
			var h := car.z+sqrt(maxf(0.,(car.z+.091)*(car.z+.091)-dz*dz))
			end=clampf(inverse_lerp(f[0].y,_uvp(f,u,1.).y,h),0.,.705)
		_inlay(f,n,u-.002,u+.002,end,.998,Color("60696b"),.022)
		_inlay(f,n,u+.019,u+.065,.749,.826,SEAL,.025)
		_inlay(f,n,u+.021,u+.064,.777,.837,RIM,.029)
	if type<2:
		var stripe := .574 if type==0 else .592
		_inlay(f,n,.0,1.,stripe,.988,BLUE_LINE,.006)
		_inlay(f,n,0.,1.,stripe+.055,.952,ORANGE_BAND,.013)
		# The band wraps around the pressed return to the lamp clusters.
		for j: int in ([2,4] if s>0 else [8,10]):
			var k := (j+1)%12
			var wrap := _frame(edge,waist,j,k)
			_inlay(wrap,n,.0,1.,stripe,.988,BLUE_LINE,.006)
			_inlay(wrap,n,.0,1.,stripe+.055,.952,ORANGE_BAND,.013)
	elif type==2:
		_inlay(f,n,.026,.975,.876,.919,METAL,.013)
		_inlay(f,n,.843,.991,.626,.994,SEAL,.018)
		_inlay(f,n,.854,.981,.657,.982,PANES,.022)
		for j in 4:
			_inlay(f,n,.034,.131,.195+.083*j,.24+.083*j,SHUTTER,.019)
	else:
		_inlay(f,n,.025,.984,.69,.725,RIM,.013)
	var p := _uvp(panes,.92,.176)
	var dims: Vector4=MODELS[type]
	_mirror(Vector3(s*(dims.y-.066),p.y,p.z),s,paint)
	var length := 2.*(dims.w-dims.z)-.189
	_panel_block(Vector3(s*(dims.y-.061),.283,0.),Vector3(.091,.089,length),METAL if type==0 else SEAL)


# The outer face slopes back from the leading edge to the mirror.
func _mirror(p: Vector3,s: float,paint: Color) -> void:
	var n := Vector3.RIGHT*s
	var u := Vector3.UP*.063
	var tail := p+Vector3.FORWARD*.071
	var a := tail-n*.104-u
	var b := tail+n*.041-u
	var c := tail+n*.066+u*.65
	var d := tail-n*.074+u
	var e := p-n*.117+Vector3.BACK*.079-u*.61
	var f := p+n*.045+Vector3.BACK*.052-u*.43
	var g := p+n*.035+Vector3.BACK*.079+u*.65
	var h := p-n*.087+Vector3.BACK*.088+u*.69
	_facet(a,b,c,d,HIGH_GLASS,Vector3.FORWARD)
	_facet(e,f,g,h,paint,Vector3.BACK)
	_facet(a,b,f,e,RUBBER,Vector3.DOWN)
	_facet(d,c,g,h,paint,Vector3.UP)
	_facet(c,b,f,g,paint,n)
	_facet(d,a,e,h,RUBBER,-n)
	_panel_block(p-n*.08-u*.89,Vector3(.088,.057,.076),SEAL)


# A short spoiler covers the hatch hinge. The van has a shallower
# drip edge, a taller aperture and a black step below its cargo door.
func _hatch(tail: PackedVector3Array,seat: PackedVector3Array,crown: PackedVector3Array,type: int) -> void:
	var n := Vector3.FORWARD
	var width := crown[1].x+.015
	var reach := .112 if type==0 else .046
	var depth := reach+.108
	var y := crown[1].y+.013
	var z := crown[1].z-reach+depth*.5
	_panel_block(Vector3(0.,y,z),Vector3(width*2.,.045,depth),PEARL)
	_panel_block(Vector3(0.,y-.028,z-depth*.38),Vector3(width*1.92,.017,.045),SEAL)
	var trim := PackedVector3Array([tail[3],tail[2],seat[1],seat[0]])
	_inlay(trim,n,.008,.992,.033,.49,RUBBER,.012)
	_inlay(trim,n,.035,.965,.49,.735,RIM,.014)
	_inlay(tail,n,.088,.912,.028,.054,RUBBER,.017)
	for s: float in [-1.,1.]:
		var x := .5+s*.411
		_inlay(tail,n,x,x+s*.012,.046,.968,SCRAPER,.018)
	var step := tail[0].z-.011
	var cap := -.016 if type==1 else .012
	_panel_block(Vector3(0.,tail[0].y+cap,step),Vector3(1.118,.038,.052),RUBBER)


# The red wrap turns towards the rear pillar, with separate clear and
# amber inserts. Only the short wagon has the swept, forward-pointing wing.
func _stop_lamp(tail: PackedVector3Array,side: PackedVector3Array,bend: PackedVector3Array,body: PackedVector3Array,s: float,type: int) -> void:
	var back := Vector3.FORWARD
	var n := Vector3.RIGHT*s
	var lo := .468 if type==0 else .272
	var ux := .5+s*.499
	var vx := .5+s*(.393 if type==0 else .412)
	var shoulder := vx-s*(.059 if type==0 else .023)
	var a := _uvp(tail,ux,lo)
	var b := _uvp(tail,vx,lo)
	var c := _uvp(tail,shoulder,.924)
	var d := _uvp(tail,ux,.982)
	_facet(a+back*.024,b+back*.024,c+back*.024,d+back*.024,TAIL_LENS,back)
	var cut := .26 if type==0 else .32
	_facet(a.lerp(d,cut)+back*.034,b.lerp(c,cut)+back*.034,b.lerp(c,cut+.22)+back*.034,a.lerp(d,cut+.22)+back*.034,HEAD_LENS,back)
	_facet(a.lerp(d,.74)+back*.033,b.lerp(c,.74)+back*.033,b.lerp(c,.907)+back*.033,a.lerp(d,.907)+back*.033,REFLECTOR,back)
	var from := lo+cut*(.98-lo)
	var to := from+.22*(.98-lo)
	for i in 2:
		var f := side if i==0 else bend
		var normal := (n+back*.44).normalized() if i==0 else (n*.47+back).normalized()
		_inlay(f,normal,0.,1.,lo,.985,TAIL_LENS,.018)
		_inlay(f,normal,0.,1.,from,to,HEAD_LENS,.026)
		_inlay(f,normal,0.,1.,to,to+.058,LENS_AMBER,.027)
	if type==0:
		var p := _uvp(body,.001,.492)
		var q := _uvp(body,.079,.876)
		var r := _uvp(body,.063,.979)
		var u := _uvp(body,.001,.986)
		_facet(p+n*.023,q+n*.023,r+n*.023,u+n*.023,TAIL_LENS,n)
		_facet(p.lerp(u,.25)+n*.029,p.lerp(q,.29)+n*.029,p.lerp(q,.55)+n*.029,p.lerp(u,.48)+n*.029,HEAD_LENS,n)


# Round backed carrier on the leftmost wagon. Faces the barrier, with
# the hard upper rim, curved shell and two clipped bands in relief.
func _spare_cover(h: float) -> void:
	var centre := Vector3(-.126,.906,-h+.022)
	var r := .398
	var n := Vector3.FORWARD
	var rear := centre-n*.258
	var rim := centre-n*.063
	for i in 24:
		var t := TAU*i/24.
		var u := TAU*(i+1)/24.
		var a := Vector3(sin(t),cos(t),0.)*r
		var b := Vector3(sin(u),cos(u),0.)*r
		var radial := (a+b).normalized()
		_facet(rear+a,rear+b,rim+b,rim+a,PEARL,radial)
		_facet(rim+a,rim+b,centre+b*.931,centre+a*.931,ENAMEL,radial+n)
		_triangle(centre,centre+a*.931,centre+b*.931,ENAMEL,n)
		_triangle(rear,rear+a,rear+b,TREAD,-n)
	var face := centre+n*.009
	for s: float in [-1.,1.]:
		var x := Vector3.RIGHT*s*r
		var y := Vector3.UP*r
		_facet(face+y*.876,face+x*.894+y*.138,face+x*.879-y*.284,face+y*.433,ORANGE_BAND,n)
		_facet(face+y*.125,face+x*.763-y*.482,face+x*.492-y*.754,face-y*.337,ORANGE_BAND,n)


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
				pts.append(_uvp(f,.5+x*p.x,.112+.815*p.y)+n*.014)
			_facet(pts[0],pts[1],pts[2],pts[3],ORANGE_BAND,n)
	_inlay(f,n,.103,.897,.069,.112,BLUE_LINE,.012)


func _fascia(edge: PackedVector3Array,waist: PackedVector3Array,seat: PackedVector3Array,crown: PackedVector3Array,type: int,spare: bool) -> void:
	var tail := _frame(edge,waist,0,1)
	var grille := _frame(edge,waist,7,6)
	var back := Vector3.FORWARD
	var front := Vector3.BACK
	for face: int in [0,1]:
		var n := back if face==0 else front
		var f := _frame(seat,crown,0,1) if face==0 else _frame(seat,crown,7,6)
		var cut := .121 if type==0 else .082
		_pane(f,n,Vector2(.003,.997),Vector2(.012,.988),.007,.985,cut,.006,false)
		_window(f,n,.026,.974,.038,.962,cut*.81)
		_inlay(f,n,.109,.891,.039,.061,SHUTTER,.02)
		if face==0 and type!=3:
			_inlay(f,n,.367,.633,.912,.98,TAIL_LENS,.025)
			var hub := _uvp(f,.48,.083)+n*.023
			var tip := _uvp(f,.872,.167)+n*.023
			_facet(hub,tip,tip+Vector3.UP*.015,hub+Vector3.UP*.03,SEAL,n)
			_panel_block(hub,Vector3(.079,.042,.018),RUBBER)
		if type==2 and face==0:
			_inlay(f,n,.482,.518,.036,.949,SEAL,.021)
		if type==2 and face==1:
			_inlay(f,n,.198,.802,.833,.983,DARK,.022)
	# Body-coloured boot return and a full-width shut line behind the car.
	if type<2:
		_hatch(tail,seat,crown,type)
		if spare:
			_spare_cover(MODELS[type].x)
		else:
			_chevrons(tail,back)
	elif type==3:
		_inlay(tail,back,.026,.974,.767,.88,Color("742c34",.95),.008)
		_inlay(tail,back,.113,.887,.909,.948,RIM,.012)
	else:
		_inlay(tail,back,.05,.95,.812,.846,METAL,.008)
		_inlay(tail,back,.493,.507,.055,.823,SHUTTER,.014)
	if spare:
		_inlay(tail,back,.714,.918,.148,.497,RUBBER,.024)
		_inlay(tail,back,.726,.906,.184,.478,SEAL,.028)
	else:
		_inlay(tail,back,.338,.662,.391,.64,SCRAPER,.023)
		_inlay(tail,back,.348,.652,.402,.62,SEAL,.028)
		_inlay(tail,back,.326,.674,.642,.688,RIM,.026)
	# Slotted upper grille, chrome brow and separate lower intake.
	_pane(grille,front,Vector2(.271,.729),Vector2(.174,.826),.391,.879,.039,.012,false)
	for i in 3:
		var w := .219+i*.033
		_inlay(grille,front,.5-w,.5+w,.483+i*.123,.515+i*.123,RIM,.019)
	_inlay(grille,front,.174,.826,.835,.885,RIM,.02)
	_pane(grille,front,Vector2(.148,.852),Vector2(.221,.779),.038,.284,.026,.016,false)
	_inlay(grille,front,.355,.645,.146,.344,RUBBER,.022)
	for s: float in [-1.,1.]:
		var n := Vector3.RIGHT*s
		var k := 1 if s>0 else 11
		var j := 6 if s>0 else 7
		var a := _frame(edge,waist,k,(k+1)%12)
		var b := _frame(edge,waist,j-1,j) if s>0 else _frame(edge,waist,j,j+1)
		var x := .5+.498*s
		var flank_front := _frame(edge,waist,4,5) if s>0 else _frame(edge,waist,9,8)
		var flank_rear := _frame(edge,waist,3,2) if s>0 else _frame(edge,waist,10,11)
		_inlay(flank_front,n,.0,1.,.507,.837,HEAD_LENS,.022)
		if type<2:
			_stop_lamp(tail,flank_rear,a,_frame(edge,waist,3,4) if s>0 else _frame(edge,waist,10,9),s,type)
		else:
			var y := x-s*(.093 if type==2 else .204)
			var lo := .267 if type==2 else .602
			_inlay(flank_rear,n,.0,1.,lo+.102,.99,TAIL_LENS,.022)
			_inlay(a,(n+back).normalized(),.0,1.,lo,.988,TAIL_LENS,.011)
			_inlay(a,(n+back).normalized(),.0,1.,lo+.066,lo+.169,HEAD_LENS,.02)
			_inlay(tail,back,x,y,lo,.984,TAIL_LENS,.019)
			_inlay(tail,back,x,y,lo+.066,lo+.169,HEAD_LENS,.024)
			_inlay(tail,back,x,y,lo+.172,lo+.219,LENS_AMBER,.024)
		_inlay(b,(n+front).normalized(),0.,1.,.504,.835,HEAD_LENS,.014)
		_inlay(b,(n+front).normalized(),0.,1.,.512,.593,LENS_AMBER,.02)
		var lens := PackedVector3Array([_uvp(grille,x,.509),_uvp(grille,x-s*.226,.445),_uvp(grille,x-s*.159,.858),_uvp(grille,x,.939)])
		_inlay(lens,front,.0,1.,0.,1.,SEAL,.02)
		_inlay(lens,front,.03,.945,.113,.867,HEAD_LENS,.026)
		_inlay(lens,front,.02,.96,.684,.879,RIM,.03)
		_inlay(lens,front,.097,.158,.098,.674,LENS_AMBER,.031)
		_inlay(grille,front,x-s*.024,x-s*.13,.1,.251,RUBBER,.019)
		_inlay(grille,front,x-s*.04,x-s*.098,.13,.219,HEAD_LENS,.021)
		_inlay(tail,back,x-s*.024,x-s*.143,.003,.07,TAIL_LENS,.017)


# Skin follows the wheel openings, including the vertical cut to the
# sill. The inner tub is behind the tyres, not painted over their faces.
func _archways(low: PackedVector3Array,impact: PackedVector3Array,edge: PackedVector3Array,waist: PackedVector3Array,type: int,s: float,paint: Color) -> void:
	var dims: Vector4=MODELS[type]
	var w := dims.y
	var r := dims.z
	var a := 3 if s>0 else 10
	var b := 4 if s>0 else 9
	var n := Vector3.RIGHT*s
	var opening := r+.038
	var flare := r+.075
	var line := r+flare+.011
	# Interpolate the sloping bumper seams at the arch crown. A
	# constant Z here would leave a visible slit behind each headlamp.
	var start := edge[a].lerp(waist[a],inverse_lerp(edge[a].y,waist[a].y,line))
	var stop := edge[b].lerp(waist[b],inverse_lerp(edge[b].y,waist[b].y,line))
	var moulding := RUBBER if type==0 else paint.darkened(.09)
	_facet(start,stop,waist[b],waist[a],paint,n)
	var first := start
	var end := stop
	var inner_left := start
	var inner_right := stop
	for axle: float in [-dims.w,dims.w]:
		var rim := PackedVector3Array()
		var lip := PackedVector3Array()
		for i in range(-1,12):
			var theta := (clampf(i,0,10)-5.)*PI*.1
			var drop := i<0 or i>10
			rim.append(Vector3(s*(w-.028),.205 if drop else r+cos(theta)*flare,axle+sin(theta)*flare))
			lip.append(Vector3(s*(w-.004),.205 if drop else r+cos(theta)*opening,axle+sin(theta)*opening))
		for i in rim.size()-1:
			var f := rim[i]
			var g := rim[i+1]
			var p := lip[i]
			var q := lip[i+1]
			var inward := Vector3(0.,r-(p.y+q.y)*.5,axle-(p.z+q.z)*.5)
			_facet(f,g,q,p,moulding,n)
			_facet(p,q,q-n*.204,p-n*.204,TREAD,inward)
			if i>0 and i<rim.size()-2:
				_facet(f,g,Vector3(start.x,line,g.z),Vector3(start.x,line,f.z),paint,n)
		var back := Vector3(s*(w-.208),.205,axle-flare)
		var rear := back+Vector3.BACK*2.*flare
		var up := Vector3.UP*(line-.205)
		_facet(back,rear,rear+up,back+up,TREAD,n)
		if axle<0.:
			first=rim[0]
			inner_left=rim[-1]
		else:
			end=rim[-1]
			inner_right=rim[0]
	for i: int in [a,b]:
		var f := first if i==a else end
		var z := f.z
		var v := Vector3(f.x,r,z)
		var p := start if i==a else stop
		var q := Vector3(p.x,line,z)
		_facet(low[i],f,v,impact[i],SEAL if type!=2 else paint.darkened(.18),n)
		_triangle(impact[i],v,edge[i],paint.darkened(.14),n)
		_facet(edge[i],v,q,p,paint,n)
	var u := Vector3.UP*(r-.205)
	_facet(inner_left,inner_right,inner_right+u,inner_left+u,SEAL,n)
	_facet(inner_left+u,inner_right+u,Vector3(start.x,line,inner_right.z),Vector3(start.x,line,inner_left.z),paint,n)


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
		if i%(4 if type==3 or type==0 else 2)==0:
			var step := .63 if type==3 or type==0 else .91
			var c := a.lerp(b,step)*(radius-.067)
			var d := b.lerp(a,.8)*(radius-.067)
			_facet(center+a*.157,center+b*.157,lip+c,lip+d,RIM,normal)
			if type==3 or type==0:
				var end := Vector3(0.,cos(u+.272),sin(u+.272))*r
				_facet(center+a*.157,center+b*.157,lip+end*(radius-.075),lip+b*(radius-.069),METAL,normal)
		_triangle(center,center+a*.157,center+b*.157,METAL,normal)
