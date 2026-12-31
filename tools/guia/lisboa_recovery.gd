extends "res://tools/guia/street_mesh.gd"
## Static recovery compound inside Lisboa bend. Local +Z is the carrier's
## nose, +X its cab side. A single district surface serves both machines.
const GRADE := 3.57
const TYRE := Color("20232a")
const SOLE := Color("30343b")
const GASKET := Color("171e27")
const PLATE := Color("58616a",.652)
const STEEL := Color("a4aeb2",.652)
const RAM := Color("d6dcdc",.652)
const AMBER := Color("ffaf24",.817)
const WARN := Color("f3b633")
const LENS := Color("254257",.95)
const VIOLET := Color("5851b4")
const OCHRE := Color("ef9c18")

var origin: Vector3
var along: Vector3
var across: Vector3
var unit: float


func build(batch: SurfaceTool) -> void:
	st = batch
	_apron()
	_frame(Vector3(-629.60,GRADE,-305.72),Vector3.LEFT,1.)
	_machine(VIOLET,1.88,19.75,.383)
	_frame(Vector3(-638.20,GRADE,-306.55),Vector3(-1.,0.,-.27),.855)
	_machine(OCHRE,1.50,18.20,.402)
	_frame(Vector3(-612.,GRADE,-305.8),Vector3(-.62,0.,.785),1.)
	_display()


func _frame(at: Vector3, heading: Vector3, scale_factor: float) -> void:
	origin = at
	along = heading.normalized()
	across = Vector3.UP.cross(along)
	unit = scale_factor


func _p(q: Vector3) -> Vector3:
	return origin+(across*q.x+Vector3.UP*q.y+along*q.z)*unit


func _face(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,colour: Color) -> void:
	if (d-a).cross(b-a).dot(n)>0.:
		_quad(_p(a),_p(b),_p(c),_p(d),colour)
	else:
		_quad(_p(a),_p(d),_p(c),_p(b),colour)


func _triangle(a: Vector3,b: Vector3,c: Vector3,n: Vector3,colour: Color) -> void:
	var x := _p(a)
	var y := _p(b)
	var z := _p(c)
	if (c-a).cross(b-a).dot(n)<0.:
		y = _p(c)
		z = _p(b)
	st.set_color(colour)
	st.set_normal((z-x).cross(y-x).normalized())
	st.set_uv(Vector2.ZERO)
	st.add_vertex(x)
	st.add_vertex(y)
	st.add_vertex(z)


func _part(x: float,y: float,z: float,w: float,h: float,d: float,colour: Color) -> void:
	var a := _p(Vector3(x-w*.5,y-h*.5,z))
	var b := _p(Vector3(x+w*.5,y-h*.5,z))
	_beam(Vector2(a.x,a.z),Vector2(b.x,b.z),a.y,b.y,d*unit,h*unit,colour)


func _bar(a: Vector3,b: Vector3,r: float,colour: Color) -> void:
	writer._tube(st,_p(a),_p(b),r*unit,colour)


# Closed, chamfered box section. The two octagons can differ in both
# width and height. The boom slides through wider matching collars.
func _section(a: Vector3,b: Vector3,wa: float,ha: float,wb: float,hb: float,colour: Color) -> void:
	var axis := a.direction_to(b)
	var side := Vector3.RIGHT
	var crown := axis.cross(side)
	var profile := [Vector2(-.35,.5),Vector2(.35,.5),Vector2(.5,.34),
		Vector2(.5,-.34),Vector2(.35,-.5),Vector2(-.35,-.5),Vector2(-.5,-.34),Vector2(-.5,.34)]
	for k in 8:
		var v: Vector2 = profile[k]
		var w: Vector2 = profile[(k+1)%8]
		var e := a+side*(v.x*wa)+crown*(v.y*ha)
		var f := a+side*(w.x*wa)+crown*(w.y*ha)
		var g := b+side*(w.x*wb)+crown*(w.y*hb)
		var h := b+side*(v.x*wb)+crown*(v.y*hb)
		var shade := colour.lightened(.12) if k==1 or k==7 else colour
		_face(e,f,g,h,e+f-a*2.,shade.darkened(.16) if k==4 else shade)
		_triangle(a,e,f,-axis,colour.darkened(.28))
		_triangle(b,g,h,axis,colour.darkened(.14))


