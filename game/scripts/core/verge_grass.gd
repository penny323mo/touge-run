class_name VergeGrass
extends MultiMeshInstance3D
## Draw only the nearby blade clusters, in one batch. Each instance reuses
## its original baked root position, scale, rotation and colour.
const CELL := 32.0
const BLADES := 28
var _cells := {}
var _field: TreeField
var _cell := Vector2i(2147483647, 2147483647)


func setup(field: TreeField, theme: Dictionary) -> void:
	name = "Tufts"
	_field = field
	var data := field.transforms
	var max_per_cell := 0
	for i in field.instance_count():
		var offset := i * 12
		var key := cell_of(Vector3(data[offset + 9], 0, data[offset + 11]))
		if not _cells.has(key):
			_cells[key] = [] as Array[int]
		_cells[key].append(i)
		max_per_cell = maxi(max_per_cell, _cells[key].size())
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = blades()
	multimesh.instance_count = mini(field.instance_count(), max_per_cell * 9)
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/grass.gdshader")
	var tint: Color = theme["foliage_tone"]
	mat.set_shader_parameter("tone", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("night", theme["fill_light"])
	material_override = mat
	# Main runs while paused. Don't let its overhead warm-up camera select
	# an empty cell before all lighting passes have drawn this real patch.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	if field.instance_count() > 0:
		select_near(field.transform_at(0).origin)


static func cell_of(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL), floori(point.z / CELL))


func _process(_delta: float) -> void:
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		select_near(camera.global_position)


func select_near(point: Vector3) -> void:
	var current := cell_of(point)
	if current == _cell:
		return
	_cell = current
	var count := 0
	for x in range(-1, 2):
		for y in range(-1, 2):
			var key := current + Vector2i(x, y)
			if not _cells.has(key):
				continue
			for index: int in _cells[key]:
				multimesh.set_instance_transform(count, _field.transform_at(index))
				multimesh.set_instance_color(count, _field.colors[index])
				count += 1
	multimesh.visible_instance_count = count


static func blades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 627
	for i in BLADES:
		var angle := TAU * float(i) / BLADES
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var width := Vector3(-radial.z, 0.0, radial.x) * rng.randf_range(0.018, 0.046)
		var base := radial * rng.randf_range(0.04, 0.29) - Vector3.UP * 0.075
		var tip := base + radial * rng.randf_range(0.09, 0.23) + Vector3.UP * rng.randf_range(0.29, 0.62)
		var straw := rng.randf()
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(straw, 0.0))
		st.add_vertex(base - width)
		st.add_vertex(base + width)
		st.set_uv(Vector2(straw, 1.0))
		st.add_vertex(tip)
	return st.commit()
