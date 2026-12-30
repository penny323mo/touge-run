extends "res://tools/guia/hill_mesh.gd"
## Northern street wall between Shanghai Street and the Lisboa stands.
## Each podium and its towers are separate Guia survey parcels. Use one
## shared floor datum per group. Never extend tower glazing through a shop.

const TOU_DECK := 16.44
const HOI_DECK := 22.39
const ON_DECK := 16.23
const KAM_DECK := 14.43
# The residential floors and terraces continue through the joint between
# Fai and Wa. Their mapped tops include the stepped service roofs.
enum Kam { FAI, WA, POU, PIK }
const KAM_FLOOR := 3.09
const KAM_CAP := 1.16
const KAM_TILE := 154.1/255.
const KAM_GLASS: Array[Color] = [
	Color("2e4145",.86),Color("434a49",.86),Color("272f31",.86),
	Color("47524d",.86),Color("22292e",.86),Color("2f3a3a",.86),
	Color("576566",.86),Color("313231",.86),Color("24353a",.86)
]
const BISCUIT := Color("e0cca2")
const TILE := Color("cac5b2",.795)
const PEWTER := Color("636869")
const SALT := Color("e8e1ca")


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st = batch
	match id:
		# Shanghai Street. Flats at I Tou and I Pou occupy floors 5–22.
		840970410:
			_plinth(ring,base,TOU_DECK,0)
		205784403:
			_flats(ring,TOU_DECK,roof,18,[1,2,3,4,5,6,7],0)
		205784534:
			_flats(ring,TOU_DECK,roof,18,[2,3,4,5,6,7],0)
		# The projecting rooms of I Hoi and I San have semicircular ends.
		840970409:
			_plinth(ring,base,HOI_DECK,1)
		205784384:
			_flats(ring,HOI_DECK,roof,24,[0,1,2,3,4,5,6],1)
			_bow(ring,3,.61,HOI_DECK,roof,24)
			_bow(ring,5,.49,HOI_DECK,roof,24)
		205784390:
			_flats(ring,HOI_DECK,roof,24,[4,5,6,7,8,9,10],1)
			_bow(ring,7,.52,HOI_DECK,roof,24)
		# I On is set behind the President Hotel, across the side street.
		205784454:
			_plinth(ring,base,ON_DECK,2)
		1201888820:
			_flats(ring,ON_DECK,roof,20,[5,6,7,8,9,10,11],2)
		# The four Kam towers share a shop arcade opposite the stands.
		# In the map only Kam Fai carries an explicit floor count (20).
		347053174:
			_kam_arcade(ring,base)
		347053231:
			_kam_flats(ring,roof,16,Kam.WA)
		347053232:
			_kam_flats(ring,roof,17,Kam.FAI)
		347053230:
			_kam_flats(ring,roof,17,Kam.PIK)
		347053228:
			_kam_flats(ring,roof,17,Kam.POU)
		_:
			return false
	return true


# Flush spandrels use one face. Reserve closed extrusions for the
# balcony fronts, projecting sills and frames visible from the track.
func _panel(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(b,lo),_xyz(b,hi),_xyz(a,hi),paint)


