class_name GuiaScenery
extends RefCounted
## A single georeferenced city, viewed from either direction. All district
## data lives in the optional Macau pack. Only race furniture is procedural.
const PREFIX := "res://game/assets/models/trk15_"
const PAINT := ["202732", "eab22b", "edece3", "52595d", "6a878f", "bb332a", "a1937d"]


static func install(track: Node3D, path: TrackPath, theme: Dictionary, def: Dictionary) -> void:
	var terrain := MeshInstance3D.new()
	terrain.name = "Terrain"
	terrain.mesh = load(PREFIX + "terrain.res")
	var soil := ShaderMaterial.new()
	soil.shader = load("res://game/assets/shaders/guia_ground.gdshader")
	var land := load(PREFIX + "plan.res") as Image
	if not land.has_mipmaps():
		land.generate_mipmaps()
	soil.set_shader_parameter("land_use", ImageTexture.create_from_image(land))
	soil.set_shader_parameter("paving", TrackBuilder.ph(theme.ground_tex))
	soil.set_shader_parameter("lawn", TrackBuilder.ph("leafy_grass_diffuse_1k.jpg"))
	soil.set_shader_parameter("wet", theme.get("rain", false))
	terrain.material_override = soil
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(terrain)
	var shell := ShaderMaterial.new()
	shell.shader = load("res://game/assets/shaders/guia.gdshader")
	shell.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	shell.set_shader_parameter("lit", theme.lamps_lit)
	shell.set_shader_parameter("night", theme.fill_light)
	var surfaces := {"glass_a":"002_color", "glass_b":"003_color", "housing":"006_color",
			"lights_a":"002_emission", "lights_b":"003_emission"}
	for field: String in surfaces:
		shell.set_shader_parameter(field, load(TrackBuilder.TEX_DIR + "acg/facade" + surfaces[field] + ".jpg"))
	for group: String in ["district", "landmarks"]:
		var library := load(PREFIX + group + ".res") as MeshLibrary
		var mat := shell.duplicate() as ShaderMaterial
		mat.set_shader_parameter("landmark", group == "landmarks")
		for id in library.get_item_list():
			var mi := MeshInstance3D.new()
			mi.name = group + str(id)
			mi.mesh = library.get_item_mesh(id)
			mi.material_override = mat
			mi.visibility_range_end = 830.0 if group == "landmarks" else 690.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			track.add_child(mi)
	var grove := load(Grove.LIBRARY) as MeshLibrary
	var canopy := Grove.canopy(grove, theme, TrackBuilder.tex("dapple"), TrackBuilder._cloud_shadow(theme))
	var woods := (load(PREFIX + "woods.res") as TreeField).duplicate() as TreeField
	woods.mesh = grove.get_item_mesh(Grove.CROWN) as ArrayMesh
	Grove.cells(track, woods, "GuiaHill", canopy)
	track.set_meta("shutter_materials", [canopy, track.get_meta("road_material")])
	_road_support(track, path)
	_fortress(track, theme.lamps_lit)
	_grid(track, path)
	var forward := path.reversed() if def.get("reverse_sun", false) else path
	_furniture(track, forward)
	_lisboa(track, forward)


static func _piece(groups: Dictionary, paint: int, frame: Transform3D, p: Vector3, size: Vector3, tilt: float = 0.0) -> void:
	if not groups.has(paint):
		groups[paint] = [] as Array[Transform3D]
	var basis := frame.basis * Basis(Vector3.FORWARD, tilt)
	groups[paint].append(Transform3D(basis.scaled_local(size), frame * p))


