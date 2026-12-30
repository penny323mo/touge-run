extends "res://tools/guia/street_mesh.gd"
## Edifício Seng Vo, on the east side of the lane at Hotel Presidente.
## The map supplies the height and original outline. The frontage is
## clipped to leave the surveyed racing line clear. See R27 references.
const CERAMIC := 154.1/255.
const RENDER := Color("b6b3ab",CERAMIC)
const CHALK := Color("cbc9bd")
const SLAB := Color("756f66",CERAMIC)
const POWDER := Color("526149",CERAMIC)
const REVEAL := Color("444541")
const SASH := Color("b8b5ac")
const JAMB := Color("928f86")
const CLAY := Color("462d29")
const SIGN := Color("f0c277",.592)
const GRILLE := Color("343939")
# Bay-sized units, so that adjacent flats reflect different curtains
# without a separate shader or overlaid glass surfaces.
const PANE: Array[Color] = [
	Color("2a302f",.86), Color("203033",.86), Color("142529",.86),
	Color("21222a",.86), Color("3b3834",.86), Color("161a19",.86),
	Color("284043",.86), Color("213038",.86), Color("404943",.86)
]
# Metres along the 34.35 m frontage. A narrow outer band, two broad
# window strips, and their counterparts on the other side of the core.
const BAYS: Array[float] = [1.08, 2.95, 5.23, 9.35, 11.76, 15.81, 18.54, 22.59, 25.0, 29.12, 31.40, 33.27]


func build(batch: SurfaceTool,ring: PackedVector2Array,base: float,top: float,levels: int) -> void:
	st=batch
	assert(ring.size()==4 and levels==20)
	var a:=ring[1]
	var b:=ring[2]
	var u:=a.direction_to(b)
	var n:=Vector2(u.y,-u.x)
	assert(n.y>.99 and absf(a.distance_to(b)-34.35)<.02)
	# Keep the highest mechanical cap within the mapped height.
	var roof:=top-1.58
	var first:=base+4.02
	var pitch:=(roof-.66-first)/(levels-1)
	writer._block(st,ring,base-3.,roof-.26,RENDER)
	# Recessed ground floor. Buses obscure the trade names in the survey.
	# Leave the entrances unlabelled and keep the upper association fascia.
	_entrances(a,b,u,n,base,first)
	for bay in BAYS.size()-1:
		var p:=a+u*BAYS[bay]
		var q:=a+u*BAYS[bay+1]
		var w:=p.distance_to(q)
		if bay%2==1:
			_services(p,q,u,n,first,pitch,levels-1)
		else:
			_windows(p,q,u,n,first,pitch,levels-1,bay)
		# The compressors are mounted on the parapet beside a window,
		# not each at the centre of an opening. Vary the missing units.
		for floor_id in range(1,levels-1):
			var code:=(floor_id*19+bay*7+floor_id*bay)%29
			if code<10 or (bay==3 and floor_id==1):
				continue
			var y:=first+floor_id*pitch+.34+(code%3)*.067
			var c:=p+u*(.53 if code%2==0 else w-.53)
			_compressor(c+n*.27,u,n,y,floor_id<=6)
			if code>=23 and w>3.8:
				_compressor(q-u*.53+n*.27 if code%2==0 else p+u*.53+n*.27,u,n,y+.09,false)
	# Brown background below the second-storey windows of the western half.
	var sign:=b-u*8.96
	var line:=first+pitch+.34
	_rib(sign-u*7.63,sign+u*7.63,line-.54,line+.56,.76,CLAY)
	_rib(sign-u*7.64,sign+u*7.64,line+.52,line+.60,.84,SLAB)
	_raised_letters(sign+n*.833+u*.84,n,line,6.55,.72,.072,"澳 門 潮 州 同 鄉 會",SIGN,680)
	# Both small side inscriptions are visible on the fascia. Flat
	# lettering remains in the same mesh as the raised Chinese type.
	writer._letter(st,sign+u*5.94,n,line+.153,.817,"ASSOCIAÇÃO DOS CONTERRÂNEOS",SIGN,.302,.304,400)
	writer._letter(st,sign+u*6.20,n,line-.137,.817,"DE CHIO CHAO DE MACAU",SIGN,.302,.304,400)
	writer._letter(st,sign-u*5.77,n,line+.153,.817,"CHAO ZHAO NATIVES",SIGN,.397,.34,400)
	writer._letter(st,sign-u*5.77,n,line-.137,.817,"ASSOCIATION MACAU",SIGN,.397,.34,400)
	for i in 7:
		var lamp:=sign+u*((i-3)*.992+.84)
		_beam(lamp+n*.72,lamp+n*1.08,line+.61,line+.79,.061,.049,DARK)
		_lamp(lamp+n*1.02,lamp+n*1.16,line+.74,line+.69,.18,.092)
	# The service road and hotel gap expose both ends of the building.
	# Keep the pale end wall largely solid, with a recessed stair strip.
	for side in [0,2]:
		var p:=ring[side]
		var q:=ring[side+1]
		var axis:=p.direction_to(q)
		var out:=Vector2(axis.y,-axis.x)
		var start:=p.lerp(q,.31 if side==0 else .69)
		_rib(p,q,base,first,.07,SLAB)
		_rib(p,q,first-.32,first,.44,JAMB)
		_rib(p,q,roof-.91,roof-.65,.24,CHALK)
		_rib(start-axis*.99,start+axis*.99,first,roof-.84,.11,POWDER)
		writer._rooms(st,start-axis*.82+out*.13,start+axis*.82+out*.13,first,roof-.9,2,levels-1,REVEAL)
		for j in levels-1:
			var y:=first+j*pitch
			_rib(start-axis*.93,start+axis*.93,y,y+1.06,.23,JAMB)
			_rib(start-axis*.95,start+axis*.95,y+1.04,y+1.14,.38,SLAB)
	# A shallow parapet with the stair head and tank set behind it.
	for i in ring.size():
		_rib(ring[i],ring[(i+1)%4],roof-.66,roof,.16,RENDER)
		_rib(ring[i],ring[(i+1)%4],roof-.09,roof,.29,CHALK)
	var lift:=a.lerp(b,.51)-n*5.8
	_box(lift,7.8,4.0,roof-.26,roof+1.41,JAMB)
	_box(lift,8.07,4.2,roof+1.41,top,SLAB)
	# A round housing is visible to the east of the lift head in the
	# street photograph. Its depth cannot be read from the ground.
	var vent:=lift-u*6.87+n*.53
	var barrel:=PackedVector2Array()
	var cap:=PackedVector2Array()
	for i in 12:
		var direction:=Vector2.from_angle(TAU*i/12.)
		barrel.append(vent+direction*1.31)
		cap.append(vent+direction*1.38)
	writer._block(st,barrel,roof-.26,roof+1.28,SLAB)
	writer._block(st,cap,roof+1.28,roof+1.42,SASH)


