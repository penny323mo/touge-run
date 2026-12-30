class_name TrafficBody
extends Node3D
## A visible street car only. Traffic owns the trajectory and all contacts.

var finish: ShaderMaterial
var shadow: ShaderMaterial
var spin_nodes: Array[Node3D] = []
var wheel_radius := 0.32
var rear_patch := Vector3.ZERO
var stop_light := 0.0
var _roll := 0.0
var _shade := 0.0
var _sky := 1.0
var _cast := false
var _lit := false


func prepare(spec: CarSpec, look: Dictionary) -> void:
	CarVisualBuilder.build_visual(self, spec, look)
	finish = get_meta("street_finish") if has_meta("street_finish") else null
	shadow = ($Visual/ContactShadow as MeshInstance3D).material_override
	wheel_radius = $Visual.get_meta("wheel_radius", spec.wheel_radius)
	rear_patch = $Visual/Wheels/RR.position
	for pivot in $Visual/Wheels.get_children():
		spin_nodes.append(pivot.get_node("Spin"))


func set_sun(direction: Vector3, cast: float, lit: bool, city_cover := false) -> void:
	_cast = cast > 0.0 or city_cover
	_lit = lit
	shadow.set_shader_parameter("to_sun", direction)
	shadow.set_shader_parameter("cast_strength", cast)
	_set_sky(_sky)
	if not _cast:
		_set_shade(0.0)


func depart(fade: float) -> void:
	# One local material for the shell and the four wheels. The contact
	# card uses the same fade and the opaque caster leaves at half coverage.
	if finish != null:
		finish.set_shader_parameter("runout_fade", fade)
		$Visual/Body/ShadowProxy.visible = fade < 0.5
	shadow.set_shader_parameter("runout_fade", fade)


func reset_lights() -> void:
	show()
	depart(0.0)
	_roll = 0.0
	for w in spin_nodes:
		w.rotation.x = 0.0
	stop_light = 0.0
	_set_shade(0.0)
	_set_sky(1.0)
	if finish != null:
		finish.set_shader_parameter("stop_light", 0.0)


func _set_shade(amount: float) -> void:
	_shade = amount
	shadow.set_shader_parameter("car_cover", amount)
	if finish != null:
		finish.set_shader_parameter("sun_cover", amount)


func _set_sky(amount: float) -> void:
	_sky = amount
	shadow.set_shader_parameter("open_sky", amount)
	if finish != null:
		finish.set_shader_parameter("open_sky", amount)
		finish.set_shader_parameter("lamps", 1.0 if _lit else 1.0 - amount)


func present(dt: float, speed: float, slowing: bool, near: bool, inside: bool, sun: RoadSun, s: float, lat: float) -> void:
	if near and speed > 0.0:
		_roll = fmod(_roll + minf(ArcadeCar.MAX_VISUAL_SPIN, speed / wheel_radius) * dt, TAU)
		for w in spin_nodes:
			w.rotation.x = -_roll
	# The tail light follows sustained deceleration. A slower release avoids flashing as
	# the curvature horizon moves from one sample to another.
	var stop := move_toward(stop_light, 1.0 if slowing else 0.0, (16.0 if slowing else 4.0) * dt)
	if stop != stop_light:
		stop_light = stop
		if finish != null:
			finish.set_shader_parameter("stop_light", stop)
	var openness := move_toward(_sky, 0.0 if inside else 1.0, dt * 6.0)
	if openness != _sky:
		_set_sky(openness)
	if _cast and sun != null:
		var cover := 0.0
		if near and not inside:
			cover = sun.sample(fposmod(s, sun.length), lat)
		var amount := snappedf(move_toward(_shade, cover, 7.5 * dt), 0.025)
		if amount != _shade:
			_set_shade(amount)
