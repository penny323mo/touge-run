extends "res://tools/guia/hill_mesh.gd"
## Rua Cidade de Sintra, Macau. Keep the lake tower, arcade and rotunda
## separate from the much taller Encore, across the gardens to the south.
## All Y values are relative to the map foot. Silver-gold strips are
## geometry. The glass carries metric mullion coordinates, not room IDs.
const TEA := Color("563c37",174.1/255.)
const COFFEE := Color("392b2b",174.1/255.)
const PEARL := Color("c49239",.817)
const INLAY := Color("bd894d",.817)
const CHAMPAGNE := Color("cfaf77",.795)
const PLASTER := Color("dfd8c7",.795)
const TERRACOTTA := Color("734439",.795)
const TIMBER := Color("473227")
const SERVICE := Color("73675a")
const LINTEL := Color("807360")
const DECK := 13.66
const LEAD := 14.12
const PITCH := 5.94
const HALF_BAND := .416
const STEPS := 5


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st=batch
	match id:
		192179929:
			_tower(ring,base,roof)
		1418312718:
			_galleria(ring,base,roof)
		1418312719:
			_rotunda(ring,base,roof)
		_:
			return false
	return true


func _wall(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(b,lo),_xyz(b,hi),_xyz(a,hi),paint)


func _cover(loop: PackedVector2Array,y: float,paint: Color) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(paint)
	for i in Geometry2D.triangulate_polygon(loop):
		st.set_uv(loop[i])
		st.add_vertex(_xyz(loop[i],y))


# Interpolate the actual survey knots. A single circular sweep does not
# fit both elevations of the hotel, and would move the short ends.
func _sweep(knots: PackedVector2Array,subdivisions: int) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in knots.size()-1:
		var a := knots[i]
		var b := knots[i+1]
		var p := knots[i-1] if i>0 else a+(a-b)
		var q := knots[i+2] if i+2<knots.size() else b+(b-a)
		for j in subdivisions:
			result.append(a.cubic_interpolate(b,p,q,float(j)/subdivisions))
	result.append(knots[-1])
	return result


func _normal(points: PackedVector2Array,j: int) -> Vector2:
	var a := points[maxi(0,j-1)]
	var b := points[mini(j+1,points.size()-1)]
	var u := a.direction_to(b)
	return Vector2(u.y,-u.x)


func _pane(a: Vector2,b: Vector2,na: Vector2,nb: Vector2,base: float,lo: float,ya: float,yb: float,x: float,paint: Color) -> void:
	var w := a.distance_to(b)
	st.set_color(paint)
	for k: int in [0,1,2,2,1,3]:
		var start := k%2==0
		var y := lo if k<2 else (ya if start else yb)
		st.set_uv(Vector2((x if start else x+w)/1.62,(y-base-15.5)/3.58))
		st.set_normal(_xyz(na if start else nb,0.))
		st.add_vertex(_xyz(a if start else b,y))


func _crown(roof: float,t: float) -> float:
	# Looking across the lake, one band of glass at the east end
	# deepens to roughly three and a half pitches at the west end.
	return roof-15.5*(1.-t*t*(.48+.52*t))


func _tower(ring: PackedVector2Array,base: float,roof: float) -> void:
	# bake.gd normalises every parcel to counter-clockwise XZ order.
	assert(ring.size()==10 and ring[3].distance_to(Vector2(-635.86,-210.54))<.04)
	var north := _sweep(PackedVector2Array([ring[9],ring[0],ring[1],ring[2],ring[3]]),STEPS)
	var south := _sweep(PackedVector2Array([ring[4],ring[5],ring[6],ring[7],ring[8]]),STEPS)
	_ribbons(north,base,roof,true)
	_ribbons(south,base,roof,false)
	_end_glass(north[-1],south[0],base,_crown(roof,0.),true)
	_end_glass(south[-1],north[0],base,roof,false)
	var last := north.size()-1
	for j in last:
		var y := _crown(roof,j/float(last))
		var h := _crown(roof,(j+1.)/last)
		_quad(_xyz(north[last-j],y),_xyz(south[j],y),_xyz(south[j+1],h),_xyz(north[last-j-1],h),SERVICE)
	_esplanade(north[-1],south,base)


