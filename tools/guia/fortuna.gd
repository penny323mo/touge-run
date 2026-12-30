extends "res://tools/guia/hill_mesh.gd"
## Two distinct buildings behind the Kam flats. Rua de Foshan faces the
## course. The much more distant Highfield facade is the residential rear.
## Metres above each parcel foot. The hotel levels are fitted to views 02/04.
const DECK := 37.32
const SETBACK := .84
const PORCELAIN_TAG := 154.1/255.
const PLASTER := Color("c9c4b8",.795)
const CUT_STONE := Color("b4a68e",.795)
const GRANITE := Color("957666",.795)
const REVEAL := Color("968e81")
const FAIENCE := Color("c0beb5",PORCELAIN_TAG)
const CELADON := Color("718e80",PORCELAIN_TAG)
const HOTEL_ROWS := [40.10,42.48,44.93,47.46,50.34,53.16,55.78,58.44,61.19,64.07]
const LINEN: Array[Color] = [
	Color("474846",.86),Color("333638",.86),Color("776f63",.86),
	Color("4e504f",.86),Color("3a3937",.86),Color("67665f",.86),
	Color("24292b",.86),Color("575859",.86),Color("303436",.86)
]


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	match id:
		347053192:
			st=batch
			_fortuna(ring,base,roof)
		377733288:
			st=batch
			_highfield(ring,base,roof)
		_:
			return false
	return true


func _wall(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(b,lo),_xyz(b,hi),_xyz(a,hi),paint)


func _lid(ring: PackedVector2Array,y: float) -> void:
	st.set_normal(Vector3.UP)
	st.set_color(Color("887f75"))
	for i in Geometry2D.triangulate_polygon(ring):
		st.set_uv(ring[i])
		st.add_vertex(_xyz(ring[i],y))


