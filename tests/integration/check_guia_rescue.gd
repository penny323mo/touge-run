extends "res://tests/integration/check_guia_arts.gd"
## Test shipped district faces against the route, not the mesh generators.
## All dimensions refer to course coordinates. These are reconstruction targets.
const DECK := 3.57
const FIRST := 874
const END := 944
var road: Array = []
var ground: Array[TriangleMesh] = []


func _grade(point: Vector3) -> float:
	for terrain in ground:
		var hit := terrain.intersect_segment(Vector3(point.x,5.,point.z),Vector3(point.x,0.,point.z))
		if not hit.is_empty():
			return hit.position.y
	return -INF


func _compound() -> void:
	var land := load("res://game/assets/models/trk15_terrain.res") as MeshLibrary
	for id in land.get_item_list():
		var mesh := land.get_item_mesh(id)
		if mesh.get_aabb().intersects(SECTION):
			ground.append(mesh.generate_triangle_mesh())
	var trees := load("res://game/assets/models/trk15_woods.res")
	var anchors: PackedFloat32Array = trees.get("transforms")
	var apron := PackedVector2Array([Vector2(-642.22,-308.80),Vector2(-641.27,-309.07),
		Vector2(-639.70,-308.63),Vector2(-624.85,-308.50),Vector2(-619.85,-308.50),
		Vector2(-619.85,-303.22),Vector2(-633.75,-303.22),Vector2(-638.65,-303.98),
		Vector2(-642.22,-305.93)])
	var encroach := 0
	for i in range(9,anchors.size(),12):
		var p := Vector2(anchors[i],anchors[i+2])
		if Geometry2D.is_point_in_polygon(p,apron): encroach+=1
	_expect(anchors.size()>12000 and encroach==0,"tree in the recovery bay")
	for x: float in [-629.60,-638.20]:
		var y := _grade(Vector3(x,0.,-306.))
		_expect(y>2.05 and y<DECK,"slab unsupported or buried")
	for k in 6:
		var level := _above(-624.85+k*.97,-306.31,DECK+.08)
		_expect(absf(level-(DECK-.97*.252*k))<.021,"access ramp "+str(k))
	var end := _grade(Vector3(-619.85,0.,-306.31))
	_expect(end>=2.31 and end<2.52,"ramp misses the ground")
	var centre := Vector3(-612.,DECK,-305.8)
	var face := Vector3(-.62,0.,.785).normalized()
	for s: float in [-1.,1.]:
		var foot := centre+UP.cross(face)*2.42*s
		var base := _cast(foot-UP*1.83,foot-UP)
		_expect(not base.is_empty() and absf(base.position.y-2.04)<.025
				and _grade(foot)>base.position.y,"display foot "+str(s))
		var panel := centre+UP*4.52
		var surface := _cast(panel+face*s*.58,panel)
		_expect(not surface.is_empty() and absf(surface.position.distance_to(panel)-.15)<.04,
				"missing face or back of display")


# A vertical ray through the tyre alone cannot distinguish an unsupported
# vehicle from its deck. Probe adjacent concrete and slice the contact patch
# horizontally just above and below the joint.
func _patch(at: Vector3,inward: Vector3,forward: Vector3,jack: bool,label: String) -> void:
	var next := at+inward*.36
	var a := at+forward*.47
	var top := _cast(a+UP*.016,at+UP*.016)
	var bottom := _cast(a-UP*.016,at-UP*.016)
	var extent := .27 if jack else .21
	_expect(absf(_above(next.x,next.z,DECK+.04)-DECK)<.014
			and not top.is_empty() and bottom.is_empty()
			and absf(top.position.distance_to(at)-forward.length()*extent)<.036,
			label+" contact at "+str(at))


func _carrier(origin: Vector3,along: Vector3,unit: float,reach: float,label: String) -> void:
	var f := along.normalized()*unit
	var r := UP.cross(f)
	for s: float in [-1.,1.]:
		for t: float in [-1.,1.]:
			_patch(origin+f*2.14*t+r*s,-r*s,f*t,false,label+" tyre")
			_patch(origin+f*3.30*t+r*s*reach,-r*s,f*t,true,label+" jack")
	var window := origin+f*1.14+UP*2.95*unit
	var glass := _cast(window+r*1.8,window+r*.6)
	_expect(not glass.is_empty() and absf(glass.tint.a-.95)<.01
			and absf(glass.position.distance_to(window)-1.305*unit)<.035,label+" cab glazing")


