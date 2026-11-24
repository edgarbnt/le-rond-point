extends SceneTree
## Lanceur de tests minimal, sans dépendance.
## Chaque fichier tests/test_*.gd expose des méthodes test_*() qui renvoient
## "" si tout va bien, ou un message d'échec.
## Lancement : tools/godot.sh test


func _initialize() -> void:
	var count := 0
	var failures := 0
	var files := DirAccess.get_files_at("res://tests")
	for f in files:
		if not (f.begins_with("test_") and f.ends_with(".gd")):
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
			var err: String = await inst.call(name)
			if err == "":
				print("  ok     %s › %s" % [f.get_basename(), name])
			else:
				failures += 1
				printerr("  ÉCHEC  %s › %s : %s" % [f.get_basename(), name, err])
	print("\n%d tests, %d échec(s)" % [count, failures])
	quit(1 if failures > 0 else 0)
