extends "res://tools/guia/street_mesh.gd"
## The start follows two different structures. The yellow roof belongs to
## the main stand. The temporary open tier follows the outside of Turn 1.
const Layout := preload("res://game/scripts/core/guia_seating.gd")
const ZINC := Color("849099")
const BRACE := Color("636966")
const INK := Color("171f29")
const DIVIDER := Color("df9a19")
const PORCELAIN := Color("f4ecde")
const HONEY := Color("f6bb34")
const CANVAS := Color("e8a926")
const SEATS := [Color("9b4c28"), Color("955127"), Color("d2963a"), Color("406361")]
const FASCIA := Color("efa416")
const STEP := Color("8c8e8b")


func build(cells: Dictionary) -> void:
	for k in Layout.BANKS.size():
		var bank: Array = Layout.BANKS[k]
		_begin(cells, k)
		for s: int in range(bank[0],bank[1],6):
			_tier(s,bank)
			if k == 0:
				_roof(s)
	_begin(cells, Layout.BANKS.size())
	_links()
	_lift_foot()
	_round_landing()


func _begin(cells: Dictionary, k: int) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(112,k)] = st


func _along(s: int, side: float) -> Vector2:
	var p: Array = writer.road[posmod(roundi(s*.5),writer.road.size())]
	return Vector2(p[0],p[2])+Vector2(cos(p[4]),-sin(p[4]))*side


func _base(s: int) -> float:
	return writer.road[posmod(roundi(s*.5),writer.road.size())][1]


# A row joins the radial ends of a six-metre bay. Keep both elevations
# when the terrace follows the rising shoulder.
func _tier(s: int, bank: Array) -> void:
	var s2 := s+6
	var y := _base(s)
	var y2 := _base(s2)
	var aisle := Layout.aisle(s)
	var a := _along(s,7.28)
	var b := _along(s2,7.28)
	var front := Layout.BASE
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var height := front+.99
	_beam(a,b,y-1.4,y2-1.4,.26,front+1.34,BRACE)
	_beam(a+n*.158,b+n*.158,y+.84,y2+.84,.098,front-.85,DIVIDER)
	_beam(a,b,y+1.87,y2+1.87,.23,.16,INK)
	_beam(a,b,y+height,y2+height,.088,.075,ZINC)
	for j in 3:
		var p := a.lerp(b,j/3.)
		var bench := lerpf(y,y2,j/3.)
		_box(p,.068,.068,bench+front,bench+height+.025,ZINC)
	var depth := Layout.TREAD
	var rows: int = bank[2]
	for row in rows:
		var offset := Layout.FRONT+row*depth
		var rise := front+row*Layout.RISE
		var l := _along(s,offset)
		var r := _along(s2,offset)
		var l2 := _along(s,offset+depth)
		var r2 := _along(s2,offset+depth)
		var h := y+rise
		var top := y2+rise
		_quad(_xyz(l,h),_xyz(r,top),_xyz(r2,top),_xyz(l2,h),STEP)
		_quad(_xyz(l,h-Layout.RISE),_xyz(r,top-Layout.RISE),_xyz(r,top),_xyz(l,h),BRACE)
		if aisle:
			var x := l.lerp(l2,.46)
			var z := x.lerp(r.lerp(r2,.46),.23)
			var step_end := lerpf(h,top,.23)
			_beam(x,z,h,step_end,.41,.225,STEP)
			_beam(x,z,h+.205,step_end+.205,.445,.035,HONEY)
			l=l.lerp(r,.23)
			l2=l2.lerp(r2,.23)
			h=step_end
		var pos := l.lerp(l2,.5)
		var last := r.lerp(r2,.5)
		var paint: Color = SEATS[posmod(row+floori(s/6.),4)]
		_beam(pos+u*.12,last-u*.12,h+.027,top+.027,.49,Layout.SEAT-.027,paint)
		_beam(pos+u*.12-n*.26,last-u*.12-n*.26,h+.14,top+.14,.082,.45,paint.darkened(.15))
		for side in 2:
			if (side == 0 and s != bank[0] and not aisle) or (side == 1 and s2 != bank[1]):
				continue
			var p := l if side == 0 else r
			var q := l2 if side == 0 else r2
			var edge := h if side == 0 else top
			_beam(p,q,edge-.55,edge-.55,.13,1.33, DIVIDER if not aisle or side==1 else BRACE)
			_beam(p,q,edge+.84,edge+.84+Layout.RISE,.067,.053,ZINC)
			_box(p,.06,.06,edge-.12,edge+.93,ZINC)
		if row%3 == 0:
			_box(l,.19,.19,y-1.2,h-.18,BRACE)
	# The open bleachers have a very thin rear guard, not a second roof.
	var last_row := Layout.FRONT+rows*Layout.TREAD
	var rail := front+(rows-1)*Layout.RISE
	var rear := _along(s,last_row)
	var end := _along(s2,last_row)
	_beam(rear,end,y+rail-.48,y2+rail-.48,.17,1.12,BRACE)
	_beam(rear,end,y+rail+1.05,y2+rail+1.05,.07,.068,ZINC)
	_box(rear,.18,.18,y-1.25,y+rail+1.1,BRACE)
	_beam(rear,end,y+.61,y2+rail-.49,.14,.14,BRACE)


