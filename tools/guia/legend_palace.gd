extends "res://tools/guia/street_mesh.gd"
## Legend Palace, way 404191639. Local plan coordinates are distance down
## the Outer Harbour straight and leftward offset from its centreline.
## Three different setbacks matter from the car: the porte-cochere over
## the drive, the low seaward hall and the much more distant guest wings.
const AT_380 := Vector2(717.09798,-660.155412)
const ALONG := Vector2(-.84040748,.54195504)
const LEFT := Vector2(.54195504,.84040748)
const STREET := 3.08
const ENTRY := 5.12
const CREAM := Color("f1d9b0",.794)
const PEARL := Color("f6e8cf",.632)
const SAND := Color("cfa779",.632)
const COFFER := Color("a68462",.692)
const PLINTH := Color("bca68a",.794)
const COURT := Color("c1b6a8",.612)
const ROSE := Color("b58d79",.612)
const LATTICE := Color("d3a45a",.895)
const BRASS := Color("ca9444",.652)
const COVE := Color("ffd77d",.592)
const CHAMPAGNE := Color("ffe7b1",.592)
const LEAD := Color("333847",.652)
const SEAM := Color("514441",.652)
const RECESS := Color("53473d")
const SHUTTER := Color("302d2e")
const BLACK_RAIL := Color("282728",.652)
const PORTAL := Color("302b2c",.672)
const VERGE := Color("315338")
const CAST := Color("293737",.652)
const DRIVE := Color("999b9b",.794)
const WALK := Color("c7bfb2",.794)
const MARK := Color("ebe3ce")


func build(cells: Dictionary) -> void:
	_begin(cells,0)
	_residence()
	_begin(cells,1)
	_hall()
	_loggia()
	_arrival()
	_begin(cells,2)
	_forecourt()


func _begin(cells: Dictionary,k: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(115,k)]=st


func _map(p: Vector2) -> Vector2:
	return AT_380+ALONG*(p.x-380.)+LEFT*p.y


func _v(p: Vector2,y: float) -> Vector3:
	return _xyz(_map(p),y)


func _out(a: Vector2,b: Vector2) -> Vector2:
	var u := a.direction_to(b)
	return Vector2(u.y,-u.x)


func _wall(a: Vector2,b: Vector2,lo: float,hi: float,ink: Color) -> void:
	_quad(_v(a,lo),_v(a,hi),_v(b,hi),_v(b,lo),ink)


func _lip(a: Vector2,b: Vector2,lo: float,hi: float,depth: float,ink: Color) -> void:
	_rib(_map(b),_map(a),lo,hi,depth,ink)


func _bar(a: Vector2,b: Vector2,y: float,width: float,height: float,ink: Color) -> void:
	_beam(_map(a),_map(b),y,y,width,height,ink)


func _stem(a: Vector2,b: Vector2,lo: float,hi: float,r: float,ink: Color) -> void:
	writer._tube(st,_v(a,lo),_v(b,hi),r,ink)


func _cap(plan: PackedVector2Array,y: float,ink: Color,up := true) -> void:
	var ix := Geometry2D.triangulate_polygon(plan)
	if ix.is_empty():
		push_error("Legend Palace courtyard or cornice could not be triangulated")
		writer.failed=true
		return
	st.set_normal(Vector3.UP if up else Vector3.DOWN)
	st.set_color(ink)
	st.set_uv(Vector2.ZERO)
	for j in range(0,ix.size(),3):
		var a := _v(plan[ix[j]],y)
		var b := _v(plan[ix[j+1]],y)
		var c := _v(plan[ix[j+2]],y)
		var swap := ((c-a).cross(b-a).y>0.)!=up
		st.add_vertex(a)
		st.add_vertex(c if swap else b)
		st.add_vertex(b if swap else c)


func _mass(plan: PackedVector2Array,lo: float,hi: float,ink: Color,roof: Color) -> void:
	for j in plan.size():
		_wall(plan[j-1],plan[j],lo,hi,ink)
	_cap(plan,hi,roof)


# A repeated radial section for the shafts and gallery drums. Heights
# are absolute, so that collars and capitals join their supporting slabs.
func _turn(c: Vector2,section: Array,inks: Array,sides: int,cap := true) -> void:
	var ring := PackedVector2Array()
	for j in sides:
		var a := Vector2.from_angle(TAU*j/sides)
		var b := Vector2.from_angle(TAU*(j+1)/sides)
		for k in range(1,section.size()):
			var p: Vector2=section[k-1]
			var q: Vector2=section[k]
			_quad(_v(c+a*p.x,p.y),_v(c+a*q.x,q.y),_v(c+b*q.x,q.y),_v(c+b*p.x,p.y),inks[k-1])
		ring.append(c+a*section[-1].x)
	if cap:
		_cap(ring,section[-1].y,inks[-1])


