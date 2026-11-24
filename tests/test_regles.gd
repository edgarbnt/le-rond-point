extends RefCounted
## Garde-fou du pilier « Tout est vrai » : chaque règle affichable a une source.

const STATUTS := ["verifie", "source_officielle", "a_verifier"]


func _load() -> Dictionary:
	var text := FileAccess.get_file_as_string("res://data/regles.json")
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


func test_fichier_lisible() -> String:
	var d := _load()
	return "" if d.has("regles") and (d["regles"] as Array).size() > 0 else "data/regles.json illisible ou vide"


func test_chaque_regle_complete() -> String:
	var ids := {}
	for r: Dictionary in _load()["regles"]:
		for champ in ["id", "acte", "texte_jeu", "reference", "statut", "sources"]:
			if not r.has(champ):
				return "règle %s : champ « %s » manquant" % [r.get("id", "?"), champ]
		if ids.has(r["id"]):
			return "identifiant en double : %s" % r["id"]
		ids[r["id"]] = true
		if not STATUTS.has(r["statut"]):
			return "règle %s : statut inconnu « %s »" % [r["id"], r["statut"]]
	return ""


func test_regles_affichables_sourcees() -> String:
	for r: Dictionary in _load()["regles"]:
		if r["statut"] != "a_verifier" and (r["sources"] as Array).is_empty():
			return "règle %s affichable sans source" % r["id"]
	return ""


func test_regles_citees_dans_les_fiches_existent() -> String:
	var ids := {}
	for r: Dictionary in _load()["regles"]:
		ids[r["id"]] = true
	var re := RegEx.new()
	re.compile("`\\[([a-z0-9-]+)\\]`")
	var missing := []
	for f in DirAccess.get_files_at("res://docs/fiches"):
		if not f.ends_with(".md"):
			continue
		var text := FileAccess.get_file_as_string("res://docs/fiches/" + f)
		for m in re.search_all(text):
			var id := m.get_string(1)
			if not ids.has(id) and not missing.has(id):
				missing.append("%s (%s)" % [id, f])
	return "" if missing.is_empty() else "règles citées mais absentes de data/regles.json : %s" % ", ".join(missing)
