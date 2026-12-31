extends "res://tools/guia/street_mesh.gd"
## Temporary grandstand above Jardim das Artes. The people in
## GuiaScenery._lisboa sit on these exact rows, including the aisles.
const STEEL := Color("9c9d99",.652)
const BACK := Color("c28a38")
const FABRIC := Color("dea132",.98)
const SCREEN := Color("d9982a")
const FLOOR := Color("666462")
const TREAD := Color("83827b")
const SEAT := Color("49693c")
const FRONT := -287.
const PITCH := .75
const RISE := .477
# Opaque canvas uses the regular district shading. Only the overhead
# membrane has the transmitted-light tag. The webs are duller than
# the upright chords so the two sides do not flash in unison.
const CANVAS := Color("ffc545")
const SAFFRON := Color("f3ae2b")
const EDGE_TAPE := Color("c6882b")
const INK := Color("222937")
const WEB := Color("7b796e")
const CHORD := Color("b2afa2",.652)
const TIE := Color("514d43")
const PASSAGE := 3.22
const SILL := -287.055
const MAST := -287.55


func build_front(batch: SurfaceTool) -> void:
	st=batch
	for j in 12:
		_skirt(-643.+7.*j,j)
	_passage()


func build_tier(batch: SurfaceTool) -> void:
	st=batch
	for j in 12:
		var x := -643.+7.*j
		_rake(x,j%3==0)
		_bay(x,j)
		_canopy(x)
		_upright(x+.082)
		_ties(x)
		# The central tie at Z -281.79 carries one recessed fitting per
		# bay. Its luminous underside also lights the baked treads.
		var centre := Vector2(x+3.5,-281.79)
		var d := Vector2(.92,0.)
		_beam(centre-d,centre+d,13.167,13.167,.34,.161,WEB)
		d.x=.826
		_lamp(centre-d,centre+d,13.128,13.128,.218,.039,DOWNLIGHT)
	# The end chord and the middle stair use a short eccentric seat.
	for j: int in [1,2,4,6,8,11,12]:
		var joint := -643.+7.*j
		var cross_x := joint+(-.08 if j==12 else .08)
		_mast(joint-.31 if j==6 or j==12 else cross_x,cross_x)
	_upright(-559.082)
	# The outer truss completes the east end. The public walkway remains
	# open behind the temporary skirt and beneath the yellow back panels.
	_cross_web(-559.08)
	for x: float in [-642.92,-559.08]:
		for h: float in [.0,.71]:
			_steel(Vector3(x,5.25+h,FRONT),Vector3(x,10.50+h,FRONT+8.99),.038)
		for j in 7:
			var foot := Vector3(x,5.1+.88*j,FRONT+1.495*j)
			_steel(foot,foot+Vector3.UP*.91,.04)


func _steel(a: Vector3,b: Vector3,radius: float) -> void:
	writer._tube(st,a,b,radius,STEEL)


func _rake(x: float,aisle: bool) -> void:
	for i in 12:
		var z := FRONT+i*PITCH
		var y := 4.9+RISE*i
		# Continuous treads with a shallow riser, no floor-to-ground wall.
		_beam(Vector2(x,z+.375),Vector2(x+7.,z+.375),y-.14,y-.14,.75,.14,TREAD)
		if i>0:
			_beam(Vector2(x,z+.039),Vector2(x+7.,z+.039),y-RISE,y-RISE,.078,RISE-.14,FLOOR)
		_beam(Vector2(x+(1.35 if aisle else .04),z+.195),Vector2(x+6.96,z+.195),y,y,.39,.29,SEAT)
		if aisle and i<11:
			_beam(Vector2(x+.04,z+.547),Vector2(x+1.31,z+.547),y,y,.323,RISE*.5,Color("a89c82"))
			_beam(Vector2(x+.04,z+.405),Vector2(x+1.31,z+.405),y+RISE*.5,y+RISE*.5,.055,.017,Color("e4bb58"))


