extends RefCounted
## CONCEPT GT rear trim, in metres in the wheel-aligned Body frame. Two surfaces on one mesh:
## dark metal with vertex-coloured bevels, and lenses driven by the car's actual brake material.
const RUBBER := Color(0.016, 0.02, 0.026)
const GRAPHITE := Color(0.095, 0.113, 0.135)
const ALLOY := Color(0.48, 0.53, 0.58)
const STEPS := 16


static func fit(body: Node3D, lamp: StandardMaterial3D) -> void:
	var trim := SurfaceTool.new()
	var lenses := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	lenses.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		# Swept lamp pockets, a fine upper lip and two light guides on either side.
		_band(trim, side, 0.0, 0.88, 0.615, 0.576, 0.096, 0.139, 0.015, RUBBER)
		_band(trim, side, 0.0, 0.88, 0.711, 0.715, 0.014, 0.012, 0.019, GRAPHITE)
		_band(trim, side, 0.14, 0.83, 0.637, 0.592, 0.018, 0.024, 0.021, GRAPHITE)
		_band(lenses, side, 0.195, 0.84, 0.662, 0.664, 0.018, 0.032, 0.024, Color.WHITE)
		_band(lenses, side, 0.535, 0.81, 0.63, 0.614, 0.012, 0.017, 0.024, Color.WHITE)
		_band(trim, side, 0.014, 0.079, 0.64, 0.673, 0.021, 0.02, 0.028, ALLOY)
		# Return vents above the rear valance, with three angled vanes.
		_band(trim, side, 0.515, 0.864, 0.315, 0.358, 0.04, 0.156, 0.014, RUBBER)
		for row in 3:
			_band(trim, side, 0.57 + row * 0.072, 0.841, 0.337 + row * 0.031, 0.371 + row * 0.048, 0.012, 0.012, 0.02, GRAPHITE)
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
