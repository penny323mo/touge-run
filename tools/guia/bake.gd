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
	# Generate smooth normals on the continuous survey first. Cell edges
	# reuse these normals, the original colours and the same triangles.
	save_data(terrain_cells(st.commit()), "terrain")


## Partition at bake time. Godot can reject terrain outside the camera
## frustum without removing a distant hill or generating a seam at runtime.
static func terrain_cells(grid: ArrayMesh) -> MeshLibrary:
	const CELL := 504.0  # 72 seven-metre survey squares
	var arrays := grid.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var origin := grid.get_aabb().position
	var groups := {}
	for i in range(0, order.size(), 3):
		var middle := (vertices[order[i]] + vertices[order[i+1]] + vertices[order[i+2]]) / 3.0 - origin
		var key := Vector2i(floori(middle.x / CELL), floori(middle.z / CELL))
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		for k in 3:
			groups[key].append(order[i+k])
	var cells := MeshLibrary.new()
	for key: Vector2i in groups:
		var remap := {}
		var points := PackedVector3Array()
		var dirs := PackedVector3Array()
		var tints := PackedColorArray()
		var ids := PackedInt32Array()
		for old: int in groups[key]:
			if not remap.has(old):
				remap[old] = points.size()
				points.append(vertices[old])
				dirs.append(normals[old])
				tints.append(colours[old])
			ids.append(remap[old])
		var tile := ArrayMesh.new()
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = dirs
		data[Mesh.ARRAY_COLOR] = tints
		data[Mesh.ARRAY_INDEX] = ids
		tile.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		var id := cells.get_last_unused_item_id()
		cells.create_item(id)
		cells.set_item_mesh(id, tile)
	return cells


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
		if seed_id == 1309653202:
			_cosmopolitan(st, ring, base+h)
			continue
		# Tiny waterside service footprints. The generic height fallback
		# had turned these two into apartment towers on the dam.
		if seed_id in [646174083,696302669] and lot[3] == "unknown":
			_shore_service(st,ring,base)
			continue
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
	var stand := SurfaceTool.new()
	stand.begin(Mesh.PRIMITIVE_TRIANGLES)
	_reservoir_stand(stand)
	cells[Vector2i(101,0)] = stand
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
	_trim_verge(keep)
	save_data(keep,"woods")


# On the inside of a hairpin a tree can start a storey below the road.
# Project its actual crown into the road frame and trim ONLY the span
# perpendicular to the traffic. Keep the anchor, height and canopy along
# the road. The 32 cm buffer includes the wind bend in grove.gdshader.
func _trim_verge(field: TreeField) -> void:
	var path := TrackCatalog.build_path(TrackCatalog.MACAU)
	var mesh := (load(Grove.LIBRARY) as MeshLibrary).get_item_mesh(Grove.CROWN) as ArrayMesh
	var vertices := PackedVector3Array()
	for i in mesh.get_surface_count():
		vertices.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
	var trimmed := 0
	for i in field.instance_count():
		var xf := field.transform_at(i)
		var at := path.nearest_index(xf.origin)
		var along := path.forward(at)
		var side := path.right(at)
		var base := xf.origin - path.positions[at]
		side *= signf(base.dot(side))
		var width := base.dot(side) - path.rail(at)
		if width > maxf(xf.basis.x.length(),xf.basis.z.length())*.78 + 1.0:
			continue
		var scale := 1.0
		for v in vertices:
			var arm := xf.basis*v
			var reach := -arm.dot(side)
			if reach < width - 1.0 or reach < .1:
				continue
			var j := posmod(at + roundi((arm+base).dot(along)/TrackPath.DS),path.count()-1)
			var local := xf.origin - path.positions[j]
			if local.y+arm.y < -1.0 or local.y+arm.y > 5.0:
				continue
			var n := path.right(j)*signf(local.dot(path.right(j)))
			var effect := reach*side.dot(n)
			if effect < .1:
				continue
			var available := (local+arm+side*reach).dot(n)-path.rail(j)-.32
			scale = minf(scale,clampf(available/effect,.30,1.0))
		if scale > .999:
			continue
		trimmed += 1
		for axis in 3:
			var col := xf.basis[axis]
			col -= side*(side.dot(col)*(1.0-scale))
			field.transforms[12*i+axis*3] = col.x
			field.transforms[12*i+axis*3+2] = col.z
	print("Low crowns shortened across the road: ",trimmed)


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
	# The variable font defaults to its thinnest master. At a phone's
	# field of view those hairlines disappear between adjacent pixels.
	var lettering := FontVariation.new()
	lettering.base_font = font
	lettering.variation_opentype = {0x77676874: 750} # wght
	var mesh := TrackBuilder.sign_text_mesh(text,lettering)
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