func _boom(tip: Vector3,hook: Vector3,samples: Array[Vector3],normal: Vector3,label: String) -> void:
	var top := _above(tip.x,tip.z)
	print(label," head ",top," m, hook centre ",hook)
	_expect(absf(top-tip.y)<.054,label+" head")
	var last := 1.
	for p in samples:
		var a := _cast(p+normal,p)
		var b := _cast(p-normal,p)
		var width: float = 0. if a.is_empty() or b.is_empty() else a.position.distance_to(b.position)
		_expect(width>.29 and width<last-.065,label+" boom width "+str(width)+" at "+str(p))
		last=width
	var pulley := _cast(hook+normal*.4,hook)
	_expect(not pulley.is_empty() and absf(pulley.position.distance_to(hook)-.18)<.038
			and _cast(hook-UP*.83,hook-UP*2.7).is_empty(),label+" suspended hook")


func _front() -> void:
	for i in 12:
		var x := -643.+7.*i
		var gold := 0
		var stripes := 0
		for k in 28:
			var p := Vector3(x+1.395+.195*k,4.09,-287.22)
			var panel := _cast(p,p+Vector3.BACK*.2)
			if panel.is_empty(): continue
			# Include the folded ochre tape, alongside the two yellows.
			if panel.tint.r>.75 and panel.tint.g>.5 and panel.tint.b<.33: gold+=1
			if panel.tint.r<.2 and panel.tint.b<.30: stripes+=1
		_expect(gold>=12 and stripes>=3 and gold+stripes>=26,"canvas bay "+str(i+1))
		if i%3==0:
			var gap := Vector3(x+.64,4.22,-287.24)
			_expect(_cast(gap,gap+Vector3.BACK*.215).is_empty(),"blocked aisle "+str(i+1))
	for x: float in [-635.92,-628.92,-614.92,-601.31,-586.92,-565.92,-559.31]:
		var foot := _above(x,-287.55,3.64)
		var chord := Vector3(x+.013,3.5,-287.65)
		_expect(absf(foot-3.47)<.02 and not _cast(chord+UP*4.5+Vector3.FORWARD*.15,
				chord+UP*4.5+Vector3.BACK*.15).is_empty(),"mast at "+str(x))
	for step in 4:
		var y := _above(-644.19+step*.34,-288.17,3.6)
		_expect(absf(y-2.568-step*.163)<.02,"service stair "+str(step))
	var gaps := 0
	for k in 85:
		if absf(_above(-642.86+.994*k,-288.17,3.6)-3.22)>.02: gaps+=1
	_expect(gaps==0,"service walkway, "+str(gaps)+" missing samples")
	# Follow the course centre, sampling both corners and the middle of
	# the enlarged 50 m marker. Runtime fence wires aren't district faces.
	var blocked := 0
	for i in [845,859,869,877,887]:
		var point: Array = road[i]
		var eye := Vector3(point[0]+5.8,point[1]+2.18,point[2])
		for z: float in [-289.54,-288.35,-287.16]:
			for y: float in [6.97,8.59]:
				if not _cast(eye,Vector3(-582.97,y,z)).is_empty(): blocked+=1
	_expect(blocked==0,"50 m sign, "+str(blocked)+" blocked lines")


func _edge(i: int,side: float,margin: float) -> Vector3:
	var p: Array = road[i]
	var normal := Vector3(cos(p[4]),0.,-sin(p[4]))
	var extension:=LisboaRunoff.hotel_verge(i) if side<0. else 0.
	return Vector3(p[0],p[1],p[2])+normal*side*(p[3]+extension+margin)


# Clip triangles, including vertical and very thin ones, rather than
# sampling the road at intervals which can miss guy wires and apron edges.
func _overlap(face: PackedVector3Array,planes: Array) -> bool:
	for plane: Plane in planes:
		face=Geometry3D.clip_polygon(face,plane)
		if face.is_empty(): return false
	return true