# A double chord projecting from the back of the seating. Every second
# module carries the suspended lamps. The fabric panels are shallow arcs
# with a rolled front edge rather than a slab with a yellow decal.
func _roof(s: int) -> void:
	var s2 := s+6
	var y := _base(s)
	var y2 := _base(s2)
	var nose := 6.78
	var post := 20.57
	var a := _along(s,nose)
	var b := _along(s2,nose)
	var r := _along(s,post)
	_box(r,.26,.26,y-1.3,y+11.46,BRACE)
	_beam(a,r,y+11.13,y+10.38,.16,.13,BRACE)
	_beam(a,r,y+11.75,y+11.54,.16,.135,ZINC)
	for j in 8:
		var f := j*.125
		var g := f+.125
		var y0 := (11.13-.75*f) if j%2==0 else (11.75-.21*f)
		var y1 := (11.13-.75*g) if j%2 else (11.75-.21*g)
		_beam(a.lerp(r,f),a.lerp(r,g),y+y0,y+y1,.08,.108,BRACE)
	for k in 4:
		var left := nose+3.73*k
		var right := left+3.73
		var high := 11.98+.515*sin(PI*k/4.)-.066*k
		var low := 11.98+.515*sin(PI*(k+1)/4.)-.066*(k+1)
		_quad(_xyz(_along(s,left),y+high),_xyz(_along(s2,left),y2+high),
				_xyz(_along(s2,right),y2+low),_xyz(_along(s,right),y+low),HONEY if s%12 else CANVAS)
		_beam(_along(s,left),_along(s2,left),y+high-.094,y2+high-.094,.105,.136,ZINC)
	_beam(a,b,y+10.59,y2+10.59,.24,1.69,FASCIA)
	_beam(a,b,y+10.54,y2+10.54,.28,.078,HONEY)
	_beam(a,b,y+12.26,y2+12.26,.28,.087,HONEY)
	_box(a,.32,.34,y+10.53,y+12.30,DIVIDER)
	if s%12==0:
		_lamp(_along(s,10.4),_along(s,13.95),y+10.57,y+10.4,.32,.12)


