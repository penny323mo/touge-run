extends "res://tools/guia/gardens.gd"
## Jardim das Artes. Keep the course and its catch fencing independent
## of the road loop, subway mouth, tradesmen's access and stone paths.
const PAVERS := Color("b9ad99",.795)
const EDGE_STONE := Color("a1988a",.795)
const INLAY := Color("494641")
const RAIL := Color("2c3434",.652)
const SLAB := Color("c0bcb0",.795)
const WALK := 2.77
# Principal path 421505279. Route around the JM22 block along 421505308.
const SPINE := [
	Vector2(-764.,-268.6),Vector2(-754.29,-269.66),Vector2(-707.51,-270.08),
	Vector2(-699.25,-270.4),Vector2(-696.59,-274.25),Vector2(-692.94,-275.89),
	Vector2(-688.94,-275.95),Vector2(-685.25,-274.39),Vector2(-681.88,-270.6),
	Vector2(-677.78,-270.47),Vector2(-647.98,-272.27),Vector2(-638.39,-272.51),
	Vector2(-622.47,-272.81),Vector2(-594.90,-273.36),Vector2(-575.70,-273.72),
	Vector2(-543.86,-274.34),Vector2(-537.27,-270.17),Vector2(-534.18,-270.58)
]
# The loop follows ways 1031306886 and 192182414 as far as Sintra.
# Start on the park side of the barrier, past the transverse end of the stand.
const BEND := [Vector2(-538.70,-288.30),
	Vector2(-534.49,-282.43),Vector2(-531.44,-275.32),Vector2(-530.86,-271.03),
	Vector2(-531.27,-261.22),Vector2(-533.76,-254.57),Vector2(-537.82,-248.74),
	Vector2(-543.19,-244.08),Vector2(-548.48,-241.29)]


# The park spans two existing 206 m blocks. Keep each end with its
# neighbours, including the paving, so neither draws the entire garden.
const SEAM := -618.
var west: SurfaceTool
var east: SurfaceTool
var drawing_palm := false


func build_cells(cells: Dictionary) -> void:
	west=cells[Vector2i(-4,-2)]
	east=cells[Vector2i(-3,-2)]
	st=east
	_paths()
	_loop()
	_sintra()
	_subway()
	_planting()
	_amaral_approach()
	_furniture()


# Route the trunk and every folded frond to the same draw cell.
func _palm(p: Vector2,y: float,h: float,seed_id: float) -> void:
	st=west if p.x<SEAM else east
	drawing_palm=true
	super._palm(p,y,h,seed_id)
	drawing_palm=false


func _quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,paint: Color) -> void:
	if not drawing_palm:
		st=west if (a.x+b.x+c.x+d.x)*.25<SEAM else east
	super._quad(a,b,c,d,paint)


# One continuous section through each bend. Intersect the two offset
# lines so the edge inlay, coping and paving share their corners.
func _offsets(points: Array) -> PackedVector2Array:
	var offsets := PackedVector2Array()
	for i in points.size():
		var a: Vector2 = points[maxi(i-1,0)]
		var p: Vector2 = points[i]
		var b: Vector2 = points[mini(i+1,points.size()-1)]
		var u := a.direction_to(b) if i==0 else a.direction_to(p)
		var v := u if i+1==points.size() else p.direction_to(b)
		offsets.append(Vector2(u.y+v.y,-u.x-v.x)/(1.+u.dot(v)))
	# The end across the service loop is parallel to the track fence,
	# not perpendicular to the access lane. Intersect every parallel
	# kerb line with the same cut. No protruding corner under the rail.
	if points==BEND:
		var entry: Vector2 = points[0].direction_to(points[1])
		offsets[0]=Vector2(1./entry.y,0.)
	return offsets


