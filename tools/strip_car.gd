extends SceneTree
## Produces the shipped car model from the licensed source GLB (CC BY 4.0, see licenses/):
##   - removes parts the game never shows (cabin interior, engine, wipers, under-hood)
##   - drops textures the game overrides anyway, INCLUDING the logo-bearing plate / tyre-sidewall /
##     emblem textures (the license excludes those marks, so they must not ship)
## Run with a GPU (no --headless) so embedded textures stay readable:
##   godot --path . --script tools/strip_car.gd
const SRC := "../_toolchain/assets_src/models/CarConcept/CarConcept.glb"
const OUT := "res://game/assets/models/car_concept.glb"


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame   # the tree must be running before reparent(keep_global_transform)
	var src := ProjectSettings.globalize_path("res://").path_join(SRC).simplify_path()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(src, state)
	if err != OK:
		push_error("cannot read %s" % src)
		quit(1)
		return
	var scene := doc.generate_scene(state)
	root.add_child(scene)   # reparent(keep_global_transform) needs the nodes inside the tree
	var removed := 0
	var kept_tris := 0
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var nm := String(n.name)
		if nm.begins_with("Interior") or nm == "Engine" or nm.begins_with("BodyWindshieldWipers") or nm.begins_with("BodyHoodInterior"):
			# keep children that are NOT hidden parts (some body panels are parented under them)
			for c: Node in n.get_children():
				c.reparent(n.get_parent(), true)
			n.get_parent().remove_child(n)
			n.free()
			removed += 1
	var seen := {}
	for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var idx: Variant = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]
			if idx != null:
				kept_tris += (idx as PackedInt32Array).size() / 3
			var m := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if m == null or seen.has(m):
				continue
			seen[m] = true
			var nm := m.resource_name
			if nm.begins_with("Paint") or nm == "License" or nm == "Tireside" or nm == "Glass":
				m.albedo_texture = null
				m.normal_enabled = false
				m.normal_texture = null
				m.ao_enabled = false
				m.ao_texture = null
				m.emission_texture = null
				m.orm_texture = null if m is ORMMaterial3D else null
			# The source prints the Khronos / 3D Commerce marks as EMISSIVE decals on calipers, mirrors,
			# door handles, rims and trim. The license excludes those marks: strip every emissive map.
			m.emission_texture = null
			m.emission_enabled = false
			# occlusion maps are large and barely visible from the chase camera
			m.ao_enabled = false
			m.ao_texture = null
	var out_doc := GLTFDocument.new()
	var out_state := GLTFState.new()
	err = out_doc.append_from_scene(scene, out_state)
	if err == OK:
		err = out_doc.write_to_filesystem(out_state, ProjectSettings.globalize_path(OUT))
	print("strip_car removed_nodes=", removed, " kept_tris=", kept_tris, " write_err=", err, " bytes=", FileAccess.get_file_as_bytes(OUT).size())
	quit(0 if err == OK else 1)
