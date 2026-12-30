extends "res://tools/guia/hill_mesh.gd"
## Reservoir descent and return past Hou Kong. The terrain model has
## one level per XZ sample. Raised slip roads therefore need actual decks.
const Roads := preload("res://tools/guia/reservoir.gd")
const STONE := Color("c2bcae",.795)
const PEARL := Color("d5c6b3")
const TEAL := Color("2c6b6a")
const SHADE := Color("475958")
const PALE := Color("dfdcce")
const ROSE := Color("d6958b",.795)


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st=batch
	match id:
		447129344:
			_substation(ring,[4,0],base,roof,true)
		942508483:
			_substation(ring,[3,0],base,roof,false)
		544118925:
			_ridge(ring,base,roof)
		205784376:
			_residence(ring,[0,1,2,3,7,8,11],base,roof,Color("ddd3bb"),Color("67857c"),3)
		1227705827:
			_cacilhas(ring,base,60.8)
		543635702:
			_clubhouse(ring)
		405237227:
			writer._school(st,ring,roof)
			_classrooms(ring)
		1316564368,1276779118,933439833:
			_substation(ring,[0,3],base,roof,false)
		330083734:
			_museum()
			writer._post_tower(st)
			_sorting(ring,base,roof)
		_:
			return false
	return true


func _substation(ring: PackedVector2Array,faces: Array,base: float,roof: float,large: bool) -> void:
	var finish := Color("c6c2b3",.794) if large else Color("b4a296",.794)
	writer._block(st,ring,base-5.,roof,finish)
	for side: int in faces:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var groups := maxi(1,roundi(w/6.35))
		var sill := roof-7.9
		_rib(a,b,roof-.39,roof+.24,.45,IVORY)
		_rib(a,b,sill-1.13,sill-.76,.31,SHADE)
		for j in groups:
			var p := a.lerp(b,j/float(groups))
			var q := p+u*(w/groups)
			_rib(p,q-u*.04,sill-.72,roof-.37,.1,PALE)
			_rib(p+u*.5,q-u*.5,sill+.22,sill+4.37,.14,IRON)
			for slat in 9:
				var y := sill+.5+.414*slat
				_rib(p+u*.51,q-u*.51,y,y+.18,.26,SHADE)
			_rib(p+u*.32,q-u*.32,sill+4.37,sill+4.7,.45,IVORY)
			_rib(p,p+u*.33,base,roof,.46,STONE)
			if large:
				_rib(p+u*.53,q-u*.56,base+1.9,sill-1.42,.12,SHUTTER)
		if large and side==4:
			var door := a+u*8.
			_rib(door-u*3.28,door+u*3.28,20.7,25.14,.52,LIMESTONE)
			_rib(door-u*2.75,door+u*2.75,20.7,24.12,.58,TEAL)
			_rib(door-u*.086,door+u*.086,20.7,24.12,.64,IRON)
			_rib(door-u*3.39,door+u*3.39,25.14,25.41,2.34,IVORY)
			_rib(door-u*3.52,door+u*3.54,11.,21.42,3.8,STONE)
			writer._letter(st,door,n,24.63,.54,"山頂醫院變電站",IRON,.78,.79,600)
			# Service road between the entrance and the perimeter.
			_beam(a+n*5.35,b+n*4.,14.45,14.32,5.8,6.87,Color("8f908a"))
	for j in (3 if large else 1):
		var p := ring[0].lerp(ring[2],.35)+Vector2(j*2.,0.)
		_box(p,1.42,2.36,roof,roof+1.12,METAL)
		_box(p,1.62,2.48,roof+1.07,roof+1.25,PALE)


