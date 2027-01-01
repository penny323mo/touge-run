extends "res://tools/guia/street_mesh.gd"
## Race control, garages and service lane on the forward survey. All heights
## are world Y. The apron stops behind the permanent race fence on both laps.
const IVORY := Color("efece1",.794)
const SILVER := Color("bac4c5",.652)
const INK := Color("202938")
const CHARCOAL := Color("34373d")
const FRAME := Color("54606a")
const EAVES := Color("c4c7c5")
const SIGNAL := Color("ffb81d")
const MARINE := Color("1a3863")
const ASPHALT := Color("545356")
const SEAM := Color("403f41")
const CHALK := Color("e6e4d8")
const CREWS := [Color("155a97"),Color("b82831"),Color("343542"),Color("d5d9da"),
		Color("186d61"),Color("de6b22"),Color("24396b"),Color("434856")]
const FRONT := 22.93
const REAR := 36.205
const END := 199.58
const GALLERY := 9.70
# Surveyed outer contour of OSM 646174084, in the map's XZ metres.
# The two remaining sides of the footprint meet the stair core.
const TOWER := [
	Vector2(1082.38,-686.38),Vector2(1083.76,-688.59),Vector2(1084.87,-691.25),
	Vector2(1085.54,-694.05),Vector2(1085.73,-696.93),Vector2(1085.45,-699.80),
	Vector2(1084.69,-702.57),Vector2(1083.49,-705.20),Vector2(1082.51,-706.66),
	Vector2(1081.84,-707.41),Vector2(1081.05,-708.04),Vector2(1080.16,-708.55),
	Vector2(1079.21,-708.89),Vector2(1078.22,-709.07),Vector2(1077.21,-709.09),
	Vector2(1076.20,-708.94),Vector2(1075.24,-708.63),Vector2(1074.34,-708.17),
	Vector2(1073.53,-707.56),Vector2(1072.14,-706.21),Vector2(1070.42,-703.89),
	Vector2(1069.11,-701.32),Vector2(1068.25,-698.57),Vector2(1067.85,-695.70)]
# Station, outside edge, near and far edges of the fast lane. The service
# road bends away from the highway before control and rejoins at 322.6 m.
# The two painted edges are estimates inside ways 206824061 and 1151228051.
const APRON := [
	Vector4(-210,26.9,17.9,22.55),Vector4(-204,26.8,17.5,22.15),
	Vector4(-118,21.85,12.0,16.65),Vector4(-108,24.1,11.25,15.90),
	Vector4(-102,27.4,10.83,15.48),Vector4(-90,28.75,10.2,14.85),
	Vector4(-46,23.4,9.58,14.4),Vector4(-24,24.6,10.11,14.91),
	Vector4(-12,32.1,10.82,15.47),Vector4(6,27.1,10.82,15.47),
	Vector4(22,26.9,9.62,14.54),Vector4(196,26.6,9.42,14.34),
	Vector4(206,26.65,9.53,14.52),Vector4(232,24.1,10.55,15.55),
	Vector4(258,22.7,11.63,16.31),Vector4(282,20.8,12.56,17.24),
	Vector4(306,19.4,12.51,17.08),Vector4(310,18.6,11.93,16.51),
	Vector4(314,16.4,10.52,14.91),Vector4(318,13.45,8.23,12.54),
	Vector4(322,8.77,6.95,8.22)]
var zero: Vector2
var along: Vector2
var away: Vector2


func build(cells: Dictionary) -> void:
	var sample: Array = writer.road[0]
	zero=Vector2(sample[0],sample[2])
	along=Vector2(-sin(sample[4]),-cos(sample[4]))
	away=Vector2(along.y,-along.x)
	_batch(cells,0)
	_apron()
	_batch(cells,1)
	_control()
	_wing(11.4,106.,16,0)
	# Only a low garage beneath the footbridge. The 8 m slot through
	# the entire upper floor, flags and roof belongs to the crossing.
	_run(106.,114.,FRONT,REAR,1.89,7.25,FRAME)
	_panel(106.,114.,FRONT-.035,3.24,6.86,CHARCOAL)
	for j in 7:
		_panel(106.18,113.82,FRONT-.08,3.62+j*.44,3.69+j*.44,METAL)
	_batch(cells,2)
	_wing(114.,END,14,16)
	_end_wall()
	for s: float in [-59.,32.,83.,147.,198.]:
		st=cells[Vector2i(110,1 if s<106. else 2)]
		_floods(s)
	for s: float in [17.,45.,70.,97.,128.,158.,185.]:
		st=cells[Vector2i(110,1 if s<106. else 2)]
		_timing(s)


