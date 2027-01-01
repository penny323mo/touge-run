extends "res://tools/guia/street_mesh.gd"
## Two separate OSM parcels at the Outer Harbour. The hotel has the
## mapped height of 25.7 m. Plant height, apron levels and all sections
## are estimated from the SJM, curtain wall contractor and DSPA views.
## All geometry is baked. There is no per-frame construction.
const HOTEL := Vector2(619.23,-738.26)
const AXIS := Vector2(-.55206218,-.83380294)
const FRONT := Vector2(.83380294,-.55206218)
const WHARF := Vector2(630.98,-583.19)
const LINE := Vector2(.83994976,-.54266417)
const STREET := Vector2(-.54266417,-.83994976)
const WALK := 10.18
const STONE := Color("cacdcd",.795)
const PORCELAIN := Color("e0e4e5",.795)
const SATIN := Color("aebcc5",.652)
const EDGE := Color("708493",.652)
const STEEL := Color("425360",.652)
const SEAM := Color("2b3944")
const SMOKE := Color("182632",.95)
const SHADOW := Color("19232b")
const PALE := Color("e0e3de")
const ROAD_BASE := Color("a19d95",.795)
const PIPE := Color("343e46")
const SHUTTER := Color("667880",.652)


func build(cells: Dictionary) -> void:
	_begin(cells,0)
	_hotel()
	_begin(cells,1)
	_front_bridge()
	_begin(cells,2)
	_plant()


func _begin(cells: Dictionary, index: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(114,index)]=st


func _rod(a: Vector2,b: Vector2,lo: float,hi: float,r: float,paint: Color) -> void:
	writer._tube(st,_xyz(a,lo),_xyz(b,hi),r,paint)


# Local x is left to right when viewed from the ferry terminal. Positive
# depth points out of the facade. The near side faces the Oceanus link.
func _h(x: float,z: float) -> Vector2:
	return HOTEL+AXIS*x+FRONT*z


func _v(x: float,y: float,z: float) -> Vector3:
	return _xyz(_h(x,z),y)


func _bar(a: float,b: float,z: float,depth: float,y: float,height: float,paint: Color) -> void:
	_beam(_h(a,z),_h(b,z),y,y,depth,height,paint)


func _hotel() -> void:
	# w192179911. The notch at the back belongs to the old court.
	# Recess both street walls so the arcades and bridge open into space.
	var ring := PackedVector2Array([_h(4.,-3.55),_h(4.,-86.59),_h(94.25,-85.11),
		_h(93.49,-75.53),_h(105.,-75.50),_h(104.17,-3.55)])
	writer._block(st,ring,-.8,28.10,Color("737f85"))
	_bar(3.98,104.14,-2.38,2.53,8.36,19.62,SEAM)
	_bar(3.97,104.19,-1.68,3.76,27.91,.21,SATIN)
	# Ground floor. Deep, dark bays between paired light stone piers.
	_bar(-7.9,104.50,.62,10.0,.42,2.57,ROAD_BASE)
	_bar(3.91,104.20,-1.55,4.28,8.18,.52,STONE)
	_bar(3.93,104.21,-.02,1.35,8.60,.24,EDGE)
	_bar(4.,104.11,-3.44,.30,2.96,5.25,LOBBY)
	for i in 14:
		var x := 4.06+i*7.49
		_bar(x,x+2.60,-1.67,3.52,2.85,5.39,PORCELAIN)
		_bar(x-.025,x+2.625,-1.66,3.57,2.93,.52,STEEL)
		_bar(x+.01,x+2.59,.116,.09,6.14,.061,SATIN)
		if i==13:
			break
		var p := x+5.03
		_bar(p-.07,p+.07,-3.17,.22,2.93,5.29,SATIN)
		_bar(x+2.60,x+7.49,-3.12,.24,6.69,.17,STEEL)
		if i==3 or i==7 or i==11:
			_lamp(_h(p-.87,-1.18),_h(p+.87,-1.18),8.06,8.06,.39,.137,DOWNLIGHT)
	# An open-sided wing faces Oceanus. A glazed setback, a screened
	# upper return and a tilted pale cheek follow the old hall's roof.
	_bar(1.15,4.04,-44.95,83.18,2.32,6.23,SMOKE)
	_bar(1.19,4.10,-44.92,83.10,13.52,10.98,SHADOW)
	_bar(1.07,4.05,-44.94,83.28,24.42,.47,EDGE)
	for i in 11:
		var z := -4.14-7.98*i
		_bar(.89,1.46,z,.74,2.16,6.53,STONE)
		_bar(.89,1.46,z,.72,13.46,11.02,STEEL)
	for i in 9:
		var y := 14.05+1.15*i
		_beam(_h(1.05,-85.7),_h(1.05,-3.38),y,y,.45,.27,EDGE)
	# Sloping cheek and high, open roof rails behind the leading blade.
	_quad(_v(.78,16.24,-3.52),_v(.78,24.77,-3.52),
		_v(4.19,28.08,.49),_v(4.19,16.24,.49),PORCELAIN)
	for i in 6:
		var y := 23.73+i*.82
		_beam(_h(4.11,-23.20),_h(4.11,-.15),y,y,.27,.23,SATIN)
	_bar(3.60,4.44,-23.14,.74,23.45,4.64,STEEL)
	_side_door()
	_folded_screen()
	_roof_letters()
	# Planted traffic islands at the stair foot and forecourt kerb.
	for x: float in [-4.05,24.4,51.05,83.15]:
		_bar(x-2.95,x+2.95,4.55,1.28,2.82,.59,STONE)
		_bar(x-2.80,x+2.80,4.55,1.10,3.37,.41,Color("536d37"))
		for sign_x: float in [-1.,1.]:
			var pole := _h(x+sign_x*3.43,4.55)
			_rod(pole,pole,2.90,3.91,.108,STEEL)
			_rod(pole,pole,3.83,3.98,.12,PALE)


