extends "res://tools/guia/street_mesh.gd"
## Hotel Presidente. Keep the original porte-cochère, podium and lobby up to
## the roof slab. The tower above it has its own street-aligned metre frame.
## All detail is baked into one indexed mesh. No work runs on the race thread.

const NAME := "president-hotel"
const SLAB := 22.15
const CAP := 79.90
const CROWN := 68.15
const BAY_COUNT := 11
const FLOORS := 16
# The bottom strip is hidden by the forward coping in both ground
# views. Keep two complete rows below the first principal transom.
const FIRST := 24.10
const PITCH := (CROWN-FIRST)/FLOORS
const RAILS := [2,5,8,11,14]
const ORIGIN := Vector2(-493.41625,-308.68)
const AXIS := Vector2(.99999139,-.00414957)
const OUT := Vector2(.00414957,.99999139)
const HALF := 19.24
const RIB := .81
const STEP := (2.*HALF-RIB)/BAY_COUNT
const ROOF_HALF := 19.7431
const SPANDREL := Color("443738")
const FIN := Color("c2a063",.63)
const LIP := Color("d5b270",.63)
const CLADDING := Color("b3955c",.63)
const PATINA := Color("8b713e",.63)
const SHADE := Color("594331")
const SEAL := Color("1d1a1b")
const PANE := [Color("312e31",.86), Color("383439",.86), Color("443d3b",.86),
		Color("3f3839",.86), Color("302c30",.86), Color("554b42",.86)]


func rebuild(library: MeshLibrary) -> bool:
	var hotel := library.find_item_by_name(NAME)
	if hotel < 0:
		return false
	var previous := library.get_item_mesh(hotel)
	if not previous or previous.get_surface_count()!=1:
		return false
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if not _keep_podium(previous.surface_get_arrays(0)):
		return false
	_windows()
	_service_walls()
	_crown()
	if writer.failed:
		return false
	st.index()
	var mesh := st.commit()
	if not mesh or mesh.get_surface_count()!=1:
		return false
	library.set_item_mesh(hotel,mesh)
	print("Presidente ",mesh.surface_get_array_len(0)," vertices, ",mesh.surface_get_array_index_len(0)/3," triangles")
	return true


func _keep_podium(arrays: Array) -> bool:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := 0
	var lids := 0
	st.set_uv(Vector2.ZERO)
	for j in range(0,indices.size(),3):
		var a := points[indices[j]]
		var b := points[indices[j+1]]
		var c := points[indices[j+2]]
		var low := minf(a.y,minf(b.y,c.y))
		var high := maxf(a.y,maxf(b.y,c.y))
		if high > SLAB+.001:
			# A new export that is not split at the roof requires review.
			if low < SLAB-.001:
				return false
			continue
		if low >= SLAB-.001:
			# The old piers also had underside caps touching this plane.
			if normals[indices[j]].y<.99:
				continue
			lids += 1
		for k in 3:
			var index := indices[j+k]
			st.set_color(colours[index])
			# On load Godot decodes 16-bit octahedral normals on the
			# lower edge of the bin. Re-encode from its centre to avoid
			# losing a bin on successive offline tower rebuilds.
			var oct := (normals[index].octahedron_encode()*65535.).round()
			var uv := ((oct+Vector2(.5,.5))/65535.).min(Vector2.ONE)
			st.set_normal(Vector3.octahedron_decode(uv))
			st.add_vertex(points[index])
		kept += 1
	# Fail closed on a different podium instead of splicing two buildings.
	return kept==9096 and lids==2


func _at(x: float,z: float) -> Vector2:
	return ORIGIN+AXIS*x+OUT*z


func _pt(x: float,y: float,z: float) -> Vector3:
	return _xyz(_at(x,z),y)


func _front(a: float,b: float,y: float,h: float,z: float,c: Color) -> void:
	_quad(_pt(a,y,z),_pt(a,h,z),_pt(b,h,z),_pt(b,y,z),c)


func _end(x: float,a: float,b: float,y: float,h: float,c: Color,side := 0.) -> void:
	# At the east end the street is at the left of the return.
	var east := side>0. if side else x>0.
	var start := b if east else a
	var stop := a if east else b
	_quad(_pt(x,y,start),_pt(x,h,start),_pt(x,h,stop),_pt(x,y,stop),c)


func _ledge(a: float,b: float,y: float,rear: float,front: float,c: Color) -> void:
	_quad(_pt(a,y,front),_pt(a,y,rear),_pt(b,y,rear),_pt(b,y,front),c)


func _band(a: float,b: float,y: float,h: float,rear: float,front: float,c: Color) -> void:
	_front(a,b,y,h,front,c)
	_ledge(a,b,h,rear,front,c.lightened(.058))
	_ledge(a,b,y,front,rear,c.darkened(.42))
	_end(a,rear,front,y,h,c.darkened(.17),-1.)
	_end(b,rear,front,y,h,c.darkened(.12),1.)