func _batch(cells: Dictionary,id: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(110,id)]=st


# The long walls of way 192179974 are straight, including the last 10 m
# where the circuit starts to bend. Positive depth here is race left.
func _plan(s: float,d: float) -> Vector2:
	return zero+along*s+away*(d-.0015*s)


func _at(s: float,d: float,y: float) -> Vector3:
	return _xyz(_plan(s,d),y)


func _grade(s: float) -> float:
	var i := floori(s*.5)
	var n: int = writer.road.size()
	return lerpf(writer.road[posmod(i,n)][1],writer.road[posmod(i+1,n)][1],s*.5-i)-.018


func _screen(a: Vector2,b: Vector2,lo: float,hi: float,paint: Color) -> void:
	_quad(_xyz(a,lo),_xyz(a,hi),_xyz(b,hi),_xyz(b,lo),paint)


func _panel(a: float,b: float,d: float,lo: float,hi: float,paint: Color) -> void:
	_screen(_plan(a,d),_plan(b,d),lo,hi,paint)


func _run(a: float,b: float,d0: float,d1: float,lo: float,hi: float,paint: Color) -> void:
	var p := _plan(a,d0)
	var q := _plan(b,d0)
	var r := _plan(b,d1)
	var v := _plan(a,d1)
	_screen(p,q,lo,hi,paint)
	_screen(q,r,lo,hi,paint)
	_screen(r,v,lo,hi,paint)
	_screen(v,p,lo,hi,paint)
	_quad(_xyz(p,hi),_xyz(v,hi),_xyz(r,hi),_xyz(q,hi),paint)
	_quad(_xyz(p,lo),_xyz(q,lo),_xyz(r,lo),_xyz(v,lo),paint.darkened(.23))


func _tube(a: Vector3,b: Vector3,r: float,paint: Color) -> void:
	writer._tube(st,a,b,r,paint)


func _apron() -> void:
	var edges := PackedVector3Array()
	var ink := [Color("615f5c"),CHALK,ASPHALT,Color("4c4b4b"),ASPHALT,Color("4e4d4e"),
			ASPHALT,CHALK,SEAM,CHALK,Color("62605d"),Color("484749")]
	for j in range(1,APRON.size()):
		var a: Vector4 = APRON[j-1]
		var b: Vector4 = APRON[j]
		var step := 4 if a.x>=196 and a.x<282 else 12
		# Interpolate the survey's actual road normal at every section,
		# including the last samples before the lap wraps.
		for s in range(int(a.x),int(b.x)+1,2):
			if s==int(a.x) and not edges.is_empty(): continue
			if s!=int(b.x) and (s-int(a.x))%step!=0: continue
			var profile := a.lerp(b,inverse_lerp(a.x,b.x,s))
			var row: Array = writer.road[posmod(s>>1,writer.road.size())]
			var p := Vector3(row[0],row[1]-.018,row[2])
			var n := Vector3(-cos(row[4]),0.,sin(row[4]))
			var w := profile.w-profile.z
			var now := PackedVector3Array()
			for d: float in [row[3]+.12,profile.z-.115,profile.z,profile.z+w*.257,
					profile.z+w*.337,profile.z+w*.68,profile.z+w*.758,profile.w,
					profile.w+.123,profile.w+.24,profile.w+.346,profile.y-.141,profile.y]:
				now.append(p+n*d)
			if edges.is_empty():
				_quad(now[-1]+Vector3.DOWN*1.7,now[-1],now[0],now[0]+Vector3.DOWN*1.7,FRAME)
			else:
				for k in ink.size():
					_quad(edges[k],edges[k+1],now[k+1],now[k],ink[k])
				_quad(edges[-1],edges[-1]+Vector3.DOWN*1.7,now[-1]+Vector3.DOWN*1.7,now[-1],FRAME)
			edges=now
	_quad(edges[0]+Vector3.DOWN*1.7,edges[0],edges[-1],edges[-1]+Vector3.DOWN*1.7,FRAME)


