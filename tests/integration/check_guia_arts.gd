extends SceneTree
## Probe the packed meshes, independent of the tools that generate them.
## All positions are in course coordinates, distances in metres.
const UP := Vector3.UP
const SECTION := AABB(Vector3(-776.,1.,-480.),Vector3(316.,99.,402.))
var blocks: Array[TriangleMesh] = []
var bounds: Array[AABB] = []
var colours: Array[PackedColorArray] = []
var checks := 0
var failures := 0


func _expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",why)


func _read() -> void:
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	for id in lib.get_item_list():
		var mesh := lib.get_item_mesh(id)
		if not mesh.get_aabb().intersects(SECTION): continue
		var tints := PackedColorArray()
		for index in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(index)
			var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
			for j in range(0,faces.size(),3):
				tints.append(paint[faces[j]])
		blocks.append(mesh.generate_triangle_mesh())
		bounds.append(mesh.get_aabb().grow(.01))
		colours.append(tints)


func _cast(a: Vector3,b: Vector3) -> Dictionary:
	var first := {}
	var best := INF
	for i in blocks.size():
		if not bounds[i].has_point(a) and bounds[i].intersects_segment(a,b)==null:
			continue
		var hit := blocks[i].intersect_segment(a,b)
		if hit.is_empty(): continue
		var distance := a.distance_squared_to(hit.position)
		if distance<best:
			best=distance
			first=hit
			first.tint=colours[i][hit.face_index]
	return first


func _above(x: float,z: float,top := 105.) -> float:
	var hit := _cast(Vector3(x,top,z),Vector3(x,0.,z))
	return hit.position.y if not hit.is_empty() else -INF


func _heights() -> void:
	for p: Vector3 in [Vector3(-741.,7.62,-264.),Vector3(-691.,7.32,-265.9),
			Vector3(-638.,7.49,-267.),Vector3(-584.,7.49,-268.5),Vector3(-520.3,9.53,-264.1),
			Vector3(-552.,73.11,-363.),Vector3(-522.,68.30,-463.)]:
		var y := _above(p.x,p.z)
		print("Roof ",p.x,", ",p.z," = ",y)
		_expect(absf(y-p.y)<.04,"wrong foot or height "+str(p))
	var mid := _above(-745.25,-209.49)
	var wing := _above(-745.10,-203.58)
	print("Marquee centre and wing ",mid," ",wing)
	_expect(absf(mid-41.40)<.16 and wing>mid+1.38 and wing<=43.54,"marquee wings")
	for side: float in [-1.,1.]:
		var centre := Vector3(-745.25,18.,-209.49)
		var normal := Vector3(.99964,0.,-.02675)*side
		var face := _cast(centre+normal*7.,centre)
		_expect(not face.is_empty() and normal.dot(face.position-centre)>3.1,"missing second display face")


func _tower() -> void:
	for p: Vector3 in [Vector3(-628.354,81.42,-199.087),Vector3(-665.325,84.27,-147.685),
			Vector3(-714.966,95.03,-104.153)]:
		var y := _above(p.x,p.z)
		print("Lake tower ",p.x," ",y)
		_expect(absf(y-p.y)<.22,"curved roof profile "+str(p))
	# A vertical section gives eleven separate projecting bands on
	# both long elevations. Confirm that the other material is glass.
	for probe: Vector4 in [Vector4(-664.3478,-165.8036,-.7544,-.6564),
			Vector4(-652.0626,-145.2117,.7398,.6728)]:
		var n := Vector3(probe.z,0.,probe.w)
		var bands := 0
		var prior := false
		var glass := 0
		var gaps := 0
		for j in 608:
			var c := Vector3(probe.x,16.2+.1*j,probe.y)
			var hit := _cast(c+n,c-n*.36)
			if hit.is_empty():
				gaps+=1
				continue
			var front := n.dot(hit.position-c)>.108
			if front and not prior: bands+=1
			prior=front
			if absf(hit.tint.a*255.-174.)<.5: glass+=1
		print("Lake bands ",bands," copper ",glass," gaps ",gaps)
		_expect(bands==11 and glass>476 and gaps==0,"missing band, glazing or roof overlap")