func _rib_centre(j: int) -> float:
	return -HALF+RIB*.5+j*STEP


func _glass(a: float,b: float,y: float,h: float,bay: int,row: int) -> void:
	# One set of room coordinates behind the bronze reveal. Curtains and
	# soft light stays attached to the room when the car turns.
	var colour: Color = PANE[posmod((bay*19+row*41+bay*row*7)^(bay+row*17),83)%PANE.size()]
	st.set_normal(_xyz(OUT,0.))
	for k: int in [0,1,2,0,2,3]:
		var right := k>=2
		var high := k==1 or k==2
		st.set_color(colour.darkened(.26) if high else colour)
		st.set_uv(Vector2(bay+int(right),FLOORS-row-int(high)))
		st.add_vertex(_pt(b if right else a,h if high else y,-1.393))


func _windows() -> void:
	_front(-HALF,HALF,SLAB,CROWN,-1.65,SPANDREL)
	_front(-HALF+.05,HALF-.05,SLAB,FIRST,-1.414,Color("3f3430"))
	_band(-HALF+.06,HALF-.06,FIRST-.32,FIRST+.29,-1.638,-1.04,FIN)
	# Narrow dark interim joints and five heavier gold transoms. These
	# are continuous behind the vertical piers, not one box per room.
	for j in range(1,FLOORS):
		var y := FIRST+j*PITCH
		if j in RAILS:
			_band(-HALF+.06,HALF-.06,y-.39,y+.39,-1.641,-1.012,FIN)
		else:
			_front(-HALF+.06,HALF-.06,y-.35,y+.33,-1.427,Color("52403b"))
			_front(-HALF+.06,HALF-.06,y-.075,y+.061,-1.415,Color("2a2223"))
	for j in BAY_COUNT+1:
		var x := _rib_centre(j)
		_band(x-RIB*.5,x+RIB*.5,SLAB,CROWN,-1.65,-.845,FIN)
		_front(x-RIB*.5,x-RIB*.5+.065,SLAB,CROWN,-.838,LIP)
		_front(x+RIB*.5-.071,x+RIB*.5,SLAB,CROWN,-.838,PATINA)
	for j in BAY_COUNT:
		var a := _rib_centre(j)+RIB*.5
		var b := _rib_centre(j+1)-RIB*.5
		for row in FLOORS:
			var y := FIRST+PITCH*row
			var lo := y+(.44 if row in RAILS else .36)
			var hi := y+PITCH-(.46 if row+1 in RAILS else .37)
			_front(a,b,lo-.051,hi+.052,-1.408,SEAL)
			_glass(a+.084,b-.085,lo+.062,hi-.151,j,row)
			# A small upper ventilator, a drawn curtain or a wider centre light.
			var sash := lerpf(a,b,.78 if (row+j*3)%7==0 else .21)
			_front(sash,sash+.074,lo,hi,-1.37,Color("30272a"))
			_ledge(a,b,lo,-1.396,-1.155,Color("6d5b4e"))


func _service_walls() -> void:
	# The return has a thin column of lights between the street front and
	# an offset service core, then much smaller punched stairwell windows.
	_front(HALF,-HALF,SLAB,74.62,-19.77,Color("584539"))
	for side: float in [-1.,1.]:
		var main := side*HALF
		var end := side*(HALF+1.33)
		var core := -8.43 if side<0. else -5.12
		_end(main,-19.77,-1.65,SLAB,CROWN,CLADDING)
		if side>0.:
			_end(side*(HALF+.018),core,-2.03,SLAB,CROWN,Color("322929"))
		else:
			_west_name(main,end,core)
		_end(end,-17.55,core,SLAB,CROWN,CLADDING)
		_front(minf(main,end),maxf(main,end),SLAB,CROWN,core,FIN)
		_front(maxf(main,end),minf(main,end),SLAB,CROWN,-17.55,PATINA)
		_ledge(minf(main,end),maxf(main,end),CROWN,-17.55,core,FIN)
		var x1 := side*(HALF-.03)
		var x2 := side*(HALF+1.6)
		_band(minf(x1,x2),maxf(x1,x2),CROWN,CROWN+.54,-17.91,core+.33,FIN)
		_front(maxf(x1,x2),minf(x1,x2),CROWN,CROWN+.54,-17.91,PATINA)
		for row in FLOORS:
			var y := FIRST+row*PITCH
			if side>0.:
				_end(side*(HALF+.042),-4.86,-2.26,y+.39,y+PITCH-.38,Color("353136"))
				_end(side*(HALF+.056),-4.66,-2.44,y+.49,y+PITCH-.57,Color("525156"))
				_end(side*(HALF+.071),-4.22,-4.14,y+.4,y+PITCH-.49,SEAL)
				_end(side*(HALF+.094),-5.11,-2.03,y,y+.38,FIN)
			else:
				_end(end-.036,-14.58,-12.03,y+.78,y+.92,PATINA)
				_end(end-.046,-14.58,-13.24,y+1.91,y+2.11,FIN)
			_end(end+side*.025,-12.03,-10.82,y+.86,y+2.12,SEAL)
			_end(end+side*.04,-11.91,-10.88,y+.94,y+1.99,Color("34383b"))
			_end(end+side*.09,-12.06,-10.8,y+.78,y+.88,FIN)
	for j in BAY_COUNT:
		var a := _rib_centre(j)+.56
		var b := _rib_centre(j+1)-.56
		for row in FLOORS:
			var y := FIRST+row*PITCH
			_front(b,a,y+.61,y+2.34,-19.80,Color("323840"))


