class_name TestSuite
extends RefCounted
## Classe de base des tests unitaires. Chaque méthode `test_*` est un test ;
## elle peut être une coroutine (`await`) pour les tests de simulation.
## Lancer : godot --headless --fixed-fps 60 --path . res://tests/run_tests.tscn

var failures: PackedStringArray = []
## Arbre de scène, pour les tests qui simulent la physique.
var tree: SceneTree

var _nodes: Array[Node] = []


## Ajoute un nœud à la scène ; il sera libéré à la fin du test.
func add_node(node: Node) -> Node:
	tree.root.add_child(node)
	_nodes.append(node)
	return node


## Attend `count` images physiques (1/60 s chacune).
func physics_frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


func cleanup() -> void:
	# (Un test de nuit laissait la nuit aux suivants.)
	DayNight.night = 0.0
	# (Ni son heure : une boutique fermée au test d'après.)
	DayNight.clock = 12.0
	SlowMotion.reset()
	for node in _nodes:
		if is_instance_valid(node):
			node.free()
	_nodes.clear()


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


func assert_between(actual: float, low: float, high: float, message: String = "") -> void:
	if actual < low or actual > high:
		_fail("attendu entre %.3f et %.3f, obtenu %.3f%s" % [low, high, actual, _suffix(message)])


func _fail(text: String) -> void:
	failures.append(text)


func _suffix(message: String) -> String:
	return "" if message.is_empty() else " (%s)" % message
