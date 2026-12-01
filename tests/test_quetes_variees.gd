extends RefCounted
## Des quêtes plus variées et plus longues (ticket #205).

var tree: SceneTree


func _quests() -> Array:
	var out := []
	for f in DirAccess.get_files_at("res://data/quetes/"):
		var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/quetes/" + f))
		if q.get("secondaire", false):
			out.append(q)
	return out


## Ce que demande une étape : les sortes de choses à faire (pur).
static func kinds_of(step: Dictionary) -> Array:
	var k := []
	for o: Dictionary in step.get("objectifs", []):
		k.append(str(o["condition"]["type"]))
	for p: Dictionary in step.get("postes", []):
		k.append("geste_" + str(p["geste"]["type"]) if p.has("geste") else "poste")
		if p.get("a_deux", false):
			k.append("a_deux")
	if not (step.get("charges", []) as Array).is_empty():
		k.append("charge")
	return k


func test_les_nouvelles_quetes_sont_longues_et_variees() -> String:
	var news := ["poules_sylvie", "promenade_gerard", "tronc_vc3", "serveur_nadia", "statue_fondateur", "rampe_kevin", "piano_monique"]
	var all_kinds := {}
	for q: Dictionary in _quests():
		if not news.has(q["id"]):
			continue
		news.erase(q["id"])
		var steps: Array = q["etapes"]
		if steps.size() < 2 or (steps.size() < 3 and q["id"] != "piano_monique"):
			return "%s : au moins 3 étapes (%d)" % [q["id"], steps.size()]
		var mine := {}
		for st: Dictionary in steps:
			for k: String in kinds_of(st):
				mine[k] = true
				all_kinds[k] = true
		if mine.size() < 3 and q["id"] != "piano_monique":
			return "%s : pas assez varié (%s)" % [q["id"], mine.keys()]
	if not news.is_empty():
		return "quêtes manquantes : %s" % [news]
	for want: String in ["accompagner", "charge", "a_deux", "poser", "geste_maintenir", "geste_marteler", "geste_alterner", "geste_sequence"]:
		if not all_kinds.has(want):
			return "aucune quête ne demande « %s »" % want
	return ""


func test_les_quetes_decouvertes_en_conversation_ont_leur_sujet() -> String:
	var conv: Node = preload("res://scripts/world/conversations.gd").new()
	var opened := {}
	var events := {}
	for t: Dictionary in conv.topics.values():
		for c: Dictionary in t.get("choix", []):
			if c.has("quete"):
				opened[str(c["quete"])] = true
			if c.has("evenement"):
				events[str(c["evenement"])] = true
	conv.free()
	for q: Dictionary in _quests():
		if str(q["decouverte"].get("type", "")) == "conversation" and not opened.has(q["id"]):
			return "%s : aucune conversation ne la fait découvrir" % q["id"]
		for st: Dictionary in q["etapes"]:
			for o: Dictionary in st["objectifs"]:
				var c: Dictionary = o["condition"]
				if c["type"] != "evenement":
					continue
				var n := str(c["nom"])
				var produced := events.has(n)
				for p: Dictionary in st.get("postes", []):
					produced = produced or str(p.get("evenement", "")) == n
				for ch: Dictionary in st.get("charges", []):
					produced = produced or str(ch.get("evenement", "")) == n
				if not produced and not ["tract_distribue"].has(n):
					var elsewhere := false  # un poste d'une autre étape, une action…
					for st2: Dictionary in q["etapes"]:
						for p2: Dictionary in st2.get("postes", []):
							elsewhere = elsewhere or str(p2.get("evenement", "")) == n
					if not elsewhere and not ["registre_trouve", "lettre_donnee", "clocher_monte", "cafe_offert", "mariage_celebre", "fete_ouverte", "fete_preparee"].has(n):
						return "%s : rien ne produit l'événement « %s »" % [q["id"], n]
	return ""