func _bay(x: float,j: int) -> void:
	for dx: float in [.1,3.5,6.9]:
		var q := x+dx
		_beam(Vector2(q,FRONT+.02),Vector2(q,FRONT+8.99),4.32,10.01,.166,.34,FLOOR)
		for k in 4:
			var z := FRONT+.18+2.85*k
			_box(Vector2(q,z),.158,.158,2.18,4.57+1.791*k,STEEL)
		_steel(Vector3(q,3.17,FRONT+.19),Vector3(q,9.82,FRONT+8.72),.084)
	for end: float in [0.,7.]:
		_steel(Vector3(x+end,3.04,FRONT+8.72),Vector3(x+7.-end,8.26,FRONT+8.72),.082)
	# Sunlit rear screens hang on the top pair of rails. Leave a view
	# through to the cross braces and the shade under the seating.
	var top := 11.89
	var paint := BACK if j in [2,5,9] else SCREEN
	_beam(Vector2(x+.04,-277.91),Vector2(x+6.96,-277.91),7.04,7.04,.106,top-7.04,paint)
	for h: float in [7.,top]:
		_beam(Vector2(x,-277.87),Vector2(x+7.,-277.87),h,h,.16,.068,STEEL)
	for h: float in [4.94,5.68]:
		_steel(Vector3(x,h,-287.12),Vector3(x+7.,h,-287.12),.039)
	for k in 5:
		var post := Vector3(x+k*1.4,4.89,-287.12)
		_steel(post,post+Vector3.UP*.79,.039)


# The four front openings line up with the two missing columns of
# spectators in every third bay. No graphic is layered on top of
# another face. Follow the shallow fold across each band of fabric.
func _skirt(x: float,j: int) -> void:
	var a := x+(1.35 if j%3==0 else .055)
	var b := x+6.945
	var base := CANVAS if j%3!=1 else SAFFRON
	var foot := [0.,.075,.294,.362,.462,.52,.61,1.]
	var head := [0.,.411,.585,.653,.736,.791,.843,1.]
	var paints := [base,INK,base,INK,base,EDGE_TAPE,base]
	if j%3==1:
		# Leave a wider unprinted field between groups of racing stripes.
		foot=[0.,.29,.402,.464,.623,.677,.746,1.]
		head=[0.,.563,.652,.703,.816,.861,.907,1.]
		paints=[base,EDGE_TAPE,base,INK,base,INK,base]
	var y := [3.315,3.92,4.43,4.845]
	var depth := [SILL,SILL-.052,SILL-.028,SILL]
	for row in 3:
		var t0 := inverse_lerp(3.315,4.845,y[row])
		var t1 := inverse_lerp(3.315,4.845,y[row+1])
		for k in paints.size():
			var lo := lerpf(a,b,lerpf(foot[k],head[k],t0))
			var hi := lerpf(a,b,lerpf(foot[k+1],head[k+1],t0))
			var left := lerpf(a,b,lerpf(foot[k],head[k],t1))
			var right := lerpf(a,b,lerpf(foot[k+1],head[k+1],t1))
			_quad(Vector3(lo,y[row],depth[row]),Vector3(hi,y[row],depth[row]),
					Vector3(right,y[row+1],depth[row+1]),Vector3(left,y[row+1],depth[row+1]),paints[k])
	_beam(Vector2(a,SILL),Vector2(b,SILL),3.25,3.25,.085,.065,EDGE_TAPE)
	_beam(Vector2(a,SILL),Vector2(b,SILL),4.845,4.845,.092,.06,Color("ffcf62"))
	for edge: float in [a+.05,b-.05]:
		_steel(Vector3(edge,PASSAGE,-287.033),Vector3(edge,4.87,-287.033),.021)


# The race fence follows the curve. Form a continuous service walkway
# outside it. Four western treads descend to grade at about 2.42 m.
# The east end meets the existing 3.34 m subway landing along its
# west face. Do not put a second end wall or steps through the slab.
func _passage() -> void:
	var span := Vector3.BACK*1.59
	var edge := Vector3.BACK*.14
	var last := Vector3(-644.36,2.12,-288.61)
	for k in range(-4,2):
		var x := -643.+(k+1)*.34 if k<0 else (-559. if k==0 else -558.485)
		var h := PASSAGE-.163*absi(k) if k<=0 else 3.34
		var p := Vector3(last.x,h,last.z)
		var q := Vector3(x,h,last.z)
		var a := Vector3(p.x,2.12,p.z)
		var b := Vector3(q.x,2.12,q.z)
		_quad(last,p,p+span,last+span,FLOOR)
		_quad(p,q,q+edge,p+edge,Color("c3bba1"))
		_quad(p+edge,q+edge,q+span,p+span,Color("787973"))
		_quad(a,b,q,p,TREAD)
		_quad(b+span,a+span,p+span,q+span,TREAD)
		last=q