func _ridge(ring: PackedVector2Array,base: float,roof: float) -> void:
	writer._block(st,ring,base-9.,roof,PORCELAIN)
	for id: int in [0,2,3]:
		var a := ring[id]
		var b := ring[(id+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var count := roundi(w/1.86)
		writer._rooms(st,a+n*.061,b+n*.061,25.2,roof-.23,count,8,Color("243f4c"))
		for level in 9:
			var y := 25.2+(roof-25.6)*level/8.
			_rib(a,b,y-.43,y+.42,.26,PALE)
			_rib(a,b,y+.31,y+.46,.73,TEAL)
		for k in range(0,count,2):
			var p := a.lerp(b,float(k)/count)
			_rib(p,p+u*.32,24.6,roof,.53,IVORY)
		_rib(a,b,22.,24.75,.24,LOBBY)
		if id==3:
			for k in 7:
				var p := a+u*(.85+4.17*k)
				_rib(p,p+u*.72,20.,25.3,1.4,STONE)
			_rib(a,b,24.66,25.03,2.51,PALE)
			_rib(a,b,16.,22.27,3.62,STONE)
			_rail(a+n*3.2,b-u*7.25+n*3.2,22.25,1.04,1.68,IRON)


func _cacilhas(ring: PackedVector2Array,base: float,roof: float) -> void:
	# This lot has three distinct wings facing the viaduct. The short
	# east ends are only a few metres from the barriers. Shallow bowed
	# window bays preserve their silhouette without crossing the fence.
	var body := Color("d1d0c7",.794)
	var edge := Color("878897")
	var garage := 21.93
	writer._block(st,ring,base-11.,roof,body)
	for side: int in [11,10,9,8,7,6,5,4,3,2,1,0]:
		var a := ring[side]
		var b := ring[side+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var bays := maxi(3,roundi(w/2.23))
		var front := side in [10,6,2,1]
		var rise := (roof-.55-garage)/12.
		writer._rooms(st,a+n*.025,b+n*.025,garage,roof-.55,bays,12,Color("38494f"))
		for k in 12:
			var y := garage+rise*k
			_rib(a,b,y,y+.78,.136,body)
			_rib(a,b,y+.65,y+.83,.23,edge)
			if k<4:
				_rib(a,b,y+rise-.31,y+rise,.32,IVORY)
		for k in range(0,bays,2):
			var p := a.lerp(b,k/float(bays))
			_rib(p,p+u*.25,garage,roof,.26,IVORY)
		_rib(a,b,roof-.54,roof+.23,.47,PALE)
		_rib(a,b,base-4,garage,.093,Color("c7c1ad",.794))
		_rib(a,b,garage-.29,garage+.12,.43,IVORY)
		if front:
			for dx: float in [1.96,w-2.09]:
				var m := a+u*dx
				var prev := m-u*1.37+n*.1
				for j in range(1,5):
					var f := j*.25
					var q := m+u*(2.74*f-1.37)+n*(.1+.33*sin(f*PI))
					writer._rooms(st,prev,q,garage,roof-.78,1,12,Color("3b4c50"))
					_rib(q,q+u*.055,garage,roof-.63,.064,PALE)
					for l in 12:
						var y := garage+rise*l
						_rib(prev,q,y,y+.74,.063,body)
					prev=q
			for k in 4:
				var p := a+u*(3.94+(k%2)*.32)
				_rib(p,p+u*1.2,garage+rise*k+.96,garage+rise*k+1.67,.46,PALE)
				_rib(p+u*.1,p+u*.76,garage+rise*k+1.05,garage+rise*k+1.59,.47,SHUTTER)
		if side in [1,2,3,5,6,7,9,10,11]:
			var lintel := 20.88 if side>=6 else 19.36
			_rib(a+u*1.22,b-u*1.22,lintel-.86,lintel,.123,IRON)
			for k in range(1,bays):
				var p := a.lerp(b,k/float(bays))
				_rib(p,p+u*.13,lintel-.89,lintel+.05,.17,METAL)
		if side==1:
			writer._letter(st,a+u*(w*.49),n,18.02,.15,"停 車 場    CAR PARK",JADE,1.12,1.01)
			_rib(a+u*.36,a+u*3.04,20.36,21.37,.17,IVORY)
			_rib(a+u*.43,a+u*2.97,20.42,21.31,.19,Color("254576"))
			_rib(a+u*.47,a+u*2.93,20.46,21.27,.20,IVORY)
			writer._letter(st,a+u*1.69,n,21.02,.21,"海邊馬路",Color("24406d"),.48,.41)
			writer._letter(st,a+u*1.69,n,20.66,.21,"ESTRADA DE CACILHAS",Color("24406d"),.188,.21)


func _classrooms(ring: PackedVector2Array) -> void:
	# School name and main entrance remain on the opposite elevation.
	# On the race side there is a long shaded classroom return and a
	# smaller wing seen across the bend, joined by a stair core.
	for side: int in [1,2,3,20,21]:
		var a := ring[side]
		var b := ring[side+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		_rib(a,b,8.,33.19,.075,ROSE)
		_rib(a,b,32.85,33.39,.48,IVORY)
		if w < 8.:
			for k in 6:
				var y := 10.24+k*3.57
				var p := a+u*(w*.5)
				_rib(p-u*.84,p+u*.84,y,y+1.87,.11,GLASS)
				for j in 4:
					_rib(p-u*.98,p+u*.98,y+.4*j,y+.4*j+.13,.27,IVORY)
			_rib(a,a+u*.59,9.,33.22,.57,IVORY)
			continue
		var bays := 13 if side==1 else 14
		var step := w/bays
		writer._rooms(st,a+n*.13,b+n*.13,8.1,32.81,bays*3,7,Color("223e3c"))
		for level in 7:
			var y := 8.1+level*3.53
			_rib(a,b,y,y+.92,.42,ROSE)
			_rib(a,b,y+.86,y+1.,.51,IVORY)
			_rib(a,b,y+3.13,y+3.51,.56,PALE)
			if level>=1 and level<=5:
				_rib(a+u*(step*3.),b-u*(step*2.),y+.4,y+.76,.88,ROSE)
				_rib(a+u*(step*3.),b-u*(step*2.),y+1.17,y+1.26,.88,IRON)
				_rib(a,b,y+2.63,y+2.72,.19,IVORY)
		for j in bays+1:
			var p := a+u*(j*step)
			var solid := j<3 or j>bays-2
			_rib(p-u*.22,p+u*.22,8.,33.16,.69,IVORY if solid else ROSE)
			if j==bays:
				continue
			for w2: float in [step/3.,step*2./3.]:
				_rib(p+u*w2,p+u*(w2+.094),9.,32.88,.54 if solid else .21,IVORY)
			if not solid:
				_rib(p+u*.24,p+u*.47,8.2,33.,.86,ROSE)
		for dx: float in [0.,w-step*1.65]:
			var p := a+u*dx
			_rib(p,p+u*(step*1.65),8.4,33.65,.78,ROSE)
			for j in 6:
				var y := 10.54+j*3.48
				_rib(p+u*.77,p+u*5.74,y,y+1.14,.82,Color("355454"))
				_rib(p+u*.71,p+u*5.85,y-.17,y,.98,PALE)
				_rib(p+u*3.03,p+u*3.21,y,y+1.14,.91,IVORY)
			_rib(p,p+u*(step*1.65),33.52,33.82,.89,IVORY)
		_rail(a+n*.06,b+n*.06,33.32,.84,3.42,METAL)
	# Inside of the grounds, safely below and behind the race fence.
	_beam(Vector2(651.37,-1293.4),Vector2(670.6,-1309.49),9.,9.,11.3,6.04,Color("b0977c"))


func _museum() -> void:
	# Tourism Office reference at 113.554974E, 22.20315958N. Frontage
	# on the inside of the bend. The staircase meets the graded sidewalk.
	var a := Vector2(794.24,-1333.37)
	var u := Vector2(.89,.456).normalized()
	var n := Vector2(-u.y,u.x)
	var b := a+u*36.
	var stone := Color("dfd8d1",.795)
	var ink := Color("173977")
	var frame := Color("253454")
	var lobby := Color("293645",.929)
	writer._block(st,PackedVector2Array([a,a-n*14.,b-n*14.,b]),9.,40.81,stone)
	_rib(b,a,38.42,40.84,.76,stone)
	_rib(b,a,31.87,38.46,2.22,stone)
	_rib(b,a,31.62,31.93,2.29,PALE)
	_rib(a+u*22.,a,23.42,31.73,.12,lobby)
	for j in 7:
		var p := a+u*(.44+j*3.44)
		_rib(p+u*.082,p,23.38,31.84,.18,DARK)
	for j in range(1,4):
		_rib(a+u*22.,a,23.67+2.06*j,23.72+2.06*j,.17,IRON)
	for dx: float in [0.,9.88,20.21]:
		var p := a+u*dx
		_rib(p+u*1.66,p,18.,32.,2.23,stone)
		_rib(p+u*1.78,p-u*.1,23.49,23.72,2.31,PALE)
	# Split the street corner into a taller recessed return and the
	# much lower sign wall. Slot windows are punched into both levels.
	_rib(a+u*32.79,a+u*21.71,10.,39.89,4.21,stone)
	_rib(a+u*35.58,a+u*20.73,14.,30.02,6.29,stone)
	_rib(b,a+u*30.21,14.,30.71,7.13,stone)
	for j in 8:
		var p := a+u*(1.67+j*4.19)
		var offset := 4.24 if j>=5 else 2.26
		_rib(p+u*1.06,p,33.1,37.44,offset,Color("b0ada3"))
		_rib(p+u*.97,p+u*.09,33.15,37.39,offset+.013,stone)
		_rib(p+u*.96,p+u*.12,34.46,35.34,offset+.038,GLASS)
	for j in 2:
		var p := a+u*(22.6+4.03*j)
		_rib(p+u*2.37,p,30.12,31.62,4.28,GLASS)
		_rib(p+u*2.51,p,30.,30.17,4.34,IVORY)
	# The bilingual lettering follows the two differing setbacks.
	var chinese := "通訊博物館"
	for i in chinese.length():
		writer._letter(st,a+u*32.86,n,29.61-1.08*i,7.18,chinese[i],ink,.99,1.03,740)
	writer._letter(st,a+u*25.61,n,27.42,6.35,"MUSEU DAS",ink,1.13,1.01,400)
	writer._letter(st,a+u*25.61,n,26.45,6.35,"COMUNICAÇÕES",ink,1.09,1.0,400)
	for dx: float in [1.83,11.73]:
		var p := a+u*dx
		_rib(p+u*7.83,p,23.48,26.32,.21,frame)
		_rib(p+u*7.42,p+u*.43,23.53,26.19,.23,LOBBY)
		for j in 5:
			var q := p+u*(.45+1.72*j)
			_rib(q+u*.122,q,23.45,26.26,.31,frame)
		_rib(p+u*8.09,p-u*.19,26.19,26.43,1.37,frame)
		_rib(p+u*7.92,p,26.38,26.52,1.44,METAL)
		for k in 3:
			var q := p+u*(.78+3.14*k)+n*2.2
			_beam(q,q+n*.81,32.43,32.62,.66,.15,SHUTTER)
			_beam(q+n*.34,q+n*.8,32.43,32.54,.54,.08,LIGHT)
	for j in 5:
		_rib(a+u*21.87,a,16.,23.61-j*.175,5.43+j*.423,STONE)
	_beam(a-u*.61+n*7.79,b+n*8.16,14.66,15.83,2.31,7.89,PALE)


func _sorting(ring: PackedVector2Array,base: float,roof: float) -> void:
	# The lower sorting centre is a separate stepped footprint from
	# the cream and green postal tower, further uphill and behind it.
	var cream := Color("d6cca6",.795)
	var jade := Color("437c72")
	writer._block(st,ring,base-14.,roof,cream)
	for i: int in [0,1,2,3,4,5,11,12]:
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var w := a.distance_to(b)
		_rib(a,b,roof-.69,roof+.24,.44,IVORY)
		_rib(a,b,30.12,31.23,.63,jade)
		if w<7.:
			_rib(a,b,29.47,roof,.29,jade)
			_rib(a+u*1.35,b-u*1.35,30.,roof-.63,.45,GLASS)
			continue
		var count := maxi(2,roundi(w/5.6))
		for j in count:
			var p := a.lerp(b,j/float(count))
			var q := a.lerp(b,(j+1.)/count)
			if i!=11:
				_rib(p+u*.47,q-u*.47,24.8,29.7,.21,SHUTTER)
				_rib(p,p+u*.46,23.8,30.62,.95,STONE)
			for level in 7:
				var y := 32.03+level*3.65
				if j%4==0:
					_rib(p+u*.55,p+u*1.76,y,y+1.56,.17,GLASS)
				else:
					_rib(p+u*.1,q-u*.08,y+.33,y+1.41,.16,GLASS)
					_rib(p+u*.11,q-u*.06,y+.16,y+.35,.31,IVORY)
		if i!=11:
			_rib(a,b,17.,25.27,5.61,STONE)
			_rib(a,b,30.04,30.38,3.45,PALE)


func streets(cells: Dictionary) -> void:
	_begin(cells,0)
	_verge(3302,3414,1.,.31,.52,true)
	_verge(3414,3438,1.,.52,.11,true)
	_verge(3452,3508,1.,.28,.65,true)
	_verge(3508,3612,1.,.65,.29,true)
	_verge(3472,3578,-1.,1.23,.82,false)
	_begin(cells,1)
	_roads()
	_verge(3612,3754,1.,.29,.14,true)
	_pavement(3582,3746,-1.)
	_pavement(3326,3346,-1.)
	_pavement(4028,4058,-1.)
	_pavement(4386,4460,1.)
	_pavement(4496,4550,-1.)
	_verge(3762,3784,1.,.09,.19,true)
	_verge(3798,3820,1.,.23,.17,true)
	_verge(3860,3892,-1.,.52,.79,true)
	_begin(cells,2)
	_ramp(Roads.POST,3.41,false)
	_verge(3892,3958,-1.,.79,.35,true)
	_verge(3898,3990,1.,.46,.68,true)
	_pavement(3990,4130,1.)
	preload("res://tools/guia/mosque.gd").new(writer).build(st)
	_verge(4152,4238,1.,.25,.52,true)
	_verge(4126,4174,-1.,.27,.33,true)
	_verge(4184,4278,-1.,.54,.83,true)


func _begin(cells: Dictionary,key: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(104,key)]=st


func _shoulder(line: Array,i: int) -> Vector3:
	var p: Vector3 = line[i]
	var previous: Vector3 = line[maxi(0,i-1)]
	var next: Vector3 = line[mini(line.size()-1,i+1)]
	var tangent := p.direction_to(next)+previous.direction_to(p)
	return tangent.cross(Vector3.UP).normalized()


func _small_lamp(p: Vector3,towards: Vector3) -> void:
	var head := p+Vector3.UP*6.75
	var arm := head+towards*1.93+Vector3.UP*.34
	writer._tube(st,p,head,.102,METAL)
	writer._tube(st,head,arm,.063,METAL)
	var end := Vector2(arm.x,arm.z)
	var start := end-Vector2(towards.x,towards.z)*.86
	_beam(start,end,arm.y-.07,arm.y-.07,.42,.18,SHUTTER)
	_beam(start,end,arm.y-.12,arm.y-.12,.34,.067,LIGHT)


func _ramp(line: Array,half: float,bridge: bool,walk := false) -> void:
	# Successive sections use the same cross vector at their shared
	# node. Independent boxes used to leave wedge-shaped cracks here.
	var depth := Vector3.DOWN*(.93 if bridge else 6.35)
	var surface := Color("a6a297") if walk else Color("515454")
	var since_lamp := 14.
	var since_pier := 7.
	var next_dash := 1.4
	for j in range(1,line.size()):
		var a: Vector3=line[j-1]
		var b: Vector3=line[j]
		var n := _shoulder(line,j-1)
		var m := _shoulder(line,j)
		var l := a.distance_to(b)
		_quad(a-n*half,b-m*half,b+m*half,a+n*half,surface)
		_quad(a+n*half+depth,b+m*half+depth,b-m*half+depth,a-n*half+depth,WEATHERED)
		for sign_x: float in [-1.,1.]:
			var p := a+n*(sign_x*half)
			var q := b+m*(sign_x*half)
			var edge := n*sign_x
			var tip := m*sign_x
			var start := Vector2(p.x,p.z)
			var end := Vector2(q.x,q.z)
			if sign_x>0:
				_quad(p,q,q+depth,p+depth,STONE)
			else:
				_quad(p+depth,q+depth,q,p,STONE)
			var open := false
			# Keep the V at each fork and the tunnel portals open.
			if line == Roads.TURN:
				open = (j<4 and sign_x<0.) or j>6
			elif line == Roads.OUT:
				open = (j>=10 and j<=14 and sign_x<0.) or j>=18
			elif line == Roads.INNER:
				open = j in [7,8,9] or j<=1
			elif line == Roads.FORK:
				open = j<=3
			elif line == Roads.LOW:
				open = j<4 or j>line.size()-4
			if open:
				continue
			_beam(start,end,p.y-.27,q.y-.27,.38,.51,STONE)
			if not walk:
				var w := Vector3.UP*.023
				_quad(p-edge*.44+w,q-tip*.44+w,q-tip*.34+w,p-edge*.34+w,Color("e6c562"))
			if line == Roads.LOW or (walk and sign_x>0.):
				continue
			for h: float in [.53,.89,1.16]:
				writer._tube(st,p+Vector3.UP*h,q+Vector3.UP*h,.061,IVORY)
			var count := ceili(l/3.9)
			for k in count:
				var foot := p.lerp(q,k/float(count))
				writer._tube(st,foot,foot+Vector3.UP*1.2,.073,PALE)
		if not walk:
			while next_dash<l:
				var p := a.lerp(b,next_dash/l)+Vector3.UP*.027
				var q := a.lerp(b,minf(1.,(next_dash+1.42)/l))+Vector3.UP*.027
				_quad(p-n*.075,q-m*.075,q+m*.075,p+n*.075,IVORY)
				next_dash+=4.8
			next_dash-=l
		if bridge:
			while since_pier<l:
				var foot := a.lerp(b,since_pier/l)
				var pier := Vector2(foot.x,foot.z)
				if not Roads.near_corridor(pier,Roads.LOW,5.45):
					_post(pier,1.7,foot.y-.87,.78,WEATHERED)
					var v := Vector2(n.x,n.z)*half*.79
					_beam(pier-v,pier+v,foot.y-1.87,foot.y-1.87,1.23,1.03,STONE)
				since_pier+=12.
			since_pier-=l
		if not walk and line!=Roads.LOW and line!=Roads.TURN:
			while since_lamp<l:
				var p := a.lerp(b,since_lamp/l)
				var u := n.lerp(m,since_lamp/l)
				if p.distance_to(line[-1])>6.:
					_small_lamp(p+u*(half-.1),-u)
				since_lamp+=26.
			since_lamp-=l


func _roads() -> void:
	_ramp(Roads.LOW,4.17,false)
	_ramp(Roads.BOSCO,2.98,false)
	_ramp(Roads.SOLO,2.51,false)
	_ramp(Roads.OUT,2.58,true)
	_ramp(Roads.INNER,2.64,true)
	_ramp(Roads.FORK,2.12,true)
	_ramp(Roads.TURN,2.19,true)
	_ramp(Roads.WALK,1.12,false,true)
	# Abutments and the service underpass beneath the hairpin approach.
	var a := Vector2(617.1,-1248.35)
	var b := Vector2(634.66,-1236.1)
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	for t: float in [-1.,1.]:
		_beam(a+n*4.4*t,b+n*4.4*t,4.,4.,.53,10.8,STONE)
		_beam(a+n*4.34*t,b+n*4.34*t,14.08,14.08,.78,.49,IVORY)
	_beam(a,b,14.43,14.43,9.38,.71,WEATHERED)
	# Steps joining the lamp-lined footpath to the upper road.
	for i in 17:
		var y := 20.94-.18*i
		var pos := Vector2(649.82+.365*i,-1132.27+.02*i)
		_box(pos,.39,2.32,11.,y,STONE)
	for t: float in [-1.,1.]:
		var p := Vector2(649.71,-1132.27+t*1.23)
		var q := p+Vector2(6.37,.34)
		_beam(p,q,18.21,15.19,.27,3.12,IVORY)
		writer._tube(st,_xyz(p,21.87),_xyz(q,18.87),.062,JADE)
	# A tapered retaining wall carries the race ribbon above the
	# underpass and flares as the parallel slip road peels away.
	for s in range(3776,3898,4):
		var v: Array=writer.road[s/2]
		var w: Array=writer.road[s/2+2]
		var start := Vector2(v[0],v[2])
		var end := Vector2(w[0],w[2])
		var h := 1.02 if s>=3858 and s<3884 else 6.21
		_beam(start,end,v[1]-h-.21,w[1]-h-.21,8.73,h,WEATHERED)


func _pavement(first: int,last: int,side: float) -> void:
	# The buildings follow several different grades. Share the section
	# ends so daylight cannot show between the sidewalk and the barrier.
	for s in range(first,last,4):
		var a: Array=writer.road[s/2]
		var b: Array=writer.road[mini(s+4,last)/2]
		var outward := Vector2(cos(a[4]),-sin(a[4]))*side
		var end := Vector2(cos(b[4]),-sin(b[4]))*side
		var p: Vector2 = Vector2(a[0],a[2])+outward*(a[3]+.21)
		var q: Vector2 = Vector2(b[0],b[2])+end*(b[3]+.21)
		var left := _xyz(p,a[1]+.12)
		var right := _xyz(q,b[1]+.12)
		var back := _xyz(p+outward*2.73,a[1]+.12)
		var far_edge := _xyz(q+end*2.73,b[1]+.12)
		if side<0.:
			_quad(left,back,far_edge,right,STONE)
		else:
			_quad(left,right,far_edge,back,STONE)
		_beam(p+outward*.11,q+end*.11,a[1]-1.,b[1]-1.,.33,1.17,IVORY)
		_beam(p+outward*2.6,q+end*2.6,a[1]-7.,b[1]-7.,.29,7.11,WEATHERED)

# M Residences. The recessed four-storey leisure block sits above the
# driveway. An open terrace separates it from the smaller apartment bays.
func _clubhouse(ring: PackedVector2Array) -> void:
	const BASE := 15.8
	const DECK := 32.7
	const ROOF := 61.4
	var chalk := Color("dedbd1")
	var trim := Color("595e65")
	writer._block(st,ring,BASE-10.,ROOF,Color("c0bdb2",.795))
	for i: int in [0,1,3,5,7,8]:
		var a := ring[i]
		var b := ring[i+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var width := a.distance_to(b)
		var bays := maxi(1,roundi(width/3.25))
		_rib(a,b,BASE-.55,BASE+3.9,.13,LOBBY)
		writer._rooms(st,a+n*.09,b+n*.09,BASE+3.9,DECK,bays*2,4,Color("29424b"))
		writer._rooms(st,a+n*.04,b+n*.04,DECK,ROOF-.52,bays*2,9,Color("3e5056"))
		for j in bays:
			var p := a.lerp(b,j/float(bays))
			_rib(p,p+u*.31,BASE-1.,DECK,.38,trim)
			_rib(p,p+u*(.37 if j%3==0 else .16),DECK,ROOF,.22,chalk)
		for j in 4:
			var y := BASE+3.81+j*3.22
			_rib(a,b,y,y+.36,.4,trim)
		_rib(a,b,DECK-.52,DECK+.26,.81,chalk)
		for j in 9:
			var y := DECK+(ROOF-DECK-.52)*j/9.
			_rib(a,b,y,y+.76,.21,chalk)
			_rib(a,b,y+.63,y+.81,.38,trim)
		_rib(a,b,ROOF-.52,ROOF,.28,chalk)
