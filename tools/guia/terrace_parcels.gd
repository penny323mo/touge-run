extends "res://tools/guia/hill_mesh.gd"
## Two roadside residences and the reservoir enclosures. Local markers use
## the district's Y datum. Neither of the tanks is a 50–80 m high tower.
const PINK := Color("bf8f81",.795)
const TILE := Color("d6b0a1",.795)
const RAIL := Color("64585a")
const REVEAL := Color("374348")
const CONCRETE := Color("a09f95",.795)
const STONE := Color("c8b692",.795)
const OXIDE := Color("924e3e")
const SEA := Color("29645e")
const CHAN_CHU_DECK := 24.7


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st=batch
	match id:
		205784448:
			_walk_up(ring,writer.road[1600][1],45.6)
		330083731:
			_shops(ring,base)
		1316564369:
			_chan_chu(ring,roof-base)
		825698010,825698009:
			_reservoir(ring,base,roof-base,id==825698010)
		357477518:
			_pump_house(ring,base,roof-base)
		357477513,806448378,806448379:
			# Adjacent vent and service buildings. Only one has a
			# mapped top. The two others used generic building heights.
			_vent(ring,base,roof-base if id==806448378 else base+4.22)
		653296258:
			_promenade(ring,base)
		_:
			return false
	return true


func _panel(a: Vector2,b: Vector2,lo: float,hi: float,d: float,paint: Color) -> void:
	var axis := a.direction_to(b)
	var n := Vector2(axis.y,-axis.x)*d
	_quad(_xyz(a+n,lo),_xyz(b+n,lo),_xyz(b+n,hi),_xyz(a+n,hi),paint)


func _cooler(p: Vector2,u: Vector2,lo: float) -> void:
	_rib(p-u*.41,p+u*.41,lo,lo+.54,.46,Color("d6d0bc"))
	_panel(p-u*.32,p+u*.24,lo+.079,lo+.47,.482,METAL)
	_rib(p-u*.48,p+u*.48,lo-.082,lo,.52,RAIL)


# Nos. 15–19 Estrada de Cacilhas. The fifth floor is documented at
# no. 17. Recess the wall within the mapped footprint to accommodate
# the balcony slabs on this particularly narrow piece of roadway.
func _walk_up(ring: PackedVector2Array,g: float,top: float) -> void:
	var shape := ring.duplicate()
	var u := ring[2].direction_to(ring[3])
	var n := Vector2(u.y,-u.x)
	shape[2]-=n*.86
	shape[3]-=n*.86
	var first := g+3.57
	var h := (top-.43-first)/5.
	var tile := Color("e4d4b8",.795)
	writer._block(st,shape,g-6.,top,tile)
	var a := shape[2]
	var b := shape[3]
	var w := a.distance_to(b)
	var centre := (a+b)*.5
	_rib(a,b,g-1.48,first,.103,STONE)
	_rib(a,b,g-.56,g+.13,.98,Color("938e7c"))
	_rib(a,b,first-.22,first,.98,IVORY)
	_rib(centre-u*1.48,centre+u*1.48,g+.13,g+2.81,.23,LOBBY)
	_rib(centre-u*1.68,centre+u*1.68,g+2.78,g+3.27,.76,SEA)
	writer._letter(st,centre,n,g+3.02,.81,"17",IVORY,.68,.73)
	for side: float in [-1.,1.]:
		var door := centre+side*u*1.43
		_rib(door-u*.12,door+u*.12,g+.13,g+2.79,.58,IVORY)
		var handle := centre+side*u*.16
		_rib(handle-u*.029,handle+u*.029,g+1.,g+1.72,.31,BRONZE)
		var porch := centre+u*(side*5.18)
		_rib(porch-u*2.38,porch+u*2.38,g+.48,g+2.76,.22,SHUTTER)
		for j in 6:
			var y := g+.62+.365*j
			_panel(porch-u*2.37,porch+u*2.37,y,y+.079,.25,METAL)
		_rib(porch-u*2.49,porch+u*2.49,g+2.77,g+2.94,.51,IVORY)
		for k in 2:
			var pin := centre+u*(side*(2.24+k*5.89))
			_rib(pin-u*.18,pin+u*.18,g+.13,top-.16,.89,tile)
	# Open and enclosed bays share the same floor slabs. The narrow
	# stair lights and continuous drain sit between the two dwellings.
	writer._rooms(st,centre-u*.87+n*.04,centre+u*.87+n*.04,first,top-.43,2,5,Color("375453"))
	_post(centre+u*1.09+n*.22,g+.2,top-.12,.073,SEA)
	for i in 5:
		var y := first+i*h
		_rib(a,b,y,y+.184,.98,IVORY)
		_rib(centre-u*.94,centre+u*.94,y+.14,y+.96,.18,tile)
		_rib(centre-u*.94,centre+u*.94,y+h-.39,y+h,.23,tile)
		for side: float in [-1.,1.]:
			var p := centre+side*u*(w*.29)
			var l := p-u*2.78
			var r := p+u*2.78
			var closed := (i==1 and side>0.) or (i==3 and side<0.)
			var d := .71 if closed else .09
			writer._rooms(st,l+n*d,r+n*d,y+.23,y+h-.39,6,1,Color("324949") if closed else ROOM)
			_rib(l,r,y+h-.36,y+h,.76,tile)
			for j in 4:
				var pin := l.lerp(r,j/3.)
				_rib(pin-u*.047,pin+u*.047,y+.22,y+h-.27,d+.09,Color("aeb8af"))
			_rib(l,r,y+.17,y+.62,.88,tile)
			_rib(l+n*.79,r+n*.79,y+.61,y+.707,.17,SEA)
			_rib(l+n*.79,r+n*.79,y+1.14,y+1.21,.17,SEA)
			for j in 8:
				var post := l.lerp(r,(j+.5)/8.)+n*.87
				_post(post,y+.62,y+1.17,.028,SEA)
			if i in [0,2,3]:
				_cooler(p+u*side*2.11+n*.26,u,y+1.79)
	_rib(a,b,top-.43,top,.96,IVORY)
	for side in [0,1,3]:
		var l := shape[side]
		var r := shape[(side+1)%shape.size()]
		var axis := l.direction_to(r)
		var out := Vector2(axis.y,-axis.x)
		for k in 4:
			var pin := l.lerp(r,(k+.5)*.25)
			var half := 1.07 if side==0 else .89
			for i in 5:
				var y := first+i*h+1.02
				writer._rooms(st,pin-axis*half+out*.054,pin+axis*half+out*.054,y,y+1.51,2,1,REVEAL)
				_rib(pin-axis*half,pin+axis*half,y-.14,y,.29,IVORY)
		_rib(l,r,top-.44,top,.34,IVORY)