# Openwork crowns of the guest suites. Each pair of curved straps springs
# from one shoe on the parapet and rejoins at a copper finial.
func _crown(c: Vector2,y: float,r: float,high: float) -> void:
	_turn(c,[Vector2(r,y-.08),Vector2(r,y+.74),Vector2(r+.14,y+1.02)],
			[BRASS,COVE],12)
	for i in 8:
		var u := Vector2.from_angle(i*TAU/8.)
		var n := Vector2(u.y,-u.x)
		var a := _v(c+u*(r-.13),y+1.)
		for k in 5:
			var t := (k+1)*.30
			var b := _v(c+u*((r-.13)*cos(t)),y+1.+high*sin(t))
			var d := _v(n*.14,0.)-_v(Vector2.ZERO,0.)
			var e := _v(u*.11,0.)-_v(Vector2.ZERO,0.)
			_quad(a-d,b-d,b+d,a+d,COVE if i%2 else BRASS)
			_quad(a+e,b+e,b-e,a-e,SEAM)
			a=b
		var p := c+u*(r-.14)
		var q := c+Vector2.from_angle((i+.5)*TAU/8.)*r*.824
		var next := c+Vector2.from_angle((i+1)*TAU/8.)*(r-.14)
		_quad(_v(p,y+1.),_v(p,y+1.37),_v(q,y+high*.50+1.31),_v(q,y+high*.50+.95),BRASS)
		_quad(_v(q,y+high*.50+.95),_v(q,y+high*.50+1.31),_v(next,y+1.37),_v(next,y+1.),BRASS)
	_finial(c,y+high+.91,r*.126)


func _finial(c: Vector2,y: float,r: float) -> void:
	_turn(c,[Vector2(r,y-.18),Vector2(r*.61,y+.36),Vector2(r*.34,y+.67),
			Vector2(r*.66,y+1.26),Vector2(.06,y+2.16)],[BRASS,COVE,BRASS,BRONZE],6)


# The two solid roofs have standing seams and eight raised gilt ribs.
# Sharing the ring vertices leaves the silhouette round even edge-on.
func _dome(c: Vector2,y: float,r: float,h: float) -> void:
	_turn(c,[Vector2(r+.16,y-.54),Vector2(r+.16,y-.23),Vector2(r,y)],
		[BRASS,COVE],24,false)
	for i in 8:
		for j in 4:
			var t := i*TAU/8.-.036
			var angles := PackedFloat32Array([t,t+.072,t+.31,t+.548,t+TAU/8.])
			var a := Vector2.from_angle(angles[j])
			var b := Vector2.from_angle(angles[j+1])
			var ra := r+(.115 if j<2 else 0.)
			var rb := r+(.115 if j==0 or j==3 else 0.)
			var col := CHAMPAGNE if j==0 else LEAD
			for k in 6:
				var f := k*.25
				var g := (k+1)*.25
				_quad(_v(c+a*(ra*cos(f)),y+h*sin(f)),_v(c+a*(ra*cos(g)),y+h*sin(g)),
					_v(c+b*(rb*cos(g)),y+h*sin(g)),_v(c+b*(rb*cos(f)),y+h*sin(f)),col)
	_finial(c,y+h-.05,r*.091)


# A clear arch with a real intrados. The key and archivolt project from
# the spandrel. The same profile also forms the shallower suite arches.
func _arch(a: Vector2,b: Vector2,spring: float,rise: float,top: float,depth: float,ink: Color) -> void:
	var u := a.direction_to(b)
	var n := _out(a,b)
	var r := a.distance_to(b)*.5
	var mid := (a+b)*.5
	var rim := minf(.36,r*.099)
	var p := a
	var e := a+n*.12-u*rim
	var h := spring
	var g := h
	for i in 10:
		var t := (i+1)*PI/10.
		var q := mid-u*(r*cos(t))
		var f := mid+n*.12-u*((r+rim)*cos(t))
		var y := spring+rise*sin(t)
		var z := spring+(rise+rim)*sin(t)
		_quad(_v(p,h),_v(p,top),_v(q,top),_v(q,y),ink)
		_quad(_v(p,h),_v(q,y),_v(q-n*depth,y),_v(p-n*depth,h),COFFER)
		_quad(_v(p+n*.12,h),_v(e,g),_v(f,z),_v(q+n*.12,y),CHAMPAGNE)
		p=q
		h=y
		e=f
		g=z
	var key := mid+n*.16
	_quad(_v(key-u*rim,spring+rise-.18),_v(key-u*rim*1.7,spring+rise+.63),
			_v(key+u*rim*1.7,spring+rise+.63),_v(key+u*rim,spring+rise-.18),PEARL)


func _residence() -> void:
	# Fan-shaped rear wing and the short quay on the harbour. Keep the
	# deep notch behind the hotel rather than filling the marina.
	var base := PackedVector2Array([Vector2(512.11,61.92),Vector2(625.34,59.23),
		Vector2(639.28,68.09),Vector2(667.97,88.97),Vector2(662.82,95.8),
		Vector2(679.32,110.17),Vector2(650.97,149.),Vector2(611.13,118.62),
		Vector2(611.51,130.06),Vector2(646.01,157.01),Vector2(633.92,174.2),
		Vector2(596.68,147.53),Vector2(598.25,142.7),Vector2(589.84,139.83),Vector2(511.25,141.87)])
	_mass(base,-1.1,4.96,PLINTH,COURT)
	var wing := PackedVector2Array([Vector2(512.35,110.7),Vector2(579.5,109.08),
		Vector2(579.5,89.64),Vector2(608.7,88.94),Vector2(652.3,119.8),
		Vector2(667.,99.71),Vector2(678.62,110.32),Vector2(650.83,148.14),
		Vector2(611.03,117.78),Vector2(610.5,129.45),Vector2(590.05,139.31),Vector2(511.89,141.21)])
	_mass(wing,4.84,43.15,SAND,PLINTH)
	# Visible facades are treated individually. The rear glazing uses
	# the room material in measured bays with a lighter edge cornice.
	var bays := PackedInt32Array([13,3,4,10,4,3,9,9,2,4,15,5])
	for i in wing.size():
		var a := wing[i]
		var b := wing[(i+1)%wing.size()]
		var n := _out(a,b)
		_lip(a,b,42.35,42.86,1.48,PEARL)
		_lip(a,b,42.86,43.13,1.68,COVE)
		if i<7 or i==11:
			_suites(a,b,bays[i],i)
		else:
			writer._rooms(st,_map(b+n*.09),_map(a+n*.09),12.,40.8,bays[i],6,ROOM)
			for k in 6:
				var y := 12.+k*4.8
				_lip(a,b,y,y+.79,.68,CREAM)
	# Larger crowns sit over paired scalloped pediments. Smaller open
	# lanterns mark the returns, as seen from the ferry approach.
	_crown(Vector2(519.4,116.9),45.35,4.52,4.25)
	_crown(Vector2(548.6,115.9),45.82,6.38,5.38)
	_crown(Vector2(572.15,115.35),45.35,4.38,4.16)
	_crown(Vector2(594.1,96.65),46.28,6.98,5.93)
	_crown(Vector2(641.85,119.41),45.35,4.21,3.89)
	_crown(Vector2(665.85,109.42),45.35,4.64,4.12)
	_crown(Vector2(518.46,134.26),45.35,4.06,3.92)


