class_name GuiaScenery
extends RefCounted
## A single georeferenced city, viewed from either direction. All district
## data lives in the optional Macau pack. Only race furniture is procedural.
# Elevated seating behind the catch wall sees the sky and fixed lamps.
# Reserve this visual layer for objects above the headlamp cut-off.
const SHELTERED_TIER := 1 << 2
const PREFIX := "res://game/assets/models/trk15_"
# The offline street builder and the two close-range mirror planes share
# the same centre lines. Each pair is world X and underside elevation.
const CROSSINGS := Vector4(-153.07, 9.47, -221.59, 9.38)
# Midpoint Z, axis skew, carriageway width and half-length of the flat span.
const DECK := Vector4(-296.5, 0.00423, 5.16, 17.0)
const PAINT := ["202732", "eab22b", "edece3", "52595d", "6a878f", "bb332a", "a1937d"]


static func install(track: Node3D, path: TrackPath, theme: Dictionary, def: Dictionary) -> void:
	_install_light(track, theme)
	var terrain := load(PREFIX + "terrain.res") as MeshLibrary
	var soil := ShaderMaterial.new()
	soil.shader = load("res://game/assets/shaders/guia_ground.gdshader")
	var land := load(PREFIX + "plan.res") as Image
	if not land.has_mipmaps():
		land.generate_mipmaps()
	soil.set_shader_parameter("land_use", ImageTexture.create_from_image(land))
	soil.set_shader_parameter("paving", TrackBuilder.ph(theme.ground_tex))
	soil.set_shader_parameter("lawn", TrackBuilder.ph("leafy_grass_diffuse_1k.jpg"))
	soil.set_shader_parameter("wet", theme.get("rain", false))
	_bind_light(track, soil)
	for id in terrain.get_item_list():
		var cell := MeshInstance3D.new()
		cell.name = "Terrain" + str(id)
		cell.mesh = terrain.get_item_mesh(id)
		cell.material_override = soil
		cell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(cell)
	var shell := ShaderMaterial.new()
	shell.shader = load("res://game/assets/shaders/guia.gdshader")
	var chart := "porches.res" if theme.fill_light else "arcades.res"
	shell.set_shader_parameter("arcade_light", ImageTexture.create_from_image(load(PREFIX+chart) as Image))
	shell.set_shader_parameter("aggregate", TrackBuilder.ph("asphalt_02_rough_1k.jpg"))
	shell.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	shell.set_shader_parameter("lit", theme.lamps_lit)
	shell.set_shader_parameter("deck", TrackBuilder.ph(theme.sky))
	shell.set_shader_parameter("celestial", TrackTheme.sky_frame(theme))
	shell.set_shader_parameter("twilight", theme.twilight)
	shell.set_shader_parameter("sky_energy", theme.sky_energy)
	shell.set_shader_parameter("night", theme.fill_light)
	_bind_light(track, shell)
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
			if group == "district" and library.get_item_name(id) == "LisboaTier":
				mi.layers = SHELTERED_TIER
			# The imported podium is part of the hotel mesh, with no UV
			# chart. Keep the rest of the landmarks on the shared material.
			if group == "landmarks" and library.get_item_name(id) == "president-hotel":
				var hotel := mat.duplicate() as ShaderMaterial
				hotel.set_shader_parameter("presidente", true)
				mi.material_override = hotel
			mi.visibility_range_end = 830.0 if group == "landmarks" else 690.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			track.add_child(mi)
			if group == "district" and not track.has_meta("guia_facade"):
				track.set_meta("guia_facade", mi)
	var grove := load(Grove.LIBRARY) as MeshLibrary
	var canopy := Grove.canopy(grove, theme, TrackBuilder.tex("dapple"), TrackBuilder._cloud_shadow(theme))
	var light: Dictionary = track.get_meta("guia_light")
	if light.has("city_lamps"):
		canopy.set_shader_parameter("street_halo", light.city_lamps)
		canopy.set_shader_parameter("lamp_return", light.lamp_tint)
		canopy.set_shader_parameter("halo_uv", light.city_uv)
		canopy.set_shader_parameter("land_height", light.city_roofs)
		canopy.set_shader_parameter("hill_lamps", true)
	var woods := (load(PREFIX + "woods.res") as TreeField).duplicate() as TreeField
	woods.mesh = grove.get_item_mesh(Grove.CROWN) as ArrayMesh
	Grove.cells(track, woods, "GuiaHill", canopy)
	track.set_meta("shutter_materials", [canopy, track.get_meta("road_material")])
	var forward := path.reversed() if def.get("reverse_sun", false) else path
	_road_support(track, forward, true)
	_grid(track, path)
	TrackCatalog.Melco.install(track, forward)
	_safety_screen(track, forward, theme)
	_furniture(track, forward)
	_lisboa(track, forward, theme.get("rain",false))
	var runoff := track.get_meta("runoff") as LisboaRunoff
	runoff.install(track)


