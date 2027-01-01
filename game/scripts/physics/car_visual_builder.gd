class_name CarVisualBuilder
extends RefCounted
## Assembles the GT, prepared road and race models, or a procedural fallback.
## Contact shadows and visual wheel pivots stay separate from physics shapes.

const MODEL_PATH := "res://game/assets/models/car_concept.glb"
const CARS_DIR := "res://game/assets/models/cars/"
const PAINT_COLOR := Color(0.55, 0.012, 0.02)

# --- procedural fallback body (used only if the licensed model is missing) ---
# Body stations front -> rear: [z, half_width, y_bottom, y_top, crown]
const BODY: Array = [
	[-2.12, 0.60, 0.40, 0.52, 0.010],
	[-2.03, 0.78, 0.27, 0.575, 0.020],
	[-1.75, 0.85, 0.20, 0.625, 0.030],
	[-1.20, 0.875, 0.19, 0.69, 0.035],
	[-0.60, 0.88, 0.19, 0.76, 0.030],
	[0.00, 0.885, 0.19, 0.80, 0.010],
	[0.90, 0.885, 0.19, 0.83, 0.010],
	[1.45, 0.875, 0.19, 0.86, 0.020],
	[1.85, 0.86, 0.22, 0.87, 0.020],
	[2.04, 0.80, 0.29, 0.85, 0.015],
	[2.12, 0.70, 0.41, 0.78, 0.010],
]
# Cabin stations: [z, half_width_base, y_base, half_width_top, y_top]
const CABIN: Array = [
	[-0.74, 0.79, 0.745, 0.77, 0.75],
	[-0.06, 0.83, 0.80, 0.63, 1.21],
	[0.76, 0.83, 0.83, 0.63, 1.215],
	[1.52, 0.80, 0.86, 0.71, 0.872],
]


static func build(car: CharacterBody3D, spec: CarSpec, look: Dictionary = {}) -> void:
	_collision(car, spec)
	build_visual(car, spec, look)


## Sky the cars' clear coat mirrors (set by the scene before it builds its cars; null = no coat pass).
static var env_sky: Texture2D = null
static var env_energy: float = 1.0
static var env_canopy: float = 0.0
static var env_twilight: float = 0.0
static var env_sun: Vector3 = Vector3.UP
static var env_frame := Vector4(0.0, 1.0, 0.0, 0.0)
static var env_surround: Color = Color(0.12, 0.16, 0.1)      ## what the roadside looks like in a reflection (trees, banks, buildings)
static var env_ground: Color = Color(0.05, 0.05, 0.055)
static var paint_gloss: float = 1.0      ## per car (look "gloss"): 1 = metallic lacquer, lower = plainer solid paint for flat low-poly panels


## Metallic share of the body paint: a light flake. The colour stays diffuse; the lacquer reflects.
## (2026-11-24: 0.25 made a sunlit panel one flat bright red with no form, "glowing" (Penny); 0.72
## before that turned it grey. 0.5 keeps both the colour and the reflections that shape the body.)
const PAINT_METALLIC := 0.5


## Clear-coat pass for paint and glass, or null without a sky.
static func coat(strength: float, f0: float, blur: float, pigment: Color = Color.BLACK) -> ShaderMaterial:
	if env_sky == null:
		return null
	var m := ShaderMaterial.new()
	m.shader = load("res://game/assets/shaders/car_coat.gdshader")
	m.set_shader_parameter("sky", env_sky)
	if env_canopy > 0.0:
		m.set_shader_parameter("crown", TrackBuilder.ph("imp_jacaranda_tree.png"))
	m.set_shader_parameter("canopy", env_canopy)
	m.set_shader_parameter("twilight", env_twilight)
	m.set_shader_parameter("to_sun", env_sun)
	m.set_shader_parameter("celestial", env_frame)
	m.set_shader_parameter("energy", env_energy)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("surround", env_surround)
	m.set_shader_parameter("ground_col", env_ground)
	m.set_shader_parameter("pigment", pigment)
	m.set_shader_parameter("f0", f0)
	m.set_shader_parameter("blur", blur)
	return m


## Paint as it goes on the car: light colours are held back, or they burn out to flat white in the sun
## and the body loses its shape.
static func paint_base(c: Color, darken: float) -> Color:
	var out := c.darkened(darken)
	var lum := out.get_luminance()
	return out * (0.6 / lum) if lum > 0.6 else out


## Scene colours the cars' reflections use, from the track theme.
static func set_environment(theme: Dictionary, sky: Texture2D) -> void:
	env_sky = sky
	env_energy = float(theme["sky_energy"])
	env_twilight = float(theme["twilight"])
	env_sun = TrackTheme.sun_direction(theme)
	env_frame = TrackTheme.sky_frame(theme)
	env_canopy = clampf(float(theme["bake"]["tree_count"]) / 1600.0, 0.0, 0.96)
	var fog: Color = theme["fog_color"]
	var green: Color = theme["green_tint"]
	var tone: Color = theme["foliage_tone"]
	var lit := clampf(float(theme["sun_energy"]) * 0.5 + float(theme["ambient_energy"]) * 0.3, 0.05, 1.0)
	if bool((theme["bake"] as Dictionary).get("buildings", false)):
		env_surround = Color(0.2, 0.17, 0.17) * lit
	else:
		env_surround = (Color(green.r * tone.r, green.g * tone.g, green.b * tone.b) * 0.3).lerp(fog, 0.25) * lit
	env_ground = (Color(0.33, 0.37, 0.45) if float(theme["frost"]) > 0.0 else Color(0.07, 0.07, 0.075)) * lit