func _suites(a: Vector2,b: Vector2,count: int,face: int) -> void:
	var axis := a.direction_to(b)
	var n := _out(a,b)
	var span := a.distance_to(b)/count
	var foot := 12.
	var top := 40.8
	var rail := n*1.26
	var wing := face==0 or face==2 or face==3 or face==11
	# Deep reveals between the pilasters. A narrower strip of glazed
	# openings sits behind each run of dark iron Juliet balconies.
	_wall(a+n*.065,b+n*.065,foot,top,RECESS)
	for i in count:
		var c := a+axis*((i+.5)*span)
		var w := axis*span*.257
		writer._rooms(st,_map(c+w+n*.14),_map(c-w+n*.14),foot,top,1,6,SHUTTER)
		var jamb := axis*span*.406
		_wall(c-jamb+n*.29,c-w+n*.29,foot,top,SAND)
		_wall(c+w+n*.29,c+jamb+n*.29,foot,top,SAND)
		if wing:
			_wall(c-w+n*.17,c-w*.91+n*.17,foot,top,BLACK_RAIL)
			_wall(c+w*.91+n*.17,c+w+n*.17,foot,top,BLACK_RAIL)
	for i in 6:
		var y := foot+i*4.8
		_lip(a,b,y,y+.59,1.32,CREAM)
		_wall(a+rail,b+rail,y+.59,y+1.26,BLACK_RAIL)
		_wall(a+rail,b+rail,y+1.26,y+1.39,SEAM)
		_wall(a+n*.24,b+n*.24,y+3.96,y+4.8,CREAM)
	for i in range(count+1):
		var p := a+axis*span*i
		var half := axis*(.64 if i%4==0 or i==count else .44)
		_lip(p-half,p+half,foot-.25,42.55,1.51,CREAM)
		_lip(p-half*1.23,p+half*1.23,40.9,41.54,1.78,PEARL)
		_wall(p-half*.20+n*1.56,p+half*.20+n*1.56,13.3,40.9,COVE)
	# Raised paired arches take the centre and corner pavilions.
	var pairs := []
	if face==0:
		pairs=[0,6,11]
	elif face==2 or face==11:
		pairs=[1]
	elif face==3:
		pairs=[7]
	elif face==5:
		pairs=[0]
	for pair: int in pairs:
		var x := a+axis*span*pair
		var z := x+axis*span*2.
		var centre := (x+z)*.5
		var high := 46.28 if face==2 else (45.82 if face==0 and pair==6 else 45.35)
		var depth := 13.9 if face==2 or pair==6 else 11.6
		_bar(x-n*(depth*.5-1.22)-axis*.52,z-n*(depth*.5-1.22)+axis*.52,43.12,depth,high-43.12,CREAM)
		_lip(x-axis*.55,z+axis*.55,43.84,high-.26,1.76,LATTICE)
		_lip(x-axis*.64,z+axis*.64,high-.26,high,1.91,COVE)
		for j in 2:
			var left := x+axis*span*j+n*1.64
			_arch(left,left+axis*span,39.31,2.54,43.91,.78,CREAM)
		_lip(centre-axis*.34,centre+axis*.34,42.7,high-.44,2.01,BRASS)

