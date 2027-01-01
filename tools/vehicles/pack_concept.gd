extends "res://tools/vehicles/pack.gd"
## Reuse the garage mesh reader. The GT has its own licensed body and wheels.
## Its extra trim lives on that body in wheel-aligned metres, with no caster.

const TARGET := "car_concept_trim.res"


func _initialize() -> void:
	var src := OS.get_environment("TOUGE_MESH_DIR")
	var f := FileAccess.open(src.path_join("concept.meshbin"), FileAccess.READ) if not src.is_empty() else null
	if f == null or (not checking and (folder.is_empty() or not DirAccess.dir_exists_absolute(folder))):
		push_error("Run tools/vehicles/build.sh --concept with a valid staging folder")
		quit(1)
		return
	var part := _read_mesh(f)
	var mesh := part.mesh as ArrayMesh
	var valid := part.name == "RearTrim" and part.position == Vector3.ZERO and f.get_position() == f.get_length()
	f.close()
	part.free()
	if not valid or mesh.get_surface_count() != 2 or mesh.get_faces().size() > 1200 * 3 or mesh.surface_get_material(0).resource_name != "BodyTrim" or mesh.surface_get_material(1).resource_name != "TailRed":
		push_error("Unexpected GT surface order or triangle count")
		quit(1)
		return
	# The neutral metal stays shared. Each instance binds its own live lamp to surface 1.
	var metal := mesh.surface_get_material(0) as StandardMaterial3D
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.metallic = 0.22
	metal.metallic_specular = 0.19
	metal.roughness = 0.52
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dest := ("res://game/assets/models" if checking else folder).path_join(TARGET)
	if not checking and ResourceSaver.save(mesh, dest, ResourceSaver.FLAG_COMPRESS) != OK:
		push_error("GT trim export failed")
		quit(1)
		return
	var actual := ResourceLoader.load(dest, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	var same := _same_mesh(mesh, actual)
	if same:
		var stored := actual.surface_get_material(0) as StandardMaterial3D
		same = stored.vertex_color_use_as_albedo and stored.vertex_color_is_srgb and stored.cull_mode == metal.cull_mode
		same = same and is_equal_approx(stored.metallic_specular, metal.metallic_specular)
		same = same and is_equal_approx(stored.metallic, metal.metallic) and is_equal_approx(stored.roughness, metal.roughness)
	if not same:
		push_error("GT trim differs from the generated mesh or finish")
	quit(0 if same else 1)
