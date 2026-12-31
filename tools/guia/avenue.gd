extends "res://tools/guia/street_mesh.gd"
## Hotel frontages and crossings on the run from Mandarin to the hill.

# These five finishes share the district material. Use local geometry
# for the entrance depth, not a second, opaque facade at the street line.
const INDOOR := Color("342623",.672)
const TRAVERTINE := Color("cfbda7",.692)
const CHAMPAGNE := Color("cca16c",.652)
const NICKEL := Color("ada89a",.652)
const BASALT := Color("302d2d",.632)


func _reveal(a: Vector2,b: Vector2,y: float,h: float,paint: Color) -> void:
	_quad(_xyz(a,y),_xyz(b,y),_xyz(b,h),_xyz(a,h),paint)


func _pillar(p: Vector2,y: float,h: float,r: float,paint: Color,steps: int = 10) -> void:
	for i in steps:
		var a := p+Vector2.from_angle(i*TAU/steps)*r
		var b := p+Vector2.from_angle((i+1)*TAU/steps)*r
		_reveal(a,b,y,h,paint)


# A local saloon under the porte-cochere. Build a curved roof, recessed
# wheels and a two-tone body in this batch. It has no race collider.
func _dropoff_car(c: Vector2,u: Vector2,y: float) -> void:
	var n := Vector2(u.y,-u.x)
	var body := Color("151e29",.652)
	var rubber := Color("121319")
	var glass := Color("172633",.95)
	var roof := Color("e0d4b9",.652)
	# longitudinal station, half breadth, sill, belt line, roof line,
	# roof half breadth. Windscreen and rear screen rake separately.
	var sections := [
		[-2.34,.74,.28,.76,.83,.68],[-2.15,.88,.22,.87,.94,.78],
		[-1.79,.91,.2,.89,.99,.81],[-1.43,.91,.19,.94,1.02,.83],
		[-.79,.91,.19,.95,1.43,.67],[-.49,.91,.19,.95,1.5,.64],
		[.29,.91,.19,.94,1.5,.63],[.65,.91,.19,.92,1.41,.66],
		[1.31,.91,.2,.89,.98,.83],[1.82,.9,.22,.84,.91,.79],
		[2.16,.85,.23,.74,.8,.73],[2.36,.67,.29,.61,.71,.61]]
	var last := PackedVector3Array()
	for i in sections.size():
		var s: Array = sections[i]
		var p: Vector2 = c+u*float(s[0])
		var b: float = s[1]
		var t: float = s[5]
		var ring := PackedVector3Array([
			_xyz(p-n*(b-.04),y+s[2]),_xyz(p+n*(b-.04),y+s[2]),
			_xyz(p+n*b,y+s[3]),_xyz(p+n*t,y+s[4]),_xyz(p,y+s[4]+.04),
			_xyz(p-n*t,y+s[4]),_xyz(p-n*b,y+s[3])])
		if i==0 or i==sections.size()-1:
			_quad(ring[0],ring[1],ring[2],ring[6],body)
			_quad(ring[6],ring[2],ring[3],ring[5],body)
		if i>0:
			for k in ring.size():
				var l := (k+1)%ring.size()
				var tint := body
				if k in [2,5] and i>=4 and i<=8:
					tint=glass
				if k in [3,4] and i>=4 and i<=8:
					tint=glass if i in [4,8] else roof
				_quad(last[k],ring[k],ring[l],last[l],tint)
		last=ring
	for side: float in [-1.,1.]:
		var at := c+n*(.914*side)
		_beam(at-u*1.38,at+u*1.31,y+.94,y+.9,.026,.032,NICKEL)
		writer._tube(st,_xyz(at-u*.11,y+.92),_xyz(at-u*.14-n*.26*side,y+1.48),.045,DARK)
		for x: float in [-.96,.15]:
			_beam(at+u*x,at+u*(x+.19),y+.81,y+.81,.045,.04,NICKEL)
		for x: float in [-1.49,1.48]:
			var hub := _xyz(at+u*x,y+.336)
			var axis := _xyz(n*.043*side,0.)
			for j in 10:
				var a := Vector2.from_angle(TAU*j/10.)*.34
				var b := Vector2.from_angle(TAU*(j+1)/10.)*.34
				var p := _xyz(u*a.x,a.y)
				var q := _xyz(u*b.x,b.y)
				_quad(hub+p,hub+q,hub+q+axis,hub+p+axis,rubber)
				_quad(hub+p+axis,hub+q+axis,hub+q*.63+axis,hub+p*.63+axis,rubber)
				_quad(hub+p*.63+axis,hub+q*.63+axis,hub+q*.13+axis,hub+p*.13+axis,NICKEL if j%2 else METAL)
		var tail := c-u*2.36+n*.54*side
		_beam(tail-n*.16,tail+n*.16,y+.56,y+.56,.08,.16,Color("a62a1a",.818))
		var head := c+u*2.36+n*.48*side
		_beam(head-n*.17,head+n*.17,y+.51,y+.51,.08,.12,Color("e5e5d9"))
		var mirror := at+u*.81
		_beam(mirror,mirror+n*.19*side,y+1.01,y+1.01,.16,.109,body)
	for side: float in [-1.,1.]:
		var p := c+u*2.37*side
		_beam(p-n*.22,p+n*.22,y+.39,y+.39,.052,.12,Color("b8af94"))
	_contact_patch(c,u,n,y+.012,Color("56504c") if y>2.54 else Color("423f42"))


# A low baked contact patch uses the same asphalt colour at its edge.
# The outer bands taper instead of drawing a rectangular black card.
func _contact_patch(c: Vector2,u: Vector2,n: Vector2,y: float,ground: Color) -> void:
	var points := [Vector2(-2.58,-.67),Vector2(-2.19,-1.14),Vector2(2.1,-1.14),
		Vector2(2.51,-.66),Vector2(2.5,.62),Vector2(2.04,1.12),Vector2(-2.15,1.13),Vector2(-2.54,.68)]
	for i in points.size():
		var p: Vector2 = u*points[i].x+n*points[i].y
		var q: Vector2 = u*points[(i+1)%points.size()].x+n*points[(i+1)%points.size()].y
		var a := c+p*.76
		var b := c+q*.76
		st.set_color(ground.darkened(.78))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2.ZERO)
		for pt: Vector2 in [c,a,b]:
			st.add_vertex(_xyz(pt,y))
		for k in 3:
			var f := .76+.14*k
			var edge := ground.darkened(.67-.206*k)
			_quad(_xyz(c+p*f,y),_xyz(c+q*f,y),_xyz(c+q*(f+.14),y),_xyz(c+p*(f+.14),y),edge)


# The vehicle lane runs through the podium below the lantern. There is
# no facade across it. Four door groups at the rear look into a lobby
# with a lit inner wall a further 6.8 m behind the door runners.
func _star_lobby(origin: Vector2,u: Vector2,n: Vector2) -> void:
	var gate := origin-n*13.47
	var back := origin-n*20.21
	var copper := Color("946638",.652)
	var coffer := Color("b29b81",.692)
	var trim := Color("ffbd67",.818)
	var wall := Color("211e1d",.632)
	var roof := origin-n*10.14
	_beam(roof-u*29.87,roof+u*29.87,8.99,8.99,20.66,.41,coffer)
	# Back wall and end returns, visible through the standing glass.
	_rib(back-u*29.33,back+u*29.33,2.42,9.06,.14,INDOOR)
	for j in 23:
		var a := back+u*((j-11.)*2.45)
		_rib(a-u*.115,a+u*.115,2.53,8.94,.26,copper)
		_rib(a-u*.022,a+u*.022,4.38,8.86,.31,trim)
	for side: float in [-1.,1.]:
		var core := gate+u*side*19.14
		_beam(core-n*6.86,core,2.29,2.29,.48,6.81,wall)
		# Stacked black stone piers turn out onto the street. Leave
		# the cross-lane between their rear faces and the sliding doors.
		var pier := origin+u*(side*24.07)-n*2.58
		_beam(pier-u*5.31,pier+u*5.31,2.32,2.32,4.87,6.72,wall)
		for h: float in [2.57,3.19,8.77]:
			_beam(pier-u*5.32,pier+u*5.32,h,h,4.96,.084,NICKEL)
		for i in 5:
			var panel := pier+n*2.459+u*(i-2.)*1.89
			_rib(panel-u*.921,panel+u*.921,3.27,8.68,.047,Color("453c32",.652))
			_rib(panel-u*.91,panel+u*.91,3.22,3.29,.065,Color("936b40",.818))
		var outer := pier+u*(side*5.18)
		_beam(outer-n*2.39,outer+n*2.47,2.55,2.55,.38,6.38,CHAMPAGNE)
		# Mirror-polished round columns flank the open drop-off.
		var post := origin+u*(17.6*side)-n*2.72
		_pillar(post,2.43,9.01,.68,NICKEL,14)
		for h: float in [2.56,8.71]:
			_pillar(post,h,h+.2,.74,copper)
			_pillar(post,h+.2,h+.25,.746,trim)
		var display := gate+u*13.73*side
		_rib(display-u*5.21,display+u*5.21,2.53,8.93,.12,INDOOR)
		for j in 6:
			var p := display+u*(j-2.5)*1.74
			_rib(p-u*.053,p+u*.053,2.53,8.92,.21,NICKEL)
			_rib(p-u*.72,p+u*.72,5.62,5.72,.19,copper)
		var kiosk := display+n*.69
		_beam(kiosk-u*1.54,kiosk+u*1.54,2.53,2.53,.83,1.29,BASALT)
		_beam(kiosk-u*1.64,kiosk+u*1.64,3.79,3.79,.92,.13,CHAMPAGNE)
		for j in 8:
			var pole := origin-n*10.58+u*side*(4.03+j*1.91)
			_pillar(pole,2.39,3.4,.091,NICKEL,6)
			_pillar(pole,3.26,3.36,.107,trim,6)
	# Recessed brass and amber vertical lights behind the doors.
	for i in 16:
		var p := back+u*(i-7.5)*1.16+n*2.85
		_pillar(p,2.52,8.97,.213,CHAMPAGNE,8)
		for j in 5:
			var v := 4.31+j*.9
			_pillar(p,v,v+.36,.221,trim if (i+j)%4 else LIGHT,8)
		var edge := p+n*1.37
		_rib(edge-u*.031,edge+u*.031,5.82,8.94,.13,copper)
	_rib(gate-u*8.63,gate+u*8.63,5.85,6.27,.64,CHAMPAGNE)
	_rib(gate-u*8.63,gate+u*8.63,5.83,5.91,.69,trim)
	for i in 4:
		var p := gate+u*((i-1.5)*4.25)
		# Glass door leaves sit to either side of a clear path,
		# revealing the inner light columns at an oblique angle.
		for side: float in [-1.,1.]:
			var jamb := p+u*side*1.61
			_rib(jamb-u*.47,jamb+u*.47,2.58,5.87,.14,INDOOR)
			for x: float in [-.48,.48]:
				var a := jamb+u*x
				_rib(a-u*.033,a+u*.033,2.59,5.86,.23,NICKEL)
			var grip := jamb-u*side*.31+n*.31
			writer._tube(st,_xyz(grip,3.35),_xyz(grip,4.48),.04,CHAMPAGNE)
		for k in 3:
			var stud := p+u*(k-1)*1.37
			_rib(stud-u*.06,stud+u*.06,6.19,8.96,.28,CHAMPAGNE)
			_rib(stud-u*.02,stud+u*.02,6.39,8.84,.324,trim)
	# Reflective soffit and concentric, recessed oculus above the taxi
	# lane. Cap every segment from below to avoid a black hole overhead.
	var centre := origin-n*5.24
	for i in 32:
		var a := Vector2.from_angle(i*TAU/32.)
		var b := Vector2.from_angle((i+1)*TAU/32.)
		var p := centre+u*a.x*7.9+n*a.y*3.67
		var q := centre+u*b.x*7.9+n*b.y*3.67
		var inner := centre.lerp(p,.84)
		var outer := centre.lerp(q,.84)
		_quad(_xyz(p,8.67),_xyz(q,8.67),_xyz(outer,8.73),_xyz(inner,8.73),CHAMPAGNE)
		_reveal(p,q,8.69,9.02,copper)
		_reveal(inner,outer,8.73,8.88,Color("a46e9f",.818))
		_beam(p,q,8.64,8.64,.119,.073,Color("c484aa",.818))
		st.set_normal(Vector3.DOWN)
		st.set_color(Color("9c8393",.692))
		for point: Vector2 in [centre,inner,outer]:
			st.add_vertex(_xyz(point,8.88))
	# Rows of inset downlights. No light objects or transparent surfaces.
	for i in 17:
		var p := origin+u*(i-8.)*3.39
		_beam(p-n*.2,p-n*20.18,8.958,8.958,.038,.04,NICKEL)
		for j in 6:
			var centre_light := p-n*(1.26+j*3.26)
			_lamp(centre_light-u*.14,centre_light+u*.14,8.922,8.922,.29,.073,DOWNLIGHT)
	# A low, continuous floor joins the street surface and the lobby.
	var stone := origin-n*2.27
	_beam(stone-u*29.51,stone+u*29.51,1.73,1.73,5.17,.84,TRAVERTINE)
	_beam(gate-u*29.51,gate+u*29.51,1.72,1.72,14.05,.82,TRAVERTINE)
	var lane := origin-n*7.59
	_beam(lane-u*31.7,lane+u*34.92,1.72,1.72,6.08,.846,Color("56504c"))
	for side: float in [-1.,1.]:
		var curb := lane+n*3.11*side
		_beam(curb-u*29.49,curb+u*29.49,2.42,2.42,.22,.183,TRAVERTINE)
		var edge := gate+u*side*13.7
		_beam(edge-u*5.41,edge+u*5.41,2.35,2.35,5.47,.29,TRAVERTINE)
		for x: float in [2.39,2.63]:
			_beam(edge-u*5.33+n*x,edge+u*5.33+n*x,2.63,2.63,.1,.026,copper)
	for i in 19:
		var p := lane+u*((i-9.)*3.14)
		_beam(p-u*.66,p+u*.66,2.565,2.565,.124,.014,Color("c3b287"))
	for j in 3:
		var runner := gate+n*(.45+j*.36)
		_beam(runner-u*8.46,runner+u*8.46,2.51,2.51,.36,.24-j*.071,TRAVERTINE)
	_dropoff_car(lane-u*8.95-n*1.18,u,2.57)


