extends "res://tools/guia/street_mesh.gd"
## Avenida do Dr. Rodrigo Rodrigues junction. Uses the same local tangent
## as the two crossings. Road centre lines and the curved steps are from
## the district survey. Kerb sections, surface levels and rails are inferred.
const Bridge := preload("res://tools/guia/harbour_bridges.gd")
const U := Bridge.ALONG
const V := Bridge.ACROSS
const ROAD := Color("747779")
const LANE := Color("64686a")
const PATH := Color("c4bdb1",.612)
const PAVER := Color("a9aaa7",.612)
const EDGE := Color("d2d0c7",.795)
const STEP := Color("b0a99b",.795)
const PAINT := Color("e8e7d8")
const FOREST := Color("23524c",.652)
const STEEL := Color("a9b5b9",.652)
const RUST := Color("9b563e")
const GRASS := Color("748747")
const DARK_LEAF := Color("38552d")


func build(cells: Dictionary) -> void:
	_begin(cells,0)
	_junction()
	_walk()
	_begin(cells,1)
	_waterfront()


func _begin(cells: Dictionary,index: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(118,index)]=st


func _p(m: float,side: float) -> Vector2:
	return Bridge.AT_380+U*(m-380.)+V*side


func _slab(a: float,b: float,left: float,right: float,y: float,paint: Color) -> void:
	var line := (left+right)*.5
	_beam(_p(a,line),_p(b,line),1.31,1.31,right-left,y-1.31,paint)


func _paint(a: Vector2,b: Vector2,width: float,y: float) -> void:
	var normal := Vector2(a.y-b.y,b.x-a.x).normalized()*width*.5
	_quad(_xyz(a-normal,y),_xyz(b-normal,y),_xyz(b+normal,y),_xyz(a+normal,y),PAINT)


# One continuous cross section on either side of every surveyed vertex.
# Do not overlap separate rectangular lane surfaces at the bends.
func _lane(local: Array,width: float,y: float) -> void:
	var last_a := Vector2.ZERO
	var last_b := Vector2.ZERO
	var last := Vector2.ZERO
	for i in local.size():
		var at: Vector2=local[i]
		var before: Vector2=local[maxi(0,i-1)]
		var after: Vector2=local[mini(local.size()-1,i+1)]
		var a := _p(at.x,at.y)
		var p := _p(before.x,before.y).direction_to(a)
		var q := a.direction_to(_p(after.x,after.y))
		var u := (p+q)/(1.+p.dot(q))
		var v := Vector2(-u.y,u.x)*width*.5
		if i>0:
			_quad(_xyz(last_a,y),_xyz(a-v,y),_xyz(a+v,y),_xyz(last_b,y),LANE)
			_paint(last_a.lerp(last,.079),(a-v).lerp(a,.079),.12,y+.012)
			_paint(last_b.lerp(last,.079),(a+v).lerp(a,.079),.12,y+.012)
			if width>6.:
				var count := maxi(1,roundi(a.distance_to(last)/4.8))
				for k in count:
					var start := last.lerp(a,(k+.25)/count)
					var end := last.lerp(a,(k+.72)/count)
					_paint(start,end,.12,y+.012)
		last_a=a-v
		last_b=a+v
		last=a


func _barrier(a: Vector2,b: Vector2,y: float) -> void:
	var count := maxi(1,ceili(a.distance_to(b)/2.32))
	for h: float in [.37,.87]:
		_beam(a,b,y+h,y+h,.072,.068,FOREST)
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_beam(p-U*.045,p+U*.045,y-.04,y-.04,.09,1.04,FOREST)
		if i%3==1:
			_beam(p-U*.051,p+U*.051,y+.76,y+.76,.10,.066,PAINT)


