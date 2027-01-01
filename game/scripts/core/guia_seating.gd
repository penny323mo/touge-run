extends RefCounted
## Nominal stations in the 2 m Guia centre-line survey, always in race
## direction. The offline bleachers and live spectators share these bays.
## The roof ends before M26. A smaller bank leaves room for the round
## structure outside Reservoir Bend and an aisle at each change of stand.
const BANKS := [
	[-78, 102, 13], [120, 174, 9], [180, 216, 12],
	[216, 234, 9], [234, 270, 13], [276, 330, 12]
]
const FRONT := 7.78
const TREAD := .929
const BASE := 1.94
const RISE := .51
const SEAT := .285


static func aisle(station: int) -> bool:
	return posmod(station,36) == 24


static func bay(path: TrackPath, s: int, row: int) -> Transform3D:
	# Use the midpoint of the two actual stair ends even in the bend.
	# A tangent at the nearest single sample offsets a six metre block.
	var i := posmod(roundi(s * .5),path.count()-1)
	var j := (i+3)%(path.count()-1)
	var offset := FRONT+(row+.5)*TREAD
	var a := path.positions[i]+path.right(i)*offset
	var b := path.positions[j]+path.right(j)*offset
	var base := (a+b)*.5+Vector3.UP*(BASE+row*RISE+SEAT)
	return Transform3D(Basis.looking_at((b-a).normalized(),Vector3.UP),base)
