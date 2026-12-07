extends RefCounted
## Reparler aux habitants (ticket #206) : choix du sujet, conditions, bavardage, et validation des données.

const ConvScript := preload("res://scripts/world/conversations.gd")
const RelScript := preload("res://scripts/world/relations.gd")

var tree: SceneTree


func _all() -> Dictionary:
	var c: Node = ConvScript.new()
	var out := {"sujets": c.topics.duplicate(), "bavardage": c.chatter.duplicate()}
	c.free()
	return out


func test_les_donnees_sont_coherentes() -> String:
	var d := _all()
	var topics: Dictionary = d["sujets"]
	if topics.size() < 80:
		return "au moins 80 sujets (%d)" % topics.size()
	var residents := {}
	for h: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/habitants.json"))["habitants"]:
		residents[h["id"]] = true
	var quests := {}
	for f in DirAccess.get_files_at("res://data/quetes/"):
		quests[f.get_basename()] = true
	var events: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/relations.json"))["evenements"]
	for t: Dictionary in topics.values():
		for who: String in t.get("habitants", []):
			if who != "tous" and who != ConvScript.PASSANTS and not residents.has(who):
				return "%s : habitant inconnu %s" % [t["id"], who]
		if (t.get("dit", []) as Array).is_empty():
			return "%s : l'habitant ne dit rien" % t["id"]
		for c: Dictionary in t.get("choix", []):
			var ton := str(c.get("ton", ""))
			if not ConvScript.TONS.has(ton) or not events.has(ConvScript.TONS[ton]):
				return "%s : ton inconnu « %s »" % [t["id"], ton]
			if c.has("quete") and not quests.has(str(c["quete"])):
				return "%s : quête inconnue %s" % [t["id"], c["quete"]]
			if c.has("suite") and not topics.has(str(c["suite"])):
				return "%s : suite inconnue %s" % [t["id"], c["suite"]]
			for o: String in (c.get("effets", {}) as Dictionary).get("autres", {}):
				if not residents.has(o):
					return "%s : voisin inconnu %s" % [t["id"], o]
			if c.has("promesse"):
				var tenue: Dictionary = c["promesse"].get("tenue_si", {})
				if tenue.has("sujet") and not topics.has(str(tenue["sujet"])):
					return "%s : sujet de promesse inconnu %s" % [t["id"], tenue["sujet"]]
				if tenue.has("etape") and not ConvScript.STEPS.has(str(tenue["etape"])):
					return "%s : étape inconnue %s" % [t["id"], tenue["etape"]]
		for k: String in t.get("si", {}):
			if not ["humeur", "sympathie_min", "sympathie_max", "confiance_min", "confiance_max", "dette_min", "heure_min",
					"heure_max", "nuit", "jour_min", "etapes", "etape_min", "etape_max", "avis", "apres", "pas_apres", "quete_finie",
					"quete_pas_finie", "quete_etape", "promesse", "promesse_tenue", "promesse_rompue", "week_end", "saison"].has(k):
				return "%s : condition inconnue « %s »" % [t["id"], k]
	return ""


func test_chaque_habitant_a_de_quoi_parler() -> String:
	var d := _all()
	for h: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/habitants.json"))["habitants"]:
		var own := 0
		for t: Dictionary in (d["sujets"] as Dictionary).values():
			if (t.get("habitants", []) as Array).has(h["id"]):
				own += 1
		if own < 3:
			return "%s n'a que %d sujets à lui" % [h["id"], own]
	return ""


func test_la_presentation_d_abord_puis_du_neuf() -> String:
	var d := _all()
	var ctx := {"humeur": "neutre", "sympathie": 0, "heure": 10.0, "nuit": false, "jour": 0, "etape": "idee", "etape_index": 0,
		"vus": {}}
	var first: Dictionary = ConvScript.pick(d["sujets"], "gerard", ctx, 0.3)
	if first.get("id", "") != "gerard_presentation":
		return "d'abord la présentation (%s)" % first.get("id", "")
	var said := {}
	for k in 30:  # on lui reparle : jamais deux fois le même sujet
		ctx["vus"] = said
		var t: Dictionary = ConvScript.pick(d["sujets"], "gerard", ctx, 0.5)
		if t.is_empty():
			break
		if said.has(t["id"]) and not t.get("repetable", false):
			return "sujet répété : %s" % t["id"]
		said[t["id"]] = 0
	return "" if said.size() >= 4 else "trop peu de sujets différents pour Gérard (%d)" % said.size()


func test_conditions() -> String:
	var M := ConvScript
	if not M.matches({"heure_min": 22.0, "heure_max": 2.0}, {"heure": 23.5}) or not M.matches({"heure_min": 22.0, "heure_max": 2.0}, {"heure": 1.0}):
		return "heures à cheval sur minuit"
	if M.matches({"heure_min": 22.0, "heure_max": 2.0}, {"heure": 12.0}):
		return "midi n'est pas la nuit"
	if not M.matches({"etape_min": "conseil"}, {"etape_index": M.STEPS.find("financer")}) or M.matches({"etape_min": "conseil"}, {"etape_index": 0}):
		return "etape_min"
	if not M.matches({"promesse": ["a", "b"]}, {"promesses": ["b"]}) or M.matches({"promesse": "a"}, {"promesses": []}):
		return "promesse"
	if not M.matches({"humeur": ["fache"]}, {"humeur": "fache"}) or M.matches({"humeur": ["ami"]}, {"humeur": "neutre"}):
		return "humeur"
	return ""


func test_les_passants_ne_parlent_pas_comme_les_habitants() -> String:
	var d := _all()
	var t: Dictionary = ConvScript.pick(d["sujets"], "", {"nuit": false, "heure": 10.0, "etape_index": 0, "etape": "idee", "vus": {}}, 0.1)
	if t.is_empty() or not (t["habitants"] as Array).has(ConvScript.PASSANTS):
		return "un passant aborde un sujet de passant (%s)" % t.get("id", "")
	return ""


func test_le_bavardage_ne_se_repete_pas() -> String:
	var d := _all()
	var said := []
	var seen := {}
	for k in 6:
		var c: Dictionary = ConvScript.chatter_line(d["bavardage"], "kevin", {"humeur": "neutre", "heure": 12.0, "nuit": false}, said, 0.0)
		said = c["dites"]
		if seen.has(c["ligne"]):
			return "répété trop tôt : %s" % c["ligne"]
		seen[c["ligne"]] = true
	return ""


func test_l_heure_d_aller_dormir() -> String:
	const SleepScript := preload("res://scripts/world/sleep.gd")
	for h: float in [19.0, 21.5, 23.0, 0.5, 5.9]:  # (dès 19h : les habitants sont rentrés, ticket #337)
		if not SleepScript.bedtime(h):
			return "à %.1fh, on peut aller dormir" % h
	for h: float in [6.0, 12.0, 18.9]:
		if SleepScript.bedtime(h):
			return "à %.1fh, pas encore" % h
	return ""
