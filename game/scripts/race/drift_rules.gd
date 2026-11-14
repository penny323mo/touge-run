class_name DriftRules
extends RefCounted
## Drift attack: one run of the course, scored on drift points (DriftScore), against a time limit
## so that crawling or weaving up and down the road does not pay. Targets come from the course's
## pace lap. Pure (unit tested).

const TIME_FACTOR := 1.6          ## time limit = pace lap x this (sliding is slower than a tidy lap)
const FALLBACK_LIMIT_S := 240.0   ## course without a baked pace lap
const RATES := [0.0, 12.0, 24.0, 40.0]   ## points per second of pace lap for NONE / BRONZE / SILVER / GOLD
const LOW_S := 10.0               ## HUD warning below this


static func limit_s(pace_ms: int) -> float:
	return pace_ms / 1000.0 * TIME_FACTOR if pace_ms > 0 else FALLBACK_LIMIT_S


## Points needed for `rank` (Medals.Rank), rounded to 50; 0 for NONE or an unknown pace.
static func target(rank: int, pace_ms: int) -> int:
	if pace_ms <= 0 or rank <= Medals.Rank.NONE or rank > Medals.Rank.GOLD:
		return 0
	return maxi(50, int(round(pace_ms / 1000.0 * float(RATES[rank]) / 50.0)) * 50)


static func rank_for(points: int, pace_ms: int) -> int:
	if pace_ms <= 0:
		return Medals.Rank.NONE
	for r: int in [Medals.Rank.GOLD, Medals.Rank.SILVER, Medals.Rank.BRONZE]:
		if points >= target(r, pace_ms):
			return r
	return Medals.Rank.NONE


## The target the HUD shows while driving: the next medal up, or gold once it is reached.
static func goal(points: int, pace_ms: int) -> int:
	return target(mini(rank_for(points, pace_ms) + 1, Medals.Rank.GOLD), pace_ms)
