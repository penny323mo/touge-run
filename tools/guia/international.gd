extends "res://tools/guia/street_mesh.gd"
## Travessa da Amizade and Rua de Malaca. OSM footprints, stationing
## and top elevations in the source grid. Individual storeys, finishes,
## arcades, hotel setbacks and small street fittings are reconstructed.
const LOTS := [305387963,305387953,305387961,305387948,305387958,305387951,
		305387956,305387946,305387943,305387941,305387939,305387934,305387937,192179906]
const AT_380 := Vector2(717.09798,-660.155412)
const ALONG := Vector2(-.84040748,.54195504)
const ACROSS := Vector2(-.54195504,-.84040748)
const DECK := 9.58
const PAVING := Color("b3ac9f",.612)
const ROAD := Color("595957")
const CHALK := Color("eae5ce")
const TILE := Color("e4dfd3",.604)
const PUTTY := Color("d0c8b9",.604)
const REVEAL := Color("978f83",.604)
const SILL := Color("bfb7a8",.652)
const PANE := Color("495b5e",.95)
const GRILLE := Color("666863",.652)
const OXIDE := Color("77594e",.795)
const GREEN := Color("2b5950",.652)
const BRASS := Color("c79751",.652)
const IVORY := Color("e5ddc8",.795)
const JADE := Color("50828c",.95)
const INK := Color("263644")


func build(cells: Dictionary) -> void:
	# LOTS are excluded from the generic district pass. The common way
	# has no surveyed height. Only the twelve tower ways carry heights.
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json"))
	var parcels := {}
	for lot: Array in source.lots:
		if int(lot[0]) in LOTS:
			parcels[int(lot[0])]=lot
	if parcels.size()!=LOTS.size():
		push_error("Missing Centro Internacional or Rua de Malaca parcel")
		writer.failed=true
		return
	_begin(cells,0)
	_streets(source.context.streets)
	_begin(cells,1)
	_arcades(_ring(parcels[305387963]))
	for i in range(1,13):
		if i==1 or i==3 or i==5 or i==8:
			_begin(cells,2 if i==1 else (3 if i==3 else (4 if i==5 else 5)))
		var lot: Array=parcels[LOTS[i]]
		_residence(_ring(lot),float(lot[1])+float(lot[2]),i)
	_begin(cells,6)
	var hotel: Array=parcels[192179906]
	_dragon(_ring(hotel),float(hotel[1])+float(hotel[2]))


func _begin(cells: Dictionary,index: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(116,index)]=st


func _ring(lot: Array) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for v: Array in lot[4]:
		ring.append(Vector2(v[0],v[1]))
	if Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	return ring


func _at(m: float,d: float) -> Vector2:
	return AT_380+ALONG*(m-380.)+ACROSS*d


func _wall(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(b,lo),_xyz(b,hi),_xyz(a,hi),paint)


func _flat(a: Vector2,b: Vector2,c: Vector2,d: Vector2,y: float,paint: Color) -> void:
	_quad(_xyz(a,y),_xyz(b,y),_xyz(c,y),_xyz(d,y),paint)


func _rod(p: Vector2,q: Vector2,lo: float,hi: float,r: float,paint: Color) -> void:
	writer._tube(st,_xyz(p,lo),_xyz(q,hi),r,paint)


# Each cruciform tower has two short projecting end walls flanking
# a recessed service court. Keep the recesses, the staggering of the
# next row, and the four-metre change in roof line across the gap.
func _residence(ring: PackedVector2Array,top: float,index: int) -> void:
	var finish := TILE if index in [1,2,4,5,6] else PUTTY
	var floors := 13 if top>52. else 12
	var crown := top-1.38
	var step := (crown-10.70)/floors
	writer._block(st,ring,DECK,crown,finish)
	var centre := Vector2.ZERO
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		centre+=a
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		if w<2.08:
			continue
		var offset := (a+b)*.5-AT_380
		var m := 380.+offset.dot(ALONG)
		var d := offset.dot(ACROSS)
		var front := n.dot(-ACROSS)>.82
		var end := n.dot(-ALONG)>.82
		var street := (front and d<43.) or (end and m<534. and d<120.) or (n.dot(ALONG)>.82 and m>633. and d<65.)
		var key := index*31+i
		if street and w>4. and w<5.9:
			_casements(a,b,step,floors,finish,key)
			continue
		# The inside of each cross is considerably darker. The service
		# balconies face the slots between the projecting bedroom stacks.
		var verandah := w>6. and w<9.7 and ((front and d<54.) or (end and m<542. and d<94.) or (end and m<616. and m>605. and d<64.))
		if verandah:
			_gallery(a,b,step,floors,key)
		elif w>2.65:
			_windows(a,b,step,floors,finish,key,index<=7 and d<111.)
	centre/=ring.size()
	# Stepped service head at the common stair core. Stay below the
	# mapped top, including the lower group on the Malaca side.
	var span := 3.06 if index<8 else 4.25
	_beam(centre-ALONG*span,centre+ALONG*span,crown,crown,7.24,1.38,PUTTY)
	_beam(centre+ALONG*span,centre+ALONG*(span+1.45),crown,crown,4.4,.84,REVEAL)


