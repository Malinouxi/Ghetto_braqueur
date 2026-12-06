extends SceneTree
## Lance tous les tests unitaires de tests/unit/ et quitte avec le code 1 en cas d'échec.
## godot --headless --fixed-fps 60 --path . --script res://tests/run_tests.gd
## (--fixed-fps 60 : la physique avance aussi vite que possible, sans attendre le temps réel)
##
## Une erreur du moteur ou de script pendant un test (appel invalide, script qui
## ne compile pas...) fait échouer ce test : elle est interceptée par un Logger.

const TEST_DIR := "res://tests/unit"


class ErrorCounter:
	extends Logger
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String,
			_rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		print("• ", file)
		var before := errors.count
		var script := load(TEST_DIR.path_join(file)) as GDScript
		if script == null or not script.can_instantiate() or errors.count != before:
			printerr("    ✗ le script ne compile pas")
			total += 1
			failed += 1
			continue
		for method in script.get_script_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			total += 1
			before = errors.count
			var suite: TestSuite = script.new()
			suite.tree = self
			var state: Variant = suite.call(name)
			if state is Object and (state as Object).has_signal(&"completed"):
				await state.completed
			suite.cleanup()
			if errors.count != before:
				suite.failures.append("%d erreur(s) moteur/script" % (errors.count - before))
			if suite.failures.is_empty():
				print("    ✓ ", name)
			else:
				failed += 1
				printerr("    ✗ %s : %s" % [name, "; ".join(suite.failures)])
	print("\n%d test(s), %d échec(s)" % [total, failed])
	OS.remove_logger(errors)
	quit(1 if failed > 0 or total == 0 else 0)
