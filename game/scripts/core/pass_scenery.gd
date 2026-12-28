class_name PassScenery
extends RefCounted
## Roadside scale cues on the landward verge. All distances are measured in
## the original course direction, even if today's race starts at the far end.

# Keep the feeder outside the sign strip in both directions, including wet races.
const POST_X := -6.12
const WIRE_HEIGHT := 8.4
const CROSS_ARMS := [-0.92, 0.0, 0.92]


static func rural(course: Dictionary) -> bool:
	return not course.get("circuit", false) and course["theme"] != "city"


static func posts(course: Dictionary, path: TrackPath) -> Array[int]:
	var result: Array[int] = []
	if not rural(course):
		return result
	for i in range(19, path.count() - 8, 17):
		if absf(path.curvature[i]) > 1.0 / 37.0 or absf(path.curvature[i - 1]) > 1.0 / 37.0:
			continue
		var s := path.distance_at(i)
		if TrackCatalog.in_tunnel(course, s, 14.0):
			continue
		# Leave the lamp standards, timing gates and finish truss clear.
		var fraction := (s - 22.0) / (path.length - 62.0)
		if absf(s - (path.length - 40.0)) < 4.0 or absf(fraction * 3.0 - roundf(fraction * 3.0)) * path.length < 12.0:
			continue
		if absf(wrapf(i - 10.0, -30.0, 30.0)) < 2.0:
			continue
		result.append(i)
	return result


static func anchor(path: TrackPath, i: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, path.headings[i]), path.positions[i] + POST_X * path.right(i))


static func install(track: Node3D, path: TrackPath, course: Dictionary, theme: Dictionary) -> void:
	if not rural(course):
		return
	if course.get("reverse_sun", false):
		path = path.reversed()
		course = TrackCatalog.get_def(course["id"])
	var sites := posts(course, path)
	var poles: Array[Transform3D] = []
	var wire := SurfaceTool.new()
	wire.begin(Mesh.PRIMITIVE_TRIANGLES)
	var connected := false
	var previous := -1
	for i in sites:
		var xf := anchor(path, i)
		if previous >= 0 and i - previous == 17 and not TrackCatalog.in_tunnel(course, path.distance_at(i - 8), 18.0):
			_suspend(wire, poles.back(), xf)
			connected = true
		poles.append(xf)
		previous = i
	if poles.is_empty():
		return
	var cement := StandardMaterial3D.new()
	cement.vertex_color_use_as_albedo = true
	cement.roughness = 0.74
	track.add_child(TrackBuilder._multimesh("FeederPoles", _pole(), poles, cement))
	if connected:
		var cable := ShaderMaterial.new()
		cable.shader = load("res://game/assets/shaders/cable.gdshader")
		_add(track, "SpanWires", wire.commit(), cable)
	_wall(track, path, course, theme)


static func _add(track: Node3D, label: String, mesh: ArrayMesh, material: Material) -> void:
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = mesh
	obj.material_override = material
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	track.add_child(obj)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, colour: Color) -> void:
	st.set_color(colour)
	st.set_normal((c - a).cross(b - a).normalized())
	for p: Vector3 in [a, b, c, b, d, c]:
		st.add_vertex(p)


## Tapered concrete shaft, porcelain insulators, mounting band and transformer.
static func _shaft(st: SurfaceTool, p: Vector3, height: float, radius: float, top: float, col: Color) -> void:
	var a := Vector3.RIGHT
	for i in 8:
		var b := a.rotated(Vector3.UP, TAU / 8.0)
		var roof := p + Vector3.UP * height
		_quad(st, p + a * radius, roof + a * top, p + b * radius, roof + b * top, col)
		a = b