func _stand() -> void:
	# Above the pedestrian end the roof is continuous. Below the rakers
	# the garden can be seen through the open support bays.
	for x: float in [-641.13,-610.52,-588.77,-560.17]:
		_expect(absf(_above(x,-280.3)-14.26)<.04,"roof coverage")
		_expect(_cast(Vector3(x,5.38,-274.),Vector3(x,5.38,-280.)).is_empty(),"solid back wall")
		for j in 12:
			var y := _above(x,-286.45+.75*j,12.1)
			_expect(absf(y-4.90-.477*j)<.035,"tread "+str(j)+" at "+str(x)+" got "+str(y))
	var y0 := _above(-555.82,-286.10)
	var y6 := _above(-553.62,-286.10)
	_expect(y0-y6>.83 and y0-y6<1.0,"upper flight does not descend")
	for x: float in [-554.8,-552.9,-549.4]:
		for j in 5:
			var p := Vector3(x,4.193+.192*j,-288.65)
			_expect(not _cast(p,p+Vector3.BACK*.96).is_empty(),"open guard at subway")
	for p: Vector2 in [Vector2(-673.,-270.8),Vector2(-624.,-272.83),Vector2(-565.,-273.94)]:
		_expect(absf(_above(p.x,p.y,3.22)-2.77)<.082,"broken park spine")


func _rooms() -> void:
	# An oblique player view sees the recesses between the Kam towers.
	var n := Vector3(.010,0.,.99995)
	var visible := 0
	for j in 8:
		var pos := Vector3(-542.3-(j+.5)*3.535,0.,-355.29+(j+.5)*.03535)
		var rooms := 0
		for h: float in [40.1,42.48,44.93,47.46,50.34,53.16,55.78,58.44,61.19,64.07]:
			var q := pos+UP*(2.41+h)
			var hit := _cast(q+n*2.,q-n*2.)
			if not hit.is_empty() and absf(hit.tint.a-.86)<.01 and absf(n.dot(q-hit.position)-1.06)<.075:
				rooms+=1
		if rooms==10: visible+=1
		print("Foshan bay ",j," windows ",rooms)
	_expect(visible==8,"Foshan bays, group heights or recesses")


# A horizontal clearance test at 45 cm misses a kerb just 9 cm
# above the track. Scan the park side including 85 cm beyond the
# rail. The barriers and the racing surface are separate meshes.
func _track_edge() -> void:
	var road: Array = JSON.parse_string(FileAccess.get_file_as_string("res://game/resources/guia.json")).samples
	var intrusions := 0
	var probes := 0
	var deepest := -INF
	var worst := Vector3.ZERO
	for i in range(836,922):
		var a: Array = road[i]
		var b: Array = road[i+1]
		var from := Vector3(a[0],a[1],a[2])
		var to := Vector3(b[0],b[1],b[2])
		var park := Vector3.UP.cross(to-from).normalized()
		for k in 8:
			var t := .125*k
			var mid := from.lerp(to,t)
			var rail := lerpf(a[3],b[3],t)
			for j in 37:
				var depth := .1*j-.85
				var at := mid+park*(rail-depth)
				var hit := _cast(at+UP*.448,at-UP*.02)
				probes+=1
				if hit.is_empty(): continue
				intrusions+=1
				if intrusions<=3: print("Edge ",2.*i+.25*k," ",hit.position," delta y ",hit.position.y-at.y)
				if depth>deepest:
					deepest=depth
					worst=hit.position
	print("Park edge ",intrusions," / ",probes)
	if intrusions: print("Deepest contact ",deepest," m at ",worst)
	_expect(intrusions==0 and probes==25456,"footpath or kerb enters circuit")


# The palm at the 206 m seam must disappear as a whole. Check the
# packed triangles, including leaf tips on the other side of the seam.
func _seam_palm() -> void:
	var palm := AABB(Vector3(-621.,3.,-215.),Vector3(8.,9.,8.))
	var lib := load("res://game/assets/models/trk15_district.res") as MeshLibrary
	var groups := 0
	for id in lib.get_item_list():
		var mesh := lib.get_item_mesh(id)
		if not mesh.get_aabb().intersects(palm): continue
		var leaves := 0
		var trunk := 0
		for index in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(index)
			var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for j in range(0,faces.size(),3):
				var k := faces[j]
				if not palm.has_point(points[k]): continue
				var tint := paint[k]
				if tint.g>tint.r and tint.g>tint.b: leaves+=1
				if tint.to_html(false) in ["75644b","837961"]: trunk+=1
		if not leaves and not trunk: continue
		groups+=1
		print("Seam palm ",id," leaves ",leaves," trunk ",trunk)
		_expect(leaves==300 and trunk==12,"split palm in district")
	_expect(groups==1,"missing or split palm at garden seam")


func _initialize() -> void:
	_read()
	_heights()
	_tower()
	_stand()
	_rooms()
	_track_edge()
	_seam_palm()
	print("Guia Arts ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