# Ferry end. The highest part of this hall is a circular drum set back
# behind a squared frame. The oval marquee projects out over the doors.
func _hall() -> void:
	var a := Vector2(512.48,61.96)
	var b := Vector2(566.54,60.67)
	var c := Vector2(566.54,109.48)
	var d := Vector2(512.48,110.85)
	var u := a.direction_to(b)
	var n := _out(a,b)
	_mass(PackedVector2Array([a,b,c,d]),4.91,25.3,CREAM,PLINTH)
	for edge: Array in [[a,b],[d,a],[b,c]]:
		var p: Vector2=edge[0]
		var q: Vector2=edge[1]
		_lip(p,q,5.03,11.73,.22,PLINTH)
		_lip(p,q,11.73,12.14,.43,PEARL)
		_lip(p,q,23.35,24.84,.39,LATTICE)
		_lip(p,q,24.84,25.47,.64,CHAMPAGNE)
	# This long side faces the driver for most of the approach.
	for i in 6:
		var p := d.lerp(a,(i+.5)/6.)
		var v := d.direction_to(a)
		_lip(p-v*2.94,p+v*2.94,13.14,22.06,.24,SAND)
		_lip(p-v*2.57,p+v*2.57,13.52,21.68,.39,CREAM)
		_lip(p-v*1.16,p+v*1.16,14.28,20.98,.53,LATTICE)
		_lip(p-v*1.31,p+v*1.31,20.98,21.24,.67,COVE)
		_lip(p-v*1.29,p+v*1.29,14.05,14.28,.64,BRASS)
		for side: float in [-1.,1.]:
			var q := p+v*(1.24*side)
			_lip(q-v*.087,q+v*.087,14.28,20.98,.64,BRASS)
		if i==1 or i==4:
			_lip(p-v*1.98,p+v*1.98,5.,9.73,.37,SHUTTER)
			_lip(p-v*2.12,p+v*2.12,9.73,10.04,1.6,SEAM)
		else:
			_lip(p-v*1.63,p+v*1.63,6.04,9.64,.56,RECESS)
			for j in 4:
				var muntin := p+v*((j-1.5)*.78)
				_lip(muntin-v*.067,muntin+v*.067,6.04,9.64,.66,SEAM)
			_lip(p-v*1.92,p+v*1.92,5.73,6.04,.79,PEARL)
		_lip(p-v*4.36,p-v*3.91,5.1,25.62,.82,PEARL)
	# A stepped surround and the paired tall capped pylons.
	var mid := (a+b)*.5
	_lip(mid-u*18.24,mid+u*18.24,23.12,26.62,1.17,PEARL)
	_lip(mid-u*18.56,mid+u*18.56,26.62,28.07,1.33,BRASS)
	_lip(mid-u*18.78,mid+u*18.78,28.07,28.42,1.48,CHAMPAGNE)
	for i in 16:
		var p := mid+u*((i-7.5)*2.28)
		_lip(p-u*.11,p+u*.11,26.03,28.95,1.66,CREAM)
	for side: float in [-1.,1.]:
		var p := mid+u*(18.29*side)
		var top := p+n*1.03
		_lip(p-u*1.98,p+u*1.98,5.09,29.38,1.88,CREAM)
		_lip(p-u*1.27,p+u*1.27,7.12,20.97,2.05,CHAMPAGNE)
		_lip(p-u*1.04,p+u*1.04,7.45,20.64,2.21,LATTICE)
		for k in 5:
			var fl := p+u*(k-2)*.52
			_lip(fl-u*.097,fl+u*.097,21.64,28.43,2.13,PEARL)
		_lip(p-u*2.18,p+u*2.18,28.85,29.55,2.26,PEARL)
		_turn(top,[Vector2(.93,29.5),Vector2(2.74,30.33),Vector2(2.72,30.56)],[BRASS,COVE],10)
		var inset := mid+u*(23.4*side)
		_lip(inset-u*1.49,inset+u*1.49,14.18,21.29,.42,LATTICE)
		_lip(inset-u*1.61,inset+u*1.61,14.,14.25,.61,COVE)
	var drum := Vector2(540.8,80.2)
	_turn(drum,[Vector2(12.6,25.18),Vector2(12.6,30.15),Vector2(12.92,30.55),
			Vector2(12.92,30.91)],[CREAM,BRASS,CHAMPAGNE],16)
	for i in 16:
		var v := Vector2.from_angle((i+.5)*TAU/16.)
		var t := Vector2(-v.y,v.x)
		var p := drum+v*12.44
		_lip(p-t*1.48,p+t*1.48,25.74,29.54,.18,SHUTTER if i%2 else LATTICE)
		_lip(p-t*1.66,p+t*1.66,29.54,29.87,.40,BRASS)
	_dome(drum,31.37,11.58,8.29)
	_marquee(mid,u,n)


func _marquee(c: Vector2,u: Vector2,n: Vector2) -> void:
	_lip(c-u*14.12,c+u*14.12,5.06,13.18,.37,PORTAL)
	for i in 11:
		var p := c+u*(i-5)*2.76
		_lip(p-u*.11,p+u*.11,5.06,13.14,.57,BRASS)
	var outline := PackedVector2Array()
	var last := c-u*14.7
	for i in range(17):
		var t := PI*i/16.
		var p := c-u*(14.7*cos(t))+n*(8.74*sin(t))
		outline.append(p)
		if i>0:
			var f := _out(last,p)
			var mid := (last+p)*.5
			_wall(last,p,13.18,13.67,CHAMPAGNE)
			_wall(last,p,13.67,16.43,LATTICE)
			_wall(last,p,16.43,17.04,BRASS)
			_wall(last,p,17.04,17.32,COVE)
			_wall(c+(last-c)*.91,c+(p-c)*.91,17.39,19.24,BRASS)
			_quad(_v(last,17.32),_v(c+(last-c)*.91,17.39),_v(c+(p-c)*.91,17.39),_v(p,17.32),CREAM)
			# Interleaved bronze links follow the ellipse; the actual
			# fascia here is a shallow woven screen, not a billboard.
			for s: float in [-1.,1.]:
				var high := 15.05+s*.63
				var lo := 15.05-s*.24
				var x := last+f*.097
				var m := mid+f*.14
				var z := p+f*.097
				_quad(_v(x,lo),_v(x,lo+.18),_v(m,high+.18),_v(m,high),COVE)
				_quad(_v(m,high),_v(m,high+.18),_v(z,lo+.18),_v(z,lo),BRASS)
			_wall(last+f*.07,p+f*.07,13.91,14.11,BRASS)
			_wall(last+f*.07,p+f*.07,16.03,16.21,COVE)
		last=p
		if i%2==0:
			_stem(p,p,16.44,20.36,.24,BRASS)
		if i in [1,5,11,15]:
			_column(p,13.46,.64)
	_cap(outline,13.18,COFFER,false)
	var hub := c+n*2.06
	for i in 16:
		var p := outline[i]
		var q := outline[i+1]
		var e := hub+(p-hub)*.72
		var f := hub+(q-hub)*.72
		_quad(_v(c+(p-c)*.91,19.24),_v(e,20.64),_v(f,20.64),_v(c+(q-c)*.91,19.24),LEAD)
		_quad(_v(e,20.64),_v(hub+(p-hub)*.04,21.62),_v(hub+(q-hub)*.04,21.62),_v(f,20.64),SEAM)
	# The closed back of the half-ellipse is embedded in the hall.
	for x: float in [-9.4,0.,9.4]:
		var p := c+u*x+n*3.61
		_lamp(_map(p-u*.78),_map(p+u*.78),13.08,13.08,.31,.12,DOWNLIGHT)


