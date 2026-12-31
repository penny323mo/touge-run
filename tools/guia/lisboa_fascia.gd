extends "res://tools/guia/street_mesh.gd"
## Reversible panels on the New Kin Yip podium. Keep the real building
## name, but use an original Guia event livery on the temporary panels.
const NAVY := Color("162f4a")
const PEACOCK := Color("006b83")
const SKY := Color("50baca")
const CHERRY := Color("b52527")
const SAFFRON := Color("ed9841")
const PAPER := Color("ede0c0")
const LIT := Color("ffe4a0",.819)
const ALLOY := Color("aeb5b8",.652)
const SILHOUETTE := Color("111823")
const SUN := Color("ffc131")
var centre_x: float
var unit: float
var corner: Vector2
var axis: Vector2
var out: Vector2


func hang(batch: SurfaceTool,a: Vector2,b: Vector2,normal: Vector2) -> void:
	st=batch
	axis=b.direction_to(a)
	corner=b
	out=normal
	var length := a.distance_to(b)
	var front := normal.y>.55
	var centre := length*.52
	var half := 9.1 if front else 12.5
	var start := centre-half
	var end := centre+half
	# One continuous navy headboard. A pair of folded brass channels
	# keeps light off the glass transom below.
	_panel(start,end,NAVY)
	for level: float in [7.055,10.155]:
		_batten(start,end,level,level+.038,1.534,BRONZE)
	for pair: Vector2 in [Vector2(0.,start),Vector2(end,length)]:
		var count := maxi(1,roundi((pair.y-pair.x)/6.9))
		var width := (pair.y-pair.x)/count
		for j in count:
			var x := pair.x+width*j
			# The two broad front bays bookend the header. Keep the
			# single-seater away from its smaller companion on the apex.
			var offset := 1 if pair.x>.01 else 0
			_art(x,width,1-offset if front else (j+offset)%3)
			_batten(x,x+.048,6.96,10.23,1.553,METAL)
	# Vertical folds and the original metal sign supports. These are
	# separate from the repeating print and catch the afternoon sun.
	for x: float in [start,end]:
		_batten(x-.064,x+.064,6.94,10.35,1.568,BRONZE)
		_batten(x-.038,x+.038,7.07,10.15,1.621,LIT)
	var title := "澳 門   東 望 洋" if front else "G U I A    /    M A C A U"
	writer._letter(st,corner+axis*centre,normal,8.61,1.602,title,LIT,2.52,2.41)


func _batten(x0: float,x1: float,y0: float,y1: float,depth: float,paint: Color) -> void:
	var q := corner+out*1.466
	writer._rib(st,q+axis*x1,q+axis*x0,out,y0,y1,depth-1.466,paint)


func _panel(x0: float,x1: float,paint: Color) -> void:
	_batten(x0,x1,6.965,10.232,1.504,paint)


# Return panels around the three street-facing corners. The wall ribs
# extend outwards along each local normal. The gaps between their ends
# are circular sectors, not rectangles on the long face's tangent.
func wrap_corners(batch: SurfaceTool, ring: PackedVector2Array) -> void:
	st=batch
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i+1)%ring.size()]
		var u := a.direction_to(b)
		var v := ring[(i+ring.size()-1)%ring.size()].direction_to(a)
		var n := Vector2(u.y,-u.x)
		var before := Vector2(v.y,-v.x)
		if not (n.y>.34 or n.x<-.55):
			continue
		if before.y>.34 or before.x<-.55:
			_roll(a,before,n)
		else:
			_end_plate(a,n,-u)
		var next := b.direction_to(ring[(i+2)%ring.size()])
		if -next.x<=.34 and next.y>=-.55:
			_end_plate(b,n,u)
		var width := a.distance_to(b)
		if width>12.:
			continue
		corner=b
		axis= -u
		out=n
		_art(0.,width,0 if width>4. else (1 if width>1.9 else 2))
		for edge: float in [.041,width-.041]:
			_batten(edge-.035,edge+.035,6.982,10.214,1.568,BRONZE)
			_batten(edge-.014,edge+.014,7.002,10.186,1.581,ALLOY)


# The two free ends fold back to the shop wall. Keep the fastening
# flanges inside the existing lower and upper drip edges.
func _end_plate(at: Vector2,n: Vector2,side: Vector2) -> void:
	var a := at+n*.03
	var b := at+n*1.496
	if Vector2(n.y,-n.x).dot(side)<0.:
		var swap := a
		a=b
		b=swap
	writer._rib(st,a,b,side,6.954,10.243,.029,NAVY)
	for h: float in [7.012,10.061]:
		writer._rib(st,a,b,side,h,h+.108,.047,BRONZE)


func _roll(at: Vector2,from: Vector2,to: Vector2) -> void:
	var bend := from.angle_to(to)
	if bend<.001:
		return
	var count := maxi(2,ceili(bend/.175))
	for i in count:
		var l := from.slerp(to,float(i)/count)
		var r := from.slerp(to,float(i+1)/count)
		# Recessed brass pleats, folded lips and a closed soffit.
		var radii := [0.,1.64,1.64,1.504,1.504,1.6,1.6,0.]
		var levels := [6.79,6.79,6.94,6.94,10.26,10.26,10.43,10.43]
		var paint := [DARK,METAL,ALLOY,NAVY if i%2==0 else BRONZE,DARK,BRONZE,ALLOY]
		for j in 7:
			var a := _xyz(at+l*radii[j],levels[j])
			var b := _xyz(at+r*radii[j],levels[j])
			var c := _xyz(at+r*radii[j+1],levels[j+1])
			var d := _xyz(at+l*radii[j+1],levels[j+1])
			if j==0 or j==6:
				st.set_normal(Vector3.DOWN if j==0 else Vector3.UP)
				st.set_color(paint[j])
				st.set_uv(Vector2.ZERO)
				for p: Vector3 in ([a,c,d] if j==0 else [a,b,c]):
					st.add_vertex(p)
			else:
				_quad(a,b,c,d,paint[j])


