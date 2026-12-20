class_name DriftScore
extends RefCounted
## Drift chain scoring (pure logic). While the car slides at speed the chain grows with slip angle
## and speed; a multiplier builds the longer the slide is held. Ending the slide cleanly banks the
## chain into the total; touching a wall throws it away.

const MIN_SPEED_KMH := 40.0
const MIN_SLIP_DEG := 8.0
const BANK_DELAY_S := 0.7        ## s of grip before a chain is banked (lets linked drifts keep one chain)
const RATE := 0.045              ## points per (degree of slip x km/h) per second
const MULT_STEP_S := 1.5         ## s of sliding per +0.5 multiplier
const MAX_MULT := 3.0
const CLOSE_GAP_M := 0.9          ## body-to-rail gap under which a slide counts as "close"
const CLOSE_BONUS := 1.6         ## chain growth factor while close to the rail

var total: int = 0
var chain: float = 0.0
var chain_time: float = 0.0      ## s spent sliding in the current chain
var best_chain: int = 0
var last_banked: int = 0         ## size of the most recently banked chain (for the HUD pop)
var banked_age: float = 99.0     ## s since last_banked changed
var lost_age: float = 99.0       ## s since a chain was lost on a wall
var _grip_time: float = 0.0
var close: bool = false          ## sliding close to the rail right now (HUD cue)
var close_time: float = 0.0      ## s of close sliding in the current chain

signal banked(points: int)
signal lost(points: int)


func reset() -> void:
	close = false
	close_time = 0.0
	total = 0
	chain = 0.0
	chain_time = 0.0
	best_chain = 0
	last_banked = 0
	banked_age = 99.0
	lost_age = 99.0
	_grip_time = 0.0


func multiplier() -> float:
	return minf(1.0 + 0.5 * floorf(chain_time / MULT_STEP_S), MAX_MULT)


func active() -> bool:
	return chain >= 1.0


## `rail_gap`: metres between the car's flank and the nearest rail (INF when unknown).
func update(dt: float, drifting: bool, slip_deg: float, speed_kmh: float, wall_hit: bool, rail_gap: float = INF) -> void:
	banked_age += dt
	lost_age += dt
	close = false
	if wall_hit:
		if chain >= 1.0:
			lost.emit(int(chain))
			lost_age = 0.0
		chain = 0.0
		chain_time = 0.0
		close_time = 0.0
		_grip_time = 0.0
		return
	var sliding := drifting and speed_kmh >= MIN_SPEED_KMH and absf(slip_deg) >= MIN_SLIP_DEG
	if sliding:
		_grip_time = 0.0
		chain_time += dt
		close = rail_gap <= CLOSE_GAP_M
		if close:
			close_time += dt
		chain += RATE * minf(absf(slip_deg), 50.0) * minf(speed_kmh, 180.0) * multiplier() * (CLOSE_BONUS if close else 1.0) * dt
	elif chain > 0.0:
		_grip_time += dt
		if _grip_time >= BANK_DELAY_S:
			bank()


## Banks whatever is in the chain now (also called at the finish line).
func bank() -> void:
	close = false
	var pts := int(chain)
	chain = 0.0
	chain_time = 0.0
	close_time = 0.0
	_grip_time = 0.0
	if pts <= 0:
		return
	total += pts
	best_chain = maxi(best_chain, pts)
	last_banked = pts
	banked_age = 0.0
	banked.emit(pts)