func _plinth(ring: PackedVector2Array,base: float,roof: float,style: int) -> void:
	var wall := TILE if style!=1 else Color("b5b3a7",.795)
	var trim := [Color("597b74"),Color("765c4f"),Color("899496")]
	var band: Color = trim[style]
	writer._block(st,ring,base-5.,roof,wall)
	for j in ring.size():
		var a := ring[j]
		var b := ring[(j+1)%4]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		# Survey polygons do not share the same first vertex. Pick
		# the southern elevation by its outward normal after winding.
		if n.y<-.75:
			continue
		var street := n.y>.75
		var length := a.distance_to(b)
		var count := maxi(3,roundi(length/4.32))
		var first := base+4.41
		var steps := 4 if style==1 else 3
		var pitch := (roof-first-.33)/steps
		_rib(a,b,first,first+.45,1.81,band)
		_rib(a,b,first-.12,first,1.9,IVORY)
		_rib(a,b,roof-.38,roof,.58,band)
		_rib(a,b,base+.03,base+.21,2.09,WEATHERED)
		for i in count:
			var p := a.lerp(b,float(i)/count)
			var q := a.lerp(b,(i+1.)/count)
			var gate := i==count/2 and street
			_panel(p+n*.12,q+n*.12,base+.24,first-.03,LOBBY if gate or i%3 else SHUTTER)
			_rib(p,q,base+3.43,first-.17,.24,band if gate else IRON)
			_rib(p+u*.13,p+u*.61,base-.16,first,1.36,wall)
			_rib(p+u*.09,p+u*.65,base+.05,base+.76,1.4,PEWTER)
			var middle := p.lerp(q,.54)
			_rib(middle,middle+u*.09,base+.21,base+3.5,.21,METAL)
			if gate:
				_rib(p,q,first-.53,first-.42,1.88,WARM)
				for v: float in [-.28,.28]:
					_rib(middle+u*v,middle+u*(v+.04),base+1.07,base+2.23,.29,BRONZE)
			if street and i%2==0:
				_lamp(middle+n*1.04,middle+n*1.61,first-.23,first-.13,.21,.04)
			for k in steps:
				var y := first+k*pitch+.57
				var off := n*(.12+.07*(k%2))
				var trim_w := .33 if style!=1 else .56
				_panel(p+off+u*trim_w,q+off-u*trim_w,y,y+pitch-.84,GLASS if k>0 else ROOM)
				_panel(p+off*1.1,q+off*1.1,y+pitch-.83,y+pitch-.61,band)
				if style==1 and street:
					for l in 3:
						var h := y+l*.44
						_rib(p+u*.22,q-u*.22,h,h+.081,.31,PEWTER)
		var marker := a.lerp(b,.5)+n*1.63
		if street and style!=2:
			_rib(marker-u*3.66,marker+u*3.66,base+3.64,first+.37,.4,IRON)
			writer._letter(st,marker,n,base+4.18,.46,"怡 濤 閣" if style==0 else "怡 海 閣",WARM,1.37,1.14)


func _flats(ring: PackedVector2Array,deck: float,roof: float,rows: int,exposed: Array,style: int) -> void:
	var porcelain := [Color("d1c2a4",.795),Color("d6d6cc",.795),Color("bab8a9",.795)]
	var reveals := [Color("54726f"),Color("805e54"),Color("516875")]
	var wall: Color = porcelain[style]
	var reveal: Color = reveals[style]
	var finish := roof-.91
	var pitch := (finish-deck)/rows
	writer._block(st,ring,deck-.18,roof,wall)
	for j in ring.size():
		var a := ring[j]
		var b := ring[(j+1)%ring.size()]
		var span := a.distance_to(b)
		if span<3.14:
			continue
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var count := maxi(1,roundi(span/3.17))
		writer._rooms(st,a+n*.034,b+n*.034,deck+.12,finish,count*2,rows,Color("304342"))
		if not j in exposed:
			continue
		_rib(a,b,finish,roof,.44,wall)
		_rib(a,b,roof-.21,roof,.59,IVORY)
		for k in count+1:
			var p := a.lerp(b,float(k)/count)
			var heavy := k==0 or k==count or k%3==1
			var w := .31 if heavy else .067
			_rib(p-u*w,p+u*w,deck,finish,.34 if heavy else .112,wall if heavy else reveal)
		var front := span>=10. and n.y>.57
		for i in rows:
			var y := deck+i*pitch
			_panel(a+n*.15,b+n*.15,y,y+pitch*.31,wall)
			_panel(a+n*.16,b+n*.16,y+pitch*.3,y+pitch*.38,reveal)
			_panel(a+n*.137,b+n*.137,y+pitch*.86,y+pitch,wall)
			if not front or style==1:
				continue
			var from := a+u*.28
			var to := a+u*(span/count-.17)
			_rib(from,to,y,y+.29,.92,wall)
			_panel(from+n*.87,to+n*.87,y+.27,y+1.01,Color("385751",.95))
			_rib(from,to,y+1.01,y+1.13,.93,IVORY)
			if i<8:
				_condenser(b-u*1.11+n*.22,u,n,y+1.02,style+i)


