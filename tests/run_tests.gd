extends Node
## Lance tous les tests unitaires de tests/unit/ et quitte avec le code 1 en cas d'échec.
## godot --headless --fixed-fps 60 --path . res://tests/run_tests.tscn
## (--fixed-fps 60 : la physique avance aussi vite que possible, sans attendre le temps réel)
##
## On passe par une scène (et pas par --script) pour que les autoloads
## (EventBus, GameState...) existent : les systèmes de jeu s'en servent.
## Un seul fichier : ... res://tests/run_tests.tscn -- --only=test_life
##
## Une erreur du moteur ou de script pendant un test (appel invalide, script qui
## ne compile pas...) fait échouer ce test : elle est interceptée par un Logger.
## Sur GitHub Actions, chaque échec est aussi écrit en annotation (`::error`),
## lisible sur la page de la CI sans ouvrir le journal.

const TEST_DIR := "res://tests/unit"


class ErrorCounter:
	extends Logger
	var count := 0
	## Les dernières erreurs (texte court), pour dire pourquoi un test a échoué.
	var last: PackedStringArray = []

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_WARNING:
			count += 1
			last.append("%s (%s:%d)" % [rationale if rationale != "" else code, file.get_file(), line])
			if last.size() > 3:
				last.remove_at(0)

	func _log_message(_message: String, _error: bool) -> void:
		pass


func _ready() -> void:
	# Les tests ne touchent pas à la vraie sauvegarde du joueur.
	SaveGame.path = "user://test_partie.json"
	SaveGame.loaded_once = true
	_run.call_deferred()


func _run() -> void:
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	# --only=test_shops : un fichier ; --only=test_missions,test_police : plusieurs.
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	for file: String in files:
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		if not only.is_empty() and not Array(only).any(func(prefix: String) -> bool: return file.begins_with(prefix)):
			continue
		print("• ", file)
		var before := errors.count
		var script := load(TEST_DIR.path_join(file)) as GDScript
		if script == null or not script.can_instantiate() or errors.count != before:
			printerr("    ✗ le script ne compile pas")
			_annotate(file, "le script ne compile pas : " + " | ".join(errors.last))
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
			suite.tree = get_tree()
			var state: Variant = suite.call(name)
			if state is Object and (state as Object).has_signal(&"completed"):
				await state.completed
			suite.cleanup()
			if errors.count != before:
				suite.failures.append("%d erreur(s) moteur/script : %s" % [errors.count - before, " | ".join(errors.last)])
			if suite.failures.is_empty():
				print("    ✓ ", name)
			else:
				failed += 1
				printerr("    ✗ %s : %s" % [name, "; ".join(suite.failures)])
				_annotate("%s %s" % [file, name], "; ".join(suite.failures))
	print("\n%d test(s), %d échec(s)" % [total, failed])
	OS.remove_logger(errors)
	get_tree().quit(1 if failed > 0 or total == 0 else 0)


## Annotation GitHub Actions (seulement sur la CI).
static func _annotate(title: String, message: String) -> void:
	if OS.get_environment("GITHUB_ACTIONS") != "true":
		return
	message = message.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")
	print("::error title=%s::%s" % [title.replace(":", " ").replace(",", " "), message])