## Visual only (no collision): used by the car itself and by the menu showroom.
## look = {"body": "concept" | "retro", "paint": Color}
static func build_visual(holder: Node3D, spec: CarSpec, look: Dictionary = {}) -> void:
	var visual := Node3D.new()
	visual.name = "Visual"
	holder.add_child(visual)
	var paint: Color = look.get("paint", PAINT_COLOR)
	paint_gloss = float(look.get("gloss", 1.0))
	var body_id: String = look.get("body", "concept")
	if body_id == "concept" and (ResourceLoader.exists(MODEL_PATH) or ResourceLoader.exists(CONCEPT_LEAN)):
		_build_model(holder, visual, spec, paint)
	elif ResourceLoader.exists(CARS_DIR + body_id + ".scn"):
		_build_prepared(holder, visual, spec, paint, CARS_DIR + body_id + ".scn", bool(look.get("livery", false)))
		if look.has("rim"):
			_paint_rims(visual, look["rim"])
		if look.has("two_tone"):
			_two_tone(visual, paint, look["two_tone"], float(look.get("two_tone_split", 0.5)))
		if String(look.get("door_text", "")) != "":
			_door_text(visual, spec, paint, String(look["door_text"]), look.get("door_text_place", {}))
	else:
		_build_procedural(holder, visual, spec, paint)
	_contact_shadow(visual, spec)
	# The wheels throw no sun shadow (2026-11-24): with the sun overhead the body's shadow covers
	# theirs, the contact shadow darkens the road under them, and each wheel's 4-6 surfaces were drawn
	# into both shadow splits (~40 draw calls a car).
	var wheels_node := visual.get_node_or_null("Wheels")
	if wheels_node != null:
		for n: Node in wheels_node.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Licensed model: "Car Concept" by Eric Chadwick, (c) 2024 Darmstadt Graphics Group GmbH, CC BY 4.0
## (Khronos glTF Sample Assets). Modified here: rescaled, logos/plate texture removed, interior hidden,
## materials re-authored for this renderer. See licenses/LICENSE_LEDGER.md.
const CONCEPT_BODY := "res://game/assets/models/car_concept_body.res"
const CONCEPT_LEAN := "res://game/assets/models/car_concept_lean.scn"
const CONCEPT_SHADOW := "res://game/assets/models/car_concept_shadow.res"     ## tools/merge_concept_body.gd
const CONCEPT_WHEELS: Array[String] = ["WheelFrontL", "WheelFrontR", "WheelRearL", "WheelRearR"]


static func _concept_hidden(nm: String) -> bool:
	return nm.begins_with("Interior") or nm == "Engine" or nm.begins_with("BodyWindshieldWipers") or nm.begins_with("BodyHoodInterior")


## A part of the CONCEPT GT that never moves against the body and is drawn: not in a wheel, not hidden.
static func concept_body_part(mi: MeshInstance3D, model: Node) -> bool:
	if _concept_hidden(String(mi.name)):
		return false
	var cur: Node = mi
	while cur != null and cur != model:
		if String(cur.name) in CONCEPT_WHEELS:
			return false
		cur = cur.get_parent()
	return true


static func _build_model(car: Node3D, visual: Node3D, spec: CarSpec, paint_color: Color) -> void:
	var body := Node3D.new()
	body.name = "Body"
	visual.add_child(body)
	# the shipped wheels-only model with the pre-merged body (tools/merge_concept_body.gd); the source
	# .glb in the editor and tests when those are missing
	var lean := ResourceLoader.exists(CONCEPT_LEAN) and ResourceLoader.exists(CONCEPT_BODY)
	var model := (load(CONCEPT_LEAN if lean else MODEL_PATH) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	body.add_child(model)

	# Orient (front -> -Z) and scale using the wheel nodes as reference.
	var fl := model.find_child("WheelFrontL", true, false) as Node3D
	var fr := model.find_child("WheelFrontR", true, false) as Node3D
	var rl := model.find_child("WheelRearL", true, false) as Node3D
	var rr := model.find_child("WheelRearR", true, false) as Node3D
	var to_body := body.global_transform.affine_inverse()
	var front := to_body * ((fl.global_position + fr.global_position) * 0.5)
	var rear := to_body * ((rl.global_position + rr.global_position) * 0.5)
	var dir := front - rear
	var k := spec.wheelbase / dir.length()
	var yaw := atan2(-dir.x, -dir.z)          # current forward heading
	model.transform = Transform3D(Basis(Vector3.UP, -yaw).scaled(Vector3(k, k, k)), Vector3.ZERO)
	front = to_body * ((fl.global_position + fr.global_position) * 0.5)
	rear = to_body * ((rl.global_position + rr.global_position) * 0.5)
	# centre between the axles, wheels resting on y = 0
	model.position -= Vector3((front.x + rear.x) * 0.5, front.y - spec.wheel_radius, (front.z + rear.z) * 0.5)

	# Hide what the chase camera never sees (≈65k triangles): cabin interior, engine, wipers.
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		if _concept_hidden(String(n.name)):
			(n as MeshInstance3D).visible = false
	# The body as one pre-merged mesh (tools/merge_concept_body.gd): one draw call per material instead
	# of one per part. Added here so the materials below restyle it too; the parts it replaces go once
	# the wheels (children of some of them) have moved to their own pivots.
	var merged: MeshInstance3D = null
	if ResourceLoader.exists(CONCEPT_BODY):
		merged = MeshInstance3D.new()
		merged.name = "BodyMerged"
		merged.mesh = load(CONCEPT_BODY)
		model.add_child(merged)
	# Auto-LOD is tuned for scenery; on a small phone viewport it collapses rims and body creases
	# visibly (shape "pops"). The car is the hero object: keep it at higher detail.
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).lod_bias = 64.0 if String(n.get_parent().name).begins_with("Wheel") else 3.0   # wheels: never simplify (a decimated tyre is a visibly rotating polygon)
	_restyle_materials(car, model, paint_color)
	if merged != null and car.has_meta("tail_material"):
		preload("res://game/scripts/physics/concept_trim.gd").fit(body, car.get_meta("tail_material"))

	# The source model is posed with its FRONT wheels steered 30° (showroom pose). Straighten every
	# wheel so its real axle is the car's lateral axis; otherwise it sits crooked and wobbles when spun.
	for w: Node3D in [fl, fr, rl, rr]:
		_straighten_wheel(w, body)

	# Wheels: pivot (steer) -> Spin (roll) -> model wheel; brake calipers stay on the pivot.
	var wheels := Node3D.new()
	wheels.name = "Wheels"
	visual.add_child(wheels)
	for def: Array in [["FL", fl], ["FR", fr], ["RL", rl], ["RR", rr]]:
		var src: Node3D = def[1]
		var pivot := Node3D.new()
		pivot.name = def[0]
		wheels.add_child(pivot)
		pivot.global_position = src.global_position
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		for part: Node in src.get_children():
			if String(part.name).contains("BrakePad"):
				part.reparent(pivot, true)
		src.reparent(spin, true)
		_blur_disc(pivot, spec.wheel_radius * 0.72, 0.16)   # must sit INSIDE the tyre (0.25 m wide) or it shows as a grey drum when steering
	if merged != null:
		for n: Node in model.find_children("*", "MeshInstance3D", true, false):
			if n != merged and concept_body_part(n as MeshInstance3D, model):
				(n as MeshInstance3D).visible = false     # (kept in the tree: nothing below them is drawn now)
	# Shadows (2026-11-24: the car was ~60% of a frame's triangles, most of it in the two shadow
	# splits): the body throws its shadow from a coarse copy, set a few cm inside the paint so it never
	# shades the body itself (the wheels throw none: build_visual).
	if merged != null and ResourceLoader.exists(CONCEPT_SHADOW):
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var proxy := MeshInstance3D.new()
		proxy.name = "ShadowProxy"
		proxy.mesh = load(CONCEPT_SHADOW)
		var pc := proxy.mesh.get_aabb().get_center()
		var shrink := Vector3(0.95, 0.9, 0.98)
		proxy.transform = merged.transform * Transform3D(Basis.from_scale(shrink), pc - shrink * pc)
		proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		model.add_child(proxy)


