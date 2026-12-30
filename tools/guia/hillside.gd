extends "res://tools/guia/hill_mesh.gd"
## Terraces, institutions and residences on the hill. Rings are counter-
## clockwise in XZ. The numbered sides face the street in the Guia survey.


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,roof: float) -> bool:
	st = batch
	match id:
		377733289:
			_residence(ring,[3,4],base,roof,Color("d2b3a0"),Color("823d35"),4)
		378721694:
			_residence(ring,[1],base,roof,Color("e4d7c7"),Color("5b7971"),2)
		378721703:
			_residence(ring,[6,7],base,roof,Color("ddb292"),Color("854c35"),3)
		403988866:
			_emergency(ring)
		403988864:
			_wards(ring)
		205784438,347053233:
			# Both surveys give 3 floors. Their high numeric tags are
			# incompatible with floor counts on this sloping street.
			var tall := id == 205784438
			_low_wing(ring,[0,2,3],30.3 if tall else 28.,42.3 if tall else 40.5,3,Color("dfd3b4") if tall else IVORY)
		542100964:
			_pavilion(ring,base,5.34)
		265436720:
			_low_wing(ring,[6,7,8,9,10],base,52.1,2,Color("e0c9ac"))
		347053211:
			_low_wing(ring,[1,2],base,58.3,3,Color("efe2c5"))
		265436721:
			_low_wing(ring,[0,1],base,51.4,2,Color("c6c9b9"))
		1374203367,1374203369:
			# Site elevations already include the hill under these lots.
			_low_wing(ring,[0,1,2,3],base,roof-base,roundi((roof-2.*base)/4.),Color("e8dfcb"))
		447129347,1291979879:
			_pavilion(ring,base,5.85 if id==447129347 else 6.14)
		248820806:
			_low_wing(ring,[0,1,2,3],base,66.32,2,Color("bfccba"))
		405470879:
			_low_wing(ring,[0,1,2,3],base,72.91,1,Color("c8b690"))
		347053149:
			_laboratory(ring)
		347053217:
			_white_house(ring)
		347053205:
			_hotel(ring)
		692801662:
			_residence(ring,[2],31.7,49.,Color("dfc9aa"),Color("824733"),2)
		789358331:
			_residence(ring,[3],30.4,41.6,Color("ddd7bd"),Color("708059"),2)
		325467151:
			_residence(ring,[0,9],31.,56.6,Color("dfd8b9"),Color("206951"),3)
		325467153:
			_residence(ring,[12,13],31.,55.3,Color("c2c6ad"),Color("815f56"),3)
		399441952:
			_mendes(ring)
		205784400:
			_college(ring)
		205784415:
			_residence(ring,[1],26.,44.3,Color("dcd4bd"),Color("536e6a"),3)
		447129345:
			_monte_base(ring)
		789358332,789358333,789358334:
			_monte_home(ring,id-789358332)
		205784445:
			_residence(ring,[0],26.,48.,Color("d1b287"),Color("69473a"),3)
		205784424:
			_residence(ring,[2,3,4],26.1,49.,Color("b8beab"),Color("3d6356"),3)
		_:
			return false
	return true


