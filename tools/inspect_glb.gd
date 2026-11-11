extends SceneTree
## Prints node tree, mesh/triangle stats and materials of a GLB: godot --headless --path . --script tools/inspect_glb.gd -- <abs path>
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(args[0], state)
	print("load err=", err, " extensions_used=", state.json.get("extensionsUsed", []))
	var scene := doc.generate_scene(state)
	var tris := [0]
	var mats := {}
	_walk(scene, 0, tris, mats)
	print("TOTAL tris=", tris[0])
	for m: String in mats:
		print("MAT ", m, " -> ", mats[m])
	quit()


func _walk(n: Node, depth: int, tris: Array, mats: Dictionary) -> void:
	var line := "  ".repeat(depth) + n.name + " [" + n.get_class() + "]"
	if n is Node3D:
		var t := (n as Node3D).transform
		line += " pos=%s" % (t.origin.snappedf(0.01))
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var c := 0
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			c += (idx as PackedInt32Array).size() / 3 if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var mat := mi.mesh.surface_get_material(s)
			if mat != null:
				var d := mat.resource_name
				if mat is BaseMaterial3D:
					var b := mat as BaseMaterial3D
					mats[d] = "albedo=%s metal=%.2f rough=%.2f transp=%d tex=%s cc=%s" % [b.albedo_color, b.metallic, b.roughness, b.transparency, b.albedo_texture != null, b.clearcoat_enabled]
		tris[0] += c
		var ab := mi.get_aabb()
		line += " tris=%d aabb=%s size=%s" % [c, ab.position.snappedf(0.01), ab.size.snappedf(0.01)]
	if depth <= 3:
		print(line)
	for ch in n.get_children():
		_walk(ch, depth + 1, tris, mats)