static func _flush(track: Node3D, groups: Dictionary, title: String) -> void:
	for paint: int in groups:
		var material := TrackBuilder._flat(Color(PAINT[paint]))
		if paint == 4:
			material.metallic = 0.59
			material.roughness = 0.26
		var mi := TrackBuilder._multimesh(title + str(paint), BoxMesh.new(), groups[paint], material)
		if title.begins_with("GuiaCut") and paint == 3:
			mi.material_override = _stone()
			track.set_meta("guia_cut", mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 590.0
		track.add_child(mi)


static func _furniture(track: Node3D, path: TrackPath) -> void:
	var groups := {}
	# Left pit garages and right stepped grandstand. The grid straddles
	# sample zero, so each bay uses the actual tangent of the closed loop.
	var audience: Array[Transform3D] = []
	var colours: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 15120
	var spectator := _spectator_mesh()
	for j in range(-28, 28):
		var t := path.transform_at(fposmod(j*6.0, path.length))
		_pit_bay(groups,t,j)
		_piece(groups, 3, t, Vector3(-13.6, -0.07, 0), Vector3(14, 0.13, 6.15))
		_piece(groups, 0, t, Vector3(-20.5, 1.9, 0), Vector3(8, 4.2, 6.1))
		_piece(groups, 2, t, Vector3(-16.25, 1.9, -2.84), Vector3(1.4, 4, .37))
		_piece(groups, posmod(j,3)+3, t, Vector3(-16.22, 3.42, 0), Vector3(.72, .43, 5.64))
		_piece(groups, 2, t, Vector3(-19, 4.17, 0), Vector3(12, .49, 6.12))
		_piece(groups, 4, t, Vector3(-18.85, 5.48, 0), Vector3(8, 2.14, 5.98))
		_piece(groups, 2, t, Vector3(-14.72, 5.53, 2.86), Vector3(.26, 2.27, .26))
		_piece(groups, 2, t, Vector3(-18.0, 6.78, 0), Vector3(12, .36, 6.1))
		_piece(groups, 1, t, Vector3(-11.87, 6.73, 0), Vector3(.24, .76, 6.1))
		_piece(groups, 0, t, Vector3(14, 4.96, 0), Vector3(15.1, .65, 6.12), -.55)
		_piece(groups, 3, t, Vector3(18.3, 6.22, 2.9), Vector3(.3, 13.22, .3))
		_piece(groups, 2, t, Vector3(14, 12.72, 0), Vector3(15.2, .41, 6.2), .085)
		_piece(groups, 1, t, Vector3(6.69, 13.18, 0), Vector3(.26, 1.56, 6.12))
		_piece(groups, 0, t, Vector3(8, 12.44, 0), Vector3(1, .26, 6.1))
		_piece(groups, 3, t, Vector3(12, 12.42, 2.9), Vector3(9.5, .24, .17), .09)
		_piece(groups, 0, t, Vector3(11.9, 11.8, 2.9), Vector3(9.55,.19,.18), .18)
		_piece(groups, 3, t, Vector3(-12, 6.36, 2.88), Vector3(.19, .19, 6.1))
		for row in 12:
			var seat := Vector3(8.26 + row*.95, 2.12 + row*.589, 0)
			_piece(groups, 1 if j%6 != 0 else 3, t, seat, Vector3(.64, .38, 5.65))
			_piece(groups, 3, t, seat-Vector3(.15,.32,0), Vector3(.96,.25,6.1))
			if j%6 == 0: continue
			for col in 8:
				if rng.randf() < .19: continue
				var pos := seat + Vector3(-.1,.17,(col-3.5)*.71+rng.randf_range(-.07,.07))
				var turn := Basis(Vector3.UP,rng.randf_range(-.48,.48))
				var scale_y := rng.randf_range(.84,1.15)
				audience.append(t * Transform3D(turn.scaled(Vector3(1,scale_y,1)),pos))
				colours.append(FAN_COLOURS[rng.randi_range(0,FAN_COLOURS.size()-1)].darkened(.16+row*.025))
		if (j+29)%7 == 0:
			_crowd_section(track,spectator,audience,colours)
			audience.clear()
			colours.clear()
		if j % 2 == 0:
			var side := -1.0 if j%4 == 0 else 1.0
			_piece(groups, 2, t, Vector3(2.8*side, .014, 0), Vector3(2.58,.013,.16))
			for edge: float in [-1.0, 1.0]:
				_piece(groups, 2, t, Vector3(2.8*side+edge*1.21, .014, .46), Vector3(.15,.013,1.0))
	_flush(track, groups, "Paddock")
	# Named course bridges help identify the successive braking zones.
	for item: Array in [[132.0,"MACAU    /    GUIA"], [1690.0,"LISBOA"], [4495.0,"MELCO"], [5930.0,"MACAO WELCOMES YOU"]]:
		var i := path.index_at(item[0])
		var t := path.transform_at(item[0])
		var w := path.rail(i) + 1.0
		groups.clear()
		var welcome: bool = item[0] == 5930.0
		if welcome:
			for k in range(-6,7):
				_piece(groups, 2, t, Vector3(k,7.08,.59),Vector3(.09,1.31,.09),.83 if k%2 else -.83)
			_piece(groups, 2, t, Vector3(0,7.58,0),Vector3(w*2+.6,.18,1.99))
		for side: float in [-1.0,1.0]:
			_piece(groups, 3, t, Vector3(side*w,3.32,0),Vector3(.39,6.64,.5))
			_piece(groups, 2, t, Vector3(0,7.48,side*.55),Vector3(2*w+.4,.1,.095))
			for rail in range(-int(w),int(w)+1):
				_piece(groups, 2, t, Vector3(rail,7.06,side*.55),Vector3(.055,.85,.055))
			var title := Label3D.new()
			title.text = item[1]
			title.font = load("res://game/assets/fonts/ui_tc.ttf")
			title.font_size = 96
			title.pixel_size = .008 if welcome else .009
			title.outline_size = 0
			title.double_sided = false
			title.modulate = Color("16191c") if welcome else Color("ffcf4e")
			title.transform = t * Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), Vector3(0,5.98,.69*side))
			track.add_child(title)
		_piece(groups, 1 if welcome else 0, t, Vector3(0,6,0),Vector3(w*2+.45,1.4,1.22))
		_piece(groups, 1, t, Vector3(0,5.31,0),Vector3(w*2+.51,.14,1.28))
		for side: float in [-1.0,1.0]:
			for k in 3:
				_piece(groups, 0 if welcome else 1, t, Vector3(side*(w-.49-k*.72),6,0),Vector3(.36,1.32,1.28),.32)
		_flush(track, groups, "Bridge" + str(i))
	# Retaining cuts and capstones along the climb. Leave the view across
	# the hairpin open and the road surface continuous.
	for bounds: Vector2 in [Vector2(2070,2420), Vector2(2600,3070), Vector2(3290,3670), Vector2(3800,4080), Vector2(4220,4450), Vector2(4650,4850)]:
		groups.clear()
		for i in range(path.index_at(bounds.x), path.index_at(bounds.y)):
			var h := (2.35 if bounds.x > 4600 else 3.45) + sin(i*.025)*1.12
			var p := path.transform_at(path.distance_at(i))
			var side := 1.0 if bounds.x > 4600 else -1.0
			var x := (path.rail(i) + 1.17) * side
			_piece(groups, 3, p, Vector3(x, h*.5-.5, 0), Vector3(1,h+1,3.1))
			_piece(groups, 6, p, Vector3(x, h, 0), Vector3(1.17,.23,3.12))
			if i%4 == 0:
				_piece(groups, 6, p, Vector3(x-side*.52, h*.5, 0), Vector3(.17,h,.28))
		_flush(track, groups, "GuiaCut" + str(bounds.x))

