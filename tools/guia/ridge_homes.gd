extends "res://tools/guia/hill_mesh.gd"
## The west edge of Estrada de Cacilhas turns with the reservoir.
## Rings arrive in street order, with the driver's side already set
## behind the race fence. All mouldings stay within 1.15 m of the wall.
const BLUSH := Color("d5aa93",.795)
const CERAMIC := Color("d9d6cb",.795)
const PAVING := Color("aba69a",.795)
const RECESS := Color("273536")
const SAGE := Color("456f6a")
const INK := Color("29434e")
const BAY := Color("2d404a")
const FRAME := Color("b4bdb8")


func build(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> void:
	st=batch
	match id:
		734442882:
			_pump_house(ring,base)
		1258927031,1258927032,1258927033:
			var index := id-1258927031
			# Artist datum, original OSM number and uncertainty travel
			# together in frontages.json. Do not apply a second height cap.
			_baguio(ring,[4,5,1][index],base,roof,index)
		1258927034,1258927035:
			_ching_bik(ring,base,roof,id==1258927034)
		330083074:
			_ok_garden(ring,base,roof)


# A small inset panel, used for a recessed vent or a painted strip.
# Only the street face is needed. All exposed projections use solid ribs.
func _pane(a: Vector2,b: Vector2,y: float,h: float,depth: float,paint: Color) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)*depth
	_quad(_xyz(a+n,y),_xyz(b+n,y),_xyz(b+n,y+h),_xyz(a+n,y+h),paint)


func _pump_house(ring: PackedVector2Array,base: float) -> void:
	# F.S.M. The paired doors and mirrored stairs flank the rounded
	# projecting bay. A narrow plinth follows the natural rock cut.
	var a := ring[3]
	var b := ring[0]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := (a+b)*.5
	var half := a.distance_to(b)*.5
	var ochre := Color("e5bf7b")
	var pale := Color("e4ddd2")
	var turquoise := Color("398782")
	var trim := Color("567065")
	var sill := base+1.59
	var head := sill+2.86
	writer._block(st,ring,base-7.,sill,WEATHERED)
	writer._block(st,ring,sill,head+.65,ochre)
	_rib(a,b,head+.48,head+.65,.21,pale)
	_rib(a,b,head-.18,head,.31,pale)
	_rib(a,b,head-.26,head-.18,.29,trim)
	_rib(a,b,sill-.12,sill,.29,WEATHERED)
	# Along-wall stairs, descending towards each other.
	for side: float in [-1.,1.]:
		var d := c+u*side*2.02
		var panel := c+u*side*(half-.91)
		for j in 8:
			var t := .15+.241*j
			var m := c+u*(t*side)
			_rib(m-u*.122,m+u*.122,base-.72,base+.19*(j+1),1.1,PAVING)
			_rib(m-u*.12,m+u*.12,base+.19*(j+1)-.049,base+.19*(j+1),1.14,WEATHERED)
		_rib(d-u*.43,d+u*.43,base-1.,sill,1.06,WEATHERED)
		_rib(d-u*.49,d+u*.49,sill,head-.38,.05,pale)
		_rib(d-u*.41,d+u*.41,sill,head-.44,.085,turquoise)
		_rib(d-u*.37,d+u*.37,head-.64,head-.45,.097,RECESS)
		_rib(d-u*.28,d-u*.188,sill+.94,sill+1.16,.145,FRAME)
		_rib(panel-u*.62,panel+u*.62,sill+1.08,head-.4,.064,GLASS)
		_rib(panel-u*.68,panel+u*.68,sill+1.02,sill+1.13,.22,pale)
		for x: float in [-.595,0.,.595]:
			_rib(panel+u*(x-.04),panel+u*(x+.04),sill+1.09,head-.4,.094,turquoise)
		_rib(panel-u*.62,panel+u*.62,head-.82,head-.75,.11,turquoise)
	# Short curved cheeks with a wide flat centre for the louvred window.
	var contour := PackedVector2Array()
	for j in 5:
		var t := PI*.125*j
		contour.append(c-u*(.98+.58*cos(t))+n*(.17+.58*sin(t)))
	for j in 5:
		var t := PI*.125*j
		contour.append(c+u*(.98+.58*sin(t))+n*(.17+.58*cos(t)))
	contour.append(c+u*1.56-n*.028)
	contour.append(c-u*1.56-n*.028)
	writer._block(st,contour,sill,head+.87,ochre)
	for j in 9:
		var p := contour[j]
		var q := contour[j+1]
		_rib(p,q,sill+.97,sill+1.07,.088,pale)
		_rib(p,q,head-.28,head-.12,.126,pale)
		_rib(p,q,head+.73,head+.88,.085,pale)
	var w := c+n*.75
	_rib(w-u*.96,w+u*.96,sill+1.08,head-.39,.038,Color("426d73"))
	for j in 7:
		var s := w+u*(j-3)*.305
		_rib(s-u*.034,s+u*.034,sill+1.08,head-.39,.069,turquoise)
	for j in 8:
		_pane(w-u*.94,w+u*.94,sill+1.16+.158*j,.04,.054,METAL)
	writer._letter(st,c,n,head+.38,.775,"F S M",trim,1.12,1.01,400)


