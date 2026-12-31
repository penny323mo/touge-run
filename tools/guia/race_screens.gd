extends "res://tools/guia/street_mesh.gd"
## Temporary printed hoardings outside the two Alameda carriageways.
## Follow each real deck segment, including the start of both ramps.
const INK := Color("112846")
const MARINE := Color("034779")
const AQUA := Color("20bdbb")
const MANGO := Color("ffbe28")
const RED := Color("d53426")
const PAPER := Color("fff5de")
const FRAME := Color("414e56")
const CLIP := Color("b5b9b5")
const LOW := .73
const HIGH := 3.71
const SKIN := .135
var centre: Vector2
var normal: Vector2
var right: Vector2
var level: float


func hang(batch: SurfaceTool,a: Vector2,b: Vector2,ya: float,yb: float,mid: Vector2,spec: Vector4,east: bool) -> void:
	var axis := a.direction_to(b)
	var length := a.distance_to(b)
	var reach := spec.w+8.5
	var start := (a-mid).dot(axis)
	var lo := maxf(0.,-reach-start)
	var hi := minf(length,reach-start)
	if hi<=lo:
		return
	st=batch
	var flat := is_equal_approx(ya,yb)
	var y0 := lerpf(ya,yb,lo/length)
	var y1 := lerpf(ya,yb,hi/length)
	var field := MANGO if east else MARINE
	for side: float in [-1.,1.]:
		normal=Vector2(axis.y,-axis.x)*side
		right=Vector2(normal.y,-normal.x)
		var offset := normal*(spec.z*.5+SKIN)
		var p := a.lerp(b,lo/length)+offset
		var q := a.lerp(b,hi/length)+offset
		var base := field if flat else (RED if east else INK)
		# Closed back, folded upper and lower channels. The backs of
		# the channels tie to the concrete kerb, clear of the lamps.
		_beam(p,q,y0+LOW,y1+LOW,.08,HIGH-LOW,base)
		for h: float in [LOW-.06,HIGH-.024]:
			_beam(p,q,y0+h,y1+h,.169,.084,FRAME)
		# Use the same post spacing as the permanent guardrail. Clamps
		# bite the upper handrail from behind, leaving the print clear.
		var count := maxi(1,roundi(length/2.9))
		for i in count:
			var t := float(i)/count
			var d := t*length
			if d<lo or d>hi:
				continue
			var at := a.lerp(b,t)+offset
			var y := lerpf(ya,yb,t)
			var post := at-normal*.075
			_beam(post-axis*.039,post+axis*.039,y+.98,y+.98,.1,HIGH-.98,FRAME)
			_beam(at-normal*.315,post,y+2.269,y+2.269,.11,.111,METAL)
			# Keep the print uninterrupted above the racing line. Only
			# the small folds of the clamps project over its upper hem.
			var tab := at+normal*.081
			_beam(tab-axis*.065,tab+axis*.065,y+HIGH-.095,y+HIGH-.095,.043,.165,CLIP)
			if not flat and d>.5:
				_joint(at,axis,y)
		if flat:
			_joint(p,axis,y0)
			_joint(q,axis,y1)
			centre=mid+offset+normal*.04
			level=ya+(HIGH+LOW)*.5
			_print(east)
		else:
			# The outside ends of the short returns are strapped to the
			# parapet so the raw edge cannot be seen from the roadway.
			var end := p if lo>0. else q
			var y := y0 if lo>0. else y1
			_beam(end-normal*.25,end+normal*.068,y+LOW,y+LOW,.109,HIGH-LOW,METAL)
			var stripe := normal*.047
			_beam(p+stripe,q+stripe,y0+LOW+.19,y1+LOW+.19,.02,.142,field)


# Steel joining strips at grade changes and between ramp panels.
func _joint(at: Vector2,axis: Vector2,y: float) -> void:
	var p := at+normal*.053
	_beam(p-axis*.034,p+axis*.034,y+LOW,y+LOW,.061,HIGH-LOW,METAL)


