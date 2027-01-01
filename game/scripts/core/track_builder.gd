class_name TrackBuilder
extends RefCounted
## Runtime construction of a track from its TrackPath (cheap ribbons + collision), plus the
## offline-baked terrain/trees (tools/bake_trk01.gd). World units = metres.

const RAIL_OFFSET := TrackPath.DEFAULT_RAIL        ## m from centreline
const SIGN_OFFSET := RAIL_OFFSET + 0.69
const SHOULDER_OUT := 4.7
const COLLISION_HALF_WIDTH := 5.2
const TEX_DIR := "res://game/assets/textures/"
const Shuto := preload("res://game/scripts/core/shuto.gd")
const HongKong := preload("res://game/scripts/core/hong_kong.gd")

static var _tex_cache: Dictionary = {}


## Imported (VRAM-compressed) CC0 texture from game/assets/textures/ph/.
static var _def: Dictionary = {}      ## course being built (tunnel spans for the roadside dressing)


## No lamp posts or chevron boards inside a tunnel (they poked through its walls).
static func _in_tunnel(path: TrackPath, i: int) -> bool:
	return TrackCatalog.in_tunnel(_def, path.distance_at(i), 6.0)


static func ph(file: String) -> Texture2D:
	return load(TEX_DIR + "ph/" + file) as Texture2D


## Baked Image resource -> ImageTexture (cached). Returns null if the bake is missing.
static func tex(name: String) -> ImageTexture:
	if _tex_cache.has(name):
		return _tex_cache[name]
	var path := TEX_DIR + name + ".res"
	var t: ImageTexture = null
	if ResourceLoader.exists(path):
		t = ImageTexture.create_from_image(load(path) as Image)
	else:
		push_warning("texture not baked: %s (run tools/bake_textures.gd)" % name)
	_tex_cache[name] = t
	return t


static func build(root: Node3D, path: TrackPath, def: Dictionary, theme: Dictionary) -> void:
	var track := Node3D.new()
	track.name = "Track"
	root.add_child(track)
	_def = def
	if def.get("guia",false):
		track.set_meta("runoff",LisboaRunoff.new(path,def.get("reverse_sun",false)))
	var hw := TrackCatalog.ROAD_WIDTH * 0.5
	_road(track, path, hw, theme, def)
	RoadSun.install(track, def, path, theme)
	var shuto: bool = def.get("shuto", false)
	if not shuto:
		_rails(track, path, theme)
	var circuit := bool(def.get("circuit", false))
	if circuit and path.widths.is_empty():
		_kerbs(track, path, hw)
	_collision(track, path, not circuit)
	# Reserve a clear view of the actual signs for this run, including wet and reverse routes.
	var verge := SignVerge.new()
	if not shuto:
		_chevrons(track, path, chevron_radius(theme), def, verge)
		_brake_boards(track, path, verge)
	_lamps(track, path, theme, verge)
	if def.get("guia", false):
		GuiaScenery.install(track, path, theme, def)
	elif shuto:
		Shuto.install(track, path, theme, def)
	elif def.get("hong_kong", false):
		HongKong.install(track, path, theme, def)
	elif bool((theme["bake"] as Dictionary).get("buildings", false)):
		_street_furniture(track, path, int(theme["lamp_step"]), circuit)
		_shopfronts(track, path, TrackCatalog.file_key(def), theme["fill_light"], def.get("reverse_sun", false))
	else:
		_landmarks(track, path)
	if float(theme["frost"]) > 0.0:
		_snow_poles(track, path, verge)
	if not shuto and not def.get("hong_kong", false):
		for t: Array in def.get("tunnels", []):
			_tunnel(track, path, float(t[0]), float(t[1]), theme)
	# Where the race director puts the line and the sector splits (RaceDirector.start: finish 40 m
	# before the end of the raced road, two splits between the grid and the finish).
	var laps := int(def.get("laps", 1))
	var race_len := path.length * laps
	var start_s := 22.0
	var finish_s := race_len + start_s if path.closed_survey else race_len - FINISH_BEFORE_END_M
	if circuit:
		_gantry(track, path, fposmod(finish_s, path.length), "finish", "START / FINISH  起終點")
	else:
		_gantry(track, path, 30.0, "start", "START  起點")
		_gantry(track, path, finish_s, "finish", "FINISH  終點")
	for k in range(1, 3):
		var cs := start_s + (finish_s - start_s) * k / 3.0
		_gantry(track, path, fposmod(cs, path.length), "checkpoint", "CHECKPOINT  檢查站", verge)
	if not path.widths.is_empty():
		return
	_baked(track, TrackCatalog.file_key(def), theme, path, verge)
	PassScenery.install(track, path, def, theme)
	if float(theme.get("sea", 0.0)) > 0.0:
		_sea(track, path, theme)


## City streets: hydrants and bins on the pavement (Poly Haven scans, CC0, reduced by
## tools/blender/prep_prop.py) and advertising boards for invented brands (Loc.AD_BOARDS).
const PROPS_DIR := "res://game/assets/models/props/"
const CITY_PRINTS := TEX_DIR + "city_roadside.png"
const PAVEMENT_Y := 0.0          ## pavement height above the road centreline in the city

const FIRST_LAMP := 10


static func _street_furniture(track: Node3D, path: TrackPath, lamp_step: int, circuit: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for def: Array in [["hydrant", 62.0, 6.1, 1.0, Color(0.6, 0.07, 0.05), 0.5, 0.0], ["trash_can", 41.0, 7.4, 1.0, Color(0.42, 0.44, 0.46), 0.42, 0.7]]:
		if not ResourceLoader.exists(PROPS_DIR + String(def[0]) + ".glb"):
			continue
		var scene := (load(PROPS_DIR + String(def[0]) + ".glb") as PackedScene).instantiate()
		var src := scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var xf: Array[Transform3D] = []
		var s := 40.0 + rng.randf() * 30.0
		while s < path.length - 30.0:
			var i := clampi(int(s / TrackPath.DS), 0, path.count() - 1)
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var p := path.positions[i] + path.right(i) * side * (float(def[2]) + rng.randf_range(-0.3, 0.3))
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(def[3])), p + Vector3(0, PAVEMENT_Y, 0)))
			s += float(def[1]) * rng.randf_range(0.7, 1.4)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = src.mesh
		mm.instance_count = xf.size()
		for k in xf.size():
			mm.set_instance_transform(k, xf[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = String(def[0]).capitalize().replace(" ", "")
		mmi.multimesh = mm
		# plain paint: Godot cannot read the JPEG Blender embeds in the GLB, and at this size the scan's texture adds little
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = def[4]
		pmat.roughness = float(def[5])
		pmat.metallic = float(def[6])
		mmi.material_override = pmat
		track.add_child(mmi)
		scene.free()
	# The panel projects over the verge. Its post stays on the pavement.
	# Read at city load time. Other themes do not fetch the pack.
	var atlas: Texture2D = load(CITY_PRINTS) if ResourceLoader.exists(CITY_PRINTS) else null
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.16, 0.17, 0.19)
	pole_mat.metallic = 0.6
	pole_mat.roughness = 0.5
	var keep_clear: PackedVector3Array = []
	var boards := Node3D.new()
	boards.name = "AdBoards"
	track.add_child(boards)
	var bs := 150.0
	var n := 0
	while bs < path.length - 60.0:
		var i := clampi(int(bs / TrackPath.DS), 0, path.count() - 1)
		# Keep the panel off the lamp head even on circuits with lamps on both sides.
		if (i - FIRST_LAMP) % lamp_step == 0:
			i -= 1
		var brand := n % Loc.AD_BOARDS.size()
		var ad: Array = Loc.AD_BOARDS[brand]
		var side := -1.0 if n % 2 == 0 else 1.0
		# On staggered streets a nearby lamp can cover the whole name on
		# approach. Use the other pavement. Stadium lights come in pairs.
		if not circuit and ((i - FIRST_LAMP) % lamp_step) * TrackPath.DS <= 16.0:
			var lamp := floori(float(i - FIRST_LAMP) / lamp_step)
			side = 1.0 if lamp % 2 == 0 else -1.0
		var holder := Node3D.new()
		# -Z of the holder points back up the road, so the board's face meets the driver
		holder.transform = Transform3D(Basis.looking_at(-path.forward(i) + path.right(i) * side * -0.25, Vector3.UP), path.positions[i] + path.right(i) * side * 4.8 + Vector3(0, PAVEMENT_Y, 0))
		boards.add_child(holder)
		keep_clear.append(holder.position)
		var w := 7.2
		var h := 3.3
		var top := 7.35
		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.16
		pm.bottom_radius = 0.2
		pm.height = top - h * 0.5
		pm.radial_segments = 8
		pole.mesh = pm
		pole.material_override = pole_mat
		pole.position = Vector3(-side * 0.9, pm.height * 0.5, 0.2)
		holder.add_child(pole)
		var frame := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(w + 0.3, h + 0.3, 0.3)
		frame.mesh = fb
		frame.material_override = pole_mat
		frame.position = Vector3(0, top, 0.16)
		holder.add_child(frame)
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w, h)
		face.mesh = qm
		var fmat := StandardMaterial3D.new()
		fmat.emission_enabled = true
		fmat.roughness = 0.72
		if atlas != null:
			# 480 x 220 visible pixels inside each 512 x 256 print slot.
			# The rest repeats edge pixels so mips do not borrow other posters.
			fmat.albedo_texture = atlas
			fmat.emission_texture = atlas
			# Light passes through the ink. Adding white lifts every dark colour.
			fmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			fmat.emission = Color.WHITE
			fmat.emission_energy_multiplier = 0.46
			fmat.uv1_scale = Vector3(480, 220, 1024) / 1024.0
			fmat.uv1_offset = Vector3(16 + 512 * (brand % 2), 18 + 256 * floori(brand * 0.5), 0) / 1024.0
			fmat.texture_repeat = false
		else:
			fmat.albedo_color = ad[2]
			fmat.emission = ad[2]
			fmat.emission_energy_multiplier = 0.55
		face.material_override = fmat
		face.position = Vector3(0, top, 0.0)
		face.rotation.y = PI                  # QuadMesh faces +Z; the driver is on the -Z side
		holder.add_child(face)
		if atlas == null:
			_board_labels(holder, ad, w, top)
		bs += rng.randf_range(170.0, 260.0)
		n += 1
	track.set_meta("ad_sites", keep_clear)


## Plain lettering for a missing print asset. Label3D.width alone does not
## fit the ink to the face when automatic wrapping is off.
static func _board_labels(holder: Node3D, ad: Array, width: float, top: float) -> void:
	var font: Font = load("res://game/assets/fonts/ui_tc.ttf")
	for line: Array in [[ad[0], 190, 0.42], [ad[1], 56, -0.95]]:
		var l := Label3D.new()
		l.text = String(line[0])
		l.font = font
		l.font_size = int(line[1])
		var advance := font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
		l.pixel_size = minf(0.0085, width * 0.90 / maxf(advance, 1.0))
		l.modulate = ad[3]
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.position = Vector3(0, top + float(line[2]), -0.03)
		l.rotation.y = PI
		holder.add_child(l)


## Shop names on the street-level signs (invented: no real brand).
const SHOP_NAMES: Array[String] = ["山道拉麵", "山道珈琲", "夜行書店", "白線洗衣", "八六車房", "月光茶室", "鐵橋燒鳥",
	"坂上藥房", "雲海麵包", "轉角士多", "急彎眼鏡", "霧谷花店", "銀杏文具", "晴雨傘舖", "星空唱片", "老街五金"]
const SHOP_W := 5.2               ## one shop unit along the street
const FRONT_LAT := 9.2            ## building fronts stand this far from the centreline (tools/bake_tracks.gd)

# Mapping follows SHOP_NAMES. A garage gets a shutter and tyres rather
# than randomly becoming a café on the return trip.
const FITTINGS := [0, 1, 3, 2, 2, 1, 0, 3, 1, 3, 1, 3, 3, 3, 1, 2]


