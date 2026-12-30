extends "res://tools/guia/hill_mesh.gd"
## Northern street wall between Shanghai Street and the Lisboa stands.
## Each podium and its towers are separate Guia survey parcels. Use one
## shared floor datum per group. Never extend tower glazing through a shop.

const TOU_DECK := 16.44
const HOI_DECK := 22.39
const ON_DECK := 16.23
const KAM_DECK := 14.43
const SAND := Color("d7bb8c",.795)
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
			_kam_flats(ring,roof,16,[1,2])
		347053232:
			_kam_flats(ring,roof,17,[2,3])
		347053230:
			_kam_flats(ring,roof,17,[1,2])
		347053228:
			_kam_flats(ring,roof,17,[2,3])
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
				_beam(middle+n*1.04,middle+n*1.61,first-.23,first-.13,.21,.04,LIGHT)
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


func _kam_flats(ring: PackedVector2Array,roof: float,rows: int,exposed: Array) -> void:
	var finish := roof-.94
	var pitch := (finish-KAM_DECK)/rows
	writer._block(st,ring,KAM_DECK-.13,roof,SAND)
	for j in ring.size():
		var a := ring[j]
		var b := ring[(j+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var width := a.distance_to(b)
		var count := maxi(2,roundi(width/3.07))
		writer._rooms(st,a+n*.047,b+n*.047,KAM_DECK+.17,finish,count*2,rows,Color("45504a"))
		if not j in exposed:
			continue
		var projected := 1.21 if j==2 else .86
		_rib(a,b,finish,roof,projected,SAND)
		for k in count+1:
			var p := a.lerp(b,float(k)/count)
			_rib(p-u*.19,p+u*.19,KAM_DECK,finish,.16,SAND)
		for i in rows:
			var y := KAM_DECK+i*pitch
			var corner := a+n*projected
			var end := b+n*projected
			# Broad cream terrace edges wrap onto the side facing the
			# stands. Keep each enclosure behind its projecting rail.
			_rib(a,b,y,y+.19,projected,PEWTER)
			_panel(corner,end,y+.18,y+1.09,SAND)
			_panel(corner+n*.04,end+n*.04,y+1.07,y+1.18,SALT)
			_panel(a+n*.15,b+n*.15,y+pitch-.39,y+pitch,BISCUIT)
			var slot := posmod(j*5+i*7,count)
			var p := a.lerp(b,(slot+.5)/count)
			if i%4==1:
				_panel(p-u*1.07+n*.23,p+u*1.07+n*.23,y+1.17,y+pitch-.46,JADE)
			if i%4 or i<6:
				_condenser(p+n*.22,u,n,y+1.34,i+2*j)

	# Close the return where the two projecting balcony runs meet.
	var side: int = exposed[1]
	var joint := ring[side]
	var before := ring[side-1].direction_to(joint)
	var after := joint.direction_to(ring[(side+1)%ring.size()])
	var left := joint+Vector2(before.y,-before.x)*(1.21 if side==3 else .86)
	var right := joint+Vector2(after.y,-after.x)*(1.21 if side==2 else .86)
	var tip := left+right-joint
	for i in rows+1:
		var crown := i==rows
		var y := KAM_DECK+i*pitch
		var cap := roof if crown else y+.19
		_quad(_xyz(joint,y),_xyz(right,y),_xyz(tip,y),_xyz(left,y),PEWTER.darkened(.32))
		_quad(_xyz(joint,cap),_xyz(left,cap),_xyz(tip,cap),_xyz(right,cap),SAND if crown else PEWTER)
		_panel(left,tip,y,cap,SAND if crown else PEWTER)
		_panel(tip,right,y,cap,SAND if crown else PEWTER)
		if not crown:
			_panel(left,tip,cap,y+1.08,SAND)
			_panel(tip,right,cap,y+1.08,SAND)
			_panel(left,tip,y+1.08,y+1.18,SALT)
			_panel(tip,right,y+1.08,y+1.18,SALT)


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
