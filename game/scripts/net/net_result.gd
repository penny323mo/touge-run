class_name NetResult
extends RefCounted
## Online result rule (pure). Each player's time is the wall-clock time from the shared GO to the line.
## The result is only ever shown once it is certain (review 2026-11-18: with a 1.5 s message delay the
## card used to say WIN and then turn to LOSE):
##  - the other player's finish time has arrived: compare the two times;
##  - or a position report has arrived that was SENT after this player crossed the line (arrival time
##    minus the message delay) and shows the other car still short of it: it cannot have finished first.
## Until then the card waits ("checking the other car...") behind the FINISH banner.

const SAFETY_S := 0.08      ## clock alignment margin (measured ~0.02 s between two browsers)


## What the card shows. their_s < 0: their finish not heard yet. behind_after_s: the latest
## "still short of the line" report's send time, in seconds after this player's finish (-INF if none).
## Returns {"state": "wait" | "win" | "lose" | "draw", "gap": seconds or -1 (not known yet)}.
static func shown(mine_s: float, their_s: float, behind_after_s: float = -INF) -> Dictionary:
	if their_s >= 0.0:
		if absf(their_s - mine_s) < 0.0005:                # the same to the millisecond
			return {"state": "draw", "gap": 0.0}
		return {"state": "win" if mine_s < their_s else "lose", "gap": absf(their_s - mine_s)}
	if behind_after_s > SAFETY_S:
		return {"state": "win", "gap": -1.0}
	return {"state": "wait", "gap": -1.0}