# A floor and its soffit close the asymmetric nose. Use triangles from
# the measured ring so the re-entrant corner never crosses the stair core.
func _cap(ring: PackedVector2Array,y: float,up: bool,paint: Color) -> void:
	var indices := Geometry2D.triangulate_polygon(ring)
	st.set_normal(Vector3.UP if up else Vector3.DOWN)
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	for j in range(0,indices.size(),3):
		var a := _xyz(ring[indices[j]],y)
		var b := _xyz(ring[indices[j+1]],y)
		var c := _xyz(ring[indices[j+2]],y)
		var flip := ((c-a).cross(b-a).y>0.)!=up
		st.add_vertex(a)
		st.add_vertex(c if flip else b)
		st.add_vertex(b if flip else c)


func _column(p: Vector2,r: float,lo: float,hi: float,paint: Color,capped := false) -> void:
	var ring := PackedVector2Array()
	for j in 10:
		ring.append(p+Vector2.from_angle(-TAU*j/10.)*r)
	for j in 10:
		_screen(ring[j],ring[(j+1)%10],lo,hi,paint)
	if capped:
		_cap(ring,lo,false,paint.darkened(.23))
		_cap(ring,hi,true,paint)


func _control() -> void:
	# A continuous service lane passes between the round piers. The
	# 24.1 m mapped height includes the pale crown above three floors.
	var ring := PackedVector2Array(TOWER)
	ring.append(Vector2(1083.10,-694.25))
	_cap(ring,8.67,false,Color("daa647",.795))
	_cap(ring,22.98,true,EAVES)
	for p: Vector2 in [Vector2(-3.82,9.97),Vector2(-8.11,16.85),Vector2(.93,16.85),Vector2(-4.,21.72)]:
		var centre := _plan(p.x,p.y)
		_column(centre,.55,1.85,8.25,Color("434951"))
		_column(centre,.72,8.25,8.67,FRAME,true)
		_column(centre,.64,2.85,3.54,METAL,true)
		_lamp(centre+away*.93-along*.55,centre+away*.93+along*.55,8.584,8.584,.20,.086,DOWNLIGHT)
	for i in TOWER.size()-1:
		var a: Vector2 = TOWER[i]
		var b: Vector2 = TOWER[i+1]
		var axis := a.direction_to(b)
		var n := Vector2(-axis.y,axis.x)
		var count := 2 if a.distance_to(b)>2.12 else 1
		for j in count:
			var p := a.lerp(b,j/float(count))
			var q := a.lerp(b,(j+1.)/count)
			for k in 4:
				var y := 8.67+k*4.54
				var gold := posmod(i*2+j+int(i*.54)+3*k,7) in [0,1,3,5]
				_screen(p,q,y,y+.69,Color("ffc622",.795) if gold else CHARCOAL)
				if k==3: continue
				var hue: Color = [Color("365f62",.95),Color("3a615c",.95),
						Color("47696b",.95),Color("31585a",.95)][posmod(7*i+5*j+3*k,4)]
				if (3*i+j+k)%5==1:
					writer._rooms(st,q,p,y+.69,y+4.54,1,1,Color("31545b"))
				else:
					_screen(p,q,y+.69,y+4.54,hue)
			_screen(p+n*.025,p+axis*.042+n*.025,8.68,22.97,INK)
		for k in 4:
			var h := 8.67+4.54*k
			_beam(a,b,h,h,.105,.073,INK)
		_screen(a,b,22.98,23.87,Color("608590",.95))
		_beam(a,b,23.87,23.87,.081,.068,SILVER)
	for i in range(ring.size()-2,ring.size()):
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		_screen(a,b,21.6,22.98,CHARCOAL)
		_screen(a,b,22.98,23.87,Color("608590",.95))
		_beam(a,b,23.87,23.87,.081,.068,SILVER)
	_roof_canopy(_plan(-3.77,16.83))
	_spine()


