extends RefCounted
## CONCEPT GT rear trim, in metres in the wheel-aligned Body frame. Two surfaces on one mesh:
## dark metal with vertex-coloured bevels, and lenses driven by the car's actual brake material.
const RUBBER := Color(0.016, 0.02, 0.026)
const GRAPHITE := Color(0.095, 0.113, 0.135)
const ALLOY := Color(0.48, 0.53, 0.58)
const STEPS := 13
const FLEET := {"coupe": 2, "muscle": 3, "sedan": 4, "tofu": 5, "hyper": 6, "pod": 7, "liner": 8,
	"sprint": 9, "roadster": 10, "apex": 11, "vector": 12, "kart": 13, "formula": 14, "grandprix": 15, "moto": 16}
static var _plates := {}


## Plain reflective TR-01 number plate. Mipmaps keep the dark glyphs stable
## at the ~26 CSS pixels of a phone chase view.
static func plate(number := 1) -> ImageTexture:
	if not _plates.has(number):
		_plates[number] = ImageTexture.create_from_image(_plate_image(number))
	return _plates[number]


static func _plate_image(number: int) -> Image:
	var img := Image.create_empty(112, 28, false, Image.FORMAT_RGB8)
	var ink := Color("102031")
	img.fill(ink)
	img.fill_rect(Rect2i(7, 1, 98, 26), Color("e7ecdf"))
	img.fill_rect(Rect2i(9, 3, 8, 22), Color("c52d25"))
	const DIGITS := [
		[14, 17, 17, 17, 17, 17, 14], [4, 12, 20, 4, 4, 4, 31],
		[14, 17, 1, 2, 4, 8, 31], [30, 1, 1, 14, 1, 1, 30],
		[2, 6, 10, 18, 31, 2, 2], [31, 16, 16, 30, 1, 1, 30],
		[14, 16, 16, 30, 17, 17, 14], [31, 1, 2, 4, 8, 8, 8],
		[14, 17, 17, 14, 17, 17, 14], [14, 17, 17, 15, 1, 2, 28]]
	var glyphs := [[31, 31, 4, 4, 4, 4, 4], [30, 17, 17, 30, 20, 18, 17], DIGITS[floori(number / 10.0)], DIGITS[number % 10]]
	img.fill_rect(Rect2i(54, 12, 7, 4), ink)
	for i in glyphs.size():
		var x := 20 + 17 * i + (10 if i >= 2 else 0)
		for y in 7:
			for b in 5:
				if glyphs[i][y] & (16 >> b):
					img.fill_rect(Rect2i(x + b * 3, 3 + y * 3, 3, 3), ink)
	if number != 1:
		# White swatch for vertex-coloured metal. Mesh UVs reserve
		# the upper left 112 x 28 pixels for the number plate.
		var atlas := Image.create_empty(256, 64, false, Image.FORMAT_RGB8)
		atlas.fill(Color.WHITE)
		atlas.blit_rect(img, Rect2i(0, 0, 112, 28), Vector2i.ZERO)
		img = atlas
	img.generate_mipmaps()
	return img


static func fit(body: Node3D, lamp: StandardMaterial3D) -> void:
	var trim := SurfaceTool.new()
	var lenses := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	_deck_lip(trim)
	lenses.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		# Swept lamp pockets, a fine upper lip and two light guides on either side.
		_band(trim, side, 0.0, 0.88, 0.615, 0.576, 0.096, 0.139, 0.015, RUBBER)
		_band(trim, side, 0.0, 0.88, 0.711, 0.715, 0.014, 0.012, 0.019, Color(0.26, 0.28, 0.31))
		_band(trim, side, 0.14, 0.83, 0.637, 0.592, 0.018, 0.024, 0.021, GRAPHITE)
		_band(trim, side, 0.16, 0.855, 0.65, 0.643, 0.049, 0.064, 0.021, Color(0.39, 0.043, 0.055))
		_band(lenses, side, 0.195, 0.84, 0.662, 0.662, 0.023, 0.039, 0.026, Color.WHITE)
		_band(lenses, side, 0.535, 0.81, 0.63, 0.614, 0.014, 0.023, 0.025, Color.WHITE)
		_band(trim, side, 0.014, 0.079, 0.64, 0.673, 0.021, 0.02, 0.028, ALLOY)
		# The crease tucks the red bumper under the lamp pocket. A
		# rolled lower edge catches the sky above the black diffuser.
		_band(trim, side, 0.0, 0.875, 0.593, 0.55, 0.013, 0.018, 0.014, Color("3c1318"))
		_band(trim, side, 0.0, 0.486, 0.37, 0.401, 0.021, 0.009, 0.015, Color("392829"))
		_band(trim, side, 0.0, 0.486, 0.359, 0.38, 0.016, 0.019, 0.022, Color("59616b"))
		# Return vents above the rear valance, with three angled vanes.
		_band(trim, side, 0.515, 0.864, 0.315, 0.358, 0.04, 0.156, 0.014, RUBBER)
		for row in 3:
			_band(trim, side, 0.57 + row * 0.072, 0.841, 0.337 + row * 0.031, 0.371 + row * 0.048, 0.016, 0.018, 0.024, Color("56636c"))
		# Recessed oval outlets with metal rims, plus vertical diffuser strakes.
		_outlet(trim, side * 0.57)
		for x: float in [0.26, 0.368]:
			var foot := Vector3(side * x, 0.137, 1.799)
			_quad(trim, foot, foot + Vector3(0, 0.167, 0.039), foot + Vector3(0.021, 0.167, 0.039), foot + Vector3(0.021, 0, 0), GRAPHITE)
			_quad(trim, foot, foot + Vector3(0, 0, -0.25), foot + Vector3(0, 0.167, -0.18), foot + Vector3(0, 0.167, 0.039), RUBBER)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.metallic = 0.45
	metal.roughness = 0.43
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	trim.set_material(metal)
	trim.generate_normals()
	var mesh := trim.commit()
	lenses.set_material(lamp)
	lenses.generate_normals()
	lenses.commit(mesh)
	var part := MeshInstance3D.new()
	part.name = "RearTrim"
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(part)