func _strip(points: Array,heights: PackedFloat32Array,left: float,right: float,paint: Color,drop := 0.) -> void:
	var offsets := _offsets(points)
	var last_a := _xyz(points[0]+left*offsets[0],heights[0])
	var last_b := _xyz(points[0]+right*offsets[0],heights[0])
	for i in range(1,points.size()):
		var a := _xyz(points[i]+left*offsets[i],heights[i])
		var b := _xyz(points[i]+right*offsets[i],heights[i])
		_quad(last_a,last_b,b,a,paint)
		if drop>0.:
			var down := Vector3.DOWN*drop
			_quad(last_a,a,a+down,last_a+down,paint.darkened(.23))
			_quad(b,last_b,last_b+down,b+down,paint.darkened(.19))
			if i==1:
				_quad(last_b,last_a,last_a+down,last_b+down,paint)
			if i==points.size()-1:
				_quad(a,b,b+down,a+down,paint)
		last_a=a
		last_b=b


func _path(points: Array,width: float,level: float) -> void:
	var heights := PackedFloat32Array()
	heights.resize(points.size())
	heights.fill(level)
	var h := width*.5
	_strip(points,heights,-h+.21,h-.21,PAVERS)
	for side: float in [-1.,1.]:
		var e := h*side
		var p := minf(e,e-side*.13)
		_strip(points,heights,p,p+.13,EDGE_STONE,.79)
		var k := minf(e-side*.21,e-side*.13)
		_strip(points,heights,k,k+.08,INLAY)


func _paths() -> void:
	_path(SPINE,2.97,WALK)
	# Matching dark stone seams turn at the intersections, with a
	# small compass rose inset into the paving on the broader landings.
	for p: Vector2 in [Vector2(-752.,-267.77),Vector2(-706.,-270.16),Vector2(-669.,-271.),
			Vector2(-644.,-272.4),Vector2(-608.,-273.08),Vector2(-573.,-273.76),Vector2(-554.,-274.13)]:
		_path([p,p+Vector2(.24,21.6)],2.23,WALK-.029)
		_box(p,3.24,3.24,WALK-.67,WALK+.028,PAVERS)
		for j in 8:
			var u := Vector2.from_angle(j*PI*.25)
			var n := Vector2(u.y,-u.x)
			var k := p+u*.55
			var y := WALK+.042
			_quad(_xyz(k-u*.39,y),_xyz(k+n*.142,y),_xyz(k+u*(.57 if j%2==0 else .34),y),_xyz(k-n*.142,y),INLAY)
	# Back path and the narrow, gated service drive (way 405596038).
	_path([Vector2(-757.,-247.7),Vector2(-734.2,-248.1),Vector2(-715.,-255.7),
		Vector2(-684.,-255.4),Vector2(-665.,-255.32),Vector2(SEAM,-253.87446),Vector2(-553.8,-251.9)],2.43,WALK-.041)
	_road([Vector2(-741.8,-241.7),Vector2(-730.,-244.4),Vector2(-712.,-250.3),Vector2(-703.,-251.74)],
			PackedFloat32Array([2.68,2.75,2.89,2.85]),1.84,true)
	for p: Vector2 in [Vector2(-737.,-263.),Vector2(-692.,-258.4),Vector2(-637.,-260.),Vector2(-584.,-262.3)]:
		_box(p,7.37,4.16,2.06,WALK-.018,EDGE_STONE)
	# Footway 421505302 extends the existing 2025 brick crossing.
	_path([Vector2(-527.08,-271.),Vector2(-510.4,-270.97)],3.05,2.715)


func _road(points: Array,levels: PackedFloat32Array,r: float,inner: bool) -> void:
	_strip(points,levels,-r,r,Color("48484a"),.6)
	var kerb := levels.duplicate()
	for i in kerb.size():
		kerb[i]+=.154
	for side: float in [-1.,1.]:
		var rim := minf(r*side,(r+.29)*side)
		_strip(points,kerb,rim,rim+.29,EDGE_STONE,.52)
		var lip := minf((r+.29)*side,(r+1.43)*side)
		_strip(points,kerb,lip,lip+1.14,INLAY if inner else PAVERS,.68)
		var mark := levels.duplicate()
		for i in mark.size():
			mark[i]+=.024
		var edge := (r-.166)*side
		_strip(points,mark,edge-.044,edge+.044,Color("cec2a4"))