func _side_door() -> void:
	# w403997865 shares node 4062824256 at (593.7838,-721.53914).
	# The 3.60 m gallery ends at x=.106. Reveal width is 4.44 m.
	# The returned sill lies just below the deck and the canopy above
	# its 13.24 m roof. No wall or mullion crosses the approach.
	const MID := -30.44807
	for edges: Vector2 in [Vector2(-86.55,MID-2.22),Vector2(MID+2.22,-3.43)]:
		var z := (edges.x+edges.y)*.5
		_bar(1.04,4.03,z,edges.y-edges.x,8.42,5.16,STEEL)
		_beam(_h(.96,edges.x+.035),_h(.96,edges.y-.035),9.81,9.81,.42,.45,SATIN)
	_bar(-.08,4.16,MID,4.52,WALK-.55,.53,STONE)
	_bar(-.35,4.16,MID,5.04,13.37,.54,PORCELAIN)
	_bar(3.72,4.12,MID,4.45,WALK,3.38,LOBBY)
	for sign_z: float in [-1.,1.]:
		_bar(-.22,4.06,MID+sign_z*2.37,.34,9.62,3.80,PORCELAIN)
		_bar(3.60,3.81,MID+sign_z*1.50,.12,WALK-.03,3.30,SATIN)
		_bar(3.51,3.73,MID+sign_z*.17,.074,WALK+.76,1.01,BRONZE)
	_bar(3.57,3.78,MID,3.19,WALK+2.56,.115,SATIN)
	_lamp(_h(2.3,MID-1.25),_h(2.3,MID+1.25),13.26,13.26,.24,.14,DOWNLIGHT)