## A swept graphite lip follows the rear deck and steps up into the air at its
## trailing edge. Its end caps, bevel and underside share the existing trim pass.
static func _deck_lip(st: SurfaceTool) -> void:
	var last := PackedVector3Array()
	const SEGMENTS := 24
	const FINISH := [RUBBER, GRAPHITE, Color(0.31, 0.33, 0.36), GRAPHITE, RUBBER, RUBBER]
	for i in SEGMENTS + 1:
		var t := 2.0 * i / SEGMENTS - 1.0
		var x := 0.82 * t
		var arc := t * t
		var y := 0.866 - 0.039 * arc
		var z := 1.649 - 0.122 * arc
		var ring := PackedVector3Array([
			Vector3(x, y - 0.073, z - 0.018),
			Vector3(x, y + 0.006, z - 0.056),
			Vector3(x, y + 0.052, z + 0.075),
			Vector3(x, y + 0.05, z + 0.091),
			Vector3(x, y + 0.023, z + 0.091),
			Vector3(x, y - 0.073, z + 0.035)])
		if i > 0:
			for edge in ring.size():
				var next := (edge + 1) % ring.size()
				_quad(st, last[edge], ring[edge], ring[next], last[next], FINISH[edge])
		if i == 0 or i == SEGMENTS:
			_quad(st, ring[0], ring[1], ring[2], ring[5], GRAPHITE)
			_quad(st, ring[5], ring[2], ring[3], ring[4], GRAPHITE)
		last = ring


## Quadratic crown and the tighter roll-off at the bumper corners, fitted to the GT shell.
static func _point(x: float, y: float, offset: float) -> Vector3:
	var x2 := x * x
	var top := maxf(0.0, y - 0.6)
	var z := 1.824 - 0.58 * (y - 0.45) * (y - 0.45) - 1.2 * top * top
	z -= x2 * (0.071 + x2 * (0.073 + x2 * 0.33 * (y - 0.46)))
	return Vector3(x, y, z + offset)


static func _band(st: SurfaceTool, side: float, x0: float, x1: float, y0: float, y1: float, h0: float, h1: float, offset: float, colour: Color) -> void:
	var a := _point(side * x0, y0, offset)
	var b := _point(side * x0, y0 + h0, offset)
	for i in range(1, STEPS + 1):
		var t := float(i) / STEPS
		var x := side * lerpf(x0, x1, t)
		var y := lerpf(y0, y1, t)
		var c := _point(x, y + lerpf(h0, h1, t), offset)
		var d := _point(x, y, offset)
		if side > 0.0:
			_quad(st, a, b, c, d, colour)
		else:
			_quad(st, d, c, b, a, colour)
		a = d
		b = c


static func _outlet(st: SurfaceTool, x: float) -> void:
	var centre := Vector3(x, 0.257, 1.804)
	for i in STEPS:
		var a := TAU * i / STEPS
		var b := TAU * (i + 1) / STEPS
		var u := Vector3(0.098 * cos(a), 0.051 * sin(a), 0.0)
		var v := Vector3(0.098 * cos(b), 0.051 * sin(b), 0.0)
		var lip := Vector3(0, 0, 0.009)
		_quad(st, centre + u, centre + u * 0.8 + lip, centre + v * 0.8 + lip, centre + v, ALLOY)
		_quad(st, centre + u, centre + v, centre + v - lip * 10.0, centre + u - lip * 10.0, GRAPHITE)
		st.set_color(RUBBER)
		for point: Vector3 in [centre, centre + v * 0.8 + lip, centre + u * 0.8 + lip]:
			st.add_vertex(point)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	st.set_color(colour)
	for point: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(point)