# Chan Chu Kok. A long ground floor with the entrance on the short
# return opposite the upper bend. The smaller polygon above shares the
# overhang level. Do not add another ground floor on top of it.
func _shops(ring: PackedVector2Array,base: float) -> void:
	writer._block(st,ring,base-5.,CHAN_CHU_DECK,CONCRETE)
	for side in [3,4,5]:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var count := 5 if side==4 else 8
		var y := 19.14 if side==4 else 19.96
		_rib(a,b,y,23.97,.18,LOBBY)
		for j in count+1:
			var post := a.lerp(b,float(j)/count)
			_rib(post-u*.28,post+u*.28,y-.32,24.09,.77,TILE)
			_rib(post-u*.34,post+u*.34,y-.54,20.7,.81,CONCRETE)
			if j<count:
				var bar := a.lerp(b,(j+.5)/count)
				_rib(bar-u*.055,bar+u*.055,y,23.97,.26,METAL)
		_rib(a,b,23.82,CHAN_CHU_DECK,1.02,Color("985c4d"))
		_rib(a,b,23.78,23.91,1.09,IVORY)
		if side==4:
			writer._letter(st,a+u*5.,n,24.26,1.085,"珍 珠 閣",IVORY,1.37,.98)


func _chan_chu(ring: PackedVector2Array,top: float) -> void:
	var lo := CHAN_CHU_DECK
	var rows := 13
	var pitch := (top-.47-lo)/rows
	writer._block(st,ring,lo,top,PINK)
	for side: int in [2,3,4,5]:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var width := a.distance_to(b)
		var centre := a.lerp(b,.5)
		var paired := side in [2,3]
		var bay := 3.97 if side==2 else 2.21
		var span := bay+.24 if paired else .23
		var count := maxi(2,roundi((width*.5-span)/2.42))
		for sign_x: float in [-1.,1.]:
			var start := centre+u*span if sign_x>0. else a
			var end := b if sign_x>0. else centre-u*span
			writer._rooms(st,start+n*.046,end+n*.046,lo,top-.47,count*3,rows,Color("495656"))
			for k in count+1:
				var pin := start.lerp(end,k/float(count))
				_rib(pin-u*.16,pin+u*.16,lo,top,.27,TILE if k%3==0 else PINK)
			for level in rows:
				var y := lo+pitch*level
				_rib(start,end,y,y+1.13,.18,PINK)
				_rib(start,end,y+pitch-.39,y+pitch,.19,PINK)
				if level<7 and (level+side)%3!=1:
					var mount := start.lerp(end,(posmod(level+side,count)+.5)/count)
					_cooler(mount+n*.17,u,y+.38)
			if not paired:
				continue
			# Two curved stacks either side of a narrow pink structural
			# pier. The enclosed bays reflect the sky at changing angles.
			var mid := centre+u*sign_x*(bay*.5+.17)
			var prev := mid-u*bay*.5+n*.17
			for k in range(1,5):
				var q := mid+u*bay*(k*.25-.5)+n*(.17+.86*sin(k*PI*.25))
				writer._rooms(st,prev,q,lo,top-.52,2,rows,Color("415154"))
				for level in rows:
					var y := lo+level*pitch
					_panel(prev,q,y,y+1.09,.066,PINK)
					_panel(prev,q,y+pitch-.39,y+pitch,.064,TILE)
					if level<4:
						_panel(prev,q,y+1.79,y+1.87,.087,RAIL)
				_rib(q-u*.045,q+u*.045,lo,top-.4,.08,RAIL)
				_rib(prev,q,top-.57,top,.10,TILE)
				prev=q
		_rib(centre-u*.21,centre+u*.21,lo,top,.41,TILE)
		_rib(a,b,top-.47,top,.42,TILE)