func _loop() -> void:
	_road(BEND,PackedFloat32Array([3.31,3.072,2.84,2.71,2.64,2.616,2.604,2.6,2.599]),1.9,false)
	# Avenue.gd brings Rua Cidade de Sintra up to the east boundary.
	# The two verges stop for the mouth of the curved access road.
	var a := Vector2(-754.,-239.13)
	var b := Vector2(-505.9,-239.17)
	_strip([a,a.lerp(b,inverse_lerp(a.x,b.x,SEAM)),b],PackedFloat32Array([2.56,2.56,2.56]),-3.48,3.48,Color("514f50"),.38)
	for k in 35:
		var p := a.lerp(b,(k+.5)/35.)
		_beam(p-Vector2.RIGHT*1.48,p+Vector2.RIGHT*1.48,2.56,2.56,.115,.026,Color("cdc6b2"))
	for span: Vector3 in [Vector3(-754.,SEAM,-235.19),Vector3(SEAM,-505.9,-235.19),
			Vector3(-731.1,SEAM,-243.29),Vector3(SEAM,-554.,-243.29),Vector3(-543.75,-509.,-243.29)]:
		_box(Vector2((span.x+span.y)*.5,span.z),span.y-span.x,1.18,2.16,2.74,EDGE_STONE)
	for k in 5:
		_beam(Vector2(-549.02+k*.88,-241.55),Vector2(-549.02+k*.88,-236.48),2.565,2.565,.37,.043,SLAB)


# Rua Cidade de Sintra separates the planted median from the hotel
# steps. Map ways 709213448, 712146591, 770718157 and 372591201.
func _sintra() -> void:
	var route := [Vector2(-675.57,-228.08),Vector2(SEAM,-227.98395),Vector2(-531.72,-227.84),
		Vector2(-483.56,-227.88),Vector2(-477.59,-226.54),Vector2(-474.25,-224.06),
		Vector2(-471.91,-220.62),Vector2(-470.86,-216.61),Vector2(-470.58,-179.3)]
	_road(route,PackedFloat32Array([2.58,2.584,2.59,2.58,2.58,2.58,2.58,2.58,2.58]),3.475,false)
	_strip([Vector2(-631.16,-220.14),Vector2(-535.84,-219.89),Vector2(-514.,-226.34)],
			PackedFloat32Array([2.602,2.61,2.631]),-1.9,1.9,Color("444449"),.26)
	for j in 27:
		var x := -673.+j*7.15
		_box(Vector2(x,-227.88),2.73,.113,2.592,2.617,Color("c5bdaf"))
	# Both entrances cross gaps in the kerb of the island. Stop the low
	# hedge short of the junctions. The surface below is the context map.
	for row: Vector3 in [Vector3(-630.,-557.,-233.58),Vector3(-547.,-531.,-233.58),
			Vector3(-512.,-481.,-233.48),Vector3(-621.,-570.,-216.5),Vector3(-552.,-534.,-214.9)]:
		var centre := Vector2((row.x+row.y)*.5,row.z)
		_box(centre,row.y-row.x,2.56,2.21,2.91,EDGE_STONE)
		_hedge(centre,row.y-row.x-.31,2.31,2.91)
	for j in 10:
		var p := Vector2(-617.2+j*10.8,-210.93+sin(j*3.8)*.48)
		_palm(p,2.52,5.46+sin(j*6.8)*1.44,j+.41)
	for row: Vector3 in [Vector3(-624.,-530.,-211.65),Vector3(-528.,-501.,-211.94)]:
		_box(Vector2((row.x+row.y)*.5,row.z),row.y-row.x,8.41,2.16,2.641,PAVERS)
	for q: Vector2 in [Vector2(-506.,-214.6),Vector2(-503.1,-215.25),
			Vector2(-488.,-208.41),Vector2(-484.,-204.4),Vector2(-481.,-199.28)]:
		_box(q,3.09,2.85,2.17,2.76,EDGE_STONE)
		_hedge(q,2.87,2.56,2.74)
		_palm(q,2.71,5.9+.76*cos(q.x*6.1),.37*q.y)
	# Stone approach to the recessed entrance, visible across the park.
	var threshold := PackedVector2Array([Vector2(-505.,-207.58),Vector2(-497.,-207.3),
		Vector2(-483.,-195.),Vector2(-478.,-202.),Vector2(-481.4,-217.8),Vector2(-502.,-218.)])
	writer._block(east,threshold,1.99,2.633,PAVERS)
	for k in 8:
		var start := Vector2(-495.87+k*.539,-219.86)
		_beam(start,start+Vector2(0.,-12.4),2.682,2.668,.302,.018,SLAB)