func _ribbons(points: PackedVector2Array,base: float,roof: float,north: bool) -> void:
	var last := points.size()-1
	var along := 0.
	for j in last:
		var a := points[j]
		var b := points[j+1]
		var na := _normal(points,j)
		var nb := _normal(points,j+1)
		var ta := float(last-j if north else j)/last
		var tb := float(last-j-1 if north else j+1)/last
		var deck := base+DECK
		var ya := _crown(roof,ta)
		var yb := _crown(roof,tb)
		_pane(a,b,na,nb,base,deck,ya,yb,along,COFFEE if north else TEA)
		along+=a.distance_to(b)
		if north or j>=STEPS:
			_wall(a,b,base-5.,deck,PLASTER)
			_wall(a+na*.094,b+nb*.094,base+3.18,base+10.85,LOBBY)
			_rib(a.lerp(b,.21),a.lerp(b,.34),base-.35,base+11.86,.29,PLASTER)
		# Eleven luminous trims measured on the lake elevation. Preserve
		# the dark, double-height field between successive horizontal lines.
		var left := a+na*.18
		var right := b+nb*.18
		for k in 11:
			var y := base+LEAD+PITCH*k
			var lo := y-HALF_BAND
			var hi := y+HALF_BAND
			_wall(left,right,lo,hi,PEARL)
			_quad(_xyz(left,hi),_xyz(right,hi),_xyz(b,hi),_xyz(a,hi),LIMESTONE)
			_quad(_xyz(a,lo),_xyz(b,lo),_xyz(right,lo),_xyz(left,lo),TIMBER)


func _end_glass(a: Vector2,b: Vector2,base: float,roof: float,street: bool) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var deck := base+DECK
	_pane(a,b,n,n,base,deck,roof,roof,0.,TEA)
	if not street:
		_wall(a,b,base-5.,deck,PLASTER)
	# The ribbons turn the corner only to the two narrow piers.
	# The wide central blade and its shadow seams stay full height.
	for side in 2:
		var p := a if side==0 else b
		var v := u if side==0 else -u
		var stop := p+v*4.46
		var seam := p+v*5.3
		var limit := p+v*6.61
		for k in 11:
			var y := base+LEAD+PITCH*k
			var start := p-v*.18
			_rib(start if side==0 else stop,stop if side==0 else start,y-HALF_BAND,y+HALF_BAND,.21,PEARL)
		_rib(stop-u*.19,stop+u*.19,deck,base+LEAD+PITCH*10.+HALF_BAND,.25,PEARL)
		_rib(seam-u*.66,seam+u*.66,deck,roof,.22,Color("231e20"))
		_rib(limit-u*.53,limit+u*.53,deck,roof,.62,Color("674940",.652))
		_wall(limit-u*.27+n*.635,limit+u*.27+n*.635,deck,roof,Color("402c29"))


# Under the hotel the shopping concourse reaches all the way to the
# rotunda. OSM shows the merchants and the two taller roofs separately,
# but there is no independent footprint for this lower connecting strip.
func _esplanade(corner: Vector2,south: PackedVector2Array,base: float) -> void:
	var east := Vector2(-545.59,-206.18)
	var rear := Vector2(-546.26,-163.13)
	var shape := PackedVector2Array([corner,east,rear])
	for j in range(STEPS,-1,-1):
		shape.append(south[j])
	_cover(shape,base+DECK,SERVICE)
	_wall(rear,south[STEPS],base-5.,base+DECK,CHAMPAGNE)
	_wall(corner,east,base-5.,base+DECK,CHAMPAGNE)
	_shops(corner,east,base,9,DECK)
	_rib(corner,east,base+DECK-.74,base+DECK,.68,PLASTER)
	_rib(corner,east,base+DECK-.83,base+DECK-.74,.54,INLAY)