## Model space to the doorway centre, metres above the pavement.
static func shop_mount() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * SHOP_W), Vector3(0, SHOP_W * .5, .7))


## Return the input arrays so the headless light baker can use the same
## transforms. The dummy renderer cannot read back MultiMesh matrices.
static func _shopfronts(track: Node3D, path: TrackPath, key: String, night: bool, reverse := false) -> Array:
	var file := "res://game/assets/models/%s_buildings.res" % key
	if not ResourceLoader.exists(file):
		return []
	var tf := load(file) as TreeField
	var boxes: Array[Transform3D] = []
	var centres: PackedVector2Array = PackedVector2Array()
	var reach: PackedFloat32Array = PackedFloat32Array()     # half the box's diagonal in plan
	var t := tf.transforms
	for k in tf.instance_count():
		var o := k * 12
		var xf := Transform3D(Basis(Vector3(t[o], t[o + 1], t[o + 2]), Vector3(t[o + 3], t[o + 4], t[o + 5]), Vector3(t[o + 6], t[o + 7], t[o + 8])), Vector3(t[o + 9], t[o + 10], t[o + 11]))
		if xf.basis.get_scale().y < 30.0:          # podiums (street blocks), not towers or the skyline
			boxes.append(xf.affine_inverse())
			centres.append(Vector2(xf.origin.x, xf.origin.z))
			var sc := xf.basis.get_scale()
			reach.append(Vector2(sc.x, sc.z).length() * 0.5)
	var parts := {"frame": [], "window": [], "sign": []}
	var cols := {"sign": [], "window": []}
	var shops := [[], [], [], []]
	var pigments := [[], [], [], []]
	var panes: Array[Color] = []
	var palette: Array[Color] = [Color(0.72, 0.12, 0.1), Color(0.1, 0.38, 0.3), Color(0.12, 0.22, 0.5), Color(0.82, 0.58, 0.12), Color(0.3, 0.3, 0.32), Color(0.55, 0.2, 0.45)]
	# One metre per texel on each side. Fill only where the geometry probe
	# actually found a wall. No reflection camera or per-frame light search.
	var frontage := Image.create(ceili(path.length), 2, false, Image.FORMAT_RGBA8)
	var signs := {}                                 # shop name -> sign face transforms
	var font: Font = load("res://game/assets/fonts/ui_tc.ttf")
	var board_sites: PackedVector3Array = track.get_meta("ad_sites", PackedVector3Array())
	var n := 0
	# Keep an address, type and awning colour attached to each facade.
	for street_side: float in [-1.0, 1.0]:
		var side := -street_side if reverse else street_side
		var s := 30.0
		while s < path.length - 30.0:
			var road_s := path.length - s if reverse else s
			# A 5.8 m lease interval rounded to the nearest 2 m station used
			# to put two 5 m shopfronts only 4 m apart. Fit between stations.
			var station := road_s * float(path.count() - 1) / path.length
			var i := floori(station)
			var centre := path.positions[i].lerp(path.positions[i+1], station-i)
			var lateral := path.right(i).lerp(path.right(i+1), station-i).normalized()
			var r := lateral * side
			var fwd := Vector3.UP.cross(lateral)
			# only the blocks that can reach this stretch (2026-11-23: every probe against every block
			# took 160 ms natively, seconds on a phone, while the course loaded)
			var c2 := Vector2(centre.x, centre.z)
			var near: Array[Transform3D] = []
			for bi in boxes.size():
				if c2.distance_to(centres[bi]) < 16.0 + SHOP_W + reach[bi]:
					near.append(boxes[bi])
			# the actual wall line here: march outward until the probe enters a building (the boxes are
			# not always square to the road), then check the whole unit width stands against it
			var front := -1.0
			var lat := 8.0
			while lat < 16.0 and front < 0.0:
				if _in_any(near, centre + r * lat + Vector3.UP * 2.0):
					front = lat
				lat += 0.15
			var ok := front > 0.0
			var base := centre + r * (front - 0.05) + Vector3(0, PAVEMENT_Y, 0)
			if ok:
				for f: float in [-0.45, 0.45]:
					ok = ok and _in_any(near, base + fwd * f * SHOP_W + r * 0.4 + Vector3.UP * 2.0) \
						and not _in_any(near, base + fwd * f * SHOP_W - r * 0.9 + Vector3.UP * 2.0)
			if ok:
				# The first positive probe can be up to 15 cm inside the
				# podium. Fit the shop to the nearest edge across its width.
				for f: float in [-0.45, 0.0, 0.45]:
					for _probe in 10:
						if not _in_any(near, base + fwd * f * SHOP_W + Vector3.UP * 2.0):
							break
						base -= r * 0.10
				base -= r * 0.12
				# unit frame: x along the street, y up, z toward the road
				var zt := -r                                    # toward the road
				var b := Basis(Vector3.UP.cross(zt), Vector3.UP, zt)   # right-handed (x = y × z): no mirrored text
				# On the inside of a bend the line of doorways is shorter
				# than the road centreline. Narrow a bay in that proportion.
				var arc := path.positions[i+1] - path.positions[i-1]
				var chord := arc + (path.right(i+1) - path.right(i-1)) * side * front
				b.x *= clampf(chord.length() / maxf(.01, arc.length()), .72, 1.0)
				var u := Transform3D(b, base)
				var fit: int = FITTINGS[n % SHOP_NAMES.size()]
				var col := palette[(n * 7 + int(street_side + 1.0)) % palette.size()].lerp(Color(0.39, 0.355, 0.326), 0.19)
				shops[fit].append(u * shop_mount())
				pigments[fit].append(col)
				# Hardware, metalwork and cloth share an instance. Door glass and
				# display panes share a second draw, including shuttered garages.
				var split := fit == 0
				var door_x := 0.0 if split else (1.63 if fit == 1 else -1.63)
				parts["window"].append(u * Transform3D(Basis.from_scale(Vector3(1.25, 2.24, .068)), Vector3(door_x, 1.195, .057)))
				cols["window"].append(col)
				panes.append(Color(float(fit), 1, float(n % 13), 1))
				parts["frame"].append(u * Transform3D(Basis.from_scale(Vector3(.053, .6, .099)), Vector3(door_x+.46, 1.17, .121)))
				for j in (2 if split else 1):
					var x := (float(j)*2-1)*1.489 if split else (-.63 if fit == 1 else .63)
					parts["window"].append(u * Transform3D(Basis.from_scale(Vector3(1.49 if split else 3.2, 1.99, .072)), Vector3(x, 1.302, .058)))
					cols["window"].append(col)
					panes.append(Color(float(fit), 0, float(n % 13), 1))
				var sign := u * Transform3D(Basis.IDENTITY, Vector3(0, 3.95, 0.08))
				var panel_size := Vector3(SHOP_W - 0.6, 0.85, 0.14)
				var lettering := Basis.IDENTITY
				var blade := n % 3 == 1 and front > 8.7
				if blade:
					var foot := u * Vector3(1.86, 0, 1.16)
					for site: Vector3 in board_sites:
						if site.distance_squared_to(foot) < 4.6*4.6:
							blade = false
							break
				if blade:
					# A blade sign shares the existing lettering batch, with a
					# smaller glyph advance for its four upright characters.
					var high := 5.03 + 0.38 * (n % 4)
					sign = u * Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3(1.86, high, 1.16))
					panel_size = Vector3(0.87, 2.76, 0.185)
					lettering = Basis.from_scale(Vector3.ONE * 0.92)
					for y: float in [-0.98, 0.98]:
						parts["frame"].append(u * Transform3D(Basis.from_scale(Vector3(0.11, 0.095, 0.85)), Vector3(1.86, high + y, 0.43)))
				parts["sign"].append(sign * Transform3D(Basis.from_scale(panel_size), Vector3.ZERO))
				cols["sign"].append(col.darkened(0.1 if blade else 0.54))
				var strip := Rect2i(roundi(road_s - SHOP_W * 0.5), 0 if side < 0.0 else 1, roundi(SHOP_W), 1)
				frontage.fill_rect(strip, col)
				var shop_name: String = SHOP_NAMES[n % SHOP_NAMES.size()]
				if not signs.has(shop_name):
					signs[shop_name] = [] as Array[Transform3D]
				(signs[shop_name] as Array[Transform3D]).append(sign * Transform3D(lettering, Vector3(0, 0, panel_size.z * 0.5 + 0.012)))
				n += 1
			s += SHOP_W + 0.6
	if n > 0:
		var road: ShaderMaterial = track.get_meta("road_material")
		road.set_shader_parameter("shop_lights", ImageTexture.create_from_image(frontage))
		road.set_shader_parameter("street", Vector2(FRONT_LAT, 1.0 / frontage.get_width()))
	# Sign lettering: one text mesh per shop name, instanced on every sign with that name (was a
	# Label3D per shop, a draw call each).
	var letters := ShaderMaterial.new()
	letters.shader = load("res://game/assets/shaders/shop_lettering.gdshader")
	var sign_node := Node3D.new()
	sign_node.name = "ShopSigns"
	track.add_child(sign_node)
	var baked: ArrayMesh = load(SIGN_MESHES) if ResourceLoader.exists(SIGN_MESHES) else null
	for shop_name: String in signs:
		var mesh: Mesh = null
		var k := SHOP_NAMES.find(shop_name)
		if baked != null and k >= 0 and k < baked.get_surface_count() and baked.surface_get_name(k) == shop_name:
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked.surface_get_arrays(k))
			mesh = am
		else:
			mesh = sign_text_mesh(shop_name, font)     # (not baked yet: slower, same result)
		var sm := _multimesh("Sign", mesh, signs[shop_name], letters)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sign_node.add_child(sm)
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	if not parts["frame"].is_empty():
		track.add_child(_multimesh("ShopFrame", box, Array(parts["frame"], TYPE_TRANSFORM3D, "", null), _flat(Color(.30, .295, .304))))
	var fittings := Node3D.new()
	fittings.name = "ShopFittings"
	track.add_child(fittings)
	var faces := ShaderMaterial.new()
	faces.shader = load("res://game/assets/shaders/shop_fittings.gdshader")
	faces.set_shader_parameter("night", night)
	var catalog := load("res://game/assets/models/city_forms.res") as MeshLibrary
	for fi in shops.size():
		if shops[fi].is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = catalog.get_item_mesh(9 + fi)
		batch.use_colors = true
		batch.instance_count = shops[fi].size()
		for index in batch.instance_count:
			batch.set_instance_transform(index, shops[fi][index])
			batch.set_instance_color(index, pigments[fi][index])
		var child := MultiMeshInstance3D.new()
		child.name = catalog.get_item_name(9 + fi)
		child.multimesh = batch
		child.material_override = faces
		fittings.add_child(child)
	for k: String in ["sign", "window"]:
		if (parts[k] as Array).is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = k == "window"
		mm.mesh = box
		mm.instance_count = (parts[k] as Array).size()
		for j in mm.instance_count:
			mm.set_instance_transform(j, parts[k][j])
			mm.set_instance_color(j, cols[k][j])
			if k == "window":
				mm.set_instance_custom_data(j, panes[j])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Shop" + k.capitalize()
		mi.multimesh = mm
		if k == "window":
			var glass := _shop_glass()
			glass.set_shader_parameter("night_light", 1.0 if night else 0.0)
			mi.material_override = glass
			track.add_child(mi)
			continue
		if k == "sign":
			var panel := ShaderMaterial.new()
			panel.shader = load("res://game/assets/shaders/sign_box.gdshader")
			panel.set_shader_parameter("night", night)
			mi.material_override = panel
		track.add_child(mi)
	return shops


const SIGN_MESHES := "res://game/assets/models/shop_signs.res"   ## tools/bake_sign_meshes.gd


