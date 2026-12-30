extends "res://tools/guia/hill_mesh.gd"
## Nearer facades recovered from the road-exclusion pass. Source outlines
## and measured setbacks are kept separate in frontages.json.
const SOURCE := "res://tools/guia/frontages.json"
const BRICK := Color("a56a58",.794)
const SEAGREEN := Color("3b6566")
const TILE := Color("d9d1c6",.794)
const WINDOW := Color("263e49")
const ACCENTS := [Color("586c76"), Color("7f685e"), Color("8c9387"), Color("3e6660"), Color("75757d"), Color("6f8b86")]
var plots: Array[PackedVector2Array] = []
var bounds: Array[Rect2] = []


func build(cells: Dictionary) -> void:
	var ridge := preload("res://tools/guia/ridge_homes.gd").new(writer)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	assert(data.parcels.size()==19)
	for row: Dictionary in data.parcels:
		var id := int(row.way)
		var ring := PackedVector2Array()
		for p: Array in row.ring:
			ring.append(Vector2(p[0],p[1]))
		assert(not Geometry2D.is_polygon_clockwise(ring) and row.clearance>=2.46)
		plots.append(ring)
		var rect := Rect2(ring[0],Vector2.ZERO)
		for p in ring:
			rect=rect.expand(p)
		bounds.append(rect.grow(2.75))
		var key := Vector2i(105,int(row.station/164.))
		if not cells.has(key):
			st=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			cells[key]=st
		else:
			st=cells[key]
		var base: float=row.base
		var roof: float=base+row.height
		if row.group=="ridge":
			ridge.build(st,id,ring,base,roof)
			continue
		match id:
			205784482:
				preload("res://tools/guia/seng_vo.gd").new(writer).build(st,ring,base,roof,int(row.levels))
			347053215:
				_residence(ring,[0,1,3],base,roof,Color("e0d6c3"),Color("697e78"),2)
			347053229:
				_inn(ring,base,roof)
			330666097:
				_residence(ring,[0,1,13],base,roof,Color("ccb599"),Color("5e625a"),3)
			330666100:
				writer._carpark(st,ring)
			693559553:
				_pavilion(ring,base,roof)
			_:
				_terrace(ring,id,base,roof)


func occupied(point: Vector2) -> bool:
	for i in plots.size():
		if not bounds[i].has_point(point):
			continue
		var ring := plots[i]
		if Geometry2D.is_point_in_polygon(point,ring):
			return true
		for k in ring.size():
			if Geometry2D.get_closest_point_to_segment(point,ring[k-1],ring[k]).distance_to(point)<2.15:
				return true
	return false


