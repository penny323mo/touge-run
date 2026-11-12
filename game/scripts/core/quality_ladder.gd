class_name QualityLadder
extends RefCounted
## Which visual feature to give up next when the device cannot hold frame rate. Pure decision logic;
## main.gd applies the step. Order = least noticeable loss first.

const STEPS := ["shadows", "msaa_glow", "fx", "scale"]
## A step is taken only while the median FPS is below its threshold.
const BELOW_FPS := {"shadows": 40.0, "msaa_glow": 34.0, "fx": 30.0, "scale": 28.0}


## `active` maps each step name to true while that feature is still on (for "scale": still at full
## resolution). Returns the step to drop now, or "" when nothing should change.
static func next_step(median_fps: float, active: Dictionary) -> String:
	for step: String in STEPS:
		if active.get(step, false):
			return step if median_fps < float(BELOW_FPS[step]) else ""
	return ""