func _junction() -> void:
	# Cover the existing cut under the race road all the way to the
	# viaduct abutments. Each raised walk is anchored below this apron.
	_slab(328.,421.,7.21,64.4,2.968,ROAD)
	_slab(376.,421.,64.4,90.,2.91,ROAD)
	# w754628458, then the straight leg w183861600 / w708548652.
	_lane([Vector2(369.28,11.34),Vector2(374.41,16.14),Vector2(380.72,24.33),
			Vector2(385.61,33.42),Vector2(388.96,43.19),Vector2(390.67,53.31),Vector2(390.90,85.1)],7.46,3.01)
	_lane([Vector2(410.55,10.96),Vector2(410.56,15.56),Vector2(410.58,21.22),
			Vector2(410.62,52.71),Vector2(410.51,85.93)],7.24,3.017)
	# Reverse turn under the elevated deck, w709675226.
	_lane([Vector2(390.64,40.65),Vector2(391.65,37.48),Vector2(393.48,34.85),
			Vector2(396.04,32.96),Vector2(399.09,31.97),Vector2(402.30,32.01),
			Vector2(405.32,33.08),Vector2(407.86,35.06),Vector2(409.65,37.72),
			Vector2(410.61,40.85)],4.38,3.053)
	_slab(330.14,365.09,7.24,10.19,3.141,PATH)
	_slab(367.44,415.12,7.24,9.37,3.101,PAVER)
	_slab(382.46,405.74,9.37,19.2,3.083,PAVER)
	_slab(388.34,404.15,19.2,27.57,3.065,PATH)
	_slab(389.41,403.04,19.68,26.75,3.173,GRASS)
	_slab(395.09,405.93,39.,79.,3.10,GRASS)
	# Keep the last landing and the viaduct support separate.
	for i in 8:
		var x := 407.34+i*.94
		_paint(_p(x,13.24),_p(x,16.38),.48,3.038)
	_paint(_p(407.51,17.20),_p(413.31,17.20),.29,3.041)
	_barrier(_p(332.15,9.96),_p(350.79,9.96),3.13)
	_barrier(_p(383.05,9.10),_p(391.27,9.10),3.098)
	_barrier(_p(397.14,9.10),_p(405.25,9.10),3.098)
	_barrier(_p(405.52,10.35),_p(405.52,18.42),3.08)
	# The original EP7 footprint extends across the game road. Leave
	# the track completely free; keep a low service enclosure on the
	# surviving side of the plot only.
	_slab(391.53,396.94,9.81,12.54,4.83,STEP)
	_slab(391.39,397.08,9.69,12.67,4.98,EDGE)
	for i in 5:
		var y := 3.62+i*.158
		_beam(_p(392.11,9.72),_p(396.34,9.72),y,y,.22,.076,FOREST)
	_beam(_p(391.45,10.05),_p(391.45,12.07),3.10,3.10,.19,1.47,STEEL)
	_steps()


# Junction of w406141307 and the two curved flights w1041684576/74.
# The small vaulted cover w696302672 stands above the reservoir path.
func _steps() -> void:
	var local := [Vector2(354.49,13.9),Vector2(355.97,13.08),Vector2(357.65,12.79),
			Vector2(359.31,13.11),Vector2(360.79,13.95),Vector2(361.84,15.14),
			Vector2(362.47,16.61),Vector2(362.59,18.21),Vector2(362.20,19.75),Vector2(361.36,21.09)]
	var rise := .18
	for i in range(1,local.size()):
		var a: Vector2=local[i-1]
		var b: Vector2=local[i]
		var p := _p(a.x,a.y)
		var q := _p(b.x,b.y)
		var n := (q-p).normalized()
		var arm := Vector2(-n.y,n.x)*1.21
		# The two flights meet at the common landing beside the street.
		var start := absf(float(i-5))*rise*2.
		var end := absf(float(i-4))*rise*2.
		for j in 2:
			var level := lerpf(start,end,(j+.5)/2.)
			var u := p.lerp(q,j*.5)
			var v := p.lerp(q,(j+1)*.5)
			_beam(u-n*.063,v+n*.063,2.86,2.86,2.68,.30+level,STEP if j==0 else EDGE)
		_beam(p+arm,q+arm,4.11+start,4.11+end,.074,.068,STEEL)
		_beam(p+arm-U*.039,p+arm+U*.039,3.09+start,3.09+start,.082,1.03,FOREST)
	_beam(_p(347.40,21.88),_p(354.49,13.90),4.06,4.20,2.73,.37,PAVER)
	_beam(_p(360.79,13.95),_p(365.74,8.33),2.85,2.85,2.68,.30,PAVER)
	_beam(_p(361.36,21.09),_p(355.01,28.31),4.67,4.92,2.68,.26,PAVER)
	var hub := _p(361.97,28.84)
	var across := (U-V).normalized()
	var long := (U+V).normalized()
	_beam(hub-across*5.29,hub+across*5.29,2.7,2.7,8.67,2.44,STEP)
	for side: float in [-1.,1.]:
		for index in 3:
			var anchor := hub+long*side*3.57+across*(index-1)*4.73
			_beam(anchor-U*.11,anchor+U*.11,5.13,5.13,.22,3.42,STEEL)
	for i in 8:
		var a := lerpf(-1.13,1.13,i/8.)
		var b := lerpf(-1.13,1.13,(i+1)/8.)
		var p := hub+long*sin(a)*4.76
		var q := hub+long*sin(b)*4.76
		var y := 7.18+1.92*cos(a)
		var z := 7.18+1.92*cos(b)
		_beam(p,q,y,z,11.42,.13,EDGE)
		for side: float in [-1.,1.]:
			_beam(p+across*side*5.71,q+across*side*5.71,y-.09,z-.09,.14,.25,FOREST)
	# Back the raised path with the planted shoulder, tapering away
	# from the mouth of the road rather than leaving exposed risers.
	_slab(331.,354.63,13.36,33.8,4.18,GRASS)
	_slab(350.03,367.65,23.38,46.85,4.84,GRASS)
	_slab(332.,347.12,10.47,13.36,3.46,DARK_LEAF)


