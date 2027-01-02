extends RefCounted
## One shared adult figure. Metres, +Y up, facing -Z, soles at Y=0.
## UV.x = textile/skin slot, UV.y = 0 trunk, +/-1 arm, +/-2 leg, 3 daypack, 4 carried rain gear.
## Rows: height, absolute centre X, centre Z, half-width, half-depth,
## material above this ring, baked crease/occlusion factor at this ring.
## A zero width closes a section with a single pole, never a collapsed quad.
## Slots: 0 trousers, 1 shirt, 2 skin, 3 hair, 4 shoe, 5 sole, 6 daypack,
## 7 elbow and 8 forearm (a short, rolled or full sleeve depending on seed).

const TRUNK := [
	[.828, 0., .014, 0., 0., 0, .68],
	[.839, 0., .016, .144, .088, 0, .77],
	[.896, 0., .014, .164, .117, 0, .94],
	[.947, 0., .006, .171, .119, 1, .85],
	[1.103, 0., -.003, .149, .110, 1, .94],
	[1.269, 0., -.012, .179, .119, 1, 1.],
	[1.361, 0., -.005, .202, .097, 1, .99],
	[1.417, 0., -.009, .070, .070, 2, .79],
	[1.469, 0., -.023, .050, .055, 2, .74],
	[1.496, 0., -.042, .066, .084, 2, .91],
	[1.566, 0., -.036, .082, .101, 2, 1.],
	[1.638, 0., -.030, .086, .105, 3, .92],
	[1.697, 0., -.024, .068, .086, 3, 1.],
	[1.723, 0., -.017, 0., 0., 3, 1.],
]
# A flared shell replaces the first five rings of the dry trunk. The
# bell clears the two thighs on a stride and meets the original yoke.
const SHELL := [
	[.746, 0., .006, 0., 0., 1, .56],
	[.694, 0., .005, .223, .226, 1, .84],
	[.805, 0., .012, .215, .182, 1, .96],
	[.947, 0., .006, .193, .151, 1, .90],
	[1.103, 0., -.003, .176, .141, 1, .99],
]
const ARM := [
	[.661, .225, -.075, 0., 0., 2, .83],
	[.686, .228, -.073, .023, .034, 2, .91],
	[.755, .231, -.059, .032, .043, 2, .96],
	[.806, .231, -.043, .026, .029, 8, .89],
	[.966, .236, .002, .042, .047, 7, .97],
	[1.039, .236, .019, .044, .046, 7, .88],
	[1.177, .220, .010, .059, .068, 1, .84],
	[1.323, .193, -.005, .060, .073, 1, 1.],
	[1.353, .143, -.008, 0., 0., 1, .98],
]
const LEG := [
	[0., .078, -.053, 0., 0., 5, .54],
	[0., .078, -.053, .055, .121, 5, .68],
	[.023, .078, -.053, .055, .121, 4, .98],
	[.074, .078, -.049, .052, .109, 4, .92],
	[.125, .078, .000, .045, .052, 0, .84],
	[.309, .080, .010, .060, .069, 0, .97],
	[.500, .081, -.006, .055, .061, 0, .88],
	[.706, .084, .000, .075, .087, 0, .99],
	[.873, .084, .009, .081, .097, 0, .79],
	[.937, .084, .009, 0., 0., 0, .70],
]
# Over-trousers cover the top of the shoe. Use the existing rings and
# knee pivot. The heel, sole and toe stay identical in both weathers.
const GAITERS := [
	[.125, .078, -.008, .065, .090, 0, .94],
	[.309, .080, .010, .069, .094, 0, .97],
	[.500, .081, -.006, .066, .084, 0, .85],
]
const PACK := [
	[.990, 0., .094, 0., 0., 6, .65],
	[1.035, 0., .137, .143, .090, 6, .81],
	[1.292, 0., .127, .124, .081, 6, .98],
	[1.355, 0., .093, 0., 0., 6, 1.],
]
const TORSO_XZ := [[0., -1.], [.73, -.76], [1., 0.], [.73, .75],
	[0., 1.], [-.73, .75], [-1., 0.], [-.73, -.76]]
const ARM_XZ := [[0., -1.], [.98, -.29], [.64, .87], [-.64, .87], [-.98, -.29]]
const LEG_XZ := [[.52, -.92], [1., 0.], [.50, .90], [-.50, .90], [-1., 0.], [-.52, -.92]]
const SHOE_XZ := [[.64, -1.], [1., -.42], [.73, 1.], [-.73, 1.], [-1., -.42], [-.64, -1.]]


