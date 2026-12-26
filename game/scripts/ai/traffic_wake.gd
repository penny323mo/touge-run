class_name TrafficWake
extends MeshInstance3D
## A single pair of low sheets on the nearest street car. They expand
## from the rear contact patches. The asphalt receives the same car's lamps.
const FAR := 46.0
const BEHIND := -3.0

var road: ShaderMaterial
var mist := ShaderMaterial.new()
var strength := 0.0
var glow := 0.0
var _phase := 0.0


func prepare(material: ShaderMaterial, night: bool) -> void:
	road = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.shader = load("res://game/assets/shaders/tyre_water.gdshader")
	mist.set_shader_parameter("breakup", road.get_shader_parameter("dapple"))
	mist.set_shader_parameter("night", night)
	material_override = mist
	mesh = _pair()
	custom_aabb = AABB(Vector3(-2.8, -0.2, -0.5), Vector3(5.6, 1.4, 8.0))
	hide()


## The grid is immutable. Signs identify the two tyres in the vertex shader.
static func _pair() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for side in [-1.0, 1.0]:
		for row in 9:
			for col in 7:
				var i := vertices.size()
				vertices.append(Vector3(side, 0, row * 0.5))
				uv.append(Vector2(col / 6.0, row / 8.0))
				if row > 0 and col > 0:
					indices.append_array(PackedInt32Array([i - 8, i - 7, i, i - 8, i, i - 1]))
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return result


func clear() -> void:
	hide()
	strength = 0.0
	if glow != 0.0:
		glow = 0.0
		road.set_shader_parameter("traffic_left", Vector4.ZERO)


static func coverage(ahead: float, speed: float) -> float:
	var distance_fade := smoothstep(BEHIND, 0.0, ahead) * (1.0 - smoothstep(26.0, FAR, ahead))
	return distance_fade * smoothstep(4.0, 14.0, speed)


func follow(entry: Dictionary, ahead: float, delta: float) -> void:
	if entry.is_empty() or ahead <= BEHIND or ahead >= FAR:
		clear()
		return
	var vehicle := entry.node as TrafficBody
	var pose := vehicle.global_transform
	var rear := pose * Vector3(0, 0.72, float(entry.length) * 0.49)
	var spacing := pose.basis.x * (float(entry.width) * 0.35)
	var left := rear - spacing
	var fade := smoothstep(BEHIND, 1.0, ahead) * (1.0 - smoothstep(26.0, FAR, ahead))
	glow = fade * (0.82 + 1.62 * vehicle.stop_light)
	road.set_shader_parameter("traffic_left", Vector4(left.x, left.y, left.z, glow))
	road.set_shader_parameter("traffic_right", rear + spacing)
	var speed := float(entry.v)
	strength = coverage(ahead, speed)
	visible = strength > 0.001
	if not visible:
		return
	var wheel := vehicle.rear_patch
	global_transform = pose.translated_local(Vector3(0, 0.065, wheel.z))
	_phase = fposmod(_phase + delta * speed * 0.41, 16.0)
	mist.set_shader_parameter("axle", Vector4(absf(wheel.x), minf(speed * 0.32, 5.9), strength, _phase))
	mist.set_shader_parameter("stop_light", vehicle.stop_light)
