class_name TestCase
extends RefCounted
## Minimal assertion base (no third-party test framework dependency).

var failures: PackedStringArray = []
var notes: PackedStringArray = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func near(a: float, b: float, tol: float, msg: String) -> void:
	check(absf(a - b) <= tol, "%s (got %.4f, want %.4f ±%.4f)" % [msg, a, b, tol])


func note(msg: String) -> void:
	notes.append(msg)