# An open canopy shelters the control deck. Each of four arched cuts
# descends to a common springing at the glass parapet. Keep the crown
# and the control-room floor at the original heights.
func _roof_canopy(centre: Vector2) -> void:
	var crown := PackedVector2Array()
	var last := PackedVector3Array()
	for i in 33:
		var direction := Vector2.from_angle((i%32)*TAU/32.+.34)
		var t := ((i%8)-4.)*.25
		var opening := sqrt(maxf(0.,1.-1.20*t*t))
		var low := .618*opening
		var line := PackedVector3Array()
		for j in 6:
			var angle := lerpf(low,1.47,j*.2)
			var point := centre+direction*(5.42*cos(angle))
			line.append(_xyz(point,22.98+3.28*sin(angle)))
			if i<32 and j==5:
				crown.append(point)
		if i>0:
			for j in 5:
				_quad(last[j],line[j],line[j+1],last[j+1],Color("f1f0e9",.794))
			_quad(line[0],last[0],last[0]-Vector3.UP*.108,line[0]-Vector3.UP*.108,EAVES)
		last=line
	_cap(crown,last[5].y,true,IVORY)
	for i in 4:
		var v := Vector2.from_angle(i*TAU*.25+.34)
		_column(centre+v*5.42,.116,22.93,23.25,SILVER,true)


# The return faces the timing line approach. Recessed stair landings,
# pale concrete and a narrow continuation of the enamel screen, not a
# full-height sheet of dark cladding. The bay widths are approximations.
func _stair_return() -> void:
	_run(-10.17,-10.04,FRONT,REAR,1.89,20.38,Color("dddcd5",.795))
	_run(-10.29,-9.97,FRONT-.02,REAR+.02,20.38,21.63,FRAME)
	_run(-10.22,-10.17,FRONT+.07,FRONT+2.67,6.58,20.38,CHARCOAL)
	for i in 18:
		var y := 6.76+i*.75
		var turn := FRONT+.81+.33*posmod(i*3,5)
		_screen(_plan(-10.238,turn),_plan(-10.238,FRONT+.084),y,y+.56,
				SIGNAL if i%3 else FRAME)
	for i in 4:
		var y := 3.51+i*4.45
		_screen(_plan(-10.183,34.68),_plan(-10.183,29.20),y,y+2.05,GLASS)
		for j in 5:
			var d := 29.2+1.36*j
			_run(-10.25,-10.175,d,d+.047,y,y+2.05,SILVER)
		_run(-10.48,-10.14,29.06,34.86,y-.13,y,FRAME)
		_run(-10.53,-10.15,29.06,34.86,y+2.05,y+2.21,EAVES)
		_screen(_plan(-10.193,28.41),_plan(-10.193,26.79),y+.05,y+1.68,INK)
		for j in 5:
			var h := y+.13+.30*j
			_screen(_plan(-10.232,28.36),_plan(-10.232,26.84),h,h+.09,METAL)
	for d: float in [FRONT+.08,FRONT+2.66,REAR-.17]:
		_run(-10.36,-10.14,d,d+.098,2.28,20.38,FRAME)


func _spine() -> void:
	_stair_return()
	_run(-10.05,11.4,FRONT,REAR,1.89,21.6,CHARCOAL)
	_run(-8.68,8.24,25.1,34.89,21.6,23.19,EAVES)
	_run(-7.55,3.61,26.1,33.48,23.19,23.54,IVORY)
	# A staggered, enamelled stair screen also wraps the exposed return.
	for i in 19:
		var y := 7.01+i*.75
		var cut := 6.02+posmod(5*i,11)*.36
		_panel(5.33,cut,FRONT-.053,y,y+.47,SIGNAL if i%4 else FRAME)
		_panel(cut+.12,11.34,FRONT-.053,y,y+.47,FRAME if i%4 else SIGNAL)
		_screen(_plan(11.45,FRONT),_plan(11.45,28.14+(i%4)*1.31),y,y+.47,
				SIGNAL if i%3 else FRAME)
	_run(5.29,11.37,22.35,FRONT,6.57,6.97,IVORY)
	writer._rooms(st,_plan(11.22,22.86),_plan(5.41,22.86),3.24,6.57,5,1,ROOM)
	for i in 4:
		var s := 5.56+i*1.87
		_run(s,s+.11,22.58,22.9,3.12,6.57,SILVER)
	for i in 3:
		_flag(6.21+1.73*i,22.43,6.95,11.92,i+2)


