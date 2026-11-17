class_name NetResult
extends RefCounted
## Online result rule (pure). Each player's time comes from its own race clock; both clocks start at
## the same GO (PLAYER 1 waits one message delay before its countdown). A player who crosses first
## waits `grace` seconds for a finish that may already be on its way, then shows the win; a finish
## message that only arrives later than that can still change the result (a "flip").

## Seconds to wait after one's own finish before calling it a win: two message delays and a margin.
static func grace(latency: float) -> float:
	return clampf(latency * 2.0 + 0.25, 0.25, 0.9)


## What the card shows `since` seconds after the own finish. their_s < 0: not heard yet.
## Returns {"state": "wait" | "win" | "lose" | "draw", "gap": seconds or -1 (unknown yet)}.
static func shown(mine_s: float, their_s: float, since: float, latency: float) -> Dictionary:
	if their_s >= 0.0:
		if absf(their_s - mine_s) < 0.0005:                # the same to the millisecond
			return {"state": "draw", "gap": 0.0}
		return {"state": "win" if mine_s < their_s else "lose", "gap": absf(their_s - mine_s)}
	if since < grace(latency):
		return {"state": "wait", "gap": -1.0}
	return {"state": "win", "gap": -1.0}