func _drum(a: Vector3,b: Vector3,r: float,colour: Color,sides := 10) -> void:
	var axis := a.direction_to(b)
	var u := axis.cross(Vector3.RIGHT if absf(axis.y)>.94 else Vector3.UP).normalized()
	var v := axis.cross(u)
	for i in sides:
		var t := TAU*i/sides
		var end := TAU*(i+1)/sides
		var x := (u*cos(t)+v*sin(t))*r
		var y := (u*cos(end)+v*sin(end))*r
		_face(a+x,a+y,b+y,b+x,x+y,colour)
		_triangle(a,a+x,a+y,-axis,colour)
		_triangle(b,b+x,b+y,axis,colour.lightened(.09))


func _apron() -> void:
	# A surveyed terrain cell here sits over a metre below the race road.
	# Cast one level retaining slab, with a falling access ramp in the east.
	_frame(Vector3.ZERO,Vector3.BACK,1.)
	var outline := PackedVector2Array([
		Vector2(-642.22,-308.80),Vector2(-641.27,-309.07),Vector2(-639.70,-308.63),
		Vector2(-624.85,-308.50),Vector2(-624.85,-303.22),Vector2(-633.75,-303.22),
		Vector2(-638.65,-303.98),Vector2(-642.22,-305.93)])
	var fill := Color("777770")
	var edge := Color("9c9b91")
	var inside := Vector3(-633.4,GRADE,-306.15)
	for j in outline.size():
		var a := _xyz(outline[j],GRADE)
		var b := _xyz(outline[(j+1)%outline.size()],GRADE)
		_triangle(inside,a,b,Vector3.UP,fill)
		if j==3:
			# The ramp and apron share one edge. Backfill to below terrain.
			var c := b+Vector3(5.,-1.26,0.)
			var d := a+Vector3(5.,-1.26,0.)
			_face(a,b,c,d,Vector3.UP,fill)
			_face(a,d,d-Vector3.UP*.27,a-Vector3.UP*1.53,Vector3.FORWARD,edge)
			_face(b,c,c-Vector3.UP*.27,b-Vector3.UP*1.53,Vector3.BACK,edge)
			continue
		var out := ((a+b)*.5-inside).normalized()
		_face(a,b,b-Vector3.UP*1.53,a-Vector3.UP*1.53,out,edge)
		if j>=4:
			_bar(a-Vector3.UP*.13,b-Vector3.UP*.13,.062,PLATE)


func _machine(paint: Color,reach: float,length: float,advance: float) -> void:
	_carrier(paint,reach)
	_cab(paint)
	_arm(paint,length,advance)


func _carrier(paint: Color,reach: float) -> void:
	# Axles, wheel wells, outer stringers and the turntable are separate.
	_part(0.,.88,0.,1.45,.56,7.15,SOLE)
	_part(0.,1.32,0.,1.65,.51,7.47,PLATE)
	_part(0.,1.63,0.,2.68,.16,7.52,STEEL)
	_part(0.,1.738,-.32,2.6,.064,5.75,GASKET)
	_drum(Vector3(0.,1.73,-.73),Vector3(0.,1.99,-.73),1.15,PLATE,16)
	_drum(Vector3(0.,1.95,-.73),Vector3(0.,2.09,-.73),1.07,paint,16)
	for sign_z: float in [-1.,1.]:
		var axle := sign_z*2.14
		_drum(Vector3(-.97,.755,axle),Vector3(.97,.755,axle),.155,SOLE,8)
		for sign_x: float in [-1.,1.]:
			_wheel(sign_x,axle)
			_part(sign_x*1.03,1.541,axle,.59,.048,1.65,SOLE)
			_stabilizer(sign_x,sign_z,reach,paint)
		_bumper(sign_z,paint)
	for s: float in [-1.,1.]:
		_part(1.045*s,1.1,0.,.51,.79,2.46,paint.darkened(.31))
		_part(1.312*s,1.14,-.56,.036,.60,1.14,PLATE)
		_part(1.343*s,1.31,-.56,.047,.056,.31,RAM)
		for step in 3:
			_part((1.38-step*.052)*s,.55+step*.31,.68,.26,.063,1.01,STEEL)
		for t: float in [.19,1.17]:
			_bar(Vector3(s*1.42,.53,t),Vector3(s*1.27,1.53,t),.045,SOLE)
	# Raked ballast, cooling grilles and rear hazard corners.
	_section(Vector3(0.,2.37,-3.48),Vector3(0.,2.37,-1.66),2.26,1.19,2.56,1.29,paint)
	_part(0.,2.30,-3.5,1.49,.68,.062,GASKET)
	for i in 4:
		_part(0.,2.08+i*.14,-3.55,1.37,.049,.045,PLATE)
	for s: float in [-1.,1.]:
		_part(s*.967,2.4,-3.502,.154,.62,.074,STEEL)
		_part(s*1.22,2.28,-2.13,.092,.59,.99,paint.lightened(.13))
		for i in 4:
			_part(s*1.277,2.1+i*.115,-2.13,.035,.052,.81,PLATE)
	_part(-.68,2.07,1.58,1.17,.67,3.64,paint)
	_part(-.68,2.405,1.71,1.12,.074,3.32,STEEL)
	for i in 6:
		_part(-1.276,2.13,.53+i*.24,.033,.33,.14,GASKET)