func _emergency(ring: PackedVector2Array) -> void:
	# CHCSJ has a long sloping drop-off lane under a level, column-
	# supported terrace, with a separate upper clinical bar behind it.
	var a := ring[1]
	var b := ring[2]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var slab := 33.46
	var end := 44.0
	writer._block(st,ring,13.,end,PORCELAIN)
	var lo := 28.5
	var hi := 23.1
	_beam(a+n*2.62,b+n*2.62,lo-3.61,hi-3.61,6.8,3.55,WEATHERED)
	_beam(a+n*1.05,b+n*1.05,lo-.23,hi-.23,2.52,.28,IVORY)
	_beam(a+n*5.33,b+n*5.33,lo-.052,hi-.052,.11,.021,Color("cfaa38"))
	_rib(a,b,slab-.72,slab,5.62,Color("a8a79f",.795))
	_rib(a,b,slab-.98,slab-.67,5.56,PORCELAIN)
	_rib(a,b,slab+.06,slab+.22,5.57,IVORY)
	_rail(a+n*5.49,b+n*5.49,slab+.19,1.06,2.1,IVORY)
	for i in 18:
		var p := a.lerp(b,(i+.5)/18.)
		var y := lerpf(lo,hi,(i+.5)/18.)
		_post(p+n*4.84,y-.48,slab-.64,.53,PORCELAIN)
		_rib(p-u*.22,p+u*.22,slab-1.22,slab-.91,5.54,IVORY)
		_rib(p-u*3.74,p+u*3.74,y-.29,slab-1.46,.14,LOBBY if i>=4 and i<=11 else PORCELAIN)
		_rib(p-u*3.78,p+u*3.78,y+3.18,y+3.39,.46,JADE)
		for j in 4:
			var column := p+u*(j-1.5)*1.68
			_post(column+n*2.06,y-.18,y+.92,.082,JADE)
			if i>=4 and i<=11:
				_rib(column-u*.052,column+u*.052,y,y+3.18,.23,MINT)
		var lamp := p+n*3.08+u*1.2
		_beam(lamp-u*.86,lamp+u*.86,slab-1.01,slab-1.01,.14,.086,LIGHT)
	# Glazed stair and lift bays interrupt the white ceramic wings.
	for i in 9:
		var p := a.lerp(b,i/9.)
		var q := a.lerp(b,(i+1)/9.)
		if i in [0,3,6,7]:
			writer._rooms(st,p+n*.12,q+n*.12,slab+.1,end-.43,8,2,Color("315f59"))
			for j in 9:
				var c := p.lerp(q,j/8.)
				_rib(c-u*.085,c+u*.085,slab,end,.38,IVORY)
			_rib(p,q,38.2,38.64,.57,PORCELAIN)
		else:
			_rib(p,q,slab,end,.16,PORCELAIN)
			for j in 3:
				var c := p.lerp(q,(j+.5)/3.)
				_rib(c-u*.49,c+u*.49,slab+2.6,end-1.21,.22,METAL)
				_rib(c-u*.69,c+u*.69,slab+2.6,end-1.4,.46,WHITE)
				_rib(c-u*.39,c+u*.39,end-2.43,end-1.76,.51,JADE)
	_rib(a,b,end-.64,end+.12,.66,WHITE)
	var lift := a.lerp(b,.55)
	_rib(lift-u*5.,lift+u*5.,slab-1.,46.7,1.3,PORCELAIN)
	_rib(lift-u*1.5,lift+u*2.4,slab,46.1,1.4,Color("245e5f",.95))
	for i in 8:
		_rib(lift-u*1.9,lift+u*2.8,slab+1.+i*1.41,slab+1.32+i*1.41,1.91,MINT)
	var drop := a.lerp(b,.64)
	_rib(drop-u*11.4,drop+u*11.4,slab-.94,slab+1.08,5.73,PORCELAIN)
	writer._letter(st,drop,n,slab+.06,5.83,"急 診   URGÊNCIA",Color("88261d"),2.39,1.96,400)


func _wards(ring: PackedVector2Array) -> void:
	var rose := Color("e4c2ac",.795)
	writer._block(st,ring,18,60.,rose)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		if a.distance_to(b)<5.:
			continue
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var bays := maxi(2,roundi(a.distance_to(b)/3.))
		writer._rooms(st,a+n*.025,b+n*.025,31.,59.,bays,7,SHUTTER)
		for level in 8:
			_rib(a,b,30.2+level*4,32.2+level*4,.16,rose)
		for j in bays+1:
			var p := a.lerp(b,float(j)/bays)
			_rib(p-u*.26,p+u*.26,31.,59.,.22,rose)
		_rib(a,b,59.,60.47,.59,IVORY)


func _laboratory(ring: PackedVector2Array) -> void:
	var shell := Color("d4d3bf",.795)
	var a := ring[0]
	var b := ring[1]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	writer._block(st,ring,20.,52.,shell)
	_balcony(a,b,34.8,51.51,10,4,shell)
	_rib(a,b,30.1,34.78,.09,Color("3c665a"))
	for i in 8:
		var p := a.lerp(b,(i+.5)/8.)
		_rib(p-u*1.65,p+u*1.65,30.6,33.47,.13,LOBBY if i in [1,2] else PORCELAIN)
		_rib(p-u*1.87,p-u*1.61,30.05,34.6,.39,PORCELAIN)
	_rib(a,b,34.76,35.17,.81,IVORY)
	_rib(a,b,51.52,52.3,.45,IVORY)
	writer._letter(st,a.lerp(b,.32),n,34.16,.16,"公共衛生化驗所",IVORY,1.81,1.29)