static func sign_text_mesh(text: String, font: Font) -> TextMesh:
	var tm := TextMesh.new()
	tm.text = text
	tm.font = font
	tm.font_size = 96
	tm.pixel_size = 0.0065
	tm.depth = 0.0
	# 2 font px per curve segment (default 0.5): letters ~0.6 m tall read the same, with a quarter of
	# the vertices (2026-11-24: 125k vertices for sixteen signs, 1 MB in the base pack)
	tm.curve_step = 2.0
	return tm


static func _in_any(inv_boxes: Array[Transform3D], p: Vector3) -> bool:
	for inv: Transform3D in inv_boxes:
		var lp := inv * p
		if absf(lp.x) < 0.5 and absf(lp.y) < 0.5 and absf(lp.z) < 0.5:
			return true
	return false


static func _shop_glass() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/shop_window.gdshader")
	return m


## Race-circuit kerbs: red and white blocks along the edge of the road through every bend (both
## sides, inside apex and outside exit alike), slightly raised, 1 m blocks.
static func _kerbs(track: Node3D, path: TrackPath, hw: float) -> void:
	var n := path.count()
	var near := PackedByteArray()
	near.resize(n)
	for i in n:
		if absf(path.curvature[i]) > 1.0 / 160.0:
			for k in range(maxi(0, i - 6), mini(n, i + 7)):
				near[k] = 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.72, 0.06, 0.05)
	var white := Color(0.88, 0.88, 0.86)
	var blocks := 0
	for i in n - 1:
		if near[i] == 0 or near[i + 1] == 0:
			continue
		for half in 2:                                  # two 1 m blocks per 2 m sample
			var t0 := half * 0.5
			var t1 := t0 + 0.5
			var c0 := path.positions[i].lerp(path.positions[i + 1], t0)
			var c1 := path.positions[i].lerp(path.positions[i + 1], t1)
			var r0 := path.right(i)
			var r1 := path.right(mini(i + 1, n - 1))
			var col := red if (i * 2 + half) % 2 == 0 else white
			for side: float in [-1.0, 1.0]:
				var inner0 := c0 + r0 * side * (hw - 0.35) + Vector3.UP * 0.025
				var outer0 := c0 + r0 * side * (hw + 0.65) + Vector3.UP * 0.035
				var inner1 := c1 + r1 * side * (hw - 0.35) + Vector3.UP * 0.025
				var outer1 := c1 + r1 * side * (hw + 0.65) + Vector3.UP * 0.035
				var quad: Array = [inner0, outer0, outer1, inner0, outer1, inner1] if side < 0.0 else [inner0, outer1, outer0, inner0, inner1, outer1]
				for p: Vector3 in quad:
					st.set_color(col)
					st.set_normal(Vector3.UP)
					st.add_vertex(p)
				blocks += 1
	if blocks == 0:
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	var mi := MeshInstance3D.new()
	mi.name = "Kerbs"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(mi)


static func spawn_transform(path: TrackPath, s: float = 22.0) -> Transform3D:
	return path.transform_at(s, 0.0, 0.05)


# ---------- visual ribbons ----------
static func _ribbon(path: TrackPath, lat_a: float, lat_b: float, lift_a: float, lift_b: float, uv_metres: bool, course: Dictionary = {}) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var line := PackedVector2Array()
	var guia: bool = course.get("guia",false)
	var rev: bool = course.get("reverse_sun",false)
	if uv_metres and not course.is_empty():
		line = RacingLine.profile(path, course.get("circuit", false))
	for i in path.count():
		var c := path.positions[i]
		var r := path.right(i)
		if guia and uv_metres:
			r.y = TrackCatalog.Melco.crossfall(path,i,rev)
		var normal := r.cross(path.forward(i)).normalized()
		if not line.is_empty():
			# Both edges carry the same guide sample. UV2.x remains the tunnel mask.
			var corner_load := 0.0
			if not path.widths.is_empty():
				# Smooth old rubber over the turn-in and braking zone. These
				# three points are in road metres, independent of the camera.
				var lap := path.count()-1
				var attack := absf(path.curvature[(i+12)%lap if path.closed_survey else mini(i+12,lap)]) * .71
				var exit_load := absf(path.curvature[posmod(i-4,lap) if path.closed_survey else maxi(i-4,0)]) * .58
				corner_load = smoothstep(.006,.042,maxf(absf(path.curvature[i]),maxf(attack,exit_load)))
			var width_code := 1.0
			if guia:
				width_code -= absf(path.extra_side[i])*.0625
			elif course.get("shuto",false) and TrackCatalog.below_bridge(course, path.distance_at(i)):
				# Alpha carries an open-sided rain roof on C1. No apron on this route.
				width_code = .5
			st.set_color(Color(0.5 + line[i].x * 0.25, line[i].y, corner_load, width_code))
		var s := path.distance_at(i) + path.uv_offset
		if uv_metres and course.has("tunnels"):
			# Interpolate the wet/dry transition at the portal per vertex. A wet
			# approach remains visible from the dry interior and vice versa.
			st.set_uv2(Vector2(1.0 if TrackCatalog.in_tunnel(course, s, -3.0) else 0.0, tunnel_metres(path, course, i)))
		if uv_metres and not path.widths.is_empty():
			lat_b = path.rail(i,1.) + 0.15
			lat_a = -path.rail(i,-1.) - 0.15
			if guia and LisboaRunoff.portal(path,rev,i,1. if rev else -1.):
				if rev: lat_b -= .15
				else: lat_a += .15
			var cover := TrackCatalog.in_tunnel(course, s, -3.0) if course.has("tunnels") else false
			st.set_uv2(Vector2(float(cover), path.rail(i)))
		# right edge first: clockwise from above = Godot front face
		var tangent := r.normalized() if r.y != 0. else r
		st.set_tangent(Plane(tangent.x, tangent.y, tangent.z, 1.0))
		st.set_normal(normal)
		st.set_uv(Vector2(lat_b if uv_metres else 1.0, s))
		st.add_vertex(c + r * lat_b + Vector3.UP * lift_b)
		st.set_tangent(Plane(tangent.x, tangent.y, tangent.z, 1.0))
		st.set_normal(normal)
		st.set_uv(Vector2(lat_a if uv_metres else 0.0, s))
		st.add_vertex(c + r * lat_a + Vector3.UP * lift_a)
	return st.commit()


static func _road(track: Node3D, path: TrackPath, hw: float, theme: Dictionary, course: Dictionary = {}) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	# Carry the same tunnel mask, grade, canopy and rail shadow across both
	# gutters. The painted edge and physical width stay in road metres.
	mi.mesh = _ribbon(path, -SHOULDER_OUT, SHOULDER_OUT, 0.0, 0.0, true, course)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/road.gdshader")
	mat.set_shader_parameter("half_width", hw)
	mat.set_shader_parameter("rail_offset", RAIL_OFFSET)
	mat.set_shader_parameter("variable_width", not path.widths.is_empty())
	if course.get("hong_kong",false):
		HongKong.paint(track, course, mat)
	var pitch := TrackPath.DS if path.widths.is_empty() else path.distance_at(1)
	var from_other_end := not path.widths.is_empty() and bool(course.get("reverse_sun", false))
	mat.set_shader_parameter("post_spacing", 2.0 * pitch)
	mat.set_shader_parameter("post_origin", path.uv_offset + (path.length if from_other_end else 0.0))
	mat.set_shader_parameter("solid_wall", theme["rail"] == "concrete")
	if course.get("circuit", false):
		mat.set_shader_parameter("guide_lap", path.length)
	mat.set_shader_parameter("albedo_tex", ph(theme["road_albedo"]))
	var rt: Color = theme["road_tint"]
	var cc: Color = theme["centre_color"]
	mat.set_shader_parameter("albedo_tint", Vector3(rt.r, rt.g, rt.b))
	mat.set_shader_parameter("centre_color", Vector3(cc.r, cc.g, cc.b))
	mat.set_shader_parameter("centre_dash", theme["centre_dash"])
	mat.set_shader_parameter("rough_scale", theme["rough_scale"])
	mat.set_shader_parameter("golden_hour", theme["golden_hour"])
	mat.set_shader_parameter("twilight", theme["twilight"])
	mat.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	mat.set_shader_parameter("night_markings", theme["fill_light"])
	mat.set_shader_parameter("packed_snow", 1.0 if float(theme["frost"]) > 0.0 else 0.0)
	mat.set_shader_parameter("puddles", float(theme.get("puddles", 0.0)))
	mat.set_shader_parameter("raining", bool(theme.get("rain", false)))
	if float(theme.get("puddles", 0.0)) > 0.0:
		mat.set_shader_parameter("reflection_sky", ph(theme["sky"]))
		mat.set_shader_parameter("celestial", TrackTheme.sky_frame(theme))
	mat.set_shader_parameter("cloud_shadow", _cloud_shadow(theme))
	mat.set_shader_parameter("paint", float(theme.get("paint", 1.0)))
	mat.set_shader_parameter("centre_line", float(theme.get("centre_line", 1.0)))
	mat.set_shader_parameter("normal_tex", ph("asphalt_02_nor_gl_1k.jpg"))
	mat.set_shader_parameter("rough_tex", ph("asphalt_02_rough_1k.jpg"))
	mat.set_shader_parameter("dapple", tex("dapple"))
	track.set_meta("road_material", mat)
	mi.material_override = mat
	# lies on the ground: its shadow is never seen, and it is the longest mesh in the shadow pass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(mi)