## Taper and height follow the Cultural Affairs Bureau's published dimensions.
## The platform, lantern and parapets are original approximations.
static func _fortress(track: Node3D, lit: bool) -> void:
	var centre := Vector3(25.0, 88.5, -839.0)
	for part: Array in [[15.5, 15.5, 12.0, -6.0, "938675"], [15.8, 15.8, .82, -.12, "f1dfbc"],
			[3.5, 2.5, 10.9, 5.45, "f3f0db"], [3.08, 3.08, .47, 10.85, "d0a64b"],
			[2.93, 2.93, .28, 11.22, "ede9da"], [2.02, 2.02, 2.6, 12.55, "566c79"],
			[2.32, 2.32, .22, 13.86, "202c30"], [2.28, .32, 1.12, 14.45, "e0ded1"]]:
		var piece := MeshInstance3D.new()
		var form := CylinderMesh.new()
		form.bottom_radius = part[0]
		form.top_radius = part[1]
		form.height = part[2]
		form.radial_segments = 24
		form.rings = 1
		piece.mesh = form
		piece.position = centre + Vector3.UP * part[3]
		var finish := TrackBuilder._flat(Color(part[4]))
		if lit and part[4] == "566c79":
			finish.emission_enabled = true
			finish.emission = Color(1.0, .88, .59)
		piece.material_override = finish
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(piece)

