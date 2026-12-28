extends SceneTree
## Godot conversion. Supply GUIA_SCRATCH containing the outputs of compile.py and landmarks.mjs.
const PREFIX := "res://game/assets/models/trk15_"
var scratch := OS.get_environment("GUIA_SCRATCH") + "/"
var failed := false
var road: Array
var detailed_faces := 0


func read(name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(scratch + name + ".json"))


func save_data(data: Resource, key: String) -> void:
	if ResourceSaver.save(data, PREFIX + key + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
		failed = true


func _initialize() -> void:
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://web/guia.json"))
	road = src.samples
	if "--district-only" in OS.get_cmdline_user_args():
		_district(src.lots)
		var old := load(PREFIX + "woods.res") as TreeField
		_clear_frontage(old)
		quit(1 if failed else 0)
		return
	if not FileAccess.file_exists(scratch + "landmarks.json"):
		push_error("Set GUIA_SCRATCH to the bake workspace")
		quit(1)
		return
	_terrain(read("ground"))
	var plan := Image.create_from_data(3500, 2800, false, Image.FORMAT_RGB8, FileAccess.get_file_as_bytes(scratch + "plan.raw"))
	plan.resize(2048, 1638, Image.INTERPOLATE_BILINEAR)
	save_data(plan, "plan")
	_district(src.lots)
	_landmarks(read("landmarks"))
	var trees := TreeField.new()
	for t: Array in read("woods"):
		var basis := Basis(Vector3.UP, t[4]).scaled_local(Vector3(t[5], 1, t[5]) * t[3])
		for column: Vector3 in [basis.x, basis.y, basis.z, Vector3(t[0], t[1], t[2])]:
			trees.transforms.append_array([column.x, column.y, column.z])
		trees.colors.append(Color(0.79 + 0.16 * t[5], 0.93, 0.8))
	_clear_frontage(trees)
	for key: String in ["day", "dawn", "dusk"]:
		var bytes := FileAccess.get_file_as_bytes(scratch + key + ".raw")
		var image := Image.create_from_data(RoadSun.width_for(src.length), 1024, false, Image.FORMAT_R8, bytes)
		save_data(image, "sun_" + key)
	print("Guia bake: ", src.lots.size(), " lots, ", trees.instance_count(), " trees")
	quit(1 if failed else 0)


func _terrain(grid: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: int = grid.y[0].size()
	for j in grid.y.size():
		for i in cols:
			st.set_color(Color(0.62, 0.62, 0.62, grid.green[j][i]))
			st.add_vertex(Vector3(grid.x + i * grid.step, grid.y[j][i], grid.z + j * grid.step))
			if i == 0 or j == 0:
				continue
			var b: int = j * cols + i
			for idx: int in [b - cols - 1, b - cols, b, b - cols - 1, b, b - 1]:
				st.add_index(idx)
	st.generate_normals()
	save_data(st.commit(), "terrain")


func _landmarks(models: Array) -> void:
	var library := MeshLibrary.new()
	for model: Dictionary in models:
		var mesh := ArrayMesh.new()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedFloat32Array(model.p).to_byte_array().to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = PackedFloat32Array(model.n).to_byte_array().to_vector3_array()
		arrays[Mesh.ARRAY_COLOR] = PackedFloat32Array(model.colors).to_byte_array().to_color_array()
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(model.faces)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		library.set_item_mesh(id, mesh)
		library.set_item_name(id, model.mod)
	save_data(library, "landmarks")


func _district(lots: Array) -> void:
	var cells := {}
	for lot: Array in lots:
		var ring := PackedVector2Array()
		var centre := Vector2.ZERO
		for v: Array in lot[4]:
			var point := Vector2(v[0], v[1])
			ring.append(point)
			centre += point
		centre /= ring.size()
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var key := Vector2i((centre / 206.0).floor())
		if not cells.has(key):
			var batch := SurfaceTool.new()
			batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			cells[key] = batch
		var st: SurfaceTool = cells[key]
		var seed_id := int(lot[0])
		var base: float = lot[1]
		var h: float = lot[2]
		if seed_id == 330914496:
			_trade_centre(st,ring,base+h)
			continue
		if seed_id == 405237227:
			_school(st,ring,base+h)
			continue
		if seed_id == 205784414:
			_lisboa(st,ring,base+h)
			continue
		if seed_id == 347053149:
			_hill(st,ring,base+h)
			continue
		if seed_id == 330083734:
			_museum(st)
			_post_tower(st)
		if seed_id == 1284366901 or seed_id == 1284366902:
			_mong_son(st,ring,base+h)
			continue
		if seed_id in [347303891, 1316564371, 330666096]:
			_melco(st, ring, seed_id, base, h)
			continue
		var tint := [Color("d4c7b2"), Color("97b2b2"), Color("ded9cd"), Color("b7ada2"), Color("c2c6cc"), Color("ddbda7")][seed_id % 6] as Color
		tint.a = (0.24 if seed_id % 2 == 0 else 0.54) if h > 33 else 0.77
		var split := h > 21 and seed_id % 3 != 0
		var podium := minf(h * 0.32, 12.0)
		var top := ring.duplicate()
		if split:
			_block(st, ring, base - 13.0, base + podium, Color(tint.r, tint.g, tint.b, 0.77))
			for i in ring.size():
				top[i] = ring[i].lerp(centre, 0.105)
		_block(st, top, base + podium if split else base - 13.0, base + h, tint)
		if h > 14:
			var ledge := top.duplicate()
			for i in top.size():
				ledge[i] += (top[i] - centre).normalized() * 0.24
			_block(st, ledge, base + h - 0.52, base + h + 0.23, Color(0.78, 0.76, 0.72, 1))
	# Shoreline segments have their own bounds so the stand and the
	# promenade still cull independently on the opposite side of the lap.
	for k in 4:
		var shore := SurfaceTool.new()
		shore.begin(Mesh.PRIMITIVE_TRIANGLES)
		_waterfront(shore,k)
		cells[Vector2i(100,k)] = shore
	var library := MeshLibrary.new()
	for st: SurfaceTool in cells.values():
		var id := library.get_last_unused_item_id()
		library.create_item(id)
		st.index()
		library.set_item_mesh(id, st.commit())
	save_data(library, "district")


func _block(st: SurfaceTool, ring: PackedVector2Array, lo: float, hi: float, tint: Color) -> void:
	st.set_color(tint)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1) % ring.size()]
		var w := a.distance_to(b)
		st.set_normal(Vector3(b.y - a.y, 0, a.x - b.x).normalized())
		for side: int in [0, 1, 2, 2, 1, 3]:
			var p := a if side % 2 == 0 else b
			var y := hi if side >= 2 else lo
			st.set_uv(Vector2(0.0 if side % 2 == 0 else w, hi - y))
			st.add_vertex(Vector3(p.x, y, p.y))
	st.set_normal(Vector3.UP)
	st.set_color(Color(0.5, 0.52, 0.54))
	for idx in Geometry2D.triangulate_polygon(ring):
		st.set_uv(ring[idx])
		st.add_vertex(Vector3(ring[idx].x, hi, ring[idx].y))
