class_name Trk01
extends RefCounted
## TRK-01 夜霧山道 (Night-Mist Pass) — original fictional downhill. Centreline definition only.
## Difficulty ramps per Master Plan §6.5: gentle -> normal -> S -> hairpin -> fast compound.

const TRACK_ID := "TRK-01"
const DISPLAY_NAME := "Night-Mist Pass"
const ROAD_WIDTH := 7.0
const VERSION := 1

const SEGMENTS: Array = [
	["S", 140.0, -0.01],        # start straight: learn throttle/brake
	["R", 90.0, 35.0, -0.03],   # 1 gentle right
	["S", 70.0, -0.04],
	["L", 60.0, 55.0, -0.05],   # 2 normal left
	["S", 60.0, -0.05],
	["R", 45.0, 65.0, -0.06],   # 3 normal right
	["S", 40.0, -0.06],
	["L", 38.0, 50.0, -0.06],   # 4-5 first S
	["R", 38.0, 55.0, -0.06],
	["S", 120.0, -0.07],
	["R", 15.0, 180.0, -0.05],  # 6 hairpin 1
	["S", 85.0, -0.08],
	["L", 15.0, 180.0, -0.05],  # 7 hairpin 2
	["S", 130.0, -0.08],
	["R", 50.0, 60.0, -0.06],   # 8 right
	["S", 50.0, -0.06],
	["L", 32.0, 60.0, -0.06],   # 9-10 second S
	["R", 32.0, 70.0, -0.06],
	["S", 250.0, -0.05],        # long straight
	["L", 17.0, 175.0, -0.05],  # 11 hairpin 3
	["S", 80.0, -0.07],
	["R", 70.0, 50.0, -0.05],   # 12-13 fast compound right (tightens)
	["R", 34.0, 60.0, -0.05],
	["S", 60.0, -0.04],
	["L", 55.0, 45.0, -0.03],   # 14 left
	["S", 170.0, -0.01],        # finish straight
]


static func build() -> TrackPath:
	return TrackPath.from_segments(SEGMENTS, Vector3(0, 120, 0), 0.0)