## Fleet built by tools/vehicles, plus existing traffic. All are split into
## Body + FL/FR/RL/RR hub-centred wheels. Materials are re-authored here from the source names.
static func _build_prepared(car: Node3D, visual: Node3D, spec: CarSpec, paint_color: Color, path: String, with_livery: bool) -> void:
	var src := (load(path) as PackedScene).instantiate() as Node3D
	var body := Node3D.new()
	body.name = "Body"
	visual.add_child(body)
	var wheels := Node3D.new()
	wheels.name = "Wheels"
	visual.add_child(wheels)
	var mats: Dictionary = {}
	var model := path.get_file().get_basename()
	if src.has_meta("coachwork"):
		visual.set_meta("wheel_radius", src.get_meta("wheel_radius"))
	for child: Node in src.get_children():
		var mi := child as MeshInstance3D
		src.remove_child(mi)
		mi.owner = null
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if not mats.has(m):
				mats[m] = _street_finish(car, paint_color) if src.has_meta("street") else _prepared_material(car, m, paint_color, model)
			mi.set_surface_override_material(s, mats[m])
		if mi.name == "Body":
			mi.name = "Shell"
			body.add_child(mi)
			# Smooth, dense bodies catch their own sun shadow as a diamond pattern (shadow acne). The
			# shell casts no shadow itself; a copy shrunk several centimetres inside it does, so the shadow
			# it throws onto the paint always lies below the surface. The road still gets the car's shadow.
			var proxy := MeshInstance3D.new()
			proxy.name = "ShadowProxy"
			# a coarse copy where one is baked (tools/bake_car_shadows.gd, 2026-11-24: the full body here
			# was drawn into both shadow splits, most of a frame's triangles)
			var coarse := path.get_basename() + "_shadow.res"
			proxy.mesh = load(coarse) if ResourceLoader.exists(coarse) else mi.mesh
			var c := mi.mesh.get_aabb().get_center()
			var k := Vector3(0.93, 0.86, 0.97)        # roof / deck end up ~6 cm inside: more than a shadow-map texel on phones too
			proxy.transform = mi.transform * Transform3D(Basis.from_scale(k), c - k * c)
			proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			body.add_child(proxy)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var pivot := Node3D.new()
		pivot.name = mi.name
		pivot.position = mi.position
		wheels.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		mi.position = Vector3.ZERO
		spin.add_child(mi)
		if not src.has_meta("street"):
			_blur_disc(pivot, float(src.get_meta("wheel_radius", spec.wheel_radius)) * 0.7, 0.12)
	if src.has_meta("popups"):
		# Both headlights hinge as one rigid part. Use the same paint
		# overrides, lamp material and suspension parent as this car's shell.
		var lamps := MeshInstance3D.new()
		lamps.name = "Popups"
		lamps.mesh = src.get_meta("popups")
		lamps.position = src.get_meta("hinge")
		lamps.set_meta("lower_by", src.get_meta("lower_by"))
		for i in lamps.mesh.get_surface_count():
			lamps.set_surface_override_material(i, mats[lamps.mesh.surface_get_material(i)])
		lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(lamps)
	if with_livery and src.has_meta("race_film"):
		# This optional overlay travels with the sprung body. It reuses
		# the exact trim material already on the shell, with no shadow pass.
		var film := MeshInstance3D.new()
		film.name = "RaceFilm"
		film.mesh = src.get_meta("race_film")
		film.set_surface_override_material(0, mats[film.mesh.surface_get_material(0)])
		film.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(film)
	if not src.get_meta("plain", false):
		_dress_prepared(body, body.get_node("Shell") as MeshInstance3D, path.get_file().get_basename(), paint_color)
	# The holder outlives its mesh instances: keep the shared override materials referenced until
	# then, otherwise freeing the scene updates instances that still point at freed materials.
	car.set_meta("body_materials", mats.values())
	src.free()


## Panda-style two-tone: the body's paint surfaces switch to a shader that paints everything below
## `split` (fraction of the shell's height) in the second colour.
static func _two_tone(visual: Node3D, top: Color, bottom: Color, split: float) -> void:
	var shell := visual.get_node("Body/Shell") as MeshInstance3D
	var ab := shell.get_aabb()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/assets/shaders/two_tone.gdshader")
	top = paint_base(top, 0.1) * 0.8                # same cap as the other paints: a pure white shell burns out and loses its shape
	sm.set_shader_parameter("top", Vector3(top.r, top.g, top.b))
	sm.set_shader_parameter("bottom", Vector3(bottom.r, bottom.g, bottom.b))
	sm.set_shader_parameter("split", ab.position.y + ab.size.y * split)
	var liftback := false                          # the shut lines are laid out for the Blender liftback only
	for s in shell.mesh.get_surface_count():
		liftback = liftback or (shell.mesh.surface_get_material(s) as StandardMaterial3D).resource_name == "LampGlass"
	sm.set_shader_parameter("lines", 1.0 if liftback else 0.0)
	for s in shell.mesh.get_surface_count():
		var nm := (shell.mesh.surface_get_material(s) as StandardMaterial3D).resource_name
		if nm in ["White", "Orange", "LightBlue"]:
			shell.set_surface_override_material(s, sm)
	sm.next_pass = coat(1.3, 0.07, 0.6)
	shell.set_meta("two_tone_material", sm)       # keep it referenced as long as the shell (see body_materials)


## Wheel rims in a chosen finish (the stock light grey reads as a toy wheel).
static func _paint_rims(visual: Node3D, colour: Color) -> void:
	var rm := StandardMaterial3D.new()
	rm.albedo_color = colour
	rm.metallic = 0.75
	rm.roughness = 0.35
	for n: Node in visual.get_node("Wheels").find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name == "Blur" or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			if src != null and src.resource_name == "Grey":
				mi.set_surface_override_material(s, rm)
	visual.set_meta("rim_material", rm)