static func _rails(track: Node3D, path: TrackPath, theme: Dictionary) -> void:
	var concrete: bool = theme["rail"] == "concrete"
	var night: bool = theme["fill_light"]
	var circuit := concrete and bool(_def.get("circuit", false))
	var rail_material := ShaderMaterial.new()
	rail_material.shader = load("res://game/assets/shaders/circuit_wall.gdshader")
	rail_material.set_shader_parameter("precast", concrete)
	rail_material.set_shader_parameter("circuit", circuit)
	rail_material.set_shader_parameter("guia", _def.get("guia", false))
	rail_material.set_shader_parameter("twisk", track.has_meta("twisk"))
	rail_material.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	rail_material.set_shader_parameter("daylight", RoadSun.available(theme))
	rail_material.set_shader_parameter("night", night)
	rail_material.set_shader_parameter("wet", bool(theme.get("rain", false)))
	rail_material.set_shader_parameter("snow", float(theme["frost"]) > 0.0)
	var masonry := concrete or track.has_meta("twisk")
	rail_material.set_shader_parameter("concrete", ph("concrete_pavement_diffuse_1k.jpg") if masonry else tex("dapple"))
	if track.has_meta("road_sun"):
		var road: ShaderMaterial = track.get_meta("road_material")
		for field in ["shade_layout", "shade_tile", "road_shade"]:
			rail_material.set_shader_parameter(field, road.get_shader_parameter(field))
	track.set_meta("rail_material", rail_material)
	if circuit and path.widths.is_empty():
		_catch_fence(track, path)
	var open := track.has_meta("runoff")
	var sections := track.get_meta("twisk") as Image if track.has_meta("twisk") else null
	var rev: bool = _def.get("reverse_sun",false)
	var post_xf: Array[Transform3D] = []
	var refl_xf: Array[Transform3D] = []
	# Inward projection and height, in metres. Keep collision clearances
	# and the open section under the formed steel beam unchanged.
	var profile: Array = [[0.14, 0.0], [0.14, 0.135], [0.065, 0.33], [0.052, 0.815], [0.026, 0.85], [0.0, 0.85]] if concrete else \
		[[0.0, 0.40], [0.055, 0.455], [0.0, 0.51], [0.03, 0.565], [0.0, 0.62], [0.055, 0.675], [0.0, 0.73]]
	if _def.get("guia", false):
		profile = [[0.0, 0.0], [0.075, 0.1]]
		for beam in 3:
			var y := 0.1 + 0.25 * beam
			profile.append_array([[0.125, y + 0.06], [0.065, y + 0.125], [0.125, y + 0.19], [0.075, y + 0.25]])
		profile.append([0.0, 0.85])
	var lip := HongKong.UPSTAND
	var kerb_profile := [[.0,-.28], [.052,.087], [.02,.143], [-lip.x,.147],
		[-lip.x,lip.y-.035], [-lip.x-.03,lip.y], [-lip.x-.23,lip.y]]
	for side: float in [-1.0, 1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var np := profile.size()
		for i in path.count():
			var base := path.positions[i] + path.right(i) * path.rail(i,side) * side
			if _def.get("guia",false):
				base.y += TrackCatalog.Melco.crossfall(path,i,rev)*path.rail(i,side)*side
			var inward := -path.right(i) * side
			var station := path.distance_at(i)
			if not path.widths.is_empty() and _def.get("reverse_sun",false):
				station = path.length-station
			var kerb := sections != null and HongKong.profile(sections,path,i,side,rev)==lip
			var section := kerb_profile if kerb else profile
			if sections != null:
				st.set_color(Color.BLACK if kerb else Color.WHITE)
			for k in np:
				# The chamfer faces the gutter. The raised edge sits
				# behind it, at the same offset as the collision face.
				var lift := float(section[k][1])
				var reach := float(section[k][0])
				st.set_uv(Vector2(station + path.uv_offset, lift))
				st.set_uv2(Vector2(path.distance_at(i), side * path.rail(i,side)))
				st.add_vertex(base + inward * reach + Vector3.UP * lift)
			if kerb: continue
			if open and LisboaRunoff.portal(path, rev, i, side): continue
			if i % 2 == 0:
				var basis := Basis(Vector3.UP, path.headings[i])
				post_xf.append(Transform3D(basis, base + path.right(i) * 0.08 * side + Vector3.UP * 0.37))
				if i % (4 if night else 6) == 0:
					# At night mount the marker above the W beam, clear of the folded steel.
					var marker := base + inward * (0.073 if concrete else 0.035) + Vector3.UP * 0.58
					if night:
						marker = base + inward * (0.07 if concrete else 0.0) + Vector3.UP * (0.91 if concrete else 0.79)
					refl_xf.append(Transform3D(basis, marker))
		for i in path.count() - 1:
			if open and LisboaRunoff.cut(path, rev, i, side): continue
			for k in np - 1:
				var a := i * np + k
				var b := (i + 1) * np + k
				for idx: int in [a, b, a + 1, a + 1, b, b + 1]:
					st.add_index(idx)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Rail"
		mi.mesh = st.commit()
		mi.material_override = rail_material
		track.add_child(mi)
	if concrete:
		post_xf.clear()
	var post := BoxMesh.new()
	post.size = Vector3(0.1, 0.74, 0.1)
	var post_mat := StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.42, 0.43, 0.45)
	track.add_child(_multimesh("RailPosts", post, post_xf, post_mat))
	var refl := BoxMesh.new()
	var rs := float(theme.get("reflector_scale", 1.0))
	refl.size = Vector3(0.06, 0.07, 0.07) * rs
	var refl_mat := StandardMaterial3D.new()
	refl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	refl_mat.albedo_color = Color(1.0, 0.55, 0.12)
	var rm := _multimesh("Reflectors", refl, refl_xf, refl_mat)
	if night:
		var markers := ShaderMaterial.new()
		markers.shader = load("res://game/assets/shaders/rail_marker.gdshader")
		rm.material_override = markers
	rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(rm)


## Both sides in one non-colliding mesh, just outside the concrete barrier.
static func _catch_fence(track: Node3D, path: TrackPath) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var start := 0 if side < 0.0 else 2 * path.count()
		for i in path.count():
			var outward := path.right(i) * side
			var base := path.positions[i] + outward * (path.rail(i) + 0.14) + Vector3.UP * 0.81
			for height in 2:
				st.set_uv(Vector2(path.distance_at(i), height))
				st.add_vertex(base + (Vector3.UP * 1.9 + outward * 0.17) * height)
			if i > 0:
				var b := start + 2 * i
				for idx: int in [b - 2, b - 1, b, b, b - 1, b + 1]:
					st.add_index(idx)
	var fence := MeshInstance3D.new()
	fence.name = "CatchFence"
	fence.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/catch_fence.gdshader")
	fence.material_override = mat
	fence.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(fence)