func _windows(p: Vector2,q: Vector2,u: Vector2,n: Vector2,first: float,pitch: float,storeys: int,bay: int) -> void:
	var panes:=3 if p.distance_to(q)<2.2 else 6
	var top:=first+storeys*pitch
	# One row of awning lights above the sliding window, with most
	# rail and sash sections continuous through all upper storeys.
	for i in panes+1:
		var bar:=p.lerp(q,float(i)/panes)
		_rib(bar-u*.026,bar+u*.026,first,top,.117,SASH if i%3 else JAMB)
	for j in storeys:
		var y:=first+j*pitch
		var mark:=(bay*17+j*13)%11
		_panes(p+n*.047,q+n*.047,n,y,y+pitch,panes,bay,j,storeys)
		_rib(p,q,y+pitch-.568,y+pitch-.506,.089,SLAB)
		var paint:=POWDER if mark else Color("65735d",CERAMIC)
		_rib(p,q,y,y+1.39,.218,paint)
		_rib(p,q,y+1.37,y+1.46,.277,SASH)
		_rib(p,q,y+pitch-.19,y+pitch,.28,SLAB)
		_rib(p,q,y+pitch-.065,y+pitch,.32,CHALK)
		# A few projecting casements, hinged on alternate sides.
		if mark in [2,6] and j<12:
			var bay_width:=p.distance_to(q)/panes
			var left:=p+u*bay_width*(1 if mark==2 else panes-2)+n*.142
			var right:=left+u*(bay_width*.83)+n*.198
			_rib(left,right,y+1.47,y+pitch-.2,.042,GLASS)
			_rib(left,right,y+1.47,y+1.55,.062,SASH)
			_rib(left,right,y+pitch-.28,y+pitch-.2,.062,SASH)


func _panes(p: Vector2,q: Vector2,n: Vector2,y: float,hi: float,count: int,bay: int,floor_id: int,storeys: int) -> void:
	# Preserve the room UVs across the dividers and individual lights.
	var seed:=posmod(roundi(p.x),41)
	var row:=(17*bay+floor_id*11+floor_id*bay)%PANE.size()
	st.set_normal(_xyz(n,0.))
	for i in count:
		var light:=PANE[row]
		# The street has both gauzy curtains and bare glass. Never
		# vary every pane independently as though it were its own room.
		var blind:=(row==1 and i<=count/2) or (row==4 and i>=count-2) or (floor_id==1 and i==1)
		if blind:
			light=Color("85877d",.86) if row==1 else Color("656962",.86)
		elif (i+floor_id*3+bay)%9==2:
			light=PANE[5]
		var left:=p.lerp(q,float(i)/count)
		var right:=p.lerp(q,float(i+1)/count)
		for v: int in [0,1,2,2,1,3]:
			var a:=left if v%2==0 else right
			st.set_color(light if v<2 else light.darkened(.28))
			st.set_uv(Vector2(seed+i+v%2,storeys-floor_id-(1 if v>=2 else 0)))
			st.add_vertex(_xyz(a,y if v<2 else hi))


