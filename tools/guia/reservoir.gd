extends RefCounted
## Streets off the racing surface at Cacilhas. Plan coordinates simplified
## from OpenStreetMap contributors (ODbL), in the web/guia.json metre grid.
## Way IDs below are ordered along each path. Y values are fitted, not surveyed.
## Unlike the live circuit these are scenery and have no vehicle collision.

# Road descending to the Bosco roundabout, below the flats. 447129561.
const SOLO := [
	Vector3(617.91,15.84,-1231.98),
	Vector3(615.14,15.11,-1237.06),
	Vector3(609.56,14.47,-1241.7),
	Vector3(603.63,13.82,-1245.86),
	Vector3(597.37,13.18,-1249.52),
	Vector3(590.83,12.53,-1252.65),
	Vector3(557.88,9.4,-1264.81),
]

# Outer loop and its approach. 661165510, 812849446, 704922244, 139012858, 317670559.
const BOSCO := [
	Vector3(558.7,9.6,-1277.12),
	Vector3(575.89,10.83,-1272.75),
	Vector3(594.27,12.2,-1265.97),
	Vector3(619.18,14.05,-1256.71),
	Vector3(622.12,14.86,-1254.33),
]

const OUT := [
	Vector3(638.73,15.06,-1249.0),
	Vector3(642.68,15.17,-1246.73),
	Vector3(646.44,15.29,-1244.14),
	Vector3(649.97,15.41,-1241.25),
	Vector3(653.24,15.53,-1238.09),
	Vector3(678.52,16.52,-1209.01),
	Vector3(681.23,16.63,-1205.35),
	Vector3(683.61,16.75,-1201.48),
	Vector3(685.67,16.87,-1197.42),
	Vector3(687.38,16.98,-1193.21),
	Vector3(688.73,17.1,-1188.88),
	Vector3(689.73,16.83,-1184.43),
	Vector3(690.34,16.56,-1179.94),
	Vector3(690.59,16.3,-1175.41),
	Vector3(690.44,16.03,-1170.87),
	Vector3(689.96,15.76,-1166.36),
	Vector3(677.51,11.35,-1092.62),
	Vector3(673.17,10.44,-1066.96),
	Vector3(667.77,9.81,-1049.89),
	Vector3(658.59,9.05,-1030.09),
]

# Low two-way road, under the circuit and the two slip roads. 1037733904, 754969007, 544056419, 1064549423.
const LOW := [
	Vector3(573.37,9.2,-1266.4),
	Vector3(602.98,9.83,-1255.49),
	Vector3(608.32,9.95,-1252.86),
	Vector3(613.58,10.07,-1250.13),
	Vector3(618.72,10.19,-1247.18),
	Vector3(623.73,10.19,-1244.03),
	Vector3(628.61,10.19,-1240.67),
	Vector3(633.34,10.19,-1237.11),
	Vector3(637.93,10.14,-1233.35),
	Vector3(642.35,10.09,-1229.41),
	Vector3(646.6,10.04,-1225.29),
	Vector3(660.19,9.88,-1210.98),
	Vector3(664.52,9.82,-1205.5),
	Vector3(668.39,9.76,-1199.68),
	Vector3(671.76,9.7,-1193.57),
	Vector3(674.59,9.65,-1187.2),
	Vector3(676.89,9.59,-1180.62),
	Vector3(678.62,9.53,-1173.87),
	Vector3(679.78,9.47,-1166.99),
	Vector3(680.36,9.41,-1160.05),
	Vector3(680.36,9.36,-1153.09),
	Vector3(679.76,9.3,-1146.16),
	Vector3(666.85,8.65,-1069.55),
	Vector3(661.95,8.5,-1051.82),
	Vector3(658.59,9.05,-1030.09),
]

