extends "res://tools/guia/hill_mesh.gd"
## Avenida da Amizade between the WTC and the paired flyovers. One
## pavement datum per complex: the OSM tower heights INCLUDE the podium.
const SAN_ON := 18.9
const CHONG_FU := 12.6
const RENDER := Color("e0dbcd",.795)
const SAND := Color("c7b395",.795)
const WASH := Color("d7cab9",.795)
const PIER := Color("b79980",.795)
const BAND := Color("80776b")
const GRILL := Color("454641")
const SOFFIT := Color("867d71")
const FRAME := Color("adb5b1")
const RECESS := Color("242729")
const SHOP := Color("333032",.672)
const MARBLE := Color("b7a58e",.632)
const CEILING := Color("b19f82",.692)
const TILE := Color("928a81",.612)
const LIGHT_TILE := Color("ded5bc",.612)
const ALLOY := Color("b4babc",.652)
const DARK_ALLOY := Color("535858",.652)
const SIGN_LAMP := Color("ffdfa0",.818)
const GLASS_ROOF := Color("59797c",.95)
const ROADWAY := Color("454546")
const SAFETY := Color("e1aa45")
const GUNMETAL_PUMP := Color("303236",.652)
const CHANNEL := Color("293b42")
const CINNABAR := Color("97342a")
const NIGHT_GOLD := Color("f8d19c",.819)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st=batch
	var h := roof-base
	var y: float
	match id:
		330914478:
			y=writer.road[606][1]
			_amizade(ring,y,y+h)
		330914497:
			y=writer.road[631][1]
			_marina(ring,y,y+h)
		347579877:
			_san_on(ring,writer.road[584][1])
		347579780,347579810,347579794,347579861:
			y=writer.road[584][1]
			# Housing is numbered 5–15 above the continuous L podium.
			var sides: Array={347579780:[10,3,5,9,15],347579810:[9,2,6],
					347579794:[0,2,4,6,8,10],347579861:[13,14,16,18,20,22,24]}[id]
			_homes(ring,sides,y+SAN_ON,y+h,11,WASH,3 if id==347579780 else 0)
		377733291:
			y=writer.road[646][1]
			_tsung_jyu(ring,y,y+h)
		531241147:
			_chong_fu(ring,writer.road[666][1])
		205784406,205784389:
			y=writer.road[666][1]
			var sides: Array=[1,2,3,4,5,6,7,9,11,17] if id==205784406 else [1,3,4,5,6,7]
			_homes(ring,sides,y+CHONG_FU,y+h,14,RENDER,0)
		_:
			return false
	return true


# Recess the entire shop wall to leave a real, sheltered pavement.
# The outer pier line stays inside the mapped building envelope.
func _arcade(ring: PackedVector2Array,index: int,y: float,cap: float,depth: float,stone: Color,narrow := false,foyer := false) -> void:
	var a := ring[index]
	var b := ring[(index+1)%ring.size()]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var inner := ring.duplicate()
	inner[index]-=n*depth
	inner[(index+1)%ring.size()]-=n*depth
	if foyer:
		# The entrance and the residential lobby sit a further two
		# metres inside the arcade. Leave a real opening in the wall.
		var mid := (a+b)*.5-n*depth
		var side := u*2.36
		inner.insert(1,mid+side)
		inner.insert(1,mid+side-n*2.16)
		inner.insert(1,mid-side-n*2.16)
		inner.insert(1,mid-side)
	writer._block(st,inner,y-2.14,y+5.04,BAND)
	writer._block(st,ring,y+5.02,y+cap,stone)
	_beam(a-n*depth*.5,b-n*depth*.5,y+4.88,y+4.88,depth+.09,.18,CEILING)
	if narrow:
		# Stop at the pier line to leave the service roads and
		# the actual stair openings separate from the building.
		var axis := n*(.24-depth*.5)
		_beam(a+axis,b+axis,y-1.98,y-1.98,depth+.48,2.03,TILE)
	else:
		_beam(a+n*.43,b+n*.43,y-1.98,y-1.98,depth*2.+1.66,2.03,TILE)
	_rib(a,b,y+4.89,y+5.54,.18,stone)
	_rib(a,b,y+cap-.42,y+cap-.08,.32,IVORY)


