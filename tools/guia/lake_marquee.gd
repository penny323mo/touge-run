extends "res://tools/guia/hill_mesh.gd"
## West bank of Performance Lake. The surveyed rectangle is the foot.
## Two oblique views of the 37 x 49 ft display give a crest near 41 m.
## Copper leaves and the two abstract water patterns are authored here.

const COPPER := Color("ad6246",.652)
const CLARET := Color("773d34",.652)
const OXIDE := Color("54342e",.652)
const SATIN := Color("d0935b",.652)
const INLAY := Color("ad733e",.817)
const FILLET := Color("86522e",.817)
const FRAME := Color("392d2b",.652)
const TEA := Color("392727",.95)
const QUAY := Color("a59a89",.795)
const FACE := 2.14
const SILL := 11.
const SCREEN_W := 14.94
const SCREEN_H := 11.28
var _centre: Vector2
var _along: Vector2
var _out: Vector2
var _grade: float


func parcel(batch: SurfaceTool,id: int,ring: PackedVector2Array,base: float,_roof: float) -> bool:
	if id!=422413328:
		return false
	st=batch
	_grade=base
	_centre=Vector2.ZERO
	var span := Vector2.ZERO
	var width := INF
	for i in ring.size():
		_centre+=ring[i]
		var side := ring[(i+1)%ring.size()]-ring[i]
		if side.length_squared()>span.length_squared():
			span=side
		width=minf(width,side.length())
	_centre/=ring.size()
	_along=span.normalized()
	if _along.y<0.:
		_along=-_along
	_out=Vector2(_along.y,-_along.x)
	# The generic lot height has no survey tag. Sink the stone foot two
	# metres into the bank, with a small bronze reveal above grade.
	var end := _along*span.length()*.5
	_beam(_centre-end,_centre+end,base-2.,base-2.,width,2.52,QUAY)
	_beam(_centre-end*.986,_centre+end*.986,base+.52,base+.52,width-.13,.22,OXIDE)
	_spine()
	for side: float in [-1.,1.]:
		for k in 4:
			_leaf(side,k)
	_display()
	return true


# Elevation coordinates run along the footprint's long axis, then up.
func _at(p: Vector2,d: float) -> Vector3:
	return _xyz(_centre+_along*p.x+_out*d,_grade+p.y)


# Two outward faces. Reversing the winding also handles the left leaves.
func _pair(a: Vector2,b: Vector2,c: Vector2,d: Vector2,z: float,paint: Color) -> void:
	var front := z if (b-a).cross(d-a)>0. else -z
	_quad(_at(a,front),_at(b,front),_at(c,front),_at(d,front),paint)
	_quad(_at(b,-front),_at(a,-front),_at(d,-front),_at(c,-front),paint)


# Traverse the outside boundary counterclockwise in the elevation.
func _return_edge(a: Vector2,b: Vector2,d: float,paint: Color) -> void:
	_quad(_at(a,-d),_at(b,-d),_at(b,d),_at(a,d),paint)


func _waist(y: float) -> float:
	var neck := sin(PI*clampf(y/22.,0.,1.))
	return 4.26-.69*neck+1.89*smoothstep(10.,38.,y)


func _spine() -> void:
	var a := Vector2(_waist(.74),.74)
	# Curved supports join the broad crown above the double-sided panel.
	for h: float in [3.,5.4,8.,11.,15.,18.5,22.,25.,28.,31.,34.,37.]:
		var b := Vector2(_waist(h),h)
		var l := Vector2(-a.x,a.y)
		var r := Vector2(-b.x,b.y)
		_pair(l,a,b,r,FACE,COPPER)
		_return_edge(a,b,FACE,OXIDE)
		_return_edge(r,l,FACE,OXIDE)
		a=b
	# Recessed centre of the crown. The raised lip and narrow gold seam
	# are separate strips in the sheet so they cannot fight the surface.
	for i in 12:
		var p := -1.+i/6.
		var q := -1.+(i+1)/6.
		var l := Vector2(p*a.x,a.y)
		var r := Vector2(q*a.x,a.y)
		var t := Vector2(p*6.15,39.+2.*p*p)
		var u := Vector2(q*6.15,39.+2.*q*q)
		var lip := Vector2(0.,.36)
		var line := Vector2(0.,.15)
		_pair(l,r,u-lip,t-lip,FACE,COPPER)
		_pair(t-lip,u-lip,u-line,t-line,FACE,INLAY)
		_pair(t-line,u-line,u,t,FACE,SATIN)
		_return_edge(u,t,FACE,SATIN)
		if i==0:
			_return_edge(t,l,FACE,OXIDE)
		if i==11:
			_return_edge(r,u,FACE,OXIDE)
	# Offset moon above a pair of low sweeping reflections.
	_arc(Vector2(-.7,31.55),Vector2(3.72,3.83),.21,2.95,.26,FACE+.10,SATIN)
	_arc(Vector2(-.7,31.55),Vector2(3.15,3.26),.42,2.25,.18,FACE+.10,INLAY)
	_arc(Vector2(-.3,31.56),Vector2(4.52,2.76),3.25,6.08,.24,FACE+.10,INLAY)
	_arc(Vector2(.36,30.87),Vector2(3.69,3.13),3.66,5.90,.14,FACE+.10,SATIN)


