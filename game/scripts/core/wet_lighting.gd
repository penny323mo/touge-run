class_name WetLighting
extends RefCounted
## Keep a short span of the actual lamp row in the two shaders. A circuit wraps the
## same lamps on every lap. Only crossing a lamp boundary requires another upload.
const LIMIT := 8
const LOOK_BEHIND := 16.0
var road: ShaderMaterial
var lamps := PackedVector3Array()
var distances := PackedFloat32Array()
var colour: Vector3
var loop_m := 0.0
var active := 0
var _first := -1
var _budget := LIMIT


func _init(material: ShaderMaterial, tint: Vector3, circuit_length: float) -> void:
	road = material
	colour = tint
	loop_m = circuit_length
	road.set_shader_parameter("lamp_colour", colour)


func add_lamp(s: float, head: Vector3) -> void:
	distances.append(s)
	lamps.append(head)


func set_detail(on: bool) -> void:
	_budget = LIMIT if on else 2
	_first = -1
	road.set_shader_parameter("rain_detail", on)


func update(s: float, player: ArcadeCar, rival: ArcadeCar) -> void:
	# Use the same roll, pitch and brake state as the painted body and rear lamps.
	var body := player.body_transform()
	var rear := body * Vector3(0.0, 0.68, player.spec.length * 0.49)
	var offset := body.basis.x * (player.spec.width * 0.34)
	road.set_shader_parameter("tail_left", rear - offset)
	road.set_shader_parameter("tail_right", rear + offset)
	road.set_shader_parameter("braking", player.brake_lights_on())
	if lamps.is_empty():
		return
	var start := s - (LOOK_BEHIND if _budget == LIMIT else 3.0)
	if loop_m > 0.0:
		start = fposmod(start, loop_m)
	var first := distances.bsearch(start)
	if first == _first:
		return
	_first = first
	var sources := PackedVector3Array()
	active = mini(_budget, lamps.size() if loop_m > 0.0 else lamps.size() - first)
	for i in active:
		var index := (first + i) % lamps.size()
		# The shader has faded out at 66 m. Don't spend all eight samples on
		# widely spaced lamps, especially on the mountain passes.
		if loop_m <= 0.0 and distances[index] - distances[first] > 96.0:
			active = i
			break
		sources.append(lamps[index])
	sources.resize(LIMIT)
	road.set_shader_parameter("lamp_positions", sources)
	road.set_shader_parameter("lamp_count", active)
	player.set_lamp_reflections(sources, active, colour)
	if rival != null:
		rival.set_lamp_reflections(sources, active, colour)