# The dark face is a folded metal veil, not a window grid. Each slat has
# a return underneath and a pitched lip. The ridges drift across the rows.
func _folded_screen() -> void:
	const LO := 8.84
	const HI := 27.91
	const ROWS := 26
	const FLUTES := 16
	var pitch := (HI-LO)/ROWS
	var pale_a := _v(4.11,LO,.40)
	var pale_b := _v(4.11,HI,.40)
	var pale_c := _v(19.92,HI,.40)
	var pale_d := _v(16.50,LO,.40)
	_quad(pale_a,pale_b,pale_c,pale_d,PORCELAIN)
	_quad(pale_a,pale_d,_v(16.50,LO,-1.15),_v(4.11,LO,-1.15),STONE)
	_quad(pale_d,pale_c,_v(19.92,HI,-1.15),_v(16.50,LO,-1.15),STEEL)
	_bar(4.03,4.30,.42,.28,LO-.05,HI-LO+.05,SATIN)
	_rod(_h(16.50,.46),_h(19.92,.46),LO,HI,.18,SATIN)
	for i in ROWS:
		var y := LO+i*pitch
		var t := (i+.5)/ROWS
		var a := lerpf(16.46,19.88,t)
		var left := _h(a,.02)
		for j in FLUTES:
			var f := (j+1.)/FLUTES
			var x := lerpf(a,104.12,f)
			if j<FLUTES-1:
				x+=sin(j*1.86+t*5.5)*.90
			var depth := -.53 if j%2==0 else .04
			var right := _h(x,depth)
			var finish := Color("576b7c",.652) if j%2 else Color("4e6170",.652)
			var shade := SEAM if j%2 else Color("202e3b")
			_quad(_xyz(left-FRONT*.35,y),_xyz(left,y+pitch*.31),
				_xyz(right,y+pitch*.31),_xyz(right-FRONT*.35,y),shade)
			_quad(_xyz(left,y+pitch*.31),_xyz(left-FRONT*.15,y+pitch*.88),
				_xyz(right-FRONT*.15,y+pitch*.88),_xyz(right,y+pitch*.31),finish)
			left=right
	_bar(3.99,104.31,.15,.88,27.89,.27,PALE)
	_bar(103.88,104.29,-.46,1.49,8.66,19.30,SATIN)


func _roof_letters() -> void:
	# Separate steel frames and original type outlines from the project's
	# own typeface. Empty sky remains visible between the struts.
	for i in 12:
		var x := 4.93+i*4.04
		var top := 34.92 if i<5 else 32.84
		_rod(_h(x,-.26),_h(x,-.26),28.05,top,.115,STEEL)
		_rod(_h(x,-3.68),_h(x,-.26),28.02,top-.27,.115,EDGE)
	for limits: Vector3 in [Vector3(4.70,21.07,34.87),Vector3(21.07,49.52,32.79)]:
		for y: float in [28.55,limits.z]:
			_bar(limits.x,limits.y,-.26,.19,y,.15,STEEL)
	var face := Color("526575",.818)
	_raised_letters(_h(12.74,.18),FRONT,31.72,15.14,6.74,.36,"回 力",face,740,STEEL)
	_raised_letters(_h(35.36,.18),FRONT,30.64,27.46,4.55,.36,"JAI ALAI",face,620,STEEL)


# Continuation of w22988114 on the north side of the block. The first
# joint matches the open edge at station 414.11, lateral +35.39, in the
# terminal builder. The stepped return is w402083742 / w505094035.
func _front_bridge() -> void:
	var a := Vector2(669.25189,-671.41135)
	var b := Vector2(617.26,-751.57)
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	_beam(a,b,9.60,9.60,3.34,.58,ROAD_BASE)
	_beam(a,b,13.10,13.10,3.38,.14,PALE)
	for side: float in [-1.,1.]:
		var p := a+n*(side*1.57)
		var q := b+n*(side*1.57)
		_beam(p+u*.025,q-u*.025,9.67,9.67,.31,.36,PALE)
		_beam(p+u*.025,q-u*.025,12.96,12.96,.30,.23,PALE)
		# Leave the last bay open on the hotel side for the stairs.
		var last := 26 if side<0. else 27
		var end := p.lerp(q,float(last)/27.)
		_beam(p,end,10.19,10.19,.09,.96,Color("748995",.652))
		_rod(p,end,11.23,11.23,.065,SATIN)
		for i in last:
			var f := p.lerp(q,float(i)/27.)
			var g := p.lerp(q,(i+1.)/27.)
			var edge := n*(side*.12)
			_rod(f+edge,g+edge,10.11,13.08,.108,PALE)
			_rod(f+edge,g+edge,13.08,10.11,.108,PALE)
			if i%2==0:
				_rod(g,g,10.03,13.12,.094,PALE)
			if side>0. and i%4==2:
				var cross := f-n*1.57
				_lamp(cross-n*.65,cross+n*.65,12.99,12.99,.22,.13)
	_rod(b-n*1.57,b+n*1.57,11.21,11.21,.084,PALE)
	_beam(b-u*.08-n*1.58,b-u*.08+n*1.58,10.15,10.15,.12,1.03,EDGE)
	for t: float in [.145,.345,.54,.765,.98]:
		var p := a.lerp(b,t)
		_beam(p-u*.55,p+u*.55,1.72,1.72,1.30,7.44,STONE)
		_beam(p-u*.71,p+u*.71,9.11,9.11,2.93,.50,PALE)
		_beam(p-u*.81,p+u*.81,2.70,2.70,1.81,.64,ROAD_BASE)
		# The hotel-end piers carry green trellis sleeves.
		if t>.7:
			_beam(p-u*.64,p+u*.64,3.25,3.25,1.48,5.81,Color("446033"))
	_bar(8.83,12.19,2.50,3.18,9.59,.575,ROAD_BASE)
	_beam(_h(12.10,.94),_h(12.10,4.18),10.14,10.14,.14,1.14,SATIN)
	_bar(8.82,12.14,.96,.14,10.17,1.09,SATIN)
	var start := _h(-6.50,2.21)
	var finish := _h(8.83,2.21)
	_beam(start-AXIS*.03,finish+AXIS*.03,2.40,9.59,2.58,.57,STONE)
	for i in 30:
		var p := start.lerp(finish,float(i)/30.)
		var q := start.lerp(finish,(i+1.)/30.)
		var y := 2.99+i*(WALK-2.99)/30.
		_beam(p,q,y-.055,y-.055,2.55,.29,ROAD_BASE)
	for side: float in [-1.,1.]:
		var p := start+FRONT*(1.25*side)
		var q := finish+FRONT*(1.25*side)
		_rod(p,q,4.10,11.26,.08,SATIN)
		_rod(p,q,3.58,10.74,.056,PALE)
		for i in 7:
			var v := p.lerp(q,float(i)/6.)
			var y := lerpf(2.94,10.15,float(i)/6.)
			_rod(v,v,y,y+1.19,.075,STEEL)


