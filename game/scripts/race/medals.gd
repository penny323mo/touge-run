class_name Medals
extends RefCounted
## Medal targets per course, derived from the baked pace-car lap (game/resources/ghosts/).
## GOLD = beat the pace car, SILVER = within 8 %, BRONZE = within 20 %.

enum Rank { NONE, BRONZE, SILVER, GOLD }

const SILVER_FACTOR := 1.08
const BRONZE_FACTOR := 1.20
const NAMES := ["", "BRONZE", "SILVER", "GOLD"]
const COLORS := [Color(1, 1, 1, 0.5), Color(0.8, 0.5, 0.25), Color(0.78, 0.8, 0.85), Color(1.0, 0.82, 0.2)]


## Target time (ms) to earn `rank` on a course whose pace lap is `pace_ms`; 0 if unknown.
static func target_ms(rank: int, pace_ms: int) -> int:
	if pace_ms <= 0:
		return 0
	match rank:
		Rank.GOLD: return pace_ms
		Rank.SILVER: return int(round(pace_ms * SILVER_FACTOR))
		Rank.BRONZE: return int(round(pace_ms * BRONZE_FACTOR))
	return 0


static func rank_for(time_ms: int, pace_ms: int) -> int:
	if time_ms <= 0 or pace_ms <= 0:
		return Rank.NONE
	for r: int in [Rank.GOLD, Rank.SILVER, Rank.BRONZE]:
		if time_ms <= target_ms(r, pace_ms):
			return r
	return Rank.NONE


## The next medal up from `rank`, or NONE when already gold.
static func next_rank(rank: int) -> int:
	return rank + 1 if rank < Rank.GOLD else Rank.NONE


## The next medal is based on the strongest run. The gap is what the
## player must change about *this* lap, including any time penalties.
static func next_goal(ms: int, previous_ms: int, pace: int) -> Dictionary:
	if ms <= 0:
		return {}
	var best := mini(ms, previous_ms) if previous_ms > 0 else ms
	var rank := next_rank(rank_for(best, pace)) if pace > 0 else Rank.NONE
	var target := target_ms(rank, pace) if rank > 0 else previous_ms
	if target <= 0:
		return {}
	return {"rank": rank, "target": target, "gap": ms - target}


## True when a run of `new_ms` earns a better medal than the previous best `prev_ms` did (0 = no previous run).
static func upgraded(prev_ms: int, new_ms: int, pace_ms: int) -> bool:
	return rank_for(new_ms, pace_ms) > rank_for(prev_ms, pace_ms)


## Size factor of the medal badge on the results card, `age` seconds after the card appears:
## hidden for a beat, pops past full size, settles at 1.
static func pop_scale(age: float) -> float:
	var t := (age - 0.35) / 0.45
	if t <= 0.0:
		return 0.0
	if t >= 1.0:
		return 1.0
	return 1.0 + 0.45 * sin(t * PI) * (1.0 - t) - pow(1.0 - t, 3.0)


## Pace lap for a run key ("TRK-01", "TRK-01-REV"); 0 when no pace run is baked.
static func pace_ms(run_key: String) -> int:
	var path := "res://game/resources/ghosts/%s.res" % run_key.to_lower()
	if not ResourceLoader.exists(path):
		return 0
	return (load(path) as GhostData).time_ms