# Street architecture must remain outside the full service margin.
# Cloth attached directly to the wire (0.16 m behind the wall) must
# clear the actual crash wall too. Clip every triangle in both cases.
func _sweep(attached: bool) -> void:
	var margin:=.06 if attached else .85
	var slabs: Array[AABB] = []
	var prisms: Array[Array] = []
	var control := 0
	for i in range(FIRST,END):
		var rim := PackedVector3Array([_edge(i,-1.,margin),_edge(i,1.,margin),_edge(i+1,1.,margin),_edge(i+1,-1.,margin)])
		var mid := (rim[0]+rim[1]+rim[2]+rim[3])*.25
		var low := minf(rim[0].y,rim[2].y)-.22
		var box := AABB(Vector3(mid.x,low,mid.z),UP*(26.5-low))
		var cuts := [Plane(Vector3.DOWN,-low),Plane(UP,26.5)]
		for j in 4:
			var p := rim[j]
			var n := UP.cross(rim[(j+1)%4]-p).normalized()
			if n.dot(mid-p)>0.: n=-n
			cuts.append(Plane(n,p))
			box=box.expand(p)
		slabs.append(box)
		prisms.append(cuts)
		var extension := (rim[0]-rim[1])*.2
		var a := rim[0]+extension
		var b := rim[1]-extension
		var inside := (rim[2]-rim[1])*.6
		var across := PackedVector3Array([a+inside,b+inside,a+inside+UP*.012])
		var high := PackedVector3Array([a+inside+UP*20.,b+inside+UP*20.,a+inside+UP*20.012])
		var out := PackedVector3Array([a,a+inside,a+UP*.7])
		if _overlap(across,cuts) and _overlap(high,cuts) and not _overlap(out,cuts):
			control+=1
	var region := slabs[0]
	for slab in slabs: region=region.merge(slab)
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var near := 0
	var clipped := 0
	var overlaps := 0
	# The old subway landing is 6 cm below the road surface. Only its
	# buried side and top faces may enter the lower part of the buffer.
	var landing := AABB(Vector3(-558.49,1.93,-288.96),Vector3(2.50,1.42,5.72))
	var below := 0
	for id in lib.get_item_list():
		if (lib.get_item_name(id)=="GuiaBanners1")!=attached: continue
		var mesh := lib.get_item_mesh(id)
		if not region.intersects(mesh.get_aabb()): continue
		var points := mesh.get_faces()
		for j in range(0,points.size(),3):
			var span := AABB(points[j],Vector3.ZERO).expand(points[j+1]).expand(points[j+2]).grow(.0002)
			if not region.intersects(span): continue
			near+=1
			for k in slabs.size():
				if not slabs[k].intersects(span): continue
				clipped+=1
				if not _overlap(points.slice(j,j+3),prisms[k]): continue
				if not attached and landing.encloses(span) and span.end.y<slabs[k].position.y+.18:
					below+=1
					break
				overlaps+=1
				if overlaps<=3: print("District intrusion ",lib.get_item_name(id)," ",FIRST+k," ",points.slice(j,j+3))
				break
	print("Lisboa corridor ",margin," m, ",slabs.size()," strips, ",control," controls, ",near," nearby faces, ",
			clipped," face-strip clips, ",below," buried landing faces, ",overlaps," intruding faces")
	_expect(near>1000 and clipped>0 and control==END-FIRST and below<=7 and overlaps==0,"raceway panel at wall" if attached else "race road or 85 cm rail margin")


func _initialize() -> void:
	road=JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/guia.json")).samples
	_read()
	_compound()
	_carrier(Vector3(-629.60,DECK,-305.72),Vector3.LEFT,1.,1.88,"Violet")
	_carrier(Vector3(-638.20,DECK,-306.55),Vector3(-1.,0.,-.27),.855,1.50,"Yellow")
	_boom(Vector3(-636.127,25.133,-306.09),Vector3(-636.348,20.408,-306.09),[
		Vector3(-629.743,10.244,-306.09),Vector3(-631.861,15.352,-306.09),
		Vector3(-633.525,19.366,-306.09),Vector3(-635.114,23.197,-306.09)],Vector3.BACK,"Violet")
	_boom(Vector3(-643.301,20.65,-308.255),Vector3(-643.483,16.909,-308.304),[
		Vector3(-638.195,9.006,-306.876),Vector3(-639.886,12.996,-307.333),
		Vector3(-641.214,16.130,-307.692),Vector3(-642.482,19.122,-308.034)],
		Vector3(-.27,0.,1.).normalized(),"Yellow")
	_front()
	_sweep(false)
	_sweep(true)
	print("Guia Rescue ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