func _baguio(ring: PackedVector2Array,face: int,base: float,top: float,index: int) -> void:
	var a := ring[face]
	var b := ring[(face+1)%ring.size()]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var span := a.distance_to(b)
	var floor0 := base+4.15
	var body := BLUSH.lightened(index*.046)
	body.a=.795
	var band := Color("926c62")
	writer._block(st,ring,base-9.,top,body)
	_lobby(a,b,base,floor0,body,band,"碧 瑤 閣" if index==1 else "",index)
	# The large white three-sided reservoir windows and the narrower
	# kitchen stacks have different reveals, continuous up the façade.
	var pitch := (top-.66-floor0)/10.
	writer._rooms(st,a+n*.042,b+n*.042,floor0,top-.66,15,10,BAY)
	for level in 10:
		var y := floor0+level*pitch
		_rib(a,b,y,y+.7,.14,body)
		_rib(a,b,y+pitch-.29,y+pitch,.19,body)
		_rib(a,b,y+.65,y+.77,.25,IVORY)
	for j in 5:
		var p := a+u*(span*(j+.5)/5.)
		var radius := span*.084
		if j%2==0:
			_bay_windows(p,u,n,radius,floor0,pitch,10,body)
		else:
			for t: float in [-1.,1.]:
				var fin := p+u*t*(radius+.26)
				_rib(fin-u*.21,fin+u*.21,floor0,top,.47,body)
				_rib(fin-u*.048,fin+u*.048,floor0,top,.5,band)
			for k in 4:
				var y := floor0+pitch*k
				var x := p+u*(.62 if (k+j+index)%2 else -.67)
				_compressor(x,u,n,y+.24)
				_rib(p-u*radius,p+u*radius,y+2.24,y+2.31,.29,FRAME)
	_rib(a,b,top-.66,top,.47,body)
	_rib(a,b,top-.12,top+.08,.55,IVORY)
	_rail(a+n*.13,b+n*.13,top,.78,2.6,METAL)
	_returns(ring,face,floor0,top,10,body)


func _bay_windows(c: Vector2,u: Vector2,n: Vector2,r: float,first: float,pitch: float,rows: int,paint: Color) -> void:
	var points := [c-u*r+n*.09,c-u*(r-.41)+n*.8,c+u*(r-.41)+n*.8,c+u*r+n*.09]
	for j in 3:
		var a: Vector2=points[j]
		var b: Vector2=points[j+1]
		var axis := a.direction_to(b)
		writer._rooms(st,a,b,first,first+rows*pitch,3 if j==1 else 1,rows,Color("3c5158"))
		_rib(a,a+axis*.092,first,first+pitch*rows,.076,FRAME)
		for k in rows:
			var y := first+pitch*k
			_rib(a,b,y,y+.75,.12,paint)
			_pane(a,b,y+.695,.088,.124,IVORY)
			_pane(a,b,y+pitch-.29,.29,.045,paint)
		if j==1:
			for side: float in [-1.,1.]:
				var q := (a+b)*.5+u*side*r*.56
				_rib(q-u*.044,q+u*.044,first,first+rows*pitch,.062,IVORY)


func _compressor(c: Vector2,u: Vector2,n: Vector2,y: float) -> void:
	var p := c+n*.28
	_rib(p-u*.49,p+u*.49,y,y+.64,.37,Color("d0c9b5"))
	_pane(p-u*.39,p+u*.2,y+.09,.46,.385,SHUTTER)
	_rib(p-u*.52,p+u*.52,y-.09,y+.03,.48,METAL)