func _bow(ring: PackedVector2Array,j: int,t: float,lo: float,hi: float,rows: int) -> void:
	var a := ring[j]
	var b := ring[(j+1)%ring.size()]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var c := a.lerp(b,t)+n*.16
	var last := c-u*1.53
	var pitch := (hi-lo-.41)/rows
	for i in 6:
		var angle := (i+1)*PI/6.
		var p := c-u*(1.53*cos(angle))+n*(1.32*sin(angle))
		_panel(last,p,lo,hi-.16,Color("446468",.95))
		_rib(last,last+last.direction_to(p)*.06,lo,hi,.093,IVORY)
		for k in rows:
			var y := lo+pitch*k
			_panel(last+n*.09,p+n*.09,y,y+.79,PORCELAIN)
		_rib(last,p,hi-.51,hi,.23,SALT)
		last=p


func _condenser(p: Vector2,u: Vector2,n: Vector2,lo: float,seed_id: int) -> void:
	var casing := Color("bba98c") if seed_id%3 else Color("d3cfc0")
	_rib(p-u*.41,p+u*.41,lo,lo+.53,.39,casing)
	_panel(p-u*.31+n*.407,p+u*.22+n*.407,lo+.087,lo+.44,PEWTER)


func _kam_flats(ring: PackedVector2Array,roof: float,rows: int,kind: Kam) -> void:
	var finish := KAM_DECK+rows*KAM_FLOOR
	var crown := finish+KAM_CAP
	assert(ring.size()==4 and crown<roof)
	for j in 4:
		var a := ring[j]
		var b := ring[(j+1)%4]
		# The two front lots use exactly the same dividing edge.
		# Only Fai's exposed upper gable belongs in the exterior mesh.
		if kind==Kam.WA and j==3:
			continue
		if kind==Kam.FAI and j==1:
			_panel(a,b,crown-KAM_FLOOR,crown,Color("bdb9af",KAM_TILE))
			continue
		_kam_wall(a,b,j,kind,rows)
		# The first and last outer corners have real mitred returns.
		if j==2 and kind in [Kam.WA,Kam.FAI,Kam.PIK]:
			_kam_terraces(ring,kind,rows)
	_quad(_xyz(ring[0],crown),_xyz(ring[1],crown),_xyz(ring[2],crown),_xyz(ring[3],crown),PEWTER)
	_kam_plant(ring,kind,crown,roof)


# Pairs of window jambs, in order along each surveyed edge. The east
# end of Wa has a stack of stair lights and a mostly blind upper wall.
# Pou's return is visible through the court between Wa and Pik.
func _kam_bays(kind: Kam,side: int) -> Array:
	if side==2:
		match kind:
			Kam.WA: return [.032,.195, .242,.439, .495,.689, .762,.949]
			Kam.FAI: return [.045,.239, .289,.475, .534,.743, .795,.968]
			Kam.PIK: return [.035,.213, .247,.399, .478,.643, .675,.808, .862,.966]
			Kam.POU: return [.057,.195, .301,.477, .541,.714, .816,.951]
	if side==1:
		match kind:
			Kam.WA: return [.069,.136, .228,.293, .417,.481, .544,.683, .759,.934]
			Kam.PIK: return [.078,.182, .339,.394, .525,.592, .684,.959]
			Kam.POU: return [.058,.198, .272,.357, .562,.704, .773,.944]
	if side==3:
		return [.078,.288, .393,.455, .617,.763, .84,.929]
	return [.086,.208, .289,.409, .561,.715, .807,.921]