# w585446228. The DSPA completion view shows a low corrugated shed on
# the quay, below the covered walk. Its nominal 15.75 m fallback in the
# city import is not a measured roof height.
func _p(x: float,z: float) -> Vector2:
	return WHARF+LINE*x+STREET*z


func _pv(x: float,y: float,z: float) -> Vector3:
	return _xyz(_p(x,z),y)


func _rail(a: float,b: float,z: float,depth: float,y: float,height: float,paint: Color) -> void:
	_beam(_p(a,z),_p(b,z),y,y,depth,height,paint)


func _plant() -> void:
	const LEN := 95.36
	const EAVE := 9.22
	const RIDGE := 9.94
	var siding := Color("b6c3cd",.652)
	_rail(-1.03,96.32,-7.18,15.42,-1.,3.91,STONE)
	_rail(0.,LEN,-6.955,13.91,2.84,EAVE-2.84,siding)
	# Shallow pitched metal roof with a folded cap, a shadowed gutter
	# and a silver flashing along the deck side.
	for v: Vector3 in [Vector3(-14.16,EAVE+.04,RIDGE),Vector3(-6.95,RIDGE,EAVE+.04)]:
		var end := -6.95 if v.x< -10. else .25
		_quad(_pv(-.21,v.y,v.x),_pv(-.21,v.z,end),
			_pv(LEN+.21,v.z,end),_pv(LEN+.21,v.y,v.x),Color("b1aa9f",.652))
		_quad(_pv(LEN+.04,EAVE-.11,v.x),_pv(LEN+.04,v.y,v.x),_pv(LEN+.04,v.z,end),_pv(LEN+.04,EAVE-.11,end),PALE)
		_quad(_pv(-.04,EAVE-.11,end),_pv(-.04,v.z,end),_pv(-.04,v.y,v.x),_pv(-.04,EAVE-.11,v.x),PALE)
	_rail(-.25,LEN+.25,-6.95,.31,RIDGE-.085,.18,SATIN)
	for z: float in [.17,-14.10]:
		_rail(-.29,LEN+.29,z,.30,EAVE-.19,.28,PALE)
		_rail(-.19,LEN+.19,z,.28,EAVE-.30,.11,STEEL)
	_rail(.02,LEN-.02,.04,.12,2.90,.76,EDGE)
	# Raised seams read obliquely from the car. Keep every other folded
	# panel as a narrow flange instead of tessellating sheet corrugations.
	for i in 57:
		var x := i*LEN/56.
		_quad(_pv(x+.045,3.65,.014),_pv(x+.045,8.94,.014),
			_pv(x-.052,8.94,.092),_pv(x-.052,3.65,.092),PALE if i%4==0 else SATIN)
	for i in 7:
		var x := 1.31+i*15.48
		_rod(_p(x,.17),_p(x,.17),3.06,9.07,.11,PALE)
		_rod(_p(x,.17),_p(x,.42),3.08,2.93,.12,STEEL)
	for x: float in [10.2,31.8,54.6,80.85]:
		_rail(x-2.51,x+2.51,.115,.23,4.99,2.04,PALE)
		_rail(x-2.38,x+2.38,.24,.11,5.11,1.80,SEAM)
		for j in 5:
			_rail(x-2.35,x+2.35,.32,.15,5.26+j*.343,.12,SHUTTER)
	for x: float in [20.22,67.36,89.37]:
		_rail(x-1.50,x+1.50,.075,.25,2.88,3.62,STEEL)
		for side: float in [-1.,1.]:
			var centre := x+side*.70
			_rail(centre-.68,centre+.68,.20,.13,2.91,3.43,Color("8198a2",.652))
			_rail(x+side*.16-.043,x+side*.16+.043,.31,.13,4.05,.62,PALE)
		_rail(x-1.83,x+1.83,.26,.57,6.50,.21,PALE)
		_lamp(_p(x-.54,.36),_p(x+.54,.36),6.38,6.38,.18,.14)
		_rail(x+1.92,x+2.65,.12,.33,3.54,.98,Color("a74d39"))
		_rail(x+2.05,x+2.54,.31,.07,4.17,.15,PALE)
	_ne_end()
	_dock()