# At StarWorld's west corner Rua Cidade de Sintra bends away from the
# circuit (ways 753347549/206824223). It borders Jardim das Artes,
# not another hotel. The full-width red crossing is the 2025 works.
func _artes(origin: Vector2,u: Vector2,n: Vector2) -> void:
	var paving := Color("bba693",.692)
	var red := Color("ac5842",.692)
	var asphalt := Color("484647")
	var bend := [Vector2(-36.1,-2.1),Vector2(-40.5,-.9),Vector2(-46.1,3.1),
		Vector2(-62.2,17.7),Vector2(-70.7,24.5),Vector2(-82.9,30.4),Vector2(-96.4,32.5)]
	for j in bend.size()-1:
		var a: Vector2 = origin+u*bend[j].x-n*bend[j].y
		var b: Vector2 = origin+u*bend[j+1].x-n*bend[j+1].y
		var along := a.direction_to(b)
		var out := Vector2(-along.y,along.x)
		_beam(a-along*.85,b+along*.85,1.81,1.81,9.54,.723+j*.002,asphalt)
		_beam(a+out*5.93-along*.55,b+out*5.93+along*.55,1.81,1.81,2.79,.86,paving)
		_beam(a-out*4.87-along*.35,b-out*4.87+along*.35,1.87,1.87,.32,.82,TRAVERTINE)
		_beam(a+out*4.72,b+out*4.72,1.87,1.87,.28,.82,TRAVERTINE)
		var runs := maxi(1,roundi(a.distance_to(b)/5.3))
		for k in runs:
			var p := a.lerp(b,(k+.5)/runs)
			_beam(p-along*1.09,p+along*1.09,2.53,2.53,.114,.03,Color("ddd5bd"))
	# Red brick platform with the curved light-stone inlay shown on
	# DSOP 4/356. Stop at the race fence, without altering the course.
	var start := origin-u*60.4+n*14.07
	var end := origin-u*61.1-n*9.37
	_beam(start,end,1.84,1.84,12.03,.897,red)
	for side: float in [-1.,1.]:
		var last := start+u*side*4.13
		for k in 17:
			var t := (k+1.)/17.
			var p := start.lerp(end,t)+u*side*(4.13+cos(t*TAU)*.9)
			_beam(last,p,2.724,2.724,.57,.029,TRAVERTINE)
			last=p
		# The platform rail is cut back on both sides at the cross path.
		for bounds: Vector2 in [Vector2(.03,.427),Vector2(.66,.95)]:
			var a := start.lerp(end,bounds.x)+u*side*5.96
			var b := start.lerp(end,bounds.y)+u*side*5.96
			for k in 5:
				var p := a.lerp(b,k*.25)
				_pillar(p,2.68,3.85,.071,METAL,6)
			for k in 4:
				var y := 2.98+.27*k
				_beam(a,b,y,y,.079,.066,NICKEL)
	# The east end has a tapered planting bed, low stone curb and
	# a path parallel to the long side of the park (way 421505302).
	var path := origin-u*71.3+n
	_beam(path+u*21.61+n*1.43,path-u*33.7-n*2.25,1.84,1.84,3.68,.893,paving)
	for j in 3:
		var extent := [Vector2(-52.4,4.19),Vector2(-73.1,4.68),Vector2(-85.94,5.93)][j] as Vector2
		var p := origin+u*extent.x+n*(4.83 if j else 8.41)
		var a := p-u*extent.y
		var b := p+u*extent.y
		_beam(a,b,1.86,1.86,2.36,1.16,TRAVERTINE)
		_border_plants(p,u,n,3.02,extent.y-.18,j+21)
		for i in 5:
			var q := a.lerp(b,.1+i*.2)
			_hedge(q,u,3.04,extent.y*.222,.64,i+j*3)
		for edge: Vector2 in [a,b]:
			_pillar(edge+n*.99,2.59,3.84,.102,METAL,8)
		for i in 4:
			var y := 3.12+.223*i
			_beam(a+n,b+n,y,y,.084,.077,NICKEL)
	# Boundary marker lamps and short stone seats along the park footway.
	for k in 4:
		var p := origin-u*(69.42+k*8.73)-n*(2.32+k*.59)
		_pillar(p,2.32,6.29,.084,METAL,8)
		_pillar(p,6.23,6.81,.23,LIGHT,8)
		_beam(p-u*.31,p+u*.31,6.8,6.8,.61,.11,METAL)
		var seat := p+u*2.81
		_beam(seat-u*1.21,seat+u*1.21,2.99,2.99,.75,.16,TRAVERTINE)
		for side: float in [-1.,1.]:
			var q := seat+u*side*.94
			_beam(q-n*.33,q+n*.33,2.17,2.17,.28,.84,Color("816953",.632))


# Staggered strap leaves over a recessed bed. A continuous stone edge
# and dark centre read as a planter between bright sections of pavement.
func _border_plants(c: Vector2,u: Vector2,n: Vector2,lo: float,length: float,seed_id: int) -> void:
	var soil := Color("453722")
	_beam(c-u*length,c+u*length,lo-.081,lo-.081,1.48,.14,soil)
	var count := ceili(length*2.2)
	var gen := RandomNumberGenerator.new()
	gen.seed=42867+seed_id
	for i in count:
		var p := c+u*lerpf(-length+.24,length-.24,(i+.5)/count)+n*gen.randf_range(-.28,.28)
		var h := gen.randf_range(.47,1.05)
		for j in 7:
			var angle := Vector2.from_angle(j*2.399+i)
			var v := (u*angle.x+n*angle.y)
			var w := Vector2(v.y,-v.x)
			var tip := p+v*(.29+.059*j)
			var leaf := Color("526c2b").lerp(Color("92a34e"),gen.randf_range(0.,.68))
			var apex := lo+h*(1.-j*.084)
			var joint := p.lerp(tip,.54)
			var a := _xyz(joint-w*.095,apex-.19)
			var b := _xyz(joint+w*.095,apex-.19)
			var end := _xyz(tip,apex)
			var start := _xyz(p,lo)
			_quad(start,a,end,b,leaf)


func _star_lane(origin: Vector2,u: Vector2,n: Vector2) -> void:
	_artes(origin,u,n)
	# West return, from the first ten metres of lantern to the edge
	# of the bronze volume. Continue the stone gallery below both.
	var west := origin-u*29.86
	var back := west-n*97.41
	var tee := west-n*10.6
	var corner := west-n*37.87
	var glass := Color("86aaa6",.712)
	var smoke := Color("786552",.652)
	_rib(corner,tee,12.13,26.25,.26,glass)
	_rib(corner,tee,9.27,12.13,.27,NICKEL)
	_rib(corner,west,26.23,26.53,.41,NICKEL)
	for i in 18:
		var p := corner.lerp(tee,i/18.)
		_rib(p,p+n*.084,12.11,26.36,.33,NICKEL)
	for k in 7:
		var y := 12.27+k*2.11
		_rib(corner,tee,y,y+.046,.29,NICKEL)
	_rib(back,corner,9.28,26.41,.24,smoke)
	for row in 5:
		var y := 9.28+row*3.29
		_rib(back,corner,y,y+.17,.47,NICKEL)
		_rib(back,corner,y+.18,y+.32,.42,Color("aa7745",.818))
	for i in 21:
		var p := back.lerp(corner,i/21.)
		_rib(p,p+n*.102,9.49,26.39,.46,CHAMPAGNE)
	_rib(back,west-n*14.11,2.34,9.31,.27,INDOOR)
	_rib(back,west,8.84,9.31,2.04,TRAVERTINE)
	_rib(back,west,9.27,9.39,2.11,CHAMPAGNE)
	for i in 20:
		var p := back.lerp(west-n*14.11,i/20.)
		_rib(p,p+n*.13,2.55,8.92,.48,NICKEL)
		_rib(p,p+n*4.15,6.35,6.55,.46,CHAMPAGNE)
		var light := p-u*1.43+n*2.07
		_lamp(light-n*.79,light+n*.79,8.77,8.77,.23,.089)
		if i%2==0:
			_pillar(p-u*1.43,2.39,8.92,.36,NICKEL,8)
	# End piers of the two overhanging bronze volumes. Broad bands of
	# light stop before the recessed transfer floor, not at the corner.
	for k in 2:
		var low := 26.42 if k==0 else 56.62
		var high := 53.38 if k==0 else 90.59
		var x := 26.05 if k==0 else 28.26
		var a := origin-u*x-n*(96.46 if k==0 else 94.92)
		var b := origin-u*x-n*(40.46 if k==0 else 37.8)
		for row in 6:
			var y := lerpf(low,high,row/6.)
			var z := lerpf(low,high,(row+1)/6.)
			_rib(a,b,y,y+.26,.39,smoke)
			_rib(a,b,y+.24,y+.4,.46,Color("b67540",.818))
			_rib(a,b,z-.26,z-.17,.28,CHAMPAGNE)
		for i in 18:
			var p := a.lerp(b,i/18.)
			_rib(p,p+n*.073,low,high,.13,CHAMPAGNE)
	# Pavement and the passing lane on the unglazed side of the hotel.
	var walk := west-u*2.22
	_beam(walk,walk-n*98.13,1.83,1.83,5.13,.71,TRAVERTINE)
	_beam(walk-u*2.5,walk-u*2.5-n*98.13,1.82,1.82,.19,.79,NICKEL)
	var drive := west-u*9.03
	_beam(drive+n*6.9,drive-n*98.14,1.78,1.78,8.65,.73,Color("4f4a44"))
	_beam(drive-u*5.83-n*9.03,drive-u*5.83-n*98.18,1.85,1.85,3.16,.79,TRAVERTINE)
	for i in 14:
		var p := drive-n*(i*6.51+4.34)
		_beam(p,p-n*2.74,2.49,2.49,.11,.031,Color("c4b89a"))
	# Drop-off bay beyond the side crossing. The parked car is separated
	# from the circuit and does not occupy a traffic lane in the race.
	_dropoff_car(origin+u*37.87-n*31.32,-n,2.517)
	for i in 9:
		var p := origin+u*34.27-n*(27.2+i*2.68)
		_pillar(p,2.46,3.48,.13,NICKEL,8)
		_pillar(p,3.33,3.42,.142,CHAMPAGNE,8)
	for side: float in [-1.,1.]:
		var island := origin+u*(side*16.59)+n*12.53
		_border_plants(island,u,n,2.938,12.5,roundi(2.+side))
		for i in 69:
			var p := island+u*(i-34.)*.358-n*1.045
			_reveal(p,p+u*.047,2.54,3.65,Color("313436"))
		for k in 5:
			var p := island+u*(k-2.)*5.9+n*.91
			_beam(p-u*.17,p+u*.17,2.66,2.66,.128,.14,LIGHT)
		# Pale inlaid strips and corner drainage, clear of the asphalt.
		for i in 4:
			var p := island+n*(1.31+i*.248)
			_beam(p-u*12.67,p+u*12.67,2.449,2.449,.069,.052,BASALT)