## Flat sea a fixed drop below the lowest point of the road (coast themes).
static func _sea(track: Node3D, path: TrackPath, theme: Dictionary) -> void:
	var lo := INF
	var mid := Vector3.ZERO
	for p: Vector3 in path.positions:
		lo = minf(lo, p.y)
		mid += p
	mid /= float(path.count())
	var plane := PlaneMesh.new()
	plane.size = Vector2(6000.0, 6000.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/sea.gdshader")
	m.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	m.set_shader_parameter("golden_hour", theme["golden_hour"])
	var mi := MeshInstance3D.new()
	mi.name = "Sea"
	mi.mesh = plane
	mi.material_override = m
	mi.position = Vector3(mid.x, lo - float(theme["sea"]), mid.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(mi)


static func _multimesh(n: String, mesh: Mesh, xf: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	return mmi


# ---------- collision ----------
static func _collision(track: Node3D, path: TrackPath, caps: bool = true) -> void:
	var body := StaticBody3D.new()
	body.name = "TrackCollision"
	var apron := track.get_meta("runoff") as LisboaRunoff if track.has_meta("runoff") else null
	var rev: bool = _def.get("reverse_sun",false)
	var sections := track.get_meta("twisk") as Image if track.has_meta("twisk") else null
	var faces := PackedVector3Array()
	var n := path.count()
	for i in n - 1:
		var c0 := path.positions[i]
		var c1 := path.positions[i + 1]
		var r0 := path.right(i)
		var r1 := path.right(i + 1)
		# drivable surface
		var a := c0 - r0 * (path.rail(i,-1.) + 0.85)
		var b := c0 + r0 * (path.rail(i,1.) + 0.85)
		var c := c1 - r1 * (path.rail(i + 1,-1.) + 0.85)
		var d := c1 + r1 * (path.rail(i + 1,1.) + 0.85)
		if apron != null:
			# Both arms of the hairpin meet at a single divider. Two
			# 85 cm overhangs would overlap at different elevations.
			if not path.extra_side.is_empty():
				var inside := -1. if rev else 1.
				if path.extra_side[i]*inside > 0.:
					if rev: a = c0-r0*(path.rail(i,-1.)+.13)
					else: b = c0+r0*(path.rail(i,1.)+.13)
				if path.extra_side[i+1]*inside > 0.:
					if rev: c = c1-r1*(path.rail(i+1,-1.)+.13)
					else: d = c1+r1*(path.rail(i+1,1.)+.13)
			if LisboaRunoff.portal(path,rev,i,-1.): a=c0-r0*path.rail(i,-1.)
			if LisboaRunoff.portal(path,rev,i,1.): b=c0+r0*path.rail(i,1.)
			if LisboaRunoff.portal(path,rev,i+1,-1.): c=c1-r1*path.rail(i+1,-1.)
			if LisboaRunoff.portal(path,rev,i+1,1.): d=c1+r1*path.rail(i+1,1.)
		var bank0 := TrackCatalog.Melco.crossfall(path,i,rev) if apron != null else 0.
		var bank1 := TrackCatalog.Melco.crossfall(path,i+1,rev) if apron != null else 0.
		if bank0 != 0. or bank1 != 0.:
			# Match the actual ribbon diagonal and its two side margins.
			# A different diagonal makes the inside tyre climb a crease.
			r0.y = bank0
			r1.y = bank1
			a = c0-r0*(path.rail(i,-1.)+.15)
			b = c0+r0*(path.rail(i,1.)+.15)
			c = c1-r1*(path.rail(i+1,-1.)+.15)
			d = c1+r1*(path.rail(i+1,1.)+.15)
			faces.append_array([a, c, d, a, d, b])
		else:
			faces.append_array([a, c, b, b, c, d])
		# The Twisk safety edge alternates between a recessed upstand
		# and a steel beam. Interpolate exactly as in the rendered strip.
		for side: float in [-1.0, 1.0]:
			if apron != null and LisboaRunoff.cut(path,rev,i,side): continue
			var w0 := c0 + r0 * path.rail(i,side) * side
			var w1 := c1 + r1 * path.rail(i + 1,side) * side
			var lo := Vector3.DOWN * 0.6
			var hi0 := Vector3.UP * (Shuto.HEIGHT if _def.get("shuto",false) else 2.2)
			var hi1 := hi0
			if sections != null:
				var e0 := HongKong.profile(sections,path,i,side,rev)
				var e1 := HongKong.profile(sections,path,i+1,side,rev)
				w0 += r0 * (e0.x * side)
				w1 += r1 * (e1.x * side)
				hi0 = Vector3.UP * e0.y
				hi1 = Vector3.UP * e1.y
			faces.append_array([w0 + lo, w0 + hi0, w1 + lo, w1 + lo, w0 + hi0, w1 + hi1])
	if apron != null:
		apron.collision(faces)
	# end caps so the car cannot leave either end of the road
	for e: int in ([0, n - 1] if caps else []):
		var c := path.positions[e]
		var r := path.right(e) * COLLISION_HALF_WIDTH
		faces.append_array([c - r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.DOWN, c + r + Vector3.DOWN, c - r + Vector3.UP * 2.2, c + r + Vector3.UP * 2.2])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	track.add_child(body)


# ---------- furniture ----------
static func _cloud_shadow(theme: Dictionary) -> float:
	if theme["fill_light"] or theme.get("rain", false) or (theme["bake"] as Dictionary).get("buildings", false):
		return 0.0
	return 0.16 if theme["golden_hour"] else 0.28


static func _lamps(track: Node3D, path: TrackPath, theme: Dictionary, signs: SignVerge = null) -> void:
	var lit: bool = theme["lamps_lit"]
	var circuit := bool(_def.get("circuit", false))
	var stadium: bool = circuit and bool((theme["bake"] as Dictionary).get("buildings", false)) and not _def.get("hong_kong",false) and not _def.get("shuto",false)
	var tint := Color(0.74, 0.88, 1.0) if stadium else Color(1.0, 0.71, 0.38)
	var wet: WetLighting
	# The body and glass see the actual street lamps even on dry asphalt.
	# Water, tyre spray and the wet surface sound still depend on rain.
	if float(theme.get("puddles", 0.0)) > 0.0 or (lit and theme["bake"]["buildings"]):
		wet = WetLighting.new(track.get_meta("road_material"), Vector3(tint.r, tint.g, tint.b), path.length if circuit else 0.0)
		track.set_meta("wet_lighting", wet)
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var pools: Array[Transform3D] = []
	var k := 0
	var i := FIRST_LAMP
	if not path.lamp_posts.is_empty():
		# The mapped posts belong to the same pavement on both laps.
		# Place the arm, lens and reflection together at the adjusted site.
		for sample: Vector2 in path.lamp_posts:
			var at := int(sample.x)
			var axis := Basis(Vector3.UP, path.headings[at])
			var outward := axis.x * signf(sample.y)
			var base := path.positions[at] + axis.x * sample.y
			if signs != null and signs.clearance(base + Vector3.UP*1.45) < .63:
				continue
			var height := 8.6 if circuit else 6.7
			var reach := 1.78 if circuit else 1.27
			var foot := base - Vector3.UP*.78
			var tip := base + Vector3.UP*height
			var source := tip - outward*reach
			var pole := axis.scaled_local(Vector3(.81,(height+.78)/6.6,.81))
			poles.append(Transform3D(pole, (foot+tip)*.5))
			var arm := axis * Basis(Vector3.FORWARD, PI*.5)
			poles.append(Transform3D(arm.scaled_local(Vector3(.55,reach/6.6,.55)), (tip+source)*.5))
			heads.append(Transform3D(axis.scaled_local(Vector3(.49,1.12,1.26)), source))
			var pool := path.positions[at] + axis.x * sample.y * .55 + Vector3.UP * .06
			pools.append(Transform3D(axis.rotated(axis.x, -PI*.5), pool))
			if lit and wet != null:
				wet.add_lamp(path.distance_at(at), source)
		i = path.count()
	while i < path.count() - 5:
		if _in_tunnel(path, i):
			i += int(theme["lamp_step"])
			continue
		# The regular 28 m grid puts one pair directly in the entrance
		# of Xin Hua. Move that station to a parking aisle on both laps.
		# The pool, road reflection and light source share the new sample.
		var at := i
		if _def.get("guia",false) and absf(path.positions[i].z+296.7)<1.5 and absf(path.positions[i].x+23.72)<7.:
			at += 5 if path.positions[i+1].x > path.positions[i].x else -5
		var r := path.right(at)
		var basis := Basis(Vector3.UP, path.headings[at])
		# Paired, cool floodlights frame the city race circuit. Downtown keeps
		# its staggered, sodium-coloured street lights.
		for j in (2 if stadium else 1):
			var side := -1.0 if (k + j) % 2 == 0 else 1.0
			if track.has_meta("runoff") and LisboaRunoff.portal(path,_def.get("reverse_sun",false),at,side): continue
			# Both arms of the Melco hairpin share a narrow divider.
			if track.has_meta("runoff") and path.extra_side[at]*side > 0. and side == (-1. if _def.get("reverse_sun",false) else 1.):
				continue
			var base := path.positions[at] + r * (path.rail(at,side) + 0.65) * side
			var source := base - r * side * 0.85 + Vector3.UP * 6.4
			var check_at := base + Vector3.UP*1.45 if not path.widths.is_empty() else base
			if signs != null and signs.clearance(check_at) < 1.0:
				# Move only the shaft. An arm in the same steel batch keeps the
				# lamp and its reflection in the original position over the lane.
				var offset := r * side * 1.05
				var arm := basis * Basis(Vector3.FORWARD, PI * 0.5)
				arm = arm.scaled_local(Vector3(0.75, offset.length() / 6.6, 0.75))
				poles.append(Transform3D(arm, base + offset * 0.5 + Vector3.UP * 6.4))
				base += offset
			poles.append(Transform3D(basis, base + Vector3.UP * 3.2))
			heads.append(Transform3D(basis, source))
			if lit and wet != null:
				wet.add_lamp(path.distance_at(at), source)
		pools.append(Transform3D(basis.rotated(basis.x, -PI * 0.5), path.positions[at] + Vector3.UP * 0.06))
		k += 1
		i += int(theme["lamp_step"])
	var pole := BoxMesh.new()
	pole.size = Vector3(0.16, 6.6, 0.16)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.2, 0.21, 0.23)
	track.add_child(_multimesh("LampPoles", pole, poles, pole_mat))
	var head := BoxMesh.new()
	head.size = Vector3(1.95, 0.22, 0.58) if stadium else Vector3(1.9, 0.12, 0.3)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.3, 0.31, 0.33)
	if lit:
		head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		head_mat.albedo_color = tint
		head_mat.emission_enabled = true
		head_mat.emission = tint
		head_mat.emission_energy_multiplier = 1.6
		var quad := QuadMesh.new()
		quad.size = Vector2(22.0, 22.0)
		var glow := ShaderMaterial.new()
		glow.shader = load("res://game/assets/shaders/glow.gdshader")
		glow.set_shader_parameter("strength", 0.13)
		glow.set_shader_parameter("tint", tint)
		var pm := _multimesh("LampPools", quad, pools, glow)
		pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(pm)
		var halo: Material
		if _def.get("guia", false):
			# A straight can put both rows of floodlights in the same few
			# pixels. Limit the additive halo to the air near the driver.
			var scatter := ShaderMaterial.new()
			scatter.shader = load("res://game/assets/shaders/guia_lamp.gdshader")
			scatter.set_shader_parameter("tint", tint)
			var exposure := .71 if theme.get("fill_light",false) else .22
			scatter.set_shader_parameter("scatter", exposure * (1.25 if theme.get("rain",false) else 1.0))
			halo = scatter
		else:
			# Halo around each lit head (camera-facing, additive): reads as a light source at dusk.
			var halo_mat := StandardMaterial3D.new()
			halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			halo_mat.billboard_keep_scale = true
			halo_mat.disable_fog = true
			halo_mat.albedo_color = tint
			var hg := Gradient.new()
			hg.offsets = PackedFloat32Array([0.0, 0.1, 0.38, 1.0])
			hg.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
			var ht := GradientTexture2D.new()
			ht.gradient = hg
			ht.width = 64
			ht.height = 64
			ht.fill = GradientTexture2D.FILL_RADIAL
			ht.fill_from = Vector2(0.5, 0.5)
			ht.fill_to = Vector2(1.0, 0.5)
			halo_mat.albedo_texture = ht
			halo = halo_mat
		var hq := QuadMesh.new()
		hq.size = Vector2(7.5, 6.2) if theme.get("rain", false) else Vector2(5.5, 5.5)
		var halos: Array[Transform3D] = []
		for h: Transform3D in heads:
			halos.append(Transform3D(Basis.IDENTITY, h.origin + Vector3.DOWN * 0.12))
		var hm := _multimesh("LampHalos", hq, halos, halo)
		hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(hm)
	track.add_child(_multimesh("LampHeads", head, heads, head_mat))


static func chevron_radius(theme: Dictionary) -> float:
	return maxf(float(theme.get("chevron_radius", 0.0)), 64.0 / maxf(float(theme["grip"]), 0.72))


## Reserve the panel and the first metres of its approach at construction time.
## Index by world position so a neighbouring hairpin and reversed runs work too.
class SignVerge:
	const CELL := 6.0
	const REACH := 8.0
	const MARGIN := 4.0
	var cells := {}

	func reserve(board: Transform3D) -> void:
		var a := board.origin
		var b := a + board.basis.z * REACH
		# Expand at insertion so each roadside instance looks up only one cell.
		var lo := (a.min(b) - Vector3.ONE * MARGIN) / CELL
		var hi := (a.max(b) + Vector3.ONE * MARGIN) / CELL
		for x in range(floori(lo.x), floori(hi.x) + 1):
			for z in range(floori(lo.z), floori(hi.z) + 1):
				var key := Vector2i(x, z)
				if not cells.has(key):
					cells[key] = [] as Array[Transform3D]
				cells[key].append(board)

	func clearance(pos: Vector3) -> float:
		var key := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
		var nearest := INF
		if cells.has(key):
			for board: Transform3D in cells[key]:
				var d := pos - board.origin
				if absf(d.y) >= MARGIN:
					continue
				d.y = 0.0
				var along := clampf(d.dot(board.basis.z), 0.0, REACH)
				nearest = minf(nearest, (d - board.basis.z * along).length())
		return nearest

	func trim(xf: Transform3D) -> Transform3D:
		# Both shrub sets use the same 4.334 m crossed cards. Taper their spread
		# towards the panel, retaining the roots, original proportions and low cover.
		var limit := maxf(0.34, (clearance(xf.origin) - 0.80) / 2.17)
		var spread := xf.basis.x.length()
		if spread > limit:
			xf.basis = xf.basis.scaled(Vector3.ONE * (limit / spread))
		return xf

	func bushes(field: TreeField) -> MultiMesh:
		var mm := field.to_multimesh()
		for i in field.instance_count():
			var xf := field.transform_at(i)
			var clipped := trim(xf)
			if clipped != xf:
				mm.set_instance_transform(i, clipped)
		return mm


# Bottom edge leaves clearance above the inward return of the Macau screen.
const GUIA_PANEL_BOTTOM := 3.50


static func _chevrons(track: Node3D, path: TrackPath, max_radius: float, def: Dictionary = {}, signs: SignVerge = null) -> void:
	var quad := QuadMesh.new()
	# Fit one complete arrow between the rail and the stone face, even head-on.
	quad.size = Vector2(1.28, 1.08)
	var groups := chevron_places(path, max_radius, def)
	var elevated := not path.widths.is_empty()
	var height := GUIA_PANEL_BOTTOM + .08 if elevated else 1.42
	var centre_gap := GUIA_PANEL_BOTTOM + quad.size.y*.5 - height*.5 if elevated else 1.06
	var posts: Array[Transform3D] = []
	for dir: float in groups:
		if groups[dir].is_empty():
			continue
		var mat := ShaderMaterial.new()
		mat.shader = load("res://game/assets/shaders/chevron.gdshader")
		mat.set_shader_parameter("dir", dir)
		var cm := _multimesh("Chevrons", quad, groups[dir], mat)
		cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # a flat board on the rail
		track.add_child(cm)
		for xf: Transform3D in groups[dir]:
			if signs != null:
				signs.reserve(xf)
			posts.append(xf.translated_local(Vector3(0.0, -centre_gap, -0.08)))
	if not posts.is_empty():
		var pole := BoxMesh.new()
		pole.size = Vector3(0.09, height, 0.09)
		var mounts := _multimesh("ChevronPosts", pole, posts, _flat(Color(0.44, 0.46, 0.47)))
		mounts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mounts)


## Chevron board transforms, keyed by the arrow direction the shader draws (+1 / -1).
static func chevron_places(path: TrackPath, max_radius: float, def: Dictionary = {}) -> Dictionary:
	var groups := {1.0: [] as Array[Transform3D], -1.0: [] as Array[Transform3D]}
	var last_s := -100.0
	var last_segment := -1
	for i in path.count():
		var k := path.curvature[i]
		if absf(k) < 1.0 / max_radius:
			continue
		if signf(path.curvature[maxi(i - 3, 0)]) != signf(k) or signf(path.curvature[mini(i + 3, path.count() - 1)]) != signf(k):
			continue                                  # where an S-bend changes hands neither side is the outside
		var s := path.distance_at(i)
		var segment := path.segment_index[i]
		var spacing := clampf(0.38 / absf(k), 14.0, 32.0) if segment == last_segment else 10.0
		if s - last_s < spacing or TrackCatalog.in_tunnel(def, s, 8.0):
			continue
		last_s = s
		last_segment = segment
		var outer := signf(k)
		if def.get("guia",false) and LisboaRunoff.portal(path,def.get("reverse_sun",false),i,outer): continue
		var lift := 1.75 if path.widths.is_empty() else GUIA_PANEL_BOTTOM + .54
		var pos := path.positions[i] + path.right(i) * (path.rail(i,outer) + 0.69) * outer + Vector3.UP * lift
		# The front of a QuadMesh is +Z. Aim it at the incoming lane, including on reverse runs.
		var toward := path.positions[path.index_at(s - 35.0)] - pos
		var basis := Basis(Vector3.UP, atan2(toward.x, toward.z))
		(groups[outer] as Array[Transform3D]).append(Transform3D(basis, pos))
	return groups


## Where the tight corners start, in the direction of travel: Vector2i(index, metres of gentler road
## before it). Only corners after at least 55 m of gentler road (a hairpin right after another one is
## braked for out of the previous corner, not from a board).
const BRAKE_RADIUS := 50.0
const BRAKE_BOARDS_M: Array[int] = [150, 100, 50]

static func brake_corners(path: TrackPath) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var calm := 0.0
	for i in path.count():
		if absf(path.curvature[i]) >= 1.0 / BRAKE_RADIUS:
			if calm >= 55.0 and path.distance_at(i) > 80.0:
				out.append(Vector2i(i, int(calm)))
			calm = 0.0
		else:
			calm += TrackPath.DS
	return out


## The side (+1 right, -1 left of the direction of travel) of a corner's OUTSIDE, from where the road
## goes over the next ~20 m. (Review 2026-11-18, B139: the curvature's sign put all ten boards on the
## Sunset Hairpins' inside.)
static func brake_board_side(path: TrackPath, ci: int) -> float:
	var ahead := mini(ci + int(20.0 / TrackPath.DS), path.count() - 1)
	var goes := (path.positions[ahead] - path.positions[ci]).dot(path.right(ci))
	return -1.0 if goes > 0.0 else 1.0