# The short yellow service entrance and the vent house occupy two ways
# nested in the 70 m reservoir footprint. Step the main wall behind them.
# The lower tank is largely buried on the side facing the race.
func _reservoir(ring: PackedVector2Array,base: float,top: float,upper: bool) -> void:
	var shape := ring.duplicate()
	if upper:
		var inward := ring[2].direction_to(ring[1])
		writer._block(st,ring,base-4.,71.34,CONCRETE)
		shape=PackedVector2Array([ring[0],ring[1],ring[2]+inward*7.03,ring[5]+inward*10.46])
	writer._block(st,shape,base-4.,top,Color("d2d0ba",.795) if upper else PORCELAIN)
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i+1)%shape.size()]
		_rib(a,b,top-.43,top,.23,CONCRETE)
		if upper and i in [1,2]:
			var u := a.direction_to(b)
			for j in 7:
				var pin := a.lerp(b,(j+.5)/7.)
				_rib(pin-u*.22,pin+u*.22,base-.29,top-.42,.19,CONCRETE)


func _pump_house(ring: PackedVector2Array,base: float,top: float) -> void:
	var a := ring[2]
	var b := ring[3]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := (a+b)*.5
	var ochre := Color("ead38e",.795)
	writer._block(st,ring,base-3.,top-.71,ochre)
	_rib(a,b,top-.83,top-.62,.25,IVORY)
	_rib(a,b,top-1.56,top-1.44,.29,IVORY)
	for sign_x: float in [-1.,1.]:
		_beam(c+u*sign_x*.28+n*.06,c+u*sign_x*2.83+n*.06,top-.23,top-.79,.41,.23,IVORY)
		var p := c+u*sign_x*2.
		_rib(p-u*1.61,p+u*1.61,base-.46,top-1.51,.073,OXIDE if sign_x>0. else SHUTTER)
		for k in 4:
			var y := top-1.67-k*.17
			_panel(p-u*1.58,p+u*1.58,y,y+.061,.103,RAIL)
	_rib(c-u*2.32,c+u*2.32,top-.93,top-.34,.097,ochre)
	_beam(c-u*.28+n*.06,c+u*.28+n*.06,top-.23,top-.23,.41,.23,IVORY)


func _vent(ring: PackedVector2Array,base: float,top: float) -> void:
	writer._block(st,ring,base-3.,top,CONCRETE)
	for i in [1,2]:
		var a := ring[i]
		var b := ring[i+1]
		var u := a.direction_to(b)
		_rib(a,b,top-.33,top,.19,IVORY)
		_rib(a+u*.47,b-u*.47,top-2.34,top-.54,.072,SHUTTER)
		for j in 5:
			var y := top-2.32+j*.366
			_rib(a+u*.43,b-u*.43,y,y+.13,.18,METAL)


# Long, slender wall along the exercise path. The original public artwork
# is not reproduced. Use a simple rhythm of coloured stone and green ribs.
func _promenade(ring: PackedVector2Array,base: float) -> void:
	var top := 58.21
	writer._block(st,ring,base-3.,top,PORCELAIN)
	var a := ring[0]
	var b := ring[1]
	var u := a.direction_to(b)
	_rib(a,b,top-.18,top,.14,CONCRETE)
	for k in 13:
		var p := a.lerp(b,(k+.54)/13.)
		if k%3==0:
			_panel(p-u*.64,p+u*.64,base+.38,top-.19,.067,OXIDE)
		elif k%3==1:
			_panel(p-u*.87,p+u*.87,top-2.88,top-1.03,.066,Color("d9a336"))
		else:
			_panel(p-u*.24,p+u*.24,base+1.19,top-.36,.064,SEA)