# Two shallow three-sided bay windows on each end wall. The little
# projecting condensers sit under the glass on separate sills.
func _casements(a: Vector2,b: Vector2,step: float,floors: int,finish: Color,key: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var w := a.distance_to(b)
	_wall(a+n*.048,b+n*.048,DECK,10.49,GRILLE)
	for i in 2:
		var p := a.lerp(b,.256+i*.488)
		var l := p-u*(w*.145)
		var r := p+u*(w*.145)
		var left := l+u*.14+n*.43
		var right := r-u*.14+n*.43
		var glass := Color("45777a") if (key+i)%3==0 else Color("424b4a")
		# One continuous bent strip per stack, separated by tile aprons.
		for pair: Array in [[l,left],[left,right],[right,r]]:
			writer._rooms(st,pair[0],pair[1],10.70,10.70+floors*step,1,floors,glass)
		_wall(p-u*.046+n*.48,p+u*.046+n*.48,10.70,10.70+floors*step,SILL)
		for j in floors:
			var y := 10.70+j*step
			var tint := finish if (key+i+j)%5>0 else PUTTY
			_wall(left+n*.085,right+n*.085,y,y+step*.37,tint)
			_wall(l,left+n*.085,y,y+step*.37,tint)
			_wall(right+n*.085,r,y,y+step*.37,tint)
			_flat(l,r,right+n*.085,left+n*.085,y,REVEAL)
			if (key*3+j*7+i*13)%11<8:
				var mid := p+n*.53+u*(.05 if i==0 else -.05)
				_wall(mid-u*.46,mid+u*.46,y+.11,y+.82,SILL)
				_wall(mid-u*.36+n*.036,mid+u*.24+n*.036,y+.21,y+.71,GRILLE)
				_flat(mid-u*.46,mid+u*.46,mid+u*.46-n*.52,mid-u*.46-n*.52,y+.83,PUTTY)
			if (key+i*3+j*2)%7==0:
				_wall(left+n*.058,right+n*.058,y+step*.79,y+step*.98,Color("839c98"))
		_wall(left+n*.093,right+n*.093,10.70+floors*step-.69,10.70+floors*step,finish.darkened(.065))
	_rib(a+u*.11,a+u*.22,DECK,10.70+floors*step,.14,REVEAL)




# Service balconies have continuous concrete returns but individually
# enclosed or open fronts. Iron grilles stop below the laundry rail.
func _gallery(a: Vector2,b: Vector2,step: float,floors: int,key: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var p := a+u*.37
	var q := b-u*.49
	var top := 10.70+floors*step
	writer._rooms(st,p+n*.054,q+n*.054,10.70,top,4,floors,Color("374347"))
	_rib(a,p,DECK,top,.66,PUTTY)
	_rib(q,b,DECK,top,.66,REVEAL)
	for j in floors:
		var y := 10.70+j*step
		var closed := (key+3*j)%7 in [0,3,5]
		var x := p+n*.61
		var z := q+n*.61
		_flat(p,q,z,x,y,REVEAL)
		_wall(x,z,y,y+(.67 if closed else .34),PUTTY)
		_wall(x,z,y+.91,y+1.04,GRILLE)
		if closed:
			writer._rooms(st,x-n*.064,z-n*.064,y+.66,y+step-.26,4,1,PANE)
			_wall(x,z,y+step-.29,y+step,SILL)
		else:
			_wall(x+n*.026,z+n*.026,y+.39,y+.56,GRILLE)
			var t := x.lerp(z,.62 if j%2==0 else .23)+n*.04
			var item := Color("9c5254") if (j+key)%3==0 else Color("d2ceb6")
			_wall(t,t+u*1.04,y+.65,y+1.48,item)
	for i in 4:
		var p0 := p.lerp(q,(i+1)*.20)+n*.69
		_wall(p0,p0+u*.085,10.70,top,GRILLE)
	_rod(q+u*.17+n*.75,q+u*.17+n*.75,DECK,top,.099,SILL)


# Cost falls off on the internal courts. Even the rear wings retain
# punched openings with tiled walls between groups of windows.
func _windows(a: Vector2,b: Vector2,step: float,floors: int,finish: Color,key: int,near: bool) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var w := a.distance_to(b)
	var left := a+u*w*.15+n*.058
	var right := b-u*w*.15+n*.058
	var top := 10.70+floors*step
	var count := maxi(1,roundi(w/2.95))
	var glass := Color("475c5e") if key%4==0 else Color("404c4d")
	writer._rooms(st,left,right,10.70,top,count,floors,glass)
	for j in floors:
		var y := 10.70+j*step
		_wall(left+n*.052,right+n*.052,y,y+step*(.42 if near else .37),finish)
		if near and (key+5*j)%7==0:
			var p := left.lerp(right,.21 if j%2==0 else .73)+n*.122
			_wall(p-u*.43,p+u*.43,y+.25,y+.91,SILL)
			_wall(p-u*.34+n*.035,p+u*.20+n*.035,y+.32,y+.80,GRILLE)
	for i in range(1,count):
		var p := left.lerp(right,float(i)/count)+n*.086
		var hw := minf(.34,w*.06)
		_wall(p-u*hw,p+u*hw,10.70,top,finish)
	_wall(left+n*.054,right+n*.054,top-.76,top,finish)


# The mapped common footprint includes the open arcade. Its OSM way
# has no height tag. A solid eight-storey extrusion would hide the
# apartment fronts, the boarding arcade and both intersecting streets.
func _arcades(ring: PackedVector2Array) -> void:
	var inner := PackedVector2Array([_at(535.94,45.41),_at(630.52,45.45),
		_at(631.16,185.02),_at(569.69,184.99),_at(569.43,125.21),_at(536.28,125.15)])
	writer._block(st,inner,1.49,7.44,Color("48413d"))
	writer._block(st,ring,7.44,DECK,OXIDE)
	var corner := _at(532.50,41.88)
	var bend := _at(633.88,41.94)
	_shops(corner,bend,17,0)
	_shops(_at(532.90,125.32),corner,13,1)
	_shops(bend,_at(634.55,185.30),19,2)
	# The connecting piece below the gap between II and VII.
	var a := _at(583.68,43.60)
	var b := _at(611.51,43.63)
	_rib(a,b,DECK,10.10,.36,REVEAL)
	for i in 13:
		var p := a.lerp(b,i/12.)
		_rod(p,p,10.10,10.92,.048,GRILLE)
	_rod(a,b,10.92,10.92,.06,GRILLE)


func _shops(a: Vector2,b: Vector2,count: int,side: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var step := a.distance_to(b)/count
	var soffit := Color("7b7067",.692)
	_beam(a-n*1.80,b-n*1.80,7.24,7.24,3.71,.28,soffit)
	_rib(a,b,7.33,7.49,.18,Color("553f39",.652))
	_rib(a,b,DECK-.15,DECK,.20,SILL)
	for j in count:
		var p := a+u*step*j
		var q := p+u*step
		var mid := (p+q)*.5
		var key := (j*7+side*3)%11
		var near := side==0 or (side==1 and j>4) or (side==2 and j<6)
		var pier := p+u*.48
		# Travertine piers and the paired white reveals in the brown fascia.
		_beam(p+u*.05-n*.64,p+u*.94-n*.64,2.68,2.68,1.26,4.62,PUTTY)
		_wall(p+u*.06+n*.064,p+u*.94+n*.064,3.14,3.83,GRILLE)
		for off: float in [-.23,.23]:
			_wall(pier+u*(off-.071)+n*.065,pier+u*(off+.071)+n*.065,7.51,DECK-.17,IVORY)
		var l := p+u*.08-n*3.17
		var r := q-u*.08-n*3.17
		var centre := (l+r)*.5
		if key==3 or key==5 or not near:
			_wall(l,r,3.12,7.24,Color("5d6261",.652))
			if near:
				for level: float in [3.35,4.14,4.94,5.74,6.54]:
					_wall(l+n*.05,r+n*.05,level,level+.087,INK)
			continue
		_wall(l,r,3.13,7.24,Color("253f41",.672))
		for x: float in [-1.17,0.,1.17]:
			_wall(centre+u*(x-.058)+n*.065,centre+u*(x+.058)+n*.065,3.14,6.20,SILL)
		_wall(l+n*.085,r+n*.085,5.73,5.85,BRASS)
		var sign := Color("9c3833") if key in [1,4,7,10] else Color("236357")
		if key==0 or key==9:
			sign=Color("393e4b")
		_rib(l+u*.40,r-u*.40,6.02,7.12,.59,sign)
		_wall(l+u*.50+n*.64,r-u*.50+n*.64,6.08,6.16,WARM)
		if side==0 and j==1:
			writer._letter(st,mid,-ACROSS,8.48,.22,"國 際 中 心",LIGHT,1.64,1.94)
		elif side==0 and j==12:
			writer._letter(st,centre,n,6.65,.69,"茶",LIGHT,1.49,1.31)
		else:
			# Two unequal light boxes and one dark gap break up the return.
			_wall(l+u*.64+n*.64,centre-u*.55+n*.64,6.46,6.82,Color("dca463",.818))
			_wall(centre-u*.24+n*.64,r-u*.68+n*.64,6.38,6.53,Color("e7c597",.818))
		if key%2==0:
			_lamp(mid-u*.78-n*1.23,mid+u*.78-n*1.23,7.11,7.11,.36,.144,DOWNLIGHT)
		if key in [1,4,10]:
			var pos := pier-n*.91+u*.61
			_beam(pos-n*1.03,pos+n*1.68,5.74,5.74,.32,1.25,sign)
			_beam(pos-n*1.03,pos+n*1.70,6.85,6.85,.36,.085,WARM)


# Pavement is below track grade. Use actual road centrelines and
# widths for both bends around the block. Leave the +512 m bridge,
# its staircase, and the elevated road at the far end to their owners.
func _streets(streets: Array) -> void:
	_beam(_at(514.90,68.52),_at(690.00,68.52),1.80,1.80,110.20,1.18,PAVING)
	_beam(_at(519.98,11.17),_at(690.00,11.17),1.84,1.84,4.50,1.14,PAVING)
	_beam(_at(531.50,38.81),_at(640.06,38.81),2.07,2.07,11.82,1.09,PAVING)
	_beam(_at(634.56,88.73),_at(646.79,88.73),2.04,2.04,87.90,1.117,PAVING)
	_beam(_at(532.28,84.62),_at(536.66,84.62),2.02,2.02,79.65,1.144,PAVING)
	_beam(_at(533.17,19.91),_at(638.50,19.91),1.82,1.82,10.30,1.29,PAVING)
	var ways := [206824072,754323658,754323653,992229229,819904529,
			819904528,183803729,297728985]
	for line: Array in streets:
		if int(line[0]) not in ways:
			continue
		var chain := PackedVector2Array()
		for v: Array in line[2]:
			chain.append(Vector2(v[0],v[1]))
		_asphalt(chain,float(line[1]))
	_asphalt(PackedVector2Array([_at(518.58,20.76),_at(518.51,13.49)]),6.95)
	# Measured kerb tangent, bus stop lay-by, pedestrian crossing and
	# the gaps in the green roadside railings on either side of it.
	_beam(_at(545.78,32.93),_at(638.30,32.93),2.94,2.94,.29,.29,CHALK)
	_beam(_at(535.67,24.94),_at(638.30,25.21),2.93,2.93,.26,.26,CHALK)
	for j in 14:
		var m := 556.80+j*5.65
		_mark(m,m+2.82,28.70+.0031*(m-546.),.13,CHALK)
	for j in 9:
		_mark(548.20,552.03,25.66+j*.79,.385,CHALK)
	for m: float in [546.93,553.20]:
		_mark(m,m+.31,29.03,6.84,CHALK)
		_island(m,32.86)
	_fence(552.97,561.77,33.36,4)
	_fence(566.25,579.85,33.36,6)
	_fence(610.40,624.40,33.36,6)
	# The untrimmed school way overlaps the race lanes. Model the
	# blue-and-ivory boundary and the inset entrance on the safe side
	# of the existing trees, without allowing that footprint onto track.
	_forecourt()


func _asphalt(chain: PackedVector2Array,width: float) -> void:
	var l := Vector2.ZERO
	var r := Vector2.ZERO
	for j in chain.size():
		var p := chain[j]
		var u := chain[maxi(j-1,0)].direction_to(p)
		var v := p.direction_to(chain[mini(j+1,chain.size()-1)])
		var t := (u+v).normalized()
		var crossfall := Vector2(-t.y,t.x)*(.5*width/maxf(t.dot(u),t.dot(v)))
		if j>0:
			_flat(l,p-crossfall,p+crossfall,r,3.028,ROAD)
		l=p-crossfall
		r=p+crossfall


func _mark(m0: float,m1: float,d: float,w: float,col: Color) -> void:
	_flat(_at(m0,d-w*.5),_at(m1,d-w*.5),_at(m1,d+w*.5),_at(m0,d+w*.5),3.064,col)


func _island(m: float,d: float) -> void:
	var p := _at(m,d)
	_beam(p-ALONG*.69,p+ALONG*.69,3.04,3.04,.73,.32,Color("dfb147"))
	for i in 3:
		var q := p+ALONG*(i*.42-.48)-ACROSS*.38
		_quad(_xyz(q,3.06),_xyz(q+ALONG*.19,3.06),_xyz(q+ALONG*.37,3.36),_xyz(q+ALONG*.18,3.36),INK)
	_rod(p,p,3.36,4.64,.066,GRILLE)
	_beam(p-ALONG*.30,p+ALONG*.30,4.30,4.30,.12,.64,Color("3169ab"))
	_wall(p-ALONG*.045-ACROSS*.07,p+ALONG*.045-ACROSS*.07,4.42,4.82,CHALK)


func _fence(m0: float,m1: float,d: float,count: int) -> void:
	var a := _at(m0,d)
	var b := _at(m1,d)
	_rod(a,b,4.16,4.16,.055,GREEN)
	_rod(a,b,3.34,3.34,.048,GREEN)
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_rod(p,p,3.13,4.23,.073,GREEN)
		if i==count:
			break
		var q := a.lerp(b,float(i+1)/count)
		_rod(p,q,3.35,4.14,.043,GREEN)
		_rod(p,q,4.14,3.35,.043,GREEN)


func _forecourt() -> void:
	var navy := Color("314865",.652)
	for run: Vector2 in [Vector2(533.30,550.63),Vector2(556.14,587.45),Vector2(595.81,631.24)]:
		var a := _at(run.x,17.28)
		var b := _at(run.y,17.28)
		_beam(a,b,2.96,2.96,.48,1.28,IVORY)
		_beam(a,b,4.20,4.20,.59,.18,navy)
		_beam(a,b,3.16,3.16,.56,.22,REVEAL)
		var count := ceili((run.y-run.x)/6.20)
		for i in count+1:
			var p := a.lerp(b,float(i)/count)
			_beam(p-ALONG*.20,p+ALONG*.20,3.03,3.03,.60,1.76,navy)
		_rod(a,b,4.66,4.66,.045,GRILLE)
	# Entrance guard room with a wraparound slot, side door and a
	# cantilevered pale eave. Set back the gate between the two walls.
	var l := _at(587.59,18.86)
	var r := _at(591.05,18.86)
	_beam(l,r,2.98,2.98,3.12,1.34,PUTTY)
	_beam(l,r,4.30,4.30,3.08,1.47,Color("264451",.95))
	_beam(l-ALONG*.29,r+ALONG*1.94,5.75,5.75,4.31,.32,IVORY)
	_beam(l-ALONG*.29,r+ALONG*1.94,6.06,6.06,4.30,.19,navy)
	for t: float in [.04,.52,.96]:
		var p := l.lerp(r,t)-ACROSS*1.55
		_beam(p-ALONG*.054,p+ALONG*.054,4.26,4.26,.16,1.52,SILL)
	_lamp(r+ALONG*.42,r+ALONG*1.46,5.63,5.63,.26,.13,DOWNLIGHT)
	for m: float in [550.68,556.12,591.49,595.73]:
		var p := _at(m,17.27)
		_beam(p-ALONG*.14,p+ALONG*.14,3.11,3.11,.34,1.06,CHALK)
		_beam(p-ALONG*.154,p+ALONG*.154,3.85,3.85,.36,.23,Color("bf4736"))


# The dark rectangle seen straight ahead past block VII is the hotel
# across Rua de Malaca. The one OSM way covers two distinct wings.
# The near corner is cylindrical above a faceted gold entrance screen.
func _dragon(ring: PackedVector2Array,top: float) -> void:
	var core := PackedVector2Array([_at(663.14,21.32),_at(687.66,21.85),
			_at(689.12,127.18),_at(662.03,127.09)])
	writer._block(st,core,1.73,8.26,Color("493d33",.672))
	writer._block(st,ring,8.26,15.21,BRASS)
	_hotel_lobby(_at(658.39,126.92),_at(659.65,17.91),18)
	_hotel_lobby(_at(659.65,17.91),_at(687.92,19.20),5)
	var face := -ALONG
	var mid := _at(659.33,46.09)
	_rib(mid+ACROSS*10.74,mid-ACROSS*10.74,8.45,15.14,.48,Color("d9aa65",.652))
	writer._letter(st,mid,face,11.93,.69,"金 龍 酒 店",Color("fff0b4",.818),4.18,4.78,650)
	for side: float in [-1.,1.]:
		var p := mid+ACROSS*side*10.27
		_rib(p+ACROSS*.14,p-ACROSS*.14,8.44,15.12,.59,Color("936735",.652))
	# Recess the centre of the building between the two separate wings.
	_beam(_at(669.60,67.23),_at(669.60,77.18),15.21,15.21,10.90,5.88,IVORY)
	_beam(_at(665.21,67.26),_at(665.21,77.12),17.18,17.18,2.31,2.24,JADE)
	_hotel_wing(true,top)
	_hotel_wing(false,top-3.15)


func _hotel_lobby(a: Vector2,b: Vector2,bays: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	_beam(a-n*1.89,b-n*1.89,7.98,7.98,4.34,.34,Color("a48a6b",.692))
	_rib(a,b,8.04,8.42,.43,BRASS)
	_rib(a,b,14.93,15.33,.38,Color("dfb269",.652))
	_rib(a,b,8.29,8.39,.54,WARM)
	var w := a.distance_to(b)/bays
	for j in bays:
		var p := a+u*(j+.5)*w
		var first := p-u*w*.5
		_beam(first+u*.04-n*1.25,first+u*.81-n*1.25,2.80,2.80,.77,5.20,BRASS)
		_wall(p-u*w*.47-n*2.73,p+u*w*.47-n*2.73,2.94,7.94,Color("323e3d",.672))
		_wall(p-u*.07-n*2.66,p+u*.07-n*2.66,3.04,7.98,BRASS)
		_wall(p-u*w*.46-n*2.68,p+u*w*.46-n*2.68,6.38,6.55,BRASS)
		if j%2==0:
			_lamp(p-u*.69-n*1.31,p+u*.69-n*1.31,7.82,7.82,.39,.17,DOWNLIGHT)
		# Diagonal joints in the satin metal spandrel terminate at the
		# frame, with lighter infill on selected diamonds.
		if bays>8 and j in [11,12,13,14]:
			continue
		var x := p+n*.082
		var y := 11.69
		var hw := w*.491
		var col := Color("d9a655",.652) if j%3==0 else Color("bd8a4d",.652)
		_quad(_xyz(x,y-3.14),_xyz(x+u*hw,y),_xyz(x,y+3.14),_xyz(x-u*hw,y),col)
		_rod(x-u*hw+n*.022,x+n*.022,y,y+3.14,.042,Color("9b7039",.652))
		_rod(x+n*.022,x+u*hw+n*.022,y+3.14,y,.042,Color("9b7039",.652))


func _hotel_wing(near: bool,top: float) -> void:
	var c := _at(665.42,24.26) if near else _at(664.47,122.40)
	var radius := 4.31
	var p := _at(687.41,19.95) if near else _at(688.27,126.71)
	var q := _at(687.87,67.55) if near else _at(688.05,76.64)
	var r := _at(661.11,67.55) if near else _at(660.16,76.64)
	var curve := PackedVector2Array()
	for i in 8:
		var angle := i*PI/14.
		var n := (-ALONG*cos(angle)-ACROSS*sin(angle)) if near else (ACROSS*cos(angle)-ALONG*sin(angle))
		curve.append(c+n*radius)
	var ring := curve.duplicate()
	if near:
		ring.append_array(PackedVector2Array([p,q,r]))
	else:
		ring.append_array(PackedVector2Array([r,q,p]))
	var eaves := top-2.19
	writer._block(st,ring,15.21,eaves,IVORY)
	var count := 14 if near else 13
	if near:
		_flutes(r,curve[0],11,count,eaves)
		_flutes(curve[7],p,6,count,eaves)
		_back_glass(p,q,eaves,count)
		_back_glass(q,r,eaves,count)
	else:
		_flutes(curve[7],r,12,count,eaves)
		_flutes(p,curve[0],6,count,eaves)
		_back_glass(r,q,eaves,count)
		_back_glass(q,p,eaves,count)
	# Join the two glass faces with a seven-facet drum and continuous
	# gold eyebrows. Each lip has a closed underside and a darker rim.
	for i in 7:
		var v := (curve[i]-c).normalized()
		var z := (curve[i+1]-c).normalized()
		var l := curve[i]+v*.17
		var h := curve[i+1]+z*.17
		writer._rooms(st,l,h,15.22,eaves,1,count,Color("568a91"))
		_wall(l+v*.052,l.lerp(h,.08)+v*.052,15.22,eaves,Color("355661",.652))
		for k in 10:
			var y := lerpf(15.30,eaves-.45,k/9.)
			var x := l+v*.49
			var a := h+z*.49
			_flat(l,h,a,x,y,INK)
			_wall(x,a,y,y+.37,BRASS)
			_flat(x,a,h,l,y+.37,SILL)
		var front := l+v*.08
		var back := h+z*.08
		var ya := eaves+.43+1.76*pow(absf((i-3.5)/3.5),2.)
		var yb := eaves+.43+1.76*pow(absf((i-2.5)/3.5),2.)
		_quad(_xyz(l,eaves-.06),_xyz(h,eaves-.06),_xyz(back,yb),_xyz(front,ya),BRASS)
		_quad(_xyz(front,ya),_xyz(back,yb),_xyz(h,eaves-.06),_xyz(l,eaves-.06),REVEAL)


# Thin gold fins split the two-pane turquoise strips. The outer
# limestone returns and an overhanging cap give them depth in reverse.
func _flutes(a: Vector2,b: Vector2,bays: int,rows: int,top: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var step := (a.distance_to(b)-1.68)/bays
	var low := 15.52
	_rib(a,b,top-.64,top,.95,IVORY)
	for i in bays:
		var mid := a+u*(.84+(i+.5)*step)
		var l := mid-u*step*.292
		var r := mid+u*step*.292
		writer._rooms(st,l+n*.085,r+n*.085,low,top-.64,2,rows,Color("568691"))
		_wall(mid-u*.046+n*.16,mid+u*.046+n*.16,low,top-.64,INK)
		_rib(l-u*.156,l,low,top-.64,.52,BRASS)
		_rib(r,r+u*.114,low,top-.64,.35,SILL)
		for j in rows:
			var level := lerpf(low,top-.64,j/float(rows))
			_wall(l+n*.132,r+n*.132,level,level+.112,INK)
		# Shallow triangular teeth visible against the sky.
		var p := mid-u*step*.49-n*.035
		var q := mid+u*step*.49-n*.035
		var z := mid+n*.02
		_quad(_xyz(p,top-.07),_xyz(q,top-.07),_xyz(z+u*.09,top+1.08),_xyz(z-u*.09,top+1.08),Color("ca9962",.652))


func _back_glass(a: Vector2,b: Vector2,top: float,count: int) -> void:
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var w := a.distance_to(b)
	var bays := maxi(2,roundi(w/4.38))
	for j in bays:
		var p := a.lerp(b,(j+.5)/bays)+n*.095
		writer._rooms(st,p-u*1.22,p+u*1.22,15.66,top-.64,2,count,Color("467279"))
	for j in count:
		var y := lerpf(15.66,top-.64,j/float(count))
		_wall(a+n*.156,b+n*.156,y,y+.62,PUTTY)
