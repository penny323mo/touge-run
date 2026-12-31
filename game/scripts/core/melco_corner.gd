extends RefCounted
## Melco's two arms share one narrow divider. Only the inside of the
## forward right turn opens up. The centreline, heights and recorded
## stations do not change. Dimensions fitted to race photos, not survey taps.

const FIRST := 2271
const TIP := 2298
const EXTRA := [
	0., .145, .352, .58, .838, 1.12, 1.45, 1.78, 2.1, 2.4, 2.66, 2.9, 3.1,
	3.27, 3.41, 3.52, 3.58, 3.62, 3.51, 3.31, 3.08, 2.86, 2.62, 2.38, 2.31,
	2.23, 2.28, 2.39, 2.46, 2.50, 2.49, 2.43, 2.37, 2.32, 2.28, 2.28, 2.28,
	2.27, 2.25, 2.2, 2.14, 2.05, 1.94, 1.81, 1.64, 1.43, 1.19, .94, .69,
	.462, .267, .119, .03, 0.
]


# The inside kerb advances by only 13 cm near the tightest station.
# Applying the full 2 m centre-line fall to it made a 25 degree ramp.
# Fitted rise per lateral metre, fixed to the original survey direction.
const BANK_START := 2285
const BANK := [
	-0.0017194, -0.0031100, -0.0044699, -0.0058151, -0.0072757,
	-0.0093456, -0.0128814, -0.0172560, -0.0184000, -0.0191348,
	-0.0127985, -0.0061968, -0.0014363, 0.0021239, 0.0055463,
	0.0101487, 0.0148719, 0.0179632, 0.0191667, 0.0193277,
	0.0182275, 0.0134365, 0.0099264, 0.0075774, 0.0056982,
	0.0038915, 0.0021362,
]


static func crossfall(path: TrackPath, i: int, reverse: bool = false) -> float:
	var k := (path.count()-1-i if reverse else i) - BANK_START
	if k < 0 or k >= BANK.size():
		return 0.
	return -BANK[k] if reverse else BANK[k]


static func inside(i: int) -> float:
	return EXTRA[i-FIRST] if i >= FIRST and i < FIRST + EXTRA.size() else 0.


static func half_width(i: int, width: float) -> float:
	# Preserve a seven-metre throat immediately before the fan opens.
	if i < FIRST-8 or i > FIRST+7:
		return width
	return lerpf(3.5, width, smoothstep(0., 8., absf(float(i-FIRST))))


static func _rim(path: TrackPath, i: int) -> Vector3:
	var r := path.right(i) + Vector3.UP * crossfall(path,i)
	return path.positions[i] + r * (path.rail(i, 1.) + .015) + Vector3.UP * .664


static func install(track: Node3D, path: TrackPath) -> void:
	# Cap the narrow wedge behind the beams. Connect the two banks at
	# their own elevations rather than extending one across the other.
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	cap.set_normal(Vector3.UP)
	for j in range(TIP-FIRST):
		var a := _rim(path, TIP-j)
		var b := _rim(path, TIP+j)
		var c := _rim(path, TIP-j-1)
		var d := _rim(path, TIP+j+1)
		cap.set_color(Color("b58425") if j < 6 else Color("43413e"))
		if j > 0:
			for p: Vector3 in [a,c,b]:
				cap.add_vertex(p)
		for p: Vector3 in [b,c,d]:
			cap.add_vertex(p)
	var node := MeshInstance3D.new()
	node.name = "MelcoDivider"
	node.mesh = cap.commit()
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.roughness = .82
	node.material_override = material
	track.add_child(node)