# Five visible sides of a sill or pier, batched into the existing block mesh.
func _rib(st: SurfaceTool, a: Vector2, b: Vector2, n: Vector2, lo: float, hi: float, depth: float, tint: Color) -> void:
	var corners := [a, b, b+n*depth, a+n*depth]
	var verts := PackedVector3Array()
	for y: float in [lo, hi]:
		for q: Vector2 in corners:
			verts.append(Vector3(q.x, y, q.y))
	st.set_uv(Vector2.ZERO)
	for quad: Array in [[3,2,6,7], [0,3,7,4], [2,1,5,6], [7,6,5,4], [0,1,2,3]]:
		var face := (verts[quad[1]]-verts[quad[0]]).cross(verts[quad[2]]-verts[quad[0]]).normalized()
		st.set_normal(-face)
		st.set_color(tint.darkened(.47) if face.y > .5 else tint)
		for k: int in [0,1,2,0,2,3]:
			st.add_vertex(verts[quad[k]])


# Trackside elevations from the FIA Macau 2024 and 2023 hairpin views.
# These overlapping OSM ways describe the tower and its lower podium.
# Keep a single shell at each height instead of rendering coplanar walls.
func _melco(st: SurfaceTool, ring: PackedVector2Array, id: int, base: float, h: float) -> void:
	var cem := id == 1316564371
	var works := id == 347303891
	var concrete := Color("c9c7bf")
	var glazing := Color("233540")
	var copper := Color("885032")
	if id == 330666096:
		_block(st, ring, base - 13, base + h, Color("969890"))
		return
	var bottom := 22.01 if cem else base - 13
	var roof := base + h
	_block(st, ring, bottom, roof, Color("47545a") if works else glazing)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := (b-a).normalized()
		var n := Vector2(u.y, -u.x)
		var w := a.distance_to(b)
		if w < .3:
			continue
		detailed_faces += 1
		if works:
			# Cheong Long Industrial Building. Loading bays, deep brick
			# piers, grouped steel windows and individual compressor brackets.
			_rib(st,a,b,n,base-12,19.1,.26,Color("686a65"))
			if w > 22.0 and n.y < -.45:
				_works_name(st,a,b,n)
			var bays := maxi(1,roundi(w/5.9))
			for j in bays:
				var start := a + u*(w*j/bays)
				var end := a + u*(w*(j+1)/bays)
				_rib(st,start,start+u*.51,n,19.1,roof,.66,copper)
				if w < 2.0:
					continue
				_rib(st,start+u*.54,end,n,19.2,23.2,.08,Color("282924"))
				for k in range(1,6):
					var post := start.lerp(end,k/6.0)
					_rib(st,post,post+u*.076,n,23.3,roof,.14,Color("303537"))
				for level in range(8):
					var sill := 23.25 + level * 3.64
					_rib(st,start+u*.5,end,n,sill,sill+1.38,.38,concrete)
					_rib(st,start+u*.5,end,n,sill+1.34,sill+1.45,.52,Color("9d9990"))
					if w > 5.0 and level > 0 and (level+j*3)%5 != 1:
						var ac := start+u*(1.0+float((level+2*j)%3)*.93)
						_rib(st,ac,ac+u*.88,n,sill+.45,sill+1.11,.79,Color("d0cdbb"))
						_rib(st,ac+u*.08,ac+u*.62,n,sill+.54,sill+1.02,.81,Color("646e6e"))
			_rib(st,a,b,n,roof-.65,roof,.57,concrete)
		elif cem:
			# CEM headquarters, photographed continuous white spandrels,
			# black window reveals, recessed paired mullions and a deep crown.
			_rib(st,a,b,n,roof-6.2,roof,.49,Color("d6d7d5"))
			for level in 15:
				var y := bottom+level*3.74
				_rib(st,a,b,n,y,y+1.26,.47,Color("e4e5e2"))
				_rib(st,a,b,n,y+1.26,y+1.42,.32,Color("171d25"))
			var panes := maxi(1,roundi(w/1.37))
			for j in range(1,panes):
				var v := a.lerp(b,float(j)/panes)
				_rib(st,v,v+u*(.21 if j%5==0 else .074),n,bottom,roof-6.2,.22,Color("19212b"))
	if works:
		_carpark(st)
		_markings(st)