func _services(p: Vector2,q: Vector2,u: Vector2,n: Vector2,first: float,pitch: float,storeys: int) -> void:
	for j in storeys:
		var y:=first+j*pitch
		_rib(p,q,y,y+pitch-.84,.164,RENDER)
		_rib(p+u*.087,q-u*.087,y+pitch-.83,y+pitch-.20,.049,REVEAL)
		_rib(p,q,y+pitch-.87,y+pitch-.76,.525,SLAB)
		_rib(p,q,y+pitch-.22,y+pitch-.06,.569,JAMB)
		_rib(p,q,y+pitch-.11,y+pitch,.38,RENDER)
		if j<8:
			var mid:=p.lerp(q,.47)
			_rib(mid,mid+u*.048,y+pitch-.79,y+pitch-.2,.11,SASH)


func _compressor(c: Vector2,u: Vector2,n: Vector2,y: float,detail: bool) -> void:
	_rib(c-u*.404,c+u*.404,y,y+.525,.381,CHALK)
	var v:=c+n*.39+u*.097
	if detail:
		# Compressors have a round recessed grille and wall bracket.
		for i in 10:
			var a:=Vector2.from_angle(i*TAU/10.)*.211
			var b:=Vector2.from_angle((i+1)*TAU/10.)*.211
			st.set_normal(_xyz(n,0.))
			st.set_color(GRILLE)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(_xyz(v,y+.26))
			st.add_vertex(_xyz(v+u*a.x,y+.26+a.y))
			st.add_vertex(_xyz(v+u*b.x,y+.26+b.y))
		# Projecting cage, grille and the two brackets below it.
		for j in 4:
			var height:=y+.117+j*.096
			var half:=.137 if j==0 or j==3 else .199
			_rib(v-u*half,v+u*half,height,height+.020,.024,SLAB)
		for side: float in [-.314,.314]:
			_rib(c+u*side,c+u*(side+.045),y-.075,y,.42,REVEAL)
		_rib(c-u*.43,c+u*.43,y-.056,y,.42,REVEAL)
		_rib(c-u*.338+n*.387,c-u*.23+n*.387,y+.348,y+.431,.022,SLAB)
	else:
		_quad(_xyz(v-u*.188,y+.077),_xyz(v+u*.188,y+.077),_xyz(v+u*.188,y+.449),_xyz(v-u*.188,y+.449),GRILLE)


func _entrances(a: Vector2,b: Vector2,u: Vector2,n: Vector2,base: float,first: float) -> void:
	_rib(a,b,base-.36,base+.16,.97,SLAB)
	_rib(a,b,first-.67,first-.17,1.23,REVEAL)
	_rib(a,b,first-.19,first,1.31,JAMB)
	for j in 8:
		var p:=a.lerp(b,j/8.)
		var q:=a.lerp(b,(j+1.)/8.)
		_rib(p,q,base+.16,first-.67,.088,LOBBY)
		_rib(p,p+u*.475,base-.33,first-.67,.938,SLAB)
		_rib(p-u*.018,p+u*.503,base-.21,base+.64,.969,REVEAL)
		for i in range(1,4):
			var post:=p.lerp(q,i*.25)
			_rib(post,post+u*.084,base+.16,first-.67,.19,METAL)
		var c:=p.lerp(q,.55)
		_rib(p+u*.475,q,first-.92,first-.70,.29,BRONZE if j in [0,1,6] else REVEAL)
		_rib(p+u*.475,q,base+2.44,base+2.54,.25,METAL)
		if j in [0,2,3,5,7]:
			# A pair of doors with brass pulls and two shallow steps.
			_rib(p+u*.56,q-u*.12,base+.16,base+.255,.617,SLAB)
			for hand: float in [-.09,.09]:
				var pull:=p.lerp(q,.50)+u*hand+n*.235
				_rib(pull,pull+u*.043,base+.87,base+1.74,.062,BRONZE)
		else:
			# Older stalls leave a low opaque kick panel below glass.
			_rib(p+u*.48,q,base+.16,base+.87,.245,DARK)
			_rib(p+u*.48,q,base+.87,base+.93,.295,METAL)
		_lamp(c-u*.481+n*.731,c+u*.481+n*.731,first-.747,first-.747,.143,.062)