func _column(p: Vector2,high: float,r: float) -> void:
	var neck := high-2.24
	_turn(p,[Vector2(r*1.45,ENTRY-.09),Vector2(r*1.45,ENTRY+.59),
			Vector2(r*1.13,ENTRY+1.34),Vector2(r*1.04,ENTRY+2.82),Vector2(r*1.17,ENTRY+2.88),
			Vector2(r*1.17,ENTRY+3.13),Vector2(r*.95,neck-.32),Vector2(r*1.13,neck),
			Vector2(r*1.19,high-1.04),Vector2(r*1.67,high-.42),Vector2(r*1.72,high)],
		[PLINTH,SAND,CREAM,BRASS,CHAMPAGNE,CREAM,CHAMPAGNE,PEARL,BRASS,COVE],8)


# Long low arcade facing the return lane. This wing turns through 35
# degrees on the site rather than running parallel to the race road.
func _loggia() -> void:
	var a := Vector2(625.34,59.23)
	var b := Vector2(667.97,88.97)
	var u := a.direction_to(b)
	var n := _out(a,b)
	var span := a.distance_to(b)/5.
	var line := PackedVector2Array([a-n*4.04,b-n*4.04,Vector2(657.06,104.14),
		Vector2(641.13,95.7),Vector2(613.5,78.32)])
	_mass(line,4.91,17.56,CREAM,LEAD)
	_bar(a-n*2.04,b-n*2.04,16.51,4.15,1.09,CREAM)
	_lip(a,b,17.18,17.54,.49,PEARL)
	_lip(a,b,17.54,17.85,.61,COVE)
	for i in 5:
		var p := a+u*(i*span)
		var q := p+u*span
		var mid := (p+q)*.5
		_arch(p+u*.82,q-u*.82,9.34,4.56,16.64,4.14,CREAM)
		_lip(p-n*4.04+u*.58,q-n*4.04-u*.58,5.05,14.19,.19,LOBBY)
		_lip(mid-u*.16-n*4.04,mid+u*.16-n*4.04,5.04,13.98,.33,BRASS)
		_lip(mid-u*2.24,mid+u*2.24,14.56,16.26,.22,LATTICE)
		var lamp := mid-n*2.48
		_lamp(_map(lamp-u*.63),_map(lamp+u*.63),16.38,16.38,.29,.16,DOWNLIGHT)
	for i in 6:
		var p := a+u*i*span
		_bar(p-n*4.11,p+n*.08,5.04,1.74,11.86,SAND)
		_lip(p-u*.70,p+u*.70,5.07,17.92,.54,PEARL)
		_lip(p-u*.42,p+u*.42,7.11,15.95,.69,COVE)
		_lip(p-u*1.01,p+u*1.01,17.69,18.14,.81,BRASS)
		_turn(p,[Vector2(.47,18.08),Vector2(1.36,18.69),Vector2(1.35,18.82)],[SAND,COVE],8)
	# The set-back terrace seen behind this arcade has a pair of
	# small gilded pavilions. Leave the open court between the wings.
	var c := Vector2(616.47,82.92)
	var d := Vector2(640.77,100.19)
	_bar(c,d,5.,7.4,14.46,CREAM)
	_lip(c+n*3.71,d+n*3.71,17.07,18.97,.28,LATTICE)
	_lip(c+n*3.71,d+n*3.71,18.97,19.56,.45,CHAMPAGNE)
	for t: float in [.24,.77]:
		_crown(c.lerp(d,t),19.46,3.54,2.86)