static func _lisboa_approach(path: TrackPath, ci: int, def: Dictionary) -> bool:
	if not def.get("guia", false):
		return false
	# Mirror only the lookup. Board distances still follow the incoming lane.
	var s := path.distance_at(ci)
	if def.get("reverse_sun", false):
		s = path.length - s
	return s >= 1828.0 and s <= 1875.0


## Countdown boards before every tight corner (150 / 100 / 50 m), on the side of the coming corner's
## outside, facing the driver: the second run, the player knows where to brake (review 2026-11-18).
static func _brake_boards(track: Node3D, path: TrackPath, signs: SignVerge) -> void:
	var node := Node3D.new()
	node.name = "BrakeBoards"
	track.add_child(node)
	var board := BoxMesh.new()
	board.size = Vector3(1.3, 0.9, 0.06)
	var post := BoxMesh.new()
	post.size = Vector3(0.1, 1.4, 0.1)
	var white := _flat(Color(0.94, 0.94, 0.92))
	white.emission_enabled = true                   # retro-reflective: still reads at night
	white.emission = Color(0.25, 0.25, 0.24)
	var grey := _flat(Color(0.3, 0.31, 0.33))
	var boards: Array[Transform3D] = []
	var posts: Array[Transform3D] = []
	var numbers := {}                                # distance -> board face transforms
	for bc: Vector2i in brake_corners(path):
		var ci := bc.x
		var outer := brake_board_side(path, ci)
		var lisboa := _lisboa_approach(path, ci, _def)
		for m: int in BRAKE_BOARDS_M:
			if m > bc.y or path.distance_at(ci) - float(m) < 40.0:
				continue                              # only on the straight before this corner
			var i := path.index_at(path.distance_at(ci) - float(m))
			if i <= 0 or _in_tunnel(path, i):
				continue
			var base := path.positions[i] + path.right(i) * (path.rail(i,outer) + 0.69) * outer
			var basis := Basis(Vector3.UP, path.headings[i])     # faces the oncoming driver
			var pole_height := 1.4 if path.widths.is_empty() else GUIA_PANEL_BOTTOM + .15
			var pole := basis.scaled_local(Vector3(1, pole_height/1.4, 1))
			posts.append(Transform3D(pole, base + Vector3.UP * pole_height*.5 - basis.z * .09))
			var panel := Transform3D(basis, base + Vector3.UP * 1.75)
			if not path.widths.is_empty():
				var scale := 1.85 if lisboa else 1.0
				panel.origin = base + Vector3.UP * (GUIA_PANEL_BOTTOM + .45*scale)
				if lisboa:
					panel.origin += basis.x*outer*.57
					panel.basis = basis.scaled_local(Vector3(scale,scale,1))
			boards.append(panel)
			signs.reserve(panel)
			if not numbers.has(m):
				numbers[m] = [] as Array[Transform3D]
			(numbers[m] as Array[Transform3D]).append(panel.translated(basis.z * 0.035))
	if not boards.is_empty():
		node.add_child(_multimesh("Boards", board, boards, white))
		node.add_child(_multimesh("Posts", post, posts, grey))
	# One text mesh per distance, instanced on every board with that number (2026-11-23: a Label3D
	# per board was a draw call each, ~16 per course).
	var red := StandardMaterial3D.new()
	red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red.albedo_color = Color(0.75, 0.05, 0.05)
	for m: int in numbers:
		var tm := TextMesh.new()
		tm.text = str(m)
		tm.font_size = 64
		tm.pixel_size = 0.0095
		tm.depth = 0.0
		var nm := _multimesh("Numbers%d" % m, tm, numbers[m], red)
		nm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(nm)


## Corner landmarks (review 2026-11-18: "every corner looks the same, nothing to learn it by"). Each
## tight corner gets one of three roadside things, in turn, so neighbouring corners differ:
##   0 a convex traffic mirror on an orange pole, on the outside where the corner starts
##   1 a pair of lit drink vending machines on a gravel pad, on the inside 30 m before the corner
##   2 a small red shrine gate with a stone lantern, on the inside at the middle of the corner
## Off the road and behind the rail; no collision (the rail is the edge of the road).
## Returns [{kind, i, side, lat}] (side: +1 right of the direction of travel, -1 left).
static func landmark_places(path: TrackPath) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var corners := brake_corners(path)
	for k in corners.size():
		var ci := corners[k].x
		var outer := brake_board_side(path, ci)
		var kind := k % 3
		var i := ci
		var side := outer
		var lat := RAIL_OFFSET + 1.1
		match kind:
			0:
				i = maxi(ci - 2, 0)
			1:
				i = maxi(ci - int(30.0 / TrackPath.DS), 0)
				side = -outer
				lat = RAIL_OFFSET + 2.3
			2:
				var j := ci
				while j < path.count() - 1 and absf(path.curvature[j]) >= 1.0 / BRAKE_RADIUS:
					j += 1
				i = (ci + j) / 2
				side = -outer
				lat = RAIL_OFFSET + 2.6
		if _in_tunnel(path, i):
			continue
		out.append({"kind": kind, "i": i, "side": side, "lat": lat})
	return out


static func _landmarks(track: Node3D, path: TrackPath) -> void:
	var parts := {}            # name -> [mesh, material, Array[Transform3D]]
	var add := func(name: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
		if not parts.has(name):
			parts[name] = [mesh, mat, [] as Array[Transform3D]]
		(parts[name][2] as Array[Transform3D]).append(xf)
	var cyl := func(r: float, h: float) -> CylinderMesh:
		var m := CylinderMesh.new()
		m.top_radius = r
		m.bottom_radius = r
		m.height = h
		m.radial_segments = 12
		return m
	var box := func(size: Vector3) -> BoxMesh:
		var m := BoxMesh.new()
		m.size = size
		return m
	var orange := _flat(Color(0.95, 0.42, 0.08))
	var mirror := StandardMaterial3D.new()
	mirror.albedo_color = Color(0.75, 0.78, 0.8)
	mirror.metallic = 1.0
	mirror.roughness = 0.06
	var concrete := _flat(Color(0.55, 0.54, 0.5))
	concrete.roughness = 0.95
	var vend_body: Array[StandardMaterial3D] = [_flat(Color(0.92, 0.92, 0.9)), _flat(Color(0.78, 0.1, 0.1))]
	var vend_panel := _flat(Color(0.85, 0.92, 1.0))
	vend_panel.emission_enabled = true
	vend_panel.emission = Color(0.85, 0.92, 1.0)
	vend_panel.emission_energy_multiplier = 0.9
	var vermilion := _flat(Color(0.82, 0.2, 0.1))
	var black := _flat(Color(0.1, 0.09, 0.09))
	var stone := _flat(Color(0.5, 0.5, 0.47))
	stone.roughness = 1.0
	var wood := _flat(Color(0.42, 0.3, 0.2))
	var lamp_glow := _flat(Color(1.0, 0.85, 0.55))
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color(1.0, 0.75, 0.4)
	lamp_glow.emission_energy_multiplier = 1.2
	for lm: Dictionary in landmark_places(path):
		var i := int(lm["i"])
		var side := float(lm["side"])
		var base := path.positions[i] + path.right(i) * side * float(lm["lat"]) + Vector3.UP * -0.06
		# facing the road: local +Z toward the road centre (Basis(UP, heading) has +Z pointing back
		# down the road and +X to the right)
		var face := Basis(Vector3.UP, path.headings[i] - side * PI * 0.5)
		var at := func(local: Vector3) -> Vector3:
			return base + face * local
		match int(lm["kind"]):
			0:
				# faces the driver coming up to the corner, turned a little toward the road
				var to_driver := Basis(Vector3.UP, path.headings[i] - side * 0.35)
				add.call("MirrorPole", cyl.call(0.045, 3.0), orange, Transform3D(Basis(), base + Vector3.UP * 1.3))
				var disc := to_driver * Basis(Vector3.RIGHT, PI * 0.5)
				var head := base + Vector3.UP * 2.75
				add.call("MirrorRim", cyl.call(0.46, 0.06), orange, Transform3D(disc, head))
				add.call("MirrorFace", cyl.call(0.4, 0.02), mirror, Transform3D(disc, head + to_driver.z * 0.035))
				add.call("MirrorPad", box.call(Vector3(0.5, 0.8, 0.5)), concrete, Transform3D(face, base - Vector3.UP * 0.3))
			1:
				add.call("VendPad", box.call(Vector3(3.0, 1.0, 1.6)), concrete, Transform3D(face, at.call(Vector3(0, -0.42, -0.2))))
				for m in 2:
					var x := -0.56 + m * 1.12
					add.call("Vend%d" % m, box.call(Vector3(1.0, 1.85, 0.75)), vend_body[m], Transform3D(face, at.call(Vector3(x, 1.0, -0.3))))
					add.call("VendPanel", box.call(Vector3(0.82, 0.95, 0.04)), vend_panel, Transform3D(face, at.call(Vector3(x, 1.3, 0.08))))
			2:
				# gate facing the road, shrine and lantern behind it
				for x: float in [-0.95, 0.95]:
					add.call("GatePost", cyl.call(0.1, 2.6), vermilion, Transform3D(face, at.call(Vector3(x, 1.2, 0.0))))
				add.call("GateTop", box.call(Vector3(2.7, 0.16, 0.26)), black, Transform3D(face, at.call(Vector3(0, 2.55, 0.0))))
				add.call("GateBeam", box.call(Vector3(2.3, 0.14, 0.14)), vermilion, Transform3D(face, at.call(Vector3(0, 2.2, 0.0))))
				add.call("ShrinePad", box.call(Vector3(1.4, 1.0, 1.2)), stone, Transform3D(face, at.call(Vector3(0, -0.3, -1.8))))
				add.call("Shrine", box.call(Vector3(0.7, 0.6, 0.6)), wood, Transform3D(face, at.call(Vector3(0, 0.5, -1.8))))
				add.call("ShrineRoof", box.call(Vector3(1.0, 0.1, 0.9)), black, Transform3D(face, at.call(Vector3(0, 0.85, -1.8))))
				add.call("Lantern", box.call(Vector3(0.3, 0.9, 0.3)), stone, Transform3D(face, at.call(Vector3(1.6, 0.3, -0.8))))
				add.call("LanternLight", box.call(Vector3(0.36, 0.3, 0.36)), lamp_glow, Transform3D(face, at.call(Vector3(1.6, 0.9, -0.8))))
				add.call("LanternCap", box.call(Vector3(0.55, 0.12, 0.55)), stone, Transform3D(face, at.call(Vector3(1.6, 1.11, -0.8))))
	var node := Node3D.new()
	node.name = "Landmarks"
	track.add_child(node)
	for name: String in parts:
		var pt: Array = parts[name]
		var lm_mm := _multimesh(name, pt[0], pt[2], pt[1])
		if name in ["VendPanel", "LanternLight", "MirrorFace"]:
			lm_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # set into a bigger part: no shadow of its own
		node.add_child(lm_mm)


## Snow courses: tall delineator poles along both edges (red and white bands, as on real snow roads,
## so the edge can be seen when it is under snow).
static func _snow_poles(track: Node3D, path: TrackPath, signs: SignVerge) -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.035
	pole.height = 2.4
	pole.radial_segments = 6
	var mat := StandardMaterial3D.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.2, 0.4, 0.4, 0.6, 0.6, 0.8, 0.8, 1.0])
	var r := Color(0.85, 0.1, 0.08)
	var w := Color(0.95, 0.95, 0.95)
	g.colors = PackedColorArray([w, w, r, r, w, w, r, r, w, w])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 1)
	tex.fill_to = Vector2(0, 0)
	tex.width = 4
	tex.height = 64
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.25
	var xf: Array[Transform3D] = []
	var i := 6
	while i < path.count() - 2:
		if not _in_tunnel(path, i):
			for side: float in [-1.0, 1.0]:
				var base := path.positions[i] + path.right(i) * side * (RAIL_OFFSET + 0.35)
				if signs.clearance(base) >= 1.0:
					xf.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * 1.2))
		i += 12                                       # every 24 m
	track.add_child(_multimesh("SnowPoles", pole, xf, mat))