func _galleria(ring: PackedVector2Array,base: float,roof: float) -> void:
	assert(ring.size()==5 and ring[3].distance_to(Vector2(-545.59,-206.18))<.04)
	var a := ring[3]
	var b := ring[4]
	var next := Vector2(-526.02,-207.55)
	var x := next.lerp(Vector2(-527.49,-181.13),.97)
	var y := b.lerp(ring[0],.72)
	# The upper storeys stop short of the rotunda. Wrap the shared
	# lower roof into the gap without a pair of coincident side walls.
	_wall(b,next,base-5.,base+DECK,CHAMPAGNE)
	_wall(x,y,base-5.,base+DECK,PLASTER)
	_cover(PackedVector2Array([b,next,x,y]),base+DECK,SERVICE)
	for j in ring.size():
		var p := ring[j]
		var q := ring[(j+1)%ring.size()]
		var lo := base-5.
		if j==2:
			lo=base+DECK
		elif j==4:
			lo=base+DECK
			_wall(y,q,base-5.,lo,PLASTER)
		_wall(p,q,lo,roof,CHAMPAGNE)
		if j in [2,3,4]:
			_rib(p,q,roof-2.2,roof,.53,PLASTER)
			_rib(p,q,roof-6.6,roof-5.62,.42,PLASTER)
	_cover(ring,roof,SERVICE)
	_shops(a,b,base,2,18.2)
	_rib(a,b,base+16.52,base+18.15,.66,PLASTER)
	_rib(b,next,base+DECK-.71,base+DECK,.44,PLASTER)