func _white_house(ring: PackedVector2Array) -> void:
	# AMCM's side block on the inside of the approach. Retain the
	# setback and courtyard. Do not bridge over the stepped access.
	writer._block(st,ring,4.,44.6,PORCELAIN)
	for side: int in [25,35,36,37,38,39]:
		var a := ring[side]
		var b := ring[side+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var count := maxi(1,roundi(a.distance_to(b)/3.61))
		for i in count:
			var p := a.lerp(b,(i+.5)/count)
			_arch(p,n,34.2,36.25,.76,.76,.15,IVORY)
			_rib(p-u*.86,p+u*.86,39.18,42.1,.11,JADE)
			_rib(p-u*.59,p+u*.59,39.18,42.1,.13,GLASS)
			_rib(p-u*1.05,p+u*1.05,42.1,42.39,.38,IVORY)
		_rib(a,b,30.,33.4,.23,WEATHERED)
		_rib(a,b,38.,38.4,.63,WHITE)
		_rib(a,b,43.64,44.65,.68,IVORY)
		_rib(a,b,44.56,44.87,.87,CLAY)


func _hotel(ring: PackedVector2Array) -> void:
	# Guia Hotel. The sawtooth rooms turn away from the lettering
	# corner. The long east elevation carries the stacked iron balconies.
	const GROUND := 33.08
	const PLINTH := 38.22
	const STEP := 3.16
	const TOP := PLINTH+6.*STEP
	var base := Color("705b4e",.795)
	var trim := Color("b2aa99",.795)
	var ink := Color("142e55")
	writer._block(st,ring,22.,PLINTH,base)
	writer._block(st,ring,PLINTH,TOP,WHITE)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var mid := (a+b)*.5
		var w := a.distance_to(b)
		_rib(a,b,PLINTH-.45,PLINTH,.42,trim)
		_rib(a,b,TOP-.34,TOP+.09,.41,trim)
		_rib(a,b,TOP-.11,TOP+.13,.58,LIGHT)
		if i==0:
			_arch(mid,n,GROUND,35.37,1.89,1.5,.34,trim)
			_rib(mid-u*1.49,mid+u*1.49,42.34,55.61,.23,trim)
			_rib(mid-u*1.28,mid+u*1.28,42.53,55.44,.29,Color("f7efd9",.815))
			for j in 5:
				writer._letter(st,mid,n,54.05-j*2.54,.34,"東望洋酒店"[j],ink,2.54,2.63)
			_rib(mid-u*1.8,mid+u*1.8,39.23,41.81,.07,LOBBY)
			_rail(a+n*.71,b+n*.71,PLINTH,1.02,.32,IRON)
			_rib(a,b,PLINTH-.17,PLINTH+.06,.89,trim)
		elif i<=14:
			if w>=2.4:
				_arch(mid,n,GROUND+.67,35.87,.9,1.02,.16,trim)
			elif w>1.1:
				_rib(a+u*.12,b-u*.12,GROUND+.4,PLINTH-.54,.11,Color("605543",.795))
			if w>=1.68:
				for j in 6:
					var y := PLINTH+STEP*j
					var r := minf(.51,w*.33)
					_rib(mid-u*r,mid+u*r,y+.69,y+2.76,.074,GLASS)
					_rib(mid-u*.052,mid+u*.052,y+.67,y+2.78,.082,IRON)
					_rib(a,b,y+.37,y+.57,.26,trim)
			_rib(a,a+u*.18,PLINTH,TOP,.12,IVORY)
		elif i==19:
			for j in 8:
				_arch(a.lerp(b,(j+.5)/8.),n,GROUND+.71,35.65,1.26,1.06,.19,trim)
			for j in 6:
				var y := PLINTH+j*STEP
				for k in 10:
					var p := a.lerp(b,(k+.5)/10.)
					_rib(p-u*1.07,p+u*1.07,y+.23,y+2.53,.05,GLASS)
					_rib(p-u*.048,p+u*.048,y+.23,y+2.53,.083,IRON)
				for k in 3:
					var p := a.lerp(b,(k+.06)/3.)
					var q := a.lerp(b,(k+.92)/3.)
					_rib(p,q,y-.21,y+.03,.92,trim)
					_rail(p+n*.83,q+n*.83,y,.93,.49,IRON)
					if (k+j)%2==0:
						_rib(p+n*.68,p+n*.68+u*1.09,y+.76,y+1.12,.24,Color("456335"))
			for k in [1,2]:
				var p := a.lerp(b,k/3.)
				_rib(p-u*.52,p+u*.52,PLINTH,TOP,.2,WEATHERED)
		elif w>4.:
			_balcony(a,b,PLINTH,TOP-.4,roundi(w/3.),6,IVORY)


func _mendes(ring: PackedVector2Array) -> void:
	var butter := Color("eddaaa",.794)
	var quoin := Color("a58e77",.795)
	const BASE := 34.76
	const FIRST := 39.17
	const CORNICE := 43.82
	const TOWER := 48.14
	writer._block(st,ring,23.,BASE,WEATHERED)
	writer._block(st,ring,BASE,CORNICE,butter)
	var a := ring[24]
	var b := ring[25]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	# Two three-storey corner towers, on either side of the
	# recessed two-storey gallery. Their top windows are lancets.
	for j in [23,25]:
		var left := ring[j]
		var right := ring[(j+1)%ring.size()]
		var axis := left.direction_to(right)
		var normal := Vector2(axis.y,-axis.x)
		var centre := left.lerp(right,.5)
		_beam(left-normal*1.53,right-normal*1.53,BASE,BASE,3.17,TOWER-BASE,butter)
		for level in 3:
			var y := BASE+level*4.44
			_arch(centre+normal*.15,normal,y+.92,y+2.79,.63,1.03 if level==2 else .68,.18,IVORY if level==2 else quoin,level==2)
			for side: float in [-1.,1.]:
				var p := centre+axis*(left.distance_to(right)*.5-.19)*side
				_rib(p-axis*.21,p+axis*.21,y,y+4.44,.22,IVORY if level==2 else quoin)
			_rib(left-axis*.11,right+axis*.11,y+4.12,y+4.47,.44,IVORY)
		for k in 4:
			var p := left.lerp(right,k/3.)
			_rib(p-axis*.155,p+axis*.155,TOWER-.1,TOWER+.54,.28,IVORY)
		for k in 4:
			var width := .96-.18*k
			_rib(centre-axis*width,centre+axis*width,TOWER+k*.15,TOWER+.15+k*.15,.32,IVORY)
		_post(centre,TOWER+.57,TOWER+1.64,.034,METAL)
	for i in 3:
		var p := a.lerp(b,(i+.5)/3.)
		for j in 2:
			var y := BASE+j*4.52
			_rib(p-u*1.06,p+u*1.06,y+.36,y+3.48,.09,quoin)
			_rib(p-u*.87,p+u*.87,y+.4,y+3.22,.13,GLASS)
			_rib(p-u*.87,p+u*.87,y+2.7,y+2.83,.16,IRON)
	for i in 5:
		var p := a.lerp(b,i/4.)+n*1.28
		_post(p,BASE,FIRST,.187,quoin)
		_post(p,FIRST-.42,FIRST,.29,IVORY)
		_post(p,CORNICE,CORNICE+1.11,.19,IVORY)
	_rib(a,b,FIRST-.31,FIRST+.063,1.83,PORCELAIN)
	_rail(a+n*1.57,b+n*1.57,FIRST,.9,.31,IRON)
	_rib(a,b,CORNICE-.56,CORNICE,.44,IVORY)
	_rail(a,b,CORNICE,1.04,.36,IVORY)
	var west := a-u*4.24+n*3.11
	var east := b+u*4.37+n*3.11
	_beam(west,east,26.,26.,2.35,BASE-26.,WEATHERED)
	_rail(west+n*.99,east+n*.99,BASE,1.02,.39,IVORY)
	for i in [0,17,20,21,22]:
		var p := ring[i]
		var q := ring[i+1]
		_rib(p,q,CORNICE-.44,CORNICE,.39,IVORY)
		if p.distance_to(q)>3.:
			for k in ceili(p.distance_to(q)/3.6):
				var o := p.lerp(q,(k+.5)/ceili(p.distance_to(q)/3.6))
				var axis := p.direction_to(q)
				_rib(o-axis*.73,o+axis*.73,FIRST+1,FIRST+3.23,.09,GLASS)


func streets(cells: Dictionary) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(103,1)]=st
	_barracks()
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(103,0)]=st
	_ling_nan()
	var terraces := preload("res://tools/guia/guia_terraces.gd")
	for branch: Array in terraces.SIDE_STREETS:
		_branch(branch[0],branch[1],branch[2],branch[3])
	# Platforms and garden wall facing the sweeping right at the hotel.
	_beam(Vector2(-112.2,-799.48),Vector2(-101.09,-802.94),22.,22.,11.26,10.68,WEATHERED)
	_beam(Vector2(-104.6,-805.89),Vector2(-107.82,-807.37),32.7,32.7,5.31,.26,PORCELAIN)
	_beam(Vector2(-96.04,-802.92),Vector2(-56.67,-780.04),21.,21.,2.48,13.36,Color("a59d89",.794))
	_beam(Vector2(-98.47,-801.9),Vector2(-58.08,-778.63),32.4,32.4,2.62,.43,PORCELAIN)
	# Walls are in the survey. Offset the inner one slightly to leave
	# room for our wider racing barrier, including its curved top.
	_verge(2618,2666,1.,.1,.66,true)
	_verge(2666,2724,1.,.66,.86,true)
	_verge(2748,2849,-1.,1.23,1.82,false)
	_verge(2850,2923,-1.,1.58,2.54,false)
	_verge(2724,2790,1.,.86,.33,true)