# New Orient Landmark. The bands are supported by a colonnade. Recess
# the actual glass shopfronts by five metres so the return arches and
# lit casework remain visible from a low, fast approach.
func _landmark_lobby(c: Vector2) -> void:
	var x := Vector2.RIGHT
	var n := Vector2.DOWN
	var ceiling := c-n*1.24
	var glass := Color("292721",.672)
	var granite := Color("5d5549",.632)
	var col := Color("ebe3d9",.632)
	_beam(ceiling-x*51.26,ceiling+x*51.26,6.82,6.82,10.53,.43,TRAVERTINE)
	for i in 22:
		var edge := c+x*(51.2-i*102.4/22.)
		var p := edge-x*(51.2/22.)-n*5.31
		_rib(p+x*2.33,p-x*2.33,2.47,6.85,.19,glass)
		_rib(p+x*2.33,p+x*2.21,2.47,6.85,.42,NICKEL)
		_rib(p+x*2.33,p-x*2.33,2.53,2.87,.47,granite)
		if i in [9,10,11,12]:
			continue
		var jamb := p+n*2.21
		_rib(jamb+x*2.34,jamb-x*2.34,5.53,6.77,.27,granite if i%3 else NICKEL)
		_rib(jamb+x*2.33,jamb-x*2.33,5.51,5.61,.34,CHAMPAGNE)
		_rib(jamb+x*2.28,jamb+x*1.97,2.52,5.57,.34,col)
		_rib(jamb+x*1.91,jamb+x*.52,2.6,5.58,.18,glass)
		_rib(jamb+x*.63,jamb+x*.53,2.6,5.58,.27,CHAMPAGNE)
		_rib(jamb-x*1.61,jamb-x*1.69,2.59,5.55,.31,NICKEL)
		var display := jamb-x*1.07-n*1.25
		_beam(display-x*.86,display+x*.86,2.53,2.53,.82,.81,BASALT)
		_beam(display-x*.91,display+x*.91,3.32,3.32,.89,.074,CHAMPAGNE)
		_beam(display-x*.82,display+x*.82,4.71,4.71,.146,.1,LIGHT if i%3 else WARM)
		var light := jamb+n*3.53
		_lamp(light-x*.47,light+x*.47,6.74,6.74,.211,.094)
	for side: float in [-1.,1.]:
		var post := c+x*side*9.32+n*2.56
		_pillar(post,2.42,6.98,.63,col,12)
		_pillar(post,2.46,2.94,.71,granite,12)
		_pillar(post,6.58,6.78,.77,NICKEL,12)
		var trough := c+x*side*5.76-n*.26
		_beam(trough-x*2.28,trough+x*2.28,2.51,2.51,1.31,.84,col)
		_border_plants(trough,x,n,3.31,2.18,roundi(side+7.))
		for i in 4:
			var p := c+x*side*(.68+i*2.03)-n*2.33
			_rib(p+x*.95,p-x*.95,2.57,5.87,.14,glass)
			_rib(p+x*.048,p-x*.048,2.57,5.87,.25,CHAMPAGNE)
			_rib(p+x*.95,p-x*.95,5.74,5.87,.36,WARM)
		var edge := c+x*side*7.56+n*3.16
		_pillar(edge,2.47,6.9,.47,CHAMPAGNE,12)
		_pillar(edge,2.5,2.83,.52,granite,12)
		_pillar(edge,6.41,6.57,.58,LIGHT,12)
	# Black and white calçada on the fountain island, flanked by the
	# two slanted metal plinths seen in the hotel's approach photographs.
	var dark := Color("554f47")
	for j in 16:
		for i in 13:
			var q := c+n*(5.36+j*.58)+x*((i-6.)*1.48+.42*(j%2))
			var a := q-x*.43
			var b := q+n*.254
			var e := q+x*.43
			var f := q-n*.254
			_quad(_xyz(a,2.545),_xyz(b,2.545),_xyz(e,2.545),_xyz(f,2.545),dark)
	for side: float in [-1.,1.]:
		var p := c+x*side*8.17+n*11.37
		_beam(p-x*.96,p+x*.96,2.537,2.537,1.14,.13,BASALT)
		var a := _xyz(p-x*.78,2.45)
		var b := _xyz(p+x*.78,2.45)
		var rise := Vector3(-side*.89,2.77,0.)
		var out := Vector3.BACK*.58
		_quad(a-out,b-out,b+rise-out,a+rise-out,CHAMPAGNE)
		_quad(a,b,b+rise,a+rise,Color("a32015"))
		_quad(a,a+rise,a+rise-out,a-out,CHAMPAGNE)
		_quad(b,b+rise,b+rise-out,b-out,CHAMPAGNE)
		_quad(a+rise,b+rise,b+rise-out,a+rise-out,CHAMPAGNE)
		var mid := a.lerp(b,.5)+rise*.65
		_medallion(Vector2(mid.x,mid.z+.033),n,mid.y,.39,CHAMPAGNE)
		for at: float in [.33,.395,.94]:
			writer._tube(st,a+rise*at+out*.04,b+rise*at+out*.04,.045,NICKEL)
		for rail: Vector3 in [a,b]:
			writer._tube(st,rail+out*.03,rail+out*.03+rise,.051,NICKEL)
		var lane := c+x*side*11.73+n*5.81
		for k in 3:
			var mark := lane+n*k*3.16
			_beam(mark-n*.91,mark+n*.91,2.51,2.51,.146,.026,BASALT)
	# The vertical brass blades curve around a shallow metal globe.
	var axis := c+n*4.47
	for i in 12:
		var d := Vector2.from_angle(TAU*i/12.)
		var e := Vector2.from_angle(TAU*(i+1)/12.)
		for j in 6:
			var p := Vector2.from_angle((j-3.)*.98*PI/6.)*1.49
			var q := Vector2.from_angle((j-2.)*.98*PI/6.)*1.49
			_quad(_xyz(axis+d*p.x,20.04+p.y),_xyz(axis+e*p.x,20.04+p.y),_xyz(axis+e*q.x,20.04+q.y),_xyz(axis+d*q.x,20.04+q.y),CHAMPAGNE if i%2 else Color("ad6b36",.652))


# The low bronze salon on the east wing is distinct from the scalloped
# entrance of the separate round tower. Its outer jambs project past
# the glazing, carrying a shallow, gold-lined canopy above the steps.
func _salon(door: Vector2,u: Vector2,n: Vector2) -> void:
	var shadow := Color("3c2d1f",.632)
	var gold := Color("b79352",.652)
	var lit := Color("d89951",.818)
	var quartz := Color("d8c2a2",.692)
	var lintel := door+n*.36
	_rib(lintel-u*6.14,lintel+u*6.14,7.64,9.33,1.89,shadow)
	_rib(lintel-u*6.23,lintel+u*6.23,9.23,9.42,2.02,gold)
	_rib(lintel-u*6.18,lintel+u*6.18,7.59,7.74,1.99,CHAMPAGNE)
	_rib(lintel-u*6.14,lintel+u*6.14,7.552,7.615,1.99,lit)
	_raised_letters(lintel+n*2.11,n,8.51,9.11,1.147,.251,"葡 京 酒 店",Color("ffc97c",.818),750)
	var ceiling := door+n*1.09
	_beam(ceiling-u*6.1,ceiling+u*6.1,7.48,7.48,2.49,.152,quartz)
	for i in 11:
		var lamp := ceiling+u*(i-5)*1.03
		_lamp(lamp-u*.12,lamp+u*.12,7.44,7.44,.272,.061)
	for side: float in [-1.,1.]:
		var pier := door+u*side*5.95
		_beam(pier-n*.14,pier+n*2.18,4.34,4.34,.57,3.48,gold)
		for i in 4:
			var q := pier+u*(i-1.5)*.132+n*2.23
			_rib(q-u*.038,q+u*.038,4.56,7.66,.084,NICKEL)
		# Brass handrails follow the rise of the six shallow steps.
		var a := door+u*side*5.51+n*1.66
		var b := a+n*4.36
		_beam(a,b,5.69,4.64,.087,.092,CHAMPAGNE)
		_beam(a,b,5.24,4.19,.054,.056,gold)
		for j in 5:
			var p := a.lerp(b,j*.25)
			var y := lerpf(5.69,4.64,j*.25)
			_pillar(p,y-1.14,y+.03,.057,gold,6)
	# Two revolving-door bays with the bronze runners lifted above
	# the stairs. Leave a clear view of the inner, amber-tinted glass.
	for side: float in [-1.,1.]:
		var c := door+u*side*2.51+n*.55
		for i in 8:
			var a := Vector2.from_angle(i*PI/8.)
			var b := Vector2.from_angle((i+1)*PI/8.)
			var p := c+u*a.x*1.91+n*a.y*1.62
			var q := c+u*b.x*1.91+n*b.y*1.62
			_rib(p,q,7.19,7.41,.115,gold)
			_rib(p,q,7.17,7.22,.132,lit)
			_rib(p,q,4.742,4.842,.09,NICKEL)
			if i in [0,1,6,7]:
				_reveal(p,q,4.82,7.2,INDOOR)
			if i%2==0:
				_pillar(p,4.79,7.31,.055,gold,6)
		var grip := c+n*.48
		_pillar(grip,4.75,7.33,.063,NICKEL,6)
		_beam(grip-u*1.44+n*.64,grip+u*1.44-n*.64,5.44,5.44,.075,.088,CHAMPAGNE)


func parcel(batch: SurfaceTool, id: int, ring: PackedVector2Array) -> bool:
	st = batch
	match id:
		205784481:
			_emperor(ring)
		205784373:
			_landmark(ring)
		205784466, 205784375:
			# The third part and both bookends join one shared podium.
			pass
		422413327:
			_star_tower(ring)
		422413329:
			_starworld(ring)
		_:
			return false
	return true


func crossing(cells: Dictionary) -> void:
	# Two one-way carriageways along the sides of Alameda Dr. Carlos
	# d'Assumpção, then the pedestrian link and the São Francisco viaduct.
	_begin(cells,0)
	var spans := GuiaScenery.CROSSINGS
	_overpass(spans.x, spans.y)
	_overpass(spans.z, spans.w)
	_begin(cells,1)
	_lisboa_arcade()
	_hotel_paving()
	_begin(cells,2)
	_gallery(Vector2(-651.78,-373.43),Vector2(-681.02,-369.19),9.7)
	_viaduct()


func _begin(cells: Dictionary, id: int) -> void:
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(102,id)] = st


func _span(a: Vector2,b: Vector2,ya: float,yb: float,width: float, lamps: bool) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	var length := a.distance_to(b)
	var w := width * .5
	_beam(a,b,ya,yb,width-.69,.96,FACING)
	_beam(a,b,ya+.89,yb+.89,width,.24,LIMESTONE)
	_beam(a,b,ya+1.13,yb+1.13,width-.31,.08,Color("43484b"))
	# Twin longitudinal webs, drainage edge, and a guard rail above the kerb.
	for side: float in [-1.,1.]:
		var t := n*side
		_beam(a+t*(w-.88),b+t*(w-.88),ya-.23,yb-.23,.36,.28,Color("777369"))
		_beam(a+t*(w-.13),b+t*(w-.13),ya+1.09,yb+1.09,.29,.79,Color("c5bea8"))
		_beam(a+t*w,b+t*w,ya+1.54,yb+1.54,.055,.16,Color("3a766b"))
		for d: float in [1.99,2.31]:
			_beam(a+t*(w-.12),b+t*(w-.12),ya+d,yb+d,.087,.084,Color("44766e"))
		var posts := maxi(1,roundi(length/2.9))
		for i in posts:
			var g := float(i)/posts
			var p := a.lerp(b,g)+t*(w-.12)
			var y := lerpf(ya,yb,g)
			writer._tube(st,_xyz(p,y+1.83),_xyz(p,y+2.39),.065,Color("396459"))
		if lamps:
			for j in 3:
				var f := (j+.5)/3.
				var pos := a.lerp(b,f)+t*(w-.47)
				var y := lerpf(ya,yb,f)
				_lamp(pos-u*.68,pos+u*.68,y-.075,y-.075,.19,.092)


