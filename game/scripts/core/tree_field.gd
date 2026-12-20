class_name TreeField
extends Resource
## Baked tree placement (headless bakes cannot persist MultiMesh buffers, so raw data is stored).

@export var mesh: ArrayMesh
@export var transforms: PackedFloat32Array = PackedFloat32Array()  ## 12 floats per instance: basis x,y,z columns + origin
@export var colors: PackedColorArray = PackedColorArray()


func instance_count() -> int:
	return transforms.size() / 12


func to_multimesh(mesh_override: Mesh = null) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh_override if mesh_override != null else mesh
	var n := instance_count()
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, transform_at(i))
		mm.set_instance_color(i, colors[i])
	return mm


func transform_at(i: int) -> Transform3D:
	var o := i * 12
	var b := Basis(Vector3(transforms[o], transforms[o + 1], transforms[o + 2]),
		Vector3(transforms[o + 3], transforms[o + 4], transforms[o + 5]),
		Vector3(transforms[o + 6], transforms[o + 7], transforms[o + 8]))
	return Transform3D(b, Vector3(transforms[o + 9], transforms[o + 10], transforms[o + 11]))