func _window(a: Vector2,b: Vector2,y: float,stone: Color,fascia: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var p := (a+b)*.5
	_rib(a,b,y+.12,y+3.11,.092,SHOP)
	_rib(a,b,y+3.09,y+4.15,.18,fascia)
	_rib(a,b,y+4.16,y+4.76,.13,GRILL)
	_rib(a,b,y+3.01,y+3.12,.43,stone)
	_rib(a,b,y+.07,y+.29,.16,BAND)
	for sign_x:float in [-1.,1.]:
		var jamb := p+u*(.96*sign_x)
		_rib(jamb-u*.043,jamb+u*.043,y+.19,y+3.08,.164,ALLOY)
		var pull := p+u*(.12*sign_x)+n*.125
		_post(pull,y+1.02,y+1.8,.042,ALLOY)
	_rib(a,a+u*.26,y+.05,y+4.93,.29,stone)


func _shop_row(a: Vector2,b: Vector2,y: float,depth: float,colours: Array,stone: Color,foyer := false) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var step := a.distance_to(b)/colours.size()
	for j in colours.size()+1:
		var p := a+u*step*j
		if j<colours.size() and not (foyer and j in [3,4]):
			_window(p-n*depth,p+u*step-n*depth,y,stone,colours[j])
			var light := p+u*step*.5-n*(depth*.49)
			_lamp(light-u*.64,light+u*.64,y+4.79,y+4.79,.24,.084)
		if foyer and j==4:
			continue
		p-=n*.51
		_beam(p-u*.31,p+u*.31,y,y,.71,4.89,stone)
		_beam(p-u*.34,p+u*.34,y,y,.78,.66,BAND)
		_beam(p-u*.41,p+u*.41,y+4.48,y+4.48,.89,.41,stone)


func _parking(a: Vector2,b: Vector2,lo: float,hi: float,levels: int,stone: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var step := (hi-lo)/levels
	var count := maxi(1,roundi(a.distance_to(b)/5.16))
	for i in levels:
		var y := lo+step*i
		_rib(a,b,y+.23,y+step-.51,.084,RECESS)
		_rib(a,b,y+.06,y+.53,.39,stone)
		for k in 3:
			var h := y+.74+k*(step-.98)*.25
			_rib(a,b,h,h+.08,.24,GRILL)
	for j in count+1:
		var p := a.lerp(b,float(j)/count)
		_beam(p+n*.063,p+n*.47,lo,lo,.33,hi-lo,stone)


# Wall bays, actual slab returns and deep balcony fronts. Housing windows
# are grouped around the stairwell instead of lighting the whole block.
func _homes(ring: PackedVector2Array,sides: Array,lo: float,hi: float,floors: int,stone: Color,bows: int) -> void:
	writer._block(st,ring,lo-.04,hi,stone)
	for index: int in sides:
		var a := ring[index]
		var b := ring[(index+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var count := maxi(1,roundi(w/3.13))
		var spacing := w/count
		var step := (hi-lo-.52)/floors
		writer._rooms(st,a+n*.033,b+n*.033,lo,hi-.52,count*2,floors,CHANNEL)
		for j in count+1:
			var p := a+u*spacing*j
			var d := .28 if j%3==0 else .12
			_rib(p-u*d,p+u*d,lo,hi,.36 if j%3==0 else .17,stone)
		for i in floors:
			var y := lo+i*step
			_rib(a,b,y,y+step*.33,.21,stone)
			_rib(a,b,y+step*.33,y+step*.33+.104,.32,IVORY)
			if i<6 and w>5.:
				var p := a+u*(.54+spacing*((i*2+index)%count))
				_rib(p,p+u*.82,y+.22,y+.72,.52,FRAME)
				_rib(p+n*.525+u*.07,p+n*.525+u*.61,y+.28,y+.65,.02,GRILL)
			if index==sides[0] and bows>0:
				for j in bows:
					var p := a.lerp(b,(j+.5)/bows)
					_bow(p,u,n,y,1.38 if bows==3 else 1.03,stone)
		_rib(a,b,hi-.56,hi,.36,IVORY)


func _bow(p: Vector2,u: Vector2,n: Vector2,y: float,r: float,stone: Color) -> void:
	var prev := p-u*r+n*.21
	for j in range(1,5):
		var a := j*PI*.25
		var next := p-u*r*cos(a)+n*(.21+.79*sin(a))
		for strip: Array in [[.0,.35,stone],[.35,.88,GRILL],[.88,.99,FRAME]]:
			_quad(_xyz(prev,y+strip[0]),_xyz(prev,y+strip[1]),_xyz(next,y+strip[1]),_xyz(next,y+strip[0]),strip[2])
		_quad(_xyz(prev,y+.11),_xyz(next,y+.11),_xyz(next-n*.94,y+.11),_xyz(prev-n*.94,y+.11),SOFFIT)
		prev=next


func _amizade(ring: PackedVector2Array,y: float,hi: float) -> void:
	# 880A–908A. Centaline's plans number the first residential floor
	# 4 and the last 19. Keep the arcade's square stone columns open.
	var a := ring[0]
	var b := ring[1]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	const DEPTH := 3.63
	_arcade(ring,0,y,12.44,DEPTH,SAND,true,true)
	_shop_row(a,b,y,DEPTH,[BAND,GRILL,BAND,RECESS,RECESS,BAND,GRILL,BAND],MARBLE,true)
	_foyer((a+b)*.5-n*DEPTH,u,n,y)
	_parking(a,b,y+5.52,y+11.97,3,SAND)
	_parking(b,ring[2],y+5.52,y+11.97,3,SAND)
	_homes(ring,[0,1,3],y+12.44,hi,16,Color("d7bfb3",.795),6)
	# OSM 330914461, 1046536579 and 9624032312. One flight and
	# one accessible lift on this side, not a pair of vaults.
	_walk(-28.04,10.47,-286.39,-282.28,y)
	_walk(-28.04,10.47,-279.38,-278.19,y)
	_walk(-28.04,-15.92,-282.28,-279.38,y)
	_walk(-2.77,10.47,-282.28,-279.38,y)
	_tunnel(Vector2(-15.92,-280.83),Vector2(-2.77,-280.83),y)
	_lift(Vector2(8.37,-280.84),Vector2.RIGHT,y)
	# Light mosaic bands in the darker tiled walk, in line with the
	# arcade columns. The lift and stairs have separate landings.
	_beam(Vector2(-28.,-283.47),Vector2(10.45,-283.47),y+.063,y+.063,.48,.011,LIGHT_TILE)
	for x: float in [-26.83,-17.24,.86,6.25]:
		_beam(Vector2(x,-286.32),Vector2(x,-277.68),y+.068,y+.068,.43,.022,LIGHT_TILE)
	_beam(Vector2(-28.04,-286.39),Vector2(10.47,-286.39),y-1.68,y-1.68,.22,1.79,MARBLE)


func _san_on(ring: PackedVector2Array,y: float) -> void:
	var a := ring[1]
	var b := ring[2]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	_arcade(ring,1,y,SAN_ON,3.19,WASH,true)
	# The street photograph shows arched lower openings and circular
	# vents split horizontally. Both rows sit below the residential bays.
	var span := a.distance_to(b)/6.
	for j in 6:
		var p := a+u*(j+.5)*span
		_window(p-u*span*.5-n*3.19,p+u*span*.5-n*3.19,y,WASH,GRILL if j!=0 else BAND)
		_portal(p,u,n,y,span*.5)
		_oculus(p,u,n,y+10.22,span*.404)
	_parking(a,b,y+13.34,y+18.41,2,WASH)
	_parking(ring[0],a,y+5.48,y+18.41,4,WASH)
	_parking(ring[5],ring[0],y+5.48,y+18.41,4,WASH)
	# OSM 500020078 and 4911858011. The surface stair mouth faces
	# the short connection to 408278883, at the east end of the roof.
	_walk(21.87,51.17,-318.06,-314.19,y)
	_walk(21.87,51.17,-311.29,-310.08,y)
	_walk(21.87,28.73,-314.19,-311.29,y)
	_walk(49.38,51.17,-314.19,-311.29,y)
	_tunnel(Vector2(49.38,-312.74),Vector2(28.73,-312.74),y)
	_lift(Vector2(25.09,-312.74),Vector2.LEFT,y)
	_side_lane(17.27,56.61,-307.94,22.15,y)
	# Covered north-south passage (347579685) beside San On.
	_walk(51.16,54.03,-346.8,-310.08,y)
	_beam(Vector2(52.51,-338.1),Vector2(52.51,-315.08),y+3.21,y+3.21,2.68,.21,CEILING)
	for i in 6:
		var p := Vector2(52.51,-338.02+4.57*i)
		for side: float in [-1.,1.]:
			_post(p+Vector2(side*1.19,0),y+.06,y+3.21,.093,DARK_ALLOY)
		_box(p,1.18,.19,y+3.15,y+3.22,SIGN_LAMP)


func _portal(p: Vector2,u: Vector2,n: Vector2,y: float,half: float) -> void:
	var r := half-.35
	var head := y+3.29
	for side: float in [-1.,1.]:
		var k := p+u*(r+.17)*side
		_beam(k-n*.54,k+n*.05,y,y,.346,3.30,WASH)
	for i in 10:
		var a := Vector2.from_angle(PI*i*.1)
		var b := Vector2.from_angle(PI*(i+1)*.1)
		var l := _xyz(p+u*r*a.x+n*.05,head+r*a.y)
		var m := _xyz(p+u*r*b.x+n*.05,head+r*b.y)
		var high := y+5.57
		_quad(l,m,Vector3(m.x,high,m.z),Vector3(l.x,high,l.z),WASH)
		_quad(l,l-_xyz(n*.6,0),m-_xyz(n*.6,0),m,SOFFIT)
	for side: float in [-1.,1.]:
		var next := p+u*(r+.17)*side
		_beam(next-n*.54,next+n*.05,head,head,.346,2.28,WASH)


func _oculus(p: Vector2,u: Vector2,n: Vector2,y: float,r: float) -> void:
	var centre := _xyz(p+n*.106,y)
	for i in 20:
		var a := i*TAU/20.
		var b := (i+1)*TAU/20.
		var x := _xyz(u*cos(a),sin(a))*r
		var z := _xyz(u*cos(b),sin(b))*r
		st.set_normal(_xyz(n,0))
		st.set_color(RECESS)
		for pt: Vector3 in [centre,centre+x,centre+z]:
			st.add_vertex(pt)
		var rim := centre+_xyz(n*.17,0)
		_quad(centre+x,rim+x,rim+z,centre+z,SOFFIT)
		_quad(rim+x,rim+x*1.085,rim+z*1.085,rim+z,WASH)
	_rib(p-u*(r+.07),p+u*(r+.07),y-.43,y+.43,.31,WASH)


const GRANITE_LIP := Color("948d80",.795)
const PUMP_YELLOW := Color("f5ad1a",.819)
const PUMP_RED := Color("c93e25")


func _marina(ring: PackedVector2Array,y: float,hi: float) -> void:
	# Marina Gardens fuel station, OSM node 4833006785. The pumps
	# occupy the ground-floor recess, not a separate road-side canopy.
	var a := ring[0]
	var b := ring[1]
	var n := Vector2(0,-1)
	const DEPTH := 7.28
	_arcade(ring,0,y,12.8,DEPTH,RENDER)
	var end := a+Vector2(24.35,0)
	_shop_row(end,b,y,DEPTH,[BAND,GRILL,JADE,BAND],RENDER)
	_rib(a,end,y+4.72,y+5.88,.71,IVORY)
	_rib(a,end,y+4.97,y+5.45,.75,PUMP_YELLOW)
	_rib(a,end,y+4.81,y+4.98,.78,PUMP_RED)
	_rib(a-n*DEPTH,end-n*DEPTH,y+.18,y+4.16,.14,RECESS)
	for j in 3:
		var p := Vector2(-77.12+7.75*j,-275.82)
		_box(p,3.28,1.19,y+.05,y+.24,GRANITE_LIP)
		_box(p,1.31,.83,y+.23,y+1.92,IVORY)
		_box(p+n*.43,1.17,.06,y+.29,y+.79,PUMP_YELLOW)
		_box(p+n*.44,1.08,.08,y+.85,y+1.71,RECESS)
		var column := p+Vector2(1.12,0)
		_box(column,.64,.69,y+.24,y+4.89,RENDER)
		_box(column,.71,.76,y+.30,y+1.66,PUMP_RED)
		_ceiling_panel(p,2.29,1.21,y+4.73,y+4.88)
		for side: float in [-1.,1.]:
			var fuel := p+Vector2(.55*side,-.52)
			var loop := fuel+Vector2(.44*side,0)
			writer._tube(st,_xyz(fuel,y+1.64),_xyz(loop,y+.52),.042,DARK)
			writer._tube(st,_xyz(loop,y+.52),_xyz(fuel,y+.83),.042,DARK)
	_parking(a,b,y+5.93,y+12.36,2,WASH)
	_station_floor(y)
	_parking(b,ring[2],y+5.89,y+12.36,2,WASH)
	_homes(ring,[0,1,3],y+12.8,hi,16,RENDER,0)


func _tsung_jyu(ring: PackedVector2Array,y: float,hi: float) -> void:
	# Pull the east trim inside the parking break on the PJ side. The
	# raw corner sits eleven cm inside the shared service forecourt.
	ring=ring.duplicate()
	ring[0].x=-73.36
	# Street-level addresses run west past the coffee shop and corner
	# market. Both are recessed behind the continuous colonnade.
	var a := ring[0]
	var b := ring[1]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	const DEPTH := 3.35
	_arcade(ring,0,y,13.16,DEPTH,PIER,true)
	_walk(-107.15,-72.94,-312.29,-310.47,y)
	_shop_row(a,b,y,DEPTH,[BAND,GRILL,CHANNEL,GRILL,JADE,JADE,CINNABAR],PIER)
	_raised_letters(a+11.47*u+n*(.32-DEPTH),n,y+3.62,4.35,.57,.12,"GOTA COFFEE",NIGHT_GOLD,600,DARK_ALLOY)
	_raised_letters(a+23.34*u+n*(.31-DEPTH),n,y+3.62,3.26,.62,.11,"JV Mart",IVORY,700,DARK_ALLOY)
	_parking(a,b,y+5.53,y+12.74,3,PIER)
	for i in [3,1]:
		var start := ring[i]
		var end := ring[(i+1)%ring.size()]
		_parking(start,end,y+5.56,y+12.74,3,PIER)
		_rib(start,end,y+4.71,y+5.5,.28,SAND)
		for j in 11:
			var p := start.lerp(end,j/11.)
			var q := start.lerp(end,(j+1)/11.)
			_window(p,q,y,PIER,GRILL)
	_homes(ring,[0,3,1],y+13.16,hi,16,WASH,0)
	# Road 408278888 and pedestrian cross passage 782437199 run
	# between Tsung Jyu and Chong Fu. Keep the PJ driveway free.
	_side_lane(-145.71,-72.94,-308.4,-143.57,y-.04)
	_walk(-114.88,-107.18,-381.21,-310.47,y-.03)
	_beam(Vector2(-110.86,-311.),Vector2(-111.08,-381.16),y+.04,y+.04,.72,.019,LIGHT_TILE)
	_post(Vector2(-110.87,-310.62),y+.034,y+.9,.097,DARK_ALLOY)
	_post(Vector2(-110.87,-310.62),y+.72,y+.82,.102,IVORY)


func _chong_fu(ring: PackedVector2Array,y: float) -> void:
	var a := ring[2]
	var b := ring[3]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	const DEPTH := 3.52
	_arcade(ring,2,y,CHONG_FU,DEPTH,SAND,true)
	_walk(-142.52,-114.9,-312.16,-310.47,y)
	var navy := Color("26394d")
	_shop_row(a,b,y,DEPTH,[GRILL,CINNABAR,BAND,navy,navy],SAND)
	# The blue bank fascia is on the front at 715–719. Keep its sign
	# proportionate to a single storey and behind the column line.
	var face := a+19.27*u-n*DEPTH
	_raised_letters(face+n*.31,n,y+3.56,3.88,.458,.108,"大西洋銀行",WHITE,680,ALLOY)
	_passage(writer.road[646][1]-.03)
	_parking(a,b,y+5.59,y+12.18,3,SAND)
	for i in [1,3]:
		var start := ring[i]
		var end := ring[(i+1)%ring.size()]
		var dir := start.direction_to(end)
		var normal := Vector2(dir.y,-dir.x)
		var inset := 4.39 if i==1 else .4
		if i!=1:
			end-=dir*inset
		else:
			start+=dir*.25
			end-=dir*inset
		_parking(start,end,y+5.59,y+12.18,3,SAND)
		var colours := [BAND,CINNABAR,GRILL,JADE,PIER,BAND]
		for j in 13:
			var p := start.lerp(end,j/13.)
			var q := start.lerp(end,(j+1)/13.)
			_window(p,q,y,SAND,colours[(j+2*i)%colours.size()])
			var blade := p+dir*.48
			_rib(blade,blade+dir*.27,y+.18,y+4.99,.49,PIER)
			if j%3==1:
				_beam(blade+normal*.29,blade+normal*1.28,y+2.15,y+2.15,.24,2.34,CINNABAR)
		_rib(start,end,y+4.73,y+5.51,.56,SAND)


# Match the dark grit and pale inlaid bands of the square-tiled pavements.
func _walk(x0: float,x1: float,z0: float,z1: float,y: float) -> void:
	_box(Vector2(x0+x1,z0+z1)*.5,x1-x0,z1-z0,y-1.84,y+.062,TILE)


func _foyer(mid: Vector2,u: Vector2,n: Vector2,y: float) -> void:
	# The residential entrance is set between two solid display bays.
	# Glass doors stand open in the return, ahead of a second inner wall.
	_beam(mid-u*4.79+n*.12,mid+u*4.79+n*.12,y+3.21,y+3.21,.72,1.63,MARBLE)
	_beam(mid-u*2.34-n*1.08,mid+u*2.34-n*1.08,y+3.255,y+3.255,2.18,.14,CEILING)
	_beam(mid-u*2.29-n*1.08,mid+u*2.29-n*1.08,y-1.84,y-1.84,2.23,2.08,CEILING)
	_beam(mid-u*2.34+n*.81,mid+u*2.34+n*.81,y+.05,y+.05,1.67,.096,DARK_ALLOY)
	_beam(mid-u*2.34+n*.47,mid+u*2.34+n*.47,y+.146,y+.146,.94,.096,CEILING)
	_rib(mid-u*2.28-n*2.16,mid+u*2.28-n*2.16,y+.24,y+3.23,.071,SHOP)
	_rib(mid-u*2.31+n*.49,mid+u*2.31+n*.49,y+3.17,y+3.90,.13,DARK_ALLOY)
	_raised_letters(mid+n*.714,n,y+3.53,3.59,.48,.102,"友誼大廈",SIGN_LAMP,655,BRONZE)
	for side: float in [-1.,1.]:
		var pier := mid+u*side*2.44
		var wall := mid+u*side*3.62
		_rib(wall-u*1.16,wall+u*1.16,y+.05,y+3.22,.19,MARBLE)
		_rib(wall-u*.81,wall+u*.81,y+.82,y+2.53,.25,DARK_ALLOY)
		_rib(wall-u*.72,wall+u*.72,y+.92,y+2.43,.28,SHOP)
		_rib(wall-u*.81,wall+u*.81,y+2.86,y+3.14,.23,DARK_ALLOY)
		_beam(pier+n*.26,pier-n*2.11,y+.05,y+.05,.36,3.22,MARBLE)
		_beam(pier+n*.32,pier-n*.28,y+.05,y+.05,.44,.41,DARK_ALLOY)
		var door := mid+u*side*1.71
		var inner := door-u*side*.53-n*1.10
		_beam(door-u*side*.54,door+u*side*.54,y+.24,y+.24,.083,2.99,Color("28393d",.95))
		_beam(door-u*side*.54,inner,y+.24,y+.24,.078,2.99,SHOP)
		_beam(inner,inner+u*side*.07,y+.24,y+.24,.116,2.99,ALLOY)
		_post(inner+n*.15-u*side*.07,y+1.06,y+1.87,.038,ALLOY)
		_beam(mid+u*side*.74-n*1.48,mid+u*side*.74-n*.41,y+3.21,y+3.21,.14,.06,SIGN_LAMP)
		# Shallow coffer in the ceiling between the two outer columns.
		_beam(pier+n*.21,pier+n*3.07,y+4.58,y+4.58,.33,.36,MARBLE)
		_beam(wall+n*.87,wall+n*2.06,y+4.79,y+4.79,.21,.12,SIGN_LAMP)
	_beam(mid-u*4.79+n*2.86,mid+u*4.79+n*2.86,y+4.54,y+4.54,.32,.39,MARBLE)


func _tunnel(a: Vector2,b: Vector2,y: float) -> void:
	# a is the top landing. Thin steel arcs and a reflective crown let
	# the actual stair and sloping handrails show through the open sides.
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var span := a.distance_to(b)
	var ribs := ceili(span/1.54)
	var along := _xyz(b-a,0.)
	var floor_y := y+.066
	_beam(a,b,y-1.67,y-1.67,2.89,.57,RECESS)
	for j in 8:
		var p := a+u*(.34*j)
		var h := floor_y-j*.14
		_beam(p,p+u*.34,h-.18,h-.18,2.49,.18,MARBLE)
		_beam(p,p+u*.051,h,h,2.49,.013,SAFETY if j==0 else ALLOY)
	for side: float in [-1.,1.]:
		var end := n*(side*1.345)
		var rail := n*(side*1.04)
		_beam(a+end,b+end,y-1.4,y-1.4,.21,1.88,MARBLE)
		_beam(a+end,b+end,y+.47,y+.47,.23,.073,ALLOY)
		_beam(a+end,b+end,y+.95,y+.95,.075,.076,DARK_ALLOY)
		_beam(a+rail,b+rail,y+.81,y+.81,.063,.067,ALLOY)
		_beam(a+rail,a+u*2.72+rail,y+.92,y-.20,.079,.073,ALLOY)
		for j in ribs+1:
			var p := a.lerp(b,float(j)/ribs)+end
			_post(p,y+.52,y+1.05,.05,ALLOY)
		for j in 3:
			var p := a+rail+u*(j*1.36)
			_post(p,y+.056-j*.56,y+.92-j*.56,.047,ALLOY)
	for i in 12:
		var p := Vector2.from_angle(i*PI/12.)
		var q := Vector2.from_angle((i+1)*PI/12.)
		var start := _xyz(a+n*p.x*1.36,y+1.02+p.y*1.53)
		var end := _xyz(a+n*q.x*1.36,y+1.02+q.y*1.53)
		if i>=2 and i<=9:
			_quad(start,end,end+along,start+along,GLASS_ROOF)
		for j in ribs+1:
			var v := along*(float(j)/ribs)
			if j==0 or j==ribs:
				writer._tube(st,start+v,end+v,.062,ALLOY)
			else:
				var w := _xyz(u*.028,0.)
				_quad(start+v-w,end+v-w,end+v+w,start+v+w,ALLOY)
		if i==2 or i==10:
			writer._tube(st,start,start+along,.048,ALLOY)
			writer._tube(st,start-Vector3.UP*.067,start+along-Vector3.UP*.067,.029,SIGN_LAMP)
	_beam(b-n*1.41,b+n*1.41,y-1.43,y-1.43,.11,2.47,MARBLE)


# The mapped lifts extend the ends of the passage by approximately
# 3.64 m underground. Only their surface enclosures are visible here.
func _lift(c: Vector2,n: Vector2,y: float) -> void:
	var u := Vector2(-n.y,n.x)
	var edge := c+n*1.14
	_box(c,2.32,2.50,y+.06,y+3.39,Color("334448",.95))
	_box(c,2.46,2.65,y+.059,y+.37,MARBLE)
	_box(c,2.53,2.72,y+3.31,y+3.51,DARK_ALLOY)
	_box(c,2.58,2.77,y+3.5,y+3.61,ALLOY)
	for side: float in [-1.,1.]:
		var line := c+u*1.25*side
		for j in 3:
			var p := line+n*(j-1)*1.11
			_box(p,.116,.116,y+.34,y+3.41,ALLOY)
		for h: float in [1.21,2.39,3.09]:
			_beam(line-n*1.19,line+n*1.19,y+h,y+h,.095,.063,ALLOY)
		var jamb := edge+u*.82*side
		_beam(jamb-n*.07,jamb+n*.23,y+.06,y+.06,.25,2.62,ALLOY)
		var leaf := edge+u*.353*side+n*.125
		_beam(leaf-u*.34,leaf+u*.34,y+.074,y+.074,.042,2.29,Color("859397",.652))
		_beam(leaf-u*.23+n*.026,leaf+u*.23+n*.026,y+.80,y+.80,.023,1.25,Color("334646",.95))
	_beam(edge-u*1.03,edge+u*1.03,y+2.36,y+2.36,.52,.39,DARK_ALLOY)
	_beam(edge-u*.23+n*.29,edge+u*.23+n*.29,y+2.48,y+2.48,.04,.14,SIGN_LAMP)
	_beam(edge-u*1.37+n*.39,edge+u*1.37+n*.39,y+2.79,y+2.79,1.32,.15,ALLOY)
	_beam(edge-u*.84+n*.81,edge+u*.84+n*.81,y+2.74,y+2.74,.11,.055,SIGN_LAMP)
	_beam(edge+n*.08,edge+n*1.53,y+.061,y+.061,1.78,.018,LIGHT_TILE)


func _side_lane(x0: float,x1: float,z: float,crossing: float,y: float) -> void:
	var start := Vector2(x0,z)
	var end := Vector2(x1,z)
	_beam(start,end,y-1.87,y-1.87,4.02,1.865,ROADWAY)
	for side: float in [-1.,1.]:
		var rim := Vector2(0,side*2.045)
		_beam(start+rim,end+rim,y-1.60,y-1.60,.186,1.69,MARBLE)
		var paint := Vector2(0,side*1.809)
		_beam(start+paint,end+paint,y,y,.098,.014,SAFETY)
	# Crossing nodes 9624032314 and 11417755388. The paint stays
	# entirely on the service streets behind the circuit barriers.
	for j in 6:
		var p := Vector2(crossing,z+(j-2.5)*.59)
		_beam(p-Vector2(1.11,0),p+Vector2(1.11,0),y+.008,y+.008,.31,.014,IVORY)
	if x0>0.:
		_beam(Vector2(x1-.26,z-1.73),Vector2(x1-.26,z+1.73),y+.002,y+.002,.27,.014,IVORY)


func _station_floor(y: float) -> void:
	# Recessed station at Marina Gardens, 4833006785. Retain the clear
	# garage apron, kerb breaks, pump islands and recessed drainage.
	_box(Vector2(-68.44,-280.29),24.32,13.48,y+.049,y+.077,Color("938e80",.692))
	for x: float in [-80.42,-56.54]:
		_box(Vector2(x,-281.19),.31,11.53,y+.055,y+.23,MARBLE)
	for z: float in [-285.73,-279.59]:
		_box(Vector2(-68.44,z),23.37,.29,y+.075,y+.096,DARK_ALLOY)
		for i in 21:
			_box(Vector2(-79.65+1.12*i,z),.047,.29,y+.095,y+.107,ALLOY)
	for j in 3:
		var p := Vector2(-77.12+7.75*j,-275.82)
		for side: float in [-1.,1.]:
			var at := p+Vector2(1.56*side,0.)
			_beam(at,at-Vector2(0,9.66),y+.079,y+.079,.116,.015,IVORY)
			_post(at,y+.22,y+1.02,.074,PUMP_RED)
			_post(at,y+.77,y+.93,.079,IVORY)
		for k in 4:
			var face := p+Vector2((k-1.5)*.246,-.521)
			_box(face,.143,.086,y+.87,y+1.42,DARK_ALLOY)
			_box(face-Vector2(0,.052),.076,.072,y+1.04,y+1.33,PUMP_RED if k==0 else JADE if k==1 else GUNMETAL_PUMP)
		_box(p-Vector2(0,.52),1.01,.064,y+1.46,y+1.63,SIGN_LAMP)
		_ceiling_panel(p-Vector2(0,3.59),2.07,.31,y+4.76,y+4.87)


# Looking past the blue bank fascia towards the inner shops. The
# documented passage has projecting blades and trellised planters.
func _passage(y: float) -> void:
	# Each side is separate from the central strip of the foot street.
	for i in 5:
		var z := -315.87-i*7.56
		var x := -114.11 if i%2==0 else -107.85
		var face := 1. if i%2==0 else -1.
		var p := Vector2(x,z)
		_box(p,1.15,2.07,y+.045,y+.36,Color("8f5744",.632))
		_box(p,1.19,2.13,y+.36,y+.43,Color("b38465",.632))
		_box(p,1.02,1.96,y+.43,y+.45,Color("35362f"))
		_post(p,y+.44,y+4.72,.115,DARK_ALLOY)
		for j in 3:
			var h := y+.76+j*1.22
			_beam(p-Vector2(0,.49),p+Vector2(0,.49),h,h,.062,.047,DARK_ALLOY)
		# Small climbing leaves stand clear of the pole and cast a
		# broken silhouette, without a new transparent material.
		for j in 17:
			var t := TAU*j*.382
			var at := p+Vector2.from_angle(t)*.23
			var h := y+.49+j*.216
			var stem := _xyz(at,h)
			var out := _xyz(Vector2.from_angle(t),0.)
			var side := out.cross(Vector3.UP)
			var leaf := stem+out*.265+Vector3.UP*.153
			var green := Color("54693d") if j%2 else Color("3d593d")
			_quad(stem,leaf-side*.12,leaf+out*.215,leaf+side*.12,green)
			_quad(stem,leaf+side*.12,leaf+out*.215,leaf-side*.12,green.darkened(.24))
		var offset := Vector2(face*.84,0)
		_beam(p,p+offset,y+4.53,y+4.53,.103,.091,ALLOY)
		_beam(p+offset*.21,p+offset,y+2.36,y+2.36,.191,2.09,Color("96382b") if i%2==0 else Color("aa7834"))
		_beam(p+offset*.18,p+offset*1.04,y+4.4,y+4.4,.24,.08,SIGN_LAMP)
	# Light and dark bands at the terraced entrances carry across to
	# the opposite shops. The middle stays free for pedestrians.
	for i in 8:
		var z := -313.76-i*4.76
		_beam(Vector2(-114.84,z),Vector2(-107.21,z),y+.064,y+.064,.45,.017,LIGHT_TILE)