func _pier(p: Vector2, u: Vector2, y: float, w: float) -> void:
	var n := Vector2(-u.y,u.x)
	var centre := p-n*(w*.5)
	for side: float in [-1.,1.]:
		var a := centre+n*(w*(.50+.26*side))
		_beam(a-u*.59,a+u*.59,-.5,-.5,.82,y-.48,FACING)
		_beam(a-u*.73,a+u*.73,y-1.19,y-1.19,1.17,.45,LIMESTONE)
	_beam(centre+n*.12,centre+n*(w-.12),y-.85,y-.85,1.32,.65,FACING)


func _overpass(x: float, deck: float) -> void:
	var spec := GuiaScenery.DECK
	var u := Vector2(spec.y,1.).normalized()
	var mid := Vector2(x,spec.x)
	var screens := preload("res://tools/guia/race_screens.gd").new(writer)
	var last := mid-88.*u
	var y := 2.
	for end: Vector2 in [Vector2(-65,3.4),Vector2(-38,6.66),Vector2(-spec.w,deck),Vector2(spec.w,deck),Vector2(40,6.85),Vector2(71,3.19),Vector2(118,1.45)]:
		var pt := mid+u*end.x
		_span(last,pt,y,end.y,spec.z,end.x==spec.w)
		screens.hang(st,last,pt,y,end.y,mid,spec,x==GuiaScenery.CROSSINGS.x)
		if absf(end.x)<=40.:
			_pier(pt,u,end.y,spec.z)
		last=pt
		y=end.y
	# Actual lamps turn with the cross street rather than the race.
	for sign_x: float in [-1.,1.]:
		var p := mid + u*sign_x*16. + Vector2(2.28*sign_x,0)
		var cap := p-Vector2(2.61*sign_x,0)
		writer._tube(st,_xyz(p,deck+1.55),_xyz(p,deck+7),.115,METAL)
		writer._tube(st,_xyz(p,deck+7),_xyz(cap,deck+7.52),.087,METAL)
		_lamp(cap-Vector2(.48,0),cap+Vector2(.48,0),deck+7.38,deck+7.38,.51,.165)


func _viaduct() -> void:
	# The two mapped tracks of the paired main deck are only ~4 m
	# apart. Model ONE full deck through the bend, not overlapping slabs.
	var a := Vector2(-584.22,-472.02)
	var b := Vector2(-684.04,-450.99)
	var u := a.direction_to(b)
	var foot := a+u*60
	var end := a+u*94
	_span(a,foot,10.9,12.57,10.8,false)
	_span(foot,end,12.57,12.57,10.8,true)
	_span(end,b,12.57,12.4,10.8,false)
	for s: float in [8.,34.,60.,96.]:
		_pier(a+u*s,u,12.57-maxf(0,60.-s)*.028,10.8)
	var pts := PackedVector2Array([b,Vector2(-698,-449.8),Vector2(-707,-450.32),Vector2(-716,-453.1),Vector2(-724,-457.1),Vector2(-731.5,-464.7),Vector2(-737,-474.5),Vector2(-740,-486.5),Vector2(-739,-499.5)])
	for i in range(1,pts.size()):
		var p := pts[i-1]
		var q := pts[i]
		var v := p.direction_to(q)
		_span(p-v*.66,q+v*.66,12.4,12.4,10.8,false)
		if i%3==1:
			_pier(q,v,12.4,10.8)


func _gallery(a: Vector2, b: Vector2, y: float) -> void:
	var u := a.direction_to(b)
	var n := Vector2(-u.y,u.x)
	_beam(a,b,y,y,3.77,.53,FACING)
	_beam(a,b,y+3.51,y+3.51,4,.22,Color("eeeae2"))
	for side: float in [-1.,1.]:
		var off := n*1.77*side
		var p := a+off
		var q := b+off
		_beam(p,q,y+.51,y+.51,.14,3,Color("284353",.95))
		for i in 15:
			var j := p.lerp(q,i/14.)+n*.11*side
			_beam(j-u*.054,j+u*.054,y+.5,y+.5,.09,3.03,BRONZE)
		_beam(p+off*.08,q+off*.08,y+1.4,y+1.4,.12,.11,WARM)
		_beam(p+off*.08,q+off*.08,y+.36,y+.36,.13,.87,Color("a87d45"))
		var normal := n*side
		writer._letter(st,(p+q)*.5,normal,y+.81,.22,"L I S B O A",LIGHT,1.46,1.12)
	for f: float in [0.,.81]:
		var p := a.lerp(b,f)
		_pier(p,u,y,3.76)


# New Orient Landmark. The western leg, the diagonal reveal and the
# recessed hotel spine follow way 205784375. The neighbouring east lot
# rises an extra 1.27 m. The hotel lists 23 storeys, including the base.
func _landmark_court(centre: Vector2) -> void:
	var stone := Color("e0d9c8",.794)
	var dark := Color("343a42")
	var mint := Color("456367")
	var c := centre.x
	var back := -355.84
	_box(Vector2(c,-368.39),87.8,25.06,17.44,74.54,dark)
	var a := Vector2(c+43.9,back)
	var b := Vector2(c-43.9,back)
	writer._rooms(st,a,b,17.52,74.43,30,18,mint)
	for j in 19:
		var h := lerpf(17.49,74.04,j/18.)
		_rib(a,b,h,h+.27,.33,METAL)
	# Raised centre block with two stone stiles and a dark roof return.
	_box(Vector2(c,-365.5),32.8,18.65,74.4,77.29,METAL)
	_box(Vector2(c,-366.),29.6,15.91,77.23,78.21,dark)
	for s: float in [-1.,1.]:
		var p := Vector2(c+s*6.24,back+.15)
		_rib(p+Vector2(2.36,0),p-Vector2(2.36,0),17.52,80.09,1.46,stone)
		_box(p-Vector2(0,4.33),4.72,8.98,74.39,80.09,stone)
		for floor_id in 18:
			var h := lerpf(17.83,76.9,floor_id/18.)
			for side: float in [-1.,1.]:
				var sill := p+Vector2(.92*side,1.49)
				_quad(_xyz(sill+Vector2(.66,0),h),_xyz(sill-Vector2(.66,0),h),_xyz(sill-Vector2(.66,0),h+1.62),_xyz(sill+Vector2(.66,0),h+1.62),GLASS)
		var corner := Vector2(c+s*20.27,back+.09)
		var wing := Vector2(c+s*26.32,-347.94)
		_beam(corner,wing,17.42,17.42,.55,56.96,GLASS)
		for i in 4:
			var mullion := corner.lerp(wing,i/3.)
			_box(mullion,.49,.78,17.48,74.58,METAL)
		for j in 18:
			var h := 17.61+j*3.13
			_beam(corner,wing,h,h,.69,.17,METAL)
		_landmark_wing(c+s*34.58,80.13 if s<0. else 81.4)


func _landmark_wing(x: float,roof: float) -> void:
	var slate := Color("353f48")
	var stone := Color("e0dbca",.794)
	var screen := Color("1e3643")
	var end := Vector2(x,-322.3)
	var ledge := 22.17
	var half := 8.26
	_box(Vector2(x,-340.8),half*2.,36.98,ledge,roof,slate)
	# The end walls hang above two separate supports. The broad sides
	# have recessed vertical window bays facing the court and the square.
	for sign_x: float in [-1.,1.]:
		var p := end+Vector2(sign_x*half,0.)
		var q := p-Vector2(0,36.98)
		var a := q if sign_x>0. else p
		var b := p if sign_x>0. else q
		var out := Vector2(sign_x,0.)
		writer._rooms(st,a+out*.04,b+out*.04,ledge+.41,roof-.4,12,18,screen)
		for j in 18:
			var h := lerpf(ledge,roof-.54,j/18.)
			_rib(a,b,h,h+.29,.18,METAL)
		for j in 13:
			var frame := a.lerp(b,j/12.)
			_rib(frame,frame+Vector2(0,.34*sign_x),ledge,roof,.68,stone if j%3==0 else METAL)
		# The near corner wraps in a deep gold return with inset vents.
		var top := p+out*.77
		var tail := top-Vector2(0,3.41)
		_beam(top,tail,ledge,ledge,.31,roof-ledge,Color("aa783d"))
		for j in 15:
			var h := lerpf(ledge+.91,roof-1.2,j/15.)
			var slot := top+out*.17-Vector2(0,1.35)
			_beam(slot,slot-Vector2(0,1.14),h,h,.1,1.12,slate)
	# The bright end has paired narrow glazing, a half-round spine and
	# two gold flanks. The mosaic is modelled only as broad metal facets.
	var front := end+Vector2(0,.43)
	var left := front+Vector2(half,0)
	var right := front-Vector2(half,0)
	_rib(left,right,ledge,ledge+.58,.97,DARK)
	_rib(left,right,roof-.44,roof,.86,stone)
	_rib(left,right,ledge+.58,roof-.44,.34,stone)
	for s: float in [-1.,1.]:
		var pier := end+Vector2(s*3.04,.42)
		_box(pier,.71,.92,17.4,ledge+.1,METAL)
		var band := front+Vector2(s*3.26,.44)
		var a := band+Vector2(1.45,0)
		var b := band-Vector2(1.45,0)
		writer._rooms(st,a,b,ledge+.63,roof-.45,2,18,Color("476677"))
		for j in 10:
			var y := lerpf(ledge+.55,roof-.92,j/9.)
			_rib(a+Vector2(.17,0),b-Vector2(.17,0),y,y+.36,.51,slate)
		var inner := front+Vector2(5.01*s,.46)
		var outer := front+Vector2(8.93*s,.46)
		_beam(inner,outer,ledge+.06,ledge+.06,.14,roof-ledge-.11,Color("d6a447"))
		var base := inner+Vector2(0,.11)
		var tip := outer+Vector2(0,.12)
		for pair: Vector2 in [Vector2(3.,6.),Vector2(13.,3.),Vector2(39.,-5.),Vector2(48.,3.)]:
			var y := ledge+pair.x
			var z := y+pair.y
			_quad(_xyz(base,y),_xyz(tip,z),_xyz(tip,z+1.41),_xyz(base,y+3.38),slate if pair.x<4. or pair.x>44. else GOLD)
		_rib(b,b-Vector2(.21,0),ledge+.48,roof-.34,.29,DARK)
	for i in 9:
		var a := front+Vector2.from_angle(i*PI/9.)*1.66
		var b := front+Vector2.from_angle((i+1)*PI/9.)*1.66
		_quad(_xyz(a,ledge+.43),_xyz(b,ledge+.43),_xyz(b,roof-13.68),_xyz(a,roof-13.68),stone)
		_rib(a,b,roof-13.71,roof-13.25,.19,slate)
	_rib(front+Vector2(1.66,0),front-Vector2(1.66,0),roof-13.64,roof-.24,.66,slate)
	for j in 2:
		var p := front+Vector2(-.67+1.34*j,.67)
		_rib(p+Vector2(.17,0),p-Vector2(.17,0),roof-13.73,roof,.3,METAL)