func _arrival() -> void:
	var a := Vector2(566.49,60.68)
	var b := Vector2(625.45,59.22)
	var u := a.direction_to(b)
	_mass(PackedVector2Array([a,b,Vector2(615.77,79.61),Vector2(611.66,93.74),
		Vector2(579.7,93.16),Vector2(579.7,109.19),Vector2(566.49,109.49)]),
		4.89,18.43,CREAM,PLINTH)
	_lip(a,b,5.05,11.43,.20,PLINTH)
	_lip(a,b,16.53,18.36,.41,LATTICE)
	_lip(a,b,18.36,18.78,.62,CHAMPAGNE)
	for i in 5:
		var p := a+u*(4.3+i*11.57)
		_lip(p-u*3.66,p+u*3.66,5.08,11.64,.34,PORTAL)
		_lip(p-u*.12,p+u*.12,5.08,11.68,.58,BRASS)
		_lip(p-u*3.76,p+u*3.76,11.64,11.98,.81,COVE)
	# A separate glass hood continues at a lower level on each side.
	for bounds: Vector2 in [Vector2(561.15,573.79),Vector2(606.21,625.56)]:
		var p := Vector2(bounds.x,56.14)
		var q := Vector2(bounds.y,56.14)
		_bar(p,q,11.69,8.89,.34,Color("3d5051",.95))
		for j in 8:
			var m := p.lerp(q,(j+.5)/8.)
			_bar(m-Vector2(0,4.64),m+Vector2(0,4.64),11.42,.19,.28,SEAM)
		for t: float in [.23,.82]:
			_column(p.lerp(q,t)-Vector2(0,3.87),11.66,.46)
	# Three independent front openings, two returns above the car lane.
	var edge := Vector2(573.64,42.87)
	var end := Vector2(606.16,42.87)
	var span := 10.84
	var back := Vector2(0,17.59)
	_bar(edge+back*.5,end+back*.5,16.62,17.72,.72,PEARL)
	for i in 3:
		var p := edge+Vector2(i*span,0)
		_arch(p,p+Vector2(span,0),11.11,4.34,16.64,1.42,LATTICE)
		var lamp := p+Vector2(span*.5,8.37)
		_lamp(_map(lamp-u*1.12),_map(lamp+u*1.12),16.48,16.48,.37,.16,DOWNLIGHT)
	for i in 4:
		var p := edge+Vector2(i*span,0)
		_column(p,12.49,.73)
		_turn(p,[Vector2(1.03,12.45),Vector2(.78,15.06),Vector2(1.13,16.86),
				Vector2(1.82,17.39),Vector2(1.82,17.57)],[CREAM,BRASS,SAND,CHAMPAGNE],8)
	for p: Vector2 in [edge,end]:
		var sign_x := -1. if p==edge else 1.
		var q := p+Vector2(0,9.56)
		_column(q,12.54,.73)
		_bar(q-Vector2(.71,0),q+Vector2(.71,0),12.38,1.42,4.33,BRASS)
		if sign_x<0.:
			_arch(q,p,11.16,4.15,16.64,1.22,LATTICE)
			_arch(p+back,q,11.16,3.67,16.64,1.22,LATTICE)
		else:
			_arch(p,q,11.16,4.15,16.64,1.22,LATTICE)
			_arch(q,p+back,11.16,3.67,16.64,1.22,LATTICE)
		_rosette(p+Vector2(-sign_x*2.4,-.21),15.5,1.06)
	var c := (edge+end)*.5
	_lip(c-Vector2(8.44,0),c+Vector2(8.44,0),16.05,18.87,.83,BRASS)
	_lip(c-Vector2(8.64,0),c+Vector2(8.64,0),18.87,19.14,1.03,COVE)
	# Original fan relief in place of lettering.
	for i in range(-3,4):
		_rosette(c+Vector2(i*2.16,-.91),17.45,.91 if i==0 else .56)
	var dome := c+back*.50
	_turn(dome,[Vector2(8.21,17.31),Vector2(8.21,18.65),Vector2(8.31,18.96)],[CREAM,BRASS],24)
	_dome(dome,19.41,8.18,7.39)


func _rosette(c: Vector2,y: float,r: float) -> void:
	for j in 10:
		var a := Vector2.from_angle(j*TAU/10.)
		var b := Vector2.from_angle((j+1)*TAU/10.)
		var p := _v(c+Vector2(a.x*r,0),y+a.y*r)
		var q := _v(c+Vector2(b.x*r,0),y+b.y*r)
		var e := _v(c+Vector2(a.x*r*.26,-.19),y+a.y*r*.26)
		var f := _v(c+Vector2(b.x*r*.26,-.19),y+b.y*r*.26)
		_quad(p,e,f,q,COVE if j%2 else BRASS)