func _carpark(st: SurfaceTool) -> void:
	# Rounded parking corner visible past Cheong Long. The uncut outline
	# of way 330666100 intersects the race rail at 4522 m. Keep the
	# podium inside the block and clear the narrowest street-side corner.
	var arc := PackedVector2Array([Vector2(793,-1386),Vector2(796,-1390),Vector2(799,-1393),Vector2(802,-1393.6),Vector2(805,-1393),Vector2(808,-1391.5),Vector2(812,-1391),Vector2(816,-1393),Vector2(823,-1388),Vector2(822,-1382),Vector2(804,-1374)])
	if Geometry2D.is_polygon_clockwise(arc):
		arc.reverse()
	_block(st,arc,9,84.3,Color("2f2a26"))
	for i in arc.size():
		var a := arc[i]
		var b := arc[(i+1)%arc.size()]
		var u := (b-a).normalized()
		var n := Vector2(u.y,-u.x)
		_rib(st,a,b,n,10,24.7,.34,Color("784329"))
		for j in 6:
			var y := 24.7 + 3.12*j
			_rib(st,a,b,n,y,y+1.73,.39,Color("965a35"))
		_rib(st,a,a+u*.32,n,20,43.5,.51,Color("d5c8ad"))
		for j in 13:
			var y := 43.42+3.13*j
			_rib(st,a,b,n,y,y+1.43,.64,Color("e4d6bf"))