func _branch(start: Vector2,end: Vector2,lo: float,hi: float) -> void:
	var u := start.direction_to(end)
	var n := Vector2(u.y,-u.x)
	var pitch := (hi-lo)/start.distance_to(end)
	var s := 8.04
	var a := start+u*s
	var y := lo+pitch*s
	_beam(a,end,y-1.5,hi-1.5,7.27,1.50,Color("454747"))
	for side: float in [-1.,1.]:
		var edge := n*side
		_beam(a+edge*3.75,end+edge*3.75,y-.44,hi-.44,1.31,.59,PORCELAIN)
		_beam(a+edge*2.96,end+edge*2.96,y+.015,hi+.015,.104,.018,Color("f6c34b"))
		if side<0.:
			continue
		var c := a+u*16.
		_beam(c+edge*4.49,end+edge*4.49,y+pitch*16.,hi,.73,1.04,WEATHERED)
		_beam(c+edge*4.49,end+edge*4.49,y+pitch*16.+1.,hi+1.,.86,.15,IVORY)
	for j in range(2,floori((a.distance_to(end)-1.)/4.)):
		_beam(a+u*j*4.,a+u*(j*4.+1.34),y+pitch*j*4.+.021,y+pitch*(j*4.+1.34)+.021,.1,.012,IVORY)
	# Access along the side of the heritage parcel. A few steps meet
	# the garden level without touching the racing surface.
	if hi>38.:
		for j in 6:
			var p := a+u*5.2+n*(3.84+.32*j)
			_beam(p-u*1.31,p+u*1.31,32.3,32.3,.34,2.18+j*.12,LIMESTONE)
		var p := a-u*.12+n*3.62
		_post(p,y,36.4,.071,IRON)
		for j in 2:
			var col := Color("254d54") if j==0 else Color("f5f2e8")
			_rib(p-n*1.51,p+n*1.51,35.66-.55*j,36.19-.55*j,.071,col)
			writer._letter(st,p,-u,35.92-.55*j,.16,"松山馬路" if j==0 else "東望洋炮台",IVORY if j==0 else IRON,.61,.39)