func _wing(a: float,b: float,bays: int,first: int) -> void:
	var pitch := (b-a)/bays
	# Separate the dark rear wall, service opening, glazing and balcony.
	# The front edge of the cantilever projects 1.8 m over the apron.
	_run(a,b,25.91,REAR,1.87,12.39,Color("848889"))
	_run(a,b,22.20,25.91,7.01,7.28,EAVES)
	_run(a,b,22.56,25.91,6.34,7.01,IVORY)
	_run(a,b,21.11,25.91,9.35,GALLERY,IVORY)
	_run(a,b,21.14,21.45,GALLERY,10.32,IVORY)
	_run(a,b,21.10,21.47,10.32,10.39,SILVER)
	_tube(_at(a,21.23,10.72),_at(b,21.23,10.72),.047,SILVER)
	_run(a,b,22.08,25.91,12.22,12.39,EAVES)
	_run(a,b,22.02,22.38,11.65,12.22,FRAME)
	_run(a,b,22.02,22.25,12.39,12.74,SILVER)
	_run(a,b,22.10,REAR+.11,12.39,12.51,IVORY)
	# A ridge and two pitched planes, with solid end returns. Leave a
	# walk-through in the side of the gallery at the bridge landings.
	for j in 2:
		var d := 22.1 if j==0 else REAR+.11
		var p := _at(a,d,12.51)
		var q := _at(b,d,12.51)
		var r := _at(a,29.23,13.59)
		var t := _at(b,29.23,13.59)
		if j==0:
			_quad(p,r,t,q,IVORY)
		else:
			_quad(q,t,r,p,IVORY)
	for s: float in [a,b]:
		var sign_d := 1. if s==b else -1.
		_screen(_plan(s,24.42-sign_d*1.49),_plan(s,24.42+sign_d*1.49),7.28,9.35,EAVES)
		_screen(_plan(s,25.21-sign_d*.70),_plan(s,25.21+sign_d*.70),GALLERY,12.22,FRAME)
		var near_d := 22.1 if s==b else REAR+.11
		var far_d := REAR+.11 if s==b else 22.1
		st.set_color(EAVES)
		st.set_uv(Vector2.ZERO)
		st.set_normal(_xyz(along*sign_d,0.))
		st.add_vertex(_at(s,near_d,12.51))
		st.add_vertex(_at(s,29.23,13.59))
		st.add_vertex(_at(s,far_d,12.51))
	for k in bays:
		var left := a+k*pitch
		var right := a+(k+1)*pitch
		var id := first+k
		_garage(left,right,id)
		_balustrade(left,right,id)
		if k%3==0:
			_flash(left,minf(b,left+pitch*3.),21.96,11.66,12.67,SIGNAL,INK)
	_run(b-.26,b,22.58,25.91,1.89,6.34,IVORY)
	_run(b-.23,b,22.61,23.18,7.28,9.35,IVORY)
	_run(b-.13,b,22.25,22.46,GALLERY,11.65,SILVER)
	_tube(_at(b,21.23,10.39),_at(b,21.23,10.72),.046,SILVER)