# The open, descending end of way 421505296. The visible upper flight
# stops under the covered landing. Do not cut the shared road terrain.
func _subway() -> void:
	var z := -286.10
	var start := -556.
	_box(Vector2(-557.24,z),2.49,5.71,1.94,3.34,PAVERS)
	# End of the approach slab and the return at the top of the steps.
	_box(Vector2(-555.55,-281.92),4.97,4.34,1.94,3.31,PAVERS)
	_beam(Vector2(-555.54,-280.04),Vector2(-555.54,-275.16),2.75,2.21,2.48,.56,PAVERS)
	for j in 7:
		var y := 3.326-.151*j
		var p := Vector2(start+.183+j*.366,z)
		_box(p,.366,3.64,1.93,y,EDGE_STONE)
		_box(p+Vector2.RIGHT*.14,.07,3.65,y,y+.017,Color("bca86e"))
	# In shadow only the dark landing and inset opening are visible.
	_box(Vector2(-550.50,z),5.90,3.65,1.97,2.413,Color("212727"))
	_box(Vector2(-548.83,z),3.29,3.66,2.38,3.70,Color("1c2120"))
	_box(Vector2(-548.24,z),2.46,3.72,3.70,4.00,SLAB)
	for side: float in [-1.,1.]:
		var a := Vector2(-556.13,z+side*1.924)
		var b := Vector2(-547.05,z+side*1.924)
		_beam(a,b,2.07,2.07,.208,1.90,SLAB)
		_beam(a,b,3.97,3.97,.263,.094,Color("a19785"))
		for i in 7:
			var foot := a.lerp(b,i/6.)
			_box(foot,.066,.066,4.041,5.01,RAIL)
		for j in 5:
			var h := 4.172+.192*j
			_beam(a,b,h,h,.042,.049,RAIL)
		var offset := Vector2(0.,-side*.214)
		_beam(a+offset,a+offset+Vector2(3.11,0),4.088,2.87,.077,.075,RAIL)
		for x: float in [-555.83,-553.16]:
			var p := Vector2(x,z+side*1.72)
			var h := 3.16 if x<-554. else 2.33
			_box(p,.077,.077,h,h+.851,RAIL)
	_box(Vector2(-547.15,z),.31,4.04,2.08,4.066,SLAB)
	_box(Vector2(-547.12,z),.072,3.97,4.984,5.048,RAIL)
	for end: float in [-1.,1.]:
		_box(Vector2(-547.11,z+end*1.88),.063,.063,4.028,5.06,RAIL)


func _seat(p: Vector2,y: float,turn: float) -> void:
	var u := Vector2.from_angle(turn)
	var n := Vector2(-u.y,u.x)
	for s: float in [-1.,1.]:
		var foot := p+u*s*.734
		_beam(foot+n*.199,foot+n*.317,y+.085,y+.83,.062,.083,RAIL)
		_beam(foot-n*.226,foot-n*.151,y-.25,y+.368,.083,.081,RAIL)
		_beam(foot+n*.25,foot+n*.17,y-.25,y+.378,.092,.075,RAIL)
		_beam(foot+n*.27,foot-n*.24,y+.34,y+.34,.075,.051,RAIL)
	for i in 6:
		var q := p+n*(-.214+.109*i if i<4 else .27+.037*(i-4))
		var h := y+(.382 if i<4 else .626+.145*(i-4))
		_beam(q-u*.96,q+u*.96,h,h,.097 if i<4 else .06,.063 if i<4 else .12,Color("87512e"))


func _marker(p: Vector2,y: float) -> void:
	_box(p,.341,.269,y-.75,y+.17,INLAY)
	for dx: float in [-.106,.106]:
		_box(p+Vector2(dx,0.),.068,.131,y+.17,y+3.73,RAIL)
	_box(p,.267,.161,y+3.69,y+3.82,RAIL)
	_box(p,.249,.157,y+2.93,y+3.,RAIL)
	_box(p,.124,.092,y+2.99,y+3.718,Color("c2a97e",.817))