func _inn(ring: PackedVector2Array,base: float,roof: float) -> void:
	writer._block(st,ring,base-6.,roof,TILE)
	for i in [0,1,2,3,6]:
		var a := ring[i]
		var b := ring[i+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var w := a.distance_to(b)
		_rib(a,b,base-1.23,base+3.85,.1,LOBBY)
		_rib(a,b,base+3.85,base+4.16,1.08,BRICK)
		_rib(a,b,base+4.16,base+5.09,.63,SEAGREEN)
		if i==6:
			writer._letter(st,(a+b)*.5,n,base+4.62,.68,"金 灣 賓 館",WARM,1.53,.97,600)
		var bay_count := maxi(1,roundi(w/2.8))
		writer._rooms(st,a+n*.025,b+n*.025,base+5.1,roof-.5,bay_count,6,WINDOW)
		for j in 7:
			var y := lerpf(base+5.1,roof-.5,j/6.)
			_rib(a,b,y-.51,y+.57,.21,TILE)
		for j in bay_count:
			var p := a.lerp(b,j/float(bay_count))
			_rib(p,p+u*.29,base+4.97,roof,.26,IVORY)
			_rib(p,p+u*.26,base-1.05,base+3.87,.43,BRICK)
		_rib(a,b,roof-.57,roof+.19,.47,IVORY)


func _pavilion(ring: PackedVector2Array,base: float,roof: float) -> void:
	writer._block(st,ring,base-8.,roof,Color("b7ab8e",.794))
	for i in [2,3,4]:
		var a := ring[i]
		var b := ring[i+1]
		var u := a.direction_to(b)
		_rib(a,b,roof-.51,roof+.11,.82,IVORY)
		_rib(a+u*.33,b-u*.33,base+.16,roof-1.,.13,SEAGREEN)
		for j in 5:
			_rib(a+u*.32,b-u*.32,roof-1.3-.25*j,roof-1.2-.25*j,.28,METAL)


func _terrace(ring: PackedVector2Array,id: int,base: float,roof: float) -> void:
	# Narrow adjoining addresses returning towards Melco. Each has a
	# different entrance, bay width, balcony line and coping height.
	var index := [1309653199,1309653198,1309653197,693559554,1309653200,1309653201].find(id)
	assert(index>=0)
	var front := 2 if index<4 else 1
	var a := ring[front]
	var b := ring[front+1]
	var u := a.direction_to(b)
	var n := Vector2(u.y,-u.x)
	var w := a.distance_to(b)
	var trim: Color=ACCENTS[index]
	var tile: Color=[Color("c8c6b7",.795),TILE,Color("d2b599",.794),Color("afc4bd",.794),TILE,Color("d8c9bd",.795)][index]
	var floors := maxi(5,roundi((roof-base-4.68)/3.21))
	var pitch := (roof-base-4.68)/floors
	var bays := 4 if index in [0,2,4] else 5
	writer._block(st,ring,base-16.,roof,tile)
	writer._rooms(st,a+n*.038,b+n*.038,base+4.,roof-.68,bays*2,floors,WINDOW)
	_rib(a,b,base-4.4,base+4.,.13,trim)
	var door := a+u*(w*.32 if index%2 else w*.68)
	var vent := a+u*(w*.79 if index%2 else w*.21)
	_rib(door-u*2.21,door+u*2.21,base-.47,base+3.26,.17,LOBBY)
	_rib(door-u*2.38,door+u*2.38,base+3.19,base+3.48,1.07,IVORY)
	_rib(door-u*1.67,door+u*1.67,base+3.12,base+3.2,.89,LIGHT)
	for k in range(-1,2):
		var p := door+u*(k*1.93)
		_rib(p-u*.101,p+u*.101,base-.14,base+3.29,.46,IVORY if k else METAL)
	_rib(vent-u*1.5,vent+u*1.5,base-.74,base+2.78,.17,SHUTTER)
	for k in 9:
		_rib(vent-u*1.49,vent+u*1.49,base+.25*k,base+.25*k+.069,.25,METAL)
	for floor_id in floors:
		var y := base+4.+pitch*floor_id
		_rib(a,b,y-.42,y+.63,.17,tile)
		_rib(a,b,y+.54,y+.72,.29,trim)
		if floor_id>6:
			continue
		var t := .5 if index%3==1 else .28 if index%3==0 else .72
		var p := a.lerp(b,t)
		var h := w*.19
		_rib(p-u*h,p+u*h,y-.17,y+.09,.86,IVORY)
		_rib(p-u*h+n*.77,p+u*h+n*.77,y+.05,y+.79,.078,trim)
		_rib(p-u*h,p-u*(h-.13),y,y+pitch,.82,tile)
		_rib(p+u*(h-.13),p+u*h,y,y+pitch,.82,tile)
		_rib(p-u*h+n*.74,p+u*h+n*.74,y+1.,y+1.08,.13,METAL)
		if (floor_id+index)%2:
			var ac := a.lerp(b,.88 if t<.51 else .09)
			_rib(ac-u*.52,ac+u*.52,y+.07,y+.84,.48,IVORY)
			_rib(ac-u*.43,ac+u*.19,y+.17,y+.74,.51,SHUTTER)
	for k in bays+1:
		var p := a.lerp(b,k/float(bays))
		_rib(p-u*.129,p+u*.129,base+3.58,roof,.19 if k%2 else .35,tile)
	_rib(a,b,roof-.64,roof+.18,.45,IVORY)
	if index in [0,5,3]:
		var edge: int = (front-1 if index==0 else (front+1)%4)
		_balcony(ring[edge],ring[(edge+1)%4],base+4.,roof,7,floors,tile)
