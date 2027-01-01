extends RefCounted
## Four standing marshals near the pit openings. All rings are baked
## into the surrounding pit mesh. No per-person node or extra surface.
const TROUSERS := Color("303b4c")
const SHOE := Color("1b2630")
const SHIRT := Color("283952")
const TAPE := Color("e0e1ce")
const CAP := Color("f77b1e")
const HEADSET := Color("262b31")

var mesh: SurfaceTool
var frame: Transform3D


func _init(surface: SurfaceTool, origin: Vector3, right: Vector3, listening: bool) -> void:
	mesh=surface
	var up := Vector3.UP
	var face := right.cross(up)
	var stance := Basis(right,up,face).rotated(up,-.87 if listening else -.43)
	frame=Transform3D(stance.scaled(Vector3.ONE*(1.017 if listening else .958)),origin)
	var jacket := Color("f76612") if listening else Color("ff8a16")
	var skin := Color("b87e59") if listening else Color("cc9970")
	for h: float in [-1.,1.]:
		_leg(h,listening)
	_body(jacket,listening)
	for h: float in [-1.,1.]:
		_arm(h,listening,jacket,skin)
	_head(skin,listening)


# Cross sections turn with the limb. Smooth only across a single
# interval to preserve the folds at the boots, cuffs and cap.
func _sweep(path: Array, sizes: Array, paint: Array, sides := 6, axis := Vector3.RIGHT) -> void:
	assert(path.size()==sizes.size() and paint.size()==sizes.size()-1)
	var previous := PackedVector3Array()
	mesh.set_uv(Vector2.ZERO)
	for i in path.size():
		var point: Vector3 = path[i]
		var along: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		var depth := axis.cross(along).normalized()
		var width := along.cross(depth)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU*float(j)/sides
			ring.append(frame*(point+width*(cos(a)*sizes[i].x)+depth*(sin(a)*sizes[i].y)))
		if i>0:
			mesh.set_color(paint[i-1])
			var normals := PackedVector3Array()
			for j in sides:
				var arc := ring[(j+1)%sides]-ring[posmod(j-1,sides)]
				var cross := previous[(j+1)%sides]-previous[posmod(j-1,sides)]
				normals.append((ring[j]-previous[j]).cross(arc+cross).normalized())
			for j in sides:
				var k := (j+1)%sides
				for v: int in [j,k,k+sides,j,k+sides,j+sides]:
					mesh.set_normal(normals[v%sides])
					mesh.add_vertex(previous[v] if v<sides else ring[v-sides])
		if i==0 or i==path.size()-1:
			mesh.set_color(paint[0] if i==0 else paint[-1])
			mesh.set_normal((frame.basis*along).normalized()*(-1. if i==0 else 1.))
			for j in range(1,sides-1):
				var corners := [0,j+1,j] if i==0 else [0,j,j+1]
				for v: int in corners:
					mesh.add_vertex(ring[v])
		previous=ring


func _leg(hand: float, listening: bool) -> void:
	var x := hand*(.184 if listening else .158)
	var offset := hand*(.101 if listening else -.057)
	var foot := Vector3(x,0.,offset)
	_sweep([foot+Vector3(0.,0.,.051),foot+Vector3(0.,.068,.051),foot+Vector3(0.,.126,.014)],
			[Vector2(.079,.16),Vector2(.084,.161),Vector2(.069,.087)],[SHOE,SHOE])
	_sweep([foot+Vector3.UP*.087,foot+Vector3.UP*.184,Vector3(x*.87,.48,offset*.54+.031),
			Vector3(hand*.124,.664,offset*.32),Vector3(hand*.097,.914,0.)],
			[Vector2(.086,.109),Vector2(.08,.082),Vector2(.087,.097),Vector2(.102,.109),Vector2(.117,.137)],
			[TROUSERS,SHIRT,TROUSERS,TROUSERS])