# Polygons in metres in the printed face. +x is always the viewer's right.
func _shape(points: PackedVector2Array,paint: Color,layer := 1) -> void:
	var indices := Geometry2D.triangulate_polygon(points)
	assert(indices.size()==3*(points.size()-2))
	indices.reverse()
	st.set_uv(Vector2.ZERO)
	st.set_normal(_xyz(normal,0.))
	st.set_color(paint)
	var origin := centre+normal*(.014*layer)
	for i in indices:
		st.add_vertex(_xyz(origin+right*points[i].x,level+points[i].y))


func _disc(x: float,y: float,r: float,paint: Color,layer: int) -> void:
	var points := PackedVector2Array()
	for i in 16:
		points.append(Vector2(x,y)+Vector2.from_angle(TAU*i/16.)*r)
	_shape(points,paint,layer)


# An original low GT silhouette with a high tailplane and two cutout rims.
func _coupe() -> void:
	_shape([Vector2(-11.6,-.09),Vector2(-8.7,.065),Vector2(-9.6,-.16),Vector2(-11.97,-.21)],RED)
	_shape([Vector2(-10.48,-.6),Vector2(-10.75,.07),Vector2(-9.24,.4),Vector2(-8.37,.82),
		Vector2(-7.14,.82),Vector2(-6.02,.27),Vector2(-4.69,.02),Vector2(-4.04,-.5),
		Vector2(-4.21,-.67),Vector2(-10.22,-.76)],INK,2)
	_shape([Vector2(-8.83,.28),Vector2(-8.21,.64),Vector2(-7.19,.64),Vector2(-6.49,.29)],PAPER,3)
	_shape([Vector2(-10.45,-.33),Vector2(-6.21,.04),Vector2(-4.58,-.16),Vector2(-7.7,-.25),
		Vector2(-8.31,-.47)],RED,3)
	_shape([Vector2(-11.19,.43),Vector2(-9.74,.49),Vector2(-9.78,.29),Vector2(-10.14,.24),
		Vector2(-9.88,-.05),Vector2(-10.25,-.05),Vector2(-10.61,.22),Vector2(-11.13,.23)],INK,3)
	for x: float in [-9.25,-5.56]:
		_disc(x,-.6,.56,MANGO,4)
		_disc(x,-.6,.47,INK,5)
		_disc(x,-.6,.225,PAPER,6)


func _print(east: bool) -> void:
	# Bleed into the ramp colour at the two ends. The type and emblem
	# stay in the central span where the driver sees them head-on.
	for s: float in [-1.,1.]:
		var edge := RED if east else INK
		_shape([Vector2(16.98*s,-1.45),Vector2(12.1*s,-1.45),Vector2(14.2*s,1.45),Vector2(16.98*s,1.45)],edge)
		for i in 2:
			var x := 10.75+i*.68
			_shape([Vector2(x*s,-1.45),Vector2((x+.34)*s,-1.45),Vector2((x+2.44)*s,1.45),Vector2((x+2.1)*s,1.45)],INK if east else AQUA)
	if east:
		_coupe()
		writer._letter(st,centre+right*3.58,normal,level+.13,.032,"MACAU GT",INK,4.37,4.21,950)
	else:
		# A setting sun and two sweeps of the harbour between scripts.
		_disc(0.,.26,.91,MANGO,1)
		for i in 2:
			var y := -.23-i*.48
			_shape([Vector2(-1.89,y-.1),Vector2(-.64,y+.17),Vector2(.64,y-.07),Vector2(1.89,y+.22),
				Vector2(.62,y-.42),Vector2(-.56,y-.18)],AQUA if i else PAPER,2)
		writer._letter(st,centre-right*6.67,normal,level+.13,.032,"GUIA",PAPER,5.6,4.24,950)
		writer._letter(st,centre+right*6.65,normal,level+.13,.032,"東望洋",PAPER,4.42,3.44,900)
