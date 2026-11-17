extends SceneTree
## Packs a car prepared by tools/blender/prep_concept_car.py (GLB with objects Body, FL, FR, RL, RR,
## kept outside the repo like the other model sources) into the layout CarVisualBuilder expects:
## Body + four hub-centred wheels, materials named after their role (see MAT below).
##   CAR_SRC=unityfan/coupe40.glb CAR_ID=coupe godot --headless --path . --script tools/build_concept_car.gd
## Optional: CAR_WHEELS=<id> takes the wheels of an already packed car instead (scaled to
## CAR_WHEEL_R="front,rear" radii at CAR_HUBS="x,front_z,rear_z"), CAR_TEXTURE=<res path> keeps the
## UVs of the surfaces whose material is "Textured" and gives them that texture, as role "Photo" or
## CAR_TEXTURE_ROLE ("Atlas" = palette-coloured low-poly parts).

const SRC := "../_toolchain/assets_src/cars/"
const OUT := "res://game/assets/models/cars/"
## source material name (prefix) -> role understood by CarVisualBuilder._prepared_material
const MAT: Array = [["body_color", "White"], ["plasticShiny", "Windows"], ["glass", "Windows"], ["headlightCovers", "LampGlass"],
	["light", "Headlights"], ["Material.002", "Headlights"], ["taillight", "TailRed"], ["Material.001", "TailRed"], ["chrome_StopLight", "TailRed"],
	["chrome_turnlight", "Amber"], ["chrome", "Grey"], ["metal_1", "Grey"], ["brakeCalipers", "Caliper"], ["rims", "Rim"],
	["blockers", "Black"], ["plasticBlur", "Black"], ["plasticMatte", "Black"], ["rubber", "Black"], ["tireProtector", "Black"],
	["headlight_cover", "LampGlass"], ["body", "White"], ["metal_dark", "Black"], ["plastic", "Black"], ["blocker", "Black"], ["Metal_3", "Grey"]]
## per car: source materials whose role differs from the table above
const OVERRIDE: Dictionary = {
	"coupe": {"Material.002": "TailRed"},                       # concept 040: the red light bar across the tail
	"liner": {"Material.001": "Headlights", "Material.002": "TailRed", "Material.003": "TailRed", "Material.005": "TailRed", "Material.004": "Black", "chrome.001": "Grey"},
	"muscle": {"Material.001": "TailRed", "chrome_turnlight": "Headlights"},
}


func _initialize() -> void:
	_run()


func _role(src_name: String, id: String) -> String:
	if (OVERRIDE.get(id, {}) as Dictionary).has(src_name):
		return OVERRIDE[id][src_name]
	for pair: Array in MAT:
		if src_name.begins_with(String(pair[0])):
			return pair[1]
	return src_name


func _bake(mi: MeshInstance3D, xf: Transform3D, id: String, keep_uv: bool, mats: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in mi.mesh.get_surface_count():
		var arr := mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in v.size():
			v[i] = xf * v[i]
			n[i] = (xf.basis * n[i]).normalized()
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = n
		out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		if keep_uv:
			out[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
		var textured := keep_uv and src.resource_name == "Textured"
		var tex_role := OS.get_environment("CAR_TEXTURE_ROLE") if OS.get_environment("CAR_TEXTURE_ROLE") != "" else "Photo"
		var role := tex_role if textured else _role(src.resource_name, id)
		if not mats.has(role):
			var m := StandardMaterial3D.new()
			m.resource_name = role
			m.albedo_color = src.albedo_color
			if textured:
				m.albedo_texture = load(OS.get_environment("CAR_TEXTURE"))
			mats[role] = m
		mesh.surface_set_material(mesh.get_surface_count() - 1, mats[role])
	return mesh


func _run() -> void:
	await process_frame
	var id := OS.get_environment("CAR_ID")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path("res://").path_join(SRC).path_join(OS.get_environment("CAR_SRC")).simplify_path()
	if doc.append_from_file(abs_path, state) != OK:
		push_error("cannot load " + abs_path)
		quit(1)
		return
	var model := doc.generate_scene(state) as Node3D
	root.add_child(model)
	var scene_root := Node3D.new()
	scene_root.name = id
	var mats: Dictionary = {}
	var tris := 0
	var radius := 0.0
	var axle := {}
	var donor_id := OS.get_environment("CAR_WHEELS")
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var src_mi := n as MeshInstance3D
		var nm := String(src_mi.name)
		var is_body := nm == "Body"
		if not is_body and donor_id != "":
			continue
		var mi := MeshInstance3D.new()
		mi.name = nm
		# wheels keep their hub as origin: bake rotation / scale only, then place the node on the hub
		var xf := src_mi.global_transform
		var hub := Vector3.ZERO if is_body else xf.origin
		mi.mesh = _bake(src_mi, xf if is_body else Transform3D(xf.basis, Vector3.ZERO), id, OS.get_environment("CAR_TEXTURE") != "", mats)
		mi.position = hub
		scene_root.add_child(mi)
		mi.owner = scene_root
		for s in mi.mesh.get_surface_count():
			tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if not is_body:
			radius = hub.y
			axle[nm] = hub.z
	if donor_id != "":
		var donor := (load(OUT + donor_id + ".scn") as PackedScene).instantiate() as Node3D
		var dr := float(donor.get_meta("wheel_radius"))
		var rr := OS.get_environment("CAR_WHEEL_R").split_floats(",")
		var hubs := OS.get_environment("CAR_HUBS").split_floats(",")
		for def: Array in [["FL", -1.0, 0], ["FR", 1.0, 0], ["RL", -1.0, 1], ["RR", 1.0, 1]]:
			var w := donor.get_node(String(def[0])) as MeshInstance3D
			donor.remove_child(w)
			w.owner = null
			var k := rr[int(def[2])] / dr
			w.mesh = _scaled(w.mesh, k)
			w.position = Vector3(float(def[1]) * hubs[0], rr[int(def[2])], hubs[1 + int(def[2])])
			scene_root.add_child(w)
			w.owner = scene_root
			axle[String(def[0])] = w.position.z
		donor.free()
		radius = (rr[0] + rr[1]) * 0.5
	# origin midway between the axles, as the car physics expects
	var mid := (float(axle["RL"]) + float(axle["FL"])) * 0.5
	for c: Node in scene_root.get_children():
		(c as Node3D).position.z -= mid
	var ab := (scene_root.get_node("Body") as MeshInstance3D).mesh.get_aabb()
	scene_root.set_meta("wheelbase", absf(float(axle["RL"]) - float(axle["FL"])))
	scene_root.set_meta("wheel_radius", radius)
	scene_root.set_meta("length", ab.size.z)
	scene_root.set_meta("width", ab.size.x)
	scene_root.set_meta("plain", true)          # complete as modelled: no added diffuser / tail pipes / wing
	var ps := PackedScene.new()
	ps.pack(scene_root)
	var err := ResourceSaver.save(ps, OUT + id + ".scn")
	print("%s  %s  aabb %s  wheelbase %.3f  wheel r %.3f  axle centre z %.3f  tris %d  materials %s" % ["OK" if err == OK else "FAILED", id, str(ab),
		float(scene_root.get_meta("wheelbase")), radius, (float(axle["RL"]) + float(axle["FL"])) * 0.5, tris, str(mats.keys())])
	scene_root.free()
	model.free()
	quit(0 if err == OK else 1)


func _scaled(mesh: Mesh, k: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i] *= k
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out
