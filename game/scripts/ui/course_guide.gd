class_name CourseGuide
extends RefCounted
## Places beside the minimap. Distances mark the entry to a neighbourhood
## on the forward survey, never the start of a braking zone or a timing gate.
## Source mapping and spot checks in docs/specs/hong-kong/SPECIAL_ROUTES.md.

const ROUTES := {
	"TRK-15": [
		[0, "Grandstand"],
		[180, "Reservoir Bend"],
		[370, "Outer Harbour"],
		[900, "Mandarin Bend"],
		[1160, "Av. da Amizade"],
		[1690, "Lisboa Bend"],
		[1950, "S. Francisco Hill"],
		[2450, "Maternity Bend"],
		[2780, "Guia Esses"],
		[4050, "Dona Maria Bend"],
		[4495, "Melco Hairpin"],
		[4690, "Fisherman's St"],
		[5150, "Fisherman's Bend"],
		[5690, "R Bend"],
		[5900, "Pit Straight"],
	],
	"TRK-16": [
		[0, "Salisbury Rd"],
		[225, "Underpass"],
		[354, "TST East Seafront"],
		[974, "Science Museum Rd"],
		[1407, "Cheong Wan Rd"],
		[1522, "Chatham Rd South"],
		[1890, "Cameron Rd"],
		[2120, "Carnarvon Rd"],
		[2362, "Nathan Rd"],
	],
	"TRK-17": [
		[0, "Tsuen Wan"],
		[927, "Kwong Pan Tin"],
		[1773, "Tso Kung Tam"],
		[2829, "Tai Kiu Tsuen"],
		[4021, "Chuen Lung"],
		[4979, "San Hoi Tin Tsuen"],
		[6163, "Tai Mo Shan Jct"],
		[6435, "Twisk Crest"],
		[7220, "Hero Pavilion"],
		[8077, "Tai Lui Stream"],
		[9367, "Shek Kong Bends"],
		[10761, "Shek Kong"],
	],
	"TRK-18": [
		[0, "Shibakoen"],
		[1445, "Ichinohashi JCT"],
		[2190, "Iikura"],
		[2650, "Tanimachi JCT"],
		[3600, "Kasumigaseki"],
		[4650, "Miyakezaka JCT"],
		[6010, "Daikancho"],
		[6900, "Takebashi JCT"],
		[7650, "Kandabashi"],
		[8550, "Nihonbashi"],
		[9160, "Edobashi JCT"],
		[9780, "Takaracho"],
		[10400, "Ginza"],
		[11970, "Shiodome"],
		[12620, "Hamazakibashi JCT"],
	],
}

var current := ""
var upcoming := ""
var target_m := 0.0
var metres := 0
var distance_text := ""
var labels := PackedStringArray()
var _starts := PackedFloat64Array()
var _length := 0.0
var _reverse := false
var _finish := ""


static func for_course(id: String, length_m: float, reverse: bool) -> CourseGuide:
	if not ROUTES.has(id):
		return null
	var guide := CourseGuide.new()
	guide._length = length_m
	guide._reverse = reverse
	guide._finish = Loc.t("Finish line")
	for row: Array in ROUTES[id]:
		guide._starts.append(row[0])
		guide.labels.append(Loc.t(row[1]))
	return guide


## Use metres on the actual race path. The timed lap of a circuit extends
## slightly past survey zero. Once in the last neighbourhood the flag is
## always the next target, even in those final metres on the grid.
func seek(at: float, finish_m: float) -> void:
	var station := _length - at if _reverse else at
	var crossing_zero := at == 0.0 and _reverse and finish_m > _length
	if finish_m > _length and (at >= _length or crossing_zero):
		station = fposmod(station, _length)
	var i := maxi(0, _starts.bsearch(station, false) - 1)
	current = labels[i]
	var j := i - 1 if _reverse else i + 1
	target_m = finish_m
	upcoming = _finish
	if crossing_zero:
		target_m = 0.0
		upcoming = labels[-1]
	elif at < _length and j >= 0 and j < labels.size():
		var edge := _length - _starts[i] if _reverse else _starts[j]
		if edge < finish_m:
			target_m = edge
			upcoming = labels[j]
	var bucket := maxi(1, ceili((target_m - at) * 0.1)) * 10
	if metres != bucket:
		metres = bucket
		distance_text = "%d m" % metres


func snapshot() -> Dictionary:
	return {"current": current, "next": upcoming, "metres": metres, "target_m": snappedf(target_m, .01)}