## A tunnel over the road from distance s0 to s1: concrete arch inside with two light strips along
## the crown, a grassed-over shell outside, a portal ring at each mouth. Casts a shadow, so the road
## inside is out of the sun. No collision: the guard rails already keep the car off the walls.
const TUNNEL_HALF_W := 5.45
const TUNNEL_H := 5.6
const TUNNEL_SHELL := 1.5
const TUNNEL_COVER := 15.0      ## hill over the tunnel, metres above the road (tools/bake_tracks.gd shapes it)
const HEADWALL_HALF_W := 13.0   ## portal face: covers the hill's cut either side of the mouth

## Match the mesh's rounded portal sample and 2 m spacing, including on reversed stages.
static func tunnel_metres(path: TrackPath, course: Dictionary, i: int) -> float:
	for span: Array in course.get("tunnels", []):
		# The real underpass is one fixed mesh in both directions. A
		# synthetic tunnel below starts its rows at the nearest path sample.
		if course.get("hong_kong",false) or course.get("shuto",false):
			var s := path.distance_at(i)
			if s>=span[0] and s<=span[1]:
				return span[1]-s if course.get("reverse_sun",false) else s-span[0]
			continue
		var start := path.index_at(span[0])
		if i >= start and i <= path.index_at(span[1]):
			return (i - start) * TrackPath.DS
	return 0.0


static func _tunnel(track: Node3D, path: TrackPath, s0: float, s1: float, theme: Dictionary) -> void:
	var i0 := path.index_at(s0)
	var i1 := path.index_at(s1)
	var ring_n := 14
	var inner := SurfaceTool.new()
	inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outer := SurfaceTool.new()
	outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lamps := SurfaceTool.new()
	lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_in: Array[Vector3] = []
	var prev_out: Array[Vector3] = []
	var rings: Array = []
	for i in range(i0, i1 + 1):
		var c := path.positions[i] - Vector3(0, 0.3, 0)
		var r := path.right(i)
		var cur_in: Array[Vector3] = []
		var cur_out: Array[Vector3] = []
		for k in ring_n + 1:
			var a := PI * float(k) / ring_n                 # 0 = right foot, PI = left foot
			var wall := Vector2(cos(a), sin(a))
			cur_in.append(c + r * wall.x * TUNNEL_HALF_W + Vector3.UP * (0.3 + wall.y * TUNNEL_H))
			cur_out.append(c + r * wall.x * (TUNNEL_HALF_W + TUNNEL_SHELL * 1.6) + Vector3.UP * (wall.y * (TUNNEL_H + TUNNEL_SHELL + 0.3)))
		if not prev_in.is_empty():
			var v := float(i - i0) * TrackPath.DS / 4.0
			for k in ring_n:
				var u0 := float(k) / ring_n * 4.0
				var u1 := float(k + 1) / ring_n * 4.0
				# inside: seen from the road
				for tri: Array in [[prev_in[k], cur_in[k], cur_in[k + 1], Vector2(u0, v - 0.5), Vector2(u0, v), Vector2(u1, v)], [prev_in[k], cur_in[k + 1], prev_in[k + 1], Vector2(u0, v - 0.5), Vector2(u1, v), Vector2(u1, v - 0.5)]]:
					for q in 3:
						inner.set_uv(tri[3 + q])
						inner.add_vertex(tri[q])
				for tri: Array in [[prev_out[k], cur_out[k + 1], cur_out[k]], [prev_out[k], prev_out[k + 1], cur_out[k + 1]]]:
					for q in 3:
						outer.set_uv(Vector2((tri[q] as Vector3).x, (tri[q] as Vector3).z) * 0.12)
						outer.add_vertex(tri[q])
			# two light strips either side of the crown
			for lk: int in [5, 8]:
				var a0 := prev_in[lk].lerp(prev_in[lk + 1], 0.3)
				var a1 := prev_in[lk].lerp(prev_in[lk + 1], 0.7)
				var b0 := cur_in[lk].lerp(cur_in[lk + 1], 0.3)
				var b1 := cur_in[lk].lerp(cur_in[lk + 1], 0.7)
				var down := Vector3(0, -0.04, 0)
				if (i - i0) % 6 < 4:                          # dashes: fittings with gaps between
					for p: Vector3 in [a0, b0, b1, a0, b1, a1]:
						lamps.add_vertex(p + down)
			# concrete kerb slab from the road edge to the wall, over the grass verge
			var hw := TrackCatalog.ROAD_WIDTH * 0.5
			for side: float in [-1.0, 1.0]:
				var pc := path.positions[i - 1] + Vector3(0, 0.07, 0)
				var pr := path.right(i - 1)
				var a0 := pc + pr * side * (hw + 0.2)
				var a1 := pc + pr * side * (TUNNEL_HALF_W + 0.1)
				var b0 := c + Vector3(0, 0.37, 0) + r * side * (hw + 0.2)
				var b1 := c + Vector3(0, 0.37, 0) + r * side * (TUNNEL_HALF_W + 0.1)
				for p: Vector3 in ([a0, b0, b1, a0, b1, a1] if side > 0.0 else [a0, b1, b0, a0, a1, b1]):
					floor_st.set_uv(Vector2(p.x, p.z) * 0.25)
					floor_st.add_vertex(p)
		prev_in = cur_in
		prev_out = cur_out
		if i == i0 or i == i1:
			rings.append([cur_in, cur_out, i == i0])
	# portal faces: the ring between the inner arch and the shell at each mouth
	var portal := SurfaceTool.new()
	portal.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in rings:
		var ri: Array[Vector3] = ring[0]
		var ro: Array[Vector3] = ring[1]
		for k in ring_n:
			var quad: Array = [ri[k], ro[k], ro[k + 1], ri[k], ro[k + 1], ri[k + 1]]
			if not bool(ring[2]):
				quad = [ri[k], ro[k + 1], ro[k], ri[k], ri[k + 1], ro[k + 1]]
			for p: Vector3 in quad:
				portal.add_vertex(p)
	var wall_mat := ShaderMaterial.new()
	wall_mat.shader = load("res://game/assets/shaders/tunnel_lining.gdshader")
	wall_mat.set_shader_parameter("concrete", ph("concrete_tile_facade_diffuse_1k.jpg"))
	# the tube is buried in the hill; what shows at the mouths is concrete
	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_texture = ph("concrete_pavement_diffuse_1k.jpg")
	shell_mat.albedo_color = Color(0.72, 0.71, 0.68)
	shell_mat.roughness = 0.95
	shell_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var portal_mat := StandardMaterial3D.new()
	portal_mat.albedo_color = Color(0.62, 0.62, 0.6)
	portal_mat.roughness = 0.9
	portal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_texture = ph("concrete_pavement_diffuse_1k.jpg")
	head_mat.uv1_triplanar = true
	head_mat.uv1_scale = Vector3(0.18, 0.18, 0.18)
	head_mat.albedo_color = Color(0.78, 0.77, 0.74)
	head_mat.roughness = 0.92
	head_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.albedo_color = Color(1.0, 0.86, 0.6)
	lamp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := Node3D.new()
	node.name = "Tunnel"
	track.add_child(node)
	for i: int in [i0, i1]:
		node.add_child(_headwall(path, i, head_mat))
	for def: Array in [[inner, wall_mat, true], [outer, shell_mat, true], [portal, portal_mat, true], [floor_st, portal_mat, true], [lamps, lamp_mat, false]]:
		var st: SurfaceTool = def[0]
		if def[2]:
			st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = def[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if def[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	# warm fill inside so the car is not a silhouette (three lamps cover the length)
	for f: float in [0.2, 0.5, 0.8]:
		var l := OmniLight3D.new()
		l.light_cull_mask &= ~Grove.CANOPY_LAYER
		var li := path.index_at(lerpf(s0, s1, f))
		l.position = path.positions[li] + Vector3(0, 4.2, 0)
		l.omni_range = (s1 - s0) * 0.26
		l.light_energy = 4.0
		l.light_specular = 0.24
		l.light_color = Color(1.0, 0.86, 0.62)
		l.shadow_enabled = false
		node.add_child(l)


## Portal face set into the hillside at sample i: a concrete wall from the tube's outer arch out to
## HEADWALL_HALF_W and up to the hilltop, with a coping along the top.
static func _headwall(path: TrackPath, i: int, mat: Material) -> Node3D:
	var ring_n := 14
	var ow := TUNNEL_HALF_W + TUNNEL_SHELL * 1.6
	var oh := TUNNEL_H + TUNNEL_SHELL + 0.3
	var top := TUNNEL_COVER + 0.6
	var poly := PackedVector2Array()
	for k in ring_n + 1:                                    # outer arch, right foot -> left foot
		var a := PI * float(k) / ring_n
		poly.append(Vector2(cos(a) * ow, sin(a) * oh - 0.3))
	for q: Vector2 in [Vector2(-ow, -1.0), Vector2(-HEADWALL_HALF_W, -1.0), Vector2(-HEADWALL_HALF_W, top),
			Vector2(HEADWALL_HALF_W, top), Vector2(HEADWALL_HALF_W, -1.0), Vector2(ow, -1.0)]:
		poly.append(q)
	var idx := Geometry2D.triangulate_polygon(poly)
	var c := path.positions[i]
	var r := path.right(i)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in idx:
		var q := poly[j]
		st.add_vertex(c + r * q.x + Vector3.UP * q.y)
	st.generate_normals()
	var face := MeshInstance3D.new()
	face.name = "Headwall"
	face.mesh = st.commit()
	face.material_override = mat
	var holder := Node3D.new()
	holder.add_child(face)
	# coping: a slab along the top edge, square to the road
	var cap := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(HEADWALL_HALF_W * 2.0 + 0.6, 0.55, 1.4)
	cap.mesh = box
	cap.material_override = mat
	var f := path.forward(i)
	cap.transform = Transform3D(Basis(r, Vector3.UP, -Vector3(f.x, 0.0, f.z).normalized()), c + Vector3.UP * (top - 0.1))
	holder.add_child(cap)
	return holder


const FINISH_BEFORE_END_M := 40.0       ## RaceDirector.start puts the finish this far before the end of the road

## Arch over the road. kind: "start" (red), "checkpoint" (blue, slimmer, no chequers) or "finish"
## (chequered, taller, flags either side and a chequered line painted across the road).
static func _gantry(track: Node3D, path: TrackPath, s: float, kind: String, label: String, signs: SignVerge = null) -> void:
	var t := path.transform_at(s)
	var g := Node3D.new()
	g.name = "Gantry_" + kind
	# a proper right-handed frame (-Z = driving direction): transform_at's basis is mirrored, which
	# would print the lettering back to front
	g.transform = Transform3D(Basis.looking_at(path.forward(path.index_at(s)), Vector3.UP), t.origin)
	var finish := kind == "finish"
	var cp := kind == "checkpoint"
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.17, 0.2)
	var h := 7.0 if finish else (5.2 if cp else 6.0)
	var band_h := 1.5 if finish else (0.75 if cp else 0.95)
	var colour := Color(0.9, 0.15, 0.1) if kind == "start" else (Color(0.1, 0.42, 0.9) if cp else Color(0.95, 0.95, 0.95))
	# Keep the split fixed. Span the sign as well if its approach crosses a leg.
	var leg := maxf(4.9, path.rail(path.index_at(s)) + 0.55)
	if signs != null:
		for side: float in [-1.0, 1.0]:
			if signs.clearance(g.transform * Vector3(side * leg, 0, 0)) < 1.0:
				leg = maxf(leg, 6.2)
				break
	var width := leg * 2.0 + 0.3
	for x: float in [-leg, leg]:
		g.add_child(_box(Vector3(0.35 if finish else 0.3, h, 0.35 if finish else 0.3), Vector3(x, h * 0.5, 0), dark))
	var ban: Material
	if cp:
		var bm := StandardMaterial3D.new()
		bm.albedo_color = colour
		bm.emission_enabled = true
		bm.emission = colour * 0.5
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		ban = bm
	else:
		var sm := ShaderMaterial.new()
		sm.shader = load("res://game/assets/shaders/checker.gdshader")
		sm.set_shader_parameter("stripe", Vector3(colour.r, colour.g, colour.b))
		ban = sm
	var by := h - band_h * 0.5 - 0.1
	if _def.get("guia", false):
		GuiaScenery.register_gate(track, g.transform, by, width, band_h, 1 if cp else 2, leg)
	for face_z: float in [-0.13, 0.13]:            # one quad per side so the banner reads from both directions
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(width, band_h)
		q.mesh = qm
		q.material_override = ban
		q.position = Vector3(0, by, face_z)
		g.add_child(q)
	g.add_child(_box(Vector3(width, band_h - 0.05, 0.22), Vector3(0, by, 0), dark))
	g.add_child(_box(Vector3(width, 0.12, 0.3), Vector3(0, h + 0.05, 0), dark))
	# name plate above the banner, readable from the approach
	var plate_h := 0.9 if finish else 0.7
	var plate_col := Color(0.04, 0.04, 0.05) if finish else colour.darkened(0.25)
	g.add_child(_box(Vector3(6.4 if finish else 5.4, plate_h, 0.2), Vector3(0, h + 0.1 + plate_h * 0.5, 0), _flat(plate_col)))
	for side: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = label
		l.font = load("res://game/assets/fonts/ui_tc.ttf")
		l.font_size = 96
		l.pixel_size = 0.0062 if finish else 0.005
		l.modulate = Color(1.0, 0.86, 0.2) if finish else Color.WHITE
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.position = Vector3(0, h + 0.1 + plate_h * 0.5, side * 0.12)
		l.rotation.y = 0.0 if side > 0.0 else PI       # +Z face meets the approaching driver; -Z face is seen in the mirror / reverse
		g.add_child(l)
	if finish:
		var fmat := ShaderMaterial.new()
		fmat.shader = load("res://game/assets/shaders/checker.gdshader")
		fmat.set_shader_parameter("stripe_h", 0.0)
		fmat.set_shader_parameter("cells", Vector2(7.0, 5.0))
		if path.widths.is_empty():
			var line := MeshInstance3D.new()
			var lm := QuadMesh.new()
			lm.size = Vector2(TrackCatalog.ROAD_WIDTH, 1.6)
			line.mesh = lm
			var lmat := fmat.duplicate() as ShaderMaterial
			lmat.set_shader_parameter("cells", Vector2(14.0, 3.0))
			line.material_override = lmat
			line.rotation.x = -PI * 0.5
			line.position = Vector3(0, 0.03, 0)
			g.add_child(line)
		else:
			# On the street circuit the grid is paint, including in reverse.
			var road: ShaderMaterial = track.get_meta("road_material")
			road.set_shader_parameter("grid_metres", s)
		# flags fly from masts on the arch's two top corners, clear of the roadside bushes
		for x: float in [-leg, leg]:
			g.add_child(_box(Vector3(0.12, 3.4, 0.12), Vector3(x, h + 1.7, 0), dark))
			for face_z: float in [-0.04, 0.04]:
				var f := MeshInstance3D.new()
				var fq := QuadMesh.new()
				fq.size = Vector2(2.2, 1.5)
				f.mesh = fq
				f.material_override = fmat
				f.position = Vector3(x + signf(x) * 1.16, h + 2.6, face_z)
				g.add_child(f)
	track.add_child(g)


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	return m


# ---------- baked scenery ----------
static func _baked(track: Node3D, key: String, theme: Dictionary, path: TrackPath, signs: SignVerge = null) -> void:
	var dir := "res://game/assets/models/" + key + "_"
	var city: StreetSurvey
	if ResourceLoader.exists(dir + "street.res"):
		city = load(dir + "street.res") as StreetSurvey
	if ResourceLoader.exists(dir + "terrain.res"):
		var mi := MeshInstance3D.new()
		mi.name = "Terrain"
		mi.mesh = load(dir + "terrain.res")
		var tm := ShaderMaterial.new()
		if city != null:
			tm.shader = load("res://game/assets/shaders/paving.gdshader")
			tm.set_shader_parameter("paving", ph(theme["ground_tex"]))
			tm.set_shader_parameter("night", theme["fill_light"])
		else:
			tm.shader = load("res://game/assets/shaders/terrain.gdshader")
			tm.set_shader_parameter("grass_tex", ph(theme["grass_tex"]))
			tm.set_shader_parameter("ground_tex", ph(theme["ground_tex"]))
			var gt: Color = theme["green_tint"]
			tm.set_shader_parameter("green_tint", Vector3(gt.r, gt.g, gt.b))
			tm.set_shader_parameter("cloud_shadow", _cloud_shadow(theme))
			tm.set_shader_parameter("dry", float(theme.get("dry", 0.4)))
			tm.set_shader_parameter("snow", 1.0 if float(theme["frost"]) > 0.0 else 0.0)
		tm.set_shader_parameter("dapple", tex("dapple"))
		tm.set_shader_parameter("wet", bool(theme.get("rain", false)))
		mi.material_override = tm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mi)
		track.set_meta("terrain_material", tm)
	else:
		push_warning("terrain not baked for %s: run tools/bake_tracks.gd" % key)
	var catalog := load(Grove.LIBRARY) as MeshLibrary
	var canopy := Grove.canopy(catalog, theme, tex("dapple"), _cloud_shadow(theme))
	var small := _cutout(ph("imp_island_tree_02.png"), 0.74, 0.38, theme)
	if track.has_meta("road_material"):
		track.set_meta("shutter_materials", [canopy, small, track.get_meta("road_material")])
	if ResourceLoader.exists(dir + "tufts.res"):
		var verge := VergeGrass.new()
		verge.setup(load(dir + "tufts.res") as TreeField, theme)
		track.add_child(verge)
	var fields: Array[TreeField] = []
	for def: Array in [["trees", "Trees"], ["trees_b", "TreesB"]]:
		if ResourceLoader.exists(dir + def[0] + ".res"):
			var source := load(dir + def[0] + ".res") as TreeField
			var field := Grove.survey(catalog, source, key, def[0] == "trees")
			fields.append(field)
			Grove.cells(track, field, def[1], canopy)
	if ResourceLoader.exists(dir + "bushes.res"):
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Bushes"
		var field := load(dir + "bushes.res") as TreeField
		mmi.multimesh = signs.bushes(field) if signs != null else field.to_multimesh()
		mmi.material_override = small
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track.add_child(mmi)
	Landscape.build(track, path, theme, fields, key)
	if track.has_meta("crown_map"):
		var crowns: ImageTexture = track.get_meta("crown_map")
		crowns.set_meta("leaves", canopy.get_shader_parameter("branch"))
		crowns.set_meta("conifer", Grove.species(key, true) >= Grove.CEDAR)
	if ResourceLoader.exists(dir + "buildings.res"):
		var fm := ShaderMaterial.new()
		fm.shader = load("res://game/assets/shaders/facade.gdshader")
		fm.set_shader_parameter("lit_ratio", 0.63 if theme["fill_light"] else (0.36 if theme["lamps_lit"] else 0.1))
		fm.set_shader_parameter("twilight", theme["twilight"])
		fm.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
		fm.set_shader_parameter("deck", ph(theme.sky))
		fm.set_shader_parameter("celestial", TrackTheme.sky_frame(theme))
		fm.set_shader_parameter("sky_energy", theme.sky_energy)
		fm.set_shader_parameter("night", theme["fill_light"])
		fm.set_shader_parameter("wall_a", ph("concrete_tile_facade_diffuse_1k.jpg"))
		fm.set_shader_parameter("wall_b", ph("rectangular_facade_tiles_02_diffuse_1k.jpg"))
		fm.set_shader_parameter("wall_c", ph("brick_wall_006_diffuse_1k.jpg"))
		var acg := TEX_DIR + "acg/"
		if ResourceLoader.exists(acg + "facade002_color.jpg"):
			fm.set_shader_parameter("tower_a", load(acg + "facade002_color.jpg"))
			fm.set_shader_parameter("tower_a_em", load(acg + "facade002_emission.jpg"))
			fm.set_shader_parameter("tower_b", load(acg + "facade003_color.jpg"))
			fm.set_shader_parameter("tower_b_em", load(acg + "facade003_emission.jpg"))
			fm.set_shader_parameter("tower_c", load(acg + "facade006_color.jpg"))
			fm.set_shader_parameter("photo", 1.0)
		var lots := load(dir + "buildings.res") as TreeField
		if city != null:
			city.install(track, theme, fm, canopy)
			track.set_meta("facade_material", fm)
			# Assemble a per-scene list. Never mutate a shared Resource,
			# otherwise a reload or return leg would duplicate whole streets.
			var full := TreeField.new()
			full.transforms = lots.transforms + city.infill.transforms
			full.colors = lots.colors + city.infill.colors
			lots = full
		_district(track, lots, fm)