func _wheel(s: float,axle: float) -> void:
	# A flat at the bottom of the tread sits directly on the apron.
	var centre := Vector3(s,.755,axle)
	var tyre_r := .755/cos(PI/14.)
	var profile := [Vector2(-.29,.38),Vector2(-.29,.66),Vector2(-.21,tyre_r),
		Vector2(.21,tyre_r),Vector2(.296,.662),Vector2(.306,.412),
		Vector2(.32,.39),Vector2(.27,.308),Vector2(.31,.20)]
	var finishes := [TYRE,SOLE,TYRE,SOLE,TYRE,RAM,STEEL,PLATE]
	var out := Vector3.RIGHT*s
	for k in 14:
		var a := (2*k-1)*PI/14.
		var b := (2*k+1)*PI/14.
		var u := Vector3(0.,-cos(a),sin(a))
		var v := Vector3(0.,-cos(b),sin(b))
		for j in finishes.size():
			var f: Vector2 = profile[j]
			var g: Vector2 = profile[j+1]
			var n := out*(f.y-g.y)+(u+v)*.5*(g.x-f.x)
			var colour: Color = finishes[j]
			if j==2 and k%2==0:
				colour = colour.lightened(.038)
			_face(centre+out*f.x+u*f.y,centre+out*f.x+v*f.y,
				centre+out*g.x+v*g.y,centre+out*g.x+u*g.y,n,colour)
		var plate := centre-out*.29
		_triangle(plate,plate+u*.38,plate+v*.38,-out,PLATE)
		var hub := centre+out*.31
		_triangle(hub,hub+u*.20,hub+v*.20,out,STEEL)
	_drum(centre+out*.305,centre+out*.367,.135,PLATE,8)


func _stabilizer(s: float,t: float,reach: float,paint: Color) -> void:
	var x := s*reach
	var z := t*3.3
	_part(s*.70,1.11,z,1.39,.47,.48,SOLE)
	_part(s*(reach+1.16)*.5,1.13,z,reach-1.,.328,.336,STEEL)
	_part(x,.06,z,.52,.12,.54,SOLE)
	_drum(Vector3(x,.109,z),Vector3(x,.21,z),.216,PLATE,8)
	_drum(Vector3(x,.19,z),Vector3(x,.875,z),.091,RAM,8)
	_part(x,1.056,z,.305,.852,.345,paint)
	_part(x,.683,z,.328,.116,.359,GASKET)
	_part(x,1.482,z,.336,.088,.372,WARN)
	_part(x,1.146,z+.178*t,.26,.101,.018,GASKET)