## Lettering on both doors (the delivery-car look). Sits a hair outside the widest point of the body.
## `place` (optional): {"x": door surface from the centreline, "y", "z": centre of the lettering,
## "tilt": degrees the door leans in, "char": character height in metres}.
static func _door_text(visual: Node3D, spec: CarSpec, paint: Color, text: String, place: Dictionary = {}) -> void:
	var body := visual.get_node("Body") as Node3D
	var char_h := float(place.get("char", 0.08))
	for sx: float in [-1.0, 1.0]:
		var l := Label3D.new()
		l.name = "DoorText"
		l.text = text
		l.font = load("res://game/assets/fonts/ui_tc.ttf")
		l.font_size = 128                      # drawn large and scaled down: stays sharp on the showroom close-up
		l.pixel_size = char_h / 128.0
		l.modulate = Color(0.04, 0.04, 0.045) if paint.srgb_to_linear().get_luminance() > 0.18 else Color(0.94, 0.94, 0.89)
		l.outline_size = 0
		l.shaded = false
		l.double_sided = false
		l.position = Vector3(sx * (float(place.get("x", spec.width * 0.5)) + 0.005), float(place.get("y", 0.66)), float(place.get("z", -0.2)))
		l.rotation = Vector3(-deg_to_rad(float(place.get("tilt", 0.0))), sx * PI * 0.5, 0.0)
		body.add_child(l)