func _body(vest: Color, listening: bool) -> void:
	var path := []
	var sizes := []
	for b: Vector3 in [Vector3(.815,.185,.128),Vector3(.928,.187,.126),Vector3(.982,.165,.119),
			Vector3(.998,.189,.14),Vector3(1.075,.182,.144),Vector3(1.123,.186,.146),
			Vector3(1.211,.201,.157),Vector3(1.253,.208,.159),Vector3(1.351,.219,.148),
			Vector3(1.423,.217,.128),Vector3(1.48,.103,.096)]:
		path.append(Vector3(0.,b.x,(b.x-.82)*(.077 if listening else .046)))
		sizes.append(Vector2(b.y,b.z))
	_sweep(path,sizes,[TROUSERS,SHOE,vest,vest,TAPE,vest,TAPE,vest,vest,SHIRT],8)


func _arm(h: float, listening: bool, vest: Color, skin: Color) -> void:
	var shoulder := Vector3(.181*h,1.395,.043)
	var elbow := Vector3(.281*h,1.123,.047)
	var wrist := Vector3(.255*h,.904,.151)
	var fingers := Vector3(.24*h,.807,.177)
	if listening and h<0.:
		elbow=Vector3(-.313,1.314,.228)
		wrist=Vector3(-.168,1.569,.137)
		fingers=Vector3(-.134,1.634,.081)
	elif not listening and h>0.:
		elbow=Vector3(.271,1.13,.139)
		wrist=Vector3(.087,1.225,.248)
		fingers=Vector3(.032,1.25,.247)
	var axis := Vector3.RIGHT if h<0. or listening else Vector3(1.,0.,1.).normalized()
	_sweep([shoulder+Vector3.UP*.035,shoulder.lerp(elbow,.26),shoulder.lerp(elbow,.58),
			shoulder.lerp(elbow,.72),elbow,elbow.lerp(wrist,.8),wrist],
			[Vector2(.069,.076),Vector2(.088,.091),Vector2(.08,.079),Vector2(.076,.081),
			Vector2(.064,.066),Vector2(.05,.056),Vector2(.044,.043)],
			[vest,vest,TAPE,vest,SHIRT,SHIRT],6,axis)
	_sweep([wrist,wrist.lerp(fingers,.45),fingers],
			[Vector2(.04,.039),Vector2(.046,.059),Vector2(.031,.033)],[skin,skin],6,axis)


func _head(skin: Color, listening: bool) -> void:
	var neck := Vector3(0.,1.454,.055 if listening else .035)
	frame=frame*Transform3D(Basis(Vector3.UP,.16 if listening else -.34),neck)
	_sweep([Vector3.ZERO,Vector3(0.,.056,.011),Vector3(0.,.09,.03),Vector3(0.,.172,.032),
			Vector3(0.,.202,.032),Vector3(0.,.211,.032),Vector3(0.,.254,.028),
			Vector3(0.,.283,.028),Vector3(0.,.294,.028)],
			[Vector2(.069,.073),Vector2(.068,.065),Vector2(.081,.104),Vector2(.092,.114),
			Vector2(.094,.11),Vector2(.104,.126),Vector2(.105,.124),Vector2(.077,.088),
			Vector2(.038,.045)],[skin,skin,skin,SHOE,CAP,CAP,CAP,CAP],8)
	_sweep([Vector3(0.,.204,.128),Vector3(0.,.221,.128)],
			[Vector2(.095,.111),Vector2(.092,.11)],[CAP],8)
	for h: float in [-1.,1.]:
		var ear := Vector3(h*.103,.154,.01)
		_sweep([ear-Vector3.RIGHT*h*.027,ear+Vector3.RIGHT*h*.013,ear+Vector3.RIGHT*h*.038],
				[Vector2(.062,.051),Vector2(.072,.061),Vector2(.048,.046)],
				[HEADSET,Color("c3953c")],6,Vector3.UP)