func _markings(st: SurfaceTool) -> void:
	# The yellow paint follows the tip of the central barrier. Start the
	# line on the approach, curve inside the bend, taper into the exit.
	for i in range(2255,2309):
		var row := PackedVector3Array()
		for k in [i,i+1]:
			var v: Array = road[k]
			var x := 1.94 + .85 * smoothstep(2278,2296,k)
			for off in [-.076,.076]:
				row.append(Vector3(v[0]+cos(v[4])*(x+off),v[1]+.025,v[2]-sin(v[4])*(x+off)))
		st.set_normal(Vector3.UP)
		st.set_color(Color("e6ac31"))
		st.set_uv(Vector2.ZERO)
		for ix in [0,1,2,2,1,3]:
			st.add_vertex(row[ix])
	# Opposed white arrows seen on the approach in the overhead race view.
	for side in [-1,1]:
		var p: Array = road[2284]
		var origin := Vector3(p[0], p[1]+.032, p[2])
		var forward := (Vector3(road[2285][0],road[2285][1],road[2285][2])-origin+Vector3.UP*.032).normalized()
		var across := forward.cross(Vector3.UP).normalized()
		st.set_color(Color("dedacb"))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2.ZERO)
		for v in [Vector2(-.12,-1.75),Vector2(.12,-1.75),Vector2(.12,.34),Vector2(.12,.34),Vector2(-.12,.34),Vector2(-.12,-1.75),Vector2(-.54,.34),Vector2(.54,.34),Vector2(0,1.85)]:
			st.add_vertex(origin+across*(side*1.56+v.x)+forward*v.y*side)

# Match the clear service apron in the 2024 FIA photograph. Only the
# upper street side is open. Keep the wooded drop by the return lane.
func _clear_frontage(old: TreeField) -> void:
	var keep := TreeField.new()
	for i in old.instance_count():
		var loc := old.transform_at(i).origin
		var omit := false
		if loc.x > 758 and loc.x < 833:
			for k in range(2258,2298):
				var p: Array = road[k]
				var delta := Vector2(loc.x-p[0],loc.z-p[2])
				var across := delta.dot(Vector2(cos(p[4]),-sin(p[4])))
				if across < -3.45 and delta.length_squared() < 19*19:
					omit = true
					break
		# Keep the photographed pit-side sightlines, grandstand and
		# museum entrance clear without thinning the rest of Guia Hill.
		if loc.x > -641 and loc.x < -545 and loc.z > -291 and loc.z < -268:
			omit = true
		if loc.x > 785 and loc.x < 832 and loc.z > -1333 and loc.z < -1305:
			omit = true
		if not omit:
			keep.transforms.append_array(old.transforms.slice(i*12,i*12+12))
			keep.colors.append(old.colors[i])
	print("Trees removed from apron: ", old.instance_count()-keep.instance_count())
	save_data(keep,"woods")


func _works_name(st: SurfaceTool, a: Vector2, b: Vector2, n: Vector2) -> void:
	var u := (b-a).normalized()
	var mid := a.lerp(b,.5)
	_rib(st,mid-u*5.65,mid+u*5.65,n,23.18,24.91,.74,Color("e9e4dc"))
	_letter(st,mid,n,24.05,.81,"昌 龍 工 業 大 廈",Color("781f16"),2.05,1.55)


func _letter(st: SurfaceTool, mid: Vector2, n: Vector2, y: float, offset: float, text: String, paint: Color, sx: float, sy: float) -> void:
	var font := FontFile.new()
	var source := OS.get_environment("GUIA_FONT")
	if source.is_empty():
		source = ProjectSettings.globalize_path("res://../_toolchain/assets_src/fonts/NotoSansTC-wght.ttf")
	if font.load_dynamic_font(source) != OK:
		failed = true
		return
	var mesh := TrackBuilder.sign_text_mesh(text,font)
	mesh.curve_step = 2.0
	var data := mesh.get_mesh_arrays()
	var normal := Vector3(n.x,0,n.y)
	var origin := Vector3(mid.x,y,mid.y)+normal*offset
	var right := Vector3.UP.cross(normal)
	st.set_normal(normal)
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	for index in data[Mesh.ARRAY_INDEX]:
		var pt: Vector3 = data[Mesh.ARRAY_VERTEX][index]
		st.add_vertex(origin+right*pt.x*sx+Vector3.UP*pt.y*sy)
	print(text, " lettering: ",data[Mesh.ARRAY_INDEX].size()/3," faces")


