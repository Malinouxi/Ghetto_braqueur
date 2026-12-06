class_name TestSuite
extends RefCounted
## Classe de base des tests unitaires. Chaque méthode `test_*` est un test.
## Lancer : godot --headless --path . --script res://tests/run_tests.gd

var failures: PackedStringArray = []


func assert_true(condition: bool, message: String = "") -> void:
	if not condition:
		_fail("attendu vrai" + _suffix(message))


func assert_false(condition: bool, message: String = "") -> void:
	if condition:
		_fail("attendu faux" + _suffix(message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		_fail("attendu %s, obtenu %s%s" % [str(expected), str(actual), _suffix(message)])


func assert_almost(actual: float, expected: float, tolerance: float = 0.0001, message: String = "") -> void:
	if absf(actual - expected) > tolerance:
		_fail("attendu %.5f ± %.5f, obtenu %.5f%s" % [expected, tolerance, actual, _suffix(message)])


func _fail(text: String) -> void:
	failures.append(text)


func _suffix(message: String) -> String:
	return "" if message.is_empty() else " (%s)" % message