func _bumper(s: float,paint: Color) -> void:
	_part(0.,1.101,s*3.696,2.62,.58,.33,GASKET)
	_part(0.,1.474,s*3.642,2.64,.169,.346,paint)
	_part(0.,.828,s*3.777,2.55,.123,.214,PLATE)
	for i in 6:
		var x := -.975+i*.294
		_face(Vector3(x,.933,s*3.87),Vector3(x+.155,.933,s*3.87),
			Vector3(x+.372,1.337,s*3.87),Vector3(x+.217,1.337,s*3.87),Vector3.BACK*s,WARN)
	for x: float in [-1.125,1.125]:
		_part(x,1.19,s*3.87,.232,.198,.071,LIGHT if s>0 else Color("c44630",.817))
		_part(x,.96,s*3.87,.225,.084,.078,AMBER)


func _cab(paint: Color) -> void:
	# One high side cab, not a road truck's full-width second cab.
	# Convex raked glass shell with inset posts and a white waist rail.
	_part(.732,1.986,1.174,1.199,.515,3.075,paint)
	_part(.733,2.219,1.177,1.236,.087,3.14,RAM)
	_part(.73,2.31,1.144,1.168,.11,2.995,paint.darkened(.23))
	var lo := 2.352
	var hi := 3.541
	var rear := -.296
	var front := 2.63
	var peak := 2.184
	var left := .173
	var right := 1.305
	for x: float in [left,right]:
		var wall := Vector3.RIGHT*(1. if x>.7 else -1.)
		var a := Vector3(x,lo,rear)
		var b := Vector3(x,lo,front)
		var c := Vector3(x,hi,peak)
		var d := Vector3(x,hi,rear)
		_face(a,b,c,d,wall,LENS)
		_bar(a,d,.076,paint)
		_bar(a,b,.059,GASKET)
		_bar(b,c,.086,paint)
		_bar(c,d,.079,GASKET)
		_bar(Vector3(x,lo,.44),Vector3(x,hi,.44),.066,paint)
		_bar(Vector3(x,lo,1.69),Vector3(x,hi,1.62),.038,GASKET)
		_bar(Vector3(x,lo+.09,front-.028),Vector3(x,hi-.02,peak+.017),.042,STEEL)
	_face(Vector3(left,lo,front),Vector3(right,lo,front),Vector3(right,hi,peak),
		Vector3(left,hi,peak),Vector3.BACK,Color("305369",.95))
	_face(Vector3(left,lo,rear),Vector3(right,lo,rear),Vector3(right,hi,rear),
		Vector3(left,hi,rear),Vector3.FORWARD,Color("203241",.95))
	_part(.731,3.592,.978,1.276,.128,2.71,paint)
	_part(.734,3.65,1.,1.207,.037,2.54,PLATE)
	_part(.732,3.518,2.237,1.273,.081,.24,GASKET)
	_part(1.35,2.056,.712,.05,.064,.296,STEEL)
	_bar(Vector3(.32,2.397,2.643),Vector3(1.084,2.548,2.589),.026,GASKET)
	_bar(Vector3(1.293,3.288,2.29),Vector3(1.548,3.271,2.458),.036,GASKET)
	_part(1.541,3.134,2.456,.164,.31,.109,SOLE)
	_part(1.541,3.137,2.516,.138,.262,.025,STEEL)
	_part(.726,3.709,.034,.292,.094,.252,GASKET)
	_drum(Vector3(.726,3.748,.034),Vector3(.726,3.901,.034),.091,AMBER,8)