func _ling_nan() -> void:
	# The ochre gate is on the uphill service road beside the race.
	# Its opening, side flight and stepped pediment read in silhouette.
	var a := Vector2(-140.72,-762.0)
	var b := Vector2(-144.97,-751.45)
	var c := Vector2(-151.2,-731.32)
	var d := Vector2(-166.32,-724.23)
	var gold := Color("e4b54b",.795)
	var red := Color("84291d")
	_beam(a,b,30.86,32.05,4.8,1.48,Color("565855"))
	_beam(b,c,32.05,32.36,4.8,1.48,Color("565855"))
	_beam(c,d,32.36,33.3,4.8,1.48,Color("565855"))
	for span in [[a,b,32.34,33.53],[b,c,33.53,33.84],[c,d,33.84,34.78]]:
		var axis: Vector2 = span[0].direction_to(span[1])
		var e := Vector2(axis.y,-axis.x)
		for side: float in [-1.,1.]:
			var p: Vector2=span[0]+e*side*2.31
			var q: Vector2=span[1]+e*side*2.31
			_beam(p,q,span[2]-3.6,span[3]-3.6,.53,4.35,WEATHERED)
			_beam(p,q,span[2]+.64,span[3]+.64,.61,.18,IVORY)
	var mid := a.lerp(b,.63)
	var n := a.direction_to(b)
	var u := Vector2(-n.y,n.x)
	for side: float in [-1.,1.]:
		var p := mid+u*side*2.84
		_beam(p-u*.48,p+u*.48,29.,29.,1.15,9.92,gold)
		_beam(p-u*.62,p+u*.62,32.,32.,1.33,1.88,PORCELAIN)
		for t: float in [-.32,.32]:
			_beam(p+u*(t-.082),p+u*(t+.082),33.7,33.7,1.26,5.27,WHITE)
		for y: float in [37.59,38.89]:
			_beam(p-u*.61,p+u*.61,y,y,1.29,.18,IVORY)
	_beam(mid-u*3.41,mid+u*3.41,37.56,37.56,1.17,1.5,gold)
	for i in 3:
		var w := 3.4-i*.9
		_beam(mid-u*w,mid+u*w,38.9+.55*i,38.9+.55*i,1.09,.67,gold)
		_beam(mid-u*(w+.12),mid+u*(w+.12),39.52+.55*i,39.52+.55*i,1.21,.12,IVORY)
	for side: float in [-1.,1.]:
		writer._letter(st,mid,n*side,38.31,.65,"嶺 南 中 學",red,1.68,1.1)
		_rib(mid-u*.19,mid+u*.19,39.63,40.13,.62,IVORY)
	# Associated school and bank access walls, with the actual road
	# running behind the gate at a different grade from the race.
	_beam(Vector2(-158.1,-742.1),Vector2(-166.9,-773.66),26.,26.,6.1,10.24,Color("dfb155",.795))