static func _pole() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.53, 0.526, 0.485)
	var alloy := Color(0.245, 0.258, 0.263)
	_shaft(st, Vector3.DOWN * 0.26, 8.65, 0.154, 0.095, stone)
	for i in 7:
		_shaft(st, Vector3.UP * i * 0.225, 0.225, 0.161, 0.161, Color(0.96, 0.67, 0.10) if i % 2 else Color(0.07, 0.08, 0.09))
	for y: float in [4.6, 5.45, 6.35, 7.38]:
		_shaft(st, Vector3.UP * y, 0.08, 0.154, 0.154, alloy)
	var drum := Vector3(-0.38, 5.58, 0)
	_shaft(st, drum, 0.84, 0.246, 0.246, Color(0.41, 0.462, 0.468))
	_shaft(st, drum + Vector3.UP * 0.805, 0.084, 0.268, 0.268, alloy)
	for z: float in [-0.06, 0.06]:
		var x := signf(z) * 1.10
		_quad(st, Vector3(-x, 8.0, z), Vector3(-x, 8.14, z), Vector3(x, 8.0, z), Vector3(x, 8.14, z), alloy)
	for x: float in CROSS_ARMS:
		_shaft(st, Vector3(x, 8.08, 0), 0.35, 0.058, 0.04, Color(0.56, 0.62, 0.65))
		_shaft(st, Vector3(x, 8.28, 0), 0.07, 0.096, 0.08, alloy)
	st.index()
	return st.commit()


static func _suspend(st: SurfaceTool, a: Transform3D, b: Transform3D) -> void:
	for x: float in CROSS_ARMS:
		var end := Vector3(x, WIRE_HEIGHT, 0)
		var start := a * end
		var finish := b * end
		var last := start
		for j in range(1, 7):
			var f := j / 6.0
			var point := start.lerp(finish, f) - Vector3.UP * 4.2 * f * (1.0 - f)
			st.set_normal((point - last).normalized())
			for index: int in [0, 1, 2, 1, 3, 2]:
				st.set_uv(Vector2(float(index % 2) - 0.5, 0.0))
				st.add_vertex(last if index < 2 else point)
			last = point


## A battered stone facing, narrow cap and short return into the slope.
## Only on the inland side. The physical rail remains the edge of the course.
static func _wall(track: Node3D, path: TrackPath, course: Dictionary, theme: Dictionary) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Leave a natural break at the forest tree rooted inside the cap. Both
	# directions keep its original position and baked shadow.
	var forest: bool = course["id"] == "TRK-02"
	var active := false
	var count := 0
	for i in path.count():
		var s := path.distance_at(i)
		var top := clampf(1.0 + 1.46 * sin(s * 0.024 + 0.32) + 0.58 * sin(s * 0.043), -0.34, 2.65)
		if TrackCatalog.in_tunnel(course, s, 20.0) or absf(path.curvature[i]) > 0.047:
			top = -0.34
		elif forest and absf(s - 506.3) < 9.0:
			top = lerpf(-0.34, top, smoothstep(3.0, 9.0, absf(s - 506.3)))
		var p := path.positions[i]
		var inland := -path.right(i)
		var run := [Vector2(5.48, -0.62), Vector2(5.48 + top * 0.18, top), Vector2(5.85 + top * 0.18, top), Vector2(7.9, -0.55)]
		for v: Vector2 in run:
			st.set_uv(Vector2(s, v.y))
			st.set_uv2(Vector2(top - v.y, v.x))
			st.set_normal(-inland)
			st.add_vertex(p + inland * v.x + Vector3.UP * v.y)
		if i > 0 and (active or top > 0):
			var n := (i - 1) * 4
			for k in 3:
				for j: int in [0, 1, 4, 1, 5, 4]:
					st.add_index(n + k + j)
				count += 1
		active = top > 0
	if count == 0:
		return
	var face := ShaderMaterial.new()
	face.shader = load("res://game/assets/shaders/embankment.gdshader")
	face.set_shader_parameter("stone", TrackBuilder.ph("concrete_pavement_diffuse_1k.jpg"))
	face.set_shader_parameter("moss", TrackBuilder.ph(theme["ground_tex"]))
	face.set_shader_parameter("dapple", TrackBuilder.tex("dapple"))
	face.set_shader_parameter("snow", float(theme["frost"]) > 0.0)
	face.set_shader_parameter("rain", bool(theme.get("rain", false)))
	_add(track, "CutSlope", st.commit(), face)