## The two compressed images live in course_trk15.pck. The world origin is
## independent of which way the vehicle is travelling and of distance driven.
static func _install_light(track: Node3D, theme: Dictionary, prefix: String = PREFIX) -> void:
	var survey := load(prefix + "light.res") as StreetSurvey
	var roofs := ImageTexture.create_from_image(survey.roofs)
	var road: ShaderMaterial = track.get_meta("road_material")
	track.set_meta("street_roofs", roofs)
	track.set_meta("street_uv", survey.uv)
	road.set_shader_parameter("street_roofs", roofs)
	road.set_shader_parameter("street_uv", survey.uv)
	road.set_shader_parameter("street_relief", true)
	var channel := Vector3.ZERO
	if RoadSun.available(theme):
		channel = {"day": Vector3.RIGHT, "dusk": Vector3.UP, "dawn": Vector3.BACK}[RoadSun.light_key(theme)]
	var pavement := survey.pavement
	if track.has_meta("runoff"):
		var bay := track.get_meta("runoff") as LisboaRunoff
		bay.set_horizon(pavement, survey.uv, channel)
	var params := {
		"city_uv": survey.uv, "city_roofs": roofs, "sun_channel": channel,
		"city_horizon": ImageTexture.create_from_image(pavement),
	}
	if theme.lamps_lit and track.has_meta("wet_lighting"):
		var lamps: WetLighting = track.get_meta("wet_lighting")
		var size := Vector2i(roofs.get_width()/2, roofs.get_height()/2)
		params["city_lamps"] = ImageTexture.create_from_image(survey.lamp_chart(lamps, size))
		params["lamp_tint"] = lamps.colour * (1.0 if theme.fill_light else .28)
	track.set_meta("guia_light", params)
	track.set_meta("guia_night", theme.fill_light)
	if prefix != PREFIX:
		return
	var dome := "facets.res"
	if theme.lamps_lit:
		dome = "lit_facets.res" if theme.fill_light else "dusk_facets.res"
	# Preserve the prior roof profile if an older content pack is in use.
	var image := reflection_image(PREFIX+dome)
	if image != null:
		track.set_meta("guia_domes", ImageTexture.create_from_image(image))


## Lossless WebP stores the original alpha and coverage-weighted colour.
## Decode only the selected time of day. Mipmaps would bleed between tiles.
static func reflection_image(resource_path: String) -> Image:
	if not ResourceLoader.exists(resource_path):
		return null
	var sheet := load(resource_path)
	if not sheet or not sheet.has_meta("dome_webp"):
		return null
	var data: Variant = sheet.get_meta("dome_webp")
	if not data is PackedByteArray or data.is_empty():
		return null
	var image := Image.new()
	if image.load_webp_from_buffer(data) != OK:
		return null
	if image.get_size() != Vector2i(2304, 1536) or image.get_format() != Image.FORMAT_RGBA8:
		return null
	return image


static func _bind_light(track: Node3D, material: ShaderMaterial) -> void:
	var params: Dictionary = track.get_meta("guia_light")
	for key: String in params:
		material.set_shader_parameter(key, params[key])


static func _stand_finish(track: Node3D, paint: int) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://game/assets/shaders/guia_paddock.gdshader")
	material.set_shader_parameter("paint", Color(PAINT[paint]) if paint >= 0 else Color.WHITE)
	material.set_shader_parameter("glazing", paint == 4)
	material.set_shader_parameter("crowd", paint < 0)
	material.set_shader_parameter("night", track.get_meta("guia_night"))
	_bind_light(track, material)
	return material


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
		if title == "Paddock":
			mi.material_override = _stand_finish(track,paint)
		if title.begins_with("GuiaCut") and paint == 3:
			mi.material_override = _stone()
			track.set_meta("guia_cut", mi)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 590.0
		track.add_child(mi)