# Beyond the open Shanghai Street, the Emperor has a narrow ivory end
# facing the course and a deeply ribbed curtain wall along the side road.
func _emperor(ring: PackedVector2Array) -> void:
	const TOP := 79.38
	const BASE := 21.34
	var ivory := Color("d6cdba",.794)
	var grey := Color("9c9d95")
	var x := -365.05
	var wall := Vector2(x,-322.04)
	writer._block(st,ring,-2.,7.32,LOBBY)
	_box(Vector2(x,-351.34),30.14,58.41,7.31,BASE,ivory)
	for i in 8:
		var pillar := wall+Vector2(-13.39+i*3.87,.11)
		_box(pillar,.59,.81,2.26,7.35,ivory)
	_rib(wall+Vector2(15.16,0),wall-Vector2(15.16,0),7.28,7.54,.37,grey)
	var sign_centre := wall+Vector2(6.19,0)
	_project_caption(sign_centre,15.89,.32,"HOTEL EMPEROR",BRONZE,1.73,1.51,750)
	writer._letter(st,sign_centre,Vector2.DOWN,14.16,.32,"帝濠酒店",BRONZE,1.59,1.46)
	_box(Vector2(x,-352.15),15.67,49.92,BASE-.08,TOP,ivory)
	for j in 18:
		var y := lerpf(BASE+.4,TOP-1.73,j/18.)
		var p := Vector2(x,-327.16)
		_rib(p+Vector2(.54,0),p-Vector2(.54,0),y,y+1.28,.08,GLASS)
	for s: float in [-1.,1.]:
		var face := Vector2(x+s*7.85,-327.19)
		var back := face-Vector2(0,49.92)
		var a := face if s<0. else back
		var b := back if s<0. else face
		writer._rooms(st,a,b,BASE,TOP-.14,16,18,Color("304354"))
		for i in 17:
			var p := a.lerp(b,i/16.)
			_rib(p,p+Vector2(0,s*.29),BASE,TOP,.91,ivory)
		for i in 18:
			var y := lerpf(BASE,TOP-.43,i/18.)
			_rib(a,b,y,y+.15,.18,grey)
		var u := Vector2(x+s*15.09,-333.)
		var v := u-Vector2(0,36.)
		_rib(u if s<0. else v,v if s<0. else u,7.61,BASE-.48,.13,GLASS)
		for i in 13:
			_box(u-Vector2(0,i*3.),.53,.135,7.61,BASE-.49,METAL)


func _landmark(ring: PackedVector2Array) -> void:
	# Street line from the two south edges of ways 205784373 / 205784466.
	var silver := Color("dfded3",.792)
	var cream := Color("dec78e")
	var hot := Color("f84118",.82)
	var centre := Vector2(-282.99,-319.41)
	var w := 102.4
	# The hotel is a U. The dark slot between its projecting end wings
	# stays open and the much more distant centre block catches the sun.
	writer._block(st,ring,7.11,17.5,FACING)
	var shops := ring.duplicate()
	for i in shops.size():
		shops[i].y=minf(shops[i].y,centre.y-5.7)
	writer._block(st,shops,-4.,7.13,BASALT)
	_landmark_lobby(centre)
	_box(Vector2(-240.86,-350.6),18.38,60.39,7.1,17.45,FACING)
	_box(Vector2(-240.86,-353.42),18.38,54.78,-4.,7.12,BASALT)
	_landmark_court(centre)
	var left := centre+Vector2(w*.5,0)
	var right := centre-Vector2(w*.5,0)
	_rib(left,right,7.08,17.4,.94,Color("191c22"))
	for k in 22:
		var a := left.lerp(right,k/22.)+Vector2(0,.97)
		var b := a-Vector2(w/22.,0)
		_rib(a,b,7.19,16.01,.16,GLASS)
		for t: float in [9.7,13.1]:
			_rib(a,b,t,t+.16,.24,DARK)
		for y: float in [2.5,7.12,15.98]:
			_rib(a,b,y,y+.17,.55,BRONZE)
		var gate := absf(a.x-centre.x)<7.6
		if not gate and absf(a.x-centre.x)>10.:
			_pillar(a+Vector2(0,1.65),2.36,7.42,.49,silver)
			_box(a+Vector2(0,1.66),1.1,1.25,6.74,7.58,FACING)
		_rib(a,b.lerp(a,.88),7.41,15.9,.68,BRONZE if k%3==0 else METAL)
		if k%2 == 1 and not gate:
			_rib(a,b.lerp(a,.91),8.12,13.7,.76,hot)
	_rib(left+Vector2(0,1.45),right+Vector2(0,1.45),6.91,7.32,2.47,TRAVERTINE)
	_rib(left,right,16.12,17.43,1.72,silver)
	# Wrap the arrival galleries around the east corner facing the
	# overpass. Keep the upper residential return behind the hotel ends.
	var corner := Vector2(-230.93,-319.6)
	var tail := corner-Vector2(0,61.44)
	_rib(tail,corner,2.36,7.39,.41,INDOOR)
	_rib(tail,corner,7.39,16.04,.47,GLASS)
	for h: float in [7.31,10.07,13.04,16.1]:
		_rib(tail,corner,h,h+.27,.69,DARK)
	_rib(tail,corner,16.39,17.51,.9,silver)
	for i in 15:
		var p := corner.lerp(tail,i/15.)
		_box(p+Vector2(1.18,0),.82,.71,2.29,7.41,silver)
		_rib(p-Vector2(0,.16),p,7.39,16.11,.75,BRONZE)
	_beam(corner+Vector2(1.1,0),tail+Vector2(1.1,0),6.88,6.88,2.68,.57,DARK)
	var gallery := Vector2(-232.04,-333.94)
	var rear := Vector2(-232.04,-380.72)
	_box(Vector2(-236.63,-357.33),9.16,46.75,17.47,73.68,silver)
	writer._rooms(st,rear,gallery,18.13,73.47,15,17,Color("314751"))
	for k in 16:
		var q := rear.lerp(gallery,k/15.)
		_rib(q-Vector2(0,.46),q,17.49,73.73,.82,silver if k%3==0 else METAL)
	for k in 17:
		var y := lerpf(18.,73.08,k/17.)
		_rib(rear,gallery,y,y+.66,.31,Color("a5aaad"))
		var p := gallery+Vector2(-4.66,.07)
		for side: float in [-1.,1.]:
			var slot := p+Vector2(side*1.86,0.)
			_rib(slot+Vector2(.84,0),slot-Vector2(.84,0),y,y+1.43,.094,GLASS)
	# The long upper glass band ends above a dark, recessed arrival
	# court. Closely spaced door mullions give the lower bays scale.
	for j in range(-4,5):
		var p := centre+Vector2(j*1.58,1.19)
		_rib(p+Vector2(.057,0),p-Vector2(.057,0),2.53,6.22,.38,BRONZE)
		_lamp(p+Vector2(.38,.64),p+Vector2(.95,.64),6.79,6.79,.17,.09)
	_rib(centre+Vector2(7.47,1.18),centre+Vector2(-7.47,1.18),5.78,6.24,.51,Color("46392d"))
	# Rounded corners and a folded brass fan with stepped ends.
	var c := centre+Vector2(0,3.91)
	var red := Color("bd2015",.652)
	_rib(c+Vector2(13.84,0),c-Vector2(13.84,0),6.83,11.81,.98,red)
	for h: float in [6.82,11.76]:
		_rib(c+Vector2(13.88,0),c-Vector2(13.88,0),h,h+.135,1.08,WARM)
	for side: float in [-1.,1.]:
		var edge := c+Vector2(13.84*side,0)
		var start := edge+Vector2(.94*side,0)
		var high := 10.87
		var low := 7.77
		_quad(_xyz(start,low),_xyz(start,high),_xyz(start+Vector2.DOWN*.98,high),_xyz(start+Vector2.DOWN*.98,low),red)
		for i in range(1,6):
			var shift := Vector2.from_angle(i*PI*.1)*.94
			var next := edge+Vector2(shift.x*side,0.)
			var y := 10.87+shift.y
			var bottom := 7.77-shift.y
			var outer := start+Vector2.DOWN*.98
			var inner := next+Vector2.DOWN*.98
			_quad(_xyz(outer,high),_xyz(inner,y),_xyz(inner,bottom),_xyz(outer,low),red)
			_quad(_xyz(start,high),_xyz(next,y),_xyz(inner,y),_xyz(outer,high),BRONZE)
			_quad(_xyz(start,low),_xyz(next,bottom),_xyz(inner,bottom),_xyz(outer,low),BRONZE)
			_beam(start+Vector2.DOWN*1.02,next+Vector2.DOWN*1.02,high,y,.12,.084,WARM)
			_beam(start+Vector2.DOWN*1.02,next+Vector2.DOWN*1.02,low,bottom,.12,.084,WARM)
			start=next
			high=y
			low=bottom
		for i in 12:
			var p := c+Vector2(side*(i*1.68+.88),-.18)
			var y := 11.88+.56*floorf(i*.25)
			var q := p+Vector2(side*.84,.54)
			var ridge := p+Vector2(.0,.89)
			var tint := GOLD if i%3 else cream
			_rib(p+Vector2(.84,0),p-Vector2(.84,0),y,16.44,.52,tint)
			_quad(_xyz(q,y),_xyz(ridge,y),_xyz(ridge,16.44),_xyz(q,16.44),tint.darkened(.23) if side<0. else tint)
			var far := p+Vector2(-side*.84,.54)
			_quad(_xyz(ridge,y),_xyz(far,y),_xyz(far,16.44),_xyz(ridge,16.44),silver if i%4==0 else tint.darkened(.13))
			_rib(p+Vector2(.84,0),p-Vector2(.84,0),y,y+.14,.92,WARM)
	_raised_letters(c+Vector2.DOWN*1.24,Vector2.DOWN,10.08,24.98,1.89,.31,"新東方置地酒店（澳門）",Color("ffcc7d",.818))
	_raised_letters(c+Vector2.DOWN*1.22,Vector2.DOWN,7.95,24.74,.81,.27,"NEW ORIENT LANDMARK HOTEL (MACAU)",WARM,400)
	# Folded central crest, with a fluted metal finial above the fan.
	_box(c+Vector2(0,.54),5.1,1.42,11.65,16.47,GOLD)
	_medallion(c+Vector2(0,1.26),Vector2.DOWN,16.34,2.55,GOLD)
	_dial(c+Vector2(0,1.29),Vector2.DOWN,16.34,2.5,.112,WARM,22)
	_medallion(c+Vector2(0,1.36),Vector2.DOWN,15.6,1.49,Color("8c2413",.82))
	_dial(c+Vector2(0,1.39),Vector2.DOWN,15.6,1.53,.18,BRONZE,20)
	_box(c+Vector2(0,.76),.45,.64,17.69,19.24,BRONZE)
	_fountain(centre+Vector2(0,9.59),4.98,2.57,true)
	# Paving continues to the barrier. The podium is set back from the race.
	_box(Vector2(centre.x,-312.64),105.4,17.,1.82,2.52,TRAVERTINE)


func _project_caption(c: Vector2,y: float,offset: float,text: String,paint: Color,sx: float,sy: float,weight: int) -> void:
	# The light Latin glyphs contain a few collinear curve points.
	# Remove them after projection to the metre coordinates of the sign.
	var label := SurfaceTool.new()
	label.begin(Mesh.PRIMITIVE_TRIANGLES)
	writer._letter(label,c,Vector2.DOWN,y,offset,text,paint,sx,sy,weight)
	var vertices: PackedVector3Array = label.commit_to_arrays()[Mesh.ARRAY_VERTEX]
	st.set_normal(Vector3.BACK)
	st.set_uv(Vector2.ZERO)
	st.set_color(paint)
	for j in range(0,vertices.size(),3):
		var a := vertices[j]
		var b := vertices[j+1]
		var d := vertices[j+2]
		if (d-a).cross(b-a).length_squared() > 1.e-16:
			st.add_vertex(a)
			st.add_vertex(b)
			st.add_vertex(d)


func _fountain(c: Vector2,radius: float,y: float,tall: bool) -> void:
	# The Landmark's high falling sheet and StarWorld's low inward jets
	# have different profiles. Keep both in the opaque district batch.
	var pool := Color("185263",.951)
	var foam := Color("d3e6e2") if tall else Color("996482",.819)
	var stone := Color("4c4841")
	var top := y+.36
	var count := 56 if tall else 32
	var reach := .83*radius
	var rise := 3.52 if tall else 1.41
	for i in count:
		var angle := TAU*i/count
		var axis := Vector2.from_angle(angle)
		var next := Vector2.from_angle(TAU*(i+1)/count)
		var transverse := Vector2(-axis.y,axis.x)
		var a := c+axis*radius
		var b := c+next*radius
		# Explicit triangle fan. A quad with a repeated point would
		# leave a zero-area triangle for every segment of the basin.
		st.set_color(pool)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2.ZERO)
		for p: Vector2 in [c,a,b]:
			st.add_vertex(_xyz(p,top))
		_rib(a,b,y-.28,top+.09,.24,stone)
		_rib(a,b,top+.07,top+.14,.29,METAL)
		# Parabolic sheet. Thin paired ribbons break up the silhouette
		# at the bottom and meet in the dense plume around the crown.
		var height := rise*(.964+.036*cos(i*2.47))
		var previous := _xyz(c+axis*radius*.052,top+height)
		var width := .24 if tall else .105
		var spray := foam.lerp(Color("639eb1",foam.a),float(i%5)*.048)
		if tall and i%3==1:
			spray=Color("7e9ea9",.818)
		for step in range(1,7):
			var t := step/6.
			var q := _xyz(c+axis*(radius*.052+reach*t*(.94+.06*sin(i*2.4))),top+height*(1.-t*t))
			var span := .047 if tall else .027
			var w := lerpf(span,width,1.-smoothstep(.02,.59,t))
			var right := _xyz(transverse,0.)
			_quad(previous-right*width,previous+right*width,q+right*w,q-right*w,spray)
			var across := _xyz(axis,.0)
			_quad(previous-across*width,previous+across*width,q+across*w,q-across*w,spray.darkened(.13))
			previous=q
			width=w
		if i%2:
			continue
		# The centre is supported by the rising column of water.
		var s := c+axis*(radius*.132)
		var t := c+Vector2.from_angle(angle+TAU*2./count)*(radius*.132)
		_quad(_xyz(s,top),_xyz(t,top),_xyz(c.lerp(t,.44),top+rise),_xyz(c.lerp(s,.44),top+rise),spray)
		var p := c+axis*radius*.89
		_beam(p-transverse*.133,p+transverse*.133,top+.021,top+.021,.16,.044,LIGHT if tall else Color("bc4c97",.82))


