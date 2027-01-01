extends "res://tools/guia/street_mesh.gd"
## Outer Harbour. Surveyed plan from the same OSM extract as the circuit.
## Grades, sections, bay sizes, finishes and temporary screens are estimates.
## The two oblique crossings have independent centrelines. The second
## footbridge, the lifts and the covered walkway belong to the same route.
const AT_380 := Vector2(717.09798,-660.155412)
const ALONG := Vector2(-.84040748,.54195504)
const ACROSS := Vector2(-.54195504,-.84040748)
const WALK := 10.18
const IVORY := Color("e4e5df")
const ALUMINIUM := Color("bfc7c7",.652)
const GRANITE := Color("a9a59b",.795)
const CONCRETE := Color("bdb9b0",.795)
const SHADOW := Color("676963")
const MAROON := Color("843537")
const SKY_PANEL := Color("91bdc3",.95)
const SEAL := Color("47535a")
const RACE := Color("e9a825")
const INK := Color("1c2431")


func build(cells: Dictionary) -> void:
	_begin(cells,0)
	_viaduct()
	_begin(cells,1)
	_terminal()
	_begin(cells,2)
	_link()
	_begin(cells,3)
	_harbour_street()


func _begin(cells: Dictionary, index: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(111,index)]=st


# The race survey is tangent over this part of Avenida da Amizade.
func _at(m: float, side: float) -> Vector2:
	return AT_380+ALONG*(m-380.)+ACROSS*side


func _rod(a: Vector2,b: Vector2,ya: float,yb: float,radius: float,paint: Color) -> void:
	writer._tube(st,_xyz(a,ya),_xyz(b,yb),radius,paint)


# Octagonal shafts with a flared head, chamfered corners and a darker
# plinth. The rings share sections so no cap cuts through the bearing.
func _column(p: Vector2,u: Vector2,top: float,major: bool) -> void:
	var n := Vector2(-u.y,u.x)
	var w := 1.39 if major else .47
	var d := .78 if major else .45
	var head := 3.06 if major else 1.43
	var neck := top-(1.33 if major else .74)
	var skirt := minf(3.56,neck-.28)
	var levels := [Vector3(w+.14,1.,d+.13),Vector3(w+.14,skirt,d+.13),
		Vector3(w,skirt+.15,d),Vector3(w,neck,d),Vector3(head,top-.34,d+.09),Vector3(head,top,d+.09)]
	var last := PackedVector3Array()
	for j in levels.size():
		var l: Vector3=levels[j]
		var ring := PackedVector3Array()
		var c := minf(.22,l.z*.38)
		for pt: Vector2 in [Vector2(l.x-c,-l.z),Vector2(l.x,-l.z+c),Vector2(l.x,l.z-c),Vector2(l.x-c,l.z),
				Vector2(-l.x+c,l.z),Vector2(-l.x,l.z-c),Vector2(-l.x,-l.z+c),Vector2(-l.x+c,-l.z)]:
			ring.append(_xyz(p+n*pt.x+u*pt.y,l.y))
		if j>0:
			var paint := GRANITE if j==1 or j==4 else CONCRETE
			for i in 8:
				var k := (i+1)%8
				_quad(last[i],ring[i],ring[k],last[k],paint)
		last=ring
	# The exposed ends of the cap and two elastomer pads support the deck.
	_quad(last[0],last[7],last[4],last[3],CONCRETE)
	_quad(last[0],last[3],last[2],last[1],CONCRETE)
	_quad(last[7],last[6],last[5],last[4],CONCRETE)
	for side: float in [-1.,1.]:
		var q := p+n*(2.08 if major else .93)*side
		_beam(q-u*d*.73,q+u*d*.73,top,top,.68 if major else .46,.24,DARK)


