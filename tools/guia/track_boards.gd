extends "res://tools/guia/street_mesh.gd"
## The five sightings are on the fixed, forward survey. These are prints on
## the lower part of the catch fence, not replacements for the wire or rail.
const PAPER := Color("fcf8ea")
const MIDNIGHT := Color("142338")
const COCOA := Color("66452b")
const OCHRE := Color("ad7721")
const CITRUS := Color("ffd144")
const TANGERINE := Color("ed8e1a")
const VERMILION := Color("c52b31")
const LAPIS := Color("174eb6")
const SURF := Color("00b8bc")
const STAPLE := Color("a5aaaf")
const FACE := .112
var route: Array
var templates := {}
var anchors := PackedVector3Array()
var normals := PackedVector3Array()
var height: float


func build(cells: Dictionary,road: Array) -> void:
	route=road
	# Each mark spans two four-metre fence bays. Leave the grid signal
	# and bridge uprights open, and keep the grandstand side transparent.
	_begin(cells,0)
	for s: int in [0,8,16,24,32,40,48,56,80,88,96,104,112,136,144,152]:
		_sheet(s,-1.,.88,.84,PAPER)
		_litoral(OCHRE)
	# Right of the braking straight. The service opening and both
	# recovery vehicles are beyond the last of these short groups.
	_begin(cells,1)
	for s: int in [1704,1712,1720,1744,1752,1760,1776,1784,1792]:
		_sheet(s,1.,.98,1.06,CITRUS if s<1776 else TANGERINE)
		if s<1776:
			_spark()
		else:
			_event(s==1784)
	# Beyond the corner and red/white impact wall. The first dark drop
	# is deeper than the two orange cloths, all clear of the footbridge.
	_sheet(1872,-1.,1.21,1.31,COCOA)
	_band(.76,1.,CITRUS)
	_litoral(PAPER,.39,.47)
	_word("GUIA CUP",.5,.875,.44,.154,COCOA,.009,900)
	for s: int in [1880,1888,1896]:
		_sheet(s,-1.,1.39,.93,TANGERINE)
		_event(s==1888)
	# The uphill signs are in pairs on the tree side. No prints on the
	# stone wall, the school lettering, or the following hillside lanes.
	_begin(cells,2)
	for s: int in [2056,2080]:
		_sheet(s,1.,1.02,1.03,VERMILION)
		_sail()
		_sheet(s+8,1.,1.02,1.03,LAPIS)
		_wave()
	# The outer hairpin fence has three high boards above the cushions.
	# The low divider between the two arms stays completely untouched.
	_begin(cells,3)
	_sheet(4612,-1.,1.62,1.19,LAPIS)
	_wave()
	_sheet(4620,-1.,1.62,1.19,OCHRE)
	_litoral(PAPER)
	_sheet(4628,-1.,1.62,1.19,PAPER)
	_spark()


func _begin(cells: Dictionary,id: int) -> void:
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	cells[Vector2i(106,id)]=st


# Artwork coordinates run from left to right as viewed FROM the circuit.
# Use the surveyed widths and levels, not a flat billboard on the chord
# of the hairpin. The wire is 160 mm outside the nominal crash wall.
func _sheet(s: int,side: float,low: float,h: float,base: Color) -> void:
	anchors.clear()
	normals.clear()
	height=h
	for i in 5:
		var index := (s>>1)+(i if side<0. else 4-i)
		var row: Array = route[index]
		var outward := Vector3(cos(row[4]),0.,-sin(row[4]))*side
		var p := Vector3(row[0],row[1]+low,row[2])
		var verge:=LisboaRunoff.hotel_verge(index) if side<0. else 0.
		anchors.append(p+outward*(row[3]+verge+FACE))
		normals.append(-outward)
	for i in 4:
		var x := maxf(.005,i*.25)
		var z := minf(.995,(i+1)*.25)
		_quad(_at(x,0.),_at(x,1.),_at(z,1.),_at(z,0.),base)
		_quad(_at(z,0.,-.025),_at(z,1.,-.025),_at(x,1.,-.025),_at(x,0.,-.025),base.darkened(.25))
		for y: float in [0.,1.]:
			_quad(_at(x,y),_at(z,y),_at(z,y,-.025),_at(x,y,-.025),STAPLE)
	for x: float in [.005,.995]:
		_quad(_at(x,0.),_at(x,1.),_at(x,1.,-.025),_at(x,0.,-.025),STAPLE)
	# Small straps pass around the three supporting posts, including the
	# one in the middle of the print. Only the folded tips cross the hem.
	for x: float in [.006,.5,.994]:
		for y: float in [.035,.965]:
			writer._tube(st,_at(x,y,.009),_at(x,y,-.115),.027,STAPLE)


func _at(x: float,y: float,relief := 0.) -> Vector3:
	var t := x*4.
	var i := clampi(floori(t),0,3)
	return anchors[i].lerp(anchors[i+1],t-i)+Vector3.UP*y*height+normals[i].lerp(normals[i+1],t-i)*relief