func _furniture() -> void:
	for x: float in [-728.,-682.,-656.,-615.,-569.]:
		var p := Vector2(x,-270.33-(x+702.)*.023)
		if x<-708.: p.y=-269.88
		var q := p+Vector2(0.,1.88)
		if x>-690. and x<-680.: q.x+=5.4
		_box(q,2.69,1.21,1.93,2.757,PAVERS)
		_seat(q,2.757,-.02)
	for p: Vector2 in [Vector2(-759.,-267.5),Vector2(-723.,-267.8),Vector2(-670.,-268.92),
			Vector2(-648.,-274.46),Vector2(-620.,-270.49),Vector2(-566.,-271.7),Vector2(-545.53,-276.17)]:
		_marker(p,2.57)
	# A service cabinet on the eastern triangle. It has a grey gridded
	# skin in the east-end photo, not the windows of an occupied floor.
	_cabinet()


func _cabinet() -> void:
	var p := Vector2(-520.28,-264.17)
	var u := Vector2(.9968,.0804)
	var n := Vector2(-u.y,u.x)
	var y := 9.53
	_beam(p-u*2.60,p+u*2.60,1.96,1.96,5.28,y-1.96,Color("444b4b"))
	for i in 4:
		var axis := u.rotated(i*PI*.5)
		var offset := n.rotated(i*PI*.5)
		var middle := p+offset*2.685
		for j in 4:
			var point := middle+axis*(j-1.5)*1.32
			for k in 4:
				var h := 3.1+k*1.498
				_beam(point-axis*.644,point+axis*.644,h,h,.127,1.464,Color("9c9f9b",.652))
		for j in 5:
			var q := middle+offset*.021
			var h := y-.46+.083*j
			_beam(q-axis*2.62,q+axis*2.62,h,h,.196,.045,Color("797c7b",.652))
	_beam(p-u*2.81,p+u*2.81,2.06,2.06,5.63,1.04,Color("938b7e",.795))
	_beam(p-u*2.78,p+u*2.78,y-.092,y-.092,5.56,.092,Color("aaa9a1",.652))


func _planting() -> void:
	# Keep the open grass west of the stand, with mature crowns at the
	# exit. Beds flanking the subway stop before the mouth of the loop.
	for bed: Vector3 in [Vector3(-551.42,-283.48,9.),Vector3(-545.28,-287.30,3.33),
			Vector3(-531.4,-287.95,3.72),Vector3(-670.1,-278.24,12.6),
			Vector3(-660.2,-278.94,5.4)]:
		var p := Vector2(bed.x,bed.y)
		_box(p,bed.z+.14,.72,2.04,2.91,EDGE_STONE)
		_hedge(p,bed.z,.65,2.91)
	for p: Vector2 in [Vector2(-749.,-256.),Vector2(-734.,-258.),
			Vector2(-597.,-264.4),
			Vector2(-573.,-258.),Vector2(-522.,-255.6),Vector2(-499.,-264.1)]:
		_palm(p,2.42,4.9+.018*absf(p.x+579.),p.x)


