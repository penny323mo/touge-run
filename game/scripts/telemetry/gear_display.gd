class_name GearDisplay
extends RefCounted
## Display-only gear / RPM derived from road speed (5-speed). It does NOT affect acceleration yet;
## a real EngineModel + gearbox is M1/P2 scope. Pure function => unit testable.

const TOP_KMH: Array[float] = [0.0, 48.0, 78.0, 108.0, 136.0, 175.0]
const IDLE_RPM := 900.0
const SHIFT_RPM := 7600.0
const REDLINE_RPM := 8000.0
const MAX_RPM := 9000.0


static func gear_for(speed_kmh: float) -> int:
	for g in range(1, TOP_KMH.size()):
		if speed_kmh < TOP_KMH[g]:
			return g
	return TOP_KMH.size() - 1


static func rpm_for(speed_kmh: float, reverse: bool = false) -> float:
	if reverse:
		return IDLE_RPM + clampf(speed_kmh / 25.0, 0.0, 1.0) * 3500.0
	var g := gear_for(speed_kmh)
	var lo := TOP_KMH[g - 1]
	var hi := TOP_KMH[g]
	var base := IDLE_RPM if g == 1 else 4300.0   # revs drop to ~4300 after each upshift
	return clampf(lerpf(base, SHIFT_RPM, (speed_kmh - lo) / (hi - lo)), IDLE_RPM, REDLINE_RPM)