func _barracks() -> void:
	# Stepped coral garden boundary on the uphill side of São Francisco.
	var tint := Color("c67562",.795)
	var coping := Color("efe0cc")
	var green := Color("2a5046")
	for j in range(2030,2178,8):
		var row: Array = writer.road[j/2]
		var end: Array = writer.road[(j+8)/2]
		var p := Vector2(row[0],row[2])-Vector2(cos(row[4]),-sin(row[4]))*6.47
		var q := Vector2(end[0],end[2])-Vector2(cos(end[4]),-sin(end[4]))*6.47
		var u := p.direction_to(q)
		var n := Vector2(u.y,-u.x)
		var h: float=row[1]+1.73
		var f: float=end[1]+1.73
		_beam(p-u*.09,q+u*.09,h-6.,f-6.,.68,6.,tint)
		_beam(p-u*.11,q+u*.11,h-.15,f-.15,.82,.22,coping)
		for i in 2:
			var y := lerpf(h,f,i*.5)
			var c := p.lerp(q,i*.5)
			_beam(c-u*.34,c+u*.34,y-3.,y-3.,.95,3.31,tint)
			_beam(c-u*.44,c+u*.44,y+.17,y+.17,1.09,.23,coping)
			_beam(c-u*.26,c+u*.26,y+.39,y+.39,.64,.17,IVORY)
			_post(c,y+.53,y+.92,.128,green)
		writer._tube(st,_xyz(p,h+.81),_xyz(q,f+.81),.069,green)
		for i in 11:
			var fac := float(i)/11.
			var y := lerpf(h,f,fac)
			_post(p.lerp(q,fac),y+.07,y+.82,.038,green)
		if j>2054 and j<2146:
			_beam(p+n*4.56,q+n*4.56,h-4.4,f-4.4,1.31,7.67,WEATHERED)
			_beam(p+n*4.56,q+n*4.56,h+3.2,f+3.2,1.63,.39,tint)
		if j in [2078,2086,2094,2118,2126,2134,2142]:
			var s := p+n*7.
			var t := q+n*7.
			var z := 20.75 if j<2115 else 22.48
			_beam(s-u*.31,t+u*.31,7.,7.,4.1,z-7.,tint)
			_beam(s-u*.41,t+u*.41,z-.21,z-.21,4.4,.39,coping)
			for k in 2:
				var m := s.lerp(t,(k+.51)/2.)-n*2.12
				_rib(m+u*.79,m-u*.79,z-3.61,z-.92,.15,Color("385345"))
				_rib(m+u*.44,m-u*.44,z-3.61,z-.92,.18,GLASS)


