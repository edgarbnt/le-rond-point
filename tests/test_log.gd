extends RefCounted
## Le journal écrit dans un fichier, garde les dernières lignes et capture les erreurs du moteur.

const LogScript := preload("res://scripts/core/log.gd")

var tree: SceneTree


func _make() -> Node:
	var l: Node = LogScript.new()
	tree.root.add_child(l)
	await tree.process_frame
	return l


func test_ecrit_et_garde_les_lignes() -> String:
	var l: Node = await _make()
	l.info("test", "bonjour le journal")
	var lines: PackedStringArray = l.recent_lines()
	var ok_buffer := lines.size() > 0 and lines[lines.size() - 1].contains("bonjour le journal")
	var content := FileAccess.get_file_as_string(l.path)
	l.queue_free()
	if not ok_buffer:
		return "la ligne n'est pas dans la mémoire"
	return "" if content.contains("bonjour le journal") else "la ligne n'est pas dans le fichier " + l.path


func test_capture_les_erreurs_du_moteur() -> String:
	var l: Node = await _make()
	var before: int = l.error_count
	push_error("erreur volontaire du test (normal)")
	var after: int = l.error_count
	var captured := false
	for line in l.recent_lines():
		if line.contains("erreur volontaire du test"):
			captured = true
	l.queue_free()
	if after != before + 1:
		return "compteur d'erreurs : %d → %d" % [before, after]
	return "" if captured else "l'erreur n'apparaît pas dans le journal"


func test_niveau_minimum() -> String:
	var l: Node = await _make()
	l.min_level = 2  # WARN
	l.debug("test", "ne doit pas apparaître")
	var lines: PackedStringArray = l.recent_lines()
	l.queue_free()
	for line in lines:
		if line.contains("ne doit pas apparaître"):
			return "un message sous le niveau minimum a été écrit"
	return ""