# Upper slip towards Cacilhas. 404242725, 183803718, 183803712, 1041474779.
const INNER := [
	Vector3(652.72,9.47,-1032.83),
	Vector3(661.81,12.21,-1080.13),
	Vector3(673.85,16.9,-1150.65),
	Vector3(673.89,17.19,-1155.08),
	Vector3(672.89,17.48,-1159.39),
	Vector3(670.9,17.77,-1163.36),
	Vector3(668.05,18.06,-1166.76),
	Vector3(666.44,18.2,-1168.09),
	Vector3(662.29,18.34,-1168.56),
	Vector3(657.42,18.59,-1167.94),
	Vector3(652.88,18.85,-1166.09),
	Vector3(650.61,19.5,-1163.12),
]

# Reverse connection. 1041474780, 754969006.
const FORK := [
	Vector3(666.44,18.2,-1168.09),
	Vector3(662.06,18.18,-1169.51),
	Vector3(657.89,18.16,-1172.13),
	Vector3(654.54,18.14,-1175.72),
	Vector3(648.95,18.74,-1189.2),
	Vector3(643.71,17.94,-1201.7),
]

# Loop back over the sunken road. 391616075.
const TURN := [
	Vector3(688.73,17.1,-1188.88),
	Vector3(688.75,17.24,-1184.44),
	Vector3(687.75,17.38,-1180.13),
	Vector3(685.76,17.51,-1176.19),
	Vector3(682.9,17.65,-1172.82),
	Vector3(679.34,17.79,-1170.2),
	Vector3(675.25,17.92,-1168.49),
	Vector3(670.87,18.06,-1167.78),
	Vector3(666.44,18.2,-1168.09),
]

# Narrow path above the slip road. 544341873.
const WALK := [
	Vector3(632.8,20.05,-1004.66),
	Vector3(632.33,19.88,-1014.9),
	Vector3(634.16,19.78,-1020.88),
	Vector3(638.11,19.67,-1026.25),
	Vector3(641.89,19.57,-1030.81),
	Vector3(644.04,19.48,-1036.33),
	Vector3(644.25,19.37,-1042.84),
	Vector3(643.5,19.27,-1049.06),
	Vector3(644.85,19.16,-1055.16),
	Vector3(648.15,19.06,-1060.47),
	Vector3(650.65,18.97,-1065.86),
	Vector3(655.23,18.3,-1106.44),
	Vector3(656.84,17.88,-1131.8),
]

# Side street between the school and the Pearl complex. 307136525.
const POST := [
	Vector3(642.58,9.6,-1444.46),
	Vector3(648.31,10.21,-1438.01),
	Vector3(718.63,17.68,-1358.8),
	Vector3(724.12,18.4,-1354.64),
	Vector3(734.63,19.06,-1349.25),
]


static func near_corridor(p: Vector2, line: Array, radius: float) -> bool:
	for i in range(1,line.size()):
		var a: Vector3 = line[i-1]
		var b: Vector3 = line[i]
		var q := Geometry2D.get_closest_point_to_segment(p,Vector2(a.x,a.z),Vector2(b.x,b.z))
		if p.distance_squared_to(q) < radius*radius:
			return true
	return false


static func grade(p: Vector2, previous: float) -> float:
	# Lower the coarse ground only along the ramps. The race road has
	# its own vertical profile, including the underpass at Cacilhas.
	var y := previous
	for line: Array in [SOLO, BOSCO, LOW, INNER, OUT, FORK, WALK, POST]:
		var margin := 8.5 if line == LOW else 4.3 if line == WALK else 6.75
		for i in range(1,line.size()):
			var a: Vector3 = line[i-1]
			var b: Vector3 = line[i]
			var s := Vector2(a.x,a.z)
			var t := Vector2(b.x,b.z)
			var q := Geometry2D.get_closest_point_to_segment(p,s,t)
			if p.distance_squared_to(q) > 576.:
				continue
			var h := lerpf(a.y,b.y,s.distance_to(q)/s.distance_to(t))
			y = minf(y,h-.48+maxf(p.distance_to(q)-margin,0.)*.84)
	return y
