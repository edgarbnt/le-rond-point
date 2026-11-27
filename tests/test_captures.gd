extends RefCounted
## La liste des captures de référence (tools/captures.json, ticket #47) est bien formée.


func test_liste_des_captures_bien_formee() -> String:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/captures.json"))
	if not d is Dictionary or not (d as Dictionary).get("captures") is Array:
		return "tools/captures.json illisible"
	var names := {}
	for c: Dictionary in d["captures"]:
		for key in ["nom", "titre", "description", "args"]:
			if not c.has(key):
				return "capture sans « %s » : %s" % [key, c]
		if names.has(c["nom"]):
			return "nom en double : %s" % c["nom"]
		names[c["nom"]] = true
		for a: String in c["args"]:
			if not a.begins_with("--"):
				return "%s : argument « %s » (attendu : --nom=valeur)" % [c["nom"], a]
	return "" if names.size() >= 10 else "seulement %d captures" % names.size()
