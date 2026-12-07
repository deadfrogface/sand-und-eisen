## Basis für Tests: Methoden mit Präfix test_ werden vom Läufer (SeTestRunner, tests/run_tests.gd) aufgerufen.
class_name SeTestCase
extends RefCounted

var failures: PackedStringArray = []
var checks := 0
var tree: SceneTree


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func check_eq(got: Variant, want: Variant, msg: String) -> void:
	checks += 1
	if typeof(got) != typeof(want) or got != want:
		failures.append("%s: erwartet %s, bekommen %s" % [msg, str(want), str(got)])


func check_near(got: float, want: float, msg: String, eps: float = 1e-9) -> void:
	checks += 1
	if absf(got - want) > eps:
		failures.append("%s: erwartet %s, bekommen %s" % [msg, str(want), str(got)])