# Each fluted leaf meets the spine at the foot, flares out, then rolls
# back towards its tip. Successive folded returns catch different light.
func _blade_point(side: float,k: int,t: float,outer: bool) -> Vector2:
	var crest := 38.7-3.18*k+side*.29
	var turn := smoothstep(.72,1.,t)
	var y := lerpf(.74,crest,t)-(1.84*turn if outer else 0.)
	var pitch := .63+.86*smoothstep(7.,34.,y)
	var w := _waist(y)+pitch*k
	if outer:
		w+=pitch+.075+.46*sin(PI*turn)
	else:
		w-=.15
	return Vector2(side*w,y)


func _leaf(side: float,k: int) -> void:
	var depth := 1.97-.19*k
	var paint := COPPER if k%2==0 else Color("98513b",.652)
	var a := _blade_point(side,k,0.,false)
	var b := _blade_point(side,k,0.,true)
	for i in 12:
		var t := (i+1)/12.
		var d := _blade_point(side,k,t,false)
		var c := _blade_point(side,k,t,true)
		var v := a.lerp(b,.17)
		var w := d.lerp(c,.17)
		var j := a.lerp(b,.76)
		var l := d.lerp(c,.76)
		var m := a.lerp(b,.86)
		var n := d.lerp(c,.86)
		_pair(a,v,w,d,depth,CLARET)
		_pair(v,j,l,w,depth,paint)
		_pair(j,m,n,l,depth,INLAY if k%2==0 else FILLET)
		_pair(m,b,c,n,depth,SATIN)
		_return_edge(b if side>0. else c,c if side>0. else b,depth,OXIDE)
		_return_edge(d if side>0. else a,a if side>0. else d,depth,CLARET)
		a=d
		b=c
	_return_edge(b if side>0. else a,a if side>0. else b,depth,SATIN)


func _arc(c: Vector2,r: Vector2,start: float,finish: float,weight: float,d: float,paint: Color) -> void:
	var v := Vector2.from_angle(start)
	var inner := r-Vector2.ONE*weight
	for i in 16:
		var w := Vector2.from_angle(lerpf(start,finish,(i+1)/16.))
		_pair(c+inner*v,c+r*v,c+r*w,c+inner*w,d,paint)
		v=w


func _display() -> void:
	# The dark frames project on both sides of the stem. Only narrow
	# inlaid curves use the district lamp finish. The field stays dark.
	var half := SCREEN_W*.5
	var head := SILL+SCREEN_H
	for side: float in [-1.,1.]:
		for h: float in [SILL+.41,head-.98]:
			var rail := _centre+_out*(side*2.40)
			_beam(rail-_along*4.8,rail+_along*4.8,_grade+h,_grade+h,.62,.55,OXIDE)
		var centre := _centre+_out*(side*2.89)
		var end := _along*(half+.21)
		_beam(centre-end,centre+end,_grade+SILL-.21,_grade+SILL-.21,.52,SCREEN_H+.42,FRAME)
	var a := Vector2(-half,SILL)
	var b := Vector2(half,SILL)
	var c := Vector2(half,head)
	var d := Vector2(-half,head)
	_pair(a,b,c,d,3.22,TEA)
	_pair(a,b,b+Vector2(0.,.105),a+Vector2(0.,.105),3.30,SATIN)
	# Parallel rising arcs echo the water without an advertisement.
	for k in 3:
		var centre := Vector2(-2.85,SILL+1.08+k*.84)
		_arc(centre,Vector2(9.37,4.80),.13,1.94,.19 if k==1 else .13,3.33,INLAY if k==1 else SATIN)
	_arc(Vector2(2.45,SILL+6.47),Vector2(2.04,2.04),.05,2.53,.21,3.33,FILLET)
