extends "res://tools/guia/street_mesh.gd"
## Common details on Guia and the reservoir descent.
const PORCELAIN := Color("e5e1d5",.795)
const IVORY := Color("efead9")
const WEATHERED := Color("86847c",.795)
const CLAY := Color("b07556")
const JADE := Color("286253")
const MINT := Color("6eafa1")
const IRON := Color("263538")
const WHITE := Color("f2f0e8")
const AMBER := Color("ffb86a",.817)
const SHUTTER := Color("44545c")


func _post(p: Vector2,lo: float,hi: float,radius: float,paint: Color) -> void:
	writer._tube(st,_xyz(p,lo),_xyz(p,hi),radius,paint)


func _rail(a: Vector2,b: Vector2,y: float,h: float,pitch: float,paint: Color) -> void:
	var count := ceili(a.distance_to(b)/pitch)
	_beam(a,b,y+h-.082,y+h-.082,.12,.09,paint)
	_beam(a,b,y+.09,y+.09,.082,.063,paint)
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_post(p,y,y+h,.055 if i%4 else .084,paint)


# Stone voussoirs and a recessed dark opening. The pointed upper window
# at Casa Silva Mendes has a different profile to the lower round arch.
func _arch(p: Vector2,n: Vector2,base: float,head: float,r: float,rise: float,band: float,stone: Color,pointed := false) -> void:
	var u := Vector2(-n.y,n.x)
	_rib(p-u*r,p+u*r,base,head,.065,GLASS)
	for sign_x: float in [-1.,1.]:
		var q := p+sign_x*u*(r+band*.5)
		_rib(q-u*band*.5,q+u*band*.5,base-.12,head+.01,.24,stone)
		_rib(q-u*band*.71,q+u*band*.71,head-.10,head+.10,.32,stone)
	_rib(p-u*(r+band*1.48),p+u*(r+band*1.48),base-.17,base+.025,.32,stone)
	_rib(p-u*r,p+u*r,head-.08,head+.012,.084,IRON)
	var prev := Vector2(-1.,0.)
	for i in range(1,11):
		var angle := PI*i*.1
		var v := Vector2(-cos(angle),sin(angle))
		if pointed:
			var x := (i-5)*.2
			v = Vector2(x,sqrt(1.-absf(x))*(1.-.08*absf(x)))
		var a := _xyz(p+u*(prev.x*r),head+prev.y*rise)
		var b := _xyz(p+u*(v.x*r),head+v.y*rise)
		var front := _xyz(n,.0)
		var l := _xyz(p+u*prev.x*(r+band),head+prev.y*(rise+band))
		var m := _xyz(p+u*v.x*(r+band),head+v.y*(rise+band))
		_quad(a+front*.24,b+front*.24,m+front*.24,l+front*.24,stone)
		_quad(a+front*.065,b+front*.065,b+front*.24,a+front*.24,stone.darkened(.36))
		st.set_normal(front)
		st.set_color(GLASS)
		for corner: Vector3 in [_xyz(p,head),a,b]:
			st.add_vertex(corner+front*.065)
		prev=v


func _residence(ring: PackedVector2Array,faces: Array,base: float,roof: float,paint: Color,trim: Color,stack: int) -> void:
	var first := base+4.
	var floors := maxi(3,roundi((roof-first-.43)/3.24))
	var step := (roof-first-.43)/floors
	writer._block(st,ring,base-11,roof,paint)
	for side: int in faces:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var count := maxi(2,roundi(a.distance_to(b)/3.16))
		var span := a.distance_to(b)/count
		# The inclined road exposes a different floor at each end.
		# Group recessed openings round stairwells and service stacks.
		writer._rooms(st,a+n*.025,b+n*.025,first,roof-.43,count*2,floors,Color("294044"))
		_rib(a,b,base-3,first,.066,WEATHERED)
		for j in count+1:
			var p := a+u*(j*span)
			var w := .41 if j%stack==0 else .17
			_rib(p-u*w,p+u*w,first,roof,.36 if j%stack==0 else .145,trim if j%stack==0 else paint)
			if j<count:
				_rib(p+u*.23,p+u*(span-.23),base+.5,first-.32,.11,SHUTTER if j%3 else LOBBY)
		for i in floors:
			var y := first+step*i
			_rib(a,b,y,y+.89,.17,paint)
			_rib(a,b,y+.83,y+.97,.34,IVORY)
			_rib(a,b,y+step-.41,y+step,.19,paint)
			if i>4:
				continue
			for j in range(0,count,stack):
				var p := a+u*(j*span+.45)
				var end := p+u*(span-.82)
				_rib(p,end,y+.12,y+.32,.62,trim)
				_rib(p+n*.5,end+n*.5,y+.32,y+.88,.083,Color("647471"))
				_rib(p,end,y+1.03,y+1.11,.63,IVORY)
				if (i+2*j+side)%3==0:
					var pos := p+u*.15+n*.15
					_rib(pos,pos+u*.81,y+1.16,y+1.69,.34,Color("cbc7b4"))
					_rib(pos+u*.13,pos+u*.66,y+1.26,y+1.60,.35,METAL)
		_rib(a,b,roof-.56,roof+.14,.59,IVORY)


# Ramped parapet with a coping and occasional railing. The curb height
# is relative to the surveyed road, not sea level or parcel centroid.
func _verge(start: int,end: int,side: float,height: float,finish: float,rails: bool) -> void:
	for j in range(start,end,6):
		var s := mini(j+6,end)
		var a: Array=writer.road[j/2]
		var b: Array=writer.road[s/2]
		var offset := 1.36 if rails else 1.68
		var p: Vector2 = Vector2(a[0],a[2])+Vector2(cos(a[4]),-sin(a[4]))*(a[3]+offset)*side
		var q: Vector2 = Vector2(b[0],b[2])+Vector2(cos(b[4]),-sin(b[4]))*(b[3]+offset)*side
		var h: float = lerpf(height,finish,float(j-start)/(end-start))+a[1]
		var k: float = lerpf(height,finish,float(s-start)/(end-start))+b[1]
		var u := p.direction_to(q)
		var n := Vector2(-u.y,u.x)*side
		_beam(p-u*.094,q+u*.094,h-5.,k-5.,.67,5.,WEATHERED)
		_beam(p-u*.14,q+u*.14,h-.1,k-.1,.84,.21,IVORY)
		_beam(p-n*.83,q-n*.83,a[1]-.65,b[1]-.65,1.22,.63,Color("aca798"))
		if rails:
			for y: float in [.47,.75]:
				writer._tube(st,_xyz(p,h+y),_xyz(q,k+y),.065,JADE)
			for w in [0.,.5]:
				var t := lerpf(h,k,w)
				_post(p.lerp(q,w),t,t+.82,.084,JADE)
		else:
			_beam(p-u*.21-n*.28,p+u*.21-n*.28,h-3.46,h-3.46,.34,3.65,FACING)