# Temporary structure visible from the racing line, based on the 2023
# trackside view. Steel tubes have physical depth and sit below the roof.
func _tube(st: SurfaceTool, a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var u := (b-a).normalized()
	var right := u.cross(Vector3.UP if absf(u.y)<.95 else Vector3.RIGHT).normalized()
	var up := right.cross(u)
	var ring := [right,up,-right,-up]
	st.set_color(tint)
	st.set_uv(Vector2.ZERO)
	for k in 4:
		var x: Vector3 = ring[k]*radius
		var y: Vector3 = ring[(k+1)%4]*radius
		st.set_normal((x+y).normalized())
		for p: Vector3 in [a+x,b+x,a+y,b+x,b+y,a+y]:
			st.add_vertex(p)


func _lisboa(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	# New Kin Yip. Follow the mapped rounded corner instead of widening
	# the building into the turn. The ribbons use original race graphics.
	var steel := Color("45464a")
	var silver := Color("b6bec0")
	var glass := Color("174760")
	glass.a = .95
	var brass := Color("caa66b")
	var window := Color("15232c")
	var shop := Color("254457")
	shop.a = .927
	var fascia := Color("193e39")
	var gold := Color("d5a239")
	var cream := Color("e6dbc1")
	_block(st,ring,-3,roof,window)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := (b-a).normalized()
		var n := Vector2(u.y,-u.x)
		var span := a.distance_to(b)
		# The front and western return are visible on either side of the apex.
		var trackside := n.y > .34 or n.x < -.55
		var count := maxi(1,roundi(span/2.28))
		_rib(st,a,b,n,12.46,roof,.24,glass)
		_rib(st,a,b,n,11.38,12.49,.89,fascia)
		for h: float in [12.47,15.03,17.53,20.02,roof-.18]:
			_rib(st,a,b,n,h,h+.105,.32,silver)
		for j in count:
			var left := a.lerp(b,float(j)/count)
			_rib(st,left,left+u*.063,n,12.52,roof,.32,steel)
			if not trackside:
				continue
			# Return glass, transom, stone plinth and brass door pulls.
			var end := a.lerp(b,float(j+1)/count)
			_rib(st,left,end,n,2.38,5.9,.104,shop)
			_rib(st,left,end,n,2.34,2.84,.22,steel)
			_rib(st,left,end,n,5.24,5.32,.175,brass)
			_rib(st,left,left+u*.088,n,2.34,7.3,.19,silver)
			if span > 12.0 and j%2:
				var mid := left.lerp(end,.5)
				_rib(st,mid-u*.026,mid+u*.026,n,2.84,5.27,.16,steel)
				for side: float in [-1.,1.]:
					var handle := mid+u*side*.104
					_rib(st,handle-u*.023,handle+u*.023,n,3.52,4.45,.24,brass)
			if j%2 == 0:
				# Freestanding columns and caps in front of the recessed shops.
				var foot := left+n*1.04+u*.27
				for k in 8:
					var q := foot+Vector2.from_angle(k*TAU/8)*.31
					var r := foot+Vector2.from_angle((k+1)*TAU/8)*.31
					_rib(st,q,r,((q+r)*.5-foot).normalized(),2.29,11.41,.02,silver)
				_rib(st,left-u*.18+n*.55,left+u*.72+n*.55,n,6.62,6.95,1.0,brass)
		if not trackside:
			continue
		_rib(st,a,b,n,6.94,10.26,1.48,cream)
		_rib(st,a,b,n,6.79,6.94,1.64,steel)
		_rib(st,a,b,n,10.26,10.43,1.6,brass)
		_rib(st,a,b,n,5.96,6.34,.47,Color("423d35"))
		_rib(st,a,b,n,5.87,5.96,.48,brass)
		_rib(st,a,b,n,10.51,11.38,.085,shop)
		var near_corner := n.y > .55
		if span > 12:
			# Wide painted bands, not a downloaded advertising panel.
			var sign := a.lerp(b,.48)
			var ink := Color("1e3343")
			var title := "澳 門   東 望 洋" if near_corner else "G U I A    /    M A C A U"
			_letter(st,sign,n,8.63,1.51,title,ink,2.5,2.35)
			_letter(st,sign,n,11.91,.94,"新 建 業 商 業 中 心",gold,1.46,1.31)
			for end: int in [0,1]:
				var start := a if end==0 else b-u*5.0
				_rib(st,start+n*1.47,start+u*5.0+n*1.47,n,6.97,10.24,.035,gold)
				for col in 6:
					for row in 4:
						if (row+col)%2 == 0:
							var q := start+u*(col+row*.16)*.74+n*1.50
							_rib(st,q,q+u*.74,n,6.97+row*.816,7.786+row*.816,.04,ink)
			if near_corner:
				var entrance := a.lerp(b,.32)
				for side: float in [-1.,1.]:
					var edge := entrance+u*side*2.62
					_rib(st,edge-u*.44,edge+u*.44,n,2.53,6.98,1.67,Color("99221d"))
				_rib(st,entrance-u*3.07,entrance+u*3.07,n,6.,6.97,1.67,Color("99221d"))
				_letter(st,entrance,n,6.49,1.69,"新 建 業",cream,1.24,1.02)
	# Tiered seating, a sunlit fabric canopy, front girder and triangular webs.
	var south := Vector2(0,1)
	var fabric := Color("f3aa37")
	fabric.a = .98
	for j in 12:
		var a := Vector2(-643+j*7,-287)
		var b := a+Vector2(7,0)
		for row in 12:
			var r := a+south*(row*.75)
			var y := 4.9+.477*row
			_rib(st,r,r+Vector2(7,0),south,2.0,y,.75,Color("555b5a"))
			_rib(st,r,r+Vector2(7,0),south,y,y+.29,.39,Color("527938"))
		_rib(st,a,b,south,14.1,14.25,10.3,fabric)
		_rib(st,a+south*9,a+south*9+Vector2(.17,0),south,2,14.2,.2,steel)
		var base := Vector3(a.x,14.,a.y)
		for y: float in [0.,-.6]:
			_tube(st,base+Vector3(0,y,0),base+Vector3(0,y,10),.064,steel)
			_tube(st,base+Vector3(0,y,0),base+Vector3(7,y,0),.055,steel)
		for k in 5:
			_tube(st,base+Vector3(.02,-.08,k*2+.87),base+Vector3(7,-.08,k*2+.87),.036,steel)
		for k in 10:
			_tube(st,base+Vector3(0,-.6*(k%2),k),base+Vector3(0,-.6*((k+1)%2),k+1),.048,steel)
			_tube(st,base+Vector3(k*.7,-.6*(k%2),0),base+Vector3((k+1)*.7,-.6*((k+1)%2),0),.041,steel)
		for y: float in [4.94,5.68]:
			_tube(st,Vector3(a.x,y,-287.12),Vector3(b.x,y,-287.12),.039,silver)
		for k in 5:
			var post := Vector3(a.x+k*1.4,4.89,-287.12)
			_tube(st,post,post+Vector3.UP*.79,.039,steel)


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


# Trust Cosmopolitan. Way 1309653202 sits over the wider podium of
# 646638409. Follow the sloping street edge rather than extruding a box.
func _cosmopolitan(st: SurfaceTool, ring: PackedVector2Array, roof: float) -> void:
	var stone := Color("c7c7be")
	var reveal := Color("262d36")
	var frame := Color("777d84")
	var podium := PackedVector2Array([Vector2(965.86,-1358.29),Vector2(987.11,-1348.4),
		Vector2(997.33,-1340.91),Vector2(1021.75,-1322.97),Vector2(1035.63,-1316.43),
		Vector2(1045.13,-1314.3),Vector2(1060.69,-1349.96),Vector2(975.93,-1382.39)])
	podium.reverse()
	_block(st,podium,-2,25.68,Color("4d5661"))
	_block(st,ring,25.68,roof,reveal)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var length := a.distance_to(b)
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		if length < 4.0 or n.y < .1:
			continue
		# Full-height light surrounds and dark recessed service bays.
		var spans := maxi(1,roundi(length/14.0))
		for bay in spans:
			var left := a.lerp(b,float(bay)/spans)
			var right := a.lerp(b,float(bay+1)/spans)
			var depth := .48 if bay%2 else 1.16
			var top := roof if bay%2 else roof+1.35
			var pane := Color("263c50") if bay%2 else Color("40576b")
			_rib(st,left+u*.38,right-u*.85,n,25.7,top-.46,depth,pane)
			_rib(st,left,left+u*.54,n,25.68,top,depth+.45,stone)
			_rib(st,right-u*1.04,right-u*.78,n,25.68,top,depth+.36,frame)
			_rib(st,left,right,n,top-.64,top,depth+.46,stone)
			for j in 13:
				var y := 25.7+j*(top-26.34)/13.0
				# Lower panes reflect the dark slope. Group adjacent blinds by flat.
				for k in 6:
					var key := (j*53 + i*7 + bay*31 + (k>>1)*17)%19
					var tint := pane.lightened(.016*j+.018*(key%5))
					if key < 4:
						tint = Color("858889") if key == 1 else Color("263542")
					var start := left.lerp(right,k/6.0)+u*(.55 if k == 0 else .1)
					var end := left.lerp(right,(k+1)/6.0)-u*(1.05 if k == 5 else .02)
					if (end-start).dot(u) > .1:
						_rib(st,start+n*depth,end+n*depth,n,y+.82,y+(top-26.34)/13.0,.055,tint)
				_rib(st,left+u*.54,right-u*1.04,n,y,y+.68,depth+.21,frame)
				_rib(st,left+u*.54,right-u*1.04,n,y+.68,y+.82,depth+.25,reveal)
			for j in range(1,6):
				var post := left.lerp(right,j/6.0)
				_rib(st,post,post+u*.095,n,25.7,top-.64,depth+.075,reveal)
	for i in podium.size():
		var a := podium[i]
		var b := podium[(i+1)%podium.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		if n.y < 0: continue
		_rib(st,a,b,n,24.92,25.74,.32,stone)
		for j in int(a.distance_to(b)/1.6):
			var v := a+u*(j*1.6)
			_rib(st,v,v+u*1.46,n,12,24.91,.19,frame if j%3 == 0 else reveal)


# The reservoir stand is uncovered. Its two banks follow the outside of
# the last right-hander, ending short of the pit footbridge at 5930 m.
func _reservoir_stand(st: SurfaceTool) -> void:
	var steel := Color("596268")
	var trim := Color("dfae31")
	var riser := Color("818689")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5816
	var cloth := [Color("203045"),Color("c2c6bb"),Color("86503b"),Color("4a6778"),
		Color("e2aa2a"),Color("262330"),Color("a12c27"),Color("456559")]
	for index in range(2908,2962,3):
		if index == 2926: continue
		var v: Array = road[index]
		var w: Array = road[index+3]
		var na := Vector2(cos(v[4]),-sin(v[4]))
		var nb := Vector2(cos(w[4]),-sin(w[4]))
		var a: Vector2 = Vector2(v[0],v[2])+na*(v[3]+1.45)
		var b: Vector2 = Vector2(w[0],w[2])+nb*(w[3]+1.45)
		var u := a.direction_to(b)
		var n := Vector2(-u.y,u.x)
		var aisle := index%12 == 1
		_rib(st,a+n*.1,b+n*.1,-n,1.7,5.38,.12,steel)
		_rib(st,a,b,-n,4.15,5.33,.12,trim)
		_rib(st,a-n*.08,b-n*.08,n,6.32,6.39,.09,steel)
		for k in 4:
			var post := a.lerp(b,k*.25)
			_rib(st,post-n*.08,post+u*.055-n*.08,n,5.3,6.36,.09,steel)
		for row in 11:
			var h := 5.38+row*.49
			# Adjacent sectors share radial ends, including on the curve.
			var l := a+na*(row*.84)
			var r := b+nb*(row*.84)
			_block(st,PackedVector2Array([l,r,r+nb*.84,l+na*.84]),h-.54,h,riser)
			if row%2 == 0:
				for side in 2:
					var leg := (l+na*.28) if side == 0 else (r+nb*.28-u*.12)
					_rib(st,leg,leg+u*.12,n,1.65,h-.45,.14,steel)
					var exposed := index in [2908,2929] if side == 0 else index in [2923,2959]
					if exposed:
						_rib(st,leg,leg+u*.12,n,h-.54,h+.82,.11,steel)
					if row < 10:
						var crossbar := na if side == 0 else nb
						_rib(st,leg,leg+crossbar*1.69,u,4.38,4.52,.13,steel)
						if exposed:
							_rib(st,leg,leg+crossbar*1.69,u,h+.79,h+.88,.085,steel)
				_rib(st,l+na*.26,r+nb*.26,n,h-.78,h-.53,.18,steel)
			var start := l+u*(1.1 if aisle else .12)
			_rib(st,start+n*.25,r-u*.08+n*.25,n,h,h+.29,.5,Color("31564f"))
			if aisle:
				_rib(st,l,l+u*.96,n,h,h+.23,.42,trim)
			var count := int(start.distance_to(r)/.67)
			for k in count:
				if rng.randf() < .24: continue
				var p := start.lerp(r,(k+.5)/count)+n*.32
				var shirt: Color = cloth[rng.randi_range(0,cloth.size()-1)]
				var shoulder := h+rng.randf_range(.71,.94)
				_spectator(st,p,u,n,h+.28,shoulder,shirt,rng)
		_rib(st,a+na*9.25,b+nb*9.25,n,10.24,11.23,.12,steel)

# A few metres above the line of sight. Use a tapered silhouette with
# sloping shoulders and a separate head instead of stacking seat boxes.
func _spectator(st: SurfaceTool, p: Vector2, u: Vector2, n: Vector2, base: float, shoulder: float, shirt: Color, rng: RandomNumberGenerator) -> void:
	var lean := rng.randf_range(-.067,.067)
	var skin := Color("cd9979").darkened(rng.randf_range(.0,.36))
	var cap := shirt.lightened(.18) if rng.randf() < .33 else Color("282327")
	var levels := [base,shoulder-.105,shoulder,shoulder+.15,shoulder+.218]
	var radius := [.175,.258,.102,.119,.065]
	var shades := [shirt.darkened(.18),shirt,skin,cap]
	var previous := PackedVector3Array()
	st.set_uv(Vector2.ZERO)
	for j in levels.size():
		var center := p+u*lean*minf(1,j*.5)+n*(.15-j*.028)
		var ring := PackedVector3Array()
		for k in 5:
			var az := TAU*k/5.0
			var v: Vector2 = center+(u*sin(az)+n*cos(az)*(.7 if j < 2 else 1.0))*radius[j]
			ring.append(Vector3(v.x,levels[j],v.y))
		if j:
			st.set_color(shades[j-1])
			for k in 5:
				var next := (k+1)%5
				var face := (previous[next]-previous[k]).cross(ring[k]-previous[k]).normalized()
				st.set_normal(face)
				for v in [previous[k],ring[k],previous[next],ring[k],ring[next],previous[next]]:
					st.add_vertex(v)
		previous = ring
	st.set_normal(Vector3.UP)
	for i in [0,2,1,0,3,2,0,4,3]:
		st.add_vertex(previous[i])

# Low service shelters are estimates. Keep the windowless concrete below
# road-light glare, with the vent band in shadow under the coping.
func _shore_service(st: SurfaceTool, ring: PackedVector2Array, base: float) -> void:
	var concrete := Color("565958")
	var metal := Color("263035")
	_block(st,ring,base-3,base+2.88,concrete)
	_block(st,ring,base+2.88,base+3.74,metal)
	_block(st,ring,base+3.74,base+3.95,concrete)
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var n := Vector2(u.y,-u.x)
		_rib(st,a,b,n,base+3.74,base+3.95,.23,concrete)
		_rib(st,a,a+u*.14,n,base,base+3.74,.12,concrete)
		for j in 3:
			var y := base+3.05+j*.22
			_rib(st,a,b,n,y,y+.06,.09,Color("444c50"))
		if a.distance_to(b)>4.0:
			var mid := (a+b)*.5
			_rib(st,mid-u*.84,mid+u*.84,n,base,base+2.6,.05,metal)
			_rib(st,mid-u*.035,mid+u*.035,n,base,base+2.6,.08,concrete)