# The low pavement skirts the existing landing at +512 m. The access
# loop is split at the garden, with stairs and two graded driveways to
# the same raised level. The far corner clears the next bridge's stairs.
func _forecourt() -> void:
	var line := PackedVector2Array([Vector2(515.10,10.63),Vector2(530.04,10.59),
		Vector2(592.07,8.62),Vector2(599.15,9.15),Vector2(606.21,10.11),
		Vector2(613.22,11.34),Vector2(620.15,12.88),Vector2(627.04,14.7),
		Vector2(633.83,16.8),Vector2(640.52,19.2)])
	var apron := line.duplicate()
	apron.append_array(PackedVector2Array([Vector2(641.34,27.54),Vector2(653.68,36.52),
		Vector2(683.42,55.6),Vector2(701.11,66.84),Vector2(688.31,87.34),
		Vector2(670.62,98.1),Vector2(662.51,95.14),Vector2(623.82,62.1),
		Vector2(512.1,63.34),Vector2(505.33,62.),Vector2(505.33,34.68),Vector2(515.1,34.68)]))
	_mass(apron,1.1,STREET,PLINTH,DRIVE)
	var garden := PackedVector2Array([Vector2(515.18,41.56),Vector2(629.62,41.56),
		Vector2(640.17,45.4),Vector2(677.23,71.21),Vector2(671.08,90.66),
		Vector2(661.83,95.61),Vector2(624.21,63.18),Vector2(512.19,63.73),
		Vector2(512.19,51.79)])
	_mass(garden,2.4,ENTRY,PLINTH,COURT)
	_ramp(Vector2(519.02,25.47),Vector2(532.36,25.47),
		Vector2(515.18,41.56),Vector2(532.36,41.56))
	_ramp(Vector2(694.5,60.75),Vector2(698.36,70.7),
		Vector2(677.23,71.21),Vector2(671.08,90.66))
	# Raised paving stays inside the court, with a contrasting panel
	# under each canopy and the colonnade of the angled arcade.
	_bar(Vector2(524.88,56.41),Vector2(553.79,55.77),ENTRY-.06,9.26,.11,ROSE)
	_bar(Vector2(573.64,51.6),Vector2(606.16,51.6),ENTRY-.06,17.6,.11,COURT)
	_bar(Vector2(626.49,57.66),Vector2(668.58,87.26),ENTRY-.06,6.64,.11,ROSE)
	# Northern access and ferry-side quay. This stops at the walk
	# beyond the stairs and leaves the treatment plant unobstructed.
	_bar(Vector2(508.71,62.08),Vector2(508.06,142.),1.01,6.66,2.09,WALK)
	_bar(Vector2(505.36,62.26),Vector2(504.71,142.08),1.27,.38,2.25,PLINTH)
	for i in range(1,line.size()):
		var a := line[i-1]
		var b := line[i]
		var n := _out(a,b)
		_quad(_v(a,3.26),_v(a+Vector2(0,3.43),3.26),_v(b+Vector2(0,3.43),3.26),_v(b,3.26),WALK)
		_wall(a,b,STREET,3.26,CREAM)
		_wall(b+Vector2(0,3.43),a+Vector2(0,3.43),STREET,3.26,PLINTH)
		# A dark green pedestrian rail behind the race fence. The
		# central break and the planted bed line up with the steps.
		if i!=2:
			_rail_run(a-n*.32,b-n*.32)
	_rail_run(Vector2(530.04,10.91),Vector2(584.68,9.18))
	_planting()
	# A row of bays tucked either side of the foot approach.
	for run: Vector2 in [Vector2(536.42,9),Vector2(601.4,8)]:
		for i in int(run.y):
			var p := Vector2(run.x+i*2.68,23.56)
			_bar(p,p+Vector2(0,5.4),STREET-.03,.104,.08,MARK)
			if i<int(run.y)-1:
				_bar(p,p+Vector2(2.68,0),STREET-.02,.105,.071,MARK)
	for i in 7:
		var p := Vector2(591.63-i*.095,15.84+i*1.14)
		_bar(p-Vector2(2.3,0),p+Vector2(2.3,0),STREET-.02,.54,.067,MARK)
	for p: Vector2 in [Vector2(536.1,15.9),Vector2(559.85,15.53),Vector2(616.8,17.5),
			Vector2(635.8,24.13)]:
		_pole(p,STREET,false)
	for p: Vector2 in [Vector2(587.81,15.63),Vector2(596.12,15.78)]:
		_pole(p,STREET,true)
	for p: Vector2 in [Vector2(564.76,50.31),Vector2(628.46,54.16),
			Vector2(642.69,63.3),Vector2(656.41,72.91)]:
		_pole(p,ENTRY,true)


func _ramp(a: Vector2,b: Vector2,c: Vector2,d: Vector2) -> void:
	_quad(_v(a,STREET+.012),_v(c,ENTRY),_v(d,ENTRY),_v(b,STREET+.012),DRIVE)
	_quad(_v(a,2.58),_v(c,2.58),_v(c,ENTRY),_v(a,STREET+.012),PLINTH)
	_quad(_v(b,2.58),_v(b,STREET+.012),_v(d,ENTRY),_v(d,2.58),PLINTH)
	for t: float in [.015,.985]:
		_beam(_map(a.lerp(b,t)),_map(c.lerp(d,t)),STREET-.08,ENTRY-.08,.31,.28,PEARL)


func _rail_run(a: Vector2,b: Vector2) -> void:
	var steps := ceili(a.distance_to(b)/2.02)
	_bar(a,b,4.21,.083,.083,CAST)
	_wall(a,b,3.49,3.71,CAST)
	for i in steps:
		var p := a.lerp(b,i/float(steps))
		_stem(p,p,3.24,4.26,.069,CAST)