# In rain the right arm bends up to a fixed grip. Cross sections run
# from the fingertips to the shoulder, turning at the elbow.
const CARRY := [
	[1.286, .161, -.253, 0., 0., 2, .83],
	[1.266, .164, -.247, .032, .031, 2, .93],
	[1.217, .180, -.218, .039, .037, 2, .96],
	[1.174, .196, -.184, .035, .038, 1, .91],
	[1.103, .222, -.105, .047, .047, 1, .98],
	[1.052, .238, -.035, .056, .064, 1, .88],
	[1.177, .220, .010, .059, .068, 1, .84],
	[1.323, .193, -.005, .060, .073, 1, 1.],
	[1.353, .143, -.008, 0., 0., 1, .98],
]
# Metre-high tilted pole, an eight-panel pitched dome. Face winding
# matches the body. Both sides of the fabric are drawn for bonnet view.
const SHAFT := [
	[1.123, .191, -.261, .012, .012, 9, .76],
	[2.044, .045, -.042, .009, .009, 9, .96],
]
const DOME := [
	[1.801, .045, -.044, .546, .546, 10, .78],
	[1.956, .045, -.043, .366, .366, 11, .94],
	[2.047, .045, -.042, 0., 0., 11, 1.],
]
const POLE_XZ := [[0., -1.], [.87, .5], [-.87, .5]]


static func build(rain: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := SHELL + TRUNK.slice(SHELL.size()) if rain else TRUNK
	_loft(st, body, TORSO_XZ, 0)
	if rain:
		_loft(st, CARRY, ARM_XZ, 4)
		_loft(st, SHAFT, POLE_XZ, 4)
		_loft(st, DOME, TORSO_XZ, 4)
	else:
		_loft(st, PACK, LEG_XZ, 3)
	var trousers := LEG.slice(0,4) + GAITERS + LEG.slice(7) if rain else LEG
	for side: int in [-1, 1]:
		if not rain or side < 0:
			_loft(st, ARM, ARM_XZ, side)
		_loft(st, trousers, LEG_XZ, side * 2)
	st.generate_normals()
	st.index()
	return st.commit()


static func _ring(row: Array, contour: Array, bone: int, level: int) -> PackedVector3Array:
	var centre := Vector3(float(row[1]) * signi(bone), row[0], row[2])
	if row[3] == 0.:
		return PackedVector3Array([centre])
	var ring := PackedVector3Array()
	var sole := absi(bone) == 2 and level <= 3
	var outline: Array = SHOE_XZ if sole else contour
	for corner: Array in outline:
		var x: float = corner[0]
		var z: float = corner[1]
		var p := centre + Vector3(x * float(row[3]), 0., z * float(row[4]))
		if bone == 4 and row[5] < 9 and level <= 5:
			var elbow := 1.06 if level == 5 else 2.28
			p = centre + (p-centre).rotated(Vector3.RIGHT, elbow)
		elif bone == 4 and row[5] >= 10:
			p.y -= .092*(p.z-centre.z)
		elif bone == 0:
			# Shoulder slope, projecting chin, cheeks, nose and a swept hairline.
			if level == 3:
				p.y += .009 * absf(x) - .011 * maxf(z, 0.)
			elif level == 6:
				p.y -= .029 * absf(x)
			elif level == 9:
				p.y += .014 * maxf(z, 0.)
			elif level == 10:
				p.y -= .032 * maxf(z, 0.)
				if z == -1.:
					p.z -= .019
			elif level == 11:
				p.y -= .070 * maxf(z, 0.) + .031 * absf(x)
				if z == -1.:
					p.y -= .009
				p.y += .011 * x
			elif level == 12:
				p.y += .008 * x
		elif absi(bone) == 1 and level == 7:
			p.y -= .030 * x * signi(bone)
		elif sole and level == 3:
			# Low toe box and a raised heel counter around the ankle.
			p.y += .009 * z
		ring.append(p)
	return ring


static func _point(st: SurfaceTool, p: Vector3, tint: float) -> void:
	st.set_color(Color(tint, tint, tint))
	st.add_vertex(p)


static func _loft(st: SurfaceTool, rows: Array, contour: Array, bone: int) -> void:
	var lo := _ring(rows[0], contour, bone, 0)
	for i in range(1, rows.size()):
		var hi := _ring(rows[i], contour, bone, i)
		var low_tint: float = rows[i - 1][6]
		var high_tint: float = rows[i][6]
		st.set_uv(Vector2(rows[i - 1][5], bone))
		# Clockwise exterior, including the shoe underside. Each limb has a
		# closed root buried in the torso, so a lifted arm cannot expose a hole.
		for k in contour.size():
			var j := (k + 1) % contour.size()
			if lo.size() > 1:
				_point(st, lo[k], low_tint)
				_point(st, lo[j], low_tint)
				_point(st, hi[k % hi.size()], high_tint)
			if hi.size() > 1:
				_point(st, hi[k], high_tint)
				_point(st, lo[j % lo.size()], low_tint)
				_point(st, hi[j], high_tint)
		lo = hi
