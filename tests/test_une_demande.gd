extends RefCounted
## Une demande à la fois (ticket #384, docs/systemes/18-le-jeu-qui-comprend.md §4) : ce que vit le joueur. Une demande
## ouverte par joueur ; les autres habitants en parlent sans la confier, et la confient quand on revient leur parler
## une fois la nôtre rendue ; une conversation confie une demande au plus.

const SideScript := preload("res://scripts/core/side_quests.gd")
const QuestScript := preload("res://scripts/core/quest_engine.gd")
const ConvScript := preload("res://scripts/world/conversations.gd")
const NotebookScript := preload("res://scripts/ui/notebook.gd")

var tree: SceneTree


static func _request(title: String, done_event: String) -> Dictionary:
	return {"titre": title, "secondaire": true, "decouverte": {"type": "conversation"}, "etapes": [
		{"id": "faire", "titre": title, "objectifs": [
			{"id": "fait", "texte": title, "condition": {"type": "evenement", "nom": done_event}}]}]}


func _setup(players := 0) -> Array:
	var main: Node = QuestScript.new()
	tree.root.add_child(main)
	var side: Node = SideScript.new()
	tree.root.add_child(side)
	side.defs.clear()
	side.register("piano_test", _request("Le piano", "piano_monte"))
	side.register("registre_test", _request("Le registre", "registre_rendu"))
	side.register("cloche_test", {"titre": "La cloche", "secondaire": true,
		"decouverte": {"type": "evenement", "nom": "dong"}, "etapes": [{"id": "e", "titre": "x", "objectifs": [
			{"id": "o", "texte": "x", "condition": {"type": "evenement", "nom": "jamais"}}]}]})
	var nodes := [main, side]
	for i in players:
		var p := Node3D.new()
		p.add_to_group("player")
		tree.root.add_child(p)
		nodes.append(p)
	return nodes


static func _free(nodes: Array) -> void:
	for n: Node in nodes:
		n.free()


func test_une_seule_demande_ouverte_les_autres_attendent() -> String:
	var nodes := _setup()
	var side: SideQuests = nodes[1]
	var msg := ""
	if not side.offer("piano_test", "monique"):
		msg = "la première demande n'est pas confiée"
	elif side.offer("registre_test", "gerard"):
		msg = "une deuxième demande est confiée alors qu'on en a déjà une (solo : une à la fois)"
	elif side.discovered.has("registre_test") or side.waiting_for("gerard") != "registre_test":
		msg = "la demande de Gérard devait attendre : %s" % [side.waiting]
	elif side.busy_with() != "Monique Clocher":
		msg = "on est occupé avec « %s » (attendu : Monique Clocher)" % side.busy_with()
	elif not side.offer("cloche_test", ""):
		msg = "un événement du village n'est pas une demande : il ne doit pas attendre"
	_free(nodes)
	return msg


func test_une_demande_rendue_libere_la_place() -> String:
	var nodes := _setup()
	var main: QuestEngine = nodes[0]
	var side: SideQuests = nodes[1]
	side.offer("piano_test", "monique")
	side.offer("registre_test", "gerard")
	var msg := ""
	if side.notify_talk("gerard") != "":
		msg = "Gérard confie sa demande alors que le piano n'est pas monté"
	else:
		main.notify("piano_monte")
		side._refresh_states()
		if side.open_slots() != 1:
			msg = "la demande rendue ne libère pas la place (%d place(s))" % side.open_slots()
		elif side.notify_talk("gerard") != "registre_test":
			msg = "en revenant voir Gérard, il devait confier le registre"
		elif not side.discovered.has("registre_test") or not side.waiting.is_empty():
			msg = "le registre devait être ouvert et la file vide : %s" % [side.waiting]
	_free(nodes)
	return msg


func test_une_demande_par_conversation() -> String:
	var nodes := _setup(2)  # à deux : deux places, mais Monique n'en confie qu'une par conversation
	var side: SideQuests = nodes[1]
	var msg := ""
	side.notify_talk("monique")
	if not side.offer("piano_test", "monique"):
		msg = "la première demande n'est pas confiée"
	elif side.offer("registre_test", "monique"):
		msg = "deux demandes dans la même conversation"
	elif side.notify_talk("monique") != "registre_test":
		msg = "à la conversation suivante, elle devait confier l'autre (une place libre à deux)"
	_free(nodes)
	return msg


func test_les_moments_et_la_fete_ne_sont_pas_des_demandes() -> String:
	var nodes := _setup()
	var side: SideQuests = nodes[1]
	side._load()
	var msg := ""
	for id: String in ["fete_du_village", "moments_soutien", "cloche_13h12", "lettre_egaree"]:
		if side.defs.has(id) and SideScript.is_request(side.defs[id]):
			msg = "« %s » compte comme une demande d'habitant" % id
	for id: String in ["chat_monique", "piano_monique", "registre_perdu", "tracteur_sylvie", "mariage_kevin"]:
		if msg == "" and side.defs.has(id) and not SideScript.is_request(side.defs[id]):
			msg = "« %s » devrait être une demande d'habitant" % id
	_free(nodes)
	return msg


func test_chacun_dit_qu_il_attend_a_sa_facon() -> String:
	var lines := {}
	for h: Dictionary in Residents.all():
		var line := ConvScript.waiting_line(str(h["id"]), "Monique")
		if str(h.get("attente_dit", "")) == "" or not str(h["attente_dit"]).contains("{occupe}"):
			return "%s n'a pas sa réplique d'attente (« attente_dit » avec {occupe})" % h["id"]
		if not line.contains("Monique") or line.contains("{"):
			return "%s : réplique mal remplie : %s" % [h["id"], line]
		if lines.has(line):
			return "%s et %s disent la même chose" % [h["id"], lines[line]]
		lines[line] = h["id"]
	return ""


func test_la_file_s_enregistre() -> String:
	var nodes := _setup()
	var side: SideQuests = nodes[1]
	side.offer("piano_test", "monique")
	side.offer("registre_test", "gerard")
	var saved: Dictionary = side.snapshot()
	_free(nodes)
	nodes = _setup()
	side = nodes[1]
	side.restore(saved)
	var msg := ""
	if side.waiting_for("gerard") != "registre_test" or not side.discovered.has("piano_test"):
		msg = "après reprise : ouvertes %s, en attente %s" % [side.discovered, side.waiting]
	elif str(side.givers.get("piano_test", "")) != "monique":
		msg = "on ne sait plus qui a confié le piano"
	_free(nodes)
	return msg