# All coordinates below are metres in the same map as the timed line.
# Each site is authored independently and merged into its district cell.
func _trade_centre(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	var red := Color("a42939")
	var silver := Color("d7d2bf")
	var ice := Color("394e5b")
	_block(st,ring,-3,10.2,Color("3c4147"))
	var tower := PackedVector2Array([Vector2(83,-276),Vector2(91,-281.85),Vector2(99,-282.42),Vector2(109,-282.22),Vector2(108.7,-254.58),Vector2(83,-255)])
	_block(st,tower,10,roof,red)
	var a := tower[2]
	var b := tower[3]
	var n := Vector2(0,-1)
	_rib(st,tower[1],a,n,9,56,.24,ice)
	for j in 3:
		var v := tower[1].lerp(a,j/3.0)
		_rib(st,v,v+Vector2(.24,0),n,4,56,.53,silver)
	for j in 3:
		var start := a.lerp(b,j/3.0)+Vector2(.23,0)
		for floor_id in 13:
			var y := 10.6+floor_id*3.88
			_rib(st,start,start+Vector2(2.87,0),n,y,y+2.94,.06,ice)
	for j in 13:
		var y := 11.0+j*3.86
		_rib(st,tower[0],tower[1],Vector2(-.59,-.81),y,y+.51,1.06,silver)
		_rib(st,b,tower[4],Vector2.RIGHT,y,y+2.8,.17,ice)
	_letter(st,Vector2(99.6,-282.42),n,63.1,.72,"WTC",silver,8.3,13.3)
	_letter(st,Vector2(99.6,-282.42),n,9.05,.57,"世界貿易中心",silver,2.1,1.8)


func _school(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	var rose := Color("dfa9a2")
	var jade := Color("245d55")
	var ivory := Color("eee6de")
	_block(st,ring,-5,roof,rose)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var n := Vector2(b.y-a.y,a.x-b.x).normalized()
		if a.distance_to(b)<5.0:
			continue
		var bays := maxi(1,roundi(a.distance_to(b)/4.4))
		for level in 7:
			var y := 8.1+level*3.53
			_rib(st,a,b,n,y,y+.22,.32,ivory)
			for j in bays:
				_rib(st,a.lerp(b,(j+.12)/bays),a.lerp(b,(j+.9)/bays),n,y+.95,y+2.58,.07,jade)
	# The school entrance faces Estrada de Ferreira do Amaral, not the race.
	var gate := Vector2(635.46,-1410.0)
	var normal := Vector2(-.995,-.10).normalized()
	var tangent := Vector2(normal.y,-normal.x)
	_rib(st,gate-tangent*10,gate+tangent*10,normal,8.5,10.5,1.3,ivory)
	_letter(st,gate,normal,9.52,1.36,"濠 江 中 學",Color("74352e"),3.4,2.1)
	for k: int in [-9,-3,3,9]:
		var v := gate+tangent*k
		_rib(st,v,v+tangent*.62,normal,2.5,8.5,1.02,rose)


func _lisboa(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	# New Kin Yip podium across from the temporary Lisboa seating.
	_block(st,ring,-3,roof,Color("164669"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var n := Vector2(b.y-a.y,a.x-b.x).normalized()
		_rib(st,a,b,n,2.1,8.2,.34,Color("752427"))
		_rib(st,a,b,n,8.2,9.7,.61,Color("b4a585"))
		for y in [10,13,16,19,22]:
			_rib(st,a,b,n,y,y+.18,.17,Color("b4c9ca"))
	# Seats face the straight from the outside of the right turn.
	var south := Vector2(0,1)
	for j in 12:
		var a := Vector2(-643+j*7,-287)
		var b := a+Vector2(7,0)
		for row in 12:
			var r := a+south*(row*.75)
			var y := 4.9+.477*row
			_rib(st,r,r+Vector2(7,0),south,2.0,y,.75,Color("555b5a"))
			_rib(st,r,r+Vector2(7,0),south,y,y+.29,.39,Color("527938"))
		_rib(st,a,b,south,14.1,14.43,10.3,Color("dc9d28"))
		_rib(st,a+south*9,a+south*9+Vector2(.17,0),south,2,14.2,.2,Color("484f52"))
		_rib(st,a,a+Vector2(.13,0),south,13.82,14.13,10.28,Color("6a5941"))


func _hill(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	# Hospital-side wall on the approach to Maternity.
	_block(st,ring,13,roof,Color("dbcfc1"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		if a.distance_to(b)<4.5:
			continue
		var n := Vector2(b.y-a.y,a.x-b.x).normalized()
		for j in 11:
			var y := 32.8+j*3.82
			_rib(st,a,b,n,y,y+1.42,.07,Color("3b5050"))
			_rib(st,a,b,n,y-.23,y,.41,Color("aba799"))
		_rib(st,a,b,n,30.1,31.62,.51,Color("35675c"))


func _museum(st: SurfaceTool) -> void:
	# CTT museum portico. Reserve the road envelope where the raw parcel
	# extends into the racing surface. Model the recessed glass entrance.
	var stone := Color("d8c7b8")
	var blue := Color("203466")
	var a := Vector2(792,-1329)
	var u := Vector2(.89,.456).normalized()
	var n := Vector2(-u.y,u.x)
	var b := a+u*36
	_block(st,PackedVector2Array([a,a-n*11,b-n*11,b]),11,45,stone)
	_rib(st,a,b,n,23.5,31,.17,Color("203a4c"))
	_rib(st,a,b,n,31,39.7,2.1,stone)
	for i in [0,11,23,35]:
		_rib(st,a+u*i,a+u*(i+1),n,18,32,2.1,stone)
	_rib(st,a+u*22,b,n,19,30,2.36,stone)
	_letter(st,a+u*29,n,27,2.42,"通訊博物館",blue,2.55,2.55)
	for i in 3:
		_rib(st,a,a+u*22,n,19,23.25-i*.21,2.5+i*.43,Color("baa998"))


func _mong_son(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	# Today's residential blocks occupy the former power plant parcel.
	_block(st,ring,-6,roof,Color("898985"))
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var n := Vector2(b.y-a.y,a.x-b.x).normalized()
		var w := a.distance_to(b)
		if w<7.0:
			continue
		_rib(st,a,b,n,2,7,.46,Color("ededdf"))
		var bays := maxi(1,roundi(w/4.6))
		for j in bays:
			var left := a.lerp(b,j/float(bays))
			_rib(st,left,a.lerp(b,(j+.67)/bays),n,7,roof-.8,.14,Color("35404c"))
			_rib(st,left,a.lerp(b,(j+.16)/bays),n,7,roof,1.0,Color("e1ded2"))
		for j in int((roof-8)/3.06):
			var y := 8+j*3.06
			_rib(st,a,b,n,y,y+.61,.53,Color("c5c1b5"))


func _waterfront(st: SurfaceTool, section: int) -> void:
	# Eastern shore of the reservoir from the water polygon. Continuous
	# stone promenade, raking rail frames and round-topped path lamps.
	var line := Vector2(1343.62,-773.4)
	var delta := Vector2(1384.4,-1203.86)-line
	var n := Vector2(delta.y,-delta.x).normalized()
	var u := delta.normalized()
	var steel := Color("9ba4a5")
	for k in range(section*9,section*9+9):
		var a := line+delta*(k/36.0)
		var b := line+delta*((k+1)/36.0)
		_rib(st,a,b,-n,-1.8,2.94,5.1,Color("b9af9c"))
		for j in 4:
			var y := 3.03+j*.32
			_rib(st,a+n*j*.25,b+n*j*.25,n,y,y+.089,.085,steel)
			var p := a.lerp(b,j*.25)
			_rib(st,p,p+u*.081,n,2.9,4.06,.099,steel)
		var pole := a-n*1.9
		_rib(st,pole,pole+u*.094,n,2.94,6.13,.1,steel)
		_rib(st,pole-u*.41+n*.34,pole+u*.41+n*.34,-n,6.13,6.25,.72,Color("475156"))


# OSM 405470883. Trim the north face against the race barrier.
# FIA hairpin reverse view shows cream concrete, green blades and a round return.
func _post_tower(st: SurfaceTool) -> void:
	var ring := PackedVector2Array([
		Vector2(868.43,-1375.4),Vector2(886.79,-1372.3),Vector2(886.18,-1369.1),
		Vector2(902.97,-1366.3),Vector2(907.2,-1364.8),Vector2(909,-1362.7),
		Vector2(909.4,-1360.2),Vector2(908.33,-1356.41),Vector2(904.14,-1356.68),
		Vector2(903.44,-1354.85),Vector2(862.44,-1362.1),Vector2(861.01,-1363.39),
		Vector2(861.13,-1364.97),Vector2(864.3,-1374.1)])
	var cream := Color("e7d6a3")
	var jade := Color("318478")
	_block(st,ring,11,86.9,cream)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		_rib(st,a,b,n,33.6,34.4,.45,cream)
		_rib(st,a,b,n,85.7,86.9,.27,cream)
		if i in [0,2,10]:
			_rib(st,a+u*1.5,b-u*1.5,n,34.4,85.7,.22,Color("143237"))
			for floor_idx in 15:
				var y := 34.4+floor_idx*3.4
				_rib(st,a+u*1.3,b-u*1.3,n,y,y+1.4,.41,cream)
			for off in [2.0,a.distance_to(b)-4.2]:
				_rib(st,a+u*off,a+u*(off+2.2),n,29,87.6,.83,jade)