static func _paddock(track: Node3D, path: TrackPath) -> Dictionary:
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
	return groups


## The offline reflection survey consumes the exact same boxes before they
## are uploaded. The headless renderer cannot read back MultiMesh transforms.
static func _furniture(track: Node3D, path: TrackPath, submit: Callable = Callable()) -> void:
	if not submit.is_valid():
		submit = func(batch: Dictionary, name: String) -> void: _flush(track, batch, name)
	var groups := _paddock(track, path)
	submit.call(groups, "Paddock")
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
		submit.call(groups, "Bridge" + str(i))
	# Retaining cuts and capstones along the climb. Leave the view across
	# the hairpin open and the road surface continuous.
	for bounds: Vector2 in [Vector2(2226,2258), Vector2(2518,2578), Vector2(3290,3326), Vector2(3346,3404), Vector2(4278,4424), Vector2(4650,4850)]:
		groups.clear()
		for i in range(path.index_at(bounds.x), path.index_at(bounds.y)):
			var h := (2.35 if bounds.x > 4600 else 3.45) + sin(i*.025)*1.12
			if bounds.x >= 3290 and bounds.x < 3700:
				h = 1.93 + .65*sin(i*.063)
			var p := path.transform_at(path.distance_at(i))
			var side := 1.0 if bounds.x > 4600 else -1.0
			var x := (path.rail(i) + 1.17) * side
			_piece(groups, 3, p, Vector3(x, h*.5-.5, 0), Vector3(1,h+1,3.1))
			_piece(groups, 6, p, Vector3(x, h, 0), Vector3(1.17,.23,3.12))
			if i%4 == 0:
				_piece(groups, 6, p, Vector3(x-side*.52, h*.5, 0), Vector3(.17,h,.28))
		submit.call(groups, "GuiaCut" + str(bounds.x))

## The curved support is a shared six-sided steel tube. The diagonal return
## at its head stays outside the innermost face of the crash barrier.
static func _fence_post() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 6
	var rings := [Vector3(.20,.74,0),Vector3(.20,2.94,0),Vector3(-.075,3.29,0)]
	for k in rings.size():
		for j in N:
			var phi := TAU * j / N
			var n := Vector3(cos(phi),0,sin(phi))
			if k > 0:
				n = n.rotated(Vector3.BACK,.33 if k == 1 else .666)
			st.set_normal(n)
			st.add_vertex(rings[k] + n * .042)
			if k > 0:
				var a := (k-1)*N + j
				var b := (k-1)*N + (j+1)%N
				for index: int in [a,b,a+N,a+N,b,b+N]:
					st.add_index(index)
	# A closed top prevents a pinhole of sky when viewed from above.
	for j in range(1,N-1):
		for i: int in [0,j+1,j]:
			st.add_index(N*2+i)
	return st.commit()


static func _safety_screen(track: Node3D, forward: TrackPath, theme: Dictionary) -> void:
	var posts: Array[Transform3D] = []
	var steel := _stand_finish(track,3)
	steel.set_shader_parameter("paint", Color("959ea5"))
	var tube := _fence_post()
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var section := 0
	var count := forward.count()
	for side: float in [-1.,1.]:
		var start := 0 if side < 0 else count * 3
		var linked := false
		for i in count:
			var s := forward.distance_at(i)
			var outward := forward.right(i) * side
			var base := forward.positions[i] + outward * forward.rail(i,side)
			base.y += TrackCatalog.Melco.crossfall(forward,i)*forward.rail(i,side)*side
			# One catch screen follows the uphill edge of the shared divider,
			# leaving the yellow nose and the lower arm open for sight lines.
			var gap := side > 0.0 and s > 4584.0 and s < 4620.0
			if side < 0. and i > LisboaRunoff.FIRST and i < LisboaRunoff.LAST:
				gap=true
			for j in 3:
				var inset := .16 if j < 2 else -.098
				var height := .80 if j == 0 else (2.94 if j == 1 else 3.27)
				mesh.set_uv(Vector2(s,height))
				mesh.set_normal(-outward)
				mesh.add_vertex(base + outward*inset + Vector3.UP*height)
				if linked and not gap and j > 0:
					var b := start + i*3 + j
					for idx: int in [b-4,b-3,b-1,b-1,b-3,b]:
						mesh.add_index(idx)
			linked = not gap
			if not gap and i % 2 == 0 and i < count-1:
				var basis := Basis(outward,Vector3.UP,outward.cross(Vector3.UP))
				posts.append(Transform3D(basis,base))
			if (i % 96 == 95 or i == count-1) and not posts.is_empty():
				var batch := TrackBuilder._multimesh("GuiaFence" + str(section),tube,posts,steel)
				batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				batch.visibility_range_end = 285.0
				track.add_child(batch)
				posts.clear()
				section += 1
	var screen := MeshInstance3D.new()
	var wire := ShaderMaterial.new()
	wire.shader = load("res://game/assets/shaders/guia_fence.gdshader")
	wire.set_shader_parameter("night", theme.fill_light)
	wire.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	_bind_light(track, wire)
	screen.name = "CatchFence"
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.material_override = wire
	screen.mesh = mesh.commit()
	track.add_child(screen)


