extends "res://tools/guia/hill_mesh.gd"
## The two sides of Alameda Dr. Carlos d'Assumpção at Av. da Amizade.
## OSM ways 405596071 and 192180008 supply the envelope heights. Both
## are relative to the pavement here, not the lower terrain grid.
const GRANITE := Color("b7b5ae",.795)
const TILES := Color("6d706c",.795)
const PITCH := Color("404242")
const PORTLAND := Color("ddd7c7")
const LOUVRE := Color("32373b")
const INSET := Color("171e24")
const LAWN := Color("4d6636")
const MOSAIC := Color("494b4b")
const GATE_X := -187.075
const STATION := [Vector2(-164.25,-248.95),Vector2(-207.94,-248.84),Vector2(-208.05,-264.32),
	Vector2(-200.82,-264.34),Vector2(-200.85,-269.38),Vector2(-179.43,-269.44),
	Vector2(-179.45,-272.31),Vector2(-164.41,-272.35)]


func build(batch: SurfaceTool) -> void:
	st=batch
	var ground: float=writer.road[695][1]
	_alameda(ground)
	_ho_yin(ground)
	_substation(ground)


func _alameda(y: float) -> void:
	# Outer one-way lanes 206824237, 277227239 and 491210362. The race
	# barrier occupies the centre of the junction. Leave its apron clear.
	for x: float in [-148.,-226.9]:
		for side: float in [-1.,1.]:
			var a := Vector2(x,-296.5+side*9.64)
			var b := Vector2(x+side*.31,-296.5+side*69.)
			var curb := Vector2(-1.95 if x>-200. else 1.95,0)
			_beam(a,b,y-1.54,y-2.39,3.58,1.43,PITCH)
			_beam(a+curb,b+curb,y-1.5,y-2.35,.36,1.58,GRANITE)
			var line := curb*.82
			_beam(a+line,b+line,y-.091,y-.941,.11,.018,IVORY)
	# Tree rows 1040111653/4 stand on the verges between the footways.
	_box(Vector2(-187.22,-310.92),61.9,9.44,y-2.,y,PORTLAND)
	_box(Vector2(-187.22,-278.60),59.49,12.72,y-2.,y,PORTLAND)
	for z: float in [-306.9,-283.79]:
		for x: float in [-202.31,-172.35]:
			_box(Vector2(x,z),22.06,1.68,y-.32,y+.25,GRANITE)
			_hedge(Vector2(x,z),21.78,1.45,y+.25)
	# Facing pedestrian tunnel exits at the two ends of way 402081009.
	for x: float in [-215.79,-160.99]:
		var start := Vector2(x,-279.89)
		var finish := Vector2(x,-276.36)
		_box((start+finish)*.5,2.28,3.53,y+.012,y+.037,INSET)
		for side: float in [-1.,1.]:
			var edge := Vector2(side*1.18,0)
			_beam(start+edge,finish+edge,y,y,.28,.45,GRANITE)
			_rail(start+edge,finish+edge,y+.45,.61,1.3,IRON)
		_rail(start-Vector2(1.17,0),start+Vector2(1.17,0),y,1.06,.61,IRON)