# A triangular aluminium lattice, attached to the lower front chord.
# Keep the four aisle mouths clear and the 50 m board's approach open.
# Its panel is at x -583 and its back corner reaches z -287.15.
func _mast(x: float,cross_x: float) -> void:
	var p := Vector2(x,MAST)
	var feet := [p+Vector2(-.202,.10),p+Vector2(.202,.10),p-Vector2(0.,.10)]
	var bottom := 3.47
	var top := 13.24
	_box(p,.54,.51,PASSAGE,bottom,Color("787875"))
	_box(p,.515,.49,top,13.39,WEB)
	for side in 3:
		var a: Vector2 = feet[side]
		var b: Vector2 = feet[(side+1)%3]
		writer._tube(st,_xyz(a,bottom),_xyz(a,top),.052,CHORD)
		for k in 13:
			var u := a if k%2==0 else b
			var v := b if k%2==0 else a
			var y0 := lerpf(bottom,top,k/13.)
			var y1 := lerpf(bottom,top,(k+1)/13.)
			writer._tube(st,_xyz(u,y0),_xyz(v,y1),.031,WEB)
		for y: float in [bottom+.095,8.73,top-.095]:
			writer._tube(st,_xyz(a,y),_xyz(b,y),.036,CHORD)
	# Tie the mast to the transverse truss above the crowd, plus two
	# short stays to the front roof rail. Do not run a stay over the road.
	writer._tube(st,_xyz(feet[0],9.54),Vector3(cross_x,13.36,-281.79),.044,TIE)
	for way: float in [-1.,1.]:
		var end := x+way*3.29
		if end < -643. or end > -559.:
			continue
		writer._tube(st,_xyz(feet[2],10.62),Vector3(end,13.38,-287.58),.038,WEB)


# The two diagonal sets lie on different chords of each transverse
# truss. Keep the original membrane, seating and rear walkway
# independent of this lower bracing.
func _ties(x: float) -> void:
	var a := x+.08
	var b := x+(6.92 if x==-566. else 7.08)
	for half in 2:
		var front := -287.58+5.79*half
		var back := front+5.79
		writer._tube(st,Vector3(a,13.36,front),Vector3(b,13.36,back),.034,TIE)
		writer._tube(st,Vector3(a,13.936,back),Vector3(b,13.936,front),.037,WEB)
	writer._tube(st,Vector3(a,13.36,-281.79),Vector3(b,13.36,-281.79),.054,WEB)


func _upright(x: float) -> void:
	# Paired, splayed roof struts visible through both end openings.
	var foot := Vector3(x,3.,-277.56)
	_box(Vector2(x,-277.56),.36,.46,2.16,3.24,FLOOR)
	_steel(foot,Vector3(x,14.15,-277.52),.114)
	_steel(foot,Vector3(x,14.15,-275.96),.099)
	_steel(foot,Vector3(x,14.15,-278.73),.098)
	for i in 8:
		var p := foot+Vector3(0.,1.37*i,.193*i if i%2 else 0.)
		var q := foot+Vector3(0.,1.37*(i+1),.193*(i+1) if (i+1)%2 else 0.)
		_steel(p,q,.046)


func _canopy(x: float) -> void:
	_beam(Vector2(x,-281.81),Vector2(x+7.,-281.81),14.11,14.11,11.98,.15,FABRIC)
	# Deeper folded cloth edge around all four sides of the flat roof.
	for z: float in [-287.84,-275.78]:
		_beam(Vector2(x,z),Vector2(x+7.,z),13.64,13.64,.105,.62,FABRIC)
	if x==-643. or x==-566.:
		var side := x-.054 if x==-643. else x+7.054
		_beam(Vector2(side,-287.9),Vector2(side,-275.72),13.64,13.64,.108,.626,FABRIC)
	_cross_web(x+.08)
	for h: float in [13.96,13.38]:
		_steel(Vector3(x,h,-287.58),Vector3(x+7.,h,-287.58),.063)
	for k in 10:
		_steel(Vector3(x+k*.7,13.96-.58*(k%2),-287.58),
				Vector3(x+(k+1)*.7,13.96-.58*((k+1)%2),-287.58),.046)
	for k in 6:
		_steel(Vector3(x,14.03,-286.61+k*2.),Vector3(x+7.,14.03,-286.61+k*2.),.052)


func _cross_web(x: float) -> void:
	for h: float in [14.,13.36]:
		_steel(Vector3(x,h,-287.58),Vector3(x,h,-276.),.075)
	for k in 12:
		_steel(Vector3(x,14.-.64*(k%2),-287.58+k*.965),
				Vector3(x,14.-.64*((k+1)%2),-287.58+(k+1)*.965),.053)