static func _stone() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/guia_cut.gdshader")
	mat.set_shader_parameter("blocks", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	mat.set_shader_parameter("stains", TrackBuilder.tex("dapple"))
	return mat


## The two arms overhang the same ground cells at Melco. A continuous
## retaining face meets the edge of the upper deck, even in the return view.
## The Hong Kong routes also use these walls, without the Melco bank.
static func _road_support(track: Node3D, path: TrackPath, bank_at_melco := false) -> void:
	var material := _stone()
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in path.count():
			var normal := path.right(i) * side
			var top := path.positions[i] + normal * (path.rail(i,side) + 0.12)
			if bank_at_melco:
				top.y += TrackCatalog.Melco.crossfall(path,i)*(path.rail(i,side)+.12)*side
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


# A shared seated figure with separate shirt, head and two articulated arms.
# UV.x identifies the material, UV.y is -1 or 1 only on the moving limb.
const FAN_COLOURS := [Color("4576bd"), Color("e8d4a0"), Color("255880"), Color("f1b52c"),
	Color("d54d36"), Color("373749"), Color("328e75"), Color("f1eeeb"), Color("273039")]


static func _fan_band(st: SurfaceTool, a: PackedVector3Array, b: PackedVector3Array, tint: Color, slot: int, arm: float = 0.) -> void:
	st.set_color(tint)
	st.set_uv(Vector2(slot,arm))
	for k in a.size():
		var j := (k+1)%a.size()
		for point: Vector3 in [a[k],a[j],b[k],b[k],a[j],b[j]]:
			st.add_vertex(point)


static func _spectator_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Facing local -X. Separate neck and temples keep the cap and jaw legible.
	var previous := PackedVector3Array()
	for profile: Array in [[.0,.13,.16,.0,"555660",0], [.17,.141,.169,-.04,"b3b7c2",0],
			[.405,.129,.205,-.082,"ffffff",0], [.475,.10,.122,-.083,"f4f5f5",0],
			[.522,.063,.067,-.105,"ffffff",1], [.555,.101,.086,-.129,"ffffff",1],
			[.686,.108,.108,-.112,"ffffff",1], [.764,.113,.109,-.104,"ffffff",2],
			[.80,.009,.009,-.103,"ffffff",2]]:
		var ring := PackedVector3Array()
		for k in 6:
			var angle := TAU*k/6.0
			ring.append(Vector3(profile[3]+cos(angle)*profile[1],profile[0],sin(angle)*profile[2]))
		if not previous.is_empty():
			_fan_band(st,previous,ring,Color(profile[4]),profile[5])
		previous = ring
	# Short sleeve, exposed forearm and hand. A shared pivot allows a few
	# fans to cheer while others sit with their hands on their knees.
	for side: float in [-1.0,1.0]:
		var knots := PackedVector3Array([Vector3(-.063,.398,.174*side),
			Vector3(-.095,.234,.211*side), Vector3(-.136,.164,.223*side),
			Vector3(-.344,.146,.17*side), Vector3(-.40,.164,.166*side)])
		previous.clear()
		for j in knots.size():
			var axis := (knots[mini(j+1,knots.size()-1)]-knots[maxi(j-1,0)]).normalized()
			var right := axis.cross(Vector3.UP).normalized()
			var front := right.cross(axis)
			var radius: float = [.079,.069,.058,.043,.022][j]
			var ring := PackedVector3Array()
			for k in 3:
				var angle := TAU*k/3.0
				ring.append(knots[j]+(cos(angle)*right+sin(angle)*front)*radius)
			if j>0:
				_fan_band(st,previous,ring,Color.WHITE,0 if j == 1 else 1,side)
			previous = ring
	st.generate_normals()
	st.index()
	return st.commit()


static func _crowd_section(track: Node3D, mesh: Mesh, poses: Array[Transform3D], colours: Array[Color], sheltered := false) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(poses[0].origin) if poses.size() > 0 else 151
	mm.mesh = mesh
	mm.instance_count = poses.size()
	for i in poses.size():
		mm.set_instance_transform(i,poses[i])
		mm.set_instance_color(i,colours[i])
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
	var group := MultiMeshInstance3D.new()
	group.multimesh = mm
	if track.has_meta("guia_light"):
		var material := _stand_finish(track,-1)
		if sheltered:
			group.layers = SHELTERED_TIER
			material.set_shader_parameter("lisboa_tier",true)
		group.material_override = material
		if not poses.is_empty() and not track.has_meta("guia_crowd"):
			track.set_meta("guia_crowd", group)
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.extra_cull_margin = .65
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


# Race furniture moves between forward and reverse starts. Keep the real
# panel centre, width, facing and height for this race only. A fixed bake
# would leave spurious blue timing banners on the opposite route.
static func register_gate(track: Node3D, frame: Transform3D, y: float, width: float, height: float,
		kind: int, support: float) -> void:
	if not track.has_meta("guia_domes"):
		return
	var centre := frame * Vector3(0, y, 0)
	var gates: Array = track.get_meta("guia_gates", [])
	var local := Transform3D(frame.basis, centre).affine_inverse()
	var bounds := Vector4(width * .5, height * .5, kind, support)
	gates.append({"centre": centre, "local": local, "bounds": bounds})
	track.set_meta("guia_gates", gates)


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
	register_gate(track, t, 5.9, 5.18, 1.48, 0, w)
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
	var a := path.positions[i] + path.right(i)*side*(path.rail(i,side)-inset)
	var b := path.positions[i+1] + path.right(i+1)*side*(path.rail(i+1,side)-inset)
	return a.lerp(b, sample-i)


static func _paint_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, paint: Color, s: float, span: float) -> void:
	st.set_color(paint)
	var normal := (b-a).cross(c-a).normalized()
	st.set_normal(-normal if normal.y < -.5 else normal)
	var up := c.y-a.y > .4
	var points := [a,b,c,d]
	for k: int in [0,1,2,2,1,3]:
		var station := s + (span if k%2 else 0.0)
		var h := .0
		if k >= 2:
			station += .56 if up else .0
			h = .87 if up else c.distance_to(a)
		st.set_uv(Vector2(station,h))
		st.add_vertex(points[k])