func _garage(a: float,b: float,id: int) -> void:
	var m := (a+b)*.5
	var base := _grade(m)
	var team: Color = CREWS[posmod(id*3+(id>>1),CREWS.size())]
	_run(a,a+.39,22.58,25.91,1.89,6.34,IVORY)
	_run(a+.39,b-.015,22.84,25.91,6.19,6.34,INK)
	_panel(a+.39,b,25.87,base-.12,6.19,Color("222731"))
	_panel(a+.39,b,25.84,4.06,4.32,team)
	_flash(a+.04,b-.04,22.51,6.42,6.91,MARINE if id%3 else team,CHALK)
	_panel(a+.045,a+.343,22.55,base+.03,base+.77,FRAME)
	# Partial shutters alternate with lit, deep garages. The strip
	# lights have a downward emitting face for the district night bake.
	if id in [0,4,12,13,21,28]:
		var bottom := base-.06 if id%2==0 else base+1.27
		_panel(a+.39,b-.02,22.99,bottom,6.19,Color("6d7479"))
		for k in 10:
			var h := 5.97-k*.28
			if h>bottom: _panel(a+.39,b-.02,22.96,h,h+.042,CHARCOAL)
	else:
		_lamp(_plan(m-1.06,23.63),_plan(m+1.06,23.63),6.12,6.12,.24,.07,DOWNLIGHT)
		_run(m-.97,m+1.61,25.12,25.78,base,base+.89,FRAME)
		_run(m-1.03,m+1.67,25.09,25.85,base+.89,base+.98,SILVER)
		_panel(m-.77,m+.61,25.08,base+.47,base+.76,team)
		if id%3!=2:
			_run(a+.54,a+1.61,21.49,22.44,base,base+.92,team)
			_run(a+.51,a+1.65,21.43,22.48,base+.92,base+1.04,INK)
			for j in 3:
				_panel(a+.64,a+1.54,21.45,base+.31+j*.19,base+.365+j*.19,SILVER)
		_person(m+.04,20.81+(id%3)*.31,base,team,id)
		if id%3!=1:
			_person(m+1.06,19.83+(id%4)*.19,base,team,id+11)
	# Individual stop marks end before the continuous white double line.
	for x: float in [a+.65,b-.65]:
		_quad(_at(x,16.21,base+.02),_at(x,17.51,base+.02),
				_at(x+.10,17.51,base+.02),_at(x+.10,16.21,base+.02),CHALK)
	_quad(_at(a+.65,17.51,base+.02),_at(a+.65,17.62,base+.02),
			_at(b-.55,17.62,base+.02),_at(b-.55,17.51,base+.02),SIGNAL)


func _balustrade(a: float,b: float,id: int) -> void:
	var m := (a+b)*.5
	var pitch := (b-a)/4.
	_run(a,a+.28,22.60,23.19,7.28,9.35,IVORY)
	_panel(a+.28,b,22.93,7.28,7.51,FRAME)
	_panel(a+.28,b,22.93,7.51,9.35,Color("2f5964",.95) if id%4 else Color("305266",.95))
	_panel(a+.28,b,22.88,8.63,8.72,INK)
	for j in range(1,4):
		var s := a+pitch*j
		_run(s-.036,s+.036,22.81,22.94,7.48,9.35,INK)
	writer._rooms(st,_plan(b,24.51),_plan(a,24.51),GALLERY,12.22,4,1,ROOM)
	for j in 3:
		var s := a+j*(b-a)/3.
		_tube(_at(s,21.23,10.39),_at(s,21.23,10.72),.036,SILVER)
	_run(a,a+.136,22.25,22.46,GALLERY,11.65,SILVER)
	_tube(_at(a+.06,22.39,12.53),_at(a+.06,29.23,13.61),.047,EAVES)
	_tube(_at(a+.06,29.23,13.61),_at(a+.06,REAR,12.53),.047,EAVES)
	_lamp(_plan(m-.87,23.12),_plan(m+.87,23.12),12.16,12.16,.193,.06)
	_flag(m-.44,21.24,10.39,13.02+(id%3)*.13,id)
	if id%3!=0:
		_person(m+.37,21.73,GALLERY,CREWS[(id+4)%8],id+5,true)
		if id%4<=1:
			_person(m+1.23,21.83,GALLERY,CHALK,id+2,true)