func _arm(paint: Color,length: float,advance: float) -> void:
	var root := Vector3(-.37,3.025,-1.37)
	var slope := Vector3(0.,sqrt(1.-advance*advance),advance)
	var front := Vector3(0.,-slope.z,slope.y)
	var head := root+slope*length
	var gunmetal := Color("41464e",.652)
	# Two cheeks straddle the load pin. Their long lower edges are seated
	# on the slew ring. The cable reel projects above the counterweight.
	for s: float in [-1.,1.]:
		var x := root.x+s*.573
		_section(Vector3(x,2.16,-.418),Vector3(x,2.963,-1.438),.169,.377,.179,.641,paint)
		_part(x,2.52,-1.401,.171,1.05,.568,paint)
		_part(x,2.198,-.946,.177,.225,1.276,paint)
		_drum(Vector3(x,root.y,root.z),Vector3(x+.135*s,root.y,root.z),.228,STEEL)
		_drum(Vector3(x+.13*s,root.y,root.z),Vector3(x+.17*s,root.y,root.z),.124,PLATE,8)
	_drum(Vector3(-.932,3.137,-2.721),Vector3(.145,3.137,-2.721),.301,SOLE,12)
	for x: float in [-.95,.129]:
		_drum(Vector3(x-.04,3.137,-2.721),Vector3(x+.04,3.137,-2.721),.37,paint)
	# Nested rectangular telescoping sections. Only exposed runs are built.
	var run_start := root-slope*.34
	var lengths := [.0,.366,.623,.833,1.]
	for i in 4:
		var end := root+slope*(length*float(lengths[i+1]))
		var w := .914-.145*i
		var h := 1.074-.168*i
		var tint := paint if i==0 else gunmetal.lightened(.037*(i-1))
		_section(run_start,end,w,h,w-.062,h-.062,tint)
		_section(end-slope*.257,end+slope*.033,w+.043,h+.042,w+.03,h+.028,paint if i<2 else PLATE)
		_section(end+slope*.032,end+slope*.119,w+.031,h+.029,w+.013,h+.012,STEEL)
		if i==0:
			# Transverse ribs are actual cross-section bands on the outer boom.
			for j in 4:
				var mark := end-slope*(.72+j*.482)
				_section(mark,mark+slope*.083,.927,1.084,.927,1.084,paint.darkened(.24))
		run_start = end+slope*.101
	var pin := root+slope*5.06+front*.436
	var toe := Vector3(-.37,2.423,1.43)
	var sleeve := toe.lerp(pin,.64)
	_drum(toe,sleeve,.198,paint)
	_drum(sleeve,sleeve.lerp(pin,.10),.213,PLATE)
	_drum(sleeve,pin,.118,RAM)
	_drum(pin-Vector3.RIGHT*.375,pin+Vector3.RIGHT*.375,.183,STEEL)
	# Return line along the back, then the two vertical falls to a free hook.
	var tip := head+front*.295+slope*.157
	var roller := root+slope*6.87-front*.684
	_bar(Vector3(-.37,3.37,-2.92),roller,.035,GASKET)
	_bar(roller,head-front*.355,.033,GASKET)
	_bar(head-front*.355,tip+slope*.217,.033,GASKET)
	_bar(tip+slope*.217,tip+Vector3.BACK*.228,.04,GASKET)
	_drum(roller-Vector3.RIGHT*.109,roller+Vector3.RIGHT*.109,.111,STEEL,8)
	_bar(roller,roller+front*.359,.083,paint)
	_drum(tip-Vector3.RIGHT*.303,tip+Vector3.RIGHT*.303,.262,paint,12)
	for s: float in [-1.,1.]:
		var offset := Vector3.RIGHT*(s*.276)
		_bar(head+offset-slope*.257,tip+offset,.127,paint)
		_drum(tip+offset,tip+offset*1.233,.112,STEEL,8)
	_hook(tip+Vector3.BACK*.221,length*.226)


func _hook(lead: Vector3,drop: float) -> void:
	var block := lead-Vector3.UP*drop
	for s: float in [-1.,1.]:
		var lug := Vector3.RIGHT*(s*.124)
		_bar(lead+lug,block+lug,.024,GASKET)
		_drum(block+lug,block+lug*1.57,.215,WARN)
	_drum(block-Vector3.RIGHT*.13,block+Vector3.RIGHT*.13,.201,SOLE)
	_bar(block-Vector3.UP*.118,block-Vector3.UP*.449,.108,PLATE)
	var eye := block-Vector3.UP*.434+Vector3.BACK*.178
	for k in 7:
		var a := (k*.94-2.5)*PI/5.
		var b := ((k+1)*.94-2.5)*PI/5.
		var u := Vector3(0.,-cos(a),sin(a))
		var v := Vector3(0.,-cos(b),sin(b))
		_bar(eye+u*.178,eye+v*.178,.064 if k<6 else .043,SOLE)