static func _lisboa(track: Node3D, path: TrackPath, wet: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color("dedad1")
	var red := Color("ad2026")
	var up := Vector3.UP
	# Oblique outer barrier bands. Short subdivisions follow the guardrail
	# arc and the lip leaves the existing catch fence in place.
	for j in 92:
		var s := 1815.0+j
		var shade := red if j%2 else white
		for part in 4:
			var a := s+part*.25
			var b := a+.25
			if b+.56>path.distance_at(LisboaRunoff.FIRST) and a<path.distance_at(LisboaRunoff.LAST):
				continue
			_paint_quad(st, _lisboa_edge(path,a,-1,.17), _lisboa_edge(path,b,-1,.17),
				_lisboa_edge(path,a+.56,-1,.17)+up*.87, _lisboa_edge(path,b+.56,-1,.17)+up*.87, shade,a,.25)
			_paint_quad(st, _lisboa_edge(path,a+.56,-1,.17)+up*.87, _lisboa_edge(path,b+.56,-1,.17)+up*.87,
				_lisboa_edge(path,a+.56,-1,-.09)+up*.87, _lisboa_edge(path,b+.56,-1,-.09)+up*.87, shade,a+.56,.25)
	# The inside kerb and zebra crossing now live in the road surface.
	# Keep only the vertical concrete barrier and its exposed top here.
	var paint := ShaderMaterial.new()
	paint.shader = load("res://game/assets/shaders/guia_markings.gdshader")
	paint.set_shader_parameter("aggregate", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	paint.set_shader_parameter("grain", TrackBuilder.tex("dapple"))
	paint.set_shader_parameter("wet",wet)
	paint.set_shader_parameter("night",track.get_meta("guia_night"))
	_bind_light(track,paint)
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
	_crowd_section(track,_spectator_mesh(),poses,colours,true)