# Original screen print. Adjacent trapezoids share their cut lines.
func _flash(a: float,b: float,d: float,lo: float,hi: float,field: Color,bar: Color) -> void:
	var bands := [0.,.19,.224,.27,.327,.356,.412,1.]
	var paints := [field,bar,field,bar,field,CHALK,field]
	for j in paints.size():
		var p := lerpf(a,b,bands[j])
		var q := lerpf(a,b,bands[j+1])
		var x := p if j==0 else p+(hi-lo)*.85
		var z := q if j==paints.size()-1 else q+(hi-lo)*.85
		_quad(_at(p,d,lo),_at(x,d,hi),_at(z,d,hi),_at(q,d,lo),paints[j])


func _flag(s: float,d: float,lo: float,hi: float,id: int) -> void:
	_tube(_at(s,d,lo),_at(s,d,hi+.13),.050,SILVER)
	var paint: Color = [Color("c6352c"),CHALK,Color("217161"),Color("2d508e"),
			SIGNAL,Color("d63242"),CHALK,Color("207492")][id%8]
	var trim := CHALK if paint!=CHALK else MARINE
	var last := _at(s,d,hi)
	for k in 4:
		var t := (k+1)*.25
		var point := _at(s+1.37*t,d-.81*t+.18*sin(t*8.21+id*.48),hi-.16*t-.12*t*t)
		var h := Vector3.DOWN*.92
		_quad(last+h,last+h*.67,point+h*.67,point+h,paint)
		_quad(last+h*.67,last+h*.43,point+h*.43,point+h*.67,trim)
		_quad(last+h*.43,last,point,point+h*.43,paint)
		last=point


# The stepped end elevation remains visible on the return journey.
func _end_wall() -> void:
	var s := END+.055
	for j in 3:
		var a := 26.31+j*3.21
		_screen(_plan(s,a),_plan(s,a+2.85),4.47,6.21,Color("293c44",.95))
		writer._rooms(st,_plan(s,a+2.85),_plan(s,a),7.36,9.16,2,1,ROOM)
		_screen(_plan(s,a),_plan(s,a+2.85),10.12,11.79,Color("2d464f",.95))
		_screen(_plan(s+.04,a+1.39),_plan(s+.04,a+1.46),4.47,11.79,FRAME)
	for h: float in [6.83,9.41,12.18]:
		_beam(_plan(s,25.96),_plan(s,REAR),h,h,.24,.22,IVORY)
	_run(END-.32,END,21.19,22.63,GALLERY,10.34,EAVES)
	_tube(_at(END,21.23,10.72),_at(END,22.40,10.72),.052,SILVER)


# Small standing groups, with individually turned shoulders, two leg
# stances, bent elbows and a separate cap. On the balcony the forearms
# reach out towards the rail.
func _person(s: float,d: float,y: float,shirt: Color,id: int,balcony := false) -> void:
	var angle := sin(id*2.97)*.68
	var side := _xyz(along.rotated(-angle),0.)
	var front := _xyz(-away.rotated(-angle),0.)
	var up := Vector3.UP*(.94+.022*(id%6))
	var p := _at(s,d,y)
	var lean := front*(.10 if balcony else .042)
	var trousers := INK if id%3 else CHARCOAL
	var skin: Color = [Color("b88361"),Color("deb08e"),Color("cd956b"),Color("b47556")][id%4]
	var trim := CHALK if shirt!=CHALK else INK
	var shoulder := p+up*1.43+lean
	for hand: float in [-1.,1.]:
		var foot := p+side*hand*(.152+.02*(id%3))+front*hand*(.02+.035*(id%4))
		_tube(foot,p+up*.92+side*hand*.105,.123,trousers)
		var elbow := shoulder+side*hand*.273-up*.305
		var wrist := elbow+front*.13-up*.245
		if balcony or id%4==0:
			wrist=elbow+front*.316-up*.084
		elif hand>0. and id%3==1:
			elbow+=front*.18
			wrist=shoulder+side*.165+up*.13+front*.105
		_tube(shoulder+side*hand*.18,elbow,.108,shirt)
		_tube(elbow,wrist,.082,shirt if id%2 else skin)
	var head := shoulder+up*.08+front*.025
	var hat := shirt if id%3 else INK
	_figure_band(p+up*.82,shoulder,side,front,.18,.241,.135,shirt)
	_figure_band(shoulder,head,side,front,.241,.102,.13,trim)
	_figure_band(head,head+up*.189,side,front,.102,.121,.13,skin)
	_figure_band(head+up*.189,head+up*.276,side,front,.121,.082,.13,hat)
	var crown := head+up*.276
	for sign_s: float in [-1.,1.]:
		var tip := side*.082*sign_s
		var peak := crown+front*(.13*.89*sign_s)
		_quad(crown+tip,peak+tip*.57,peak-tip*.57,crown-tip,hat)
	if id%3:
		var brow := head+up*.195+front*.081
		_quad(brow+side*.092,brow+side*.092+front*.116,brow-side*.092+front*.116,brow-side*.092,hat)


