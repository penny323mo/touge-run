class_name GarageStudio
extends Node3D
## An optional lighting bay inside the existing 3D preview. Switching rooms
## keeps the same car, camera and controls. The race never creates this node.

var _stage: Node3D
var _world: WorldEnvironment
var _day: Environment
var _bay: Environment
var _key: DirectionalLight3D
var _rim: DirectionalLight3D
var _strength: Vector2
var _road_shadows := false
var _road_key: Color
var _passes := {}
var _finishes := {}
var _floor: ShaderMaterial
var _axis := Vector2.ZERO
var _contact: ShaderMaterial
var _cast: Variant

enum Sample { PAINT, GLASS, FLOOR, COAT, BAY_PAINT, BAY_GLASS, TRIM, LAMP, SHADOW, DONE }
var _opening: Node3D
var _sample_view: FinishView
var _next := Sample.PAINT
var _earliest := 0
var _swatches := {}


func setup(road: Node3D, world: WorldEnvironment, key: DirectionalLight3D, rim: DirectionalLight3D, road_frame: Transform3D) -> void:
	name = "PhotoBay"
	visible = false
	transform = road_frame
	_stage = road
	_key = key
	_rim = rim
	_world = world
	_day = world.environment
	_strength = Vector2(key.light_energy, rim.light_energy)
	_road_shadows = key.shadow_enabled
	_road_key = key.light_color


## A warm version of the same parked-car shot while the web start buttons
## are up. Leave both the underlying road and the user-controlled bay intact.
func set_landing(on: bool) -> void:
	if not on:
		_world.environment = _day
		_key.light_color = _road_key
		_key.light_energy = _strength.x
		_rim.light_energy = _strength.y
		return
	var sunset := TrackTheme.get_theme("sunset")
	var evening := _day.duplicate() as Environment
	evening.sky = Sky.new()
	evening.sky.sky_material = TrackTheme.sky_material(sunset, TrackBuilder.ph(sunset.sky))
	evening.fog_light_color = sunset.fog_color
	evening.fog_density = sunset.fog_density * 1.65
	_key.light_color = sunset.sun_color
	_key.light_energy = sunset.sun_energy
	_rim.light_energy = 0.36
	_world.environment = evening


func _build() -> void:
	var walls := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(34, 9.6, 23.4)
	walls.mesh = box
	walls.position = Vector3(0, 4.8, -4.0)
	walls.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor = ShaderMaterial.new()
	_floor.shader = preload("res://game/assets/shaders/garage_room.gdshader")
	walls.material_override = _floor
	add_child(walls)
	_bay = Environment.new()
	_bay.background_mode = Environment.BG_COLOR
	_bay.background_color = Color("18202d")
	_bay.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_bay.ambient_light_color = Color("c0cbd7")
	_bay.ambient_light_energy = 0.75
	_bay.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_bay.tonemap_mode = Environment.TONE_MAPPER_ACES
	_bay.tonemap_white = 8.0
	_bay.tonemap_exposure = 1.04


func clear_car() -> void:
	if _floor != null:
		_floor.set_shader_parameter("parked", false)
	for material: Material in _passes:
		material.next_pass = _passes[material]
	_passes.clear()
	if _contact != null:
		_contact.set_shader_parameter("cast_strength", _cast)
		_contact = null


## Compatibility discards a generated shader when the last StandardMaterial
## with those flags disappears. Retain one set of finishes per construction
## family until the menu closes. Never keep a Mesh, Node or inactive preview.
func retain_finishes(id: String, holder: Node3D) -> void:
	var family := "gt" if id == "gt" else "fleet"
	if _finishes.has(family):
		return
	var saved: Array[Material] = []
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null or part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i)
			if mat != null and not saved.has(mat):
				saved.append(mat)
	_finishes[family] = saved
	if family == "fleet" and _next == Sample.DONE:
		_swatches.clear()


## A quick tap must give the driver the full, live 360 camera immediately.
## Finish a cold lighting rig one draw at a time while the car can turn.
## Direct links and a warm room need no handover.
func inspect(table: Node3D) -> void:
	if visible or not is_processing() or _next == Sample.DONE:
		set_active(true, table)
	else:
		_opening = table
		_earliest = Engine.get_process_frames() + 1


func set_active(value: bool, table: Node3D) -> void:
	_opening = null
	if value == visible:
		return
	if value and _bay == null:
		_build()
	visible = value
	_stage.visible = not value
	_world.environment = _bay if value else _day
	# The bay has an unlit floor with its own footprints. A directional
	# shadow pass here adds light to white paint in Compatibility.
	_key.shadow_enabled = _road_shadows and not value
	_key.light_energy = 1.37 if value else _strength.x
	_rim.light_energy = 0.97 if value else _strength.y
	clear_car()
	if value:
		for car in table.get_children():
			if car is Node3D and not car.is_queued_for_deletion():
				fit(car as Node3D)


func turn(table: Node3D) -> void:
	if not visible:
		return
	var right := basis.transposed() * table.basis.x
	var axis := Vector2(right.x, right.z).normalized()
	if not axis.is_equal_approx(_axis):
		_axis = axis
		_floor.set_shader_parameter("car_right", axis)


