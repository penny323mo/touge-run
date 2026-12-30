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


func build(batch: SurfaceTool) -> void:
	st=batch
	for j in 12:
		var x := -643.+7.*j
		_rake(x,j%3==0)
		_bay(x,j)
		_canopy(x)
		_upright(x+.082)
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
	# A continuous dark plinth backs only the front rail.
	_beam(Vector2(x,-286.97),Vector2(x+7.,-286.97),2.2,2.2,.086,2.56,Color("2c3739"))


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