# Arts Garden view looking east. This end has a blind writing panel
# between the stair core and the street. Only the east end has the
# continuous tall, dark window stack beside its punched stair lights.
func _west_name(main: float,end: float,core: float) -> void:
	var ink := Color("253b5b",.782)
	_end(main-.035,core,-1.72,SLAB,CROWN,Color("c09d61",.63))
	_end(main-.079,core+.27,core+.44,SLAB,CROWN,PATINA)
	_end(main-.083,-2.87,-2.66,SLAB,CROWN,FIN)
	_end(main-.057,-2.63,-1.83,SLAB,CROWN,SHADE)
	for row in FLOORS:
		var y := FIRST+row*PITCH
		_end(main-.091,-2.65,-1.72,y,y+.42,FIN)
	for z: float in [-16.71,-13.08,-10.43,core-.16]:
		_end(end-.064,z,z+.092,SLAB,CROWN,PATINA)
	for j in 4:
		_raised_letters(_at(main-.385,-5.52),-AXIS,61.00-j*3.43,2.45,2.51,.34,
			"總統酒店"[j],ink,600,Color("232834"))


# At the street corner the ends of the piers curve out to carry the roof.
# Use the same cross section for the shorter row of brackets on each end.
func _bracket(centre: Vector2,normal: Vector2) -> void:
	var u := Vector2(normal.y,-normal.x)*RIB*.5
	var back := centre-normal*.56
	var a := centre
	var y := 77.43
	for j in range(7):
		var theta := j*PI/12.
		var b := centre+normal*(.76 if normal.y>.9 else .35)*(1.-cos(theta))
		var h := 77.43+.98*sin(theta)
		if j==0:
			y=74.62
		_quad(_xyz(a-u,y),_xyz(b-u,h),_xyz(b+u,h),_xyz(a+u,y),FIN)
		_quad(_xyz(back-u,y),_xyz(back-u,h),_xyz(b-u,h),_xyz(a-u,y),PATINA)
		_quad(_xyz(a+u,y),_xyz(b+u,h),_xyz(back+u,h),_xyz(back+u,y),PATINA)
		a=b
		y=h


func _crown() -> void:
	# Recessed dark louvres are visible between curved concrete brackets.
	_front(-HALF,HALF,CROWN,74.62,-.86,CLADDING)
	_front(-HALF,HALF,74.62,78.41,-1.42,Color("362c22"))
	_front(HALF,-HALF,74.62,78.41,-19.77,SHADE)
	_ledge(-HALF,HALF,CROWN,-.86,-1.65,SHADE)
	_ledge(-HALF,HALF,74.62,-1.42,-.86,PATINA)
	for j in BAY_COUNT+1:
		var x := _rib_centre(j)
		_front(x-RIB*.5,x+RIB*.5,CROWN,74.62,-.823,FIN)
		_bracket(_at(x,-.82),OUT)
	for side: float in [-1.,1.]:
		_end(side*HALF,-19.77,-.86,CROWN,74.62,CLADDING)
		_end(side*(HALF-.50),-19.77,-1.42,74.62,78.41,Color("312820"))
		for j in 6:
			var z := -1.66-j*3.54
			_bracket(_at(side*HALF,z),side*AXIS)
	for j in 10:
		var h := 74.78+j*.284
		_quad(_pt(-HALF+.29,h,-1.02),_pt(-HALF+.29,h+.117,-1.23),
			_pt(HALF-.29,h+.117,-1.23),_pt(HALF-.29,h,-1.02),PATINA)
		for side: float in [-1.,1.]:
			_end(side*(HALF-.18),-19.46,-1.55,h,h+.119,PATINA)
	# A broad upper drip, a recessed shadow gap and a stepped lower lip.
	for edge: Array in [[78.41,78.96,19.61,-.032,-20.23,FIN],
			[78.96,79.43,19.35,-.24,-20.06,SHADE],
			[79.43,CAP,ROOF_HALF,0.,-20.6068,LIP]]:
		var width: float = edge[2]
		_band(-width,width,edge[0],edge[1],edge[4],edge[3],edge[5])
		_front(width,-width,edge[0],edge[1],edge[4],edge[5])
	_raised_letters(_at(0.,-.486),OUT,71.10,29.04,3.44,.375,"P R E S I D E N T",
		Color("243c61",.782),400,Color("17263a"))
