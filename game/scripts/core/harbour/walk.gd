extends Node3D
## Outside the measured event barriers. The race supplies an absolute clock,
## so culling never rewinds individual walkers.
const Paths := preload("res://game/scripts/core/harbour/walk_paths.gd")
const Body := preload("res://game/scripts/core/harbour/pedestrian_mesh.gd")
const SEEDS: Array[float] = [.337, .182, .537, .824, .086, .442, .697, .905, .267, .611]
const RANGE_M := 190.0
var _groups: Array[MultiMeshInstance3D] = []
var _gait := PackedFloat32Array()


func install(track: Node3D, theme: Dictionary, lamps: bool, warm: Array) -> void:
	name = "HarbourWalk"
	track.add_child(self)
	_gait.resize(5)
	var rain := bool(theme.get("rain", false))
	var figure := Body.build(rain)
	var clothes := ShaderMaterial.new()
	clothes.shader = load("res://game/assets/shaders/pedestrian.gdshader")
	clothes.set_shader_parameter("night", theme.fill_light)
	clothes.set_shader_parameter("rain_gear", rain)
	clothes.set_shader_parameter("sky_energy", theme.sky_energy)
	clothes.set_shader_parameter("harbour_lamps", lamps)
	var shade := ShaderMaterial.new()
	shade.shader = load("res://game/assets/shaders/pedestrian_shadow.gdshader")
	shade.set_shader_parameter("to_sun", TrackTheme.sun_direction(theme))
	shade.set_shader_parameter("cast_strength", 0.0 if theme.fill_light else clampf(.32 * theme.sun_energy, .0, .48))
	if track.has_meta("guia_light"):
		GuiaScenery._bind_light(track, clothes)
		GuiaScenery._bind_light(track, shade)
	figure.surface_set_material(0, clothes)
	_add_contact(figure, shade, 6 if rain else 8)
	for g in Paths.GROUP_COUNT:
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.use_custom_data = true
		# Compatibility multiplies vertex colours by the instance tint.
		# Supply the identity explicitly so the clothing keeps its colours.
		instances.use_colors = true
		instances.mesh = figure
		instances.instance_count = Paths.size(g)
		instances.custom_aabb = Paths.bounds(g)
		for actor in instances.instance_count:
			instances.set_instance_color(actor, Color.WHITE)
		var batch := MultiMeshInstance3D.new()
		batch.name = "Pavement%d" % g
		batch.multimesh = instances
		# The parked coach and pedestrians are across the race wall.
		# No unshadowed road cone through the barrier or parked coach.
		if theme.get("headlight", false):
			batch.layers = GuiaScenery.SHELTERED_TIER
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		_groups.append(batch)
		_place(g, 0.0)
	warm.append(_groups[0])


func _add_contact(figure: ArrayMesh, shade: ShaderMaterial, sides: int) -> void:
	# Rise gently away from the centre of the fitted pavement tangent.
	# The outer vertices stay within the swept 1.05 m footprint.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		surface.add_vertex(Vector3(0., .006, 0.))
		for k in [i, (i+1)%sides]:
			var v := Vector2.from_angle(k * TAU / sides) * 1.05
			surface.add_vertex(Vector3(v.x, .027, v.y))
	surface.set_material(shade)
	surface.index()
	surface.commit(figure)


func pose(eye: Vector3, seconds: float) -> void:
	for g in Paths.GROUP_COUNT:
		var box := Paths.bounds(g)
		var nearest := eye.clamp(box.position, box.end)
		var batch := _groups[g]
		var close := eye.distance_squared_to(nearest) <= RANGE_M * RANGE_M
		if close:
			_place(g, seconds)
		if batch.visible != close:
			batch.visible = close


func _place(group: int, seconds: float) -> void:
	var field := _groups[group].multimesh
	for i in field.instance_count:
		var id := Paths.first(group) + i
		var actor := Paths.sample(id, seconds, _gait)
		var grade := Paths.gradient(id, actor.origin)
		actor.basis = Basis(Vector3(1., grade.x, 0.), Vector3.UP, Vector3(0., grade.y, 1.)) * actor.basis
		field.set_instance_transform(i, actor)
		field.set_instance_custom_data(i, Color(_gait[0], _gait[1], SEEDS[id], _gait[4]))