func _walk() -> void:
	# The colonnade floor used to be below a dark terrain cut. Join the
	# stair feet to the actual arcade with one sheltered paving surface.
	_slab(415.10,420.99,7.26,23.38,3.058,PAVER)
	_slab(414.68,420.99,23.38,85.79,3.09,PATH)
	_slab(420.99,510.43,7.29,14.62,3.07,PATH)
	_slab(510.43,519.99,7.33,13.63,3.025,PAVER)
	_slab(509.54,515.06,13.5,85.64,3.045,PAVER)
	_barrier(_p(421.61,7.61),_p(437.27,7.61),3.055)
	_barrier(_p(462.47,7.61),_p(473.26,7.61),3.055)
	_barrier(_p(490.38,7.61),_p(505.94,7.61),3.055)
	_beam(_p(420.98,8.16),_p(510.43,8.16),3.069,3.069,.31,.019,STEP)
	for i in 15:
		var m := 420.99+i*89.44/14
		_beam(_p(m,8.32),_p(m,14.23),3.069,3.069,.13,.014,STEP)
	for m: float in [439.67,459.52,481.73,507.12]:
		var c := _p(m,8.93)
		_beam(c-U*.36,c+U*.36,3.07,3.07,.50,.86,FOREST)
		_beam(c-U*.39,c+U*.39,3.91,3.91,.54,.09,STEEL)
		_beam(c-U*.21-V*.246,c+U*.21-V*.246,3.68,3.68,.03,.16,DARK)


func _waterfront() -> void:
	# Service loop w706086723 bends out to the coach concourse. The
	# separate slip lane under the ramp is beyond the race barriers.
	_slab(321.77,402.18,-44.38,-7.36,2.86,ROAD)
	_lane([Vector2(326.23,-43.71),Vector2(330.09,-32.65),Vector2(334.43,-23.99),
			Vector2(339.73,-17.22),Vector2(344.94,-12.43),Vector2(348.91,-10.06)],4.96,2.929)
	_slab(346.36,401.24,-17.46,-7.31,3.04,PAVER)
	_slab(340.77,360.01,-35.08,-26.96,3.14,GRASS)
	_slab(322.27,328.43,-23.73,-7.48,3.06,PATH)
	_barrier(_p(348.22,-17.03),_p(362.68,-17.03),3.035)
	_barrier(_p(381.27,-16.94),_p(396.77,-16.94),3.035)
	# A shallow diagonal crossing directs pedestrians towards the
	# landing. Its alignment points away from the drivable centre.
	for i in 8:
		var m := 380.31+i*1.06
		_paint(_p(m,-17.93),_p(m+1.34,-21.42),.48,2.894)
	_beam(_p(340.77,-26.6),_p(360.01,-26.6),2.83,2.83,.73,.37,EDGE)
	_beam(_p(341.56,-27.95),_p(359.68,-27.95),3.13,3.13,1.01,.84,DARK_LEAF)
	# Pair of red risers on the side path, not on the circuit.
	for m: float in [349.14,393.88]:
		var p := _p(m,-13.6)
		writer._tube(st,_xyz(p,3.0),_xyz(p,3.94),.155,RUST)
		writer._tube(st,_xyz(p-U*.29,3.73),_xyz(p+U*.29,3.73),.081,RUST)
		writer._tube(st,_xyz(p,3.91),_xyz(p,4.08),.185,STEEL)