func _dial(c: Vector2,n: Vector2,h: float,r: float,t: float,colour: Color,count: int) -> void:
	var u := Vector2(-n.y,n.x)
	for i in count:
		var f := Vector2.from_angle(i*TAU/count)
		var g := Vector2.from_angle((i+1)*TAU/count)
		_quad(_xyz(c+u*f.x*r,h+f.y*r),_xyz(c+u*g.x*r,h+g.y*r),_xyz(c+u*g.x*(r-t),h+g.y*(r-t)),_xyz(c+u*f.x*(r-t),h+f.y*(r-t)),colour)


func _star_shell(c: Vector2,axis: Vector2,width: float,depth: float,lo: float,hi: float,paint: Color) -> void:
	var u := axis*width*.5
	var n := Vector2(-axis.y,axis.x)*depth*.5
	var ring := PackedVector2Array([c-u-n,c+u-n,c+u+n,c-u+n])
	writer._block(st,ring,lo,hi,paint)
	_quad(_xyz(ring[0],lo),_xyz(ring[1],lo),_xyz(ring[2],lo),_xyz(ring[3],lo),DARK)


func _star_tower(ring: PackedVector2Array) -> void:
	# OSM way 422413327 is the upper U, with a 33 m open court
	# between the two cantilevered wings. Its ground projection
	# overlaps the podium parcel. Never extrude this to street level.
	# The hotel quotes 39 storeys. The architectural top sits 161.8 m
	# above the 2.29 m entrance datum. Floor divisions are estimates.
	const LOW := 90.59
	const HIGH := 164.09
	const LEVELS := 20
	var ink := Color("102431",.95)
	var trim := Color("b6cac6")
	var light := Color("75a3e3",.752)
	writer._block(st,ring,LOW,HIGH,ink)
	# The exposed part of each wing needs a real underside, including
	# the recessed side of the U. Triangulate the actual concave plan.
	var triangles := Geometry2D.triangulate_polygon(ring)
	st.set_color(Color("703f27",.82))
	st.set_normal(Vector3.DOWN)
	st.set_uv(Vector2.ZERO)
	for v in triangles:
		st.add_vertex(_xyz(ring[v],LOW))
	for j in ring.size():
		var a := ring[j]
		var b := ring[(j+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var length := a.distance_to(b)
		var side := length>40.
		var inside := j in [4,5,6]
		var count := maxi(1,roundi(length/3.18))
		var glass := Color("152736") if inside else Color("3a5e68")
		writer._rooms(st,a+n*.05,b+n*.05,LOW+.16,HIGH-.32,count,LEVELS,glass)
		# Continuous cool ribbons wrap all four returns of the two
		# wings. Use facing strips for the luminous inlays at distance.
		for k in LEVELS+1:
			var h := lerpf(LOW+.16,HIGH-.26,float(k)/LEVELS)
			var x := a+n*.36
			var z := b+n*.36
			_rib(a,b,h-.31,h+.23,.33,trim if side else METAL)
			_quad(_xyz(x,h-.141),_xyz(z,h-.141),_xyz(z,h+.142),_xyz(x,h+.142),light)
		for k in count:
			var p := a.lerp(b,k/float(count))
			_rib(p,p+u*.082,LOW+.14,HIGH-.12,.13,Color("233b51"))
		# Dark mechanical bays interrupt the broad glass faces.
		if side:
			for floor_id: int in [3,15]:
				var h := lerpf(LOW+.16,HIGH-.26,float(floor_id)/LEVELS)
				_rib(a,a.lerp(b,.73),h+.35,h+1.48,.19,DARK)
		_rib(a,b,LOW-.56,LOW+.11,.71,Color("2a3035"))
		_rib(a,b,HIGH-.49,HIGH,.51,trim)
		_rib(a,a+u*.186,LOW+.33,HIGH-.21,.28,trim)
		_rib(b-u*.186,b,LOW+.33,HIGH-.21,.28,trim)
		# Main marker on the long east elevation, clear of the coping.
		if j==10:
			_star_light(a.lerp(b,.83)+n*.77,n,HIGH-5.48)


# Eight folded rays on a shallow mounting rail. The tips alternate
# in length. Two planes per ray catch daylight from opposite sides.
func _star_light(c: Vector2,n: Vector2,y: float) -> void:
	var axis := Vector2(-n.y,n.x)
	var hub := _xyz(c+n*.92,y)
	var frame := PackedVector3Array()
	for i in 16:
		var v := Vector2.from_angle(i*PI/8.)
		var r := 1.06 if i%2 else (4.34 if i%4==0 else 3.29)
		frame.append(_xyz(c+axis*(v.x*r),y+v.y*r))
	var edge := _xyz(n*.29,0.)
	for i in 16:
		var a := frame[i]
		var b := frame[(i+1)%16]
		_quad(a-edge,b-edge,b,a,BRONZE)
		st.set_normal((b-hub).cross(a-hub).normalized())
		st.set_color(Color("ffec96",.82) if i%2 else Color("f0a43b",.82))
		st.set_uv(Vector2.ZERO)
		for point: Vector3 in [hub,a,b]:
			st.add_vertex(point)


# A layered bronze wave runs through both halves of the eastern screen
# seen in the architect's photographs. Work in metres from the front reveal so
# the curves continue at the same angle across the dark transfer storey.
func _star_wave(a: Vector2,b: Vector2,lo: float,hi: float) -> void:
	var axis := a.direction_to(b)
	var width := a.distance_to(b)
	var bronze := Color("795e49",.732)
	for i in 13:
		var r := 5.53+i*5.96
		for j in 3:
			var y := lerpf(lo,hi,j/3.)
			var z := lerpf(lo,hi,(j+1)/3.)
			var dy := (y-26.)*.88
			var dz := (z-26.)*.88
			# Sections lying entirely outside the screen are skipped.
			var p := sqrt(maxf(0.,r*r-dy*dy))
			var q := sqrt(maxf(0.,r*r-dz*dz))
			if minf(p,q)<.2 or maxf(p,q)>width-1.87:
				continue
			var u := a+axis*p
			var v := a+axis*q
			_quad(_xyz(u,y),_xyz(u+axis*1.78,y),_xyz(v+axis*1.78,z),_xyz(v,z),bronze)


func _star_podium(mid: Vector2,u: Vector2,n: Vector2) -> void:
	# A continuous transfer core carries both wings. The three darker
	# bands sit against the core, behind the leading ends of the tower.
	# Keep the gap between the two upper wings genuinely open.
	var smoke := Color("634640",.652)
	var inset := Color("715044",.652)
	var metal := Color("9c8c7a",.652)
	var bronze := Color("9d7655",.732)
	var face := mid-n*36.78
	_star_shell(mid-n*64.57,u,45.8,55.6,25.61,90.56,smoke)
	_star_shell(mid-n*68.46+u*1.5,u,55.1,56.,25.64,53.38,bronze)
	_star_shell(mid-n*66.36+u*.34,u,57.2,57.12,56.62,90.59,bronze)
	# On the north face the corner piers continue all the way down.
	# The eastern pier is warm, the western return is clad in silver.
	for s: float in [-1.,1.]:
		var p := face+u*(s*20.55)
		_star_shell(p-n*10.4,u,9.95,22.36,25.76,90.56,Color("77838a",.652) if s<0. else inset)
		for j in 13:
			var y := 26.1+j*4.91
			_rib(p-u*4.93+n*.91,p+u*4.93+n*.91,y+.34,y+4.78,.16,Color("705243",.732))
			_rib(p-u*4.89+n*1.41,p+u*4.89+n*1.41,y+.12,y+.231,.1,Color("b07349",.818))
			_rib(p-u*4.97+n*.81,p+u*4.97+n*.81,y,y+.32,.64,metal)
		_rib(p-u*5.,p+u*5.,89.2,90.45,1.14,Color("5b3f2a"))
	# Set a wall of bronze glazing behind the shallow covered terraces.
	var lobby := face+n*1.54
	_rib(lobby-u*15.84,lobby+u*15.84,26.,90.49,.41,smoke)
	for j in 16:
		var p := lobby+u*(j-7.5)*2.01
		_rib(p,p+u*.16,26.03,90.37,.66,BRONZE)
	for i in 3:
		var low := 32.27+i*18.15
		var a := lobby-u*(15.9-i*1.32)+n*.24
		var b := lobby+u*(12.7+i*.92)+n*.24
		var reach := 3.1+i*.42
		_rib(a,b,low,low+10.95,reach,Color("64544b",.652))
		_rib(a,b,low-.53,low+.32,reach+.24,Color("a6805d",.692))
		_rib(a,b,low+10.55,low+11.2,reach+.28,metal)
		_rib(a,b,low+5.38,low+5.54,reach+.11,BRONZE)
		for j in 10:
			var p := a.lerp(b,j/10.)+n*reach
			if (j+2*i)%5<2:
				var lamp := p+u*.56+n*.09
				_reveal(lamp,lamp+u*1.28,low+4.49,low+4.62,Color("c9965a",.818))
			_rib(p,p+u*.094,low+.42,low+10.57,.15,Color("5b4c42"))
		_rib(a,b,low+.31,low+.44,reach+.31,Color("ad7153",.818))
	# Amber relief across the broad elevation seen on approach. Set
	# behind the projecting edge so each glass band keeps its shadow.
	for tier in 2:
		var depth := 68.46 if tier==0 else 66.36
		var side := 29.05 if tier==0 else 28.94
		var width := 56. if tier==0 else 57.12
		var h := 16.71 if tier==0 else 56.62
		var roof := 53.38 if tier==0 else 90.59
		var count := 7 if tier==0 else 6
		var a := mid+u*(side+.52)-n*(depth-width*.5)
		var b := a-n*width
		var fire := Color("9b4025",.82)
		for row in count:
			var lo := lerpf(h,roof,row/float(count))
			var hi := lerpf(h,roof,(row+1.)/count)
			_rib(a,b,lo,hi,.14,Color("b6a589",.732))
			_star_wave(a+u*.22-n*(40.46-depth+width*.5),b+u*.22,lo+.23,hi-.25)
			_rib(a,b,lo+.02,lo+.23,.49,fire)
			_rib(a,b,hi-.35,hi-.12,.47,inset)
			_quad(_xyz(a+u*.18,lo+.38),_xyz(b+u*.18,lo+.38),_xyz(b+u*.18,lo+1.01),_xyz(a+u*.18,lo+1.01),Color("9f5c41",.732))
		for k in range(1,21):
			var p := a.lerp(b,k/21.)
			_rib(p,p-n*.067,h,roof,.28,metal)
		var q := a+u*.24
		_rib(q-u*1.21,q,h,roof,.12,inset)


# The lateral arrival lane on Rua Cidade de Sintra is separate from the
# circuit. Its kerb follows the pedestrian line on way 753347556. The
# second road turns towards the rear on way 819664361. All surfaces
# stay inside the hotel block, without bringing the spectator road
# or its pavement onto the race line.
func _star_arrival(mid: Vector2,u: Vector2,n: Vector2) -> void:
	var asphalt := Color("423f42")
	var stone := Color("b09d82",.692)
	var curb := Color("d7cebc",.632)
	# Continuous plinths sink into the actual terrain, Y2.12 to Y2.42.
	# Extend the asphalt through the intersection so there is no seam
	# or exposed lip where the forecourt turns around the glass corner.
	var front := mid+n*3.07
	_beam(front-u*39.,front+u*55.3,1.78,1.78,7.84,.7,asphalt)
	_beam(front-u*36.1+n*5.57,front+u*55.36+n*5.57,1.86,1.86,3.36,.74,stone)
	_beam(front-u*36.1+n*4.02,front+u*55.36+n*4.02,1.91,1.91,.21,.72,curb)
	# Paved planter strip along the public pavement. Leave clear
	# gaps between the palms at the entrance and crossing ends.
	for sign_x: float in [-1.,1.]:
		var island := mid+u*(sign_x*16.59)+n*12.53
		_beam(island-u*12.9,island+u*12.9,2.1,2.1,4.71,.39,stone)
		_beam(island-u*12.72,island+u*12.72,2.39,2.39,1.89,.47,Color("806d56"))
		_beam(island-u*12.83,island+u*12.83,2.81,2.81,1.96,.11,curb)
		# A narrow fence behind the hedge, below the hotel signs.
		for j in 17:
			var p := island+u*(j-8.)*1.52-n*1.04
			_rib(p,p+u*.065,2.47,3.67,.075,DARK)
		for y: float in [2.96,3.58]:
			_beam(island-u*12.27-n*1.04,island+u*12.27-n*1.04,y,y,.095,.08,METAL)
	for j in 11:
		var p := front+u*((j-5.)*5.87)
		_beam(p-u*1.28,p+u*1.28,2.48,2.48,.11,.023,curb)
	# East forecourt, covered drop-off and the street beyond the kerb.
	var east := mid+u*29.28
	_beam(east+u*2.75,east+u*2.75-n*98.31,1.85,1.85,6.72,.74,stone)
	_beam(east+u*14.7,east+u*16.34-n*99.44,1.82,1.82,17.28,.69,asphalt)
	_beam(east+u*6.11,east+u*7.62-n*98.7,1.89,1.89,.28,.74,curb)
	_beam(east+u*24.54,east+u*26.17-n*99.42,1.83,1.83,2.57,.76,stone)
	_beam(east+u*23.39,east+u*25.03-n*99.42,1.84,1.84,.21,.79,curb)
	# The side street joins at the hotel doorway at depth 21 m.
	var crosswalk := east+u*14.96-n*21.34
	for i in 9:
		var p := crosswalk+u*(i-4)*1.62
		_beam(p,p-n*3.25,2.49,2.49,.54,.039,Color("ada79a"))
	# Alternating pale stone blocks at the corner.
	for j in 7:
		var p := east+u*(j+1)*.71+n*3.
		_beam(p-n*3.29,p+n*3.29,2.46,2.46,.37,.039,curb)
	for j in 12:
		var p := east+u*(13.94+j*.131)-n*(28.+j*5.91)
		_beam(p,p-n*2.55,2.497,2.497,.122,.034,curb)


func _starworld(ring: PackedVector2Array) -> void:
	# Stepped and cantilevered slabs sit behind a wide, tall lantern.
	# Ground + 161.8 m to the architectural top (CVU).
	var u := Vector2(.99777,.06667).normalized()
	var n := Vector2(u.y,-u.x)
	var mid := Vector2(-408.14,-265.19)
	# Material alpha tags select the frosted lantern (.712), bronze
	# backlit screen (.732) and upper architectural lighting (.752).
	var green := Color("82b4ae",.712)
	var jet := Color("0d1c24",.95)
	var steel := Color("769696",.652)
	# Recess the lobby within the parcel. Its outer edge sits at
	# the street line, keeping the service road open under the sign.
	var lobby := ring.duplicate()
	for i in lobby.size():
		var depth := -(lobby[i]-mid).dot(n)
		if depth<8.87:
			lobby[i] -= n*(8.87-depth)
	writer._block(st,lobby,9.09,26.,jet)
	var core := lobby.duplicate()
	for i in core.size():
		var depth := -(core[i]-mid).dot(n)
		if depth<20.39:
			core[i]-=n*(20.39-depth)
	writer._block(st,core,-2.,9.12,BASALT)
	_star_lobby(mid,u,n)
	_star_lane(mid,u,n)
	_star_podium(mid,u,n)
	_star_arrival(mid,u,n)
	mid -= n*10.36
	var a := mid-u*29.+n*1.34
	var b := mid+u*29.+n*1.34
	# Frosted return walls and suspended fins behind the parking court.
	# Slim lights sit in the joints, not across the faces of the glass.
	var screen := a+n*7.5-u*1.027
	var end := b+n*7.5+u*1.027
	var fascia := Color("c9c8c3",.652)
	var amber := Color("ffbf53",.818)
	_rib(a-u*1.04,b+u*1.04,9.12,9.75,9.16,TRAVERTINE)
	_rib(a-u*1.04,b+u*1.04,9.46,11.91,9.28,fascia)
	_rib(a-u*1.04,b+u*1.04,9.39,9.49,9.36,amber)
	_rib(a-u*1.04,b+u*1.04,11.83,12.19,9.38,steel)
	for x in 38:
		var p := screen.lerp(end,x/38.)
		var q := screen.lerp(end,(x+1)/38.)
		var lift := sin(x*PI/9.)*.021
		var tint := green.lightened(.029) if x%3 else green
		_rib(p,q,12.17,26.15,1.686+lift,tint)
		_rib(p,p+u*.052,12.19,26.11,1.721,steel)
		_rib(p+n*1.75,p+u*.054+n*1.75,12.24,26.11,.025,Color("4767a2",.82))
		if x%2==0:
			_rib(p+n*1.79,p+u*.044+n*1.79,9.52,11.83,.044,DARK)
		if x>2 and x<35 and x%2:
			# Recess the housing into the coffer. The diffuser must
			# sit below the 8.99 m soffit, clear of the first row.
			var light := p-n*1.4
			_lamp(light-u*.125,light+u*.125,8.91,8.91,.31,.091,DOWNLIGHT)
	for z in 6:
		var h := 12.31+z*2.6
		_rib(screen+n*1.707,end+n*1.707,h,h+.024,.025,steel)
	_rib(screen,end,26.15,26.66,1.97,DARK)
	# At a grazing racing angle deep fins can hide an entire luminous
	# bay. Keep the projection below 10 cm and close both corner gaps.
	var west := screen+n*1.67
	var return_west := west-n*10.8
	_rib(return_west,west,12.17,26.18,.06,green)
	_rib(return_west,west,9.24,12.18,.17,fascia)
	for i in 7:
		var p := west-n*i*1.54
		_rib(p-n*.088,p,12.21,26.19,.14,steel)
	_rib(end-u*.1,end+u*.04,12.17,26.26,1.76,steel)
	_raised_letters(mid+n*10.98,n,10.48,37.85,3.31,.41,"StarWorld Casino",amber)
	# Eastern flank facing the oncoming cars, and projecting stepped sign.
	var face := mid+u*29.-n*9.
	for j in 7:
		var p := face+n*j*2.79
		var q := p+n*2.79
		_rib(q,p,12.13,26.3,1.03,green)
		_rib(p+n*.16,p,11.89,26.44,1.16,steel)
		_rib(p+n*.09+u*1.17,p+u*1.17,12.16,26.31,.055,Color("486297",.82))
	for z in 7:
		var h := 12.22+z*2.07
		_rib(face+n*19.53+u*1.04,face+u*1.04,h,h+.07,.08,steel)
	# Continue the frosted glass around the corner to the copper screen.
	# This return faces the moving camera for most of the approach.
	var back := face-n*21.1
	_rib(face,back,9.34,12.11,.98,fascia)
	_rib(face,back,9.31,9.49,1.05,BRONZE)
	_rib(face,back,12.09,12.22,1.06,METAL)
	_rib(face,back,12.22,26.33,1.03,green)
	_rib(face,back,26.33,26.56,1.19,steel)
	for i in 15:
		var p := face.lerp(back,i/15.)
		_rib(p,p-n*.112,12.21,26.44,1.16,steel)
		_rib(p+u*1.17,p+u*1.17-n*.079,12.21,26.32,.043,Color("486297",.82))
		_rib(p,p-n*1.41,2.41,9.29,.54,INDOOR)
		_rib(p,p-n*.095,2.41,9.29,.64,BRONZE)
	for j in 6:
		var y := 12.24+j*2.07
		_rib(face+u*1.04,back+u*1.04,y,y+.07,.08,steel)
	# The glazed lane-side entrance continues below the entire copper
	# screen. A short blue return and a stepped soffit join the lobby.
	var side_start := face+n*19.31
	var side_end := face-n*77.13
	_rib(face+n*4.91,face,2.39,9.31,.54,INDOOR)
	_rib(back,side_end,2.39,9.31,.54,INDOOR)
	_rib(back,side_end,9.32,12.18,.98,fascia)
	_rib(back,side_end,12.18,16.64,.99,green)
	_rib(back,side_end,16.61,16.76,1.17,steel)
	_rib(side_start,side_end,8.88,9.31,3.17,TRAVERTINE)
	_rib(side_start,side_end,9.24,9.36,3.22,Color("826447"))
	_rib(side_start,side_end,9.31,9.37,3.28,Color("dc9046",.82))
	for i in 22:
		var p := side_start.lerp(side_end,i/22.)
		var q := side_start.lerp(side_end,(i+1)/22.)
		# The covered east pavement runs around to the front doors.
		# Two louvres per bay sit behind the outside lip of the slab.
		for j in 2:
			var lamp := p.lerp(q,.25+.5*j)+u*1.76
			_lamp(lamp+n*.37,lamp-n*.37,8.79,8.79,.26,.104,DOWNLIGHT)
		if i<4:
			continue
		_rib(p,q,2.39,2.73,.82,BRONZE)
		_rib(p,q,6.67,6.95,.81,BRONZE)
		_rib(p,q,7.12,7.21,1.06,WARM)
		_rib(p,p-n*.23,2.43,8.87,.71,BRONZE)
		if i>=10:
			_rib(p,p-n*.11,12.21,16.6,1.19,steel)
		if i%2==0:
			var column := p+u*2.44
			_beam(column,column-n*.68,2.42,2.42,.71,6.55,Color("8b8179"))
			_beam(column,column-n*.68,8.42,8.42,1.09,.41,GOLD)
	_raised_letters(face-n*47.1+u*1.32,u,10.64,30.9,2.61,.38,"StarWorld Casino",amber)
	var return_sign := mid+u*29.72
	_rib(return_sign+n*10.55,return_sign-n*9.,9.33,12.16,1.08,fascia)
	_rib(return_sign+n*10.61,return_sign-n*9.1,9.33,9.49,1.16,BRONZE)
	_rib(return_sign+n*10.61,return_sign-n*9.1,11.99,12.19,1.16,METAL)
	_raised_letters(return_sign+u*1.43,u,10.57,16.81,2.85,.39,"星 際 娛 樂 場",amber)
	for side: float in [-1.,1.]:
		writer._hotel_palm(st,mid+u*side*22.9+n*22.91,58+roundi(side))
	_beam(mid-u*3.81+n*23.18,mid+u*3.81+n*23.18,2.06,2.06,5.7,.46,FACING)
	_fountain(mid+n*23.18,2.34,2.54,false)


func _lisboa_arcade() -> void:
	# Reface only the track-facing east wing. Keep the existing round
	# hotel tower, its crown, the casino and the Grand Lisboa in situ.
	# The closer balcony turns on an arc, not on the building's centre.
	var centre := Vector2(-690.73,-325.21)
	var r := 19.27
	var edge := PackedVector2Array()
	for i in range(-9,1):
		edge.append(centre+Vector2(r,i*3.99))
	for i in range(1,9):
		edge.append(centre+Vector2.from_angle(i*PI/16.)*r)
	for i in range(1,9):
		edge.append(centre+Vector2(-i*3.94,r))
	var ochre := Color("b78150",.632)
	var ivory := Color("eee1c7",.632)
	var shade := Color("392e28")
	var brass := Color("c39953",.652)
	var golden := Color("896b47",.652)
	var olive := Color("665943",.672)
	var top := 39.93
	var join := 15.58
	var slab := Vector3.UP*.93
	for i in edge.size()-1:
		var a := edge[i]
		var b := edge[i+1]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		var curved := i>=9 and i<17
		# Continuous pavement around the bronze windows. The inner
		# return narrows as it approaches the pedestrian bridge.
		var w := clampf(7.25+float(i)*.46,7.25,10.36)
		var v := minf(w+.46,10.36)
		# The west return runs alongside the escape lane. Narrow the
		# outer footway continuously, leaving both hotel doors in place.
		if i>=13:
			w=maxf(7.4,10.36-float(i-13))
			v=maxf(7.4,10.36-float(i-12))
		# Set the raised kerb back from the new guard. Retain a lower
		# bed underneath the joint so there is no crack to the terrain.
		var out_a := centre.direction_to(a) if curved else n
		var out_b := centre.direction_to(b) if curved else n
		var curb := [10.36,10.36,10.36,10.36,10.36,10.05,9.67,9.36,9.12,8.73,8.47,8.31,8.08,7.94,7.86,7.56,7.4]
		var start := a+out_a*minf(w,curb[mini(i,16)])
		var end := b+out_b*minf(v,curb[mini(i+1,16)])
		if i>=4 and i<16:
			var low_a := _xyz(a+out_a*w,3.15)
			var low_b := _xyz(b+out_b*v,3.15)
			_quad(_xyz(a,3.15),_xyz(b,3.15),low_b,low_a,TRAVERTINE)
		var p := _xyz(start,3.58)
		var q := _xyz(end,3.58)
		_quad(_xyz(a,3.58),_xyz(b,3.58),q,p,TRAVERTINE)
		_quad(p,q,q-slab,p-slab,BRONZE)
		_beam(start,end,3.54,3.54,.28,.09,ivory)
		_rib(a-n*6.,b-n*6.,2.5,top,5.48,shade)
		_rib(a-n*.66,b-n*.66,3.13,join,.76,golden)
		_rib(a,b,2.4,4.46,.21,BRONZE)
		if curved:
			# The circuit faces the curved, gold-clad salon. The
			# undulating canopy belongs to the separate round tower.
			_rib(a,b,4.11,9.34,.69,Color("33281e",.672))
			_rib(a,b,9.35,10.64,1.85,brass)
			_rib(a,b,9.94,10.08,1.91,CHAMPAGNE)
			_rib(a,b,10.59,10.73,1.95,NICKEL)
			_rib(a,b,14.96,15.08,2.02,CHAMPAGNE)
			for k in 6:
				var centre_lamp := a.lerp(b,(k+.5)/6.)+n*1.47
				_lamp(centre_lamp-u*.089,centre_lamp+u*.089,9.31,9.31,.135,.051)
			_rib(a,b,9.37,9.48,1.92,GOLD)
			_rib(a,b,10.73,14.08,1.44,olive if i%3 else golden)
			_rib(a,b,14.09,15.36,1.92,brass)
			_rib(a,b,15.24,15.41,2.08,GOLD)
			for j in 3:
				var post := a.lerp(b,j/3.)
				_rib(post,post+u*.083,4.39,9.37,.82,BRONZE)
				_rib(post,post+u*.067,10.63,14.14,1.57,BRONZE)
			if i in [10,15]:
				for k in 4:
					var panel := a+u*(.258+k*.75)
					_rib(panel,panel+u*.68,3.57,15.41,2.22,brass)
					_rib(panel,panel+u*.085,3.63,15.39,2.31,GOLD)
		else:
			# The straight run is one continuous curtain of bronze glass.
			for j in 3:
				var h := 4.47+j*3.49
				_rib(a,b,h,h+.29,.65,brass)
				_rib(a,b,h+.29,h+.39,.72,GOLD)
				_rib(a,b,h+.39,h+.52,.52,shade)
				_rib(a,b,h+.52,h+3.43,.23,olive if (i+j)%3==0 else golden)
			for k in 3:
				var mullion := a.lerp(b,k/3.)
				_rib(mullion,mullion+u*.07,4.43,join,.32,BRONZE)
			if i%4==0:
				_rib(a-u*.17,a+u*.3,3.,join+.21,.72,brass)
			if i<8:
				_rib(a+n*.73,b+n*.73,3.42,4.26,1.21,LIMESTONE)
				for k in 2:
					_hedge(a+u*(k*1.94+1.)+n*1.32,u,4.21,1.02,.61,k+i)
		_rib(a,b,15.12,15.78,.89,brass)
		_rib(a,b,15.69,15.83,.95,Color("ffc567",.82))
		# White window surrounds and larger roundels mark each floor.
		# The gold room frames and setback catch light separately.
		writer._rooms(st,a,b,join,top,1,7,Color("7a6853"))
		_rib(a,a+u*.74,join,top,.16,ochre)
		_rib(b-u*.74,b,join,top,.16,ochre)
		for k in 7:
			var y := join+k*3.46
			_rib(a,b,y,y+1.23,.19,ochre)
			_rib(a,b,y+.46,y+.73,.31,ivory)
			for h: float in [1.23,3.27]:
				_rib(a+u*.56,b-u*.56,y+h,y+h+.165,.29,ivory)
			var corner := a+n*.49
			_dial(corner,n,y+.61,.87,.26,ivory,14)
			var halo := Color("ba88b4",.818) if i%4<2 else Color("8fa3cd",.818)
			_dial(corner+n*.025,n,y+.61,.88,.073,halo,14)
			# Projecting white jambs form a shallow reveal. The patterned
			# wall and blinds remain behind it at oblique camera angles.
			var left := a+u*.77
			var right := b-u*.77
			_reveal(left+n*.07,left+n*.285,y+1.33,y+3.28,ivory)
			_reveal(right+n*.285,right+n*.07,y+1.33,y+3.28,ivory)
			_quad(_xyz(left+n*.285,y+3.275),_xyz(right+n*.285,y+3.275),_xyz(right+n*.035,y+3.275),_xyz(left+n*.035,y+3.275),CHAMPAGNE)
			_reveal(left+n*.087,right+n*.087,y+1.39,y+1.48,brass)
			_reveal(left+n*.085,right+n*.085,y+3.04,y+3.175,NICKEL)
			if (i*3+k*7)%11<4:
				var line := y+2.19+posmod(i+k,4)*.155
				_reveal(left+n*.045,right+n*.045,line,y+3.04,Color("948674",.652))
			_medallion(corner-n*.038,n,y+.61,.65,ochre)
		_rib(a-u*.134,a+u*.134,join,top,.32,ivory)
		_rib(a+u*.55,a+u*.74,join,top,.28,ivory)
		_rib(b-u*.74,b-u*.55,join,top,.28,ivory)
		_rib(a,b,top-.59,top+.19,.61,ivory)
		_rib(a,b,top+.16,top+.37,.65,brass)
	var front := Vector2.from_angle(PI*.25)
	var axis := Vector2(-front.y,front.x)
	var door := centre+front*(r+.83)
	# Inset entrance at street level. Lettering sits behind the outer
	# fascia. Keep the canopy free of billboards and fake graphics.
	_rib(door-axis*5.84,door+axis*5.84,4.56,9.26,.17,INDOOR)
	_rib(door-axis*5.87,door+axis*5.87,7.86,9.3,.27,Color("39291c"))
	_salon(door,axis,front)
	for k in 7:
		var p := door+axis*(k-3.)*1.84
		_rib(p-axis*.067,p+axis*.067,4.58,7.89,.26,brass)
		if k in [1,3,5]:
			for side: float in [-1.,1.]:
				var grip := p+axis*.15*side+front*.37
				writer._tube(st,_xyz(grip,5.67),_xyz(grip,6.53),.042,GOLD)
	for i in 6:
		var step := door+front*(1.17+i*.76)
		_beam(step-axis*6.45,step+axis*6.45,3.22,3.22,1.92,1.54-.19*i,TRAVERTINE)
		_beam(step-axis*6.39+front*.96,step+axis*6.39+front*.96,4.65-.19*i,4.65-.19*i,.084,.066,Color("b57a41",.818))
	for side: float in [-1.,1.]:
		var base := door+axis*side*6.57
		_beam(base,base+front*6.61,3.38,3.38,.69,1.88,brass)
		_beam(base,base+front*6.61,5.2,5.2,.76,.17,ivory)
		for i in 4:
			_hedge(base+front*(.67+i*1.64),front,5.34,.9,.44,i)
	# Traditional terrace wall with open stone circles and iron infill.
	for j in 9:
		if j in [3,4,5]:
			continue
		var n := Vector2.from_angle((j+.5)*PI/18.)
		var p := centre+n*(r+7.46)
		var u := Vector2(-n.y,n.x)
		_rib(p-u*2.43,p+u*2.43,3.17,4.08,.35,FACING)
		_rib(p-u*2.41,p+u*2.41,4.,4.27,.46,ivory)
		_rib(p-u*2.47,p-u*1.89,4.22,6.78,.47,ivory)
		_rib(p-u*2.38+n*.46,p-u*1.98+n*.46,4.22,6.69,.08,ochre)
		_rib(p-u*2.41,p+u*2.41,6.42,6.66,.39,ivory)
		_dial(p+n*.34,n,5.38,.99,.22,ivory,16)
		for side: float in [-1.,1.]:
			var edge_mid := p+u*side*1.59
			_rib(edge_mid-u*.71,edge_mid+u*.71,5.24,5.51,.31,ivory)
		for bar in 17:
			var v := p+u*(-1.79+bar*.25)
			_rib(v,v+u*.054,4.23,6.51,.072,METAL)


func _medallion(c: Vector2,n: Vector2,y: float,radius: float,paint: Color) -> void:
	var u := Vector2(-n.y,n.x)
	st.set_color(paint)
	st.set_normal(_xyz(n,0.))
	st.set_uv(Vector2.ZERO)
	for i in 10:
		var a := Vector2.from_angle(TAU*i/10.)*radius
		var b := Vector2.from_angle(TAU*(i+1)/10.)*radius
		st.add_vertex(_xyz(c,y))
		st.add_vertex(_xyz(c+u*a.x,y+a.y))
		st.add_vertex(_xyz(c+u*b.x,y+b.y))


func _hedge(p: Vector2,u: Vector2,y: float,length: float,width: float,seed_id: int) -> void:
	var n := Vector2(u.y,-u.x)
	var leaves := Color("34532d").lightened(float(seed_id%5)*.016)
	var height := .61+.067*(seed_id%3)
	for i in 7:
		var a := Vector2.from_angle(i*TAU/7.)
		var b := Vector2.from_angle((i+1)*TAU/7.)
		var outer := u*a.x*length+n*a.y*width
		var next := u*b.x*length+n*b.y*width
		var left := _xyz(p+outer*.74,y+height*.87)
		var right := _xyz(p+next*.74,y+height*.87)
		_quad(_xyz(p+outer,y),_xyz(p+next,y),right,left,leaves.darkened(.039*(i%3)))
		st.set_normal(Vector3.UP)
		st.set_color(leaves.lightened(.057))
		st.add_vertex(left)
		st.add_vertex(right)
		st.add_vertex(_xyz(p,y+height))


# Stone apron between the curved entrance steps and the race fence.
# The slabs terminate below the outer rail. A radial seam closes the
# two directions without leaving a dirt wedge across the front door.
func _hotel_paving() -> void:
	for i in 39:
		var a:=Vector2.from_angle(PI*.5*i/39.)
		var b:=Vector2.from_angle(PI*.5*(i+1)/39.)
		var inside:=LisboaRunoff.HOTEL+a*25.5
		var end:=LisboaRunoff.HOTEL+b*25.5
		var r:=LisboaRunoff.RADII-Vector2(.023,.025)
		# In the service strip, step down to a continuous stone bed
		# beneath the barrier. No raised nosing crosses the shoulder.
		var edge_a:=LisboaRunoff.HOTEL+a*r
		var edge_b:=LisboaRunoff.HOTEL+b*r
		var p:=edge_a-a*(1.16*(1.-smoothstep(17.,22.,float(i))))
		var q:=edge_b-b*(1.16*(1.-smoothstep(17.,22.,float(i+1))))
		if i<22:
			_quad(_xyz(inside,3.235),_xyz(edge_a,3.235),_xyz(edge_b,3.235),_xyz(end,3.235),TRAVERTINE)
		_quad(_xyz(inside,3.545),_xyz(p,3.545),_xyz(q,3.545),_xyz(end,3.545),TRAVERTINE)
		_quad(_xyz(p,3.545),_xyz(p,1.85),_xyz(q,1.85),_xyz(q,3.545),BASALT)
		_beam(p-a*.24,q-b*.24,3.547,3.547,.17,.014,CHAMPAGNE)
		if i%4==0:
			_beam(inside,p-a*.41,3.546,3.546,.051,.013,BASALT)
