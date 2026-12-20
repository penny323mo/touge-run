class_name SeriesEmblem
extends RefCounted
## One vector crest at two scales. The three cuts at its base stand for the
## three roads on the card. Keep the silhouette readable on the small board.

const SKY := [Color("97c5ff"), Color("ff9359"), Color("59ead2")]
const ENAMEL := Color("112033")
const GOLD := Color("ffc35b")
const RIM := Color("fff1c0")


static func draw(canvas: Control, centre: Vector2, group: int, radius: float) -> void:
	if radius < 1.0:
		return
	var line := PackedVector2Array([Vector2(-86, -66), Vector2(0, -96), Vector2(86, -66),
		Vector2(80, 21), Vector2(54, 65), Vector2(0, 94), Vector2(-54, 65), Vector2(-80, 21)])
	var closed := line.duplicate()
	closed.append(line[0])
	var tint: Color = SKY[group]
	var unit := radius / 96.0
	canvas.draw_set_transform(centre, 0.0, Vector2.ONE * unit)
	canvas.draw_colored_polygon(line, ENAMEL)
	canvas.draw_polyline(closed, GOLD, 8, true)
	if radius > 40.0:
		canvas.draw_polyline(PackedVector2Array([line[7], line[0], line[1], line[2]]), RIM, 4, true)
		canvas.draw_set_transform(centre, 0.0, Vector2.ONE * unit * 0.88)
		canvas.draw_polyline(closed, Color("886741"), 2.5, true)
		canvas.draw_set_transform(centre, 0.0, Vector2.ONE * unit)
	canvas.draw_circle(Vector2(26, -34), 23.0, GOLD, true, -1, true)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-66, 6), Vector2(-39, -28),
		Vector2(-27, -16), Vector2(-6, -53), Vector2(26, -8), Vector2(44, -28),
		Vector2(66, 6)]), tint)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-41, 6), Vector2(-6, -53),
		Vector2(22, -13), Vector2(4, -24), Vector2(0, -15), Vector2(-8, -24)]), RIM)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-46, 45), Vector2(7, 23),
		Vector2(-9, 16), Vector2(8, 5), Vector2(16, 5), Vector2(1, 15), Vector2(27, 24),
		Vector2(-15, 45)]), RIM)
	for i in 3:
		var x := (i - 1) * 15
		canvas.draw_line(Vector2(x - 3, 68), Vector2(x + 3, 55), GOLD, 8, true)
	canvas.draw_set_transform(Vector2.ZERO)