## Add-on parts for the low-poly bodies so each has its own rear silhouette: diffuser + exhaust
## tips on all, a raised wing on the coupe, a ducktail lip on the muscle car, a boot lip on the sedan.
## Sizes come from the shell itself (rear deck height is measured from its vertices).
static func _dress_prepared(body: Node3D, shell: MeshInstance3D, body_id: String, paint: Color) -> void:
	var ab := shell.get_aabb()
	var x0 := shell.position.x + ab.position.x + ab.size.x * 0.5
	var rear_z := shell.position.z + ab.position.z + ab.size.z
	var floor_y := shell.position.y + ab.position.y
	var w := ab.size.x
	# rear deck: highest vertex in the last 9% of the body, away from the edges
	var deck := floor_y
	var rear_low := deck + 10.0     # underside of the rear bumper
	for sfc in shell.mesh.get_surface_count():
		var verts: PackedVector3Array = shell.mesh.surface_get_arrays(sfc)[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			if v.z > ab.position.z + ab.size.z * 0.91 and absf(v.x - (ab.position.x + ab.size.x * 0.5)) < w * 0.3:
				deck = maxf(deck, shell.position.y + v.y)
				rear_low = minf(rear_low, shell.position.y + v.y)
	var dark := _mat(Color(0.03, 0.03, 0.035), 0.75, 0.1)
	var chrome := _mat(Color(0.62, 0.63, 0.66), 0.22, 0.9)
	var parts: Array[MeshInstance3D] = []
	parts.append(_box(Vector3(w * 0.56, 0.1, 0.12), Vector3(x0, rear_low + 0.03, rear_z - 0.09), dark))          # diffuser
	for sx: float in [-1.0, 1.0]:
		var tip := _cyl(0.045, 0.16, 12, chrome)
		tip.rotation = Vector3(PI * 0.5, 0, 0)
		tip.position = Vector3(x0 + sx * w * 0.19, rear_low + 0.04, rear_z - 0.05)
		parts.append(tip)
	var body_mat := _mat(paint.darkened(0.25), 0.45, 0.2)
	match body_id:
		"coupe":
			for sx: float in [-1.0, 1.0]:
				parts.append(_box(Vector3(0.04, 0.2, 0.14), Vector3(x0 + sx * w * 0.22, deck + 0.08, rear_z - 0.22), dark))
			parts.append(_box(Vector3(w * 0.7, 0.03, 0.26), Vector3(x0, deck + 0.19, rear_z - 0.2), dark))
			for sx: float in [-1.0, 1.0]:
				parts.append(_box(Vector3(0.03, 0.12, 0.3), Vector3(x0 + sx * w * 0.35, deck + 0.16, rear_z - 0.2), dark))
		"traffic_b":
			var lip := _box(Vector3(w * 0.5, 0.03, 0.12), Vector3(x0, deck - 0.01, rear_z - 0.12), dark)
			lip.rotation.x = deg_to_rad(10.0)
			parts.append(lip)
		"traffic_a":
			parts.append(_box(Vector3(w * 0.52, 0.03, 0.12), Vector3(x0, deck + 0.005, rear_z - 0.14), body_mat))
	for p: MeshInstance3D in parts:
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # a thin wing's shadow aliases into a ripple across the deck
		body.add_child(p)


static func _street_finish(car: Node3D, colour: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://game/assets/shaders/street_vehicle.gdshader")
	mat.set_shader_parameter("paint", colour)
	mat.set_shader_parameter("sky", env_sky)
	mat.set_shader_parameter("energy", env_energy)
	mat.set_shader_parameter("to_sun", env_sun)
	mat.set_shader_parameter("celestial", env_frame)
	mat.set_shader_parameter("twilight", env_twilight)
	mat.set_shader_parameter("surround", env_surround)
	mat.set_shader_parameter("ground", env_ground)
	car.set_meta("street_finish", mat)
	return mat


static func _prepared_material(car: Node3D, src: StandardMaterial3D, paint_color: Color, model: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	const Trim = preload("res://game/scripts/physics/concept_trim.gd")
	var fleet := Trim.FLEET.has(model)
	var nm := src.resource_name
	match nm:
		"White", "Orange", "LightBlue":
			m.albedo_color = paint_base(paint_color, 0.22)
			# coloured base under clear lacquer (see the CONCEPT GT's paint: a high metallic turned lit
			# panels grey, Penny 2026-11-24)
			m.metallic = lerpf(0.05, PAINT_METALLIC, paint_gloss)
			m.roughness = lerpf(0.5, 0.37, paint_gloss)
			m.metallic_specular = 0.5
			m.clearcoat_enabled = true
			m.clearcoat = 0.35 * paint_gloss
			m.clearcoat_roughness = 0.26
			if fleet:
				# Local sky visibility is baked once on the shaped body. Keep
				# the sun, foliage, lamp and track reflections live at runtime.
				m.vertex_color_use_as_albedo = true
				m.vertex_color_is_srgb = true
				m.roughness = 0.34
				m.metallic = 0.18 if model == "tofu" else 0.47
				m.metallic_specular = 0.42
				m.clearcoat = 0.38
				m.clearcoat_roughness = 0.19
			m.next_pass = coat(1.3 * paint_gloss, 0.082 if fleet else 0.06, lerpf(2.5, 0.6, paint_gloss), m.albedo_color)
			if fleet and m.next_pass != null:
				(m.next_pass as ShaderMaterial).set_shader_parameter("body_finish", true)
		"DarkOrange":                       # lower body / second tone
			m.albedo_color = paint_color.darkened(0.45)
			m.metallic = 0.15
			m.roughness = 0.5
		"Atlas":                            # textured body: keeps its own livery
			m.albedo_texture = src.albedo_texture
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			m.albedo_color = Color(0.82, 0.82, 0.82)
			m.metallic = 0.15
			m.roughness = 0.45
			m.clearcoat_enabled = true
			m.clearcoat = 0.25
			m.clearcoat_roughness = 0.3
		"Windows":
			# Glass reads as glass when it mirrors the sky; on flat low-poly glass (low paint gloss) a
			# sharp full-strength mirror turned the rear window into one bright slab (review 2026-11-18):
			# there it is weaker and softer, and the dark cabin shows through.
			m.albedo_color = Color(0.025, 0.028, 0.032)
			m.metallic = lerpf(0.0, 0.3, paint_gloss)
			m.roughness = lerpf(0.4, 0.08, paint_gloss)
			m.metallic_specular = lerpf(0.35, 0.6, paint_gloss)
			if fleet:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.albedo_color = Color(0.041, 0.061, 0.087, 0.85 if car is ArcadeCar else 0.745)
				m.next_pass = coat(1.24, 0.136, 0.18)
				if m.next_pass != null:
					# Separate transparent draws can otherwise sort in the wrong
					# order, attenuating reflections through the tinted base.
					m.next_pass.render_priority = m.render_priority + 1
					(m.next_pass as ShaderMaterial).set_shader_parameter("laminated", true)
			else:
				m.next_pass = coat(lerpf(0.12, 1.0, paint_gloss * paint_gloss), 0.03, lerpf(3.0, 0.0, paint_gloss))
		"Rim":                              # keeps the model's own rim colour (dark or bright alloy)
			m.albedo_color = src.albedo_color.lerp(Color(0.5, 0.5, 0.52), 0.15)
			m.metallic = 0.8
			m.roughness = 0.32
		"Caliper":
			m.albedo_color = Color(0.62, 0.05, 0.04)
			m.roughness = 0.45
		"Photo":                            # body with its own painted texture (colour comes from the texture)
			m.albedo_texture = src.albedo_texture
			m.albedo_color = paint_color * 0.86      # the texture is a light grey body with dark details: the paint tints it
			m.metallic = 0.2
			m.roughness = 0.45
			m.next_pass = coat(0.35, 0.03, 1.0)
		"BodyTrim", "Tyre", "Machined":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = true
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.metallic = 0.0 if nm == "Tyre" else (0.71 if nm == "Machined" else 0.25)
			m.roughness = 0.73 if nm == "Tyre" else (0.29 if nm == "Machined" else 0.39)
			if nm == "BodyTrim":
				m.albedo_texture = Trim.plate(Trim.FLEET[model])
		"Grey":
			m.albedo_color = Color(0.42, 0.43, 0.45)
			m.metallic = 0.7
			m.roughness = 0.38
		"Black":
			m.albedo_color = Color(0.035, 0.035, 0.038)
			m.roughness = 0.88
		"LampGlass":                        # lens over a reflector: glassy, only faintly lit by day
			m.albedo_color = Color(0.72, 0.74, 0.76)
			m.metallic = 0.65
			m.roughness = 0.12
			m.emission_enabled = true
			m.emission = Color(1.0, 0.95, 0.82)
			m.emission_energy_multiplier = 1.28 if fleet else 0.12
			if fleet and model != "tofu":
				m.emission = Color(0.81, 0.93, 1.0)
		"TailRed":
			m.albedo_color = Color(0.3, 0.015, 0.015)
			m.roughness = 0.22
			m.metallic_specular = 0.6
			m.emission_enabled = true
			m.emission = Color(1.0, 0.05, 0.03)
			m.emission_energy_multiplier = 0.72 if fleet else 0.25
			car.set_meta("tail_material", m)
			car.set_meta("tail_rest", m.emission_energy_multiplier)
		"Amber":
			m.albedo_color = Color(0.7, 0.33, 0.04)
			m.roughness = 0.25
			m.metallic_specular = 0.6
		"Headlights":                       # a lens, not a white block: glassy, faintly lit by day
			m.albedo_color = Color(0.6, 0.62, 0.64)
			m.metallic = 0.7
			m.roughness = 0.12
			m.emission_enabled = true
			m.emission = Color(1.0, 0.96, 0.86)
			m.emission_energy_multiplier = 0.22
			m.next_pass = coat(0.8, 0.08, 0.0)
		"TailLights", "BrakeLight":
			m.albedo_color = Color(0.5, 0.02, 0.02)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.05, 0.03)
			m.emission_energy_multiplier = 0.9
			car.set_meta("tail_material", m)
		_:
			m.albedo_color = src.albedo_color
			m.roughness = 0.6
	return m


## Rotates a wheel assembly about the vertical through its hub so its axle (thin axis of the rim
## mesh) lines up with the car's lateral axis. Returns the correction applied, in degrees.
static func _straighten_wheel(wheel: Node3D, body: Node3D) -> float:
	var rim: MeshInstance3D = null
	for c: Node in wheel.get_children():
		if c is MeshInstance3D and String(c.name).contains("Rim"):
			rim = c
	if rim == null:
		return 0.0
	var ab := rim.get_aabb()
	var axis := Vector3.RIGHT
	if ab.size.y < ab.size.x and ab.size.y < ab.size.z:
		axis = Vector3.UP
	elif ab.size.z < ab.size.x and ab.size.z < ab.size.y:
		axis = Vector3.BACK
	var axle := body.global_transform.basis.inverse() * (rim.global_transform.basis * axis)
	axle.y = 0.0
	if axle.length() < 0.001:
		return 0.0
	axle = axle.normalized()
	if axle.x < 0.0:
		axle = -axle                      # an axle has no direction: compare against +X either way
	var yaw := atan2(axle.z, axle.x)      # angle from body +X towards +Z; rotating about +Y by +yaw undoes it
	if absf(yaw) < 0.001:
		return 0.0
	var up := body.global_transform.basis.y.normalized()
	var t := wheel.global_transform
	wheel.global_transform = Transform3D(Basis(up, yaw) * t.basis, t.origin)
	return rad_to_deg(yaw)


## The GT uses a separate sky and building pass for the glass. The Macau
## street survey also covers glancing light from roofs. Keep only a small
## direct sun highlight there so it cannot wash out the reflected street.
static func set_gt_glass_response(glass: BaseMaterial3D, surveyed: bool) -> void:
	glass.metallic = 0.0 if surveyed else 0.06
	glass.metallic_specular = 0.02 if surveyed else 0.16


static func _restyle_materials(car: Node3D, model: Node3D, paint_color: Color) -> void:
	var seen: Dictionary = {}
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue                          # (the lean model: a part that only carries a wheel)
		for sidx in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(sidx) as BaseMaterial3D
			if source == null:
				continue
			# The merged mesh is cached. Paint, reflections and brake lights belong to this car.
			if seen.has(source):
				mi.set_surface_override_material(sidx, seen[source])
				continue
			var m := source.duplicate() as BaseMaterial3D
			mi.set_surface_override_material(sidx, m)
			seen[source] = m
			var nm := source.resource_name
			if nm.begins_with("Paint 1"):
				m.normal_enabled = false     # source flake normal map tiles wrongly here -> blotchy paint
				m.ao_enabled = false
				# Solid paint with a modest clearcoat. The earlier near-mirror setting (metallic 0.62,
				# full clearcoat) made the car look oily and detached from the matte, hazy scenery.
				# Penny 2026-11-24: "light on the car turns it grey". At metallic 0.72 only ~30% of the
				# colour was diffuse; the rest mirrored the grey haze, fog and tree shade, so a lit panel
				# went grey. Real car paint is a coloured base under a clear lacquer: mostly diffuse
				# colour with a light metallic flake, and the lacquer (clearcoat + the coat pass) does
				# the reflecting, uncoloured, on top.
				m.albedo_color = paint_base(paint_color, 0.27)
				m.metallic = PAINT_METALLIC
				# A broad metallic base beneath a tighter, neutral lacquer reflection.
				m.roughness = 0.39
				m.metallic_specular = 0.43
				m.clearcoat_enabled = true
				m.clearcoat = 0.39
				m.clearcoat_roughness = 0.19
				m.next_pass = coat(1.38, 0.064, 0.65, m.albedo_color)
				if m.next_pass != null:
					(m.next_pass as ShaderMaterial).set_shader_parameter("gt_paint", true)
			elif nm.begins_with("Paint 2"):
				m.albedo_color = Color(0.06, 0.062, 0.068)
				m.metallic = 0.15
				m.roughness = 0.55
				m.next_pass = coat(0.45, 0.04, 3.0)
			elif nm == "Glass":
				# KHR_materials_transmission is not available here: dark reflective glass instead.
				m.albedo_color = Color(0.018, 0.027, 0.04)
				set_gt_glass_response(m, false)
				m.roughness = 0.19
				m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				m.next_pass = coat(1.36, 0.16, 0.0)
				if m.next_pass != null:
					(m.next_pass as ShaderMaterial).set_shader_parameter("gt_glass", true)
					car.set_meta("back_glass", m.next_pass)
					car.set_meta("gt_glass_base", m)
			elif nm == "Brakelight":
				# The same lamp drives the full-size return lenses. Keep the
				# white key light from masking their red emission at grazing angles.
				m.metallic = 0.0
				m.metallic_specular = 0.10
				m.roughness = 0.58
				m.albedo_color = Color(0.5, 0.02, 0.02)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.025, 0.012)
				m.emission_energy_multiplier = 0.88 if env_energy < 0.5 or env_twilight > 0.0 else 0.45
				car.set_meta("tail_rest", m.emission_energy_multiplier)
				car.set_meta("tail_material", m)
			elif nm == "Headlight":
				m.albedo_color = Color(0.9, 0.9, 0.85)
				m.emission_enabled = true
				m.emission = Color(1.0, 0.96, 0.86)
				m.emission_energy_multiplier = 0.7
			elif nm == "Signallight":
				m.albedo_color = Color(0.75, 0.35, 0.03)
			elif nm == "License":
				# Keep the original logo out of the game. The plate uses the
				# existing UVs, one small atlas and no new surface.
				m.albedo_texture = preload("res://game/scripts/physics/concept_trim.gd").plate()
				m.albedo_color = Color(0.75, 0.79, 0.8)
				m.metallic = 0.04
				m.roughness = 0.42
				m.emission_enabled = true
				m.emission_texture = m.albedo_texture
				m.emission = Color(0.085, 0.10, 0.13)
			elif nm == "Tireside":
				m.albedo_texture = null          # sidewall lettering texture removed (logo-free)
				m.albedo_color = Color(0.083, 0.087, 0.095)
				m.metallic = 0.0
				m.roughness = 0.74
			elif nm == "Tiretread":
				m.albedo_color = Color(0.03, 0.03, 0.033)
				m.roughness = 0.9
			elif nm == "Rim1":
				# The source's near-black spoke and white hub lose the bevels at phone scale.
				m.albedo_color = Color(0.315, 0.34, 0.385)
				m.roughness = 0.32
				m.metallic = 0.68
			elif nm == "Rim2":
				m.albedo_color = Color(0.64, 0.67, 0.71)
				m.roughness = 0.37
				m.metallic = 0.78
			elif nm == "Disc":
				m.albedo_color = Color(0.34, 0.335, 0.32)
				m.roughness = 0.57
				m.metallic = 0.72
			elif nm == "Mirror" or nm == "Hardware":
				m.roughness = maxf(m.roughness, 0.35)


static func _build_procedural(car: Node3D, visual: Node3D, spec: CarSpec, paint_color: Color) -> void:
	var paint := _mat(paint_color, 0.24, 0.55)
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.9
	paint.clearcoat_roughness = 0.08
	var trim := _mat(Color(0.045, 0.047, 0.052), 0.55, 0.0)
	var glass := _mat(Color(0.02, 0.03, 0.045), 0.04, 0.75)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rubber := _mat(Color(0.03, 0.03, 0.034), 0.92, 0.0)
	var rim := _mat(Color(0.78, 0.79, 0.82), 0.25, 0.85)
	var chrome := _mat(Color(0.8, 0.8, 0.82), 0.15, 0.95)
	var lamp := _emissive(Color(1.0, 0.96, 0.85), 0.6)
	var tail := _emissive(Color(0.75, 0.03, 0.03), 0.6)
	var plate := _mat(Color(0.92, 0.92, 0.88), 0.6, 0.0)
	car.set_meta("tail_material", tail)

	var body := Node3D.new()
	body.name = "Body"
	visual.add_child(body)
	body.add_child(_mesh("Shell", _loft_smooth(BODY, true), paint))
	body.add_child(_mesh("Cabin", _loft_smooth(CABIN, false), paint))
	body.add_child(_mesh("Glass", _glass(), glass))
	# lower trim
	body.add_child(_box(Vector3(1.5, 0.11, 0.08), Vector3(0, 0.3, -2.07), trim))             # front splitter
	body.add_child(_box(Vector3(1.0, 0.07, 0.05), Vector3(0, 0.45, -2.115), trim))           # grille slot
	body.add_child(_box(Vector3(1.775, 0.1, 2.35), Vector3(0, 0.235, 0.0), trim))            # sills
	body.add_child(_box(Vector3(1.5, 0.17, 0.08), Vector3(0, 0.37, 2.075), trim))            # rear diffuser
	# rear: lamp clusters, garnish, plate, exhausts, ducktail
	body.add_child(_box(Vector3(1.36, 0.13, 0.04), Vector3(0, 0.705, 2.105), trim))          # garnish strip
	for sx: float in [-1.0, 1.0]:
		body.add_child(_box(Vector3(0.4, 0.105, 0.05), Vector3(sx * 0.46, 0.705, 2.112), tail))
		body.add_child(_box(Vector3(0.32, 0.075, 0.05), Vector3(sx * 0.5, 0.5, -2.1), lamp))  # headlamps
		body.add_child(_box(Vector3(0.11, 0.07, 0.17), Vector3(sx * 0.94, 0.87, -0.42), paint))   # mirrors
		body.add_child(_box(Vector3(0.03, 0.1, 0.34), Vector3(sx * 0.8, 0.93, 1.93), paint))  # wing end plates
	body.add_child(_box(Vector3(0.36, 0.17, 0.02), Vector3(0, 0.52, 2.118), plate))
	body.add_child(_box(Vector3(1.64, 0.035, 0.3), Vector3(0, 0.975, 1.93), paint))          # ducktail wing
	for ex: float in [0.38, 0.52]:
		var pipe := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.045
		pm.bottom_radius = 0.045
		pm.height = 0.16
		pm.radial_segments = 8
		pipe.mesh = pm
		pipe.material_override = chrome
		pipe.rotation.x = PI * 0.5
		pipe.position = Vector3(ex, 0.3, 2.1)
		body.add_child(pipe)

	var wheels := Node3D.new()
	wheels.name = "Wheels"
	visual.add_child(wheels)
	var hx := spec.width * 0.5 - 0.1
	var hz := spec.wheelbase * 0.5
	var r := spec.wheel_radius
	for def: Array in [["FL", -1.0, -hz], ["FR", 1.0, -hz], ["RL", -1.0, hz], ["RR", 1.0, hz]]:
		var sx: float = def[1]
		var arch := _cyl(r + 0.09, 0.05, 20, trim)   # dark wheel-arch disc, body-fixed
		arch.position = Vector3(sx * (spec.width * 0.5 + 0.004), r + 0.02, def[2])
		body.add_child(arch)
		var pivot := Node3D.new()
		pivot.name = def[0]
		pivot.position = Vector3(sx * hx, r, def[2])
		wheels.add_child(pivot)
		var spin := Node3D.new()
		spin.name = "Spin"
		pivot.add_child(spin)
		spin.add_child(_cyl(r, 0.23, 20, rubber))
		var face := _cyl(r * 0.7, 0.236, 14, trim)
		spin.add_child(face)
		var hub := _cyl(r * 0.2, 0.25, 8, rim)
		spin.add_child(hub)
		for k in 5:
			var spoke := _box(Vector3(0.245, r * 0.68, 0.055), Vector3.ZERO, rim)
			spoke.rotation.x = TAU * k / 5.0
			spoke.position = Vector3(0, cos(TAU * k / 5.0) * r * 0.36, sin(TAU * k / 5.0) * r * 0.36)
			spin.add_child(spoke)
		var lip := _cyl(r * 0.72, 0.2, 14, rim)
		lip.scale = Vector3(1, 1, 1)
		lip.position.x = 0.0
		lip.visible = false
		spin.add_child(lip)



static func _contact_shadow(visual: Node3D, spec: CarSpec) -> void:
	# Soft ambient-occlusion card under the car (real-time shadow handles the cast shadow).
	var blob := MeshInstance3D.new()
	blob.name = "ContactShadow"
	var q := QuadMesh.new()
	q.size = Vector2(spec.width * 1.44, spec.length * 1.21)   # just past the body outline: a wider card reads as a black patch from a high camera
	blob.mesh = q
	blob.extra_cull_margin = 5.5  # maximum low-sun extension of the contact card
	blob.rotation.x = -PI * 0.5
	blob.position = Vector3(0.0, 0.035, 0.0)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/assets/shaders/blob_shadow.gdshader")
	var wheel := visual.get_node_or_null("Wheels/RL") as Node3D
	if wheel != null:
		sm.set_shader_parameter("wheel_centre", Vector2(absf(wheel.position.x), absf(wheel.position.z)) * 2.0 / q.size)
		# Soft penumbra outside the tread. Scale in metres, independent of body length.
		var tread := 0.13 if spec.two_wheeler else 0.24
		sm.set_shader_parameter("footprint", Vector2(tread, float(visual.get_meta("wheel_radius", spec.wheel_radius))) * 2.0 / q.size)
	blob.material_override = sm
	visual.add_child(blob)



## Thin translucent disc over the rim, shown only at speed (motion-blurred wheel).
static func _blur_disc(pivot: Node3D, radius: float, width: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.31, 0.33, 0.0)
	m.metallic = 0.6
	m.roughness = 0.35
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var d := _cyl(radius, width, 20, m)
	d.name = "Blur"
	d.visible = false
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(d)


static func _cyl(radius: float, width: float, segs: int, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = width
	cm.radial_segments = segs
	cm.rings = 1
	m.mesh = cm
	m.material_override = mat
	m.rotation.z = PI * 0.5
	return m


static func _collision(car: CharacterBody3D, spec: CarSpec) -> void:
	# Ground contact: two capsules lying along the car (rounded underside => contact normal equals the
	# road normal on slopes; a flat box bottom edge-contacts ramps and reads as a wall).
	# Side/wall contact: a box raised off the ground so it never touches the road surface.
	var cap_r := 0.35
	for side: float in [-1.0, 1.0]:
		# The single-track rig follows the road with its front and rear tyres.
		# Its narrow frame cannot accommodate two side-by-side capsules.
		if spec.two_wheeler:
			var tyre := CollisionShape3D.new()
			tyre.name = "GroundWheel%s" % ("F" if side < 0.0 else "R")
			var sphere := SphereShape3D.new()
			sphere.radius = spec.wheel_radius
			tyre.shape = sphere
			tyre.position = Vector3(0.0, spec.wheel_radius, side * spec.wheelbase * 0.5)
			car.add_child(tyre)
			continue
		var cc := CollisionShape3D.new()
		cc.name = "GroundCapsule%s" % ("L" if side < 0 else "R")
		var cap := CapsuleShape3D.new()
		cap.radius = cap_r
		cap.height = spec.length * 0.92
		cc.shape = cap
		cc.rotation = Vector3(PI * 0.5, 0, 0)
		cc.position = Vector3(side * (spec.width * 0.5 - cap_r - 0.05), cap_r, 0)
		car.add_child(cc)
	var col := CollisionShape3D.new()
	col.name = "BodyBox"
	var box := BoxShape3D.new()
	box.size = Vector3(spec.width, 0.75, spec.length)
	col.shape = box
	col.position = Vector3(0, 0.3 + 0.375, 0)
	car.add_child(col)


# ---------- lofting ----------
## Half cross-section (x >= 0), bottom centre -> top centre, as [x, y] pairs.
static func _half_body(st: Array) -> Array:
	var hw: float = st[1]
	var yb: float = st[2]
	var yt: float = st[3]
	var crown: float = st[4]
	var mid := (yb + yt) * 0.5
	return [Vector2(0, yb), Vector2(hw * 0.8, yb), Vector2(hw * 0.96, yb + 0.06), Vector2(hw, yb + 0.2),
		Vector2(hw * 1.005, mid), Vector2(hw * 0.985, yt - 0.11), Vector2(hw * 0.93, yt - 0.03),
		Vector2(hw * 0.74, yt + crown * 0.6), Vector2(hw * 0.4, yt + crown * 0.9), Vector2(0, yt + crown)]


static func _half_cabin(st: Array) -> Array:
	var hb: float = st[1]
	var yb: float = st[2]
	var ht: float = st[3]
	var yt: float = st[4]
	return [Vector2(0, yb - 0.05), Vector2(hb, yb - 0.05), Vector2(hb, yb), Vector2(lerpf(hb, ht, 0.55) + 0.012, lerpf(yb, yt, 0.55)),
		Vector2(ht, yt - 0.035), Vector2(ht * 0.86, yt - 0.004), Vector2(ht * 0.45, yt + 0.008), Vector2(0, yt + 0.012)]


## Smooth-shaded loft through cross-sections (shared vertices => averaged normals).
static func _loft_smooth(stations: Array, body: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_n := 0
	for s: Array in stations:
		var half: Array = _half_body(s) if body else _half_cabin(s)
		var ring: Array = []
		for p: Vector2 in half:
			ring.append(Vector3(p.x, p.y, s[0]))
		for i in range(half.size() - 2, 0, -1):
			var p: Vector2 = half[i]
			ring.append(Vector3(-p.x, p.y, s[0]))
		ring_n = ring.size()
		for v: Vector3 in ring:
			st.add_vertex(v)
	for s in stations.size() - 1:
		for i in ring_n:
			var j := (i + 1) % ring_n
			var a := s * ring_n + i
			var b := (s + 1) * ring_n + i
			var a2 := s * ring_n + j
			var b2 := (s + 1) * ring_n + j
			for idx: int in [a, b, a2, a2, b, b2]:
				st.add_index(idx)
	# end caps (fans around ring vertex 0 are fine for these small convex ends)
	var last := (stations.size() - 1) * ring_n
	for i in range(1, ring_n - 1):
		for idx: int in [0, i, i + 1]:
			st.add_index(idx)
		for idx: int in [last, last + i + 1, last + i]:
			st.add_index(idx)
	st.generate_normals()
	return st.commit()


## Window panels sitting just proud of the cabin surface.
static func _glass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var e := 0.014
	# windscreen (front) and rear window: [bottom z, bottom y, bottom half-width, top z, top y, top half-width]
	# Front / rear screens are built with a raised centre line so they follow the roof crown.
	var k := 0.02
	_screen(st, Vector3(0.56, 0.775 + e, -0.685), Vector3(0.52, 1.185 + e, -0.115), k)
	_screen(st, Vector3(0.6, 0.9 + e, 1.44), Vector3(0.53, 1.19 + e, 0.8), k)
	for sx: float in [-1.0, 1.0]:
		var xb := (0.795 + e) * sx   # lower window edge (on the slanted cabin side)
		var xt := (0.665 + e) * sx   # upper edge
		var pts: Array = [Vector3(xb, 0.885, -0.42), Vector3(xb, 0.905, 1.22), Vector3(xt, 1.165, 0.76), Vector3(xt, 1.16, -0.02)]
		if sx > 0.0:
			_panel(st, pts[1], pts[0], pts[3], pts[2])
		else:
			_panel(st, pts[0], pts[1], pts[2], pts[3])
	st.generate_normals()
	return st.commit()


## Symmetric screen from a lower edge (right corner `lo`) to an upper edge (right corner `hi`),
## split along the centre line which is lifted by `crown`.
static func _screen(st: SurfaceTool, lo: Vector3, hi: Vector3, crown: float) -> void:
	var lo_c := Vector3(0, lo.y + crown, lo.z)
	var hi_c := Vector3(0, hi.y + crown, hi.z)
	var lo_l := Vector3(-lo.x, lo.y, lo.z)
	var hi_l := Vector3(-hi.x, hi.y, hi.z)
	_panel(st, lo_l, lo_c, hi_c, hi_l)
	_panel(st, lo_c, lo, hi, hi_c)


## Quad a,b,c,d wound so that it faces the viewer when a->b->c->d appears counter-clockwise... callers
## pass corners so the visible side is outward; the glass material is double-sided as a safety net.
static func _panel(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, c, b, a, d, c]:
		st.add_vertex(v)


# ---------- helpers ----------
static func _mat(c: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _emissive(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func _mesh(n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	m.mesh = mesh
	m.material_override = mat
	return m


static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	return m
