extends SceneTree
## Lanceur de tests minimal, sans dépendance.
## Chaque fichier tests/test_*.gd expose des méthodes test_*() qui renvoient
## "" si tout va bien, ou un message d'échec.
## Lancement : tools/godot.sh test (TESTS=test_carry,test_dialogue : ces fichiers seulement)


## Compte les erreurs de script : une méthode typée qui plante renvoie quand même ""
## (valeur par défaut de String), il faut donc les repérer à part.
## Les push_error volontaires (test du journal) ne comptent pas.
class ScriptErrors extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _backtrace: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	var script_errors := ScriptErrors.new()
	OS.add_logger(script_errors)
	await process_frame  # avant la première image, add_child sur root ne déclenche pas _ready
	var count := 0
	var failures := 0
	var files := DirAccess.get_files_at("res://tests")
	var only := OS.get_environment("TESTS")  # ex. TESTS=test_carry,test_dialogue tools/godot.sh test : ces fichiers seulement
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")):
			continue
		if only != "" and not Array(only.split(",")).has(f.get_basename()):
			continue
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			count += 1
			failures += 1
			printerr("  ÉCHEC  %s : le fichier de test ne se charge pas (erreur d'analyse ?)" % f.get_basename())
			continue
		var inst: Object = script.new()
		if "tree" in inst:
			inst.set("tree", self)
		for m in inst.get_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			count += 1
			var errors_before := script_errors.count
			var result: Variant = await inst.call(name)
			var err: String = result if result is String else ""
			if script_errors.count > errors_before:  # le test a planté : c'est un échec, pas un succès
				err = "erreur de script pendant le test (voir plus haut)"
			if err == "":
				print("  ok     %s › %s" % [f.get_basename(), name])
			else:
				failures += 1
				printerr("  ÉCHEC  %s › %s : %s" % [f.get_basename(), name, err])
	print("\n%d tests, %d échec(s)" % [count, failures])
	quit(1 if failures > 0 else 0)