func fit(holder: Node3D) -> void:
	if not visible:
		return
	clear_car()
	_floor.set_shader_parameter("parked", true)
	var contact := holder.get_node_or_null("Visual/ContactShadow") as MeshInstance3D
	var hub := holder.get_node_or_null("Visual/Wheels/RL") as Node3D
	if hub != null:
		_floor.set_shader_parameter("tyre_at", Vector2(hub.position.x, hub.position.z).abs())
	if contact != null:
		# Match the actual road shadow card's dimensions and axle spacing.
		_floor.set_shader_parameter("half_body", (contact.mesh as QuadMesh).size / Vector2(2.88, 2.42))
		_contact = contact.material_override as ShaderMaterial
		_cast = _contact.get_shader_parameter("cast_strength")
		if _cast != null:
			_contact.set_shader_parameter("cast_strength", float(_cast) * 0.5)
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if part.mesh == null:
			continue
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as StandardMaterial3D
			if mat == null or _passes.has(mat):
				continue
			var coat := mat.next_pass as ShaderMaterial
			if coat == null or coat.shader != preload("res://game/assets/shaders/car_coat.gdshader"):
				continue
			var light := ShaderMaterial.new()
			light.shader = preload("res://game/assets/shaders/garage_coat.gdshader")
			light.set_shader_parameter("world_to_room", global_basis.transposed())
			light.set_shader_parameter("origin", global_position)
			light.set_shader_parameter("pigment", coat.get_shader_parameter("pigment"))
			var source := part.mesh.surface_get_material(i)
			var window: bool = (source != null and source.resource_name == "Windows") or coat.get_shader_parameter("gt_glass") == true
			light.set_shader_parameter("glass_panel", window)
			light.render_priority = coat.render_priority
			light.set_shader_parameter("cavity", mat.vertex_color_use_as_albedo)
			_passes[mat] = coat
			mat.next_pass = light


func _ready() -> void:
	set_process(false)


## WebGL links a new group of programs on first draw of each finish.
## Spread those first draws over quiet menu frames. Never hold a page,
## select a car or request a pack to prepare a finish.
func browse(active: bool, picking := false) -> void:
	if not active or _next == Sample.DONE:
		_stop_sampling()
		return
	postpone()
	# Allow the first selector frame through. Then draw the two daylight
	# variants separately before an immediately requested car can need both.
	if picking and _next <= Sample.GLASS:
		_earliest = Engine.get_process_frames() + 1
	set_process(true)


func postpone() -> void:
	if _opening != null:
		return
	_earliest = Engine.get_process_frames() + 9


func _stop_sampling() -> void:
	_opening = null
	set_process(false)
	if _next == Sample.DONE and _finishes.has("fleet"):
		_swatches.clear()
	if _sample_view != null:
		_sample_view.queue_free()
		_sample_view = null


func _sample(index: Sample) -> Material:
	# Visibility and downloaded models do not prove a finish has been drawn.
	# Cover both lighting conditions even when the GT enters the room early
	# or a fleet car finishes loading only after the room switch.
	if index <= Sample.GLASS:
		return _swatch("White" if index == Sample.PAINT else "Windows")
	if _bay == null:
		_build()
	match index:
		Sample.FLOOR:
			return _floor
		Sample.COAT:
			var sheen := ShaderMaterial.new()
			sheen.shader = preload("res://game/assets/shaders/garage_coat.gdshader")
			return sheen
		Sample.BAY_PAINT, Sample.BAY_GLASS:
			return _swatch("White" if index == Sample.BAY_PAINT else "Windows")
		Sample.TRIM:
			# The bundled GT already draws both opaque trim and emissive
			# lamps on the road. Only their indoor variants are cold.
			return _swatch("Tyre")
		Sample.LAMP:
			return _swatch("LampGlass")
		Sample.SHADOW:
			var contact := ShaderMaterial.new()
			contact.shader = preload("res://game/assets/shaders/blob_shadow.gdshader")
			return contact
	return null


func _swatch(kind: String) -> Material:
	if _swatches.has(kind):
		return _swatches[kind]
	var source := StandardMaterial3D.new()
	source.resource_name = kind
	var finish := CarVisualBuilder._prepared_material(self, source, Color.WHITE, "coupe")
	finish.next_pass = null  # The coat is a separate draw.
	_swatches[kind] = finish
	return finish


func _process(_delta: float) -> void:
	if _next == Sample.DONE:
		if is_instance_valid(_opening):
			set_active(true, _opening)
		_stop_sampling()
		return
	if Engine.get_process_frames() < _earliest:
		return
	var index := _next
	_next = (_next + 1) as Sample
	var material := _sample(index)
	if material == null:
		return
	if _sample_view == null:
		_sample_view = FinishView.new()
		_sample_view.msaa_3d = get_viewport().msaa_3d
		get_viewport().add_child(_sample_view)
	_sample_view.draw_once(material, _day if index <= Sample.GLASS else _bay)
	# The remaining finishes each need just one new indoor variant, unlike
	# the floor and coat. Keep this last group within a single camera draw.
	if _opening != null and index >= Sample.BAY_PAINT:
		while _next < Sample.DONE:
			_sample_view.add_finish(_sample(_next))
			_next = (_next + 1) as Sample
	_earliest = Engine.get_process_frames() + (1 if _opening != null or _next == Sample.GLASS else 4)


class FinishView extends SubViewport:
	var camera := Camera3D.new()
	var tile := MeshInstance3D.new()

	func _ready() -> void:
		size = Vector2i(4, 4)
		render_target_update_mode = UPDATE_DISABLED
		# Share the stage's directional lights to match their shader variants.
		# The two cameras cannot see each other's geometry.
		camera.position = Vector3(0, -10000, 0)
		camera.far = 2.0
		add_child(camera)
		tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.mesh = QuadMesh.new()
		tile.position.z = -1.0
		camera.add_child(tile)

	func add_finish(finish: Material) -> void:
		var extra := MeshInstance3D.new()
		extra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		extra.mesh = tile.mesh
		extra.material_override = finish
		extra.position.z = -1.0
		camera.add_child(extra)

	func draw_once(finish: Material, light: Environment) -> void:
		camera.environment = light
		tile.material_override = finish
		render_target_update_mode = UPDATE_ONCE