# Broad shop windows with half-barrel fabric hoods and a pale arcade.
# Use the same proportions on the two exposed faces, not a shop logo.
func _shops(a: Vector2,b: Vector2,base: float,count: int,parapet: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var span := a.distance_to(b)/count
	var rise := minf(span*.30,parapet*.215)
	var height := base+parapet*.59
	var radius := span*.345
	for i in count:
		var centre := a+u*span*(i+.5)
		_arch(centre,n,base+.89,height,radius,rise,.32,PLASTER)
		_hood(centre+n*.11,u,n,height,radius,rise)
		for sign_x: float in [-1.,1.]:
			var jamb := centre+u*sign_x*(radius+.32)
			_rib(jamb-u*.16,jamb+u*.16,base+.54,base+parapet-.88,.42,PLASTER)
			_rib(jamb-u*.31,jamb+u*.31,base+parapet-1.41,base+parapet-.91,.53,PLASTER)
		_rib(centre-u*.075,centre+u*.075,base+.91,height,.15,TIMBER)
		_rib(centre-u*radius,centre+u*radius,height-.23,height,.57,TIMBER)
		_wall(centre-u*radius+n*.59,centre+u*radius+n*.59,height-.24,height-.12,INLAY)


func _hood(centre: Vector2,u: Vector2,n: Vector2,y: float,radius: float,rise: float) -> void:
	var previous := _xyz(centre-u*radius,y)
	var depth := _xyz(n*1.32,0.)
	for j in range(1,11):
		var a := j*PI/10.
		var next := _xyz(centre-u*radius*cos(a),y+rise*sin(a))
		_quad(previous,previous+depth,next+depth,next,IVORY if j%2 else PLASTER)
		_quad(previous+depth,previous+depth-Vector3.UP*.19,next+depth-Vector3.UP*.19,next+depth,LINTEL)
		previous=next


func _rotunda(ring: PackedVector2Array,base: float,roof: float) -> void:
	assert(ring.size()==7 and ring[0].distance_to(Vector2(-499.68,-207.45))<.04)
	# Reinstate the intermediate vertex from way 1418312719 that was
	# simplified by the course export. The corner is recessed, not round
	# on the outside. The arch faces the Artes path and Av. 24 de Junho.
	var bend := _sweep(PackedVector2Array([ring[0],Vector2(-494.89,-199.83),ring[1],ring[2]]),4)
	var loop := bend.duplicate()
	for j in range(3,ring.size()):
		loop.append(ring[j])
	var top := PackedVector2Array()
	var eave := roof-4.59
	for p in loop:
		top.append(p.lerp(Vector2(-505.64,-184.93),.46))
	var stages := [15.50,18.38,21.65,22.83,25.31,26.68]
	var ledges := [.72,.83,1.04]
	for j in loop.size():
		var k := (j+1)%loop.size()
		var a := loop[j]
		var b := loop[k]
		var u := loop[j-1].direction_to(a)
		var v := a.direction_to(b)
		var w := b.direction_to(loop[(k+1)%loop.size()])
		var left := Vector2(u.y+v.y,-u.x-v.x)/(1.+u.dot(v))
		var right := Vector2(v.y+w.y,-v.x-w.x)/(1.+v.dot(w))
		var bottom := base-5.
		if a==ring[5]:
			# Meet the lower connecting roof between the two mapped lots.
			_wall(a,ring[6].lerp(a,.97),bottom,base+DECK,CHAMPAGNE)
			bottom=base+DECK
		_wall(a,b,bottom,eave,CHAMPAGNE)
		for band in 3:
			var lo: float = base+stages[band*2]
			var hi: float = base+stages[band*2+1]
			var p: Vector2 = a+left*ledges[band]
			var q: Vector2 = b+right*ledges[band]
			_wall(p,q,lo,hi,PLASTER)
			_quad(_xyz(p,hi),_xyz(q,hi),_xyz(b,hi),_xyz(a,hi),IVORY)
			_quad(_xyz(a,lo),_xyz(b,lo),_xyz(q,lo),_xyz(p,lo),LINTEL)
			_wall(a+left*.24,b+right*.24,lo-.146,lo,INLAY)
		_quad(_xyz(a,eave),_xyz(b,eave),_xyz(top[k],roof),_xyz(top[j],roof),TERRACOTTA)
	_cover(top,roof,TERRACOTTA)
	_shops(ring[6],ring[0],base,3,16.28)
	_shops(ring[2],ring[3],base,3,16.28)
	_entrance(bend,base)


func _entrance(curve: PackedVector2Array,base: float) -> void:
	var a := curve[3]
	var b := curve[9]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := (a+b)*.5+n*.24
	var head := base+9.13
	var portal := a.distance_to(b)*.44
	_arch(c,n,base+2.12,head,portal,4.8,.54,PLASTER)
	# The large fan above the doors is ochre stone, not sky glass.
	# Set the two name characters in the same type as the street signs.
	for i in 14:
		var a0 := PI*i/14.
		var a1 := PI*(i+1)/14.
		var q := c+n*.125
		st.set_normal(_xyz(n,0.))
		st.set_uv(Vector2.ZERO)
		st.set_color(Color("ab7435"))
		st.add_vertex(_xyz(q,head))
		for t: float in [a0,a1]:
			st.add_vertex(_xyz(q-u*portal*cos(t),head+4.8*sin(t)))
	_raised_letters(c+n*.394,n,head+1.93,5.98,2.23,.27,"永 利",Color("d09a44",.817),600,LINTEL)
	for j in range(-2,2):
		var pane := c+u*((j+.5)*1.8)+n*.118
		_wall(pane-u*.76,pane+u*.76,base+2.21,head-1.24,LOBBY)
		_rib(pane-u*.754,pane+u*.754,base+5.26,base+5.34,.123,TIMBER)
		_rib(pane-u*.05,pane+u*.05,base+2.26,base+5.29,.098,CHAMPAGNE)
	for j in range(-2,3):
		_ceiling_panel(c+n*2.39+u*(j*2.29),.58,.54,head-.90,head-.85)
	for j in [0,2,10,12]:
		var p := curve[j]
		var v := _normal(curve,j)
		var right := Vector2(-v.y,v.x)
		_rib(p-right*.56,p+right*.56,base-.2,base+15.31,.64,PLASTER)
		_rib(p-right*.86,p+right*.86,base+14.72,base+15.43,.81,PLASTER)
	# The front steps splay out slightly. The canopy is lower than the
	# fanlight and leaves its outer arch readable against the dark glass.
	for j in 9:
		var half := 7.18-j*.15
		_rib(c-u*half-n*.84,c+u*half-n*.84,base+.24*j,base+.24*(j+1),5.32-j*.38,PLASTER)
	_rib(c-u*6.67,c+u*6.67,head-.86,head-.21,3.4,TIMBER)
	_rib(c-u*6.72,c+u*6.72,head-.2,head+.07,3.55,TERRACOTTA)
	_wall(c-u*6.52+n*3.43,c+u*6.52+n*3.43,head-.71,head-.52,PEARL)
	for j in range(-2,3):
		var p := c+u*(j*1.8)
		_rib(p-u*.12,p+u*.12,base+2.14,head-.86,.35,TIMBER)
	_wall(c-u*portal+n*.22,c+u*portal+n*.22,head-1.27,head-1.05,INLAY)