# These are small solid-colour inlays. The drawing uses local units
# so the tyre circles remain round on narrow and wide bays alike.
func _shape(paint: Color,layer: int,points: Array) -> void:
	var loop := PackedVector2Array()
	for i in range(0,points.size(),2):
		loop.append(Vector2(points[i],points[i+1]))
	var order := Geometry2D.triangulate_polygon(loop)
	assert(order.size()==(loop.size()-2)*3)
	var start := _xyz(corner+axis*centre_x+out*(1.504+layer*.0115),8.59)
	var right := _xyz(axis,0.)
	st.set_normal(_xyz(out,0.))
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	# Godot triangulates counter-clockwise. Flip to the street batch's
	# clockwise winding, with the outside of the banner facing the road.
	order.reverse()
	for i in order:
		st.add_vertex(start+(right*loop[i].x+Vector3.UP*loop[i].y)*unit)


func _roundel(x: float,y: float,r: float,paint: Color,layer: int,steps := 20) -> void:
	var points := []
	for i in steps:
		var v := Vector2.from_angle(i*TAU/steps)*r
		points.append(x+v.x)
		points.append(y+v.y)
	_shape(paint,layer,points)


func _art(x: float,width: float,theme: int) -> void:
	centre_x=x+width*.5
	unit=minf(width-.24,4.62)/100.
	if theme==0:
		_panel(x,x+width,NAVY)
		# Warm horizon behind the single-seater.
		_roundel(13,6,22,SAFFRON,1,32)
		_shape(SUN,2,[-48,1,15,4,44,2,-42,-1])
		_shape(PEACOCK,2,[-48,-23,46,-20,30,-28,-48,-28])
		_shape(SKY,3,[-48,-25,31,-25,15,-27,-48,-27])
		_formula()
	elif theme==1:
		_panel(x,x+width,CHERRY)
		unit=minf((width-.26)/59.,.0385)
		_number()
	else:
		_panel(x,x+width,PEACOCK)
		unit=minf((width-.29)/58.,.043)
		_hub()

# An open wheel car in profile. Start with the rear wing, headrest
# and helmet, then the two-tone sidepod and the foreshortened nose.
func _formula() -> void:
	_shape(PAPER,4,[-47,7,-36,6,-34,-4,-39,-9,-45,-5])
	_shape(CHERRY,5,[-46,5,-37,4,-37,1,-45,2])
	_shape(SILHOUETTE,3,[-42,-6,-13,11,-8,11,-4,1,4,0,9,3,35,-6,44,-10,
		44,-14,-32,-14])
	_roundel(2,4,4.8,PAPER,4,14)
	_shape(NAVY,5,[1,7,7,6,6,3,0,3])
	_shape(SUN,5,[-36,-3,-13,10,-9,10,-5,0,5,-1,10,1,40,-9,
		31,-10,12,-6,3,-13,-34,-12])
	_shape(CHERRY,6,[-35,-3,-11,7,-8,-2,12,-4,6,-12,-33,-12])
	_shape(PAPER,7,[-28,-8,-18,-1,0,-4,-4,-7,-18,-5,-25,-10])
	_shape(SILHOUETTE,7,[1,-6,13,-6,7,-12,0,-12])
	_shape(PAPER,5,[32,-12,46,-11,46,-14,30,-15])
	for x: float in [-29,28]:
		var r := 10.6 if x<0. else 9.7
		_roundel(x,-9,r,SILHOUETTE,8)
		_roundel(x,-9,r*.56,ALLOY,9,16)
		_roundel(x,-9,r*.31,NAVY,10,12)


func _number() -> void:
	# Fabric race bib. The italic numerals are original geometry.
	_shape(SILHOUETTE,1,[-28,-21,-17,22,28,22,17,-21])
	_shape(PAPER,2,[-21,12,-12,18,-6,18,-13,-16,-21,-16,-16,9,-22,6])
	_shape(PAPER,2,[-2,18,22,18,20,11,5,11,4,5,14,5,18,1,15,-11,
		10,-16,-9,-16,-7,-9,7,-9,9,-2,-6,-2])
	for row in 2:
		for col in 8:
			if (row+col)%2:
				continue
			var sx := -23+col*6
			var sy := 24+row*6
			_shape(PAPER,2,[sx,sy,sx+6,sy,sx+6,sy+6,sx,sy+6])
	_shape(SAFFRON,2,[-27,-25,21,-25,18,-30,-27,-30])


func _hub() -> void:
	# Recessed turbine spokes on the narrow returns.
	_roundel(0,0,27,NAVY,1,28)
	_roundel(0,0,24,SUN,2,28)
	_roundel(0,0,21,SILHOUETTE,3,28)
	for i in 8:
		var u := Vector2.from_angle(i*TAU/8.)
		var v := Vector2(-u.y,u.x)
		var a := u*5.-v*2.
		var b := u*18.+v*1.
		var c := u*18.+v*7.
		var d := u*7.+v*1.
		_shape(PAPER,4,[a.x,a.y,b.x,b.y,c.x,c.y,d.x,d.y])
	_roundel(0,0,8,CHERRY,5,16)
	_roundel(0,0,4,PAPER,6,12)