func _lobby(a: Vector2,b: Vector2,base: float,first: float,stone: Color,trim: Color,nameplate: String,index: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var span := a.distance_to(b)
	var middle := a.lerp(b,.5 if index%2==0 else .46)
	var left := middle-u*2.61
	var right := middle+u*2.61
	_rib(a,b,base-4.,first,.027,PAVING)
	_rib(a,b,first-.4,first,.59,stone)
	# A sheltered double door between a louvred service grille and a
	# recessed shutter. Short individual projections make the entrance
	# visible at the acute approach angle without widening the footprint.
	for j in 2:
		var s := a+u*.73 if j==0 else right+u*.79
		var t := left-u*.79 if j==0 else b-u*.73
		var bays := maxi(1,roundi(s.distance_to(t)/3.22))
		for k in bays:
			var p := s.lerp(t,k/float(bays))
			var q := s.lerp(t,(k+1.)/bays)
			_rib(p+u*.08,q-u*.08,base-.77,first-.61,.08,RECESS)
			_rib(p-u*.08,p+u*.12,base-1.,first-.33,.28,stone)
			if (j+index+k)%3:
				_rib(p+u*.25,q-u*.155,base-.68,first-1.21,.14,SHUTTER)
				for r in 5:
					_pane(p+u*.26,q-u*.19,base+.39+r*.45,.074,.164,METAL)
			else:
				_rib(p+u*.16,q-u*.18,base-.7,base+.68,.16,stone)
				for r in 6:
					var x := p.lerp(q,(r+1.)/7.)
					_rib(x-u*.043,x+u*.043,base+.63,first-.64,.16,METAL)
	_rib(left,right,base-1.,first-.52,.14,LOBBY)
	for k in range(-2,3):
		var mullion := middle+u*k*1.02
		_rib(mullion-u*.063,mullion+u*.063,base,first-.63,.27,FRAME)
	for side: float in [-1.,1.]:
		var p := middle+u*2.68*side
		_rib(p-u*.32,p+u*.32,base-1.36,first-.25,.87,trim)
		_rib(p-u*.24,p+u*.24,base-.5,first-.47,.92,stone)
		_rib(p-u*.064,p+u*.064,base+1.72,base+2.35,.97,LIGHT)
		var pull := middle+u*.143*side
		_rib(pull-u*.041,pull+u*.041,base+.86,base+1.48,.33,BRONZE)
	_rib(left-u*.87,right+u*.87,first-.97,first-.28,1.08,trim)
	_rib(left-u*.92,right+u*.92,first-.32,first-.19,1.14,IVORY)
	_rib(left-u*.58,right+u*.58,first-1.02,first-.97,.94,AMBER)
	_rib(left,right,base-1.34,base+.06,1.06,PAVING)
	if not nameplate.is_empty():
		writer._letter(st,middle,n,first-.624,1.106,nameplate,IVORY,1.12,.88,600)


func _returns(ring: PackedVector2Array,face: int,first: float,top: float,floors: int,paint: Color) -> void:
	# A passing look into the gap between apartment wings sees the
	# kitchens rather than the wider reservoir-facing bay windows.
	for i: int in [posmod(face-1,ring.size()),(face+1)%ring.size()]:
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var length := a.distance_to(b)
		if length<3.45:
			continue
		var bays := maxi(2,roundi(length/2.9))
		writer._rooms(st,a+n*.041,b+n*.041,first,top-.7,bays,floors,INK)
		for j in bays+1:
			var x := a.lerp(b,j/float(bays))
			_rib(x-u*.31,x+u*.31,first,top,.14,paint)
		for j in floors:
			var y := lerpf(first,top-.7,j/float(floors))
			_pane(a,b,y,1.19,.095,paint)
			_pane(a,b,y+1.16,.09,.131,IVORY)
		_rib(a,b,first-.41,first,.27,paint)
		_rib(a,b,top-.69,top,.27,paint)


func _ching_bik(ring: PackedVector2Array,base: float,roof: float,second: bool) -> void:
	var face := 3 if second else 5
	var a := ring[face]
	var b := ring[0]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var span := a.distance_to(b)
	var body := CERAMIC if second else Color("d8b6a4",.795)
	var accent := SAGE if second else Color("7c5145")
	var rows := 10 if second else 7
	var first := base+4.28
	var top := minf(roof,first+rows*3.26+.89)
	var pitch := (top-.89-first)/rows
	var groups := 4 if second else 3
	writer._block(st,ring,base-9.,top,body)
	_lobby(a,b,base,first,body,accent,"" if second else "澄 碧 閣",1 if second else 2)
	writer._rooms(st,a+n*.041,b+n*.041,first,top-.89,groups*5,rows,BAY)
	for i in groups+1:
		var p := a.lerp(b,i/float(groups))
		_rib(p-u*.37,p+u*.37,first-.11,top,.59,body)
		_rib(p-u*.14,p+u*.14,first-.1,top,.63,accent)
		if i>=groups:
			continue
		var q := p+u*(span/groups)
		var bay := p+u*.57
		var end := q-u*.57
		var mid := (p+q)*.5
		for j in 3:
			var jamb := p.lerp(q,(j+1.)*.25)
			_rib(jamb-u*.076,jamb+u*.076,first,top-.55,.15,FRAME)
		# Paired deep balconies on the later block. The first phase
		# uses a central short balcony between two sheltered windows.
		if not second:
			bay+=u*1.14
			end-=u*1.14
		for level in rows:
			var y := first+level*pitch
			_rib(p,q,y,y+.79,.17,body)
			_rib(p,q,y+pitch-.37,y+pitch,.31,IVORY)
			_rib(bay,end,y+.02,y+.28,.99,body)
			if (i+2*level)%5==1:
				# One family enclosed their balcony behind a sliding frame.
				_pane(bay,end,y+.26,2.56,.824,GLASS)
				_rib(mid-u*.046+n*.78,mid+u*.046+n*.78,y+.27,y+2.84,.09,FRAME)
			_rib(bay+n*.81,end+n*.81,y+.28,y+.86,.14,body if second else accent)
			_rib(bay+n*.8,end+n*.8,y+.84,y+.94,.19,IVORY)
			if level>=4:
				continue
			_rib(bay+n*.82,end+n*.82,y+1.17,y+1.24,.112,IRON)
			for f: float in [.07,.5,.93]:
				var post := bay.lerp(end,f)+n*.85
				_rib(post-u*.046,post+u*.046,y+.91,y+1.18,.083,IRON)
			if (i+level)%3==0:
				_compressor(p+u*1.35,u,n,y+1.01)
	_rib(a,b,top-.87,top,.28,body)
	_rib(a,b,top-.16,top+.12,.49,accent)
	_returns(ring,face,first,top,rows,body)


func _ok_garden(ring: PackedVector2Array,base: float,roof: float) -> void:
	# The main approach turns sharply into the street beside Chan Chu.
	# A continuous canopy and a two-face corner stack carry through
	# the turn. Preserve the two narrow bevels on the western return.
	var buff := Color("cec6ad",.795)
	var olive := Color("596a60")
	var first := base+4.06
	var rows := 10
	var pitch := (roof-.67-first)/rows
	writer._block(st,ring,base-9.,roof,buff)
	_lobby(ring[2],ring[3],base,first,buff,olive,"好 奇 花 園",0)
	for side: int in [1,2,3,4,5]:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var span := a.distance_to(b)
		var count := maxi(1,roundi(span/3.23))
		_rib(a,b,roof-.67,roof,.43,IVORY)
		if side!=2:
			_rib(a,b,base-1.32,first-.45,.089,LOBBY)
			_rib(a,b,first-.62,first,.84,olive)
			for k in count:
				var p := a.lerp(b,k/float(count))
				_rib(p,p+u*.39,base-1.36,first,.54,buff)
		if span<2.4:
			_rib(a,b,first,roof,.21,olive)
			continue
		writer._rooms(st,a+n*.034,b+n*.034,first,roof-.67,count*2,rows,Color("28424a"))
		for j in count+1:
			var p := a.lerp(b,j/float(count))
			_rib(p-u*.19,p+u*.19,first,roof,.41 if j%2 else .28,buff)
			if j%2:
				_rib(p-u*.065,p+u*.065,first,roof,.45,olive)
		for level in rows:
			var y := first+pitch*level
			_rib(a,b,y,y+.82,.27,buff)
			_rib(a,b,y+.76,y+.95,.44,IVORY)
			_rib(a,b,y+pitch-.32,y+pitch,.42,olive)
			if level>4:
				continue
			for k in range(0,count-1,2):
				var p := a.lerp(b,(k+.14)/count)
				var q := a.lerp(b,(k+.86)/count)
				_rib(p,q,y+.21,y+.39,.87,IVORY)
				_rib(p+n*.71,q+n*.71,y+.39,y+.97,.13,SHUTTER)
				_rib(p+n*.7,q+n*.7,y+1.08,y+1.19,.16,IVORY)
				if (level+k+side)%3==0:
					_compressor(q-u*.68,u,n,y+1.26)