func _college(ring: PackedVector2Array) -> void:
	var shell := Color("e9d5b1",.795)
	var jam := Color("7c958f")
	writer._block(st,ring,13.,43.1,shell)
	for side in [8,9,10,11]:
		var a := ring[side]
		var b := ring[side+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var count := roundi(a.distance_to(b)/3.63)
		writer._rooms(st,a+n*.02,b+n*.02,26.,42.8,count*2,4,Color("284d50"))
		for i in 5:
			var y := 26.+i*4.09
			_rib(a,b,y-.33,y+.76,.246,shell)
			_rib(a,b,y+.68,y+.91,.45,jam)
		for j in count+1:
			var pos := a.lerp(b,float(j)/count)
			_rib(pos-u*.22,pos+u*.22,25.,42.94,.36,PORCELAIN)
		_rib(a,b,43.07,43.57,.58,IVORY)
	var q := ring[9]
	var x := q.direction_to(ring[10])
	var face := Vector2(x.y,-x.x)
	var mid := q+x*7.3
	_rib(mid-x*4.9,mid+x*4.9,29.28,30.83,3.4,jam)
	_rib(mid-x*5.1,mid+x*5.1,30.78,31.,3.64,IVORY)
	writer._letter(st,mid,face,30.01,3.45,"啟 智 學 校",IVORY,2.,1.48)
	for side: float in [-1.,1.]:
		var leg := mid+x*side*4.+face*2.78
		_post(leg,23.,29.38,.34,PORCELAIN)


# The project engineer records six above-ground levels over one
# basement. A single parking plinth follows the bend. Each returned
# wing above it has five glazed tiers, with a taller upper duplex.
const CARPORT := 30.62
const IVORY_BAND := Color("f0ecdf")
const SANDSTONE := Color("cfad78",.795)
const GREEN_GLASS := Color("4b706b")
const ANTHRACITE := Color("302e31")


func _monte_base(ring: PackedVector2Array) -> void:
	writer._block(st,ring,13.,CARPORT,Color("d7d2c6",.795))
	for i in range(1,7):
		var a := ring[i]
		var b := ring[i+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var count := maxi(2,roundi(w/4.4))
		var entry := i==5
		var floor_y := 27.28 if i<4 else 27.47
		# The pavement follows the drive, while all door heads and the
		# bronze portals stay level on the curve.
		_beam(a+n*1.96,b+n*1.96,floor_y-1.6,floor_y-1.6,4.04,1.58,Color("aaa598"))
		_beam(a+n*3.91,b+n*3.91,floor_y-.42,floor_y-.42,.24,.52,IVORY_BAND)
		_rib(a,b,25.2,floor_y,.34,WEATHERED)
		_rib(a,b,floor_y,30.16,.1,LOBBY if entry else SHUTTER)
		_rib(a,b,30.02,CARPORT+.02,.65,IVORY_BAND)
		if not entry:
			for j in 9:
				var h := floor_y+.34+j*.24
				_rib(a,b,h,h+.074,.157,ANTHRACITE)
			for j in count+1:
				var col := a.lerp(b,float(j)/count)
				_rib(col-u*.245,col+u*.245,floor_y-.12,CARPORT,.81,IVORY_BAND)
			# Low clipped planting behind the public sidewalk. Leave
			# breaks at both of the documented vehicle entrances.
			if i in [2,4,6]:
				_beam(a+n*2.56+u*.29,b+n*2.56-u*.29,floor_y-.09,floor_y-.09,.98,.44,IVORY_BAND)
				for j in count*2:
					var p := a.lerp(b,(j+.5)/(count*2.))+n*2.56
					_rib(p-u*w/(count*4.),p+u*w/(count*4.),floor_y+.35,floor_y+.81+.11*cos(j*1.7),.49,Color("4a6232"))
		else:
			var mid := a.lerp(b,.51)
			_rib(mid-u*5.78,mid+u*5.78,floor_y,30.61,.81,LOBBY)
			for k: int in [-5,-1,0,1,5]:
				_post(mid+u*k*1.08+n*1.2,floor_y,30.1,.19 if abs(k)>1 else .044,BRONZE)
			_rib(mid-u*5.7,mid+u*5.7,29.94,30.7,1.85,ANTHRACITE)
			writer._letter(st,mid,n,30.32,1.93,"松 山 壹 號",WARM,1.27,.71)
			for k in 3:
				_rib(mid-u*3.86,mid+u*3.86,26.95,27.68-k*.095,1.65+k*.44,PORCELAIN)


func _monte_home(ring: PackedVector2Array,part: int) -> void:
	var exposed := [[9,0,1,2,3,4],[1,2,3,4,5,6],[1,2,3,4,5,6,7]][part] as Array
	var principal: int = [1,3,5][part]
	var camera_side := ring[principal].direction_to(ring[principal+1])
	var inward := Vector2(-camera_side.y,camera_side.x)
	# The sloping roof is clipped to each concave footprint. Its highest
	# edge is at about 48 m above the local datum, not 48 m above the hill.
	var depths := PackedFloat32Array()
	for p in ring:
		depths.append(inward.dot(p))
	var low := depths[0]
	var high := low
	for d in depths:
		low=minf(low,d)
		high=maxf(high,d)
	var roof := PackedVector3Array()
	for i in ring.size():
		roof.append(_xyz(ring[i],46.92+1.18*inverse_lerp(low,high,depths[i])))
	var tiers := [CARPORT,33.53,36.61,39.83,43.05,46.79]
	writer._block(st,ring,CARPORT-.06,46.64,Color("c1bdb2"))
	for i in ring.size():
		var j := (i+1)%ring.size()
		_quad(_xyz(ring[i],46.64),_xyz(ring[j],46.64),roof[j],roof[i],ANTHRACITE)
	st.set_color(Color("55514c"))
	st.set_normal((_xyz(-inward,0.)*(1.18/(high-low))+Vector3.UP).normalized())
	for i in Geometry2D.triangulate_polygon(ring):
		st.add_vertex(roof[i])
	for i: int in exposed:
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		var bays := maxi(2,roundi(w/2.42))
		var main := i==principal or (part==1 and i==4)
		var returns: bool = i in [[1,3],[2,5],[3,6]][part]
		# Full-height windows behind a warm stone picture frame. Keep
		# shared party walls solid, without two overlapping lobbies.
		writer._rooms(st,a+n*.055,b+n*.055,CARPORT,46.67,bays,5,GREEN_GLASS)
		for j in bays+1:
			var p := a.lerp(b,float(j)/bays)
			var width := .092 if j not in [0,bays] else .17
			_rib(p-u*width*.5,p+u*width*.5,CARPORT,46.74,.18,ANTHRACITE)
		for j in 6:
			var y: float = tiers[j]
			var trim := SANDSTONE if j<=1 and main else ANTHRACITE if j==4 else IVORY_BAND
			var proj := .94 if main and j<=1 else .57
			_rib(a,b,y-.16,y+.18,proj,trim)
			_rib(a,b,y-.24,y-.14,proj+.05,ANTHRACITE)
			if j<5 and returns:
				_rib(a,b,y-.12,y+.073,1.41,IVORY_BAND)
				_rib(a+n*1.25,b+n*1.25,y+.07,y+.9,.062,Color("466368",.95))
				_rib(a+n*1.24,b+n*1.24,y+.9,y+.97,.094,ANTHRACITE)
			if j<5 and main:
				var p := a.lerp(b,.53)
				_rib(p-u*.27,p+u*.27,y,y+3.17,.53,IVORY_BAND)
		if main:
			for p: Vector2 in [a,b-u*.77]:
				_rib(p,p+u*.77,27.39,33.89,.97,SANDSTONE)
			_rib(a,b,33.26,33.89,1.04,SANDSTONE)
			_rib(a,b,46.26,46.79,.73,IVORY_BAND)
			_rib(a,b,46.75,46.92,.82,ANTHRACITE)


# The uphill lane reveals the foundation before the entrance level. Each
# band is exactly one floor including the entrance, with an external sill.
func _low_wing(ring: PackedVector2Array,faces: Array,base: float,roof: float,rows: int,paint: Color) -> void:
	var step := (roof-base-.48)/rows
	writer._block(st,ring,base-8.,roof,paint)
	for side: int in faces:
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var width := a.distance_to(b)
		var bays := maxi(1,roundi(width/3.65))
		if width<1.4:
			continue
		writer._rooms(st,a+n*.06,b+n*.06,base,roof-.48,bays*2,rows,Color("445352"))
		for i in rows:
			var y := base+i*step
			_rib(a,b,y,y+.92,.132,paint)
			_rib(a,b,y+.89,y+1.04,.25,IVORY)
			_rib(a,b,y+step-.66,y+step,.21,paint)
		for j in bays:
			var p := a.lerp(b,j/float(bays))
			_rib(p,p+u*.38,base,roof-.42,.235,paint)
		_rib(a,b,roof-.48,roof-.21,.37,JADE)
		_rib(a,b,roof-.21,roof,.49,IVORY)
		if width>12.:
			var mid := a.lerp(b,.5)
			_rib(mid-u*1.68,mid+u*1.68,base-.23,base+2.64,.26,LOBBY)
			_rib(mid-u*2.,mid+u*2.,base+2.62,base+2.85,.94,IVORY)


func _pavilion(ring: PackedVector2Array,base: float,height: float) -> void:
	var centre := Vector2.ZERO
	for p in ring:
		centre += p
	centre /= ring.size()
	var eaves := base+height-1.6
	writer._block(st,ring,base-5.,base+.32,WEATHERED)
	writer._block(st,ring,eaves-.26,eaves,IVORY)
	for side in ring.size():
		var a := ring[side]
		var b := ring[(side+1)%ring.size()]
		_post(a.lerp(centre,.17),base+.27,eaves-.22,.18,PORCELAIN)
		var near := a.lerp(centre,-.08)
		var far := b.lerp(centre,-.08)
		_quad(_xyz(near,eaves),_xyz(far,eaves),_xyz(b.lerp(centre,.86),base+height),_xyz(a.lerp(centre,.86),base+height),Color("596257"))
		_beam(near,far,eaves-.14,eaves-.14,.21,.19,CLAY)
	_box(centre,1.6,1.6,base+height-.14,base+height+.09,Color("596257"))