func _ho_yin(y: float) -> void:
	# Public gate photograph, looking south through the centre opening.
	# Stone frame with a second lintel behind, open iron gates, two ramps
	# and stepped tiled cheeks. The daylight between the piers is real.
	var centre := Vector2(GATE_X,-315.55)
	var along := Vector2(1.,-.00312).normalized()
	var back := Vector2(along.y,-along.x)
	var rise := 6.1
	var inset := 2.41
	for depth: float in [.29,2.12]:
		var p := centre+depth*back
		_beam(p-along*23.96,p+along*23.96,y+rise-.53,y+rise-.53,.58,.53,GRANITE)
	for side: float in [-1.,1.]:
		var u := side*along
		for j in 11:
			var p := centre+u*(2.44+j*2.12)
			_beam(p,p+back*inset,y+rise-.69,y+rise-.69,.43,.18,TILES)
			_beam(p+back*.28,p+back*.87,y-.16,y-.16,.56,rise-.37,GRANITE)
			if j<3 or j==8:
				_beam(p+back*1.65,p+back*2.14,y,y,.49,rise-.5,GRANITE)
			if j==0 or j==10:
				continue
			var b := p-u*1.97
			if j<3:
				_rail(b+back*1.39,p+back*1.39,y+.28,2.44,.38,INSET)
			else:
				_beam(b+back*1.22,p+back*1.22,y-.08,y-.08,.24,2.21,TILES)
				_rail(b+back*1.22,p+back*1.22,y+2.13,1.94,.46,INSET)
		var open := centre+u*2.11
		_rail(open+back*.02,open+back*2.07,y,3.19,.27,INSET)
		var ramp := centre+u*3.48
		_beam(ramp-back*1.85,ramp+back*1.91,y-.24,y+.19,1.66,.26,GRANITE)
		# The two deeper public service wings are only at the ends of
		# the mapped U. An uninterrupted building would seal the gate.
		var wing := centre+u*21.12
		_beam(wing+back*.42,wing+back*5.69,y-.15,y-.15,5.61,3.86,TILES)
		_beam(wing+back*.36,wing+back*5.74,y+3.68,y+3.68,5.74,.21,GRANITE)
		for j in 3:
			var step_mid := centre+u*(6.95+j*3.89)
			var h := 3.87-.67*j
			_beam(step_mid+back*.78,step_mid+back*1.48,y,y,3.86,h,TILES)
			_hedge(step_mid+back*.95,3.79,.68,y+h)
		# Side entries 10796571010 and 10796571011 flank the plaza.
		var gate := Vector2(-216.37 if side<0. else -157.83,-327.06)
		for z: float in [-1.36,1.36]:
			_box(gate+Vector2(0,z),.58,.57,y-.12,y+3.48,GRANITE)
		_rail(gate+Vector2(0,-1.14),gate+Vector2(0,1.14),y,3.06,.26,IRON)
		var wall := Vector2(gate.x,-341.25)
		_beam(wall-Vector2(0,12.82),wall+Vector2(0,12.82),y-.27,y-.27,.51,1.23,TILES)
		_rail(wall-Vector2(0,12.82),wall+Vector2(0,12.82),y+.96,1.6,1.67,IRON)
		for j in 3:
			var p := Vector2(GATE_X+side*(7.12+j*5.35),-323.8-j%2*1.39)
			_palm(p,y,8.01+.85*sin(p.x),p.x)
		_palm(Vector2(gate.x-side*5.7,-335.6),y,9.83,side+2.)
	# Calçada bands line the principal walk, inside the public park.
	_box(Vector2(GATE_X,-337.55),58.45,44.04,y-2.,y-.04,LAWN)
	_box(Vector2(GATE_X,-336.23),16.28,36.59,y-.13,y+.012,PORTLAND)
	_box(Vector2(GATE_X,-327.06),58.53,2.08,y-.11,y+.026,PORTLAND)
	for j in 4:
		for k in 4:
			var mid := Vector2(GATE_X+(k-1.5)*4.,-318.19-j*3.86)
			for t in 7:
				var a := Vector2.from_angle(t*PI/7.)
				var b := Vector2.from_angle((t+1)*PI/7.)
				_quad(_xyz(mid-a*1.99,y+.045),_xyz(mid-b*1.99,y+.045),_xyz(mid-b*1.57,y+.045),_xyz(mid-a*1.57,y+.045),MOSAIC)
	_stage(Vector2(-187.22,-352.54),y)


func _stage(p: Vector2,y: float) -> void:
	# Semicircular path 405596072, in situ 56 m behind the race. The
	# current sculpture garden has four stone uprights and twin poles.
	for i in 5:
		var r := 8.1-i*.43
		var h := y+.16*(i+1)
		var ring := PackedVector2Array()
		for j in 17:
			ring.append(p+Vector2.from_angle(-PI*j/16.)*r)
		ring.reverse()
		writer._block(st,ring,h-.22,h,GRANITE)
	for side: float in [-1.,1.]:
		for d: float in [3.57,5.67]:
			_box(p+Vector2(side*d,-(5.91-d*.7)),.79,.76,y+.67,y+5.14,TILES)
		_post(p+Vector2(side*.99,-4.29),y+.64,y+9.73,.072,METAL)