# Trees are kept as instances of the existing shaded mesh and included
# in both shadow passes. Remove the generated anchors on subsequent bakes.
const TREES := [
	# Western end of the park. Keep the axes of the three walkways
	# and the low exhibition pavilions open between groups of trees.
	Vector4(-688.8,-278.62,8.14,.78),Vector4(-705.93,-276.71,6.43,.81),
	Vector4(-714.,-276.43,8.96,.89),Vector4(-721.48,-276.92,7.43,.77),
	Vector4(-736.43,-275.78,7.88,.75),Vector4(-746.72,-275.16,9.08,.93),
	Vector4(-752.33,-275.91,6.79,.79),Vector4(-764.37,-276.32,8.21,.84),
	Vector4(-776.56,-274.62,7.61,.93),Vector4(-783.69,-273.42,7.68,.69),
	Vector4(-792.41,-263.63,8.71,.78),Vector4(-798.16,-274.41,8.14,.82),
	Vector4(-806.18,-270.2,7.86,.78),Vector4(-803.21,-261.54,8.77,.81),
	Vector4(-809.37,-256.86,7.81,.84),Vector4(-830.1,-277.61,9.06,.91),
	Vector4(-834.44,-269.98,8.1,.74),Vector4(-843.86,-283.32,7.38,.89),
	Vector4(-848.73,-278.08,9.72,.83),Vector4(-854.11,-289.05,8.6,.88),
	Vector4(-823.03,-302.8,7.73,.81),Vector4(-831.78,-308.74,8.71,.87),
	Vector4(-838.41,-312.05,8.32,.83),Vector4(-868.81,-298.77,8.73,.9),
	Vector4(-667.0,-279.18,7.85,1.01),Vector4(-659.03,-274.95,6.73,.95),
	Vector4(-650.12,-279.22,7.78,.89),Vector4(-677.86,-277.22,7.62,1.04),
	Vector4(-657.84,-259.67,7.3,.85),Vector4(-655.87,-264.6,6.91,.82),
	Vector4(-673.4,-261.89,6.9,.87),Vector4(-629.05,-258.4,9.5,.97),
	Vector4(-622.69,-265.2,7.8,.93),Vector4(-613.49,-258.27,9.8,.79),
	Vector4(-602.,-264.2,7.2,.73),Vector4(-564.9,-260.36,9.23,.9),
	Vector4(-557.66,-262.61,7.95,.92),Vector4(-546.5,-265.37,8.22,.73),
	Vector4(-557.44,-277.78,7.36,.74),Vector4(-543.12,-279.11,6.51,.79),
	Vector4(-614.1,-233.62,7.58,.81),Vector4(-603.1,-233.55,9.2,.93),
	Vector4(-575.8,-233.47,7.68,.85),Vector4(-546.15,-233.54,9.12,.79),
	Vector4(-511.68,-233.52,8.42,.79),Vector4(-489.2,-233.49,6.81,.84),
	Vector4(-481.06,-211.73,7.72,.89),Vector4(-509.1,-213.32,7.16,.86),
	Vector4(-516.15,-277.25,7.5,.68),Vector4(-525.3,-279.68,8.71,.67),
	Vector4(-505.6,-263.8,9.2,.7),Vector4(-500.12,-252.08,9.6,.91)
]


static func displaced(p: Vector3) -> bool:
	# Original verge tree stood on the road link to Sintra.
	if absf(p.x+537.)<.10 and absf(p.z+285.50)<.10:
		return true
	for t: Vector4 in TREES:
		if absf(p.x-t.x)<.02 and absf(p.z-t.y)<.02:
			return true
	return false


static func trees(field: TreeField) -> void:
	for j in TREES.size():
		var t: Vector4 = TREES[j]
		var axes := Basis(Vector3.UP,j*2.39).scaled_local(Vector3(t.w,1.,t.w*.89)*t.z)
		var foot := Vector3(t.x,1.94,t.y)
		for v: Vector3 in [axes.x,axes.y,axes.z,foot]:
			field.transforms.append_array([v.x,v.y,v.z])
		field.colors.append(Color(.872+.029*(j%4),.898+.037*(j%3),.768+.044*(j%2)))