## Unit lots from the same survey as the shop placement and road shadows.
## A second route direction changes the driver's approach, never the skyline.
static func _district(track: Node3D, lots: TreeField, facade: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "Buildings"
	track.add_child(root)
	var library := load("res://game/assets/models/city_forms.res") as MeshLibrary
	var groups: Array[PackedInt32Array] = []
	groups.resize(library.get_item_list().size())
	for k in lots.instance_count():
		var height := lots.transforms[k * 12 + 4]
		# The seed belongs to a lot, not to an angle, frame or camera.
		var kind := 8
		if height >= 8.0:
			var tint := lots.colors[k]
			kind = int((tint.r * 43.7 + tint.b * 87.1 + tint.g * 13.4)) % 4
			if height >= 21.5:
				kind += 4
		groups[kind].append(k)
	for kind in groups.size():
		var members: PackedInt32Array = groups[kind]
		if members.is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = library.get_item_mesh(kind)
		batch.instance_count = members.size()
		for i in members.size():
			var k := members[i]
			batch.set_instance_transform(i, lots.transform_at(k))
			batch.set_instance_color(i, lots.colors[k])
		var block := MultiMeshInstance3D.new()
		block.name = library.get_item_name(kind)
		block.multimesh = batch
		block.material_override = facade
		root.add_child(block)


## Alpha-scissor foliage card material (no blending => no sorting, depth-tested, mobile friendly).
static func _cutout(t: Texture2D, wrap_min: float, wrap_gain: float, theme: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/foliage.gdshader")
	m.set_shader_parameter("tex", t)
	m.set_shader_parameter("wrap_min", wrap_min)
	m.set_shader_parameter("wrap_gain", wrap_gain)
	m.set_shader_parameter("dapple", tex("dapple"))
	m.set_shader_parameter("cloud_shadow", _cloud_shadow(theme))
	m.set_shader_parameter("night", theme["fill_light"])
	m.set_shader_parameter("wet", bool(theme.get("rain", false)))
	var tone: Color = theme["foliage_tone"]
	# The leaf cards are unshaded. Match the overcast and moonlit terrain explicitly.
	var light := 0.73 if theme["fill_light"] else (0.83 if theme.get("rain", false) else 1.0)
	m.set_shader_parameter("tone", Vector3(tone.r, tone.g, tone.b) * light)
	# Backlit leaves pick up cooler skylight, most visibly against a low warm sun.
	var sun_color: Color = theme["sun_color"]
	var warmth := clampf((sun_color.r - sun_color.b) * float(theme["sun_energy"]), 0.0, 1.0)
	m.set_shader_parameter("shade_tint", Vector3(0.83, 0.89, 0.98).lerp(Vector3(0.57, 0.74, 1.04), warmth))
	m.set_shader_parameter("frost", theme["frost"])
	m.set_shader_parameter("sun_dir", TrackTheme.sun_direction(theme))
	m.set_shader_parameter("golden_hour", theme["golden_hour"])
	return m