func _ne_end() -> void:
	# Exposed north-east gable. Four condenser boxes sit at the foot
	# of the wall. A second unit is stacked above the nearest machine.
	for i in 17:
		var z := -13.82+i*.856
		_quad(_pv(95.40,3.16,z),_pv(95.40,9.16,z),_pv(95.46,9.16,z+.092),_pv(95.46,3.16,z+.092),SATIN)
	for i in 5:
		var z := -2.05-1.19*mini(i,3)
		var y := 3.31 if i<4 else 4.36
		_rail(95.37,96.03,z,1.09,y,.91,Color("dce1e1",.652))
		_rail(96.01,96.09,z,.78,y+.10,.70,STEEL)
		for k in 3:
			_rail(96.07,96.115,z,.81,y+.23+.18*k,.059,EDGE)
	_rail(95.26,96.10,-3.77,4.97,3.14,.17,SATIN)
	_rail(95.28,95.59,-11.88,2.36,2.92,3.71,SMOKE)
	for z: float in [-13.22,-10.50]:
		_rail(95.29,95.86,z,.24,2.90,4.13,PALE)
	_rail(95.25,96.13,-11.86,3.02,6.90,.22,PALE)


func _dock() -> void:
	# Service landing, piles and a bent pipe over the inlet. Keep the
	# access aisle clear in front of the cabinets and return handrails.
	_rail(96.21,101.70,-10.53,6.91,2.46,.39,SEAM)
	for z: float in [-13.84,-7.24]:
		for x: float in [96.46,101.32]:
			_rod(_p(x,z),_p(x,z),-1.4,2.55,.34,PIPE)
			_rod(_p(x,z),_p(x,z),2.78,4.06,.058,STEEL)
		for y: float in [3.46,4.02]:
			_rod(_p(96.36,z),_p(101.53,z),y,y,.061,STEEL)
	for y: float in [3.46,4.02]:
		_rod(_p(101.53,-13.84),_p(101.53,-7.24),y,y,.061,STEEL)
	for z: float in [-11.61,-9.47]:
		_rod(_p(101.53,z),_p(101.53,z),2.78,4.06,.058,STEEL)
	for z: float in [-8.22,-9.44]:
		_rod(_p(95.28,z),_p(98.06,z),6.22,6.22,.33,PIPE)
		_rod(_p(98.06,z),_p(98.59,z),6.22,5.70,.33,PIPE)
		_rod(_p(98.59,z),_p(98.59,z),5.70,.60,.33,PIPE)
		_rod(_p(98.59,z),_p(98.59,z),3.77,3.96,.43,SHUTTER)
		_rod(_p(96.12,z),_p(96.30,z),6.22,6.22,.43,SHUTTER)
	_rail(99.38,100.49,-11.06,1.17,2.80,1.76,Color("8e9ea3",.652))
	_rail(99.32,100.53,-11.06,1.29,4.54,.11,SATIN)
	_rail(99.68,100.28,-12.46,.67,2.82,.87,Color("e1af37"))