static func _stone() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/guia_cut.gdshader")
	mat.set_shader_parameter("blocks", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	mat.set_shader_parameter("stains", TrackBuilder.tex("dapple"))
	return mat


## The two arms overhang the same ground cells at Melco. A continuous
## retaining face meets the edge of the upper deck, even in the return view.
static func _road_support(track: Node3D, path: TrackPath) -> void:
	var material := _stone()
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in path.count():
			var normal := path.right(i) * side
			var top := path.positions[i] + normal * (path.rail(i) + 0.12)
			for j in 2:
				var depth := j if side > 0.0 else 1-j
				st.set_uv(Vector2(path.distance_at(i), 1.0-depth))
				st.set_normal(normal)
				st.add_vertex(top - Vector3.UP * (0.008 + 12.0 * depth))
		var face := MeshInstance3D.new()
		face.mesh = st.commit()
		face.material_override = material
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(face)


# Colour variation is per instance. Each section shares a single mesh and
# falls out of view independently as the car leaves the starting straight.
const FAN_COLOURS := [Color("8190a8"), Color("cdbfae"), Color("53728a"), Color("f1c982"),
	Color("bb6553"), Color("79788a"), Color("69968e"), Color("d9dbdb")]


static func _spectator_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Seated torso, shoulder line, neck, head and hair. Facing local -X.
	var previous := PackedVector3Array()
	for profile: Array in [[.0,.18,.21,.0,"45454b"], [.24,.19,.25,-.04,"9296a0"], [.405,.155,.24,-.06,"acb0b5"],
			[.48,.13,.12,-.07,"a6aab1"], [.53,.08,.08,-.08,"925c49"],
			[.655,.105,.108,-.1,"e1b697"], [.73,.123,.122,-.09,"423c3a"], [.8,.001,.001,-.09,"2b2521"]]:
		var ring := PackedVector3Array()
		for k in 6:
			var angle := TAU*k/6
			ring.append(Vector3(profile[3]+cos(angle)*profile[1],profile[0],sin(angle)*profile[2]))
		if not previous.is_empty():
			st.set_color(Color(profile[4]))
			for k in 6:
				var adjacent := (k+1)%6
				for point in [previous[k],previous[adjacent],ring[k],ring[k],previous[adjacent],ring[adjacent]]:
					st.add_vertex(point)
		previous = ring
	st.generate_normals()
	st.index()
	return st.commit()


static func _crowd_section(track: Node3D, mesh: Mesh, poses: Array[Transform3D], colours: Array[Color]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
		mm.set_instance_color(i,colours[i])
	var group := MultiMeshInstance3D.new()
	group.multimesh = mm
	var fabric := TrackBuilder._flat(Color.WHITE)
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	group.material_override = fabric
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.visibility_range_end = 255
	track.add_child(group)


static func _pit_bay(groups: Dictionary, t: Transform3D, j: int) -> void:
	# Timing balcony, louvred garage shutters and pit lane work line.
	_piece(groups,1,t,Vector3(-10.45,.016,0),Vector3(.12,.014,6.06))
	_piece(groups,0,t,Vector3(-14.73,4.66,0),Vector3(.29,.51,6.01))
	_piece(groups,2,t,Vector3(-13.1,4.86,0),Vector3(.075,.08,6.05))
	for k in 4:
		var z := 1.5*k-2.25
		_piece(groups,3,t,Vector3(-14.78,5.47,z),Vector3(.17,2.0,.085))
		_piece(groups,2,t,Vector3(-13.1,4.61,z),Vector3(.07,.52,.07))
		if posmod(j,4)==1:
			_piece(groups,3,t,Vector3(-16.39,.4+k*.72,0),Vector3(.19,.68,5.26))
	_piece(groups,0,t,Vector3(-16.03,3.36,0),Vector3(.7,.13,5.51))
	_piece(groups,1,t,Vector3(-15.74,3.75,-2.14),Vector3(.26,.56,.84))
	# Alternating diagonals tie the high cantilever to the lower chord.
	for k in 6:
		_piece(groups,3,t,Vector3(8.45+k*1.49,11.96,2.9),Vector3(1.81,.105,.11),.57 if k%2 else -.57)
	_piece(groups,3,t,Vector3(8,11.48,0),Vector3(.15,.15,6.04))
	_piece(groups,3,t,Vector3(7.22,1.08,0),Vector3(.28,2.16,6.04))
	_piece(groups,1,t,Vector3(7.04,1.68,0),Vector3(.19,.59,6.04))
	_piece(groups,3,t,Vector3(7.16,2.77,0),Vector3(.09,.09,6.04))
	_piece(groups,3,t,Vector3(7.16,2.36,2.89),Vector3(.08,.88,.08))


# Orient the start signal along the actual race direction. The five-metre
# clear span is above the road, both uprights sit behind the race fences.
static func _grid(track: Node3D, path: TrackPath) -> void:
	var t := path.transform_at(76.0)
	var w := path.rail(path.index_at(76.0))+.68
	var groups := {}
	for side in [-1,1]:
		_piece(groups,3,t,Vector3(side*w,3.32,0),Vector3(.28,6.64,.39))
	_piece(groups,0,t,Vector3(0,6.58,0),Vector3(w*2+.3,.32,.44))
	_piece(groups,0,t,Vector3(0,5.9,0),Vector3(5.18,1.48,.52))
	_piece(groups,1,t,Vector3(0,6.48,.29),Vector3(5.18,.07,.11))
	_flush(track,groups,"GridFrame")
	var lenses: Array[Transform3D] = []
	for col in 3:
		for row in 2:
			lenses.append(Transform3D(Basis.IDENTITY,Vector3((col-1)*1.46,5.53+row*.64,.29)))
	var lens := SphereMesh.new()
	lens.radius = .29
	lens.height = .58
	lens.radial_segments = 12
	lens.rings = 5
	var red := TrackBuilder._flat(Color("ff2416"))
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var lights := TrackBuilder._multimesh("GridLights",lens,lenses,red)
	lights.transform = t
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.multimesh.visible_instance_count = 0
	track.add_child(lights)


static func set_grid_lights(track: Node, seconds: int) -> void:
	if track == null: return
	var lights := track.get_node_or_null("GridLights") as MultiMeshInstance3D
	if lights:
		lights.multimesh.visible_instance_count = (4-seconds)*2 if seconds in [1,2,3] else 0


# Anchor both edges to the actual variable road width. Interpolate the
# sampled edges, not the centre tangent, so stripes meet on the tight apex.
static func _lisboa_edge(path: TrackPath, metres: float, side: float, inset: float) -> Vector3:
	var sample := metres / path.length * (path.count()-1)
	var i := floori(sample)
	var a := path.positions[i] + path.right(i)*side*(path.rail(i)-inset)
	var b := path.positions[i+1] + path.right(i+1)*side*(path.rail(i+1)-inset)
	return a.lerp(b, sample-i)


static func _paint_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color) -> void:
	st.set_color(paint)
	var normal := (b-a).cross(c-a).normalized()
	st.set_normal(-normal if normal.y < -.5 else normal)
	for p in [a,b,c,c,b,d]:
		st.add_vertex(p)


static func _lisboa(track: Node3D, path: TrackPath) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color("dedad1")
	var red := Color("ad2026")
	var yellow := Color("eeb632")
	var up := Vector3.UP
	# Oblique outer barrier bands. Short subdivisions follow the guardrail
	# arc and the lip leaves the existing catch fence in place.
	for j in 92:
		var s := 1815.0+j
		var shade := red if j%2 else white
		for part in 4:
			var a := s+part*.25
			var b := a+.25
			_paint_quad(st, _lisboa_edge(path,a,-1,.17), _lisboa_edge(path,b,-1,.17),
				_lisboa_edge(path,a+.56,-1,.17)+up*.87, _lisboa_edge(path,b+.56,-1,.17)+up*.87, shade)
			_paint_quad(st, _lisboa_edge(path,a+.56,-1,.17)+up*.87, _lisboa_edge(path,b+.56,-1,.17)+up*.87,
				_lisboa_edge(path,a+.56,-1,-.09)+up*.87, _lisboa_edge(path,b+.56,-1,-.09)+up*.87, shade)
	# Flat paint inside the turn. No change to wheel contact or collision.
	for j in 72:
		var s := 1819.0+j
		var width := .55*smoothstep(0,10,j)*(1.0-smoothstep(62,72,j))
		var next := .55*smoothstep(0,10,j+1)*(1.0-smoothstep(62,72,j+1))
		_paint_quad(st,_lisboa_edge(path,s,1,.21)+up*.025,_lisboa_edge(path,s+1,1,.21)+up*.025,
			_lisboa_edge(path,s,1,.21+width)+up*.025,_lisboa_edge(path,s+1,1,.21+next)+up*.025,white if j%2 else red)
		_paint_quad(st,_lisboa_edge(path,s,1,.19+width)+up*.034,_lisboa_edge(path,s+1,1,.19+next)+up*.034,
			_lisboa_edge(path,s,1,.29+width)+up*.034,_lisboa_edge(path,s+1,1,.29+next)+up*.034,yellow)
	var paint := TrackBuilder._flat(Color.WHITE)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var markings := MeshInstance3D.new()
	markings.name = "LisboaMarkings"
	markings.mesh = st.commit()
	markings.material_override = paint
	markings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	markings.visibility_range_end = 320
	track.add_child(markings)
	# Same origin, row pitch and aisle intervals as the baked Lisboa stand.
	var poses: Array[Transform3D] = []
	var colours: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 151835
	for bay in 12:
		for row in 12:
			for col in 10:
				if (bay%3 == 0 and col < 2) or rng.randf() < .23: continue
				var pos := Vector3(-642.61+bay*7+col*.69,5.18+row*.477,-286.8+row*.75)
				var turn := Basis(Vector3.UP,-PI*.5+rng.randf_range(-.39,.39))
				poses.append(Transform3D(turn.scaled(Vector3(1,rng.randf_range(.85,1.15),1)),pos))
				colours.append(FAN_COLOURS[rng.randi_range(0,FAN_COLOURS.size()-1)].darkened(.12+row*.019))
	_crowd_section(track,_spectator_mesh(),poses,colours)