# Intersect adjacent parallel edges. A radial shrink would distort the
# two re-entrant courts on the north and south faces of the hotel.
func _offset(ring: PackedVector2Array,d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in ring.size():
		var a := ring[i-1].direction_to(ring[i])
		var b := ring[i].direction_to(ring[(i+1)%ring.size()])
		var m := (a+b)*(d/(1.+a.dot(b)))
		out.append(ring[i]+Vector2(m.y,-m.x))
	return out


# One mitred cornice round the whole shell, without overlapping end caps.
func _course(ring: PackedVector2Array,lo: float,hi: float,d: float,paint: Color) -> void:
	var outer := _offset(ring,d)
	for i in ring.size():
		var j := (i+1)%ring.size()
		var a := ring[i]
		var b := ring[j]
		var p := outer[i]
		var q := outer[j]
		_wall(p,q,lo,hi,paint)
		_quad(_xyz(p,hi),_xyz(q,hi),_xyz(b,hi),_xyz(a,hi),paint)
		_quad(_xyz(a,lo),_xyz(b,lo),_xyz(q,lo),_xyz(p,lo),paint.darkened(.34))


# The left and right panes retain one UV cell, so the night occupancy
# is shared across the sash. The wall ends exactly at the jambs.
func _window(a: Vector2,b: Vector2,lo: float,hi: float,row: int,mark: int,depth: float,sash: bool) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var p := a-n*depth
	var q := b-n*depth
	if depth>0.:
		_wall(a,p,lo,hi,REVEAL)
		_wall(q,b,lo,hi,REVEAL)
		_quad(_xyz(a,lo),_xyz(b,lo),_xyz(q,lo),_xyz(p,lo),CUT_STONE)
		_quad(_xyz(p,hi),_xyz(q,hi),_xyz(b,hi),_xyz(a,hi),Color("615d57"))
	var tint := LINEN[mark%LINEN.size()]
	var seed_x := posmod(roundi(a.x*2.+a.y*3.),83)
	var split := .32 if mark%3==0 else .66
	var mid := p.lerp(q,split)
	if sash:
		_wall(mid-u*.048,mid+u*.048,lo,hi,Color("c0bdb1"))
	st.set_normal(_xyz(n,0.))
	for i in (2 if sash else 1):
		var left := p if i==0 else mid+u*.048
		var right := q if i==1 or not sash else mid-u*.048
		var finish := Color("827e72",.86) if i==1 and mark%4==2 else tint
		for k: int in [0,1,2,2,1,3]:
			var pos := left if k%2==0 else right
			var uv := (pos-p).dot(u)/p.distance_to(q)
			st.set_uv(Vector2(seed_x+uv,row+(1 if k<2 else 0)))
			st.set_color(finish if k<2 else finish.darkened(.27))
			st.add_vertex(_xyz(pos,lo if k<2 else hi))


# Each opening replaces part of the solid wall. Secondary elevations
# retain their bay spacing but need no individual deep reveals.
func _row(a: Vector2,b: Vector2,lo: float,hi: float,count: int,row: int,paint: Color,detail: bool) -> void:
	var prev := a
	var margin := .135 if row!=4 else .091
	for j in count:
		var p := a.lerp(b,(j+margin)/count)
		var q := a.lerp(b,(j+1.-margin)/count)
		var mark := (17*j+row*11+j*row*3+7)%43
		_wall(prev,p,lo,hi,paint)
		_window(p,q,lo,hi,row,mark,.22 if detail else 0.,detail)
		prev=q
	_wall(prev,b,lo,hi,paint)


func _fortuna(ring: PackedVector2Array,base: float,roof: float) -> void:
	var top := _offset(ring,-SETBACK)
	var deck := base+DECK
	for i in ring.size():
		var j := (i+1)%ring.size()
		var a := ring[i]
		var b := ring[j]
		var p := top[i]
		var q := top[j]
		var u := p.direction_to(q)
		var n := Vector2(u.y,-u.x)
		var foshan := n.y>.94 and p.distance_to(q)>24.
		var cantao := n.x>.94 and p.x>-544. and p.distance_to(q)>4.
		_podium(a,b,base,foshan,cantao)
		_quad(_xyz(a,deck),_xyz(b,deck),_xyz(q,deck),_xyz(p,deck),CUT_STONE)
		if foshan or cantao:
			_balusters(a,b,deck)
		var span := p.distance_to(q)
		var paint := PLASTER if foshan or cantao else Color("b8b3a9",.795)
		if span<4.2:
			_wall(p,q,deck,roof,paint)
			continue
		var count := maxi(1,roundi(span/3.5))
		var prev := deck
		for k in HOTEL_ROWS.size():
			var y: float = base+HOTEL_ROWS[k]
			var half := .76 if k!=4 else .83
			_wall(p,q,prev,y-half,paint)
			_row(p,q,y-half,y+half,count,k,paint,foshan or cantao)
			prev=y+half
		if span>14.:
			_wall(p,q,prev,roof-2.98,paint)
			for k in count:
				var start := p.lerp(q,float(k)/count)
				var end := p.lerp(q,(k+1.)/count)
				if k==0 or k==count-1:
					_wall(start,end,roof-2.98,roof-1.99,paint)
				else:
					var left := start.lerp(end,.21)
					var right := start.lerp(end,.79)
					_wall(start,left,roof-2.98,roof-1.99,paint)
					_wall(left,right,roof-2.98,roof-1.99,Color("302e2b"))
					_wall(right,end,roof-2.98,roof-1.99,paint)
			prev=roof-1.99
		_wall(p,q,prev,roof,paint)
	_lid(top,roof)
	_course(ring,deck-.41,deck,.32,CUT_STONE)
	_course(top,base+48.92,base+49.27,.39,CUT_STONE)
	_course(top,base+51.56,base+52.04,.64,PLASTER)
	_course(top,roof-4.94,roof-4.53,.46,CUT_STONE)
	_course(top,roof-.23,roof,.32,IVORY)


func _balusters(a: Vector2,b: Vector2,y: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var start := a+u*.16-n*.19
	var end := b-u*.16-n*.19
	var count := ceili(start.distance_to(end)/.79)
	_beam(start-u*.14,end+u*.14,y+.84,y+.84,.29,.145,IVORY)
	for k in count+1:
		var p := start.lerp(end,float(k)/count)
		var w := .132 if k%5==0 or k==count else .074
		_beam(p-u*w,p+u*w,y,y,w*2.,.84,PLASTER)


# The broad Foshan elevation is a side wall. Keep the entrance on the
# shorter Rua de Cantão return and leave the former casino signs off.
func _podium(a: Vector2,b: Vector2,base: float,foshan: bool,cantao: bool) -> void:
	var span := a.distance_to(b)
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var exposed := foshan or cantao
	var door := cantao and span>9.
	var spring := base+29.13
	if door:
		var p := a.lerp(b,.16)
		var q := a.lerp(b,.84)
		var soffit := base+4.59
		_wall(a,b,base-6.,base+.13,GRANITE)
		_wall(a,p,base+.13,soffit,GRANITE)
		_wall(q,b,base+.13,soffit,GRANITE)
		_wall(a,b,soffit,base+21.08,GRANITE)
		var r := p-n*.64
		var s := q-n*.64
		_wall(p,r,base+.13,soffit,CUT_STONE)
		_wall(s,q,base+.13,soffit,CUT_STONE)
		_wall(r,s,base+.13,soffit,LOBBY)
		_quad(_xyz(p,base+.13),_xyz(q,base+.13),_xyz(s,base+.13),_xyz(r,base+.13),CUT_STONE)
		_quad(_xyz(r,soffit),_xyz(s,soffit),_xyz(q,soffit),_xyz(p,soffit),GRANITE)
		for j in 3:
			var x := r.lerp(s,(j+1.)*.25)
			_rib(x-u*.084,x+u*.084,base+.13,soffit,.16,BRONZE)
		_rib(a,b,soffit,soffit+.43,.95,GRANITE)
		for j in 4:
			var x := p.lerp(q,(j+.5)/4.)+n*.48
			_lamp(x-u*.27,x+u*.27,soffit-.105,soffit-.105,.24,.105,DOWNLIGHT)
	else:
		_wall(a,b,base-6.,base+21.08,GRANITE if exposed else Color("a89483",.795))
	_wall(a,b,base+21.08,base+34.24,PLASTER)
	if span>5.:
		_row(a,b,base+34.24,base+36.31,maxi(1,roundi(span/3.66)),12,REVEAL,exposed)
	else:
		_wall(a,b,base+34.24,base+36.31,REVEAL)
	_wall(a,b,base+36.31,base+DECK,CUT_STONE)
	if not exposed:
		return
	_rib(a,b,base+6.41,base+6.96,.28,CUT_STONE)
	_rib(a,b,base+20.62,base+21.08,.43,CUT_STONE)
	_rib(a,b,base+32.71,base+33.12,.51,CUT_STONE)
	_rib(a+u*.16,b-u*.16,base+32.61,base+32.71,.32,Color("b57b43",.817))
	_rib(a+u*.19,b-u*.19,base+20.49,base+20.62,.28,Color("9d6735",.817))
	var start := a+u*.34
	var end := b-u*.34
	var count := maxi(1,roundi(start.distance_to(end)/5.7))
	var half := start.distance_to(end)/count*.5
	for j in count+1:
		var p := start.lerp(end,float(j)/count)
		_rib(p-u*.27,p+u*.27,base+6.96,base+20.62,.15,CUT_STONE)
		_rib(p-u*.18,p+u*.18,base+21.08,spring-.24,.24,IVORY)
		_rib(p-u*.31,p+u*.31,spring-.24,spring,.33,CUT_STONE)
		if j<count:
			_blind_arch(p+u*half,u,n,spring,half)


func _blind_arch(c: Vector2,u: Vector2,n: Vector2,y: float,r: float) -> void:
	var inner := _xyz(c-u*(r-.29),y)
	var outer := _xyz(c-u*(r-.035),y)
	var d := _xyz(n*.23,0.)
	for i in range(1,7):
		var angle := PI*(i/6.-.5)
		var p := _xyz(c+u*((r-.29)*sin(angle)),y+2.34*cos(angle))
		var q := _xyz(c+u*((r-.035)*sin(angle)),y+2.63*cos(angle))
		_quad(inner+d,p+d,q+d,outer+d,IVORY)
		_quad(inner,p,p+d,inner+d,REVEAL)
		_quad(outer+d,q+d,q,outer,CUT_STONE)
		inner=p
		outer=q


# The rear layout is inferred from the scale of the flats on the other
# side. Project the enclosed galleries, leaving narrow service windows in
# the wall between them. Keep both side elevations quieter at race distance.
func _highfield(ring: PackedVector2Array,base: float,roof: float) -> void:
	var first := base+4.62
	var finish := roof-1.29
	var floors := 19
	var step := (finish-first)/floors
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var broad := a.distance_to(b)>35.
		var rear := n.y>.91
		var bays := 10 if broad else 3
		var paint := FAIENCE if broad else Color("a8aaa1",PORCELAIN_TAG)
		_wall(a,b,base-6.,first,Color("8c8f84",.795))
		_rib(a,b,first-.34,first,.49,CELADON)
		for k in floors:
			var y := first+step*k
			var lo := y+1.01
			var hi := y+step-.48
			var prev := a
			_wall(a,b,y,lo,paint)
			_wall(a,b,hi,y+step,paint.darkened(.09))
			for j in bays:
				var jut := broad and j in [2,7]
				var margin := .066 if jut else (.33 if j in [3,6] else .18)
				var p := a.lerp(b,(j+margin)/bays)
				var q := a.lerp(b,(j+1.-margin)/bays)
				var mark := (13*j+7*k+3*j*k+i*5)%47
				_wall(prev,p,lo,hi,paint)
				if jut:
					_gallery(p,q,n,lo,hi,k,mark)
				else:
					var recess := rear and j in [3,6]
					_window(p,q,lo,hi,k,mark,.17 if recess else 0.,false)
					if rear and j in [1,4,5,8] and mark<17:
						_airbox(p.lerp(q,.72),u,n,y+.25,mark)
				prev=q
			_wall(prev,b,lo,hi,paint)
		_wall(a,b,finish,roof,paint)
	_lid(ring,roof)
	_course(ring,roof-.33,roof,.34,Color("a6a79b"))


func _gallery(p: Vector2,q: Vector2,n: Vector2,lo: float,hi: float,row: int,mark: int) -> void:
	var a := p+n*.76
	var b := q+n*.76
	var foot := lo-.81
	var paint := CELADON.darkened(.13 if mark%3==0 else 0.)
	_wall(p,a,foot,hi,FAIENCE)
	_wall(b,q,foot,hi,FAIENCE)
	_quad(_xyz(p,foot),_xyz(q,foot),_xyz(b,foot),_xyz(a,foot),Color("74796e"))
	_quad(_xyz(a,hi),_xyz(b,hi),_xyz(q,hi),_xyz(p,hi),FAIENCE)
	_wall(a,b,foot,lo,paint)
	_window(a,b,lo,hi,row,mark,0.,true)


func _airbox(c: Vector2,u: Vector2,n: Vector2,lo: float,mark: int) -> void:
	var a := c-u*.48
	var b := c+u*.48
	_rib(a,b,lo,lo+.61,.42,Color("b6b6aa") if mark%3 else Color("ddd7c6"))
	var face := c+n*.42+u*.09
	_rib(face-u*.27,face+u*.27,lo+.09,lo+.53,.048,Color("454b49"))
