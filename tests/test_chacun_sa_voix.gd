extends RefCounted
## Chacun sa voix (ticket #385, docs/systemes/18-le-jeu-qui-comprend.md §5) : chaque habitant dit les choses à sa façon,
## deux habitants ne disent jamais la même phrase, et le village ne répète pas ce qu'il vient de dire.

const VoicesScript := preload("res://scripts/world/voices.gd")
const ConvScript := preload("res://scripts/world/conversations.gd")

const LINES := {"salut_ami": 3, "salut_neutre": 3, "salut_fache": 3, "avis_projet_pour": 3, "avis_projet_hesite": 3,
	"avis_projet_contre": 3, "reaction_projet_pour": 2, "reaction_projet_hesite": 2, "reaction_projet_contre": 2,
	"don_projet": 2, "betise_bouscule": 3, "betise_dossier_rendu": 2}


static func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## Les sujets communs à tous (sauf « Le projet », qui dit déjà le souci de chacun : ticket #383).
static func _common_topics() -> Array:
	return (_json("res://data/conversations/commun.json")["sujets"] as Array).filter(func(t: Dictionary) -> bool:
		return (t.get("habitants", []) as Array).has("tous") and not t.get("arguments", false))


func test_chaque_habitant_a_sa_voix() -> String:
	var topics := _common_topics()
	for h: Dictionary in Residents.all():
		var id := str(h["id"])
		var v := VoicesScript.of(id)
		if v.is_empty():
			return "%s n'a pas de voix (data/voix/%s.json)" % [id, id]
		for line_id: String in LINES:
			if VoicesScript.lines_for(id, line_id).size() < int(LINES[line_id]):
				return "%s : « %s » : au moins %d variantes à lui" % [id, line_id, LINES[line_id]]
		for l: String in VoicesScript.lines_for(id, "don_projet"):
			if not l.contains("{montant}"):
				return "%s : son don doit dire le montant : %s" % [id, l]
		for t: Dictionary in topics:
			if VoicesScript.topic_lines(id, str(t["id"])).size() < 3:
				return "%s : le sujet « %s » : au moins trois façons à lui de l'ouvrir" % [id, t["id"]]
			for i in (t["choix"] as Array).size():
				if VoicesScript.topic_reply(id, str(t["id"]), i) == "":
					return "%s : le sujet « %s » : sa réponse au choix %d" % [id, t["id"], i]
		if VoicesScript.chatter(id).size() < 5:
			return "%s : au moins cinq bavardages à lui" % id
	return ""


func test_deux_habitants_ne_disent_jamais_la_meme_phrase() -> String:
	var owner := {}
	# les textes communs (passants, figurants) : un habitant ne les reprend pas
	for line_id: String in LINES:
		for l: Variant in ((_json("res://data/dialogues.json")["repliques"] as Dictionary).get(line_id, {}) as Dictionary).get("lignes", []):
			owner[str(l)] = "(commun)"
	for t: Dictionary in _common_topics():
		for l: Variant in t.get("dit", []):
			owner[str(l)] = "(commun)"
		for c: Dictionary in t["choix"]:
			owner[str(c.get("reponse", ""))] = "(commun)"
	for id: String in VoicesScript.residents():
		var all: Array = []
		var v := VoicesScript.of(id)
		for k: String in v.get("repliques", {}):
			all.append_array(v["repliques"][k])
		for k: String in v.get("sujets", {}):
			all.append_array(v["sujets"][k].get("dit", []))
			all.append_array(v["sujets"][k].get("reponses", []))
		all.append_array(v.get("bavardage", []))
		for l: Variant in all:
			if owner.has(str(l)) and owner[str(l)] != id:
				return "« %s » : dit par %s et par %s" % [l, id, owner[str(l)]]
			owner[str(l)] = id
	return ""


func test_le_village_ne_se_repete_pas() -> String:
	VoicesScript.recent.clear()
	var lines := ["un", "deux", "trois"]
	var said := {}
	for k in 3:
		var l := VoicesScript.pick(lines, 0.0)
		if said.has(l):
			return "« %s » répété alors que d'autres restaient" % l
		said[l] = true
	var again := VoicesScript.pick(lines, 0.0)  # tout a été dit : la plus ancienne revient
	if again != "un":
		return "quand tout a été dit, la plus ancienne revient (« un »), pas « %s »" % again
	# Monique vient de dire un bavardage : Gérard n'en dit pas un que le village vient d'entendre
	VoicesScript.recent.clear()
	var said_now := {}
	for k in 5:
		var c: Dictionary = ConvScript.chatter_line([], "monique", {}, [], 0.0)
		if said_now.has(c["ligne"]):
			return "Monique répète « %s » à cinq répliques d'intervalle" % c["ligne"]
		said_now[c["ligne"]] = true
	VoicesScript.recent.clear()
	return ""


func test_sa_voix_passe_avant_les_textes_communs() -> String:
	VoicesScript.recent.clear()
	var common := ["Bonjour."]
	var l := VoicesScript.say("gerard", "salut_neutre", common)
	if l == "Bonjour." or not VoicesScript.lines_for("gerard", "salut_neutre").has(l):
		return "Gérard dit bonjour avec sa voix, pas « %s »" % l
	if VoicesScript.say("", "salut_neutre", common) != "Bonjour.":
		return "un passant garde le texte commun"
	VoicesScript.recent.clear()
	return ""