func _substation(y: float) -> void:
	# NAPE SS. A three-step footprint with deep metal brise-soleil around
	# the corner, not an apartment facade. The garden south of this
	# plant and its distant pond are occluded from Av. da Amizade.
	var top := y+13.4
	var ring := PackedVector2Array(STATION)
	writer._block(st,ring,y-2.,top,PORTLAND)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		_rib(a,b,y-.31,y+2.53,.068,TILES)
		_rib(a,b,y+2.49,y+2.65,.11,LOUVRE)
		_rib(a,b,top-.24,top,.16,PORTLAND)
		if i==4 or i==6:
			var count := 4 if i==4 else 3
			var w := a.distance_to(b)/count
			for j in count:
				var start := a+u*(j*w+.34)
				var end := start+u*(w-.68)
				var base := y+.4 if j==count-1 else y+1.94
				_rib(start,end,base,top-2.65,.15,INSET)
				for k in 6:
					var h := lerpf(base,top-2.65,k/6.)
					_rib(start,end,h+.053,lerpf(base,top-2.65,(k+1)/6.),.22,LOUVRE)
				var p := start+u*(w*.5-.34)
				_rib(p-u*.046,p+u*.046,base,top-2.65,.28,INSET)
			# Slatted shade projects from the roof. White masonry reveals
			# remain visible between bays, including through the gateway.
			_rib(a,b,top-2.34,top-.39,.09,TILES)
			for j in 9:
				var h := top-2.27+.23*j
				_rib(a,b,h,h+.093,.31,LOUVRE)
			for j in count+1:
				var p := a.lerp(b,float(j)/count)
				_post(p+n*.72,y,top-.21,.127,LOUVRE)
				_beam(p,p+n*1.42,top-.27,top-.27,.13,.17,LOUVRE)
			for j in 5:
				var v := n*(.23+j*.29)
				_beam(a+v,b+v,top-.081,top-.081,.083,.081,LOUVRE)
		elif i==7 or i==1:
			for j in 5:
				var p := a.lerp(b,(j+1)/6.)
				_rib(p-u*.26,p+u*.26,top-2.14,top-1.33,.09,INSET)
			_rib(a,b,y+6.55,y+6.69,.085,LOUVRE)
	# The red pedestrian strip follows the side of the utility building.
	_box(Vector2(-186.25,-259.14),50.56,26.33,y-1.98,y-.06,Color("955c48"))
	_box(Vector2(-190.18,-271.04),21.36,3.29,y-.09,y+.016,PORTLAND)
	for i in 8:
		var x := -176.35-i*3.54
		_box(Vector2(x,-275.73),2.93,1.1,y,y+.33,GRANITE)
		_hedge(Vector2(x,-275.73),2.81,.96,y+.33)


func _hedge(p: Vector2,length: float,width: float,y: float) -> void:
	var count := ceili(length/1.2)
	var w := length/count
	for j in count:
		var a := p+Vector2(w*j-length*.5,0)
		var b := a+Vector2(w,0)
		var h := .51+.11*sin(a.x*2.76)
		var green := Color("284423").lerp(Color("758c38"),.34+.26*cos(a.x*2.5))
		var crown := Vector2(0.,width*.42)
		for side: float in [-1.,1.]:
			var off := Vector2(.0,side*width*.5)
			var v := _xyz(a+off*.84,y+h)
			var u := _xyz(b+off*.84,y+h)
			if side<0.:
				_quad(_xyz(a+off,y),_xyz(b+off,y),u,v,green)
			else:
				_quad(_xyz(b+off,y),_xyz(a+off,y),v,u,green)
		_quad(_xyz(a-crown,y+h),_xyz(b-crown,y+h),_xyz(b+crown,y+h),_xyz(a+crown,y+h),green.lightened(.056))


func _palm(p: Vector2,y: float,h: float,seed_id: float) -> void:
	# A folded frond costs two strips. Keep the long, downward outline
	# behind the lintel without reusing a hotel's close-up palm mesh.
	var foot := _xyz(p,y-.17)
	var tip := _xyz(p+Vector2.from_angle(seed_id)*.43,y+h)
	var bend := foot.lerp(tip,.65)
	writer._tube(st,foot,bend,.25,Color("75644b"))
	writer._tube(st,bend,tip,.177,Color("837961"))
	for j in 15:
		var angle := j*2.4+seed_id
		var u := Vector3(sin(angle),0,cos(angle))
		var v := Vector3(u.z,0.,-u.x)
		var reach := 3.54-j*.105
		var rise := -.99+.23*j
		var tone := Color("1e3723").lerp(Color("809947"),.055*j)
		var prev := tip
		var before := .038
		for k in range(1,6):
			var t := k/5.
			var at := tip+u*reach*t+Vector3.UP*(rise*t+4.5*t*(1.-t))
			var width := .048+.54*sin(t*PI)
			for side: float in [-1.,1.]:
				var fold := v*side-Vector3.UP*.82+u*.36
				var l := prev+fold*before
				var r := at+fold*width
				if side<0.:
					_quad(prev,at,r,l,tone)
				else:
					_quad(at,prev,l,r,tone.darkened(.16))
			prev=at
			before=width