func _kam_wall(a: Vector2,b: Vector2,side: int,kind: Kam,rows: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var front := side==2 and kind in [Kam.FAI,Kam.WA]
	var balcony := front or (kind==Kam.PIK and side==1)
	var east := side==1 and kind==Kam.WA
	var court := kind==Kam.PIK and side==2
	var detail := side in [1,2] or (kind==Kam.FAI and side==3)
	var slots := _kam_bays(kind,side)
	var wall := Color("a29f95",KAM_TILE)
	if front:
		wall=Color("a49e8f",KAM_TILE)
	elif east:
		wall=Color("d8d4c9",KAM_TILE)
	elif court:
		wall=Color("908e86",KAM_TILE)
	elif side==1:
		wall=Color("ded0b8",KAM_TILE) if balcony else Color("c1bdb4",KAM_TILE)
	var finish := KAM_DECK+rows*KAM_FLOOR
	_panel(a,b,finish,finish+KAM_CAP,wall)
	# Leave the service wall above the uppermost stair windows plain.
	if east:
		var stack := a.lerp(b,.502)
		_rib(stack-u*.078,stack+u*.078,KAM_DECK,KAM_DECK+10*KAM_FLOOR,.22,Color("a6a49c"))
	for k in rows:
		var y := KAM_DECK+k*KAM_FLOOR
		var sill := y+(1.25 if balcony else 1.13)
		var head := y+KAM_FLOOR-(.36 if balcony else .46)
		var paint := wall.darkened(.058 if (k+kind*3)%7 in [0,1] else 0.)
		_panel(a,b,y,sill,paint)
		_panel(a,b,head,y+KAM_FLOOR,paint.darkened(.13 if balcony else .045))
		if not balcony and detail:
			var cut := .92 if court else (1.62 if kind==Kam.FAI else 0.)
			_rib(a+u*cut,b-u*(1.11 if east else 0.),y+.08,y+.217,.19,paint.darkened(.24))
		# Two of the screened galleries on Pik span a pair of flats.
		# Reserve their full footprint before placing individual units.
		var first := -1
		var last := -1
		if court and k in [3,8,9,12]:
			first=1 if k in [3,12] else 2
			last=first+(1 if k in [8,12] else 0)
		var prev := a
		for j in slots.size()/2:
			if east and j<3 and k>=13:
				continue
			var p := a.lerp(b,slots[2*j])
			var q := a.lerp(b,slots[2*j+1])
			var mark := (k*17+j*11+k*j*3+kind*7+side*13)%37
			_panel(prev,p,sill,head,paint)
			_kam_window(p,q,sill,head,k,mark,detail)
			prev=q
			if not detail:
				continue
			if j>=first and j<=last:
				if j==first:
					_kam_grille(p,a.lerp(b,slots[2*last+1]),sill,head,.74,k)
				continue
			var cage := (front and mark in [1,7,21,22]) or (court and mark in [5,14,18,24,30])
			if cage:
				_kam_grille(p,q,sill,head,.66 if front else .49,mark)
			# Individual compressors sit off-centre, most of them in
			# groups on Pik's court elevation and opposite the stands.
			if (front or court) and mark<21 and not cage:
				var c := p.lerp(q,.19 if mark%2 else .81)
				_kam_air(c+n*(.51 if front else .0),u,n,y+(1.16 if front else .61),mark)
			elif (east and k<10 and k not in [4,7] and j>=3 and mark<23) or (not east and side==1 and mark<8):
				_kam_air(p.lerp(q,.5),u,n,y+.58 if not balcony else y+1.29,mark)
		_panel(prev,b,sill,head,paint)
		if east:
			_kam_wa_return(a,b,y,k)


# A single room UV remains anchored to its flat even when a sliding
# sash or drawn curtain splits the opening. All jambs and panes share
# exact boundaries with the surrounding solid wall.
func _kam_window(p: Vector2,q: Vector2,lo: float,hi: float,row: int,mark: int,detail: bool) -> void:
	var u := p.direction_to(q)
	var width := p.distance_to(q)
	var panes := 1
	if detail and width>1.39:
		panes=3 if width>2.64 and mark%4 else 2
	var seed_x := posmod(roundi(p.x*2.+p.y*3.),83)
	var sash := Color("b7b6ad") if mark%5 else Color("73746d")
	var tint := KAM_GLASS[mark%KAM_GLASS.size()]
	var prev := p
	for i in panes:
		var end := q if i==panes-1 else p.lerp(q,(i+1.)/panes)-u*.053
		var paint := tint
		if (mark==8 or mark==22 or mark==31) and i==0:
			paint=Color("797c71",.86)
		st.set_normal(Vector3(u.y,0.,-u.x))
		for v: int in [0,1,2,2,1,3]:
			var point := prev if v%2==0 else end
			st.set_uv(Vector2(seed_x+(i+v%2)/float(panes),row+(1 if v<2 else 0)))
			st.set_color(paint if v<2 else paint.darkened(.38))
			st.add_vertex(_xyz(point,lo if v<2 else hi))
		if i<panes-1:
			prev=end+u*.106
			_panel(end,prev,lo,hi,sash)


# The upper galleries on Wa are dark enclosed additions. They stop
# below the last two storeys and the bare service core remains visible.
func _kam_wa_return(a: Vector2,b: Vector2,y: float,k: int) -> void:
	if k in [10,11,12]:
		var start := a.lerp(b,.027 if k!=12 else .57)
		var end := a.lerp(b,.967 if k!=10 else .54)
		_kam_grille(start,end,y+.86,y+2.88,.74,k,true)
	elif k in [4,7,13,14]:
		_kam_grille(a.lerp(b,.693),a.lerp(b,.973),y+1.04,y+2.77,.64,k)
	elif k==9:
		_kam_grille(a.lerp(b,.037),a.lerp(b,.47),y+1.06,y+2.62,.59,k)


func _kam_grille(p: Vector2,q: Vector2,lo: float,hi: float,depth: float,mark: int,enclosed := false) -> void:
	var u := p.direction_to(q)
	var n := Vector2(u.y,-u.x)
	var a := p+n*depth
	var b := q+n*depth
	var steel := Color("534f49") if mark%3 else Color("67655e")
	var ledge := Color("685f56") if enclosed else Color("89857c")
	_rib(p,q,lo-.073,lo,depth+.066,ledge)
	_rib(p,q,hi,hi+.106,depth+.073,ledge)
	_panel(p,a,lo,hi,steel)
	_panel(b,q,lo,hi,steel)
	if enclosed:
		_panel(a,b,lo,lo+.37,Color("4d4742"))
		_panel(a,b,lo+.37,hi,Color("25272a"))
	elif mark in [8,12]:
		_panel(p+n*.28,q+n*.28,lo,hi,Color("35565a"))
	var posts := maxi(3,roundi(p.distance_to(q)/(.69 if enclosed else .43)))
	var offset := n*.065 if enclosed else Vector2.ZERO
	# Narrow outer bars, with a heavier rail at the lower third.
	for i in posts+1:
		var foot := a.lerp(b,i/float(posts))+offset
		_panel(foot-u*.044,foot+u*.044,lo,hi,steel)
	_panel(a+n*.111,b+n*.111,lo+.42,lo+.54,steel)


func _kam_air(c: Vector2,u: Vector2,n: Vector2,lo: float,mark: int) -> void:
	var casing := Color("c9c5b7") if mark%3 else Color("a39b8a")
	_rib(c-u*.462,c+u*.462,lo,lo+.58,.416,casing)
	var fan := c+n*.475+u*.083
	var grille := Color("424641")
	if mark%3:
		_panel(fan-u*.203,fan+u*.203,lo+.087,lo+.485,grille)
	else:
		# The forward faces of the larger units have a round grille.
		st.set_normal(_xyz(n,0.))
		st.set_uv(Vector2.ZERO)
		st.set_color(grille)
		for i in 8:
			var a := Vector2.from_angle(i*TAU/8.)*.218
			var b := Vector2.from_angle((i+1)*TAU/8.)*.218
			st.add_vertex(_xyz(fan,lo+.29))
			st.add_vertex(_xyz(fan+u*a.x,lo+.29+a.y))
			st.add_vertex(_xyz(fan+u*b.x,lo+.29+b.y))


# Fai and Wa share the long, pale balcony front. Pik instead has
# the full run on its east side and only a short lip facing the court.
func _kam_terraces(ring: PackedVector2Array,kind: Kam,rows: int) -> void:
	var west := kind==Kam.FAI
	var corner := 3 if west else 2
	var p := ring[corner-1]
	var turn := ring[corner]
	var q := ring[(corner+1)%4]
	var u := p.direction_to(turn)
	var v := turn.direction_to(q)
	var n := Vector2(u.y,-u.x)
	var m := Vector2(v.y,-v.x)
	var left := 1.16 if west else .855
	var right := .855 if west else 1.16
	# Intersect the two offset lines even when the survey corner isn't
	# square. Both wings use this one section, with no interior end cap.
	var dot := n.dot(m)
	var mitre := (n*(left-dot*right)+m*(right-dot*left))/(1.-dot*dot)
	var sand := Color("b7a88e",KAM_TILE)
	var cream := Color("dfc7a0",KAM_TILE)
	for k in rows+1:
		var y := KAM_DECK+k*KAM_FLOOR
		var tone := .085 if k in [5,11,12] else .0
		if west:
			_kam_ledge(p,turn,Vector2.DOWN*left,mitre,y,sand.darkened(tone),k==rows,false)
			_kam_ledge(turn,turn+v*1.53,mitre,m*right,y,cream.darkened(tone),false,true)
		elif kind==Kam.WA:
			var length := .24 if k in [4,7,10,11,12,13,14] else 1.01
			_kam_ledge(turn-u*length,turn,n*left,mitre,y,cream.darkened(tone),true,false)
			_kam_ledge(turn,q,mitre,Vector2.DOWN*right,y,sand.darkened(tone),false,false)
		else:
			_kam_ledge(p,turn,n*left,mitre,y,cream.darkened(tone),true,false)
			_kam_ledge(turn,turn+v*.82,mitre,m*right,y,sand.darkened(tone),false,true)


func _kam_ledge(p: Vector2,q: Vector2,dp: Vector2,dq: Vector2,y: float,paint: Color,first: bool,last: bool) -> void:
	# The projecting blade slopes back to the sill. Lift only the lowest
	# soffit clear of the existing arcade's horizontal roof faces.
	var lo := y+.061 if is_equal_approx(y,KAM_DECK) else y
	var hi := y+KAM_CAP
	var a := _xyz(p+dp,lo)
	var b := _xyz(q+dq,lo)
	var c := _xyz(q+dq*.72,hi)
	var d := _xyz(p+dp*.72,hi)
	_quad(_xyz(p,lo),_xyz(q,lo),b,a,Color("655d54"))
	_quad(a,b,c,d,paint)
	_quad(d,c,_xyz(q,hi),_xyz(p,hi),paint.darkened(.18))
	if first:
		_quad(_xyz(p,lo),a,d,_xyz(p,hi),paint)
	if last:
		_quad(b,_xyz(q,lo),_xyz(q,hi),c,paint)


func _kam_plant(ring: PackedVector2Array,kind: Kam,crown: float,roof: float) -> void:
	# Low, inset lift heads only. The tall fin beyond Pik in the street
	# photographs belongs to the Grand Lisboa on a different parcel.
	var start := .12 if kind==Kam.WA else .31
	var end := .84 if kind==Kam.PIK else .74
	var back := ring[0].lerp(ring[3],.18)
	var front := ring[0].lerp(ring[3],.56)
	var far := ring[1].lerp(ring[2],.18)
	var near_edge := ring[1].lerp(ring[2],.56)
	var head := PackedVector2Array([back.lerp(far,start),back.lerp(far,end),
			front.lerp(near_edge,end),front.lerp(near_edge,start)])
	writer._block(st,head,crown,roof,Color("b6b1a5",KAM_TILE))
	for side: int in [1,2]:
		var a := head[side]
		var b := head[side+1]
		_rib(a,b,roof-.175,roof,.125,Color("8c887e"))
		if roof-crown>1.8:
			_rib(a.lerp(b,.16),a.lerp(b,.47),crown+.48,crown+1.28,.096,Color("626259"))


func _kam_arcade(ring: PackedVector2Array,base: float) -> void:
	# Three visible commercial levels below the residential balconies.
	# 347053174 has no observed height, only a generic map fallback.
	writer._block(st,ring,base-3.,KAM_DECK,Color("aba18e",.795))
	for j: int in [1,2,3]:
		var a := ring[j]
		var b := ring[(j+1)%4]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var street := j==2
		var count := 12 if street else 9
		var canopy := base+4.13
		_rib(a,b,base-.39,base+.29,2.76,Color("978e7f"))
		_rib(a,b,canopy-.26,canopy+.18,2.23,Color("504136"))
		_rib(a,b,canopy+.19,canopy+.99,1.85,Color("544e43"))
		_rib(a,b,base+7.63,base+8.07,1.29,BISCUIT)
		_rib(a,b,KAM_DECK-1.28,KAM_DECK,.83,SALT)
		_rib(a,b,KAM_DECK-.18,KAM_DECK,1.1,IVORY)
		for i in count:
			var p := a.lerp(b,float(i)/count)
			var q := a.lerp(b,(i+1.)/count)
			var middle := p.lerp(q,.5)
			var shop := street and i<8
			var frame := Color("7e3423") if shop else PEWTER
			_panel(p+n*.17,q+n*.17,base+.29,canopy-.24,LOBBY if shop or i%3 else SHUTTER)
			_rib(middle-u*.059,middle+u*.059,base+.27,canopy-.2,.29,frame)
			_rib(p,q,base+3.28,base+3.64,.38,frame)
			# Paired columns and individual lamps under the shop soffit.
			if i%2==0:
				for off: float in [.22,.69]:
					_post(p+u*off+n*1.53,base+.12,canopy-.26,.19,PORCELAIN)
			_beam(middle+n*.83,middle+n*1.58,canopy-.39,canopy-.32,.16,.08,WARM)
			_panel(p+n*.21,q+n*.21,canopy+1.,base+7.64,LOBBY if shop else GLASS)
			_rib(p,p+u*.127,canopy+1.,base+7.64,.33,frame)
			_panel(p+n*.19,q+n*.19,base+8.08,KAM_DECK-1.27,GLASS)
			for k in 2:
				var p0 := p.lerp(q,k*.5)
				_rib(p0,p0+u*.21,base+8.09,KAM_DECK-1.16,.58,IVORY)
			_rib(p,q,base+8.05,base+8.29,.61,SALT)
			if street and i<9:
				var lip := p+n*2.05
				var e := q+n*2.05
				_rib(lip,e,canopy-.01,canopy+1.39,.32,Color("123b53"))
				for y: float in [canopy-.07,canopy+1.35]:
					_rib(lip,e,y,y+.073,.4,Color("e34a16",.82))
		if street:
			# The restaurant is named in the Macao DSEDT public directory.
			# No menu photographs, logos or sponsored panels are used.
			var mid := a.lerp(b,.377)
			writer._letter(st,mid,n,canopy+.69,2.46,"東 湖 海 鮮 火 鍋 酒 家",Color("ff8a57",.82),2.14,1.64)
			for k in 2:
				var entrance := a.lerp(b,.092+k*.53)
				_rib(entrance-u*1.91,entrance+u*1.91,base+.37,base+3.71,.47,LOBBY)
				for t: float in [-1.,1.]:
					var edge := entrance+u*t*1.89
					_rib(edge-u*.135,edge+u*.135,base+.34,base+3.7,.64,BRONZE)
					var grip := entrance+u*t*.23
					_rib(grip-u*.03,grip+u*.03,base+1.02,base+2.1,.59,GOLD)