# Free-standing screen to the east of the doorway. The image faces the
# opposite stand. A driver approaching from the east sees its ribbed back.
func _display() -> void:
	for s: float in [-1.,1.]:
		var x := 2.42*s
		_part(x,-.795,0.,.86,1.47,1.74,Color("938f86"))
		_part(x,-.022,0.,.78,.079,1.54,PLATE)
		for t: float in [-1.,1.]:
			_bar(Vector3(x,0.,.695*t),Vector3(x,2.24,.19*t),.083,PLATE)
			for h: float in [-.169,.169]:
				_bar(Vector3(x+h,0.,t*.177),Vector3(x+h,6.28,.177*t),.053,STEEL)
			for j in 6:
				var a := Vector3(x-.169,1.035*j,.177*t)
				var b := Vector3(x+.169,1.035*j,.177*t)
				_bar(a,b,.041,STEEL)
				_bar(a if j%2 else b,(b if j%2 else a)+Vector3.UP*1.035,.039,STEEL)
				_bar(Vector3(x+s*.169,1.035*j,t*.177),Vector3(x+s*.169,1.035*j+.518,0.),.033,STEEL)
		_part(x,6.227,0.,.394,.096,.415,STEEL)
	for y: float in [2.907,6.127]:
		for t: float in [-1.,1.]:
			_bar(Vector3(-2.44,y,t*.15),Vector3(2.44,y,t*.15),.078,STEEL)
			_bar(Vector3(-2.44,y+.19*t,.0),Vector3(2.44,y+.19*t,.0),.059,PLATE)
		for k in 12:
			var a := Vector3(-2.42+k*.405,y+.185*(1. if k%2 else -1.),0.)
			var b := Vector3(a.x+.405,y*2.-a.y,0.)
			_bar(a,b,.039,STEEL)
	_part(0.,4.514,0.,4.58,2.78,.276,GASKET)
	for k in 6:
		_part(-1.95+k*.778,4.50,-.162,.059,2.61,.084,PLATE)
	for y: float in [3.43,5.45]:
		_part(0.,y,-.205,4.55,.093,.065,PLATE)
	_bar(Vector3(-1.04,3.44,-.225),Vector3(-1.57,2.999,-.15),.04,GASKET)
	_bar(Vector3(-1.57,2.999,-.15),Vector3(-2.34,3.17,-.18),.04,GASKET)
	# Abstract race feed. All planes are original flat-colour geometry.
	_tile(-2.173,3.22,2.173,5.796,.152,Color("304b64"))
	_tile(-2.173,4.316,2.173,5.531,.159,Color("7195a5"))
	_tile(-2.173,4.238,2.173,4.554,.17,Color("4c6c67"))
	_tile(-2.173,4.135,2.173,4.238,.18,Color("c8c1ab"))
	var up := Vector3.BACK
	_face(Vector3(-1.7,3.22,.19),Vector3(1.86,3.22,.19),Vector3(.91,4.35,.19),Vector3(.4,4.35,.19),up,Color("717782"))
	_face(Vector3(-1.72,3.22,.2),Vector3(-1.58,3.22,.2),Vector3(.485,4.35,.2),Vector3(.4,4.35,.2),up,Color("d4d6ce"))
	_face(Vector3(1.72,3.22,.2),Vector3(1.86,3.22,.2),Vector3(.91,4.35,.2),Vector3(.86,4.35,.2),up,Color("a8bbc3"))
	for i in 2:
		var x := .57 if i==0 else .076
		var y := 4.05 if i==0 else 3.541
		var w := .175 if i==0 else .382
		_tile(x-w,y,x+w,y+w*.44,.213,GASKET)
		_tile(x-w*.76,y+.03,x+w*.76,y+w*.72,.221,Color("e57343") if i else Color("e5dcb6"))
		_tile(x-w*.51,y+w*.53,x+w*.51,y+w*.79,.233,Color("263844"))
	_tile(-2.09,4.475,-1.355,5.451,.185,Color("18273b"))
	for i in 5:
		var y := 5.272-.174*i
		_tile(-2.024,y,-1.929,y+.098,.198,Color("f4b264") if i<2 else Color("71b5c8"))
		_tile(-1.878,y,-1.47-.057*(i%3),y+.054,.203,Color("bbccd2"))


func _tile(x: float,y: float,w: float,h: float,z: float,paint: Color) -> void:
	_face(Vector3(x,y,z),Vector3(w,y,z),Vector3(w,h,z),Vector3(x,h,z),Vector3.BACK,paint)