func _planting() -> void:
	# Verge follows the turning footpath, breaking at the pedestrian
	# route. Taper the two ends of the beds before the drive curves.
	var curb := PackedVector2Array([Vector2(520.46,14.18),Vector2(586.18,12.39),
			Vector2(585.21,15.96),Vector2(535.82,16.65),Vector2(524.09,17.33)])
	_mass(curb,3.03,3.48,PLINTH,VERGE)
	_hedge(Vector2(523.46,15.39),Vector2(585.28,13.69),2.06,3.41,.64,VERGE)
	_hedge(Vector2(529.26,16.32),Vector2(560.79,15.26),.77,3.41,.31,Color("86422b"))
	var curve := PackedVector2Array([Vector2(597.24,12.61),Vector2(607.38,14.1),
		Vector2(617.67,16.38),Vector2(628.84,19.51),Vector2(638.69,23.42)])
	for i in range(1,curve.size()):
		_hedge(curve[i-1]+Vector2(0,.98),curve[i]+Vector2(0,.98),2.44,3.04,1.17,VERGE)
	# Broad stepped axial walk from the zebra to the centre opening.
	var a := Vector2(591.83,25.47)
	var b := Vector2(589.96,41.56)
	for j in 14:
		var c := a.lerp(b,j/14.)
		var d := a.lerp(b,(j+1)/14.)
		var rise := lerpf(STREET,ENTRY,(j+1)/14.)
		var w := Vector2(3.69,0)
		_quad(_v(c-w,rise),_v(d-w,rise),_v(d+w,rise),_v(c+w,rise),WALK)
		_wall(c-w,c+w,rise-(ENTRY-STREET)/14.,rise,CHAMPAGNE if j%2 else PEARL)
	# Three terraces of box, lime, copper-red coleus and cycads. The
	# left-hand bed stops short to leave the inset parking court.
	for j in 3:
		var t := j/3.
		var h := lerpf(STREET,ENTRY,(j+1)/3.)+.16
		var p := a.lerp(b,t)
		var q := a.lerp(b,(j+1)/3.)
		for side: float in [-1.,1.]:
			var lx := 562.67 if j==0 else 532.36
			var rx := 607.24 if j==0 else (631.72 if j==1 else 639.03)
			var start := Vector2(lx,p.y) if side<0. else p+Vector2(3.69,0)
			var end := p-Vector2(3.69,0) if side<0. else Vector2(rx,p.y)
			var x := Vector2(lx,q.y) if side<0. else q+Vector2(3.69,0)
			var z := q-Vector2(3.69,0) if side<0. else Vector2(rx,q.y)
			var plan := PackedVector2Array([start,end,z,x])
			_mass(plan,3.01,h,PEARL,VERGE)
			var deep := Vector2(0,1.38)
			_hedge(start+deep+Vector2(1.37,0),end+deep-Vector2(1.37,0),1.85,h-.04,.52,Color("507332"))
			_hedge(x-deep+Vector2(1.44,0),z-deep-Vector2(1.44,0),1.64,h-.04,.71,VERGE)
			var c := p.lerp(q,.61)+Vector2(side*7.25,0)
			_hedge(c-Vector2(2.86,0),c+Vector2(2.86,0),.97,h-.09,.81,Color("a44936"))
			_cycad(c,h+.58,j+.71*side)
			for k in 5:
				var shrub := c+Vector2(side*(1.75+k*.92),-.78+.32*sin(k*2.4))
				var r := .49+.12*sin(k+j*.61)
				var tint := Color("819335") if k%2 else Color("48652e")
				_turn(shrub,[Vector2(r*.71,h+.11),Vector2(r,h+.68),Vector2(r*.53,h+.99+.15*sin(k+j))],
					[tint.darkened(.12),tint],6)
	# Perpendicular end beds echo the parking cut-outs.
	_hedge(Vector2(532.32,24.3),Vector2(532.32,30.85),1.39,3.05,1.03,VERGE)
	_hedge(Vector2(627.51,28.23),Vector2(634.03,31.44),1.92,3.05,.96,VERGE)


func _hedge(a: Vector2,b: Vector2,w: float,y: float,h: float,ink: Color) -> void:
	var n := _out(a,b)*w*.5
	var count := maxi(1,ceili(a.distance_to(b)/2.67))
	for i in count:
		var p := a.lerp(b,float(i)/count)
		var q := a.lerp(b,float(i+1)/count)
		var e := y+h+.078*sin(i*2.19+a.x)
		var f := y+h+.078*sin((i+1)*2.19+a.x)
		var col := ink.lightened(.028+.025*sin(i*4.11))
		_quad(_v(p+n,y),_v(p+n*.88,e),_v(q+n*.88,f),_v(q+n,y),ink)
		_quad(_v(q-n,y),_v(q-n*.88,f),_v(p-n*.88,e),_v(p-n,y),ink)
		_quad(_v(p+n*.88,e),_v(p-n*.88,e),_v(q-n*.88,f),_v(q+n*.88,f),col)
		if i==0:
			_quad(_v(p-n,y),_v(p-n*.88,e),_v(p+n*.88,e),_v(p+n,y),ink)
		if i==count-1:
			_quad(_v(q+n,y),_v(q+n*.88,f),_v(q-n*.88,f),_v(q-n,y),ink)


func _cycad(p: Vector2,y: float,phase: float) -> void:
	_stem(p,p,y-.58,y+1.68,.19,Color("624130"))
	for i in 13:
		var t := i*2.4+phase
		var u := Vector2.from_angle(t)
		var n := Vector2(-u.y,u.x)
		var r := 1.29+.27*sin(phase+i*5.)
		var c := p+u*r*.56
		var d := p+u*r
		var tip := y+1.72+.54*sin(t*1.41)
		var col := Color("365d32") if i%2 else Color("51793d")
		_quad(_v(p-n*.046,y+1.54),_v(p+n*.046,y+1.54),_v(c+n*.28,y+2.25),_v(c-n*.28,y+2.25),col)
		_quad(_v(c-n*.28,y+2.25),_v(c+n*.28,y+2.25),_v(d+n*.055,tip),_v(d-n*.055,tip),col.darkened(.16))


func _pole(p: Vector2,y: float,ornate: bool) -> void:
	var h := y+(8.52 if ornate else 7.18)
	_stem(p,p,y-.02,h,.128 if ornate else .09,CAST)
	if not ornate:
		_bar(p-Vector2(0,.13),p+Vector2(0,.89),h-.11,.31,.16,CAST)
		_lamp(_map(p+Vector2(0,.27)),_map(p+Vector2(0,.83)),h-.19,h-.19,.27,.09)
		return
	_turn(p,[Vector2(.29,y-.06),Vector2(.29,y+.58),Vector2(.18,y+.81)],[CAST,BRASS],6)
	_stem(p,p,h-.21,h+.43,.14,BRASS)
	for side: float in [-1.,1.]:
		var end := p+Vector2(side*1.05,0)
		var mid := p+Vector2(side*.54,0)
		_stem(p,mid,h-.84,h-.18,.064,CAST)
		_stem(mid,end,h-.18,h-.41,.064,CAST)
		_stem(end,end,h-.41,h-.89,.056,CAST)
		_turn(end,[Vector2(.11,h-1.36),Vector2(.26,h-.98),Vector2(.34,h-.92),
				Vector2(.08,h-.73)],[CHAMPAGNE,BRASS,CAST],6)