# M26: white tubular Warren trusses carry a covered footbridge. Its yellow
# and charcoal screens have separate faces for the two directions.
func _links() -> void:
	const DECK := 9.7
	var centre := _along(110,0)
	var n := _along(110,1)-centre
	var u := Vector2(n.y,-n.x)
	var a := centre-n*35.86
	var b := centre+n*14.5
	_beam(a,b,8.91,8.91,4.36,DECK-8.91,BRACE)
	for i in 9:
		var high := 12.29+1.02*sin(i*PI/9.)
		var low := 12.29+1.02*sin((i+1)*PI/9.)
		var k := u*(i*4.32/9.-2.16)
		var f := k+u*.48
		_quad(_xyz(a+k,high),_xyz(b+k,high),_xyz(b+f,low),_xyz(a+f,low),PORCELAIN)
	for sign_side: float in [-1.,1.]:
		var face := sign_side*u
		var l := a+face*2.14
		var r := b+face*2.14
		for y: float in [8.82,11.13,12.89]:
			_beam(l,r,y,y,.19,.16,PORCELAIN)
		for k in 28:
			var p := l.lerp(r,k/28.)
			var q := l.lerp(r,(k+1)/28.)
			_beam(p,q,11.21 if k%2 else 12.86,12.86 if k%2 else 11.21,.118,.14,PORCELAIN)
			if k%2==0:
				_box(p,.117,.117,9.18,12.94,ZINC)
		_beam(l,r,9.0,9.0,.135,2.09,HONEY)
		var d := centre+face*2.235
		var right := Vector2(face.y,-face.x)
		# Face is the outward normal. Keep the word and race squares
		# legible when viewed from either lane, including a reverse lap.
		var bot := d-right*5.2
		var top := d+right*6.71
		_quad(_xyz(bot,9.01),_xyz(top,9.01),_xyz(top+right*1.54,11.08),_xyz(bot+right*1.54,11.08),INK)
		_raised_letters(d+right*1.32+face*.036,face,10.03,8.65,1.16,.026,"GUIA",PORCELAIN,815,INK)
		for x in range(-12,-7):
			for k in 4:
				if posmod(x+k,2)==0:
					var corner := d+right*(x*.46-1.4)+face*.057
					var lo := 9.13+.46*k
					_quad(_xyz(corner,lo),_xyz(corner+right*.46,lo),_xyz(corner+right*.46,lo+.46),_xyz(corner,lo+.46),INK)
	for off: float in [-20.08,-7.52,7.49]:
		var p := centre+n*off
		_beam(p-u*1.79,p+u*1.79,1.82,1.82,.49,6.88,ZINC)
		_beam(p-u*2.19,p+u*2.19,8.42,8.42,.84,.49,BRACE)
	for i in 12:
		var p := a.lerp(b,(i+.5)/12.)
		_beam(p-u*2.11,p+u*2.11,8.735,8.735,.142,.232,BRACE)
	for off: float in [-16.,-10.,-4.,2.,8.]:
		_lamp(centre+n*off-u*1.76,centre+n*off+u*1.76,8.712,8.712,.25,.084)


# Rear landing follows the outside edge of M26. This is a round building,
# not a stand column. Its radial slit windows face the reservoir path.
func _lift_foot() -> void:
	var c := _along(110,17.05)
	for k in 18:
		var a := c+Vector2.from_angle(k*TAU/18.)*4.68
		var b := c+Vector2.from_angle((k+1)*TAU/18.)*4.68
		_beam(a,b,2.06,2.06,.36,11.53,FACING)
		_beam(a,b,12.57,12.57,.52,1.1,ZINC)
		if k%3:
			_beam(a,b,5.51,5.51,.39,3.31,GLASS)
		_beam(a,b,9.02,9.02,.44,.51,PORCELAIN)
		var mid := _xyz(c,13.6)
		_quad(_xyz(a,13.64),_xyz(b,13.64),mid.lerp(_xyz(b,13.64),.03),mid.lerp(_xyz(a,13.64),.03),BRACE)


# OSM way 696302671, the much smaller dam-side building outside the bend.
func _round_landing() -> void:
	var ring := PackedVector2Array([
		Vector2(840.94,-757.24),Vector2(840.81,-758.57),Vector2(841.86,-760.98),
		Vector2(844.96,-763.),Vector2(848.01,-763.49),Vector2(852.22,-762.33),
		Vector2(854.4,-759.4),Vector2(853.25,-755.95),Vector2(848.56,-753.71),
		Vector2(845.72,-753.74),Vector2(843.68,-754.51),Vector2(842.47,-755.08)])
	writer._block(st,ring,2.31,13.81,FACING)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		_beam(a,b,13.36,13.36,.42,.47,PORCELAIN)
		_beam(a,b,10.69,10.69,.36,.53,BRACE)
		_beam(a,b,8.68,8.68,.18,.19,PORCELAIN)
		if k%3:
			_beam(a+u*.11+n*.07,b-u*.11+n*.07,11.26,11.26,.095,2.,GLASS)
		_box(a,.14,.14,10.57,13.57,ZINC)