# Shared mitres at the curved returns keep the kerb and the underside
# closed. The section runs from the road crown out to both fasciae and
# around the two lowered webs of the concrete box.
func _viaduct() -> void:
	# OSM 183803723 / 183803716. The far ground returns are condensed.
	var points := PackedVector2Array([Vector2(854.75,-653.75),Vector2(830.72,-652.83),Vector2(808.45,-651.98),
		Vector2(798.68,-651.6),Vector2(790.21,-651.82),Vector2(781.77,-652.88),Vector2(751.17,-660.88),
		Vector2(700.46,-674.12),Vector2(692.24,-677.58),Vector2(684.67,-682.29),Vector2(677.95,-688.13),
		Vector2(672.24,-694.96),Vector2(658.75,-715.73),Vector2(645.29,-736.45),Vector2(631.81,-757.23),Vector2(618.33,-777.98)])
	var level := PackedFloat32Array([2.44,4.20,6.18,7.03,7.74,8.50,10.88,10.88,10.50,10.04,9.54,9.03,7.39,5.72,4.06,2.43])
	var axes := PackedVector2Array()
	for i in points.size():
		var v := points[maxi(0,i-1)].direction_to(points[i])
		var w := points[i].direction_to(points[mini(points.size()-1,i+1)])
		var bisector := (v+w)/(1.+v.dot(w))
		axes.append(Vector2(-bisector.y,bisector.x))
	var profile := PackedVector2Array([Vector2(-3.76,0.),Vector2(3.76,0.),Vector2(3.76,.25),Vector2(4.25,.25),
		Vector2(4.25,-.18),Vector2(4.18,-.24),Vector2(4.18,-.34),Vector2(3.04,-.57),
		Vector2(2.60,-1.47),Vector2(1.62,-1.47),Vector2(1.54,-1.29),Vector2(-1.54,-1.29),
		Vector2(-1.62,-1.47),Vector2(-2.60,-1.47),Vector2(-3.04,-.57),Vector2(-4.18,-.34),
		Vector2(-4.18,-.24),Vector2(-4.25,-.18),Vector2(-4.25,.25),Vector2(-3.76,.25)])
	var paints := [Color("56595a"),GRANITE,CONCRETE,CONCRETE,SHADOW,GRANITE,GRANITE,CONCRETE,
		SHADOW,GRANITE,Color("85847e"),GRANITE,SHADOW,CONCRETE,GRANITE,GRANITE,SHADOW,CONCRETE,CONCRETE,GRANITE]
	var last := PackedVector3Array()
	for i in points.size():
		var section := PackedVector3Array()
		for v: Vector2 in profile:
			section.append(_xyz(points[i]+axes[i]*v.x,level[i]+v.y))
		if i>0:
			for j in profile.size():
				var k := (j+1)%profile.size()
				_quad(last[j],section[j],section[k],last[k],paints[j])
			_guard(points[i-1],points[i],axes[i-1],axes[i],level[i-1],level[i])
		last=section
	# The elevated part rests on bearings. Low approach ends have solid
	# retaining cheeks that taper right into the adjacent pavement.
	for i: int in [2,5,6,7,10,12,13]:
		var axis := axes[i].normalized()
		_column(points[i],Vector2(axis.y,-axis.x),level[i]-1.69,true)
	for i: int in [0,1,13,14]:
		for sign_n: float in [-1.,1.]:
			var a := points[i]+axes[i]*(2.53*sign_n)
			var b := points[i+1]+axes[i+1]*(2.53*sign_n)
			_beam(a,b,level[i]-4.94,level[i+1]-4.94,.32,3.71,GRANITE)
	for i: int in [0,points.size()-1]:
		var n := axes[i]
		var v := Vector2(n.y,-n.x)
		for side: float in [-1.,1.]:
			var p := points[i]+n*4.02*side
			_beam(p-v*.09,p+v*.09,level[i]-.27,level[i]-.27,.47,.52,CONCRETE)
			if i>0:
				_rod(p,p,level[i]+.23,level[i]+1.14,.09,MAROON)
	# End diaphragms and linear under-deck lights.
	var start := points[6]
	var end := points[7]
	var u := start.direction_to(end)
	var n := Vector2(-u.y,u.x)
	for t: float in [.02,.26,.50,.74,.98]:
		var p := start.lerp(end,t)
		_beam(p-n*2.58,p+n*2.58,9.32,9.32,.29,.31,GRANITE)
		if t>.1 and t<.9:
			for s: float in [-1.,1.]:
				var lamp := p+n*(1.1*s)
				_lamp(lamp-u*.67,lamp+u*.67,9.21,9.21,.21,.16)
	for sign_n: float in [-1.,1.]:
		var base := start.lerp(end,.48+.29*sign_n)+n*3.98*sign_n
		var tip := base-n*2.24*sign_n
		_rod(base,base,11.06,16.90,.108,ALUMINIUM)
		_rod(base,tip,16.86,17.15,.084,ALUMINIUM)
		_lamp(tip-n*.47,tip+n*.47,17.,17.,.41,.18)