func _figure_band(a: Vector3,b: Vector3,side: Vector3,front: Vector3,
		r0: float,r1: float,depth: float,paint: Color) -> void:
	var ring := [Vector2(1.,0.),Vector2(.57,-.89),Vector2(-.57,-.89),Vector2(-1.,0.),
			Vector2(-.57,.89),Vector2(.57,.89)]
	for i in 6:
		var u: Vector2 = ring[i]
		var v: Vector2 = ring[(i+1)%6]
		var p := front*(u.y*depth)
		var q := front*(v.y*depth)
		_quad(a+p+side*(r0*u.x),b+p+side*(r1*u.x),b+q+side*(r1*v.x),a+q+side*(r0*v.x),paint)


func _timing(s: float) -> void:
	var base := _grade(s)
	var id := int(s)%8
	var team: Color = CREWS[id]
	# A gap between the island and the double line remains clear of
	# equipment. The permanent fence, ad prints and rail are independent.
	_run(s-1.67,s+1.67,7.51,7.96,base-.03,base+1.13,INK)
	_run(s-1.74,s+1.74,7.45,8.16,base+1.13,base+1.22,SILVER)
	_panel(s-1.61,s+1.61,7.47,base+.42,base+1.05,team)
	for j in 3:
		var x := s-.98+j*.98
		_run(x-.403,x+.403,7.64,7.88,base+1.22,base+1.73,CHARCOAL)
		_panel(x-.36,x+.36,7.61,base+1.30,base+1.61,FRAME)
		_panel(x-.31,x-.23,7.58,base+1.33,base+1.375,BLUE)
	for sign_s: float in [-1.,1.]:
		var x := s+sign_s*1.55
		_tube(_at(x,7.61,base+1.15),_at(x,7.61,base+2.34),.044,SILVER)
		_tube(_at(x,7.61,base+1.91),_at(x,8.22,base+2.34),.032,SILVER)
		_person(s+sign_s*.83,8.66,base,team,id+(3 if sign_s>0 else 0))
	_run(s-1.73,s+1.73,7.42,8.55,base+2.34,base+2.435,team)
	_run(s-1.73,s+1.73,7.4,7.53,base+2.26,base+2.34,CHALK)


func _floods(s: float) -> void:
	var y := _grade(s)
	var p := _plan(s,8.13)
	var h := y+11.36
	_column(p,.25,y-.03,y+.77,FRAME,true)
	_column(p,.145,y+.77,h,SILVER)
	for lo: float in [.81,6.37,10.73]:
		_column(p,.164,y+lo,y+lo+.12,FRAME,true)
	_run(s-1.41,s+1.41,7.98,8.28,h-.11,h+.14,FRAME)
	for j in 4:
		var x := s-1.011+j*.674
		_run(x-.286,x+.286,7.73,8.23,h+.14,h+.67,CHARCOAL)
		_run(x-.31,x+.31,7.53,8.26,h+.67,h+.754,METAL)
		_quad(_at(x-.24,7.73,h+.18),_at(x-.24,7.56,h+.62),
				_at(x+.24,7.56,h+.62),_at(x+.24,7.73,h+.18),LIGHT)
	# Fluorescent jackets mark the two access points beyond the garages.
	if s<0. or s>190.:
		var marshals := preload("res://tools/guia/pit_staff.gd")
		marshals.new(st,_at(s+1.36,8.29,y),_xyz(along,0.),true)
		marshals.new(st,_at(s+2.33,8.48,y),_xyz(along,0.),false)
