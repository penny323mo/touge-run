extends SceneTree
## Packs the SPORT COUPE: body modelled in Blender (tools/blender/build_coupe.py -> coupe_body.glb,
## kept outside the repo like the other model sources) + the CC0 Quaternius wheels of the earlier
## coupe (quaternius_coupe_wheels.scn, see licenses/LICENSE_LEDGER.md), in the layout CarVisualBuilder expects.
##   godot --headless --path . --script tools/build_coupe.gd   ->  game/assets/models/cars/coupe.scn

const BODY := "../_toolchain/assets_src/cars/coupe_body.glb"
const OUT := "res://game/assets/models/cars/coupe.scn"
const WHEELS_FROM := "res://game/assets/models/cars/quaternius_coupe_wheels.scn"
const AXLE_Z := 1.34          # wheelbase 2.68 (as before)
const WHEEL_X := 0.735


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var abs_path := ProjectSettings.globalize_path("res://").path_join(BODY).simplify_path()
	if doc.append_from_file(abs_path, state) != OK:
		push_error("cannot load " + abs_path)
		quit(1)
		return
	var model := doc.generate_scene(state) as Node3D
	root.add_child(model)
	var src_mi := model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	# bake the node transform into the vertices and keep Blender's smooth / sharp normals
	var mesh := ArrayMesh.new()
	var xf := src_mi.global_transform
	var tris := 0
	var names: Array = []
	for s in src_mi.mesh.get_surface_count():
		var arr := src_mi.mesh.surface_get_arrays(s)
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
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
		var m := StandardMaterial3D.new()
		m.resource_name = (src_mi.mesh.surface_get_material(s) as Material).resource_name
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
		names.append(m.resource_name)
		tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var ab := mesh.get_aabb()

	var scene_root := Node3D.new()
	scene_root.name = "coupe"
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	scene_root.add_child(body)
	body.owner = scene_root
	var src := (load(WHEELS_FROM) as PackedScene).instantiate() as Node3D
	var wr := float(src.get_meta("wheel_radius"))
	for def: Array in [["FL", -1.0, -1.0], ["FR", 1.0, -1.0], ["RL", -1.0, 1.0], ["RR", 1.0, 1.0]]:
		var w := src.get_node(String(def[0])) as MeshInstance3D
		src.remove_child(w)
		w.owner = null
		w.position = Vector3(float(def[1]) * WHEEL_X, wr, float(def[2]) * AXLE_Z)
		scene_root.add_child(w)
		w.owner = scene_root
	src.free()
	scene_root.set_meta("wheelbase", AXLE_Z * 2.0)
	scene_root.set_meta("wheel_radius", wr)
	scene_root.set_meta("length", ab.size.z)
	scene_root.set_meta("width", ab.size.x)
	var ps := PackedScene.new()
	ps.pack(scene_root)
	var err := ResourceSaver.save(ps, OUT)
	print("%s  coupe  aabb %s  wheel r %.3f  tris %d  materials %s" % ["OK" if err == OK else "FAILED", str(ab), wr, tris, str(names)])
	scene_root.free()
	model.free()
	quit(0 if err == OK else 1)