# Unlike the race lane, the municipal road continues behind the tyre
# stacks. Carry it towards the actual bend of Amizade (41895759,
# 206824071, 751603558) and the east link around the gardens (138279949).
func _amaral_approach() -> void:
	var westbound: Array=[Vector2(-770.08,-289.95),Vector2(-772.42,-289.95),Vector2(-775.36,-288.76),
		Vector2(-798.81,-285.32),Vector2(-811.65,-285.56),Vector2(-822.36,-287.18),
		Vector2(-832.86,-290.65),Vector2(-845.77,-297.56),Vector2(-855.01,-304.5),Vector2(-861.36,-308.98)]
	_road(westbound,PackedFloat32Array([3.55,3.54,3.49,3.11,3.0,2.96,2.91,2.88,2.83,2.79]),5.91,false)
	var link: Array=[Vector2(-798.46,-239.08),Vector2(-805.5,-241.23),Vector2(-811.53,-245.44),
		Vector2(-815.97,-251.29),Vector2(-818.37,-258.21),Vector2(-818.51,-265.53),
		Vector2(-816.36,-272.52),Vector2(-812.15,-278.5),Vector2(-808.31,-280.62)]
	_road(link,PackedFloat32Array([2.68,2.71,2.74,2.78,2.81,2.86,2.91,2.93,2.97]),3.04,false)
	# Fill the verge only beyond the fence. Drop the stonework down to
	# meet the park paths and turn the access walk into the last crossing.
	# The first fence bay is also the main track shoulder. Stay
	# beyond its 0.85 m return before tapering onto the park walk.
	var path: Array=[Vector2(-634.15,-289.53),Vector2(-641.5,-289.41)]
	var level:=PackedFloat32Array([3.64,3.696])
	for row: Vector4 in LisboaRunoff.sections():
		path.append(Vector2(row.x,row.y+.43))
		level.append(row.w+.11)
	path.append(Vector2(-790.41,-279.11))
	level.append(3.3)
	_strip(path,level,-.21,2.32,PAVERS,1.95)
	_strip(path,level,2.32,2.59,EDGE_STONE,1.95)
	# A short access walk and low ledges on the city side.
	for x: float in [-697.,-728.,-757.6]:
		var a:=Vector2(x,-281.11-(x+750.)*.028)
		var b:=Vector2(x,-269.32)
		_strip([a,b],PackedFloat32Array([3.63,WALK]),-1.08,1.08,EDGE_STONE,.96)
	for x: float in [-684.,-711.,-741.6,-769.8,-789.]:
		var p:=Vector2(x,-279.33-(x+750.)*.031)
		_box(p,14.14,.82,2.04,3.69,EDGE_STONE)
		_hedge(p,14.,.68,3.69)
	# The shelter on the north side of the next street is way 572077913.
	var a:=Vector2(-805.63,-302.04)
	var b:=Vector2(-795.77,-300.26)
	var u:=a.direction_to(b)
	var n:=Vector2(-u.y,u.x)
	_beam(a+n*2.36,b+n*2.36,2.34,2.34,6.1,.95,PAVERS)
	_beam(a+n*2.36,b+n*2.36,6.48,6.48,4.73,.25,METAL)
	_beam(a+n*2.36,b+n*2.36,6.73,6.73,4.42,.08,LIMESTONE)
	for i in 4:
		var foot:=a.lerp(b,(i+.22)/3.44)+n*1.01
		_post(foot,3.28,6.5,.094,IRON)
		_beam(foot,foot+n*3.36,6.32,6.41,.105,.132,IRON)
	_lamp(a+n*3.,b+n*3.,6.29,6.29,.16,.069)
	for i in 2:
		var p:=a+u*(2.48+4.92*i)+n*1.8
		_beam(p-u*1.66,p+u*1.66,3.67,3.67,.58,.114,CLAY)
		for side: float in [-1.,1.]:
			_post(p+side*u,3.29,3.68,.083,IRON)
	# Road lamps have separate, downward-facing luminaires. The street
	# field, hotel and wet asphalt consume the same light survey.
	for loc: Vector2 in [Vector2(-683.81,-283.82),Vector2(-714.7,-282.93),
			Vector2(-745.26,-281.66),Vector2(-776.14,-279.5),Vector2(-808.,-294.15),Vector2(-831.2,-299.83)]:
		var base:=3.2 if loc.x> -787. else 2.5
		var reach:=Vector2(.1,-1. if loc.y> -290. else 1.)
		_post(loc,base-.4,base+1.43,.123,IRON)
		_post(loc,base+1.43,base+8.75,.072,METAL)
		_beam(loc,loc+reach*2.45,base+8.6,base+9.24,.094,.099,METAL)
		_beam(loc+reach*2.28,loc+reach*3.42,base+9.21,base+9.21,.405,.159,IRON)
		_lamp(loc+reach*2.39,loc+reach*3.32,base+9.139,base+9.139,.342,.069)