func _guard(a: Vector2,b: Vector2,n: Vector2,m: Vector2,ya: float,yb: float) -> void:
	var count := maxi(1,roundi(a.distance_to(b)/(2.74 if maxf(ya,yb)>8.2 else 4.1)))
	for side: float in [-1.,1.]:
		var p := a+n*(4.02*side)
		var q := b+m*(4.02*side)
		for h: float in [.48,.80,1.13]:
			_rod(p,q,ya+h,yb+h,.076 if h>1. else .054,MAROON)
		for i in count:
			var t := float(i)/count
			var y := lerpf(ya,yb,t)
			var post := p.lerp(q,t)
			_rod(post,post,y+.23,y+1.14,.09,MAROON)


# The older terminal crossing has a white X truss. The covered link
# has a low metal screen, lighter posts and blue-green roof panels.
func _gallery(a: Vector2,b: Vector2,style: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	var full := style==0
	var length := a.distance_to(b)
	var count := maxi(1,roundi(length/(3.58 if full else 3.95)))
	var roof := IVORY if full else SKY_PANEL
	_beam(a,b,WALK-.58,WALK-.58,3.34,.58,GRANITE)
	_beam(a,b,WALK+2.92,WALK+2.92,3.38,.14,roof)
	for side: float in [-1.,1.]:
		var out := n*side
		var p := a+out*1.55
		var q := b+out*1.55
		_beam(p,q,WALK-.51,WALK-.51,.32,.33,IVORY)
		_beam(p,q,WALK+2.81,WALK+2.81,.26,.24,IVORY)
		_beam(p,q,WALK+.025,WALK+.025,.078,1.02,Color("788991",.652))
		_rod(p,q,WALK+1.09,WALK+1.09,.067,ALUMINIUM)
		if full:
			_rod(p+out*.115,q+out*.115,WALK-.01,WALK-.01,.116,IVORY)
			_rod(p+out*.115,q+out*.115,WALK+2.93,WALK+2.93,.107,IVORY)
		for i in count+1:
			var f := p.lerp(q,float(i)/count)
			_rod(f,f,WALK-.07,WALK+2.96,.121 if full else .125,IVORY)
			if i==count:
				continue
			var g := p.lerp(q,float(i+1)/count)
			if full or (style==1 and side>0.) or style==2:
				var h := 2.91 if full else 1.09
				var r := .101 if full else .063
				_rod(f+out*.119,g+out*.119,WALK+.01,WALK+h,r,IVORY)
				_rod(f+out*.119,g+out*.119,WALK+h,WALK+.01,r,IVORY)
		if style==0 or style==2:
			var edge := a+out*1.77
			var crossing := edge-u*((edge-AT_380).dot(ACROSS)/u.dot(ACROSS))
			_shield(crossing,u*side,out,21.0 if full else 16.6)
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_rod(p-n*1.59,p+n*1.59,WALK+2.87,WALK+2.87,.105,IVORY)
		if i%3==1 and i<count:
			_lamp(p-n*.61,p+n*.61,WALK+2.73,WALK+2.73,.16,.125)


# The cloth has a small original chequer and no sponsor decals.
func _shield(c: Vector2,u: Vector2,n: Vector2,length: float) -> void:
	var lo := WALK-.12
	var hi := WALK+1.26
	var half := length*.5
	_beam(c-u*half,c+u*half,lo,lo,.095,hi-lo,INK)
	for y: float in [lo-.015,hi-.028]:
		_rod(c-u*half,c+u*half,y,y,.048,ALUMINIUM)
	for i in 7:
		var v := c+u*lerpf(-half+.16,half-.16,float(i)/6.)
		_rod(v,v-n*.26,lo+.08,lo+.08,.045,SEAL)
		_rod(v,v-n*.26,hi-.08,hi-.08,.045,SEAL)
	var face := c+n*.072
	for sign_u: float in [-1.,1.]:
		var v := u*sign_u
		var a := face+v*(half-.035)
		var b := face+v*(half-5.34)
		_patch(a,a,b+v*1.04,b,sign_u,RACE)
		for j in 2:
			var p := b-v*(.35+j*.49)
			_patch(p,p+v*1.04,p+v*.80,p-v*.24,sign_u,IVORY)
	for i in 5:
		for j in 3:
			if (i+j)%2:
				continue
			var f := face+u*(i-2.5)*.35
			var y := lo+.166+j*.35
			_quad(_xyz(f,y),_xyz(f,y+.35),_xyz(f+u*.35,y+.35),_xyz(f+u*.35,y),IVORY)


func _patch(a: Vector2,b: Vector2,c: Vector2,d: Vector2,side: float,colour: Color) -> void:
	var lo := WALK-.07
	var hi := WALK+1.23
	if side<0.:
		_quad(_xyz(a,lo),_xyz(b,hi),_xyz(c,hi),_xyz(d,lo),colour)
	else:
		_quad(_xyz(d,lo),_xyz(c,hi),_xyz(b,hi),_xyz(a,lo),colour)


func _landing(a: Vector2,b: Vector2,width: float) -> void:
	_beam(a,b,WALK-.59,WALK-.59,width,.579,CONCRETE)
	_beam(a,b,WALK+2.89,WALK+2.89,width+.04,.155,IVORY)


func _parapet(a: Vector2,b: Vector2) -> void:
	_beam(a,b,WALK-.01,WALK-.01,.10,1.04,METAL)
	_rod(a,b,WALK+1.06,WALK+1.06,.067,IVORY)
	_rod(a,a,WALK-.03,WALK+2.96,.115,IVORY)
	_rod(b,b,WALK-.03,WALK+2.96,.115,IVORY)


func _terminal() -> void:
	# OSM 22988114, 505094037, 402083741, 297728729. The two cross-street
	# landings open towards the stairs and the sheltered side gallery.
	var west := Vector2(736.30,-654.23)
	var east := Vector2(682.06,-668.23)
	var u := west.direction_to(east)
	_gallery(west+u*4.12,east,0)
	_column(west,u,WALK-.81,false)
	_column(west.lerp(east,.72),u,WALK-.80,false)
	_column(east,u,WALK-.80,false)
	_landing(_at(365.65,-13.66),_at(374.90,-13.66),6.47)
	_parapet(_at(368.08,-16.77),_at(374.90,-16.77))
	_parapet(_at(365.70,-14.31),_at(365.70,-10.55))
	_parapet(_at(365.70,-10.55),_at(369.08,-10.55))
	_parapet(_at(373.71,-10.55),_at(374.90,-10.55))
	_stairs(_at(374.90,-11.96),_at(389.90,-11.96))
	# Exterior corner, stair branch, and the surveyed w1225693434
	# first-floor entrance at the front of Oceanus (right of the road).
	_landing(_at(404.00,25.77),_at(419.43,25.77),3.42)
	_parapet(_at(404.12,27.33),_at(412.49,27.33))
	_parapet(_at(406.22,24.21),_at(416.52,24.21))
	_parapet(_at(415.74,27.33),_at(419.30,27.33))
	_parapet(_at(419.30,27.33),_at(419.30,24.23))
	_column(_at(414.11,25.77),ALONG,WALK-.81,false)
	_stairs(_at(417.95,24.10),_at(417.95,9.12))
	_gallery(_at(414.11,27.42),_at(414.11,32.10),3)
	_landing(_at(412.45,33.80),_at(415.79,33.80),3.45)
	_parapet(_at(412.54,32.07),_at(412.54,35.39))
	# The far end continues to Jai Alai along 22988114.
	_gallery(_at(415.79,33.80),Vector2(664.772,-666.563),3)
	_column(_at(414.11,33.82),ALONG,WALK-.81,false)


func _link() -> void:
	# OSM 542006699. Bring the centreline 3.6 m towards the road so
	# the left fascia clears the existing plant's surveyed front face.
	_gallery(_at(374.90,-15.30),_at(505.03,-15.30),1)
	for m: float in [373.20,395.98,418.76,441.54,464.32,487.10,509.88]:
		_column(_at(m,-15.30),ALONG,WALK-.80,false)
	_beam(_at(365.52,-14.04),_at(515.05,-14.04),1.55,1.55,6.82,1.48,GRANITE)
	_beam(_at(365.52,-10.61),_at(515.05,-10.61),2.92,2.92,.19,.18,IVORY)


func _harbour_street() -> void:
	# OSM 290884053, 290884061, 290884075 and the two elevator spurs.
	# On the right, move the lift to the far side of the stairs to clear
	# the existing Oceanus return and maintain the road safety margin.
	var street := Vector2(613.20,-577.14)
	var axis := street.direction_to(Vector2(601.90,-594.48))
	_gallery(street-axis*.18,street+axis*22.12,2)
	_landing(_at(505.03,-15.30),_at(514.04,-15.30),3.39)
	_parapet(_at(505.03,-13.74),_at(510.72,-13.74))
	_parapet(_at(508.10,-16.88),_at(510.72,-16.88))
	_parapet(_at(513.92,-16.90),_at(513.92,-13.71))
	_column(_at(512.32,-15.28),ACROSS,WALK-.81,false)
	_stairs(_at(512.31,-16.95),_at(512.26,-33.62))
	_lift(_at(506.55,-18.37),ACROSS)
	_landing(_at(510.74,10.25),_at(515.33,10.25),3.36)
	_parapet(_at(510.85,8.68),_at(510.85,11.84))
	_parapet(_at(513.98,8.68),_at(515.31,8.68))
	_parapet(_at(513.98,11.84),_at(515.31,11.84))
	_column(_at(512.43,10.25),ACROSS,WALK-.81,false)
	_stairs(_at(512.43,11.90),_at(512.49,24.50))
	_lift(_at(516.75,10.25),-ALONG)


func _lift(c: Vector2,face: Vector2) -> void:
	var u := Vector2(-face.y,face.x)
	_beam(c-u*1.45,c+u*1.45,1.2,1.2,2.90,1.88,CONCRETE)
	_beam(c-u*1.35,c+u*1.35,3.06,3.06,2.70,10.66,GLASS)
	for side: float in [-1.,1.]:
		for end: float in [-1.,1.]:
			var post := c+u*side*1.34+face*end*1.34
			_beam(post-u*.095,post+u*.095,3.05,3.05,.19,10.74,IVORY)
	for y: float in [3.12,6.52,9.74,13.44]:
		_beam(c-u*1.40,c+u*1.40,y,y,2.80,.22,ALUMINIUM)
	_beam(c-u*1.45,c+u*1.45,13.67,13.67,2.90,.38,IVORY)
	for y: float in [3.08,WALK]:
		var door := c+face*1.41
		_beam(door-u*.86,door+u*.86,y,y,.13,2.45,SEAL)
		for sign_u: float in [-1.,1.]:
			var p := door+u*.37*sign_u+face*.075
			_beam(p-u*.348,p+u*.348,y,y,.048,2.21,ALUMINIUM)
		_beam(door-u*.23+face*.09,door+u*.23+face*.09,y+2.28,y+2.28,.06,.085,BLUE)


func _stairs(a: Vector2,b: Vector2) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	var middle := (a+b)*.5
	var y := (WALK+3.08)*.5
	var p := middle-u*.73
	var q := middle+u*.73
	_flight(a,p,WALK,y)
	_flight(q,b,y,3.08)
	_beam(p,q,y-.58,y-.58,2.82,.58,CONCRETE)
	_beam(p,q,y+2.82,y+2.82,2.88,.13,SKY_PANEL)
	_column(middle,u,y-.80,false)
	for side: float in [-1.,1.]:
		var off := n*1.32*side
		_beam(p+off,q+off,y-.19,y-.19,.13,.88,ALUMINIUM)
		_rod(p+off,q+off,y+1.08,y+1.08,.062,IVORY)
		_rod(middle+off,middle+off,y,y+2.89,.097,IVORY)
	_beam(b-u*.60,b+u*.85,1.4,1.4,3.03,1.67,GRANITE)


func _flight(a: Vector2,b: Vector2,ya: float,yb: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	var width := n*1.32
	_beam(a,b,ya-.55,yb-.55,2.69,.53,GRANITE)
	_beam(a,b,ya+2.82,yb+2.82,2.88,.13,SKY_PANEL)
	# The risers sit between continuous stringers. Keep the treads real
	# even when looking up from the road at the back of a flight.
	for i in 21:
		var p := a.lerp(b,float(i)/21.)
		var q := a.lerp(b,float(i+1)/21.)
		var y := lerpf(ya,yb,float(i)/21.)
		var low := lerpf(ya,yb,float(i+1)/21.)
		_quad(_xyz(p-width,y),_xyz(q-width,y),_xyz(q+width,y),_xyz(p+width,y),CONCRETE)
		_quad(_xyz(q-width,low),_xyz(q+width,low),_xyz(q+width,y),_xyz(q-width,y),SHADOW)
	for side: float in [-1.,1.]:
		var p := a+width*side
		var q := b+width*side
		_beam(p,q,ya-.38,yb-.38,.145,1.07,ALUMINIUM)
		_rod(p,q,ya+1.08,yb+1.08,.063,IVORY)
		_rod(p,q,ya+2.83,yb+2.83,.095,IVORY)
		for j in 5:
			var t := j*.25
			var f := p.lerp(q,t)
			var y := lerpf(ya,yb,t)
			_rod(f,f,y+.62,y+(2.89 if j%2==0 else 1.10),.087,IVORY)