func _band(lo: float,hi: float,paint: Color) -> void:
	for i in 4:
		var x := maxf(.006,i*.25)
		var z := minf(.994,(i+1)*.25)
		_quad(_at(x,lo,.015),_at(x,hi,.015),_at(z,hi,.015),_at(z,lo,.015),paint)


# Cache only the planar letter outlines. The final vertices and normals
# follow each physical fence segment, even on the descending return lane.
func _word(text: String,x: float,y: float,w: float,h: float,paint: Color,lean := 0.,weight := 850) -> void:
	var key := text+str(weight)
	if not templates.has(key):
		var ink := SurfaceTool.new()
		ink.begin(Mesh.PRIMITIVE_TRIANGLES)
		writer._letter(ink,Vector2.ZERO,Vector2.DOWN,0.,0.,text,PAPER,1.,1.,weight)
		if writer.failed:
			return
		var pts: PackedVector3Array = ink.commit_to_arrays()[Mesh.ARRAY_VERTEX]
		var bounds := AABB(pts[0],Vector3.ZERO)
		for p in pts:
			bounds=bounds.expand(p)
		var glyphs := PackedVector2Array()
		for p in pts:
			var q := p-bounds.get_center()
			glyphs.append(Vector2(q.x/bounds.size.x,q.y/bounds.size.y))
		templates[key]=glyphs
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	for p: Vector2 in templates[key]:
		var u := x+w*p.x+lean*p.y
		_vertex(u,y+h*p.y,.031)


func _vertex(x: float,y: float,d: float) -> void:
	assert(x>.005 and x<.995 and y>=0. and y<=1.)
	var i := clampi(floori(x*4.),0,3)
	st.set_normal(normals[i].lerp(normals[i+1],x*4.-i).normalized())
	st.add_vertex(_at(x,y,d))


func _shape(points: Array,paint: Color,d := .024) -> void:
	var outline := PackedVector2Array()
	for i in range(0,points.size(),2):
		outline.append(Vector2(points[i],points[i+1]))
	var tris := Geometry2D.triangulate_polygon(outline)
	assert(tris.size()==(outline.size()-2)*3)
	tris.reverse()
	st.set_color(paint)
	st.set_uv(Vector2.ZERO)
	for i in tris:
		_vertex(outline[i].x,outline[i].y,d)


# Litoral's three gilded petals rise from the two sides of an open shell.
func _litoral(ink: Color,y := .5,h := .6) -> void:
	var a := y-.52*h
	_shape([.07,y+.33*h,.128,y+.18*h,.15,a,.103,y-.23*h],ink)
	_shape([.119,y+.34*h,.154,y+.74*h,.188,y+.34*h,.154,y-.29*h],ink)
	_shape([.16,a,.184,y+.18*h,.241,y+.33*h,.208,y-.23*h],ink)
	_shape([.092,a,.216,a,.201,a-.11*h,.107,a-.11*h],ink)
	_word("L I T O R A L",.588,y,.60,h,ink,0.,740)


# A red fork of light, a graphite wordmark and a warm racing underline.
func _spark() -> void:
	_shape([.064,.45,.18,.89,.236,.89,.168,.59,.226,.59,.091,.08,.135,.43],VERMILION)
	_shape([.265,.05,.867,.05,.896,.117,.322,.117],VERMILION)
	_word("FAÍSCA",.596,.542,.59,.683,MIDNIGHT,.032,940)


# Tapering checkers open out of the ends of the orange fabric.
func _event(local: bool) -> void:
	for side: float in [-1.,1.]:
		for i in 3:
			for j in 4:
				if (i+j)%2:
					continue
				var x := .5+side*(.283+j*.041+i*.012)
				var y := .143+i*.238
				var dx := side*.041
				var slant := side*.012
				_shape([x,y,x+dx,y,x+dx+slant,y+.238,x+slant,y+.238],MIDNIGHT)
	if local:
		_word("澳 門 GT 盃",.5,.5,.48,.65,MIDNIGHT,.014,850)
	else:
		_word("GUIA CUP",.5,.505,.493,.565,MIDNIGHT,.026,920)


func _sail() -> void:
	_shape([.089,.31,.194,.91,.168,.31],PAPER)
	_shape([.187,.31,.208,.76,.242,.31],CITRUS)
	_shape([.073,.24,.26,.24,.216,.106,.115,.106],PAPER)
	_word("VELA",.61,.5,.544,.64,PAPER,.017,780)


func _wave() -> void:
	for i in 2:
		var y := .315+i*.33
		_shape([.052,y-.088,.128,y+.174,.19,y+.045,.266,y+.183,.199,y-.122,.13,y+.011],SURF if i==0 else PAPER)
	_band(.024,.085,SURF)
	_word("MARÉ",.607,.526,.56,.592,PAPER,.033,920)
